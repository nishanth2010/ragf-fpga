"""Contribution A: fixed vs illumination / noise / joint / joint+structure conditioned weights.
Synthetic low light: spatially varying exposure, Poisson-Gaussian noise, ideal gain and gamma. Preliminary only."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from ragf_model import *
from scipy.ndimage import uniform_filter as uf, convolve
from skimage.metrics import structural_similarity as ssim
GAM=2.2; NE=float(sys.argv[1]) if len(sys.argv)>1 else 1500.; RD=2.0
def make(g,seed):
    H,W=g.shape; r=np.random.RandomState(seed); c=(g/255.)**GAM
    yy,xx=np.mgrid[0:H,0:W]; th=r.rand()*2*np.pi; t=(np.cos(th)*xx/W+np.sin(th)*yy/H); t=(t-t.min())/(t.max()-t.min())
    E=.02*(.3/.02)**t                                   # exposure 0.02 .. 0.3
    e=r.poisson(c*E*NE)+RD*r.randn(H,W)
    return np.round(255*np.clip(e/NE/E,0,1)**(1/GAM)),E
def sig(m,E):                                          # display-domain noise model
    m=np.clip(m,12,255)/255; c=m**GAM
    return 255/GAM*m/c*np.sqrt(c*E*NE+RD**2)/(NE*E)
def T_of(kind,x,E):
    g=uf(x,3)
    if kind=='fixed': return np.ones_like(x)*20.
    if kind=='illum': return sig(np.full_like(x,110.),E)
    if kind=='noise':
        h=np.abs(convolve(x,np.array([[1,-2,1],[-2,4,-2],[1,-2,1.]])))/6
        return uf(h,17)*1.2533
    s=sig(uf(x,5),E)
    if kind=='joint': return s
    v=np.maximum(uf(x*x,5)-uf(x,5)**2,0); return np.where(v<1.6*s*s,2*s,s)
KINDS=['fixed','illum','noise','joint','joint+struct']
def weights(x,T,k,pot=False):
    g=uf(x,3); T=np.maximum(T*k,1.); o=[]
    if pot: T=2.0**np.clip(np.round(np.log2(T)),0,7)
    for a in(1,0):
        A,B=(T[:,:-1],T[:,1:]) if a==1 else (T[:-1],T[1:])
        e=np.floor(np.abs(np.diff(g,axis=a))/np.minimum(A,B)); o.append(np.where(e<=EMAX,2.0**-e,0.))
    return o
def run(x,w,rho=.75,K=6,f=None): return clenshaw(x-128.,w,rho,K,f)+128
if __name__=='__main__':
    D=[(n,g[40:296,60:380].astype(float)) for n,g in images()]; S=[make(g,i) for i,(n,g) in enumerate(D)]
    KS=[.125,.18,.25,.35,.5,.7,1,1.4,2,2.8]; q=lambda a,b:(psnr(np.clip(a,0,255),b),ssim(np.clip(a,0,255),b,data_range=255))
    print('noisy',np.mean([q(x,g) for (n,g),(x,E) in zip(D,S)],0).round(3))
    for rho,K in((.5,4),(.75,6)):
      for kind in KINDS:
        for pot in(False,True):
          R=np.array([[q(run(x,weights(x,T_of(kind,x,E),k,pot),rho,K),g) for k in KS] for (n,g),(x,E) in zip(D,S)])
          pick=[np.delete(R[:,:,0],i,0).mean(0).argmax() for i in range(len(D))]    # scale tuned on the other pictures
          r=np.array([R[i,p] for i,p in enumerate(pick)]); print(rho,K,kind.ljust(13),'shift' if pot else 'exact','PSNR %.2f SSIM %.3f'%tuple(r.mean(0)),r[:,0].round(1),'k',KS[R[:,:,0].mean(0).argmax()])
