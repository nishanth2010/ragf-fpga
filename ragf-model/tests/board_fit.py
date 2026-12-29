"""PYNQ-Z2 (XC7Z020: 53,200 LUT, 140 BRAM36, 220 DSP; DDR3 16 bit x 1050 Mb/s) memory, traffic and time estimates.
Planning estimates, not synthesis results. Block counts use real BRAM36 aspect ratios."""
from math import ceil
def bram(depth,width):                      # cheapest single aspect ratio, plus mixed split for deep/narrow buffers
    M=((32768,1),(16384,2),(8192,4),(4096,9),(2048,18),(1024,36)); one=min(ceil(depth/d)*ceil(width/w) for d,w in M)
    for d,w in M:
        if depth>d: one=min(one,(depth//d)*ceil(width/w)+min(ceil((depth%d)/e)*ceil(width/v) for e,v in M))
    return one
DDR=2*1050e6
def plan(W,H,K,mode,fps=60,q=4):
    c=W//q; phys=max(1,round(K/q**2)); p={}
    p['coarse states']=(c*K*40, phys*bram(c*K//phys,40))              # 2x16-bit states + 8-bit input per column
    p['fine states']=(W*4*34, 4*bram(W,34))                           # 2x10-bit states + 8-bit input + 6-bit exponents
    p['windows (3x3 guide, 5x5 noise)']=(W*6*8, 3*bram(W,16))
    n=8 if mode=='two-pass' else ceil(q*(K+1.5))-1+8
    p['colour delay, %d lines'%n]=(W*n*24, bram(W*n,24))
    if mode=='two-pass': p['coarse result']=(c*(H//q)*8, bram(c*(H//q),8))
    p['DMA and clock-crossing FIFOs (allowance)']=(0,8)
    b=sum(v[0] for v in p.values()); r=sum(v[1] for v in p.values())
    bw=(2*3*W*H*fps) if mode=='two-pass' else 0
    print(f'{W}x{H} K={K} {mode}: {b/1e6:.2f} Mbit data, {r} BRAM36 = {100*r/140:.0f}%', '| traffic %.0f MB/s = %.0f%% of peak at %d fps'%(bw/1e6,100*bw/DDR,fps) if bw else '')
    return p
for W,H in((600,400),(1280,720),(1920,1080)):
    for K,m in((32,'two-pass'),(32,'on-chip'),(16,'on-chip')): plan(W,H,K,m,30 if W==1920 else 60)
print(plan(1280,720,32,'two-pass'))
for W,H in((600,400),(1280,720),(1920,1080)): print(W,H,'two sequential passes at 100 MHz, one pixel per clock: %.1f ms'%(2*W*H/1e5))
for n,l in(('coarse rho 15/16, 16 bit',473),('fine rho 1/2, 10 bit',269)): print(n,l,'LUT = %.2f%%'%(100*l/53200))
print('2 coarse + 4 fine',2*473+4*269,'LUT = %.1f%%'%(100*(2*473+4*269)/53200))
