import sys; sys.path.insert(0,''+__import__('os').path.dirname(__import__('os').path.dirname(__import__('os').path.abspath(__file__))))
from ragf_model import *
r,K=float(sys.argv[1]),int(sys.argv[2]); s=3
ims=[(n,g[:256,:384]) for n,g in images()]; t=np.log2(1/r); rs=np.random.RandomState(0)
x=ims[0][1]-128.; w=w_pot(ims[0][1],s)
c=coeffs(r,K); y=forward(x,w,c); print('identity',abs(y-clenshaw(x,w,r,K)).max(),abs(y-fwd_scaled(x,w,r,K)).max())
# peaks incl. adversarial
adv=[(g,x) for n,g in ims for x in (g-128.,128*np.sign(rs.randn(*g.shape)),np.where(np.indices(g.shape).sum(0)%2,127.,-128.),np.full(g.shape,-128.))]
pc=[];pf=[]
for g,x in adv:
    w=w_pot(g,s);a=[];clenshaw(x,w,r,K,None,a);pc.append(a);a=[];fwd_scaled(x,w,r,K,None,None,a);pf.append(a)
pc=np.max(pc,0)[::-1];pf=np.max(pf,0)   # index j=1..K
ib=lambda p:np.ceil(np.log2(p*1.001)).astype(int)+1
print('peak clen',np.round(pc),'\npeak fwd',np.round(pf))
def run(kind,F,fy=None):
    a=[];m=0
    for n,g in ims:
        x=g-128.;w=w_pot(g,s);yy=clenshaw(x,w,r,K)
        z=clenshaw(x,w,r,K,F) if kind=='c' else fwd_scaled(x,w,r,K,F,fy)
        a.append(np.mean((z-yy)**2));m=max(m,abs(z-yy).max())
    return 10*np.log10(255**2/np.mean(a)),m
gain=(1-r)/(1+r)
for f0 in range(-3,4):
    for tag,F in(('unif',[f0]*(K+1)),('taper',[f0-int(np.floor(j*t)) for j in range(K+1)])):
        q,m=run('c',F); B=[max(int(i+f),1) for i,f in zip(ib(pc),F[1:])]
        pred=(2*gain)**2*sum(r**(2*j)*2.0**(-2*F[j])/12 for j in range(1,K+1))
        print('CLEN',tag,f0,'psnr %.1f max %.2f bound %.1f'%(q,m,10*np.log10(255**2/pred)),'state',B,'bits/col',2*sum(B)+8*K)
# forward: noise gain of stage k: sum_{m>=0}(m+1) r^m (bounded) => uniform frac bits, range shrinks
yb=int(np.ceil(np.log2(128/gain)))+1
for f0 in range(-1,4):
  for fy in (f0,):
    q,m=run('f',[f0]*(K+1),fy); B=[int(i+f0) for i in ib(pf)]
    print('FWD',f0,'psnr %.1f max %.2f'%(q,m),'state',B,'acc',yb+fy,'bits/col',2*sum(B)+(yb+fy+6)*K)
