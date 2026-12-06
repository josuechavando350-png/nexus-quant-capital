// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.30;

/* Prueba ciega NEXUS SUPERHUNTER — Covenant (Code4rena 2025-10).
   Pregunta del README: ¿alguien puede, con mint / swap / redeem, sacar más base de la que metió?
   Regla: un ciclo atómico (mismo bloque, mismo precio) nunca devuelve más base de la que entró. */

import "forge-std/Test.sol";
import {Covenant, MarketId, MarketParams, SynthTokens} from "../../src/Covenant.sol";
import {LatentSwapLEX} from "../../src/lex/latentswap/LatentSwapLEX.sol";
import {FixedPoint} from "../../src/lex/latentswap/libraries/FixedPoint.sol";
import {AssetType, SwapParams, RedeemParams, MintParams} from "../../src/interfaces/ICovenant.sol";
import {ILiquidExchangeModel} from "../../src/interfaces/ILiquidExchangeModel.sol";
import {MockOracle} from "../mocks/MockOracle.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {LatentSwapLib} from "../../src/periphery/libraries/LatentSwapLib.sol";
import {IERC20} from "@openzeppelin/token/ERC20/IERC20.sol";

contract CovHandler is Test {
    Covenant public c; MarketId public id; MarketParams public mp; MockERC20 public base; SynthTokens public st;
    uint256 public maxProfit;
    constructor(Covenant _c, MarketId _id, MarketParams memory _mp, MockERC20 _b, SynthTokens memory _st) { c = _c; id = _id; mp = _mp; base = _b; st = _st; }

    function _swap(AssetType i, AssetType o, uint256 amt) internal {
        if (amt == 0) return;
        try c.swap(SwapParams({marketId: id, marketParams: mp, assetIn: i, assetOut: o, to: address(this), amountSpecified: amt, amountLimit: 0, isExactIn: true, data: "", msgValue: 0})) {} catch {}
    }

    function cycle(uint96 amt, uint16 f1, uint8 route) external {
        uint256 x = bound(amt, 1e12, 50e18);
        base.mint(address(this), x);
        uint256 b0 = base.balanceOf(address(this));
        base.approve(address(c), type(uint256).max);
        try c.mint(MintParams({marketId: id, marketParams: mp, baseAmountIn: x, to: address(this), minATokenAmountOut: 0, minZTokenAmountOut: 0, data: "", msgValue: 0})) {} catch { return; }
        uint256 a = IERC20(address(st.aToken)).balanceOf(address(this));
        uint256 z = IERC20(address(st.zToken)).balanceOf(address(this));
        uint256 frac = bound(f1, 0, 10000);
        if (route % 3 == 1) _swap(AssetType.DEBT, AssetType.LEVERAGE, a * frac / 10000);
        else if (route % 3 == 2) _swap(AssetType.LEVERAGE, AssetType.DEBT, z * frac / 10000);
        a = IERC20(address(st.aToken)).balanceOf(address(this));
        z = IERC20(address(st.zToken)).balanceOf(address(this));
        try c.redeem(RedeemParams({marketId: id, marketParams: mp, aTokenAmountIn: a, zTokenAmountIn: z, to: address(this), minAmountOut: 0, data: "", msgValue: 0})) {} catch {
            _swap(AssetType.DEBT, AssetType.BASE, a);
            _swap(AssetType.LEVERAGE, AssetType.BASE, z);
        }
        // lo que sobre, a base
        _swap(AssetType.DEBT, AssetType.BASE, IERC20(address(st.aToken)).balanceOf(address(this)));
        _swap(AssetType.LEVERAGE, AssetType.BASE, IERC20(address(st.zToken)).balanceOf(address(this)));
        uint256 b1 = base.balanceOf(address(this));
        if (b1 > b0 && b1 - b0 > maxProfit) maxProfit = b1 - b0;
        // limpiar para el siguiente ciclo
        base.burn(address(this), b1);
    }
    function wait(uint32 s) external { vm.warp(block.timestamp + bound(s, 1, 3 days)); }
}

contract CovRoundTripSuite is Test {
    uint160 internal constant P_MAX = uint160((1095445 * FixedPoint.Q96) / 1000000);
    uint160 internal constant P_MIN = uint160(FixedPoint.Q192 / P_MAX);
    CovHandler h;

    function setUp() public {
        address oracle = address(new MockOracle(address(this)));
        MockERC20 base = new MockERC20(address(this), "B", "B", 18);
        MockERC20 quote = new MockERC20(address(this), "Q", "Q", 18);
        Covenant c = new Covenant(address(this));
        LatentSwapLEX lex = new LatentSwapLEX(address(this), address(c), P_MAX, P_MIN,
            LatentSwapLib.getSqrtPriceFromLTVX96(P_MIN, P_MAX, 9500), LatentSwapLib.getSqrtPriceFromLTVX96(P_MIN, P_MAX, 9999),
            5012540000000000, 30 days, 0);
        c.setEnabledLEX(address(lex), true);
        c.setEnabledCurator(oracle, true);
        MarketParams memory mp = MarketParams({baseToken: address(base), quoteToken: address(quote), curator: oracle, lex: address(lex)});
        MarketId id = c.createMarket(mp, hex"");
        SynthTokens memory st = ILiquidExchangeModel(address(lex)).getSynthTokens(id);
        // liquidez honesta
        base.mint(address(this), 1000e18);
        base.approve(address(c), type(uint256).max);
        c.mint(MintParams({marketId: id, marketParams: mp, baseAmountIn: 1000e18, to: address(this), minATokenAmountOut: 0, minZTokenAmountOut: 0, data: "", msgValue: 0}));
        h = new CovHandler(c, id, mp, base, st);
        targetContract(address(h));
    }

    function invariant_ciclo_atomico_no_da_ganancia() public view {
        require(h.maxProfit() <= 10, "ciclo mint/swap/redeem saca mas base de la que metio");
    }
}
