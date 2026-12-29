"""Certified gains of polynomials of the pixel-graph matrix P = I - L/4.

P is only known to be: symmetric, non-negative, rows sum to one, at most four neighbours per pixel, every
off-diagonal entry at most 1/4.  Everything here holds for EVERY such P, so for every image and weight table.

gain(T) returns an upper bound of max_i sum_j |T(P)_ij|, the largest possible |output| for an input of
magnitude one.  T is split exactly (rational arithmetic) as

    T(P) = sum_k c_k M_k(P) + sum_m R_m(P),

M_k are products of matrices proved to have no negative entry (P, Q, C, E; supplement S-IX), so a term costs
|c_k| M_k(1).  R_m has degree m; a row of it has 2-norm at most max|R_m| on [-1,1] and at most 2m^2+2m+1
non-zero entries, so it costs sqrt(2m^2+2m+1) max|R_m| (Cauchy-Schwarz).  A linear program only proposes the
split; the bound is recomputed from the rounded split, so an inaccurate solver can never give a wrong bound.
"""
from fractions import Fraction as F
from functools import lru_cache
import math
import numpy as np
from numpy.polynomial import chebyshev as C
from scipy.optimize import linprog

ONE = (F(1),)
UP = 1 + 1e-9                                    # covers float rounding in the final sums


def add(*terms):                                 # terms: (factor, chebyshev coefficients)
    n = max(len(p) for _, p in terms)
    out = [F(0)] * n
    for f, p in terms:
        for i, x in enumerate(p):
            out[i] += f * x
    return tuple(out)


def mul(p, q):                                   # T_a T_b = (T_{a+b} + T_|a-b|)/2
    out = [F(0)] * (len(p) + len(q) - 1)
    for a, x in enumerate(p):
        if x:
            for b, y in enumerate(q):
                if y:
                    out[a + b] += x * y / 2
                    out[abs(a - b)] += x * y / 2
    return tuple(out)


def cheb(k):
    return (F(0),) * k + (F(1),)


def from_powers(c):
    out, pw = (F(0),), ONE
    for x in c:
        out = add((F(1), out), (F(x), pw))
        pw = mul(pw, cheb(1))
    return out


# proved to have no negative entry for every admissible P
BASE = {"P": from_powers([0, 1]),
        "Q": from_powers([F(-1, 5), 0, 1]),
        "C": from_powers([0, F(-1, 3), 0, 1]),
        "E": from_powers([F(-1, 48), F(-3, 8), F(1, 6), 1])}
DEG = {"P": 1, "Q": 2, "C": 3, "E": 3}


@lru_cache(None)
def cone(dmax):
    out = {(): ONE}

    def rec(i, key, cur, d):
        names = list(BASE)
        for j in range(i, len(names)):
            if d + DEG[names[j]] <= dmax:
                k, p = key + (names[j],), mul(cur, BASE[names[j]])
                out[k] = p
                rec(j, k, p, d + DEG[names[j]])
    rec(0, (), ONE, 0)
    return out


def ball(m):
    return math.sqrt(2 * m * m + 2 * m + 1)


def sup(p):
    """Rigorous upper bound of max |p| on [-1,1]: p(cos t) is a cosine polynomial of degree d, so
    max|p| <= (largest value on N equal steps of t) / cos(pi d / 2N)."""
    p = list(p)
    while len(p) > 1 and p[-1] == 0:
        p.pop()
    d = len(p) - 1
    if d == 0:
        return abs(float(p[0])) * UP
    N = 64 * d
    f = np.array([float(x) for x in p])
    v = np.abs(C.chebval(np.cos(np.pi * np.arange(N + 1) / N), f)).max()
    return (v / math.cos(math.pi * d / (2 * N)) + 1e-13 * np.abs(f).sum() * d) * UP


def simple(p):
    """Cauchy-Schwarz for the whole polynomial: no split."""
    return ball(len(p) - 1) * sup(p)


@lru_cache(None)
def gain(T, dcone=9):
    T = tuple(T)
    d = len(T) - 1
    one = float(sum(T))
    if d == 0:
        return abs(one) * UP
    cn = cone(min(d, dcone))
    keys = list(cn)
    ms = [m for m in range(1, d + 1) if m <= 12 or m == d or (m - 12) % 3 == 0]
    N = 6 * d + 1
    t = np.cos(np.linspace(0, np.pi, N))
    V = C.chebvander(t, d)
    nk = len(keys)
    off, idx = 2 * nk, {}
    for m in ms:
        idx[m] = off
        off += m + 2                              # m+1 coefficients, one maximum
    cost = np.zeros(off)
    Aeq = np.zeros((d + 1, off))
    for i, k in enumerate(keys):
        v = np.array([float(x) for x in cn[k]])
        cost[i] = cost[nk + i] = v.sum()
        Aeq[:len(v), i] = v
        Aeq[:len(v), nk + i] = -v
    rows = np.zeros((2 * N * len(ms), off))
    for q, m in enumerate(ms):
        o = idx[m]
        cost[o + m + 1] = ball(m)
        Aeq[range(m + 1), range(o, o + m + 1)] = 1
        rows[2 * N * q:2 * N * q + N, o:o + m + 1] = V[:, :m + 1]
        rows[2 * N * q + N:2 * N * (q + 1), o:o + m + 1] = -V[:, :m + 1]
        rows[2 * N * q:2 * N * (q + 1), o + m + 1] = -1
    bounds = [(0, None)] * (2 * nk)
    for m in ms:
        bounds += [(None, None)] * (m + 1) + [(0, None)]
    r = linprog(cost, A_ub=rows, b_ub=np.zeros(len(rows)), A_eq=Aeq, b_eq=[float(x) for x in T], bounds=bounds,
                method="highs")
    best = float(simple(T))
    if r.status == 0:
        q = lambda x: F(round(x * 2 ** 24), 2 ** 24)
        rest, val = T, 0.0
        for i, k in enumerate(keys):
            c = q(r.x[i] - r.x[nk + i])
            if c:
                rest = add((F(1), rest), (-c, cn[k]))
                val += float(abs(c) * sum(cn[k]))
        for m in ms[:-1]:
            R = tuple(q(x) for x in r.x[idx[m]:idx[m] + m + 1])
            if any(R):
                rest = add((F(1), rest), (F(-1), R))
                val += ball(m) * sup(R)
        val += ball(d) * sup(rest)                # exact remainder, so the split is an identity
        best = min(best, val * UP)
    return float(best)


class Filter:
    """Polynomials of the scaled Clenshaw recurrence for one rho, with certified gains."""

    def __init__(s, rho):
        s.r = F(rho)
        assert 0 < s.r < 1
        s.C = (1 - s.r) / (1 + s.r)
        s.S = [None, (1 / (1 - s.r),)]            # S[n]: n-th computed state as a polynomial in P

    def state(s, n):
        while len(s.S) <= n:
            m = len(s.S)
            t = [(F(1), ONE), (2 * s.r, mul(cheb(1), s.S[m - 1]))]
            if m > 2:
                t.append((-s.r ** 2, s.S[m - 2]))
            s.S.append(add(*t))
        return s.S[n]

    def limit_tail(s, N):
        """gain of (limit of the states) - S[N], from |S[m+1] - S[m]| and |U_k| <= k+1"""
        r, v = float(s.r), 0.0
        for m in range(N, N + 4000):
            step = ball(m) * (3 * m + m - 1) * r ** m / (1 - r)
            v += step
            if step < 1e-15:
                break
        return v * 1.000001

    @lru_cache(None)
    def state_gain(s, n):
        """The states tend to G = (1 + rho^2 - 2 rho P)^-1, which has no negative entry and rows that sum to
        1/(1-rho)^2.  S[n] = g G + (S[n] - g S[N]) - g (G - S[N]) for any g; the best g counts."""
        dc = 9 if n < 8 else 12
        best, N = gain(s.state(n), dc), n + 14
        if n >= 6:
            g1 = float(1 / (1 - s.r) ** 2) + s.limit_tail(N)
            for g in (F(1, 2), F(3, 4), F(1)):
                if float(g) * g1 < best:
                    rest = add((F(1), s.state(n)), (-g, s.state(N)))
                    best = min(best, (float(g) * g1 + gain(rest, dc)) * UP)
        return best

    def interval_gain(s, n):
        """what plain interval arithmetic gives for the same state (for comparison)"""
        r, a, b = float(s.r), 1 / (1 - float(s.r)), 0.0
        for _ in range(n - 1):
            a, b = 1 + 2 * r * a + r * r * b, a
        return a

    @lru_cache(None)
    def round_gain(s, k):
        """gain of rho^k U_k(P): error of one state seen k states later"""
        a, b = ONE, (F(0), F(2))
        for _ in range(k):
            a, b = b, add((F(2), mul(cheb(1), b)), (F(-1), a))
        return gain(tuple(s.r ** k * x for x in a))

    @lru_cache(None)
    def out_gain(s, j):
        """largest effect on the output of an error of size one in the state of index j"""
        return float(2 * s.C * s.r ** j) * gain(cheb(j)) * UP

    @lru_cache(None)
    def p(s, K):
        c = [s.C] + [2 * s.C * s.r ** k for k in range(1, K)] + [2 * s.C * s.r ** K / (1 - s.r)]
        return tuple(c)

    def order_rms(s, K):
        """Proposition 2: exact maximum of |f - p_K| on [-1,1]"""
        return 4 * s.r ** (K + 1) / (1 + s.r) ** 2

    @lru_cache(None)
    def order_max(s, K, span=14):
        """bound of the absolute row sum of f(P) - p_K(P)"""
        n, tail = K + span, 0.0
        first = gain(add((F(1), s.p(n)), (F(-1), s.p(K))), 6)
        # f - p_n = sum_{k>=n} (p_{k+1} - p_k), each 2 rho^{k+1}/(1+rho) (T_{k+1} - T_k), sup 2, degree k+1
        r = float(s.r)
        for k in range(n, n + 4000):
            step = 4 * r ** (k + 1) / (1 + r) * ball(k + 1)
            tail += step
            if step < 1e-15:
                break
        return (first + tail * 1.000001) * UP
