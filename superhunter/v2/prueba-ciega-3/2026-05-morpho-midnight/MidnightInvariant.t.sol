// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test, console} from "../../lib/forge-std/src/Test.sol";
import {ERC20} from "../erc20s/ERC20.sol";
import {Oracle} from "../helpers/Oracle.sol";
import {DummyRatifier} from "../helpers/DummyRatifier.sol";
import {Midnight} from "../../src/Midnight.sol";
import {IMidnight, Market, Offer, CollateralParams} from "../../src/interfaces/IMidnight.sol";
import {MAX_TICK} from "../../src/libraries/TickLib.sol";
import {
    WAD,
    MAX_CONTINUOUS_FEE,
    LIQUIDATION_CURSOR_LOW,
    maxLif,
    maxSettlementFee
} from "../../src/libraries/ConstantsLib.sol";
import {MidnightHandler} from "./MidnightHandler.sol";

contract MidnightInvariantTest is Test {
    Midnight m;
    ERC20 loan;
    ERC20 c0;
    ERC20 c1;
    Oracle o0;
    Oracle o1;
    DummyRatifier r;
    MidnightHandler h;
    Market mkt;
    bytes32 id;
    uint256 testigoFace0;
    uint128 testigoLF0;

    function setUp() public virtual {
        vm.warp(1_000_000);
        m = new Midnight();
        m.setFeeSetter(address(this));
        m.setFeeClaimer(address(this));
        loan = new ERC20("loan", "loan");
        c0 = new ERC20("c0", "c0");
        c1 = new ERC20("c1", "c1");
        o0 = new Oracle();
        o1 = new Oracle();
        r = new DummyRatifier();

        m.setDefaultContinuousFee(address(loan), MAX_CONTINUOUS_FEE);
        for (uint256 i = 0; i < 7; i++) {
            m.setDefaultSettlementFee(address(loan), i, maxSettlementFee(i));
        }

        CollateralParams[] memory cps = new CollateralParams[](2);
        (address a, address b) = address(c0) < address(c1) ? (address(c0), address(c1)) : (address(c1), address(c0));
        cps[0] = CollateralParams({
            token: a, lltv: 0.86e18, maxLif: maxLif(0.86e18, LIQUIDATION_CURSOR_LOW), oracle: a == address(c0) ? address(o0) : address(o1)
        });
        cps[1] = CollateralParams({
            token: b, lltv: 0.77e18, maxLif: maxLif(0.77e18, 0.5e18), oracle: b == address(c0) ? address(o0) : address(o1)
        });
        mkt.loanToken = address(loan);
        mkt.maturity = block.timestamp + 200 days;
        mkt.rcfThreshold = 1e18;
        mkt.collateralParams.push(cps[0]);
        mkt.collateralParams.push(cps[1]);
        id = m.touchMarket(mkt);

        h = new MidnightHandler(m, loan, c0, c1, o0, o1, r, mkt);
        loan.approve(address(m), type(uint256).max);
        c0.approve(address(m), type(uint256).max);

        // TESTIGO: a lender that never acts. Borrower = this contract's helper actor.
        address testigo = h.TESTIGO();
        address seedBorrower = address(0xBEEF);
        vm.prank(testigo);
        m.setIsAuthorized(address(r), true, testigo);
        vm.prank(seedBorrower);
        m.setIsAuthorized(address(this), true, seedBorrower);
        vm.prank(seedBorrower);
        m.setIsAuthorized(address(r), true, seedBorrower);
        deal(address(c0), address(this), 1e24);
        m.supplyCollateral(mkt, mkt.collateralParams[0].token == address(c0) ? 0 : 1, 1e24, seedBorrower);
        deal(address(loan), testigo, 1e24);
        vm.prank(testigo);
        loan.approve(address(m), type(uint256).max);
        Offer memory o;
        o.market = mkt;
        o.buy = true;
        o.maker = testigo;
        o.expiry = type(uint256).max;
        o.tick = MAX_TICK;
        o.ratifier = address(r);
        o.maxUnits = 1e23;
        vm.prank(seedBorrower);
        m.take(o, "", 1e23, seedBorrower, seedBorrower, address(0), "");

        (uint128 cr, uint128 pf,) = m.updatePositionView(mkt, id, testigo);
        testigoFace0 = cr - pf;
        testigoLF0 = m.lossFactor(id);

        targetContract(address(h));
    }

    function _all() internal view returns (address[] memory xs) {
        uint256 n = h.nActors();
        xs = new address[](n + 3);
        for (uint256 i = 0; i < n; i++) xs[i] = h.actors(i);
        xs[n] = h.TESTIGO();
        xs[n + 1] = address(0xBEEF);
        xs[n + 2] = address(this);
    }

    function invariant_totalUnitsEqDebtPlusWithdrawable() public view {
        address[] memory xs = _all();
        uint256 sumDebt;
        for (uint256 i = 0; i < xs.length; i++) sumDebt += m.debtOf(id, xs[i]);
        assertEq(uint256(m.totalUnits(id)), sumDebt + m.withdrawable(id), "TU != debt + withdrawable");
    }

    function invariant_creditsCovered() public view {
        address[] memory xs = _all();
        uint256 sumCredit;
        for (uint256 i = 0; i < xs.length; i++) {
            (uint128 cr,, uint128 fee) = m.updatePositionView(mkt, id, xs[i]);
            sumCredit += uint256(cr) + fee;
            (uint128 rc, uint128 rp,,, uint128 d,) = m.position(id, xs[i]);
            assertLe(rp, rc, "pendingFee > credit");
            assertTrue(rc == 0 || d == 0, "credit and debt");
        }
        assertLe(sumCredit + m.continuousFeeCredit(id), m.totalUnits(id), "credits exceed totalUnits");
    }

    function invariant_solvency() public view {
        address[] memory xs = _all();
        uint256 s0;
        uint256 s1;
        for (uint256 i = 0; i < xs.length; i++) {
            s0 += m.collateral(id, xs[i], 0);
            s1 += m.collateral(id, xs[i], 1);
        }
        assertGe(ERC20(mkt.collateralParams[0].token).balanceOf(address(m)), s0, "coll0 insolvent");
        assertGe(ERC20(mkt.collateralParams[1].token).balanceOf(address(m)), s1, "coll1 insolvent");
        assertGe(
            loan.balanceOf(address(m)),
            uint256(m.withdrawable(id)) + m.claimableSettlementFee(address(loan)),
            "loan insolvent"
        );
    }

    /// The idle lender's face value (credit - pendingFee) only decreases if the loss factor increased.
    function invariant_testigoNoPierde() public view {
        address testigo = h.TESTIGO();
        (uint128 cr, uint128 pf,) = m.updatePositionView(mkt, id, testigo);
        if (m.lossFactor(id) == testigoLF0) {
            assertGe(uint256(cr) - pf + 1, testigoFace0, "testigo lost face value without bad debt");
        }
    }

    function afterInvariant() public view {
        console.log("take ok", h.okCalls(h.take.selector));
        console.log("liquidate ok", h.okCalls(h.liquidate.selector));
        console.log("withdraw ok", h.okCalls(h.withdraw.selector));
        console.log("lossFactor changes", h.lossFactorChanges());
        console.log("totalUnits", m.totalUnits(id));
        console.log("lossFactor", m.lossFactor(id));
    }
}

contract MidnightHandlerDebug is MidnightInvariantTest {
    function testDebugLiq() public {
        h.take(0, 1, true, 1000, 1e20, 0, 1);
        console.log("take ok", h.okCalls(h.take.selector));
        console.log("debt b1", m.debtOf(id, h.actors(1)));
        h.setPrice(false, 0.5e36);
        h.liquidate(0, 1, false, 0, 0);
        console.log("liq ok", h.okCalls(h.liquidate.selector));
        h.liquidate(0, 4, false, 0, 0);
        console.log("liq ok", h.okCalls(h.liquidate.selector), m.lossFactor(id));
    }

    function testDebugTake() public {
        h.take(0, 1, true, MAX_TICK / 4, 1e18, 0, 2e18);
        console.log("take ok", h.okCalls(h.take.selector));
    }
}

/// Same invariants, but the fuzzer only uses the actions that lead to bad debt and slashing.
contract MidnightInvariantBadDebtTest is MidnightInvariantTest {
    function setUp() public override {
        super.setUp();
        bytes4[] memory sels = new bytes4[](8);
        sels[0] = MidnightHandler.take.selector;
        sels[1] = MidnightHandler.setPrice.selector;
        sels[2] = MidnightHandler.liquidate.selector;
        sels[3] = MidnightHandler.withdraw.selector;
        sels[4] = MidnightHandler.repay.selector;
        sels[5] = MidnightHandler.updatePosition.selector;
        sels[6] = MidnightHandler.take.selector;
        sels[7] = MidnightHandler.liquidate.selector;
        targetSelector(FuzzSelector({addr: address(h), selectors: sels}));
    }
}

/// Random walk with our own PRNG (the stateful fuzzer rarely chained price drops and liquidations).
contract MidnightRandomWalkTest is MidnightInvariantTest {
    uint256 liqOk;
    uint256 lfChanges;

    function _checkAll() internal view {
        invariant_totalUnitsEqDebtPlusWithdrawable();
        invariant_creditsCovered();
        invariant_solvency();
        invariant_testigoNoPierde();
    }

    function testFuzz_randomWalk(uint256 seed) public {
        for (uint256 step = 0; step < 120; step++) {
            uint256 r = uint256(keccak256(abi.encode(seed, step)));
            uint256 k = r % 10;
            uint256 a = r >> 8;
            uint256 b = r >> 40;
            uint256 c = r >> 80;
            if (k <= 2) h.take(a, b, (c & 1) == 0, c >> 1, (c >> 20) % 1e22, uint8(a >> 100) & 5, (b >> 100) | 1);
            else if (k == 3) h.setPrice(false, o0.price() * (60 + a % 50) / 100);
            else if (k == 4) {
                uint256 lfb = m.lossFactor(id);
                uint256 okb = h.okCalls(h.liquidate.selector);
                h.liquidate(a, b, false, c, uint8(c >> 128) & (((c >> 140) % 4 == 0) ? 7 : 3));
                if (h.okCalls(h.liquidate.selector) > okb) liqOk++;
                if (m.lossFactor(id) != lfb) lfChanges++;
            } else if (k == 5) h.withdraw(a, b);
            else if (k == 6) h.repay(a, b % 1e21);
            else if (k == 7) h.warp(a % 20 days);
            else if (k == 8) h.updatePosition(a);
            else h.claimContinuousFee(a);
            _checkAll();
        }
        console.log("liq ok", liqOk, "lf changes", lfChanges);
        console.log("NotBorrower", h.liqErr(IMidnight.NotBorrower.selector));
        console.log("NotLiquidatable", h.liqErr(IMidnight.NotLiquidatable.selector));
        console.logBytes4(h.lastLiqErr());
        console.log("take ok", h.okCalls(h.take.selector));
    }
}

contract MidnightDebug2 is MidnightInvariantTest {
    function testDebug2() public {
        for (uint256 step = 0; step < 40; step++) {
            uint256 r = uint256(keccak256(abi.encode(uint256(7), step)));
            uint256 a = r >> 8;
            uint256 b = r >> 40;
            uint256 c = r >> 80;
            h.take(a, b, (c & 1) == 0, c >> 1, (c >> 20) % 1e22, uint8(a >> 100) & 5, (b >> 100) | 1);
        }
        h.setPrice(false, 0.3e36);
        for (uint256 i = 0; i < 4; i++) {
            address u = h.actors(i);
            console.log(u, m.debtOf(id, u), m.collateral(id, u, 0), m.collateral(id, u, 1));
            console.log("healthy", m.isHealthy(mkt, id, u));
            h.liquidate(0, i, false, 0, 0);
        }
        console.log("liq ok", h.okCalls(h.liquidate.selector));
        console.logBytes4(h.lastLiqErr());
    }
}

contract MidnightRandomWalkStats is MidnightRandomWalkTest {
    function testStats() public {
        uint256 totLiq;
        uint256 totLf;
        for (uint256 s = 0; s < 12; s++) {
            uint256 snap = vm.snapshotState();
            liqOk = 0;
            lfChanges = 0;
            testFuzz_randomWalk(s * 7919 + 1);
            totLiq += liqOk;
            totLf += lfChanges;
            vm.revertToState(snap);
        }
        console.log("TOTAL liquidations", totLiq, "bad debt events", totLf);
    }
}
