#!/usr/bin/env python3
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]
rng = random.Random(12)
cases = []
for _ in range(1500):
    pre = rng.randrange(110 * 10 ** 35, 1105 * 10 ** 34)   # 38-digit prefix in [1.100,1.105)
    m = pre * 10 ** 34 + (10 ** 34 - 1)                    # 34 trailing nines -> truncated away
    cases.append(("ln", enc(m, -71, True), 0))
lines = [f"{OPS[op]} {a} {b}" for op, a, b in cases]
res = run_forge(proj, lines, "lntrunc")
errs = []
worst = None
for (op, a, b), r in zip(cases, res):
    st, det = check(op, a, b, r)
    if isinstance(det, float):
        errs.append(det)
        if worst is None or det > worst[0]:
            worst = (det, a, r)
    else:
        errs.append(float('inf')); print(st, det)
errs.sort()
print("n", len(errs), "max %.4g p50 %.4g >99: %d" % (errs[-1], errs[len(errs)//2], sum(e >= 100 for e in errs)))
print("worst", worst[0], dec(worst[1]), dec(int(worst[2][1])))
