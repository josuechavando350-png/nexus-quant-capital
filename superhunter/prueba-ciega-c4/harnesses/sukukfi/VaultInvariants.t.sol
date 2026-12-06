// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/* Prueba ciega NEXUS SUPERHUNTER — SukukFi (Code4rena 2025-11), capa de inversión.
   Invariantes del README: reservas respaldadas (#9), Pending→Claimable→Claimed sin saltos ni doble cobro (#8, #12)
   y contabilidad interna consistente (totales = suma por usuario, acciones que custodia la bóveda). */

import {Test} from "forge-std/Test.sol";
import {ERC7575VaultUpgradeable} from "../../src/ERC7575VaultUpgradeable.sol";
import {ShareTokenUpgradeable} from "../../src/ShareTokenUpgradeable.sol";
import {WERC7575ShareToken} from "../../src/WERC7575ShareToken.sol";
import {WERC7575Vault} from "../../src/WERC7575Vault.sol";
import {MockAsset} from "../MockAsset.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IVaultMetrics} from "../../src/interfaces/IVaultMetrics.sol";

contract VaultHandler is Test {
    ERC7575VaultUpgradeable public v;
    ShareTokenUpgradeable public s;
    MockAsset public a;
    address public im;
    address[3] public users;

    constructor(ERC7575VaultUpgradeable _v, ShareTokenUpgradeable _s, MockAsset _a, address _im, address[3] memory _u) {
        v = _v; s = _s; a = _a; im = _im; users = _u;
    }

    function requestDeposit(uint8 i, uint96 amt) external {
        address u = users[i % 3];
        uint256 x = bound(amt, 1e18, 1e24);
        vm.prank(u);
        try v.requestDeposit(x, u, u) {} catch {}
    }
    function fulfillDeposit(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        uint256 p = v.pendingDepositRequest(0, u);
        if (p == 0) return;
        uint256 x = (p * bound(pct, 1, 100)) / 100;
        if (x == 0) x = p;
        vm.prank(im);
        try v.fulfillDeposit(u, x) {} catch {}
    }
    function claimDepositAssets(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        (, uint256 ca) = _claimableDeposit(u);
        if (ca == 0) return;
        uint256 x = (ca * bound(pct, 1, 100)) / 100;
        if (x == 0) x = ca;
        vm.prank(u);
        try v.deposit(x, u, u) {} catch {}
    }
    function claimDepositShares(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        (uint256 cs, ) = _claimableDeposit(u);
        if (cs == 0) return;
        uint256 x = (cs * bound(pct, 1, 100)) / 100;
        if (x == 0) x = cs;
        vm.prank(u);
        try v.mint(x, u, u) {} catch {}
    }
    function requestRedeem(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        uint256 b = s.balanceOf(u);
        if (b == 0) return;
        uint256 x = (b * bound(pct, 1, 100)) / 100;
        if (x == 0) x = b;
        vm.prank(u);
        try v.requestRedeem(x, u, u) {} catch {}
    }
    function fulfillRedeem(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        uint256 p = v.pendingRedeemRequest(0, u);
        if (p == 0) return;
        uint256 x = (p * bound(pct, 1, 100)) / 100;
        if (x == 0) x = p;
        vm.prank(im);
        try v.fulfillRedeem(u, x) {} catch {}
    }
    function redeem(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        uint256 cs = v.claimableRedeemRequest(0, u);
        if (cs == 0) return;
        uint256 x = (cs * bound(pct, 1, 100)) / 100;
        if (x == 0) x = cs;
        vm.prank(u);
        try v.redeem(x, u, u) {} catch {}
    }
    function withdraw(uint8 i, uint16 pct) external {
        address u = users[i % 3];
        uint256 ma = v.maxWithdraw(u);
        if (ma == 0) return;
        uint256 x = (ma * bound(pct, 1, 100)) / 100;
        if (x == 0) x = ma;
        vm.prank(u);
        try v.withdraw(x, u, u) {} catch {}
    }
    function cancelDeposit(uint8 i) external { address u = users[i % 3]; vm.prank(u); try v.cancelDepositRequest(0, u) {} catch {} }
    function fulfillCancelDeposit(uint8 i) external { vm.prank(im); try v.fulfillCancelDepositRequest(users[i % 3]) {} catch {} }
    function claimCancelDeposit(uint8 i) external { address u = users[i % 3]; vm.prank(u); try v.claimCancelDepositRequest(0, u, u) {} catch {} }
    function cancelRedeem(uint8 i) external { address u = users[i % 3]; vm.prank(u); try v.cancelRedeemRequest(0, u) {} catch {} }
    function fulfillCancelRedeem(uint8 i) external { vm.prank(im); try v.fulfillCancelRedeemRequest(users[i % 3]) {} catch {} }
    function claimCancelRedeem(uint8 i) external { address u = users[i % 3]; vm.prank(u); try v.claimCancelRedeemRequest(0, u, u) {} catch {} }
    function invest(uint16 pct) external {
        uint256 t = v.totalAssets();
        if (t == 0) return;
        uint256 x = (t * bound(pct, 1, 100)) / 100;
        if (x == 0) return;
        vm.prank(im);
        try v.investAssets(x) {} catch {}
    }

    function _claimableDeposit(address u) internal view returns (uint256 cs, uint256 ca) {
        cs = v.claimableShares(u);
        ca = v.claimableDepositRequest(0, u);
    }
}

contract SukukVaultSuite is Test {
    ERC7575VaultUpgradeable vault;
    ShareTokenUpgradeable shareToken;
    MockAsset asset;
    WERC7575ShareToken investmentShareToken;
    WERC7575Vault investmentVault;
    VaultHandler h;
    address owner; // el propio contrato de prueba (ityfuzz no aplica prank a los CREATE)
    address validator = address(0x7A11);
    address investmentManager = address(0x1111);
    address[3] users = [address(0xA1), address(0xB2), address(0xC3)];

    function setUp() public {
        owner = address(this);
        asset = new MockAsset();
        investmentShareToken = new WERC7575ShareToken("Investment USD", "iUSD");
        investmentVault = new WERC7575Vault(address(asset), investmentShareToken);
        investmentShareToken.registerVault(address(asset), address(investmentVault));
        investmentShareToken.setValidator(validator);
        investmentShareToken.setKycAdmin(validator);
        investmentShareToken.setRevenueAdmin(validator);
        ShareTokenUpgradeable stImpl = new ShareTokenUpgradeable();
        shareToken = ShareTokenUpgradeable(address(new ERC1967Proxy(address(stImpl), abi.encodeWithSelector(ShareTokenUpgradeable.initialize.selector, "S", "S", owner))));
        ERC7575VaultUpgradeable vImpl = new ERC7575VaultUpgradeable();
        vault = ERC7575VaultUpgradeable(address(new ERC1967Proxy(address(vImpl), abi.encodeWithSelector(ERC7575VaultUpgradeable.initialize.selector, IERC20(address(asset)), address(shareToken), owner))));
        shareToken.registerVault(address(asset), address(vault));
        shareToken.setInvestmentManager(investmentManager);
        shareToken.setInvestmentShareToken(address(investmentShareToken));
        vm.prank(validator);
        investmentShareToken.setKycVerified(address(shareToken), true);
        for (uint256 k; k < 3; k++) {
            asset.mint(users[k], 1e26);
            vm.prank(users[k]);
            asset.approve(address(vault), type(uint256).max);
        }
        h = new VaultHandler(vault, shareToken, asset, investmentManager, users);
        targetContract(address(h));
    }

    function invariant_reservas_respaldadas() public view {
        IVaultMetrics.VaultMetrics memory m = vault.getVaultMetrics();
        uint256 reserved = m.totalPendingDepositAssets + m.totalClaimableRedeemAssets + m.totalCancelDepositAssets;
        require(asset.balanceOf(address(vault)) >= reserved, "reservas sin respaldo");
    }

    function invariant_totales_igual_suma_por_usuario() public view {
        IVaultMetrics.VaultMetrics memory m = vault.getVaultMetrics();
        uint256 pend; uint256 cra; uint256 vaultShares;
        for (uint256 k; k < 3; k++) {
            ERC7575VaultUpgradeable.ControllerStatus memory st = vault.getControllerStatus(users[k]);
            pend += st.pendingDepositAssets;
            cra += st.claimableRedeemAssets;
            vaultShares += st.claimableDepositShares + st.pendingRedeemShares + st.claimableRedeemShares
                + vault.claimableCancelRedeemRequest(0, users[k]);
        }
        require(pend == m.totalPendingDepositAssets, "pendientes descuadrados");
        require(cra == m.totalClaimableRedeemAssets, "redenciones descuadradas");
        require(shareToken.balanceOf(address(vault)) >= vaultShares, "la boveda no tiene las acciones que debe");
    }
}
