#!/usr/bin/env python3
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]
rng = random.Random(21)
cases = []
for _ in range(3000):
    d = rng.randint(1, 76)
    m = rnd_digits(rng, d) * rng.choice([1, -1])
    if abs(m) >= 2 ** 255: continue
    e = rng.randint(-3000, 3000) if rng.random() < 0.5 else rng.randint(-120, 40)
    cases.append((m, e))
res = run_forge(proj, [f"12 {m} {e}" for m, e in cases], "topf")
agg = collections.Counter(); ex = {}
for (m, e), r in zip(cases, res):
    if r[0] != "R":
        k = ("revert", ndig(m)); agg[k] += 1; continue
    x = int(r[1])
    v = Fraction(m) * Fraction(10) ** e
    xm, xe, xL = dec(x)
    err = abs(val(x) - v) / (Fraction(10) ** dec(canon_of_value(v))[1])
    canon = is_canonical(x)
    d = ndig(m)
    k = (("d=38" if d == 38 else "d=72" if d == 72 else "d<38" if d < 38 else "38<d<72" if d < 72 else "d>72"),
         "canon" if canon else "NONCANON", "err<1" if err < 1 else "ERR>=1")
    agg[k] += 1
    ex.setdefault(k, (m, e, dec(x), float(err) if err < 10**300 else 'inf'))
for k in sorted(agg): print(k, agg[k], ex.get(k))
