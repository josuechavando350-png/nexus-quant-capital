// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "src/Float128.sol";
import {Ln} from "src/Ln.sol";

/// Minimal integrator used to show the effect of Float128.sqrt(0) on the caller's execution.
contract SqrtConsumer {
    using Float128 for packedFloat;

    uint public stepsDone;
    uint public lastResult;

    /// computes sqrt(x) and records it; also bumps a counter AFTER the sqrt.
    function record(uint x) external returns (uint) {
        stepsDone = 1;
        packedFloat r = packedFloat.wrap(x).sqrt();
        lastResult = packedFloat.unwrap(r);
        stepsDone = 2; // must always be reached when the call succeeds
        return 42;
    }
}

contract NexusPoC is Test {
    using Float128 for packedFloat;
    using Float128 for int256;

    uint constant L_FLAG = 0x2000000000000000000000000000000000000000000000000000000000000;

    function isL(packedFloat x) internal pure returns (bool) {
        return packedFloat.unwrap(x) & L_FLAG != 0;
    }

    // ---------------------------------------------------------------------------------------------
    // N-01: add/sub return a 72-digit mantissa WITHOUT the L flag when the L-sized subtraction loses
    //       exactly 4 leading digits (|a-b| ~ 1e-4..1e-3 * |a|) and the result exponent is >= -52.
    //       Every later operation then treats the 72-digit mantissa as a 38-digit one -> garbage.
    // ---------------------------------------------------------------------------------------------
    function test_N01_subLosesLFlag_realisticAmounts() public {
        // 500,000 tokens and 499,950 tokens with 18 decimals (integers >= 1e23 are L-size numbers)
        packedFloat a = int(500_000e18).toPackedFloat(0);
        packedFloat b = int(499_950e18).toPackedFloat(0);
        assertTrue(isL(a) && isL(b), "inputs are L");

        packedFloat diff = a.sub(b); // 50 tokens = 5e19
        (int m, int e) = diff.decode();
        // the decoded value is right ...
        assertEq(m, 5e71);
        assertEq(e, -52);
        // ... but the L flag is missing: a 72-digit mantissa flagged as a 38-digit (M) number
        assertFalse(isL(diff), "L flag missing");

        packedFloat oneToken = int(1e18).toPackedFloat(0);
        packedFloat one = int(1).toPackedFloat(0);

        // comparisons are wrong: 50 tokens < 1 token, and NOT > 1 token
        assertTrue(diff.lt(oneToken), "50 tokens < 1 token ?!");
        assertFalse(diff.gt(oneToken), "50 tokens not > 1 token ?!");
        assertTrue(diff.lt(one), "5e19 < 1 ?!");

        // arithmetic is wrong: diff * 1 != diff, diff + 0.000..1 != ~diff
        packedFloat times1 = diff.mul(one);
        (int m2, int e2) = times1.decode();
        emit log_named_int("diff*1 mantissa", m2);
        emit log_named_int("diff*1 exponent", e2);
        assertFalse(m2 == 5e71 && e2 == -52, "x*1 != x");
        // the same subtraction done with add(a, -b) shows the same issue
        packedFloat diff2 = a.add(int(-499_950e18).toPackedFloat(0));
        assertEq(packedFloat.unwrap(diff2), packedFloat.unwrap(diff));
        // reference: the correctly flagged L encoding of 5e19 compares fine
        packedFloat good = int(50e18).toPackedFloat(0);
        assertTrue(good.gt(oneToken));
        assertFalse(good.eq(diff), "same value, different (broken) encoding");
    }

    function test_N01_downstreamOpsOnBrokenDiff() public {
        packedFloat a = int(500_000e18).toPackedFloat(0);
        packedFloat b = int(499_950e18).toPackedFloat(0);
        packedFloat diff = a.sub(b); // value 5e19 but unflagged 72-digit mantissa
        packedFloat good = int(50e18).toPackedFloat(0); // same value, correct encoding
        // sqrt: M path multiplies the 72-digit mantissa by 1e38 inside assembly -> silent wrap -> garbage
        (int gm, int ge) = good.sqrt().decode();
        (int bm, int be) = diff.sqrt().decode();
        emit log_named_int("sqrt(good) man", gm);
        emit log_named_int("sqrt(good) exp", ge);
        emit log_named_int("sqrt(diff) man", bm);
        emit log_named_int("sqrt(diff) exp", be);
        assertTrue(gm != bm || ge != be, "sqrt differs for the same value");
        // add: diff + 1e-20 (an operand with a smaller exponent than the mis-flagged diff)
        packedFloat tiny = int(1).toPackedFloat(-20);
        (int am, int ae) = diff.add(tiny).decode();
        (int am2, int ae2) = good.add(tiny).decode();
        emit log_named_int("diff+tiny man", am);
        emit log_named_int("diff+tiny exp", ae);
        emit log_named_int("good+tiny man", am2);
        emit log_named_int("good+tiny exp", ae2);
        assertTrue(am != am2 || ae != ae2, "add differs for the same value");
        // a value built from a sub with a 50-token gap but a larger-exponent sibling pushes a 38-digit result
        // with the M flag but a positive exponent (non-canonical but value-exact): eq() fails
    }

    function typedRecord(SqrtConsumer c, uint x) external returns (uint) {
        return c.record(x);
    }

    // ---------------------------------------------------------------------------------------------
    // N-02: sqrt of an L number with odd exponent >= 73 is 10x too small (rExp/2 truncates toward 0
    //       after ++rExp on a positive odd exponent).
    // ---------------------------------------------------------------------------------------------
    function test_N02_sqrtOddExponentOffBy10() public pure {
        packedFloat a = int(1).toPackedFloat(144); // 1e144 -> L, mantissa 1e71, exponent 73 (odd)
        (int am, int ae) = a.decode();
        assertEq(am, 1e71);
        assertEq(ae, 73);
        packedFloat r = a.sqrt();
        packedFloat expected = int(1).toPackedFloat(72); // sqrt(1e144) = 1e72
        packedFloat got10x = int(1).toPackedFloat(71); // what the library returns
        assertEq(packedFloat.unwrap(r), packedFloat.unwrap(got10x), "sqrt(1e144) == 1e71");
        assertTrue(r.lt(expected), "result 10x too small");

        // sqrt(4e146) should be 2e73, library returns 2e72
        packedFloat c = int(4).toPackedFloat(146);
        assertEq(packedFloat.unwrap(c.sqrt()), packedFloat.unwrap(int(2).toPackedFloat(72)));

        // sqrt(x)^2 should be ~x; here it is x/100
        packedFloat sq = r.mul(r);
        assertEq(packedFloat.unwrap(sq), packedFloat.unwrap(int(1).toPackedFloat(142)));
        // even exponent (1e145 -> exponent 74 after normalization? no: 1e145 = 1e71 * 1e74) works
        packedFloat d = int(1).toPackedFloat(146); // mantissa 1e71, exponent 75 (odd) -> also wrong
        assertEq(packedFloat.unwrap(d.sqrt()), packedFloat.unwrap(int(1).toPackedFloat(72)));
        packedFloat ev = int(1).toPackedFloat(145); // mantissa 1e71, exponent 74 (even) -> correct
        (int evm, ) = ev.sqrt().decode();
        evm; // sqrt(1e145) = 3.16e72, correct path
    }

    // ---------------------------------------------------------------------------------------------
    // N-03: sqrt(0) executes the EVM STOP opcode: the whole external call of the integrator halts with
    //       success and empty returndata; any statement after the sqrt is silently skipped.
    // ---------------------------------------------------------------------------------------------
    function test_N03_sqrtZeroHaltsCaller() public {
        SqrtConsumer c = new SqrtConsumer();
        (bool ok, bytes memory ret) = address(c).call(abi.encodeCall(SqrtConsumer.record, (0)));
        assertTrue(ok, "call 'succeeds'");
        assertEq(ret.length, 0, "no return data although function returns uint");
        assertEq(c.stepsDone(), 1, "code after sqrt(0) never ran");
        // a typed high-level call made by another contract reverts while decoding the empty returndata
        vm.expectRevert();
        this.typedRecord(c, 0);
        // non-zero input works normally
        uint v = c.record(packedFloat.unwrap(int(4).toPackedFloat(0)));
        assertEq(v, 42);
        assertEq(c.stepsDone(), 2);
    }

    // ---------------------------------------------------------------------------------------------
    // N-04: le/ge return false for equal values that are encoded differently (M vs L), e.g. div vs divL
    // ---------------------------------------------------------------------------------------------
    function test_N04_leGeFalseForEqualValues() public pure {
        packedFloat one = int(1).toPackedFloat(0);
        packedFloat four = int(4).toPackedFloat(0);
        packedFloat qM = one.div(four); // 0.25, M encoding
        packedFloat qL = one.divL(four); // 0.25, L encoding (by design of divL)
        assertTrue(qM.sub(qL).eq(packedFloat.wrap(0)), "library itself says qM - qL == 0");
        assertFalse(qM.lt(qL));
        assertFalse(qM.gt(qL));
        assertFalse(qM.le(qL), "0.25 <= 0.25 is false");
        assertFalse(qM.ge(qL), "0.25 >= 0.25 is false");
        assertFalse(qL.le(qM));
        assertFalse(qL.ge(qM));
        // typical integrator check reverts for an exactly-sufficient balance
        packedFloat balance = one.divL(four);
        packedFloat amount = one.div(four);
        bool enough = balance.ge(amount);
        assertFalse(enough, "require(balance >= amount) fails for balance == amount");
        // toPackedFloat with a 72-digit mantissa keeps L encoding too
        packedFloat oneL = int(1e71).toPackedFloat(-71);
        assertFalse(oneL.ge(one));
        assertFalse(oneL.le(one));
    }

    // ---------------------------------------------------------------------------------------------
    // N-05: ln has no domain check: ln(-x) == ln(x), ln(-1) == 0 and ln(0) returns a finite number
    // ---------------------------------------------------------------------------------------------
    function test_N05_lnNegativeAndZero() public {
        packedFloat two = int(2).toPackedFloat(0);
        packedFloat mtwo = int(-2).toPackedFloat(0);
        assertEq(packedFloat.unwrap(Ln.ln(mtwo)), packedFloat.unwrap(Ln.ln(two)), "ln(-2) == ln(2)");
        assertEq(packedFloat.unwrap(Ln.ln(int(-1).toPackedFloat(0))), 0, "ln(-1) == 0");
        packedFloat lnZero = Ln.ln(packedFloat.wrap(0));
        (int m, int e) = lnZero.decode();
        emit log_named_int("ln(0) mantissa", m);
        emit log_named_int("ln(0) exponent", e);
        assertTrue(m != 0, "ln(0) returns a finite value (~ -18781.45)");
        // sqrt on the other hand rejects negatives
    }
}
