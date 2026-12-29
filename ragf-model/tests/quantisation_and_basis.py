import sys; sys.path.insert(0,''+__import__('os').path.dirname(__import__('os').path.dirname(__import__('os').path.abspath(__file__))))
from ragf_model import *
s=3
ims=images()
rs=np.random.RandomState(0)
print("identity check: forward vs clenshaw vs monomial, float")
for n,g in ims[:1]:
    x=g-128.; w=w_pot(g,s)
    for r,K in((.75,8),(.875,16)):
        c=coeffs(r,K); y=forward(x,w,c); print(r,K,abs(y-clenshaw(x,w,r,K)).max(),abs(y-monomial(x,w,c)).max(), 'meanerr',(y-x).mean())
print("\nPoT vs unquantised weights; polynomial vs exact solve  (PSNR dB)")
for r,Ks in((.75,(4,6,8,12,16)),(.875,(8,12,16,24,32))):
  mu=mu_of(r)
  for n,g in ims:
    x=g-128.; w=w_pot(g,s); ye=exact(x,w,mu); 
    print(r,'mu',mu,n,'PoT-vs-float weights %.1f'%psnr(ye,exact(x,w_exact(g,s),mu)),' trunc:',*['K%d %.1f'%(K,psnr(forward(x,w,coeffs(r,K)),ye)) for K in Ks])
print("\nfixed-point error (dB vs same poly float), same fractional bits everywhere")
for r,K in((.75,8),(.875,16)):
  c=coeffs(r,K)
  for f in (0,2,4,6):
    a=[];
    for n,g in ims:
      x=g-128.; w=w_pot(g,s); y=forward(x,w,c); F=[f]*(K+1)
      a.append([psnr(forward(x,w,c,F),y),psnr(monomial(x,w,c,F),y),psnr(clenshaw(x,w,r,K,F),y)])
    print(r,K,'f',f,'fwdCheb/monomial/clenshaw',np.round(np.mean(a,0),1))
print("\ntaper law: f_j=f0-floor(j*log2(1/rho))")
for r,K in((.75,8),(.75,12),(.875,16)):
  t=np.log2(1/r)
  for f0 in(2,3,4,5):
    F=[f0-int(np.floor(j*t)) for j in range(K+1)]; U=[f0]*(K+1); a=[];pk=[]
    for n,g in ims:
      x=g-128.; w=w_pot(g,s); y=clenshaw(x,w,r,K); p=[]
      yt=clenshaw(x,w,r,K,F); a.append([psnr(clenshaw(x,w,r,K,U),y),psnr(yt,y),abs(yt-y).max()]);clenshaw(x,w,r,K,None,p);pk.append(p)
    G=(1-r)/(1+r); pred=G**2*sum(r**(2*j)*2.0**(-2*F[j])/12*(1 if j==0 else 1) for j in range(1,K+1))
    pk=np.max(pk,0) # order j=K..1
    ib=[int(np.ceil(np.log2(v)))+1 for v in pk]
    print(r,K,'f0',f0,'uniform/taper/maxerr',np.round(np.mean(a,0),2),'bound PSNR %.1f'%(10*np.log10(255**2/pred)),'peaks',np.round(pk).astype(int),'bits taper',[i+f for i,f in zip(ib,F[:0:-1])],sum(i+f for i,f in zip(ib,F[:0:-1])),'uniform',sum(i+f0 for i in ib))
print("\nforward peaks |Z_k|/|x| natural + adversarial random sign + sqrt bound")
g=ims[0][1]; w=w_pot(g,s); 
for nm,x in(('img',g/255*2-1.),('sign',np.sign(rs.randn(*g.shape))),('checker',(np.indices(g.shape).sum(0)%2*2-1.))):
    p=[];forward(x,w,coeffs(.875,16),None,p);print(nm,np.round(p,2))
print('bound',np.round([np.sqrt(2*j*j+2*j+1) for j in range(1,17)],1))
# true worst case row l1 norm of T_k(P) on uniform graph
n=71;d=np.zeros((n,n));d[35,35]=1;ww=[np.ones((n,n-1)),np.ones((n-1,n))];a=d;b=P(d,ww);l=[abs(b).sum()]
for k in range(2,17):a,b=b,2*P(b,ww)-a;l.append(abs(b).sum())
print('unit-weight row l1',np.round(l,2))
