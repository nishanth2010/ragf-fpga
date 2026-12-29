"""Coarse-level choices, and denoising scored against the noise-free image under the same gain.
Still images: processed (gamma, blurred, 8-bit) dark input, illumination ESTIMATED from the current image, noise curve
calibrated on the other pictures in the processed domain. Scores after global brightness matching. Synthetic data only."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import conditioned_weights as C
from conditioned_weights import *
from scipy.ndimage import convolve1d
def down(a,q): return a.reshape(a.shape[0]//q,q,a.shape[1]//q,q).mean((1,3))
def jb(yc,gc,g,q,s=3):
    H,W=g.shape;Y=(np.arange(H)+.5)/q-.5;X=(np.arange(W)+.5)/q-.5
    y0=np.floor(Y).astype(int);x0=np.floor(X).astype(int);fy=(Y-y0)[:,None];fx=(X-x0)[None];n=d=0
    for dy in(0,1):
        for dx in(0,1):
            yy=np.clip(y0+dy,0,H//q-1)[:,None];xx=np.clip(x0+dx,0,W//q-1)[None]
            ws=np.where(dy,fy,1-fy)*np.where(dx,fx,1-fx)*2.0**-np.minimum(np.abs(g-gc[yy,xx]).astype(int)>>s,12)
            n=n+ws*yc[yy,xx];d=d+ws
    return n/d
def dark(g,seed,NE):
    r=np.random.RandomState(seed);H,W=g.shape;yy,xx=np.mgrid[0:H,0:W];th=r.rand()*2*np.pi;t=np.cos(th)*xx/W+np.sin(th)*yy/H;t=(t-t.min())/(t.max()-t.min())
    E=.02*15**t;c=(g/255.)**GAM; k=np.array([1,6,1])/8.
    f=lambda a:np.round(255*np.clip(convolve1d(convolve1d(a,k,axis=0),k,axis=1),0,1)**(1/GAM))
    return f((r.poisson(c*E*NE)+RD*r.randn(H,W))/NE)
def curve(vs):           # noise std against level, lower quartile of block std in flat 4x4 blocks
    m=np.concatenate([down(v,4).ravel() for v in vs]);s=np.concatenate([np.sqrt(np.maximum(down(v*v,4)-down(v,4)**2,0)*16/15).ravel() for v in vs])
    lv=[];sd=[]
    for a in range(0,120,6):
        k=(m>=a)&(m<a+6)
        if k.sum()>60: lv.append(a+3);sd.append(np.quantile(s[k],.35))
    return np.array(lv),np.array(sd)
def raw_unmapped(v): c=v/255.; return 255*np.sqrt(np.maximum(c,0)*NE0+RD**2)/NE0   # RAW formula applied to processed values
D=[(n,g[40:296,60:380].astype(float)) for n,g in images()]; KS=[.18,.25,.35,.5,.7,1,1.4,2,2.8,4]; GA=.6
for NE0 in(1500.,6000.):
    V=[dark(g,i,NE0) for i,(n,g) in enumerate(D)]; cal=[curve([V[j] for j in range(5) if j!=i]) for i in range(5)]
    def illum(v,how):
        p=2.0**np.round(np.log2(90/v.mean())); x=np.minimum(v*p,255); g=np.round(uf(x,3)); w=w_pot(g,3)
        if how=='exact': T=exact(x-128.,w,448.)
        elif how=='K8': T=clenshaw(x-128.,w,.75,8)
        elif how=='K32': T=clenshaw(x-128.,w,15/16,32)
        else:
            q,r,K=how; hh,ww=[z//q*q for z in x.shape]; gc=np.round(down(x[:hh,:ww],q)); x0=x; T=jb(clenshaw(down(x0[:hh,:ww]-128.,q),w_pot(gc,3),r,K),gc,g,q)
        T=np.clip(T+128,16,255); return x,p*(T/255)**-GA
    def score(y,g): y=np.clip(y,0,255); y=np.clip(y*g.mean()/y.mean(),0,255); return psnr(y,g),ssim(y,g,data_range=255)
    pre=lambda v:2.0**np.round(np.log2(90/v.mean()))
    CL=[]
    for i,(n,g) in enumerate(D):
        a=C.NE; r=dark.__globals__; keep=r['RD']; r['RD']=0; big=dark(g,i,1e9); r['RD']=keep; CL.append(big)
    def den(y,G,v,i,kind,k):
        if kind=='fixed': T=np.full_like(y,20.)
        else:
            s=G*(np.interp(uf(v,5),*cal[i]) if kind=='curve' else raw_unmapped(uf(v,5))); vv=np.maximum(uf(y*y,5)-uf(y,5)**2,0); T=np.where(vv<1.6*s*s,2*s,s)
        return run(y,weights(y,T,k,True),.5,4)
    P=[illum(v,'exact') for v in V]; Y=[np.clip(v*G,0,255) for v,(x,G) in zip(V,P)]; YC=[np.clip(c*G,0,255) for c,(x,G) in zip(CL,P)]
    q=lambda a,b:(psnr(np.clip(a,0,255),b),ssim(np.clip(a,0,255),b,data_range=255))
    print(int(NE0),'noisy, against noise-free %.2f %.3f'%tuple(np.mean([q(a,b) for a,b in zip(Y,YC)],0)))
    for kind in('fixed','raw','curve'):
        R=np.array([[q(den(Y[i],P[i][1],V[i],i,kind,k),YC[i]) for k in KS+[5.6,8]] for i in range(5)]);pk=[np.delete(R[:,:,0],i,0).mean(0).argmax() for i in range(5)]
        print(int(NE0),kind,'against noise-free PSNR %.2f SSIM %.3f'%tuple(np.array([R[i,p] for i,p in enumerate(pk)]).mean(0)))
    k0=.5 if NE0<3000 else .25
    base=None
    for how in('exact',(8,.75,8),(8,.875,8),(8,.875,16),(8,.9375,16),(4,.875,16),(4,.9375,16),(4,.9375,32),(16,.75,8)):
        O=[];S=[]
        for i,((n,g),v) in enumerate(zip(D,V)):
            x,G=illum(v,how); o=np.clip(den(np.clip(v*G,0,255),G,v,i,'curve',k0),0,255); O.append(o); S.append(score(o,g))
        S=np.array(S)
        if base is None: base,B=S,O
        print(int(NE0),how,'PSNR %.2f SSIM %.3f'%tuple(S.mean(0)),'change from exact %+.2f dB %+.3f'%tuple((S-base).mean(0)),'worst image %+.2f'%(S-base)[:,0].min())
