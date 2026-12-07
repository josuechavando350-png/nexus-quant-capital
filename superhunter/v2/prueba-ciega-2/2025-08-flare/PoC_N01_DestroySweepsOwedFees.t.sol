// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

import {Test} from "forge-std/Test.sol";
import {CollateralPool} from "../../contracts/collateralPool/implementation/CollateralPool.sol";
import {CollateralPoolToken} from "../../contracts/collateralPool/implementation/CollateralPoolToken.sol";
import {FAsset} from "../../contracts/fassetToken/implementation/FAsset.sol";
import {FAssetProxy} from "../../contracts/fassetToken/implementation/FAssetProxy.sol";
import {AssetManagerMock} from "../../contracts/assetManager/mock/AssetManagerMock.sol";
import {WNatMock} from "../../contracts/flareSmartContracts/mock/WNatMock.sol";

// N-01: CollateralPool.exit() no paga las comisiones en FAsset; deja al usuario con deuda negativa
// (comisiones que se le deben y que sigue contando totalFAssetFees). Cuando el agente destruye el pool
// (destroyAgent -> CollateralPool.destroy), destroy() trata TODO fAsset.balanceOf(pool) como "untracked"
// y se lo manda al recipient del agente, incluidas las comisiones que se le deben a ex-proveedores.
//
// Correr: forge test --match-path test-forge/nexus/PoC_N01_DestroySweepsOwedFees.t.sol -vv
contract PoC_N01_DestroySweepsOwedFees is Test {
    CollateralPool pool;
    CollateralPoolToken token;
    FAsset fAsset;
    AssetManagerMock am;
    WNatMock wNat;

    address agentVault = makeAddr("agentVault");
    address agentRecipient = makeAddr("agentRecipient");
    address alice = makeAddr("alice");

    function setUp() public {
        wNat = new WNatMock(makeAddr("governance"), "wNative", "wNat");
        am = new AssetManagerMock(wNat);
        FAsset impl = new FAsset();
        fAsset = FAsset(address(new FAssetProxy(address(impl), "fXRP", "FXRP", "XRP", "XRP", 6)));
        fAsset.setAssetManager(address(am));
        pool = new CollateralPool(agentVault, address(am), address(fAsset), 12000);
        token = new CollateralPoolToken(address(pool), "FCPT", "FCPT");
        vm.prank(address(am));
        pool.setPoolToken(address(token));
        am.registerFAssetForCollateralPool(fAsset);
        am.setCheckForValidAgentVaultAddress(false);
        // el agente ya no respalda nada (requisito para announceDestroyAgent / destroyAgent)
        am.setFAssetsBackedByPool(0);
    }

    function test_destroySweepsFeesOwedToExitedProviders() public {
        // agente y alice entran con 100 NAT cada uno
        vm.deal(agentVault, 100 ether);
        vm.prank(agentVault);
        pool.enter{value: 100 ether}();
        vm.deal(alice, 100 ether);
        vm.prank(alice);
        pool.enter{value: 100 ether}();

        // el asset manager deposita 10 FXRP de comisiones al pool (minting fee / redemption pool fee)
        vm.startPrank(address(am));
        fAsset.mint(address(pool), 10e6);
        pool.fAssetFeeDeposited(10e6);
        vm.stopPrank();

        assertEq(pool.fAssetFeesOf(alice), 5e6, "alice tiene 5 FXRP de comisiones");

        // alice sale del pool (exit no le paga las comisiones: quedan como deuda negativa)
        uint256 aliceTokens = token.balanceOf(alice);
        vm.prank(alice);
        pool.exit(aliceTokens);
        assertEq(token.balanceOf(alice), 0);
        assertEq(pool.fAssetFeeDebtOf(alice), -5e6, "deuda negativa = comisiones que se le deben");
        assertEq(pool.fAssetFeesOf(alice), 5e6, "alice todavia puede reclamar 5 FXRP");

        // el agente retira sus comisiones y sale (como hace antes de destroyAgent)
        vm.startPrank(agentVault);
        pool.withdrawFees(pool.fAssetFeesOf(agentVault));
        pool.exit(token.balanceOf(agentVault));
        vm.stopPrank();
        assertEq(token.totalSupply(), 0);
        assertEq(pool.totalFAssetFees(), 5e6, "el pool aun registra 5 FXRP que le debe a alice");

        // destroyAgent -> CollateralPool.destroy(recipient del agente)
        am.callFunctionAt(address(pool), abi.encodeCall(CollateralPool.destroy, (payable(agentRecipient))));

        // las comisiones de alice terminaron en manos del agente
        assertEq(fAsset.balanceOf(agentRecipient), 5e6, "el agente se llevo las comisiones de alice");
        assertEq(fAsset.balanceOf(address(pool)), 0);

        // alice ya no puede cobrar lo que el contrato dice que le debe
        vm.prank(alice);
        vm.expectRevert();
        pool.withdrawFees(5e6);
        assertEq(fAsset.balanceOf(alice), 0, "alice perdio sus comisiones");
    }
}
