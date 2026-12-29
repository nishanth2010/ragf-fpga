"""Finite-order error of the tail-folded recurrence, and total error of the integer recurrence used in rtl/pe_clenshaw.v.
Claim: sup_t |f(t)-p_K(t)| = 4 rho^(K+1)/(1+rho)^2, attained at t=-1, zero at t=1."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from ragf_model import *
t=np.cos(np.linspace(0,np.pi,200001))
for rho in(.5,.75,.875):
    f=(1-rho**2)/(1-2*rho*t+rho**2)*((1-rho)/(1+rho))        # Poisson kernel scaled to f(1)=1
    mu=mu_of(rho); assert abs(f-1/(1+4*mu*(1-t))).max()<1e-12
    for K in(4,6,8,16):
        b2=np.zeros_like(t);b1=np.full_like(t,1/(1-rho))
        for j in range(K-1,0,-1): b1,b2=1+2*rho*t*b1-rho**2*b2,b1
        p=(1-rho)/(1+rho)*(1+2*rho*t*b1-2*rho**2*b2); e=abs(f-p)
        C=(1-rho)/(1+rho);S=C*(1+2*sum(rho**k*np.cos(k*np.arccos(t)) for k in range(1,K+1)))
        print(rho,K,'measured %.6e exact claim %.6e | simple 4r^(K+1)/(1+r) %.3e | plain truncation %.3e (std %.3e)'%(e.max(),4*rho**(K+1)/(1+rho)**2,4*rho**(K+1)/(1+rho),abs(f-S).max(),2*rho**(K+1)/(1+rho)),'argmax t %.2f'%t[e.argmax()],'at t=1 %.1e'%e[0])
def fl(d,u): # flux with 3 guard bits, floor as in RTL
    return np.where(d<=EMAX,(u*8)>>np.minimum(d,EMAX),0)
def integer(x,g,K):                                            # rho=3/4, F=0
    eh,ev=[a.astype(int) for a in exps(g,3)]; xi=x.astype(int)
    def L(b):
        r=np.zeros_like(b); h=fl(eh,b[:,:-1]-b[:,1:]); r[:,:-1]+=h; r[:,1:]-=h
        r[:-1]+=fl(ev,b[:-1]-b[1:]); r[1:]+=fl(ev,b[1:]-b[:-1]); return r
    b2=np.zeros_like(xi); b1=xi*4; eta=[0.]; w=w_pot(g,3)
    for j in range(K-1,0,-1):
        n=(192*b1-72*b2-6*L(b1)+(xi<<7)+64)>>7; assert abs(n).max()<2048
        ex=x+1.5*P(b1.astype(float),w)-.5625*b2; eta.append(np.abs(n-ex).max()); E=n-ex; N[j]=np.linalg.norm(E); b1,b2=n,b1
    return (x+1.5*P(b1.astype(float),w)-1.125*b2)/7,max(eta)
D=[(n,g[40:296,60:380]) for n,g in images()]+[('checker',(np.indices((256,320)).sum(0)%2*7+124).astype(np.uint8)),('random',np.random.RandomState(0).randint(0,256,(256,320)).astype(np.uint8))]
for K in(8,16):
  for n,g in D:
    N={}; x=g-128.; w=w_pot(g,3); y,eta=integer(x,g,K); ye=exact(x,w,6.); nx=np.linalg.norm(x-x.mean())
    tr=4*.75**(K+1)/1.75**2*nx; rn=2/7*sum(.75**j*v for j,v in N.items()); yf=clenshaw(x,w,.75,K)
    print(K,n.ljust(9),'max |eta| %.3f LSB'%eta,'order err %.1f <= %.1f'%(np.linalg.norm(yf-ye),tr),'round err %.1f <= %.1f'%(np.linalg.norm(y-yf),rn),'total %.1f <= %.1f'%(np.linalg.norm(y-ye),tr+rn),'ratio %.2f'%(np.linalg.norm(y-ye)/(tr+rn)))
