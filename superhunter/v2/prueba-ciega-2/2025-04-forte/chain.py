#!/usr/bin/env python3
"""Chained differential fuzz: outputs of round k feed round k+1 (exercises non-canonical-but-legal inputs
such as divL outputs and toPackedFloat L-inputs with small exponents). Inputs that are non-canonical because of
the already-known add/sub L-flag bug are tagged so new root causes can be told apart."""
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *

proj = sys.argv[1]; seed = int(sys.argv[2]); rounds = int(sys.argv[3]); n = int(sys.argv[4])
rng = random.Random(seed)
pool = [rnd_canon(rng) for _ in range(200)]
for _ in range(100):  # legal non-canonical: L mantissa with small exponent (divL style)
    pool.append(enc(rng.choice([-1, 1]) * rnd_digits(rng, 72), rng.randint(-400, -52), True))
ops = ["add", "sub", "mul", "div", "divL", "sqrt", "lt", "gt", "le", "ge"]
tot = collections.Counter()
bad = collections.defaultdict(list)
def badflag(x):
    if x == 0: return False
    m, e, L = dec(x)
    return (not L) and ndig(m) == 72   # unflagged 72-digit mantissa (known bug N-01)
for rd in range(rounds):
    cases = []
    for _ in range(n):
        op = rng.choice(ops)
        a = rng.choice(pool)
        if op == "sqrt":
            a &= ~SIGN; b = 0
        else:
            b = rng.choice(pool) if rng.random() < 0.6 else near(rng, a)
        cases.append((op, a, b))
    res = run_forge(proj, [f"{OPS[o]} {a} {b}" for o, a, b in cases], f"chain{seed}")
    newpool = []
    for (op, a, b), r in zip(cases, res):
        st, det = check(op, a, b, r)
        tainted = badflag(a) or badflag(b)
        tot[(op, st, "tainted" if tainted else "clean")] += 1
        if st.startswith("BAD") and not tainted:
            bad[(op, st)].append((a, b, r, det))
        if r[0] == "R" and op not in ("lt", "gt", "le", "ge"):
            x = int(r[1])
            if x and ndig(dec(x)[0]) in (38, 72) and abs(dec(x)[1]) < 3000:
                newpool.append(x)
    pool = (pool + newpool)[-600:]
for k in sorted(tot): print(k, tot[k])
for k, v in bad.items():
    print("====", k, len(v))
    for a, b, r, det in v[:3]:
        print("  a", dec(a), "\n  b", dec(b), "\n  r", dec(int(r[1])) if r[0] == "R" else r, det)
