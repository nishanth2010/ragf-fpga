import sys; sys.path.insert(0,''+__import__('os').path.dirname(__import__('os').path.dirname(__import__('os').path.abspath(__file__))))
from ragf_model import *
from scipy.ndimage import uniform_filter as uf, zoom
s=3; mu=448.
def down(a): return a.reshape(a.shape[0]//4,4,a.shape[1]//4,4).mean((1,3))
def gf(I,p,R,e):
    k=2*R+1;mI,mp=uf(I,k),uf(p,k);a=(uf(I*p,k)-mI*mp)/(uf(I*I,k)-mI**2+e);b=mp-a*mI;return uf(a,k)*I+uf(b,k)
def jbu(yc,gc,g,s):   # 4 nearest coarse nodes, power-of-two range weight x bilinear
    H,W=g.shape;Y=(np.arange(H)+.5)/4-.5;X=(np.arange(W)+.5)/4-.5
    y0=np.floor(Y).astype(int);x0=np.floor(X).astype(int);fy=(Y-y0)[:,None];fx=(X-x0)[None]
    n=d=0
    for dy in(0,1):
        for dx in(0,1):
            yy=np.clip(y0+dy,0,H//4-1)[:,None];xx=np.clip(x0+dx,0,W//4-1)[None]
            ws=np.where(dy,fy,1-fy)*np.where(dx,fx,1-fx)*2.0**-np.minimum(np.abs(g-gc[yy,xx]).astype(int)>>s,12)
            n=n+ws*yc[yy,xx];d=d+ws
    return n/d
rows=[]
for n,g in images():
    H,W=[v//4*4 for v in g.shape]; g=g[:H,:W]; 
    if H>400: g=g[:400,:400]
    x=g-128.;w=w_pot(g,s);ye=exact(x,w,mu)
    gc=np.round(down(g.astype(float)));xc=down(x);wc=w_pot(gc,s)
    yc=clenshaw(xc,wc,.875,16); yce=exact(xc,wc,28.)
    u=np.kron(yc,np.ones((4,4))); j=jbu(yc,gc,g,s); 
    R=dict(input=x,K8=clenshaw(x,w,.75,8),K16=clenshaw(x,w,.875,16),K32=clenshaw(x,w,15/16,32),
      nn=u,nn_fine4=clenshaw(u,w,.75,4),jbu=j,jbu_f4=clenshaw(j,w,.75,4),jbu_f8=clenshaw(j,w,.75,8),jbu_exactc=jbu(yce,gc,g,s),gf16=gf(g*1.,x,16,(.1*255)**2),gf8=gf(g*1.,x,8,(.1*255)**2))
    rows.append([psnr(v,ye) for v in R.values()]); print(n,*['%s %.1f'%(k,v) for k,v in zip(R,rows[-1])])
print('MEAN',*['%s %.1f'%(k,v) for k,v in zip(R,np.mean(rows,0))])
