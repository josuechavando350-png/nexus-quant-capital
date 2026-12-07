// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.35;

import {BasePerpTest} from "../../perps/BasePerpTest.sol";
import {MockSettlementToken} from "../../utils/MockSettlementToken.sol";
import {CfdEngine} from "@plether/perps/CfdEngine.sol";
import {CfdTypes} from "@plether/perps/CfdTypes.sol";
import {HousePool} from "@plether/perps/HousePool.sol";
import {MarginClearinghouse} from "@plether/perps/MarginClearinghouse.sol";
import {ICfdEngineTypes} from "@plether/perps/interfaces/ICfdEngineTypes.sol";
import {Test, console2} from "forge-std/Test.sol";

/// @notice SUPERHUNTER pasada 2: engine-level trading handler. Actors open/close/addMargin/withdraw/settle claims and
///         liquidate each other (a separate keeper address belongs to the same attacker set). In fixed-price mode every
///         trade executes at the same price, so any increase in aggregate trader equity is value taken from LPs or the
///         treasury without a counterparty move.
contract NexusTradeHandler is Test {

    MockSettlementToken internal token;
    CfdEngine internal engine;
    MarginClearinghouse internal ch;
    HousePool internal pool;
    address internal router;
    bool public fixedPrice;
    uint256 public price = 1e8;
    uint256 public constant CAP = 2e8;
    uint256 internal constant Q = 1e20;

    address[4] internal actors;
    address public constant KEEPER = address(0xBEEF0001);
    address public constant TREASURY = address(0xFEE50001);
    uint256 public minted;
    int256 public ghostPriceDelta;
    mapping(bytes32 => uint256) public ok;
    mapping(bytes32 => uint256) public fail;

    constructor(MockSettlementToken t, CfdEngine e, MarginClearinghouse c, HousePool p, address r, bool fixed_) {
        token = t;
        engine = e;
        ch = c;
        pool = p;
        router = r;
        fixedPrice = fixed_;
        actors[0] = address(0xA11CE);
        actors[1] = address(0xB0B);
        actors[2] = address(0xCA401);
        actors[3] = address(0xD4E);
    }

    function actorAt(uint256 i) external view returns (address) {
        return i == 4 ? KEEPER : actors[i];
    }

    function _now() internal view returns (uint256) {
        return vm.getBlockTimestamp();
    }

    function _refreshMark() internal {
        uint64 t = uint64(_now());
        if (t < engine.lastMarkTime()) return;
        vm.prank(router);
        try engine.updateMarkPrice(price, t) {} catch {}
    }

    function _fund(address a, uint256 amt) internal {
        if (amt == 0) return;
        token.mint(a, amt);
        minted += amt;
        vm.startPrank(a);
        token.approve(address(ch), amt);
        ch.deposit(a, amt);
        vm.stopPrank();
    }

    function deposit(uint256 who, uint256 amt) external {
        address a = actors[who % 4];
        amt = bound(amt, 1e6, 300_000e6);
        try this.depositExt(a, amt) {
            ok["deposit"]++;
        } catch {
            fail["deposit"]++;
        }
    }

    function depositExt(address a, uint256 amt) external {
        require(msg.sender == address(this));
        _fund(a, amt);
    }

    function _pos(address a) internal view returns (uint256 size, CfdTypes.Side side) {
        (size,,,, side,,) = engine.positions(a);
    }

    function open(uint256 who, bool long, uint256 lots, uint256 marginBps) external {
        address a = actors[who % 4];
        (uint256 size, CfdTypes.Side side) = _pos(a);
        CfdTypes.Side s = size > 0 ? side : (long ? CfdTypes.Side.LONG : CfdTypes.Side.SHORT);
        lots = bound(lots, 1, 4000);
        marginBps = bound(marginBps, 150, fixedPrice ? 6000 : 1200);
        uint256 notional = lots * price; // 6-decimal atoms
        uint256 margin = notional * marginBps / 10_000 + 2e6;
        uint256 freeBal = ch.getFreeBuyingPowerAssets(a);
        if (freeBal < margin + notional / 50 + 5e6) _fund(a, margin + notional / 50 + 5e6 - freeBal);
        uint256 t = _now();
        uint256 depth = pool.totalAssets();
        vm.prank(router);
        try engine.processOrderTyped(
            CfdTypes.Order({
                account: a,
                sizeDelta: lots * Q,
                marginDelta: margin,
                targetPrice: price,
                commitTime: uint64(t),
                commitBlock: uint64(block.number),
                orderId: 0,
                side: s,
                isClose: false
            }),
            price,
            depth,
            uint64(t)
        ) {
            ok["open"]++;
        } catch {
            fail["open"]++;
        }
    }

    function close(uint256 who, uint256 frac) external {
        address a = actors[who % 4];
        (uint256 size, CfdTypes.Side side) = _pos(a);
        if (size == 0) return;
        uint256 lots = size / Q;
        uint256 closeLots = frac % 3 == 0 ? lots : bound(frac, 1, lots);
        uint256 t = _now();
        uint256 depth = pool.totalAssets();
        vm.prank(router);
        try engine.processOrderTyped(
            CfdTypes.Order({
                account: a,
                sizeDelta: closeLots * Q,
                marginDelta: 0,
                targetPrice: 0,
                commitTime: uint64(t),
                commitBlock: uint64(block.number),
                orderId: 0,
                side: side,
                isClose: true
            }),
            price,
            depth,
            uint64(t)
        ) {
            ok[closeLots == lots ? bytes32("closeFull") : bytes32("closePartial")]++;
        } catch {
            fail["close"]++;
        }
    }

    function addMargin(uint256 who, uint256 amt) external {
        address a = actors[who % 4];
        uint256 freeBal = ch.getFreeBuyingPowerAssets(a);
        if (freeBal == 0) return;
        amt = bound(amt, 1, freeBal);
        vm.prank(a);
        try engine.addMargin(a, amt) {
            ok["addMargin"]++;
        } catch {
            fail["addMargin"]++;
        }
    }

    function withdraw(uint256 who, uint256 amt) external {
        address a = who % 5 == 4 ? KEEPER : actors[who % 4];
        _refreshMark();
        uint256 freeBal = ch.getFreeBuyingPowerAssets(a);
        if (freeBal == 0) return;
        amt = bound(amt, 1, freeBal);
        vm.prank(a);
        try ch.withdraw(a, amt) {
            ok["withdraw"]++;
        } catch {
            fail["withdraw"]++;
        }
    }

    function settleClaim(uint256 who) external {
        address a = who % 5 == 4 ? KEEPER : actors[who % 4];
        if (engine.traderClaimBalanceAssets(a) == 0) return;
        vm.prank(a);
        try engine.settleTraderClaim(a) {
            ok["settleClaim"]++;
        } catch {
            fail["settleClaim"]++;
        }
    }

    function liquidate(uint256 who) external {
        address a = actors[who % 4];
        (uint256 size,) = _pos(a);
        if (size == 0) return;
        uint256 t = _now();
        if (t < engine.lastMarkTime()) return;
        uint256 depth = pool.totalAssets();
        vm.prank(router);
        try engine.liquidatePosition(a, price, depth, uint64(t), KEEPER) {
            ok["liquidate"]++;
        } catch {
            fail["liquidate"]++;
        }
    }

    function warp(uint256 secs) external {
        secs = bound(secs, 1, 3 days);
        vm.warp(_now() + secs);
        vm.roll(block.number + 1);
        _refreshMark();
        ok["warp"]++;
    }

    function setPrice(uint256 p) external {
        if (fixedPrice) return;
        // Moves of up to +-25% per step, kept inside (0, CAP].
        uint256 lo = price * 75 / 100;
        uint256 hi = price * 125 / 100;
        if (hi > CAP) hi = CAP;
        if (lo == 0) lo = 1;
        int256 e0 = cappedEquitySum();
        price = bound(p, lo, hi);
        vm.warp(_now() + 1);
        vm.roll(block.number + 1);
        _refreshMark();
        ghostPriceDelta += cappedEquitySum() - e0;
        ok["setPrice"]++;
    }

    function checkpoint() external {
        engine.checkpointCarryIndexes();
    }

    // ---------- views used by invariants ----------

    function traderEquitySum() public view returns (int256 total) {
        uint256 mark = engine.lastMarkPrice();
        for (uint256 i; i < 5; ++i) {
            address a = i == 4 ? KEEPER : actors[i];
            total += int256(token.balanceOf(a) + ch.balanceAssets(a) + engine.traderClaimBalanceAssets(a));
            total -= int256(ch.vpiRebateReserveAssets(a));
            (uint256 size,,,, CfdTypes.Side side,,) = engine.positions(a);
            if (size > 0) {
                uint256 lots = size / Q;
                uint256 entry = engine.positionEntryCostAssetAtoms(a);
                int256 exitValue = int256(lots * mark);
                total += side == CfdTypes.Side.LONG ? int256(entry) - exitValue : exitValue - int256(entry);
            }
        }
    }

    /// @dev Like traderEquitySum but each open position's price loss is capped at its collectible pledge+claim, which
    ///      is exactly what the protocol can take from it. Changes to this sum that are not caused by a mark move are
    ///      value transfers between traders and LPs/treasury that a trader controls.
    function cappedEquitySum() public view returns (int256 total) {
        uint256 mark = engine.lastMarkPrice();
        for (uint256 i; i < 5; ++i) {
            address a = i == 4 ? KEEPER : actors[i];
            total += int256(token.balanceOf(a) + ch.balanceAssets(a) + engine.traderClaimBalanceAssets(a));
            total -= int256(ch.vpiRebateReserveAssets(a));
            (uint256 size,,,, CfdTypes.Side side,,) = engine.positions(a);
            if (size > 0) {
                uint256 lots = size / Q;
                uint256 entry = engine.positionEntryCostAssetAtoms(a);
                int256 exitValue = int256(lots * mark);
                int256 pnl = side == CfdTypes.Side.LONG ? int256(entry) - exitValue : exitValue - int256(entry);
                int256 k = int256(ch.pnlPledgeAssets(a) + engine.traderClaimBalanceAssets(a));
                total += pnl < -k ? -k : pnl;
            }
        }
    }

    function custodySum() public view returns (uint256 s) {
        for (uint256 i; i < 4; ++i) {
            s += ch.balanceAssets(actors[i]);
        }
        s += ch.balanceAssets(KEEPER) + ch.balanceAssets(TREASURY);
    }

    function claimSum() public view returns (uint256 s) {
        for (uint256 i; i < 4; ++i) {
            s += engine.traderClaimBalanceAssets(actors[i]);
        }
        s += engine.traderClaimBalanceAssets(KEEPER);
    }

    function bruteTerminalDelta(uint256 mark) public view returns (int256 d) {
        for (uint256 i; i < 4; ++i) {
            address a = actors[i];
            (uint256 size,,,, CfdTypes.Side side,,) = engine.positions(a);
            if (size == 0) continue;
            uint256 lots = size / Q;
            uint256 entry = engine.positionEntryCostAssetAtoms(a);
            int256 lpDelta = side == CfdTypes.Side.LONG ? int256(lots * mark) - int256(entry) : int256(entry) - int256(lots * mark);
            int256 cap = int256(ch.pnlPledgeAssets(a) + engine.traderClaimBalanceAssets(a));
            d += lpDelta < cap ? lpDelta : cap;
        }
    }

}

abstract contract NexusTradeBase is BasePerpTest {

    NexusTradeHandler internal h;

    function _riskParams() internal pure override returns (CfdTypes.RiskParams memory) {
        return CfdTypes.RiskParams({
            vpiFactor: 0.05e18,
            maxSkewRatio: 0.4e18,
            maintMarginBps: 100,
            initMarginBps: 150,
            fadMarginBps: 300,
            baseCarryBps: 2000,
            minBountyAssets: 1e6,
            bountyBps: 10,
            keeperShareBps: 5000,
            protocolShareBps: 2000
        });
    }

    function _fixed() internal pure virtual returns (bool);

    function setUp() public override {
        super.setUp();
        vm.prank(address(router));
        engine.updateMarkPrice(1e8, uint64(vm.getBlockTimestamp()));
        h = new NexusTradeHandler(settlementToken, engine, clearinghouse, pool, address(router), _fixed());
        targetContract(address(h));
        bytes4[] memory sel = new bytes4[](10);
        sel[0] = h.deposit.selector;
        sel[1] = h.open.selector;
        sel[2] = h.close.selector;
        sel[3] = h.addMargin.selector;
        sel[4] = h.withdraw.selector;
        sel[5] = h.settleClaim.selector;
        sel[6] = h.liquidate.selector;
        sel[7] = h.warp.selector;
        sel[8] = h.setPrice.selector;
        sel[9] = h.checkpoint.selector;
        targetSelector(FuzzSelector({addr: address(h), selectors: sel}));
    }

    function invariant_custodyMatchesLedger() public view {
        assertEq(settlementToken.balanceOf(address(clearinghouse)), h.custodySum(), "clearinghouse custody != ledger");
    }

    function invariant_claimsAggregate() public view {
        assertEq(h.claimSum(), engine.totalTraderClaimBalanceAssets(), "claims aggregate");
    }

    function invariant_poolBacked() public view {
        assertGe(settlementToken.balanceOf(address(pool)), pool.accountedAssets(), "pool raw < accounted");
    }

    function invariant_terminalBookMatchesBruteForce() public view {
        ICfdEngineTypes.TerminalNavSnapshot memory s = engine.terminalNavSnapshot();
        if (!s.hasOpenPositions) return;
        assertEq(s.terminalLpPriceDeltaAssets, h.bruteTerminalDelta(s.markPrice), "terminal book != brute force");
    }

    function afterInvariant() public view virtual {
        console2.log("open ok/fail", h.ok("open"), h.fail("open"));
        console2.log("closeFull/closePartial/closeFail", h.ok("closeFull"), h.ok("closePartial"), h.fail("close"));
        console2.log("liq ok/fail", h.ok("liquidate"), h.fail("liquidate"));
        console2.log("addMargin/withdraw/settleClaim", h.ok("addMargin"), h.ok("withdraw"), h.ok("settleClaim"));
        console2.log("withdraw fail / settle fail", h.fail("withdraw"), h.fail("settleClaim"));
    }

}

/// @notice Fixed price: aggregate attacker equity (wallet + clearinghouse - VPI reserve + claims + uPnL) can never
///         exceed what was deposited, because there is no price move to pay them.
contract NexusTradeFixedPriceTest is NexusTradeBase {

    function _fixed() internal pure override returns (bool) {
        return true;
    }

    function invariant_noFreeLunchAtFixedPrice() public view {
        assertLe(h.traderEquitySum(), int256(h.minted()), "traders extracted value at a fixed price");
    }

}

/// @notice Moving price: structural invariants plus "no free lunch net of mark moves": the attacker set's equity, with
///         each open loss capped at what is collectible, may only rise because the mark moved.
contract NexusTradeMovingPriceTest is NexusTradeBase {

    function _fixed() internal pure override returns (bool) {
        return false;
    }

    function invariant_noFreeLunchNetOfMarkMoves() public view {
        assertLe(h.cappedEquitySum() - h.ghostPriceDelta(), int256(h.minted()), "traders gained beyond mark moves");
    }

}

/// @notice Same as the moving-price suite with a thin pool, so profitable closes create trader claims and the
///         degraded-mode latch can trip.
contract NexusTradeThinPoolTest is NexusTradeBase {

    function _fixed() internal pure override returns (bool) {
        return false;
    }

    function _initialJuniorDeposit() internal pure override returns (uint256) {
        return 40_000e6;
    }

    function invariant_noFreeLunchNetOfMarkMoves() public view {
        assertLe(h.cappedEquitySum() - h.ghostPriceDelta(), int256(h.minted()), "traders gained beyond mark moves");
    }

    function afterInvariant() public view override {
        super.afterInvariant();
        console2.log("claims outstanding / degraded", engine.totalTraderClaimBalanceAssets(), engine.degradedMode() ? 1 : 0);
    }

}
