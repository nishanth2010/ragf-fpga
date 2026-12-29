#!/usr/bin/env python3
"""Checks a generated circuit: python3 verify.py out/wls_filter.json [--frames 60] [--rtl]

1. an exact integer model of the circuit against the exact filter in double precision, on random and on worst-case
   inputs (sign patterns of single filter rows), as a share of the guarantee, and largest state against its limit;
2. with --rtl: the Verilog, simulated with Verilator, against the integer model, pixel for pixel, with pauses."""
import argparse, json, os, subprocess, sys, tempfile
from fractions import Fraction as F
import numpy as np


def flux(e, g, G):
    return np.where(e >= 8, 0, (g << G) >> np.minimum(e, 7))


def lap(b, eE, eS, f):
    l = np.zeros_like(b)
    q = f(eE[:, :, :-1], b[:, :, :-1] - b[:, :, 1:]); l[:, :, :-1] += q; l[:, :, 1:] -= q
    q = f(eS[:, :-1], b[:, :-1] - b[:, 1:]); l[:, :-1] += q; l[:, 1:] -= q
    return l


def integer(x, eE, eS, p):
    """bit-true model; x is centred. Returns y with FO fraction bits (clipped, centred) and the largest state."""
    K, Q, Fb, G, M, S = (p[k] for k in "KQFGMS")
    f = lambda e, g: flux(e, g, G)
    x = x.astype(np.int64)
    b1 = (x * p["CS"]) << Fb if p["EXACT"] else ((x * p["CS"] << Fb) + (1 << (p["T0"] - 1))) >> p["T0"]
    b2, pk = np.zeros_like(x), np.abs(b1).max()
    for j in range(K - 1, -1, -1):
        c = 2 if j == 0 else 1
        v = (x << (Fb + Q)) + b1 * (2 * M << (Q - S)) - M * ((lap(b1, eE, eS, f) << p["AL"]) + (c * M * b2 << p["BE"]))
        if j:
            b1, b2 = (v + (1 << (Q - 1))) >> Q, b1
            pk = max(pk, np.abs(b1).max())
    sh = p["T"] + Q + Fb - p["FO"] - p.get("PT", 0)
    y = ((v >> p.get("PT", 0)) * p["C"] + (1 << (sh - 1))) >> sh
    return np.clip(y, p["LO"], p["HI"]), int(pk)


def exact(x, eE, eS, rho, K):
    r, x = float(rho), x.astype(float)
    f = lambda e, g: np.where(e >= 8, 0.0, 2.0 ** -np.minimum(e, 7)) * g
    P = lambda b: b - lap(b, eE, eS, f) / 4
    b1, b2 = x / (1 - r), 0 * x
    for _ in range(K - 1):
        b1, b2 = x + 2 * r * P(b1) - r * r * b2, b1
    return (1 - r) / (1 + r) * (x + 2 * r * P(b1) - 2 * r * r * b2)


def states(x, eE, eS, rho, n):
    r, x = float(rho), x.astype(float)
    f = lambda e, g: np.where(e >= 8, 0.0, 2.0 ** -np.minimum(e, 7)) * g
    b1, b2 = x / (1 - r), 0 * x
    for _ in range(n - 1):
        b1, b2 = x + 2 * r * (b1 - lap(b1, eE, eS, f) / 4) - r * r * b2, b1
    return b1


def frames(n, H, W, lo, hi, rho, K, deep, order, rng):
    yy, xx = np.indices((H, W))
    X, E, S, kind = [], [], [], []
    for i in range(n):
        w = i % 6
        e, s = [(rng.integers(0, 9, (H, W)), rng.integers(0, 9, (H, W))), (np.zeros((H, W), int),) * 2,
                (np.where(rng.random((H, W)) < .3, 8, 0), np.where(rng.random((H, W)) < .3, 8, 0)),
                (np.full((H, W), rng.integers(0, 8)),) * 2,
                (np.where(rng.random((H, W)) < .5, 0, rng.integers(0, 4, (H, W))), np.where(rng.random((H, W)) < .5, 0, rng.integers(0, 4, (H, W)))),
                (np.zeros((H, W), int),) * 2][w]
        k = (i // 6) % 6
        if k == 0:
            x = rng.integers(lo, hi + 1, (H, W))
        elif k == 1:
            x = np.where((yy + xx) % 2, lo, hi)
        elif k == 2:
            x = np.clip(rng.normal((lo + hi) / 2, (hi - lo) / 9, (H, W)) + (hi - lo) * .3 * np.sign(xx - W / 2), lo, hi).round().astype(int)
        elif k == 3:
            x = np.where(rng.random((H, W)) < .5, lo, hi)
        else:                                     # worst case for one pixel: sign of one row of the error or of a state
            d = np.zeros((1, H, W)); d[0, H // 2, W // 2] = 1
            ee, ss = e[None], s[None]
            if k == 4 and not order:
                row = exact(d, ee, ss, rho, deep) - exact(d, ee, ss, rho, K)
            else:
                row = states(d, ee, ss, rho, K if k == 4 else max(2, K - i // 36 % 3))
            x = np.where(row[0] > 0, hi, lo)
        X.append(x); E.append(e); S.append(s); kind.append(k)
    return np.array(X), np.array(E), np.array(S), np.array(kind)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("json"); a.add_argument("--frames", type=int, default=72); a.add_argument("--rtl", action="store_true"); a.add_argument("--seed", type=int, default=1)
    o = a.parse_args()
    d = json.load(open(o.json)); p, s = d["parameters"], d["spec"]
    I = s.get("channels") or 1; gap = s.get("gap") or 0
    H, W, lo, hi, c0 = p["H"], s["width"], s["lo"], s["hi"], d["center"]
    rho = F(p["M"], 1 << p["S"]); deep = int(np.ceil(np.log(1e-15) / np.log(float(rho))))
    rng = np.random.default_rng(o.seed); order = s["reference"] == "order"
    x, eE, eS, kind = frames(o.frames, H, W, lo, hi, rho, p["K"], deep, order, rng)
    if s["contrast"]:
        m = x.mean((1, 2), keepdims=True); sd = np.sqrt(((x - m) ** 2).mean((1, 2), keepdims=True))
        x = np.clip(np.trunc(m + (x - m) * np.minimum(1, .99 * s["contrast"] / np.maximum(sd, 1e-9))), lo, hi).astype(int)
    y, pk = integer(x - c0, eE, eS, p)
    ref = np.clip(exact(x - c0, eE, eS, rho, p["K"] if order else deep), lo - c0, hi - c0)
    err = y / 2.0 ** p["FO"] - ref
    e = np.abs(err).max((1, 2)) if s["norm"] == "max" else np.sqrt((err ** 2).mean((1, 2)))
    G = d["design"]["error_total"]; lim = 2 ** (p["B"] - 1) - 1
    ok = e.max() <= G and pk <= d["design"]["largest_state"] + 1 and pk <= lim
    print(f"{os.path.basename(o.json)}: {o.frames} frames {W}x{H}, worst {s['norm']} error {e.max():.4f} of {G:.4f} guaranteed ({100*e.max()/G:.0f}%), "
          f"largest state {pk}, proved {d['design']['largest_state']}, word holds {lim}: {'PASS' if ok else 'FAIL'}")
    if o.rtl:
        if I > 1 or gap:                         # frames in groups of I share the weights of the first one and are interleaved; the gap carries noise
            n = len(x) // I * I; g = lambda a: np.stack([a[i:n:I] for i in range(I)], -1).reshape(n // I, H, W * I)
            same = lambda a: np.repeat(a[0:n:I], I, 0)
            eE, eS = same(eE), same(eS); y, _ = integer(x[:n] - c0, eE, eS, p)
            pad = lambda a, l, h: np.concatenate([a, rng.integers(l, h + 1, (n // I, H, gap))], 2)
            x, eE, eS, y = pad(g(x[:n]), lo, hi), pad(g(eE), 0, 15), pad(g(eS), 0, 15), np.concatenate([g(y), np.full((n // I, H, gap), 1 << 20)], 2)
            W = p["W"]
        here = os.path.dirname(os.path.abspath(__file__)); dd = os.path.dirname(os.path.abspath(o.json)); n = s["name"]
        with tempfile.TemporaryDirectory() as t:
            rec = np.zeros(x.shape, dtype=[("x", "<i2"), ("e", "u1"), ("s", "u1")]); rec["x"], rec["e"], rec["s"] = x, eE, eS
            open(f"{t}/in.bin", "wb").write(np.int32(len(x)).tobytes() + rec.tobytes())
            subprocess.run(["verilator", "--cc", "--exe", "--build", "-Wno-fatal", "-Wno-lint", "-DRG_CHECK", "--prefix", "Vdut", "--top-module", n, "--Mdir", f"{t}/o", "-CFLAGS",
                            f"-O2 -DTW={W} -DTH={H} -DYMSB={p['BX']+p['FO']}", f"{dd}/{n}.v", f"{dd}/rg_core.v", f"{here}/tb.cpp"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            for stall in "01":
                r = subprocess.run([f"{t}/o/Vdut", f"{t}/in.bin", f"{t}/out.bin", stall], capture_output=True, text=True, check=True).stdout.strip()
                q = np.fromfile(f"{t}/out.bin", "<i4"); w = (y + (c0 << p["FO"])).ravel()
                bad = -1 if len(q) < len(w) else int(((q[:len(w)] != w) & (w < 1 << 19)).sum())
                good = bad == 0 and "OVERFLOW" not in r and "wrong 0" in r and f"latency {d['design']['latency_clocks']}," in r
                ok &= good
                print(f"  Verilog, pauses {'on' if stall == '1' else 'off'}: {bad} of {len(w)} pixels wrong; {r}: {'PASS' if good else 'FAIL'}")
    sys.exit(not ok)


if __name__ == "__main__":
    main()
