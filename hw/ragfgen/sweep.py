"""allowed error against circuit size at 1920x1080 (planning estimates)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fractions import Fraction as F
from ragfgen import *
b = dict(stages=None, lo=0, hi=255, contrast=None, out_bits_min=0, out_bits_max=6, width=1920, height=1080, name="x", reference="ideal")
r, norm = F(sys.argv[1]), sys.argv[2]; f = Filter(r)
for e in (0.6, 1, 2, 4, 8):
    d, _ = search(dict(b, error=e, norm=norm), f)
    if d: print(f"| {float(mu_from_rho(r)):g} | {norm} | {e:g} | {d.total:.3f} | {d.K} | {d.B} | {bits(f.interval_gain(d.K)*d.M*2**d.F)} | {d.F} | {d.G} | {d.FO} | {d.lut:.0f} | {d.bram:g} |", flush=True)
