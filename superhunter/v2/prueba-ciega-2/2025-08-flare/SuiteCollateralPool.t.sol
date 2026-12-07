// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

// Suite de invariantes SUPERHUNTER v2 para CollateralPool (con AssetManagerMock).
// Reglas: el testigo no pierde (ni NAT ni comisiones), solvencia (wNat >= totalCollateral, fAsset >= totalFAssetFees),
// y la deuda total cuadra con la suma de deudas.
// Correr: forge test --match-contract SuiteCollateralPool
import {Test} from "forge-std/Test.sol";
import {HandlerCollateralPool} from "./HandlerCollateralPool.sol";
import {CollateralPool} from "../../contracts/collateralPool/implementation/CollateralPool.sol";
import {CollateralPoolToken} from "../../contracts/collateralPool/implementation/CollateralPoolToken.sol";
import {FAsset} from "../../contracts/fassetToken/implementation/FAsset.sol";
import {FAssetProxy} from "../../contracts/fassetToken/implementation/FAssetProxy.sol";
import {AssetManagerMock} from "../../contracts/assetManager/mock/AssetManagerMock.sol";
import {WNatMock} from "../../contracts/flareSmartContracts/mock/WNatMock.sol";

contract HandlerPoolExtra is HandlerCollateralPool {
    FAsset public fa;
    CollateralPoolToken public tk;
    address public am;

    constructor(address _pool, address _am, FAsset _fa, CollateralPoolToken _tk)
        HandlerCollateralPool(_pool, _am, 3)
    {
        fa = _fa; tk = _tk; am = _am;
    }

    function actores() external view returns (address[] memory r) {
        r = new address[](USUARIOS.length + 2);
        for (uint256 i = 0; i < USUARIOS.length; i++) r[i] = USUARIOS[i];
        r[USUARIOS.length] = SABOTEADOR;
        r[USUARIOS.length + 1] = ATACANTE;
    }

    /// el asset manager deposita comisiones (minting fee / redemption pool fee)
    function h_feeIn(uint256 s) external fijado {
        uint256 x = _borde(s, 0, 1e12);
        vm.startPrank(am);
        fa.mint(objetivo, x);
        CollateralPool(payable(objetivo)).fAssetFeeDeposited(x);
        vm.stopPrank();
    }

    /// un actor recibe fAssets y aprueba al pool (para pagar deuda o hacer self-close)
    function h_darFAsset(uint256 sActor, uint256 s) external fijado {
        address quien = _actor(sActor);
        uint256 x = _borde(s, 0, 1e12);
        vm.prank(am);
        fa.mint(quien, x);
        vm.prank(quien);
        fa.approve(objetivo, type(uint256).max);
    }

    /// transferencia de tokens del pool entre actores (nunca hacia ni desde el testigo)
    function h_transferirTokens(uint256 sActor, uint256 sDest, uint256 s) external fijado {
        address quien = _actor(sActor);
        address dest = _actor(sDest);
        uint256 x = _borde(s, 0, tk.balanceOf(quien));
        _como(quien, address(tk), abi.encodeWithSignature("transfer(address,uint256)", dest, x));
    }
}

contract SuiteCollateralPool is Test {
    address constant TESTIGO = address(0x7E571C0);
    address constant AGENTV = address(0xA6E47);
    CollateralPool pool;
    CollateralPoolToken tk;
    FAsset fa;
    AssetManagerMock am;
    WNatMock wNat;
    HandlerPoolExtra h;
    uint256 natTestigoIni;
    uint256 feesTestigoIni;

    function setUp() public {
        wNat = new WNatMock(address(this), "wNative", "wNat");
        am = new AssetManagerMock(wNat);
        FAsset impl = new FAsset();
        fa = FAsset(address(new FAssetProxy(address(impl), "fXRP", "FXRP", "XRP", "XRP", 6)));
        fa.setAssetManager(address(am));
        pool = new CollateralPool(AGENTV, address(am), address(fa), 12000);
        tk = new CollateralPoolToken(address(pool), "FCPT", "FCPT");
        vm.prank(address(am));
        pool.setPoolToken(address(tk));
        am.registerFAssetForCollateralPool(fa);
        am.setCheckForValidAgentVaultAddress(false);
        am.setFAssetsBackedByPool(1e9);   // algo respaldado, para que el CR importe
        am.setAssetPriceNatWei(1, 1e6);

        h = new HandlerPoolExtra(address(pool), address(am), fa, tk);
        // el testigo entra y nunca actúa
        vm.deal(TESTIGO, 10 ether);
        vm.prank(TESTIGO);
        pool.enter{value: 10 ether}();
        h.agregarMonto(10 ether);
        h.agregarMonto(tk.balanceOf(TESTIGO));
        natTestigoIni = _natTestigo();
        feesTestigoIni = pool.fAssetFeesOf(TESTIGO);

        targetContract(address(h));
        bytes4[] memory sel = new bytes4[](11);
        sel[0] = h.h_enter.selector;
        sel[1] = h.h_exit.selector;
        sel[2] = h.h_exitTo.selector;
        sel[3] = h.h_withdrawFees.selector;
        sel[4] = h.h_withdrawFeesTo.selector;
        sel[5] = h.h_payFAssetFeeDebt.selector;
        sel[6] = h.h_selfCloseExit.selector;
        sel[7] = h.h_feeIn.selector;
        sel[8] = h.h_darFAsset.selector;
        sel[9] = h.h_transferirTokens.selector;
        sel[10] = h.h_avanzar.selector;
        targetSelector(FuzzSelector({addr: address(h), selectors: sel}));
    }

    function _natTestigo() internal view returns (uint256) {
        uint256 s = tk.totalSupply();
        return s == 0 ? 0 : pool.totalCollateral() * tk.balanceOf(TESTIGO) / s;
    }

    function invariant_testigo_no_pierde_nat() public view {
        assertGe(_natTestigo() + 1, natTestigoIni, "el testigo perdio NAT sin actuar");
    }

    function invariant_testigo_no_pierde_comisiones() public view {
        assertGe(pool.fAssetFeesOf(TESTIGO) + 1, feesTestigoIni, "el testigo perdio comisiones sin actuar");
    }

    function invariant_solvencia() public view {
        assertGe(wNat.balanceOf(address(pool)), pool.totalCollateral(), "wNat < totalCollateral");
        assertGe(fa.balanceOf(address(pool)), pool.totalFAssetFees(), "fAsset < totalFAssetFees");
    }

    function invariant_deuda_cuadra() public view {
        address[] memory a = h.actores();
        int256 suma = pool.fAssetFeeDebtOf(TESTIGO) + pool.fAssetFeeDebtOf(AGENTV);
        for (uint256 i = 0; i < a.length; i++) suma += pool.fAssetFeeDebtOf(a[i]);
        assertEq(suma, pool.totalFAssetFeeDebt(), "suma de deudas != totalFAssetFeeDebt");
    }

    function afterInvariant() public view {
        // exitos reales (para saber que el fuzz no se queda en reversiones)
        require(h.exitos("enter()") > 0, "enter nunca funciono");
        require(h.exitos("exit(uint256)") > 0, "exit nunca funciono");
    }

    /// las comisiones que el contrato dice deber a cada uno caben en lo que tiene
    function invariant_comisiones_pagables() public view {
        address[] memory a = h.actores();
        uint256 suma = pool.fAssetFeesOf(TESTIGO);
        for (uint256 i = 0; i < a.length; i++) suma += pool.fAssetFeesOf(a[i]);
        assertLe(suma, pool.totalFAssetFees() + a.length + 1, "se deben mas comisiones de las que hay");
    }
}
