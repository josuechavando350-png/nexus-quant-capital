// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "src/Float128.sol";

/// Property fuzz (no ffi) with full 72-digit mantissas, which the sponsor's suite never generates
/// (its setBounds() caps mantissas at 38 digits). Adapted from SUPERHUNTER Plantilla ideas for a stateless lib:
/// "ida y vuelta" (round trip), "topes" (normalization bounds) and a total-order rule.
contract NexusProps is Test {
    using Float128 for packedFloat;
    using Float128 for int256;

    uint constant L_FLAG = 0x2000000000000000000000000000000000000000000000000000000000000;
    uint constant MASK = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    function mk(int man, int exp) internal pure returns (packedFloat) {
        man = bound(man, -999999999999999999999999999999999999999999999999999999999999999999999999, 999999999999999999999999999999999999999999999999999999999999999999999999);
        exp = bound(exp, -3000, 3000);
        return man.toPackedFloat(exp);
    }

    /// normalization rule: a non-zero result has 38 digits & no L flag, or 72 digits & L flag
    function assertNormalized(packedFloat r) internal pure {
        if (packedFloat.unwrap(r) == 0) return;
        uint m = packedFloat.unwrap(r) & MASK;
        uint d = Float128.findNumberOfDigits(m);
        bool L = packedFloat.unwrap(r) & L_FLAG != 0;
        assertTrue((d == 38 && !L) || (d == 72 && L), "result not normalized / L flag inconsistent");
    }

    function testProp_addSubNormalized(int am, int ae, int bm, int be) public pure {
        packedFloat a = mk(am, ae);
        packedFloat b = mk(bm, be);
        assertNormalized(a.add(b));
        assertNormalized(a.sub(b));
    }

    /// sub with a nearby value (shares the leading digits): the realistic cancellation case
    function testProp_subNearNormalized(int am, int ae, uint k, int delta) public pure {
        am = bound(am, 1e71, 999999999999999999999999999999999999999999999999999999999999999999999999);
        ae = bound(ae, -48, 3000);
        k = bound(k, 1, 70);
        delta = bound(delta, -int(10 ** k), int(10 ** k));
        int bm = am - delta;
        if (bm < 1e71) bm = am;
        packedFloat a = am.toPackedFloat(ae);
        packedFloat b = bm.toPackedFloat(ae);
        assertNormalized(a.sub(b));
    }

    function testProp_mulDivNormalized(int am, int ae, int bm, int be) public pure {
        packedFloat a = mk(am, ae);
        packedFloat b = mk(bm, be);
        assertNormalized(a.mul(b));
        if (packedFloat.unwrap(b) != 0) assertNormalized(a.div(b));
    }

    /// round trip: sqrt(a)^2 must be within a relative 1e-30 of a
    function testProp_sqrtRoundTrip(int am, int ae) public pure {
        am = bound(am, 1, 999999999999999999999999999999999999999999999999999999999999999999999999);
        packedFloat a = mk(am, ae);
        packedFloat r = a.sqrt();
        packedFloat back = r.mul(r);
        packedFloat diff = a.sub(back);
        if (diff.lt(packedFloat.wrap(0))) diff = packedFloat.wrap(0).sub(diff);
        packedFloat tol = a.mul(int(1).toPackedFloat(-30));
        assertTrue(diff.le(tol), "sqrt(a)^2 far from a");
    }

    /// total order: exactly one of (a<b), (a>b), (a==b as values: le && ge) holds
    function testProp_totalOrder(int am, int ae, int bm, int be, bool useDivL) public pure {
        packedFloat a = mk(am, ae);
        packedFloat b = mk(bm, be);
        if (useDivL && packedFloat.unwrap(b) != 0) {
            // compare a/b computed through div and divL: same value, both legal encodings
            packedFloat q1 = a.div(b);
            packedFloat q2 = a.divL(b);
            a = q1;
            b = q2;
        }
        uint n = (a.lt(b) ? 1 : 0) + (a.gt(b) ? 1 : 0) + ((a.le(b) && a.ge(b)) ? 1 : 0);
        assertEq(n, 1, "total order violated");
    }
}
