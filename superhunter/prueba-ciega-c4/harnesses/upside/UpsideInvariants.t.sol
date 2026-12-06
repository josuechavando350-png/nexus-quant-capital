// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/* Prueba ciega NEXUS SUPERHUNTER — Upside (Code4rena 2025-05).
   Invariantes del README: reservas actualizadas en cada swap, las ventas nunca bajan de INITIAL_LIQUIDITY_RESERVES,
   y las comisiones se acumulan aparte (solvencia). Más una regla económica: comprar y vender de inmediato
   nunca deja ganancia. */

import {Test} from "forge-std/Test.sol";
import {UpsideProtocol} from "../contracts/UpsideProtocol.sol";
import {UpsideStakingStub} from "../contracts/UpsideStakingStub.sol";
import {USDCMock} from "../contracts/mock/USDCMock.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract UpHandler is Test {
    UpsideProtocol public p;
    USDCMock public usdc;
    address public coin;
    address public deployer;
    address[3] public actors = [address(0xA1), address(0xB2), address(0xC3)];
    uint256 public maxRoundTripProfit;

    constructor(UpsideProtocol _p, USDCMock _u, address _coin, address _dep) { p = _p; usdc = _u; coin = _coin; deployer = _dep; }

    function buy(uint8 i, uint64 amt) external {
        address a = actors[i % 3];
        uint256 x = bound(amt, 1, 5e12);
        usdc.mint(a, x);
        vm.startPrank(a);
        usdc.approve(address(p), x);
        try p.swap(coin, true, x, 0, a) {} catch {}
        vm.stopPrank();
    }
    function sell(uint8 i, uint16 pct) external {
        address a = actors[i % 3];
        uint256 b = IERC20(coin).balanceOf(a);
        if (b == 0) return;
        uint256 x = (b * bound(pct, 1, 100)) / 100;
        if (x == 0) x = b;
        vm.startPrank(a);
        IERC20(coin).approve(address(p), x);
        try p.swap(coin, false, x, 0, a) {} catch {}
        vm.stopPrank();
    }
    function roundTrip(uint8 i, uint64 amt) external {
        address a = actors[i % 3];
        uint256 x = bound(amt, 1, 5e12);
        usdc.mint(a, x);
        uint256 u0 = usdc.balanceOf(a);
        uint256 c0 = IERC20(coin).balanceOf(a);
        vm.startPrank(a);
        usdc.approve(address(p), x);
        try p.swap(coin, true, x, 0, a) {} catch { vm.stopPrank(); return; }
        uint256 got = IERC20(coin).balanceOf(a) - c0;
        if (got == 0) { vm.stopPrank(); return; }
        IERC20(coin).approve(address(p), got);
        try p.swap(coin, false, got, 0, a) {} catch { vm.stopPrank(); return; }
        vm.stopPrank();
        uint256 u1 = usdc.balanceOf(a);
        if (u1 > u0 && u1 - u0 > maxRoundTripProfit) maxRoundTripProfit = u1 - u0;
    }
    function wait(uint32 s) external { vm.warp(block.timestamp + bound(s, 1, 3 days)); }
    function claimDeployer() external { vm.prank(deployer); try p.claimDeployerFees(coin, deployer) {} catch {} }
}

contract UpsideSuite is Test {
    UpsideProtocol p;
    USDCMock usdc;
    UpsideStakingStub st;
    UpHandler h;
    address coin;
    address deployer = address(0xDE);

    function setUp() public {
        p = new UpsideProtocol(address(this));
        usdc = new USDCMock();
        st = new UpsideStakingStub(address(this));
        p.init(address(usdc));
        p.setStakingContractAddress(address(st));
        st.setFeeDestinationAddress(address(0xFEE));
        p.setFeeInfo(UpsideProtocol.FeeInfo({
            tokenizeFeeDestinationAddress: address(this), swapFeeDecayInterval: 3600, tokenizeFeeEnabled: false,
            swapFeeStartingBp: 500, swapFeeDecayBp: 100, swapFeeFinalBp: 0, swapFeeSellBp: 100, swapFeeDeployerBp: 5000
        }));
        vm.prank(deployer);
        coin = p.tokenize("https://x.com/nexus/1", address(0));
        h = new UpHandler(p, usdc, coin, deployer);
        targetContract(address(h));
    }

    function invariant_solvencia_usdc() public view {
        (, , uint256 L, , ) = p.metaCoinInfoMap(coin);
        require(L >= p.INITIAL_LIQUIDITY_RESERVES(), "reserva bajo el minimo");
        require(usdc.balanceOf(address(p)) >= (L - p.INITIAL_LIQUIDITY_RESERVES()) + p.claimableProtocolFees(), "usdc insolvente");
    }
    function invariant_solvencia_metacoin() public view {
        (, , , uint256 M, ) = p.metaCoinInfoMap(coin);
        require(IERC20(coin).balanceOf(address(p)) >= M + p.claimableDeployerFees(coin, deployer), "metacoin insolvente");
    }
    function invariant_sin_ganancia_en_ida_y_vuelta() public view {
        require(h.maxRoundTripProfit() == 0, "comprar y vender da ganancia");
    }
}
