#!/usr/bin/env python3
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]
rng = random.Random(11)
cases = []
for lo, hi in [(110, 111), (111, 120), (120, 200), (200, 1000)]:
    for _ in range(150):
        # L input, full 72-digit mantissa, value in [lo/100, hi/100)
        v = Fraction(rng.randrange(lo * 10 ** 70, hi * 10 ** 70), 10 ** 72)
        m = v * 10 ** 71
        cases.append(("ln", enc(int(m), -71, True), 0, (lo, hi, "L")))
        # same value truncated to canonical M
        cases.append(("ln", canon_of_value(v), 0, (lo, hi, "M")))
lines = [f"{OPS[op]} {a} {b}" for op, a, b, _ in cases]
res = run_forge(proj, lines, "lnnear")
agg = collections.defaultdict(list)
for (op, a, b, k), r in zip(cases, res):
    st, det = check(op, a, b, r)
    agg[k].append((st, det if isinstance(det, float) else None))
for k in sorted(agg):
    sts = collections.Counter(s for s, _ in agg[k])
    errs = sorted(d for s, d in agg[k] if d is not None)
    print(k, dict(sts), "max_err_ulp=%.4g p50=%.3g" % (errs[-1], errs[len(errs)//2]))
