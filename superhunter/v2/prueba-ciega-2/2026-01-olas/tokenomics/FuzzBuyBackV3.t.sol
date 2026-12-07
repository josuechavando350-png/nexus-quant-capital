// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {mulDiv} from "@prb/math/src/Common.sol";
import {CheckPoolTwapBypassTest, MockToken, IPoolV3, ISwapRouter02} from "./CheckPoolTwapBypass.t.sol";
import {BuyBackBurnerUniswap} from "../../contracts/utils/BuyBackBurnerUniswap.sol";
import {LiquidityManagerETH} from "../../contracts/pol/LiquidityManagerETH.sol";

/// @dev SUPERHUNTER v2 style handler (actors: random traders/attacker + permissionless buy back caller).
contract BuyBackV3Handler is Test {
    MockToken internal olas;
    MockToken internal weth;
    address internal router;
    address internal pool;
    LiquidityManagerETH internal lm;
    BuyBackBurnerUniswap internal bbb;
    uint256 internal clock;

    uint256 public exitos;
    uint256 public violaciones;
    uint256 public peorDesvio;

    constructor(MockToken _olas, MockToken _weth, address _router, address _pool, LiquidityManagerETH _lm,
        BuyBackBurnerUniswap _bbb) {
        (olas, weth, router, pool, lm, bbb) = (_olas, _weth, _router, _pool, _lm, _bbb);
        clock = block.timestamp;
    }

    function h_swap(uint256 amount, bool wethIn) external {
        amount = bound(amount, 1 ether, 3_000_000 ether);
        MockToken tin = wethIn ? weth : olas;
        MockToken tout = wethIn ? olas : weth;
        tin.mint(address(this), amount);
        tin.approve(router, amount);
        try ISwapRouter02(router).exactInputSingle(ISwapRouter02.ExactInputSingleParams({
            tokenIn: address(tin), tokenOut: address(tout), fee: 3000, recipient: address(this), amountIn: amount,
            amountOutMinimum: 0, sqrtPriceLimitX96: 0
        })) {} catch {}
    }

    function h_avanzar(uint256 s) external {
        clock += bound(s, 1, 2 hours);
        vm.warp(clock);
        vm.roll(block.number + 1);
    }

    /// Rule: a permissionless buy back must never execute while spot deviates > 10% from the 30 min TWAP.
    function h_buyBack(uint256 amount) external {
        amount = bound(amount, 1 ether, 50_000 ether);
        weth.mint(address(bbb), amount);
        (uint256 twap,) = lm.getTwapFromOracle(pool);
        (uint160 sqrtP,,,,,,) = IPoolV3(pool).slot0();
        uint256 spot = mulDiv(uint256(sqrtP), uint256(sqrtP), (1 << 64));
        uint256 dev = spot > twap ? mulDiv(spot - twap, 1e18, twap) : mulDiv(twap - spot, 1e18, twap);
        try bbb.buyBack(address(weth), amount, int24(3000)) {
            exitos++;
            if (dev > 1e17) {
                violaciones++;
                if (dev > peorDesvio) peorDesvio = dev;
            }
        } catch {}
    }
}

contract FuzzBuyBackV3 is CheckPoolTwapBypassTest {
    BuyBackV3Handler internal h;

    function setUp() public override {
        super.setUp();
        h = new BuyBackV3Handler(olas, weth, router, pool, liquidityManager, buyBackBurner);
        targetContract(address(h));
    }

    function invariant_buyBackNuncaConPrecioManipulado() public view {
        assertEq(h.violaciones(), 0, "buyBack ejecutado con spot > 10% lejos del TWAP");
    }
}
