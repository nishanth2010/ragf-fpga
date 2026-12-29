#!/usr/bin/env python3
"""Independent test of certify.py on explicit matrices P: no entry of P, Q, C, E is negative, and no absolute row
sum of a state, rounding or output polynomial exceeds its certified gain."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from fractions import Fraction as F
from certify import Filter, BASE, add
rng = np.random.default_rng(5); n = 7; N = n * n; worst = {}
def Pm(m):
    f = [lambda: 2.0 ** -rng.integers(0, 8, (n, n)) * (rng.random((n, n)) < .8), lambda: (rng.random((n, n)) < rng.random()) * 1., lambda: np.ones((n, n)), lambda: rng.random((n, n)), lambda: np.where(rng.random((n, n)) < .5, 1., rng.choice([.5, .25, 0]))][m % 5]
    L = np.zeros((N, N)); a, b = f(), f()
    for i in range(n):
        for j in range(n):
            u = i * n + j
            for v, w in ((u + 1, a[i, j]) if j < n - 1 else (None, 0), (u + n, b[i, j]) if i < n - 1 else (None, 0)):
                if v is not None: L[u, u] += w; L[v, v] += w; L[u, v] -= w; L[v, u] -= w
    return np.eye(N) - L / 4
flt = [Filter(F(1, 2)), Filter(F(21, 32)), Filter(F(3, 4)), Filter(F(7, 8))]
G = {}
for f in flt:
    for k in (3, 5, 8, 12): G[f, "state", k] = (f.state(k), f.state_gain(k))
    for K in (4, 8): G[f, "order", K] = (add((F(1), f.p(60)), (F(-1), f.p(K))), f.order_max(K))
low = 9.
for t in range(150):
    P = Pm(t); T = [np.eye(N), P]
    for _ in range(60): T.append(2 * P @ T[-1] - T[-2])
    ev = lambda c: sum(float(x) * T[i] for i, x in enumerate(c) if x)
    low = min(low, min(ev(b).min() for b in BASE.values()))
    for k, (c, g) in G.items(): worst[k] = max(worst.get(k, 0), np.abs(ev(c)).sum(1).max() / g)
print("smallest entry of P, Q, C, E:", low, "PASS" if low > -1e-12 else "FAIL")
for k, v in worst.items(): print("rho", k[0].r, k[1], k[2], f"largest row sum / certified gain = {v:.3f}", "PASS" if v <= 1 else "FAIL")
