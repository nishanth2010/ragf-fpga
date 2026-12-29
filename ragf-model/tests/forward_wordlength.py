import sys; sys.path.insert(0,''+__import__('os').path.dirname(__import__('os').path.dirname(__import__('os').path.abspath(__file__))))
from ragf_model import *
r,K=float(sys.argv[1]),int(sys.argv[2]); s=3
ims=[(n,g[:256,:384]) for n,g in images()]; rs=np.random.RandomState(0); c=coeffs(r,K); gain=(1-r)/(1+r)
pk=[]
for n,g in ims:
  for x in (g-128.,128*np.sign(rs.randn(*g.shape)),np.where(np.indices(g.shape).sum(0)%2,127.,-128.)):
    p=[];forward(x,w_pot(g,s),c,None,p);pk.append(p)
ib=np.ceil(np.log2(np.max(pk,0)*1.001)).astype(int)+1
res=[]
def fwd(x,w,f,fy):
    a=x;b=rnd(P(x,w),f);y=rnd(c[0]*x+c[1]*b,fy)
    for k in range(2,K+1): a,b=b,rnd(2*P(b,w)-a,f);y=rnd(y+c[k]*b,fy)
    return y
P0=[(g-128.,w_pot(g,s)) for n,g in ims]; Y=[forward(x,w,c) for x,w in P0]
for f in(-1,0,1,2):
  for fy in(1,2,3,4):
    q=10*np.log10(255**2/np.mean([np.mean((fwd(x,w,f,fy)-y)**2) for (x,w),y in zip(P0,Y)]))
    res.append((int(2*sum(ib+f)+(9+fy+6)*K),round(q,1),'plain Cheb f%d fy%d'%(f,fy)))
P1=[(x,w,fwd_scaled(x,w,r,K)) for x,w in P0]
pf=[]
for x,w in P0+[(128*np.sign(rs.randn(*x.shape)),w) for x,w in P0]: p=[];fwd_scaled(x,w,r,K,None,None,p);pf.append(p)
ibf=np.ceil(np.log2(np.max(pf,0)*1.001)).astype(int)+1; yb=int(np.ceil(np.log2(128/gain)))+1
for f in(1,2,3,4):
  for fy in(-1,0,1,2):
    q=10*np.log10(255**2/np.mean([np.mean((fwd_scaled(x,w,r,K,[f]*(K+1),fy)-y)**2) for x,w,y in P1]))
    res.append((int(2*sum(ibf+f)+(yb+fy+6)*K),round(q,1),'scaled fwd f%d fy%d'%(f,fy)))
res.sort(); best=0
print(r,K,'plain int bits',ib,'pareto:')
for b,q,t in res:
    if q>best: best=q; print(b,q,t)
