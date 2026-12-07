#!/usr/bin/env python3
"""Boundary-focused differential fuzz: exponents around the M/L switch (-18 / -52), equal exponents,
mantissas at 10^k, 10^k-1, and near-cancellation. Reports root-cause buckets."""
import random, sys, collections
sys.path.insert(0, "/home/claude/blind2/2025-04-forte")
from f128ref import *
proj = sys.argv[1]; seed = int(sys.argv[2]); n = int(sys.argv[3])
rng = random.Random(seed)
def mant(rng, nd):
    c = rng.random()
    if c < 0.15: return 10 ** (nd - 1)
    if c < 0.3: return 10 ** nd - 1
    if c < 0.4: return 10 ** (nd - 1) + rng.randint(1, 1000)
    if c < 0.5: return 10 ** nd - rng.randint(1, 1000)
    return rnd_digits(rng, nd)
def bnum(rng):
    s = rng.choice([1, -1])
    if rng.random() < 0.5:
        return enc(s * mant(rng, 38), rng.randint(-40, -18), False)
    return enc(s * mant(rng, 72), rng.randint(-51, -30), True)
ops = ["add", "sub", "mul", "div", "divL", "sqrt", "lt", "le", "gt", "ge"]
cases = []
for _ in range(n):
    op = rng.choice(ops)
    a = bnum(rng)
    if op == "sqrt":
        cases.append((op, a & ~SIGN, 0)); continue
    b = bnum(rng) if rng.random() < 0.6 else near(rng, a)
    cases.append((op, a, b))
res = run_forge(proj, [f"{OPS[o]} {a} {b}" for o, a, b in cases], f"bnd{seed}")
cnt = collections.Counter(); ex = {}
for (op, a, b), r in zip(cases, res):
    st, det = check(op, a, b, r)
    k = (op, st)
    if st == "BAD_noncanon" and r[0] == "R":
        m, e, L = dec(int(r[1]))
        k = (op, st, "72d-unflagged" if (not L and ndig(m) == 72) else ("38d-M-exp>-18" if (not L and ndig(m) == 38 and e > -18) else "other"))
    cnt[k] += 1
    ex.setdefault(k, (dec(a), dec(b), dec(int(r[1])) if r[0] == "R" else r, det))
for k in sorted(cnt):
    print(k, cnt[k])
    if k[1] != "ok": print("    ", ex[k])
