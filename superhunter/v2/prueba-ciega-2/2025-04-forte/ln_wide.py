#!/usr/bin/env python3
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]
rng = random.Random(33)
cases = []
for _ in range(400): cases.append(("Lsmall<1", enc(rnd_digits(rng, 72), rng.randint(-3000, -72), True)))
for _ in range(200): cases.append(("Lnoncanon>=1", enc(rnd_digits(rng, 72), rng.randint(-71, -52), True)))
for _ in range(300): cases.append(("Lbig", enc(rnd_digits(rng, 72), rng.randint(1000, 3000), True)))
for _ in range(300): cases.append(("Msmall", enc(rnd_digits(rng, 38), rng.randint(-3000, -1000), False)))
for v in [10, 100, Fraction(1, 10), Fraction(1, 2), 2, Fraction(11, 10), Fraction(9, 10), 10 ** 20, Fraction(1, 10 ** 20)]:
    cases.append(("special", canon_of_value(Fraction(v))))
    cases.append(("special", canon_of_value(Fraction(v), forceL=True)))
res = run_forge(proj, [f"6 {a} 0" for _, a in cases], "lnwide")
agg = collections.defaultdict(list); worst = {}
for (k, a), r in zip(cases, res):
    st, det = check("ln", a, 0, r)
    e = det if isinstance(det, float) else float("inf")
    agg[k].append((st, e))
    if k not in worst or e > worst[k][0]: worst[k] = (e, dec(a), r)
for k in agg:
    c = collections.Counter(s for s, _ in agg[k])
    print(k, dict(c), "max %.4g" % max(e for _, e in agg[k]), worst[k][1] if worst[k][0] > 99 else "")
