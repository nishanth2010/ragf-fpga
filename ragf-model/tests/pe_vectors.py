import numpy as np,subprocess
r=np.random.RandomState(1);N=20000
xs=np.clip(np.cumsum(r.randint(-25,26,N+1))%256-128,-128,127); b=r.randint(-1900,1900,N+1)
sol=(np.arange(N)%64==0).astype(int); near=lambda:np.clip(xs[:N]+r.randint(-60,61,N),-128,127)
V=np.c_[sol,xs[:N],xs[1:],near(),near(),b[:N],b[1:],r.randint(-1900,1900,(N,3))]
open('/tmp/w/in.hex','w').write('\n'.join('%04x'%(v&0xffff) for v in V.ravel()))
def fl(a,c,u,v): e=abs(a-c)>>3; return 0 if e>7 else ((u-v)*8)>>e
exp=[];pe=0
for s,xc,xe,x_s,xn,bc,be,bs,bn,b2 in V.tolist():
    fe=fl(xc,xe,bc,be); L=fe+fl(xc,x_s,bc,bs)+fl(xc,xn,bc,bn)-(0 if s else pe); pe=fe
    exp.append(max(-2048,min(2047,(192*bc-72*b2-6*L+(xc<<7)+64)>>7)))
subprocess.run('iverilog -g2012 -o /tmp/w/tb tb.v pe_clenshaw.v',shell=True,check=True)
o=[int(t) for t in subprocess.run('/tmp/w/tb',capture_output=True,text=True).stdout.split() if t.lstrip('-').isdigit()]
print('vectors',len(o),'mismatches',sum(a!=b for a,b in zip(o,exp)),'saturated',sum(abs(e)>=2047 for e in exp))
print([(i,V[i].tolist(),a,b) for i,(a,b) in enumerate(zip(o,exp)) if a!=b][:3])
