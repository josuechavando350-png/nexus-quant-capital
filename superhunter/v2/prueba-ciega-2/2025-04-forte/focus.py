#!/usr/bin/env python3
"""Focused differential checks (sqrt exponent classes, ln regions, chains)."""
import random, sys
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *

proj = sys.argv[1]
what = sys.argv[2]
rng = random.Random(7)
cases = []
if what == "sqrt":
    for e in list(range(-51, 120)) + [999, 1000, 2999, 3000]:
        for _ in range(3):
            cases.append(("sqrt", enc(rnd_digits(rng, 72), e, True), 0))
    for e in range(-120, -17):
        cases.append(("sqrt", enc(rnd_digits(rng, 38), e, False), 0))
elif what == "ln":
    import mpmath
    for _ in range(300):  # near 1 (exclude (1,1.1) documented) : (0.9,1)
        k = rng.randint(1, 70)
        m = 10 ** 72 - rng.randint(1, 10 ** (72 - k))
        if rng.random() < 0.5:
            cases.append(("ln", enc(m, -72, True), 0))  # L input (as produced by divL / toPackedFloat(72d,-72))
        else:
            cases.append(("ln", canon_of_value(Fraction(m, 10 ** 72)), 0))  # canonical M input
    for _ in range(300):  # L inputs >= 1.1 with full 72 digits
        cases.append(("ln", enc(rnd_digits(rng, 72), rng.randint(-71, 3000), True), 0))
    for _ in range(300):  # M inputs < 1
        cases.append(("ln", enc(rnd_digits(rng, 38), rng.randint(-3000, -38), False), 0))
    for _ in range(200):  # M inputs in [1, 1e20)
        cases.append(("ln", enc(rnd_digits(rng, 38), rng.randint(-37, -18), False), 0))
    for _ in range(200):  # (1,1.1) documented range
        m = 10 ** 71 + rng.randint(1, 10 ** 70)
        cases.append(("ln", enc(m, -71, True), 0))
lines = [f"{OPS[op]} {a} {b}" for op, a, b in cases]
res = run_forge(proj, lines, "focus_" + what)
import collections
agg = collections.defaultdict(list)
for (op, a, b), r in zip(cases, res):
    st, det = check(op, a, b, r)
    m, e, L = dec(a)
    v = val(a)
    if what == "sqrt":
        key = ("L" if L else "M", "odd" if e % 2 else "even", "e>=73" if e >= 73 else ("e<73"))
    else:
        if v < Fraction(9, 10): key = "(0,0.9)"
        elif v < 1: key = "[0.9,1) " + ("L" if L else "M") + (" d<=1e-3" if 1 - v <= Fraction(1, 1000) else " d>1e-3")
        elif v < Fraction(11, 10): key = "(1,1.1)"
        else: key = ">=1.1 " + ("L" if L else "M")
    agg[key].append((st, det if isinstance(det, float) else None))
for k in sorted(agg):
    sts = collections.Counter(s for s, _ in agg[k])
    errs = [d for s, d in agg[k] if d is not None]
    print(k, dict(sts), "max_err_ulp=%.3g" % (max(errs) if errs else 0))
