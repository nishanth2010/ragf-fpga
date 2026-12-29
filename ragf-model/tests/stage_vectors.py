"""Bit-exact check of rtl/pe_stage.v for every rho used. Run from rtl/."""
import numpy as np,subprocess
from fractions import Fraction as Q
N=20000
for B,R in((10,1),(12,2),(14,3),(16,4)):
    r=np.random.RandomState(R); rho=1-Q(1,2**R); m=int(2**(B-1)*.8)
    xs=r.randint(-128,128,N+1); st=np.cumsum(r.randint(-20,21,N+1)); xs=np.where(r.rand(N+1)<.7,np.clip(st%200-100,-128,127),xs)
    b=r.randint(-m,m,N+1); near=lambda:np.clip(xs[:N]+r.randint(-60,61,N),-128,127)
    V=np.c_[np.arange(N)%64==0,xs[:N],xs[1:],near(),near(),b[:N],b[1:],r.randint(-m,m,(N,3))].astype(int)
    open('/tmp/w/ins.hex','w').write('\n'.join('%04x'%(v&0xffff) for v in V.ravel()))
    fl=lambda a,c,u,v:0 if abs(a-c)>>3>7 else ((u-v)*8)>>(abs(a-c)>>3)
    e=[];pe=0
    for s,xc,xe,x_s,xn,bc,be,bs,bn,b2 in V.tolist():
        fe=fl(xc,xe,bc,be);L=fe+fl(xc,x_s,bc,bs)+fl(xc,xn,bc,bn)-(0 if s else pe);pe=fe
        y=(xc+2*rho*bc-rho*Q(L,16)-rho*rho*b2+Q(1,2)).__floor__(); lo,hi=-2**(B-1),2**(B-1)-1; e.append((min(max(y,lo),hi),int(y<lo or y>hi)))
    subprocess.run(f'iverilog -g2012 -P tb.B={B} -P tb.R={R} -o /tmp/w/tbs tb_stage.v pe_stage.v',shell=True,check=True)
    o=[tuple(map(int,l.split()[1:])) for l in subprocess.run('/tmp/w/tbs',capture_output=True,text=True).stdout.splitlines() if l.startswith('q ')]
    print('B',B,'rho',rho,'checked',len(o),'mismatches',sum(a!=b for a,b in zip(o,e)),'saturating',sum(x[1] for x in e))
