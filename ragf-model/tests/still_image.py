"""Still images: processed (gamma, blurred, 8-bit) dark input, illumination ESTIMATED from the current image, noise curve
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
            q,r,K=how; gc=np.round(down(x,q)); T=jb(clenshaw(down(x-128.,q),w_pot(gc,3),r,K),gc,g,q)
        T=np.clip(T+128,16,255); return x,p*(T/255)**-GA
    def score(y,g): y=np.clip(y,0,255); y=np.clip(y*g.mean()/y.mean(),0,255); return psnr(y,g),ssim(y,g,data_range=255)
    ref={}
    for how in('exact','K8','K32',(8,.75,8),(4,.875,16)):
        for kind in(('none','fixed','noise curve') if how=='exact' else ('noise curve',)):
          if kind=='none': kk=[1]
          else: kk=KS
          R=[];Z=[]
          for i,((n,g),v) in enumerate(zip(D,V)):
            x,G=illum(v,how); p=x.sum()/v.sum(); y=np.clip(x*G/p if 0 else x*(G/(2.0**np.round(np.log2(90/v.mean())))),0,255)
            row=[];zz=[]
            for k in kk:
                if kind=='none': o=y
                else:
                    if kind=='fixed': T=np.full_like(y,20.)
                    else:
                        s=G*np.interp(uf(v,5),*cal[i]); vv=np.maximum(uf(y*y,5)-uf(y,5)**2,0); T=np.where(vv<1.6*s*s,2*s,s)
                    o=run(y,weights(y,T,k,True),.5,4)
                row.append(score(o,g));zz.append(o)
            R.append(row);Z.append(zz)
          R=np.array(R);pick=[np.delete(R[:,:,0],i,0).mean(0).argmax() for i in range(5)]
          S=np.array([R[i,q] for i,q in enumerate(pick)]).mean(0); O=[np.clip(Z[i][q],0,255) for i,q in enumerate(pick)]
          if how=='exact' and kind=='noise curve': ref=O
          extra='' if not ref else ' | to exact-solver output %.1f dB SSIM %.4f'%(np.mean([psnr(a,b) for a,b in zip(O,ref)]) if O is not ref else 99,np.mean([ssim(a,b,data_range=255) for a,b in zip(O,ref)]))
          print(int(NE0),how,kind,'PSNR %.2f SSIM %.3f'%tuple(S)+extra,'k',[kk[q] for q in pick])
    # domain mismatch with exact illumination
    R=[]
    for i,((n,g),v) in enumerate(zip(D,V)):
        x,G=illum(v,'exact'); y=np.clip(x*(G/(2.0**np.round(np.log2(90/v.mean())))),0,255); s=G*raw_unmapped(uf(v,5)); vv=np.maximum(uf(y*y,5)-uf(y,5)**2,0)
        R.append([score(run(y,weights(y,np.where(vv<1.6*s*s,2*s,s),k,True),.5,4),g) for k in KS+[5.6,8,11]])
    R=np.array(R);pick=[np.delete(R[:,:,0],i,0).mean(0).argmax() for i in range(5)]; print(int(NE0),'RAW formula used directly on processed values','PSNR %.2f SSIM %.3f'%tuple(np.array([R[i,q] for i,q in enumerate(pick)]).mean(0)))
