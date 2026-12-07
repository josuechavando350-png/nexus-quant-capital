#!/usr/bin/env python3
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]
rng = random.Random(44)
cases = []
for _ in range(600):
    k = rng.randint(0, 36)
    m = 10 ** 37 + rng.randint(1, 10 ** k) if k else 10 ** 37 + 1
    if m >= 11 * 10 ** 36: continue
    cases.append(enc(m, -37, False))
res = run_forge(proj, [f"6 {a} 0" for a in cases], "ln111")
errs = []
for a, r in zip(cases, res):
    st, det = check("ln", a, 0, r)
    errs.append((det if isinstance(det, float) else float("inf"), dec(a), r))
errs.sort(key=lambda t: t[0])
print("n", len(errs), "max", errs[-1][0], ">199:", sum(e > 199 for e, _, _ in errs), "p50", errs[len(errs)//2][0])
for e, a, r in errs[-3:]: print(e, a, dec(int(r[1])) if r[0]=="R" else r)
