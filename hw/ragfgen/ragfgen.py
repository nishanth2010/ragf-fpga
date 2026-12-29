#!/usr/bin/env python3
"""ragfgen: from an allowed error to a filter circuit that is proved to keep it.

  python3 ragfgen.py --mu 1 --error 1 --width 1920 --height 1080 --out my_filter

The circuit solves  min |y-x|^2 + mu * sum w_ij (y_i-y_j)^2  on the 4-neighbour pixel graph, one pixel per clock.
The weights w_ij = 2^-e (e = 0..7) or 0 arrive with the pixels and may change at every pixel and every frame.
The guarantee holds for every image and every weight pattern; nothing is estimated from sample images.
See certify.py for the proofs and README.md for the meaning of each option.
"""
import argparse
import json
import math
import os
import shutil
from fractions import Fraction as F
from functools import lru_cache

from certify import Filter, UP

EMAX = 7                                         # largest shift of a weight
HERE = os.path.dirname(os.path.abspath(__file__))


def bits(v):                                     # signed word that holds -v..v
    return math.ceil(v).bit_length() + 1


def csd(c):                                      # adders of a constant multiplication, roughly
    n = 0
    while c:
        if c & 1:
            c -= 2 - (c & 3)
            n += 1
        c >>= 1
    return n


def rho_from_mu(mu, tol):
    """rho = m/2^s with the fewest bits whose mu = rho/(2 (1-rho)^2) is within the relative tolerance"""
    a = 2 * float(mu)
    r = ((2 * a + 1) - math.sqrt(4 * a + 1)) / (2 * a)
    for s in range(1, 13):
        c = F(min(max(round(r * 2 ** s), 1), 2 ** s - 1), 2 ** s)
        if abs(float(mu_from_rho(c)) - mu) <= tol * mu:
            return c
    raise SystemExit("No usable rho for this mu; raise --mu-tolerance.")


def mu_from_rho(r):
    return r / (2 * (1 - r) ** 2)


class Design:
    """One choice of every free number, its proved error and its size."""

    def __init__(d, flt, K, Fb, G, spec):
        d.flt, d.K, d.F, d.G, d.spec = flt, K, Fb, G, spec
        r = flt.r
        d.m, d.s = r.numerator, r.denominator.bit_length() - 1
        assert r.denominator == 1 << d.s and K >= 2
        d.Q = max(2 * d.s, d.s + G + 1)
        d.al, d.be = d.Q - d.s - G - 1, d.Q - 2 * d.s
        lo, hi = spec["lo"], spec["hi"]
        d.c0 = (lo + hi + 1) // 2                 # removed before the filter, added after it
        d.M = max(hi - d.c0, d.c0 - lo)
        d.BX = bits(d.M) if hi - d.c0 >= d.c0 - lo else max(bits(hi - d.c0), (d.M - 1).bit_length() + 1)
        half = (hi - lo) / 2                      # constants pass exactly, so only half the range counts
        d.contrast = min(half, spec["contrast"]) if spec["contrast"] else half
        lsb = 2.0 ** -Fb

        # start value x/(1-rho)
        d.start_exact = (1 / (1 - r)).denominator == 1
        if d.start_exact:
            d.t0, d.cs, h0 = 0, int(1 / (1 - r)), 0.0
        else:
            d.t0 = d.BX + Fb + 4
            d.cs = round(2 ** d.t0 / (1 - r))
            h0 = 0.5 + float(abs(F(d.cs, 2 ** d.t0) - 1 / (1 - r))) * d.M / lsb
        # each of four fluxes is rounded down by less than one unit, two enter with each sign
        lost = 2 * max(0.0, 1 - 2.0 ** (G - EMAX))
        d.flux = float(2 * r) * lost / 2 ** (G + 2)
        h = 0.5 + d.flux
        d.h, d.h0 = h, h0

        # word length of the states
        d.peak = 0.0
        d.start_peak = float(1 / (1 - r)) * d.M / lsb + h0
        for n in range(1, K + 1):                 # n = 1 is the start value, K-1 computed states follow
            v = flt.state_gain(n) * d.M / lsb + h * sum(flt.round_gain(k) for k in range(n - 1))
            v += h0 * flt.round_gain(n - 1)
            d.peak = max(d.peak, v)
        d.B = d.Bproof = bits(d.peak * UP)
        d.ipeak = d.interval()
        if spec.get("words") == "interval":
            d.B = bits(d.ipeak * UP)
        elif spec.get("words"):
            d.B = int(spec["words"])               # no proof unless it is at least Bproof

        # error, by source
        rms = spec["norm"] == "rms"
        og = (lambda j: float(2 * flt.C * r ** j)) if rms else flt.out_gain
        e = d.err = {}
        if spec["reference"] == "ideal":
            e["finite order"] = (float(flt.order_rms(K)) if rms else flt.order_max(K)) * d.contrast
            ymax = d.M
        else:
            e["finite order"] = 0.0
            ymax = d.M if rms else flt.poly_gain(K) * d.M
        e["states"] = (h * sum(og(j) for j in range(1, K)) + h0 * og(K)) * lsb
        d.PT = spec.get("cut") or 0
        e["last line"] = float(flt.C) * (d.flux + (2.0 ** d.PT - 1) / 2 ** d.Q) * lsb     # rounded-down fluxes and the bits dropped before the scale
        sofar = sum(e.values())
        d.ok = False
        d.FO = None
        for FO in range(spec["out_bits_min"], spec["out_bits_max"] + 1):
            left = spec["error"] - sofar - 2.0 ** -(FO + 1)
            if left <= 0:
                continue
            ys = ymax + sofar                     # largest output before the scale
            cand = []
            for t in ([spec["scale_bits"]] if spec.get("scale_bits") else range(3, 26)):
                c = round(flt.C * 2 ** t)
                es = float(abs(F(c, 2 ** t) - flt.C) / flt.C) * ys
                if c and es <= left:
                    cand.append((csd(c), t, c, es))
            if cand:
                _, d.t, d.c, es = min(cand)
                d.FO = FO
                e["scale"], e["output rounding"] = es, 2.0 ** -(FO + 1)
                d.ok = True
                break
        d.total = sum(e.values()) * UP if d.ok else math.inf
        d.ymax = ymax + sofar
        # largest single pixel of the unclipped output: an RMS limit does not limit one pixel
        cap = flt.poly_gain(K) * d.M
        if spec["reference"] == "ideal":           # the ideal output stays in range, so range + order error also bounds it
            cap = min(cap, d.M + flt.order_max(K) * half)
        pix = (h * sum(flt.out_gain(j) for j in range(1, K)) + h0 * flt.out_gain(K) + float(flt.C) * d.flux) * lsb
        d.ypix = (cap + pix) * UP
        if d.ok:
            d.size()

    def interval(d, last=False):
        """largest state, or last sum, by interval arithmetic: every state is only known to lie in -a..a"""
        r, X = float(d.flt.r), d.M * 2.0 ** d.F
        a, b = float(1 / (1 - d.flt.r)) * X + d.h0, 0.0
        top = a
        for _ in range(d.K - 1):
            a, b = X + 2 * r * a + r * r * b + d.h, a
            top = max(top, a)
        return X + 2 * r * a + 2 * r * r * b + d.flux if last else top

    def size(d):
        """widths of the data path, and a planning estimate of the area (synthesis decides)"""
        B, G, m, Q = d.B, d.G, d.m, d.Q
        top = 2 ** (B - 1)
        d.WG = B + 1 + G
        d.WA = bits(2 * m * top * 2 ** d.be + 2 ** (B + G) * 2 ** d.al)          # b2 is doubled in the last stage
        d.WL = bits(2 * m * top * 2 ** d.be + 4 * 2 ** (B + G) * 2 ** d.al)
        d.WV = bits(2 ** Q * d.ymax * 2 ** d.F / float(d.flt.C) + 2 ** Q) + 1
        if d.spec.get("words") == "interval":
            d.WV = bits(2 ** Q * d.interval(True) * UP)
        else:
            d.WV = max(d.WV, bits(2 ** Q * d.ypix * 2 ** d.F / float(d.flt.C) + 2 ** Q))   # proved for every pixel
        if d.spec.get("seen_sum"):                # tests only, no proof: the word that held every last sum seen
            d.WV = bits(d.spec["seen_sum"])
        d.WN = max(d.WV, B + Q + 1)
        d.WC = d.WV + d.c.bit_length()
        vm = d.interval(True) if d.spec.get("words") == "interval" else d.ypix * 2 ** d.F / float(d.flt.C) + 1
        if d.spec.get("seen_sum"):
            vm = d.spec["seen_sum"] / 2 ** Q
        need = bits(2 ** Q * vm * UP * d.c / 2 ** d.PT + 2 ** (d.t + Q + d.F - d.FO - d.PT - 1))      # product and rounding constant together
        d.WCmore = max(0, need - d.WC)
        d.WC += d.WCmore
        W, I = d.spec["width"], d.spec.get("channels") or 1
        W = W * I + (d.spec.get("gap") or 0)      # tokens per line
        d.latency = d.K * (W + 7) + 2 + (0 if d.start_exact else 2)
        d.line = d.BX + 8 + d.WA + B
        first = d.BX + 8 + (d.WA + 0 if d.start_exact else d.WA + B)

        def ram(dw):                              # half block RAMs of one line
            per = 36 if W <= 512 else 18 if W <= 1024 else 9 if W <= 2048 else 4
            return math.ceil(dw / per)
        d.bram = (ram(first) + (d.K - 1) * ram(d.line)) / 2
        cm = csd(m) - 1
        stage = 2 * B + 4 * d.WG + d.WA * (1 + cm) + 2 * d.WL + d.WN * (3 + cm) + 1.3 * d.line
        d.lut = d.K * stage + d.WC * csd(d.c)
        d.cost = d.lut / 53200 + d.bram / 140     # share of an XC7Z020

    def table(d):
        return dict(rho=str(d.flt.r), mu=float(mu_from_rho(d.flt.r)), stages=d.K, state_fraction_bits=d.F, flux_guard_bits=d.G,
                    state_bits=d.B, largest_state=round(d.peak, 1), state_limit=2 ** (d.B - 1) - 1,
                    state_bits_by_interval_arithmetic=bits(d.ipeak * UP), state_bits_proved=d.Bproof, bits_dropped_before_scale=d.PT,
                    output_fraction_bits=d.FO, scale=f"{d.c}/{2 ** d.t}", start=f"{d.cs}/{2 ** d.t0}",
                    error={k: round(v, 5) for k, v in d.err.items()}, error_total=round(d.total, 5),
                    allowed=d.spec["error"], line_bits=d.line, latency_clocks=d.latency,
                    planning_block_ram=d.bram, planning_lut=round(d.lut))


def _poly_gain(s, K):
    from certify import gain
    return gain(s.p(K))


Filter.poly_gain = lru_cache(None)(_poly_gain)


def search(spec, flt, kmax=64):
    """Smallest circuit that keeps the allowed error.  All stage counts from the smallest possible one are tried
    until a longer filter can no longer be cheaper; for each, all pairs of fraction and guard bits."""
    best, all_ = None, []
    Ks = [spec["stages"]] if spec["stages"] else range(2, kmax + 1)
    worse = 0
    for K in Ks:
        here = None
        if spec["reference"] == "ideal":
            span = min(spec["contrast"] or math.inf, (spec["hi"] - spec["lo"]) / 2)
            room = spec["error"] - 2.0 ** -(spec["out_bits_max"] + 1)
            if float(flt.order_rms(K)) * span >= room:            # never above the bound per pixel
                continue
            if spec["norm"] == "max" and flt.order_max(K) * span >= room:
                continue
        for Fb in ([spec["fraction"]] if spec.get("fraction") is not None else range(0, 13)):
            for G in ([spec["guard"]] if spec.get("guard") is not None else range(0, EMAX + 1)):
                d = Design(flt, K, Fb, G, spec)
                if d.ok:
                    all_.append(d)
                    if here is None or d.cost < here.cost:
                        here = d
            if here and Fb > here.F + 2:
                break
        if here:
            if best is None or here.cost < best.cost:
                best, worse = here, 0
            else:
                worse += 1
                if worse == 3:
                    break
    return best, all_


def emit(d, out):
    os.makedirs(out, exist_ok=True)
    s = d.spec
    name = s["name"]
    lohi = [(v - d.c0) << d.FO for v in (s["lo"], s["hi"])]
    WO = d.BX + d.FO
    I = s.get("channels") or 1
    R = s["width"] * I
    W = R + (s.get("gap") or 0)
    if s.get("noclip"):                       # the whole output word; the proof shows that it is never left
        lohi = [-2 ** (WO - 1), 2 ** (WO - 1) - 1]
        assert (d.flt.poly_gain(d.K) * d.M + sum(d.err.values())) * 2 ** d.FO * UP < 2 ** (WO - 1) - 1, 'output word too short without clipping'
    p = dict(W=W, H=s["height"], K=d.K, BX=d.BX, B=d.B, F=d.F, G=d.G, FO=d.FO, M=d.m, S=d.s, Q=d.Q, AL=d.al, BE=d.be,
             WA=d.WA, WL=d.WL, WN=d.WN, WV=d.WV, WC=d.WC, C=d.c, T=d.t, CS=d.cs, T0=d.t0, EXACT=int(d.start_exact), LO=lohi[0], HI=lohi[1], ILV=I, R=R, PT=d.PT)
    inst = ", ".join(f".{k}({v})" for k, v in p.items())
    err = "\n".join(f"//   {k:16s} {v:9.5f}" for k, v in d.err.items())
    ref = "the exact least-squares filter" if s["reference"] == "ideal" else f"the exact {d.K}-stage filter"
    kind = "every pixel of every image" if s["norm"] == "max" else "the RMS error of every image"
    with open(f"{out}/{name}.v", "w") as f:
        f.write(f"""// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = {d.flt.r}, mu = {float(mu_from_rho(d.flt.r)):.5g}, {d.K} stages, {s['width']}x{s['height']}, input {s['lo']}..{s['hi']}, one pixel per clock.
{'// NO GUARANTEE: chosen by tests on images only.  The lines below hold only if no word overflows.' + chr(10) if s.get('seen_sum') else ''}// Guarantee: {kind} is within {d.total:.5f} (allowed {s['error']}) of {ref},
// for every image and every weight pattern{'' if s.get('noclip') else ', after clipping to the input range'}.  Parts:
{err}
{f'// WITHOUT PROOF: words of {d.B} bits are shorter than the {d.Bproof} bits the proof needs.' + chr(10) if d.B < d.Bproof else ''}{f'// {I} interleaved channels with the same weights, then {W - R} empty tokens after each line.' + chr(10) if W != s['width'] else ''}// No state can exceed {d.peak:.1f}; words of {d.B} bits hold {2 ** (d.B - 1) - 1}.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency {d.latency} enabled clocks.
module {name}(input clk, input en, input first, input {'signed ' if s['lo'] < 0 else ''}[{max(bits(max(abs(s['lo']), s['hi'])) - (s['lo'] >= 0), 1) - 1}:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [{WO}:0] y);
  // y has {d.FO} fraction bits
  wire signed [{d.BX - 1}:0] xc = {'x' if d.c0 == 0 else f"$signed({{1'b0, x}}) - {d.c0}"};
  wire signed [{WO - 1}:0] yc;
  rg_pass #({inst}) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc{'' if d.c0 == 0 else f" + {d.c0 << d.FO}"};
endmodule
""")
    shutil.copy(f"{HERE}/rg_core.v", out)
    rep = dict(spec=s, design=d.table(), parameters=p, center=d.c0)
    json.dump(rep, open(f"{out}/{name}.json", "w"), indent=1)
    return rep


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--error", type=float, required=True, help="allowed error in input units (grey levels)")
    a.add_argument("--norm", choices=["max", "rms"], default="max", help="max: every pixel; rms: per image")
    a.add_argument("--reference", choices=["ideal", "order"], default="ideal", help="ideal: the exact least-squares filter; order: the exact filter with --stages stages, so only rounding counts")
    g = a.add_mutually_exclusive_group(required=True)
    g.add_argument("--mu", type=float, help="smoothing strength (rounded to the nearest one the circuit can have)")
    g.add_argument("--rho", type=F, help="or directly rho = m/2^s, for example 3/4")
    a.add_argument("--mu-tolerance", type=float, default=0.02, help="relative; the guarantee is for the mu that is reported")
    a.add_argument("--stages", type=int, help="fix the number of stages")
    a.add_argument("--range", type=int, nargs=2, default=[0, 255], metavar=("LO", "HI"))
    a.add_argument("--contrast", type=float, help="promise: RMS distance of an image from its mean never exceeds this (only with --norm rms)")
    a.add_argument("--out-bits", type=int, nargs=2, default=[0, 6], metavar=("MIN", "MAX"), help="fraction bits of the output")
    a.add_argument("--fraction-bits", type=int, dest="fraction", help="fix the fraction bits of the states")
    a.add_argument("--guard-bits", type=int, dest="guard", help="fix the guard bits of the fluxes")
    a.add_argument("--scale-bits", type=int, help="fix the fraction bits of the output constant")
    a.add_argument("--cut", type=int, default=0, help="bits dropped before the output constant (counted in the error)")
    a.add_argument("--words", help="state word: proven (default), interval, or a number of bits (no proof if shorter)")
    a.add_argument("--no-clip", action="store_true", dest="noclip")
    a.add_argument("--channels", type=int, default=1, help="interleaved channels that share the weights")
    a.add_argument("--gap", type=int, default=0, help="empty tokens after each line")
    a.add_argument("--width", type=int, default=1920)
    a.add_argument("--height", type=int, default=1080)
    a.add_argument("--name", default="wls_filter")
    a.add_argument("--out", default="out")
    o = a.parse_args(argv)
    if o.contrast and o.norm != "rms":
        a.error("--contrast needs --norm rms")
    if o.reference == "order" and not o.stages:
        a.error("--reference order needs --stages")
    if o.stages is not None and o.stages < 2:
        a.error("at least 2 stages")
    if o.width < 16 or o.height < 2:
        a.error("image too small")
    rho = o.rho or rho_from_mu(o.mu, o.mu_tolerance)
    if not 0 < rho < 1 or rho.denominator & (rho.denominator - 1):
        a.error("rho must be m/2^s between 0 and 1")
    spec = dict(error=o.error, norm=o.norm, reference=o.reference, stages=o.stages, lo=o.range[0], hi=o.range[1], contrast=o.contrast,
                out_bits_min=o.out_bits[0], out_bits_max=o.out_bits[1], width=o.width, height=o.height, name=o.name, fraction=o.fraction, guard=o.guard, scale_bits=o.scale_bits, cut=o.cut,
                words=None if o.words == "proven" else o.words, noclip=o.noclip, channels=o.channels, gap=o.gap)
    best, _ = search(spec, Filter(rho))
    if best is None:
        raise SystemExit("No design keeps this error. Allow more error, more output fraction bits (--out-bits) or more stages.")
    if best.latency >= o.width * o.height:
        raise SystemExit("The image has fewer rows than the filter has stages; the first-pixel mark needs latency < one image.")
    rep = emit(best, o.out)
    print(json.dumps(rep["design"], indent=1))
    return rep


if __name__ == "__main__":
    main()
