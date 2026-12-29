"""Reference model: self-guided graph smoother y = (I + mu L)^-1 x on a 4-neighbour pixel graph,
approximated by a Chebyshev series evaluated forward or by the scaled Clenshaw recurrence.
L = D - W, w = 2^-(|dg| >> s) (0 above EMAX), P = I - L/4, so spec(P) lies in [-1,1] for any weights in [0,1]."""
import numpy as np, scipy.sparse as sp, scipy.sparse.linalg as sla
from skimage import data, color, transform
EMAX=7
def exps(g,s):
    g=g.astype(int); return np.abs(np.diff(g,axis=1))>>s, np.abs(np.diff(g,axis=0))>>s
def w_pot(g,s):
    return [np.where(e<=EMAX,2.0**-e,0.) for e in exps(g,s)]
def w_exact(g,s):   # unquantised kernel with matched mean exponent
    return [2.0**-(np.maximum(np.abs(np.diff(g.astype(float),axis=a))/2**s-.5,0)) for a in (1,0)]
def lap(z,w,q=None):
    fh=w[0]*np.diff(z,axis=1); fv=w[1]*np.diff(z,axis=0)
    if q is not None: fh=np.round(fh/q)*q; fv=np.round(fv/q)*q
    r=np.zeros_like(z); r[:,:-1]-=fh; r[:,1:]+=fh; r[:-1]-=fv; r[1:]+=fv
    return r                       # each flux used twice, opposite signs
def P(z,w,q=None): return z-lap(z,w,q)/4
def mu_of(rho): return 2*rho/(1-rho)**2/4
def exact(x,w,mu):
    H,W=x.shape; idx=np.arange(H*W).reshape(H,W)
    i=np.r_[idx[:,:-1].ravel(),idx[:-1].ravel()]; j=np.r_[idx[:,1:].ravel(),idx[1:].ravel()]
    v=np.r_[w[0].ravel(),w[1].ravel()]; A=sp.coo_matrix((v,(i,j)),(H*W,)*2); A=A+A.T
    L=sp.diags(np.asarray(A.sum(1)).ravel())-A
    y,info=sla.cg(sp.eye(H*W)+mu*L,x.ravel(),x0=x.ravel(),rtol=1e-8,maxiter=5000); assert info==0
    return y.reshape(H,W)
def coeffs(rho,K):               # tail lumped into last term -> exact unit DC gain
    c=2*rho**np.arange(K+1.); c[0]=1; c[K]=2*rho**K/(1-rho); return c*(1-rho)/(1+rho)
rnd=lambda v,f: np.round(v*2.0**f)/2.0**f if f is not None else v
def forward(x,w,c,f=None,peak=None):
    K=len(c)-1; f=[None]*(K+1) if f is None else f
    a=x; b=rnd(P(x,w),f[1]); y=c[0]*a+c[1]*b; pk=[np.abs(b).max()]
    for k in range(2,K+1):
        a,b=b,rnd(2*P(b,w)-a,f[k]); y=y+c[k]*b; pk.append(np.abs(b).max())
    if peak is not None: peak+=pk
    return y
def monomial(x,w,c,f=None):      # same polynomial, power basis in P
    m=np.polynomial.chebyshev.cheb2poly(c); K=len(c)-1; f=[None]*(K+1) if f is None else f
    z=x; y=m[0]*x
    for k in range(1,K+1): z=rnd(P(z,w),f[k]); y=y+m[k]*z
    return y
def clenshaw(x,w,rho,K,f=None,peak=None):
    """beta_j = x + 2 rho P beta_{j+1} - rho^2 beta_{j+2}; beta_K = x/(1-rho); y ~ x + 2 rho P b1 - 2 rho^2 b2"""
    f=[None]*(K+1) if f is None else f
    b2=np.zeros_like(x); b1=rnd(x/(1-rho),f[K]); pk=[np.abs(b1).max()]
    for j in range(K-1,0,-1):
        b1,b2=rnd(x+2*rho*P(b1,w)-rho**2*b2,f[j]),b1; pk.append(np.abs(b1).max())
    if peak is not None: peak+=pk
    return (x+2*rho*P(b1,w)-2*rho**2*b2)*(1-rho)/(1+rho)
def fwd_scaled(x,w,rho,K,f=None,fy=None,peak=None):
    """z_k = rho^k T_k(P)x: z_k = 2 rho P z_{k-1} - rho^2 z_{k-2}; y = accumulated sum"""
    f=[None]*(K+1) if f is None else f
    a=x; b=rnd(rho*P(x,w),f[1]); y=rnd(x+2*b,fy); pk=[np.abs(b).max()]
    for k in range(2,K+1):
        a,b=b,rnd(2*rho*P(b,w)-rho**2*a,f[k]); y=rnd(y+(2*b if k<K else 2*b/(1-rho)),fy); pk.append(np.abs(b).max())
    if peak is not None: peak+=pk
    return y*(1-rho)/(1+rho)
def psnr(a,b,pk=255.): return 10*np.log10(pk**2/np.mean((a-b)**2))
def images():
    L=[data.astronaut(),data.coffee(),data.chelsea(),data.rocket(),data.camera()]
    return [(n,(im if im.ndim==2 else im.max(2)).astype(np.uint8)) for n,im in zip("astronaut coffee chelsea rocket camera".split(),L)]
