// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "forge-std/Test.sol";
import "./NexusBase.t.sol";
import {GrowthHYBR} from "../../contracts/GovernanceHYBR.sol";
import {VotingEscrow} from "../../contracts/VotingEscrow.sol";
import {HYBR} from "../../contracts/HYBR.sol";

/// Handler for gHYBR built from the SUPERHUNTER template rules (round trip, witness, solvency).
contract HandlerGHYBR is Test {
    GrowthHYBR public g;
    HYBR public hybr;
    VotingEscrow public ve;
    address[] public actors;
    uint256 internal constant WEEK = 1800;
    bool public roundTripBroken;
    uint256 public worstLossBps;
    mapping(string => uint256) public calls;

    constructor(GrowthHYBR _g, HYBR _h, VotingEscrow _ve) {
        g = _g;
        hybr = _h;
        ve = _ve;
        actors.push(address(0xB0B0));
        actors.push(address(0xB0B1));
        actors.push(address(0xB0B2));
    }

    function h_deposit(uint256 sA, uint256 amt) external {
        address a = actors[sA % actors.length];
        amt = bound(amt, 1e15, 1e24);
        if (hybr.balanceOf(a) < amt) return;
        vm.startPrank(a);
        hybr.approve(address(g), amt);
        uint256 before = g.balanceOf(a);
        try g.deposit(amt, a) {
            uint256 got = g.balanceOf(a) - before;
            uint256 value = g.calculateAssets(got);
            // ida y vuelta: right after depositing, my shares must be worth what I paid (rounding aside)
            if (value + 1e6 < amt) {
                roundTripBroken = true;
                uint256 bps = ((amt - value) * 10_000) / amt;
                if (bps > worstLossBps) worstLossBps = bps;
            }
            calls["deposit"]++;
        } catch {}
        vm.stopPrank();
    }

    function h_withdraw(uint256 sA, uint256 sh) external {
        address a = actors[sA % actors.length];
        uint256 bal = g.balanceOf(a);
        if (bal == 0) return;
        sh = bound(sh, 1, bal);
        uint256 es = (block.timestamp / WEEK) * WEEK;
        if (block.timestamp < es + g.head_not_withdraw_time()) vm.warp(es + g.head_not_withdraw_time());
        vm.prank(a);
        try g.withdraw(sh) {
            calls["withdraw"]++;
        } catch {}
    }

    function h_penalty(uint256 amt) external {
        amt = bound(amt, 1e15, 1e22);
        hybr.transfer(address(g), amt);
        try g.receivePenaltyReward(amt) {
            calls["penalty"]++;
        } catch {}
    }

    function h_warp(uint256 dt) external {
        vm.warp(block.timestamp + bound(dt, 1, 2 * WEEK));
        vm.roll(block.number + 1);
    }
}

contract NexusFuzzGHYBR is NexusBase {
    HandlerGHYBR h;
    address constant TESTIGO = address(0x7E571C0);
    uint256 testigoInicial;

    function setUp() public override {
        super.setUp();
        h = new HandlerGHYBR(gHybr, hybr, votingEscrow);
        hybr.transfer(address(h), 10_000_000e18);
        hybr.transfer(address(0xB0B0), 5_000_000e18);
        hybr.transfer(address(0xB0B1), 5_000_000e18);
        hybr.transfer(address(0xB0B2), 5_000_000e18);
        // witness deposits first and never acts again
        hybr.transfer(TESTIGO, 1_000e18);
        vm.startPrank(TESTIGO);
        hybr.approve(address(gHybr), 1_000e18);
        gHybr.deposit(1_000e18, TESTIGO);
        vm.stopPrank();
        testigoInicial = gHybr.calculateAssets(gHybr.balanceOf(TESTIGO));
        targetContract(address(h));
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 25
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_ida_y_vuelta() public view {
        assertFalse(h.roundTripBroken(), "deposit followed by instant valuation loses value");
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 25
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_testigo_no_pierde() public view {
        assertGe(gHybr.calculateAssets(gHybr.balanceOf(TESTIGO)) + 1, testigoInicial, "witness lost value");
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 25
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_solvencia() public view {
        // gHYBR shares are backed by the veNFT amount
        uint256 assets = gHybr.totalAssets();
        uint256 supply = gHybr.totalSupply();
        assertGe(assets + 1, supply == 0 ? 0 : gHybr.calculateAssets(supply), "insolvent");
    }
}

/// Handler for VotingEscrow lock surgery (merge / multiSplit / permanent) with voting power accounting.
contract HandlerVE is Test {
    VotingEscrow public ve;
    HYBR public hybr;
    address public owner;
    uint256[] public ids;
    uint256 public splitDust;
    uint256 internal constant WEEK = 1800;

    constructor(VotingEscrow _ve, HYBR _h) {
        ve = _ve;
        hybr = _h;
    }

    function idsLength() external view returns (uint256) {
        return ids.length;
    }

    function _live(uint256 s) internal view returns (uint256 id, bool ok) {
        if (ids.length == 0) return (0, false);
        id = ids[s % ids.length];
        ok = ve.ownerOf(id) == address(this);
    }

    function h_create(uint256 amt, uint256 dur) external {
        amt = bound(amt, 1e18, 1e24);
        dur = bound(dur, 2 * WEEK, 2 * 365 days);
        hybr.approve(address(ve), amt);
        try ve.create_lock(amt, dur) returns (uint256 id) {
            ids.push(id);
        } catch {}
    }

    function h_increase(uint256 s, uint256 amt) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        amt = bound(amt, 1, 1e22);
        hybr.approve(address(ve), amt);
        try ve.increase_amount(id, amt) {} catch {}
    }

    function h_extend(uint256 s, uint256 dur) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        try ve.increase_unlock_time(id, bound(dur, WEEK, 2 * 365 days)) {} catch {}
    }

    function h_merge(uint256 s1, uint256 s2) external {
        (uint256 a, bool okA) = _live(s1);
        (uint256 b, bool okB) = _live(s2);
        if (!okA || !okB || a == b) return;
        try ve.merge(a, b) {} catch {}
    }

    function h_split(uint256 s, uint256 w1, uint256 w2, uint256 w3) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        uint256[] memory w = new uint256[](3);
        w[0] = bound(w1, 1, 1e6);
        w[1] = bound(w2, 1, 1e6);
        w[2] = bound(w3, 1, 1e6);
        try ve.multiSplit(id, w) returns (uint256[] memory nids) {
            (int128 a0,,) = ve.locked(id); // burned -> 0
            a0;
            for (uint256 i = 0; i < nids.length; i++) ids.push(nids[i]);
            splitDust += 3;
        } catch {}
    }

    function h_perm(uint256 s) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        try ve.lockPermanent(id) {} catch {}
    }

    function h_unperm(uint256 s) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        try ve.unlockPermanent(id) {} catch {}
    }

    function h_withdraw(uint256 s) external {
        (uint256 id, bool ok) = _live(s);
        if (!ok) return;
        try ve.withdraw(id) {} catch {}
    }

    function h_warp(uint256 dt) external {
        vm.warp(block.timestamp + bound(dt, 1, 30 days));
        vm.roll(block.number + 1);
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }
}

contract NexusFuzzVE is NexusBase {
    HandlerVE hv;

    function setUp() public override {
        super.setUp();
        hv = new HandlerVE(votingEscrow, hybr);
        hybr.transfer(address(hv), 100_000_000e18);
        targetContract(address(hv));
    }

    function _sums() internal view returns (uint256 amt, uint256 perm, uint256 power) {
        uint256 n = hv.idsLength();
        for (uint256 i = 0; i < n; i++) {
            uint256 id = hv.ids(i);
            if (votingEscrow.ownerOf(id) == address(0)) continue;
            (int128 a,, bool p) = votingEscrow.locked(id);
            amt += uint256(int256(a));
            if (p) perm += uint256(int256(a));
            power += votingEscrow.balanceOfNFTAt(id, block.timestamp);
        }
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 30
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_supply_cubre_locks() public view {
        (uint256 amt,,) = _sums();
        assertGe(votingEscrow.supply(), amt, "supply < sum of locks");
        assertLe(votingEscrow.supply() - amt, hv.splitDust() + 1, "tokens lost beyond split dust");
        assertGe(hybr.balanceOf(address(votingEscrow)), votingEscrow.supply(), "VE insolvent");
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 30
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_permanente_cuadra() public view {
        (, uint256 perm,) = _sums();
        assertGe(votingEscrow.permanentLockBalance(), perm, "permanent balance under-counted");
        assertLe(votingEscrow.permanentLockBalance() - perm, hv.splitDust() + 1, "permanent balance drift");
    }

    /// forge-config: default.invariant.runs = 32
    /// forge-config: default.invariant.depth = 30
    /// forge-config: default.invariant.fail-on-revert = false
    function invariant_poder_total() public view {
        (,, uint256 power) = _sums();
        uint256 total = votingEscrow.totalSupplyAtT(block.timestamp);
        // total voting power should equal the sum of the per-NFT voting power (allow rounding)
        uint256 diff = total > power ? total - power : power - total;
        assertLe(diff, 1e12 + hv.idsLength() * 1e6, "sum of NFT power != totalSupply");
    }
}
