#!/usr/bin/env python3
"""Reference model + differential fuzz driver for Forte Float128 (NEXUS blind review).

Exact reference with fractions.Fraction (add/sub/mul/div), integer isqrt (sqrt) and mpmath (ln).
Usage: python3 -I f128ref.py <project_dir> <n_cases> <seed> [ops...]
"""
import os
import random
import subprocess
import sys
from fractions import Fraction
from math import isqrt

ZERO_OFFSET = 8192
EXP_BIT = 242
L_FLAG = 1 << 241
SIGN = 1 << 240
MAN_MASK = (1 << 240) - 1
MAXEXP = -18

OPS = {"add": 0, "sub": 1, "mul": 2, "div": 3, "divL": 4, "sqrt": 5, "ln": 6, "lt": 7, "le": 8, "gt": 9,
       "ge": 10, "eq": 11, "toPF": 12}


def enc(man, exp, L=None):
    """encode signed mantissa/exponent as given (no normalization)."""
    neg = man < 0
    m = abs(man)
    if m == 0:
        return 0
    if L is None:
        L = len(str(m)) == 72
    return ((exp + ZERO_OFFSET) << EXP_BIT) | (L_FLAG if L else 0) | (SIGN if neg else 0) | m


def dec(x):
    m = x & MAN_MASK
    e = (x >> EXP_BIT) - ZERO_OFFSET
    if x & SIGN:
        m = -m
    return m, e, bool(x & L_FLAG)


def val(x):
    m, e, _ = dec(x)
    if m == 0:
        return Fraction(0)
    return Fraction(m) * (Fraction(10) ** e)


def ndig(n):
    return len(str(abs(n))) if n else 0


def canon_of_value(v, forceL=False):
    """truncated (toward zero) canonical encoding of an exact rational v."""
    if v == 0:
        return 0
    neg = v < 0
    a = abs(v)
    # find e such that 10^37 <= a/10^e < 10^38
    e = a.numerator.bit_length() - a.denominator.bit_length()
    e = int(e * 0.30102999566398) - 38
    while a / (Fraction(10) ** e) >= 10 ** 38:
        e += 1
    while a / (Fraction(10) ** e) < 10 ** 37:
        e -= 1
    L = forceL or e > MAXEXP
    if L:
        e -= 34
    q = a / (Fraction(10) ** e)
    m = q.numerator // q.denominator
    return enc(-m if neg else m, e, L)


def is_canonical(x, allowL_small=False):
    if x == 0:
        return True
    m, e, L = dec(x)
    d = ndig(m)
    if L:
        if d != 72:
            return False
        if not allowL_small and e <= -52:
            return False
        return True
    if d != 38:
        return False
    return e <= MAXEXP


def ulp_err(x, v):
    """|val(x) - v| in units of the ulp of the canonical truncated representation of v."""
    c = canon_of_value(v)
    if c == 0:
        return Fraction(0) if val(x) == 0 else Fraction(10) ** 9
    _, e, _ = dec(c)
    return abs(val(x) - v) / (Fraction(10) ** e)


# ---------------------------------------------------------------- generators
def rnd_digits(rng, n):
    return rng.randrange(10 ** (n - 1), 10 ** n)


def rnd_canon(rng, emin=-3000, emax=3000):
    kind = rng.random()
    sgn = -1 if rng.random() < 0.3 else 1
    if kind < 0.35:  # M
        e = rng.randint(max(emin, -3000), min(-18, emax)) if emin <= -18 else -18
        m = rnd_digits(rng, 38)
        return enc(sgn * m, e, False)
    if kind < 0.8:  # L full 72 digits
        e = rng.randint(max(-51, emin), max(-51, emax))
        m = rnd_digits(rng, 72)
        return enc(sgn * m, e, True)
    # special mantissas
    pick = rng.choice(["pow", "nines", "38sig", "one"])
    L = rng.random() < 0.5
    nd = 72 if L else 38
    if pick == "pow":
        m = 10 ** (nd - 1)
    elif pick == "nines":
        m = 10 ** nd - 1
    elif pick == "one":
        m = 10 ** (nd - 1) + 1
    else:
        m = rnd_digits(rng, 38) * (10 ** (nd - 38))
    if L:
        e = rng.randint(max(-51, emin), max(-51, emax))
    else:
        e = rng.randint(max(-3000, emin), -18) if emin <= -18 else -18
    return enc(sgn * m, e, L)


def near(rng, a):
    """value close to a: share k leading digits, same sign, exponent same or +-1 representation."""
    v = val(a)
    k = rng.randint(1, 75)
    delta = v / (Fraction(10) ** k) * Fraction(rng.randint(-10 ** 6, 10 ** 6), 10 ** 6)
    if rng.random() < 0.3:
        delta = Fraction(rng.choice([-1, 1])) * abs(v) / (Fraction(10) ** k)
    w = v + delta
    if w == 0:
        return a
    c = canon_of_value(w)
    if rng.random() < 0.5:
        return c
    # flip sign sometimes to create subtraction via add
    return c ^ SIGN


def pair(rng):
    a = rnd_canon(rng)
    r = rng.random()
    if r < 0.35:
        b = near(rng, a)
    elif r < 0.55:
        ma, ea, La = dec(a)
        d = rng.randint(-80, 80)
        t = max(-2990, min(2990, ea + d))
        b = rnd_canon(rng, t, t)
    else:
        b = rnd_canon(rng)
    if rng.random() < 0.5:
        a, b = b, a
    return a, b


# ---------------------------------------------------------------- reference checks
def check(op, a, b, res):
    """returns (status, detail). status in ok / BAD_* """
    if op in ("lt", "le", "gt", "ge", "eq"):
        va, vb = val(a), val(b)
        exp = {"lt": va < vb, "le": va <= vb, "gt": va > vb, "ge": va >= vb, "eq": va == vb}[op]
        if res[0] != "R":
            return "BAD_revert", res
        got = int(res[1]) == 1
        if op == "eq":
            # eq is bitwise by design; only flag if equal canonical inputs compare different
            return ("ok", "") if got == exp else ("eq_mismatch", (got, exp))
        return ("ok", "") if got == exp else ("BAD_cmp", (got, exp))
    if op in ("div", "divL") and val(b) == 0:
        return ("ok", "") if res[0] == "X" else ("BAD_div0", res)
    if op == "sqrt":
        if val(a) < 0:
            return ("ok", "") if res[0] == "X" else ("BAD_sqrtneg", res)
        if val(a) == 0:
            return ("ok", "") if res == ("R", "0") else ("BAD_sqrt0", res)
    if res[0] != "R":
        return "BAD_" + ("stop" if res[0] == "S" else "revert"), res
    x = int(res[1])
    va, vb = val(a), val(b)
    if op == "add":
        v = va + vb
    elif op == "sub":
        v = va - vb
    elif op == "mul":
        v = va * vb
    elif op in ("div", "divL"):
        v = va / vb
    elif op == "sqrt":
        m0, e0, _ = dec(a)
        d0 = ndig(m0)
        k = 90 - (d0 + e0) // 2
        t = e0 + 2 * k
        n = m0 * 10 ** t if t >= 0 else m0 // 10 ** (-t)
        v = Fraction(isqrt(n), 1) / (Fraction(10) ** k)
    elif op == "ln":
        import mpmath
        mpmath.mp.dps = 120
        m, e, _ = dec(a)
        if m <= 0:
            return "BAD_ln_nonpositive", (m, e, x)
        lv = mpmath.log(mpmath.mpf(m)) + e * mpmath.log(10)
        s = mpmath.nstr(lv, 110, min_fixed=-1e9, max_fixed=1e9)
        from decimal import Decimal
        v = Fraction(Decimal(s))
    else:
        raise ValueError(op)
    if v == 0:
        return ("ok", "") if x == 0 else ("BAD_nonzero", dec(x))
    if x == 0:
        return "BAD_zero", dec(x)
    canon_ok = is_canonical(x, allowL_small=(op == "divL"))
    err = ulp_err(x, v)
    tol = {"add": 1, "sub": 1, "mul": 0, "div": 0, "divL": 0, "sqrt": 0, "ln": 99}[op]
    if op == "divL":
        c = canon_of_value(v, forceL=True)
        _, e, _ = dec(c)
        err = abs(val(x) - v) / (Fraction(10) ** e)
    if not canon_ok:
        try:
            fe = float(err)
        except OverflowError:
            fe = float("inf")
        return "BAD_noncanon", (dec(x), fe)
    if err >= tol + 1:
        try:
            return "BAD_err", float(err)
        except OverflowError:
            return "BAD_err", float("inf")
    try:
        return "ok", float(err)
    except OverflowError:
        return "ok", float("inf")


def run_forge(proj, lines, tag):
    os.makedirs(os.path.join(proj, "test/nexus/data"), exist_ok=True)
    inp = os.path.join(proj, f"test/nexus/data/f128_{tag}_in.txt")
    out = os.path.join(proj, f"test/nexus/data/f128_{tag}_out.txt")
    with open(inp, "w") as f:
        f.write("\n".join(lines) + "\n")
    if os.path.exists(out):
        os.remove(out)
    env = dict(os.environ, DIFF_IN=inp, DIFF_OUT=out)
    p = subprocess.run(["forge", "test", "--match-contract", "DiffRunner", "--gas-limit", "18446744073709551615",
                        "--memory-limit", "4294967296"],
                       cwd=proj, env=env, capture_output=True, text=True)
    if p.returncode != 0 or "FAIL" in p.stdout:
        print(p.stdout[-3000:], p.stderr[-3000:])
        raise SystemExit("forge failed")
    with open(out) as f:
        res = [tuple(l.split()) for l in f.read().splitlines()]
    return res


def main():
    proj = sys.argv[1]
    n = int(sys.argv[2])
    seed = int(sys.argv[3])
    ops = sys.argv[4:] or ["add", "sub", "mul", "div", "divL", "sqrt", "lt", "le", "gt", "ge"]
    rng = random.Random(seed)
    cases = []
    for _ in range(n):
        op = rng.choice(ops)
        if op == "sqrt":
            a = rnd_canon(rng)
            if rng.random() < 0.8:
                a = a & ~SIGN
            b = 0
        elif op == "ln":
            a = rnd_canon(rng) & ~SIGN
            b = 0
        else:
            a, b = pair(rng)
        cases.append((op, a, b))
    lines = [f"{OPS[op]} {a} {b}" for op, a, b in cases]
    res = run_forge(proj, lines, f"s{seed}")
    assert len(res) == len(cases), (len(res), len(cases))
    stats = {}
    bad = []
    for (op, a, b), r in zip(cases, res):
        st, det = check(op, a, b, r)
        stats.setdefault(op, {}).setdefault(st, 0)
        stats[op][st] += 1
        if st.startswith("BAD") or st == "eq_mismatch":
            bad.append((op, a, b, r, st, det))
    for op in sorted(stats):
        print(op, stats[op])
    seen = {}
    for op, a, b, r, st, det in bad:
        k = (op, st)
        seen[k] = seen.get(k, 0) + 1
        if seen[k] <= 3:
            print("----", op, st, det)
            print("   a", dec(a), "b", dec(b))
            print("   r", r[:1], dec(int(r[1])) if r[0] == "R" else "")
    return bad


if __name__ == "__main__":
    main()
