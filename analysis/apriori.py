# Rounding error of one pass against the exact finite-order filter, with arbitrary tables and images; integer rules as in stage.v / fpass
import numpy as np
rng=np.random.default_rng(0); H=W=64
def flux(b,e,fl):
    gE=np.zeros_like(b);gS=np.zeros_like(b); dE=b[:,:-1]-b[:,1:]; dS=b[:-1]-b[1:]
    f=(lambda d,e:np.where(e>7,0,(8*d)>>np.minimum(e,7))) if fl else (lambda d,e:np.where(e>7,0,8*d*2.0**-e))
    gE[:,:-1]=f(dE,e[0]);gS[:-1]=f(dS,e[1]); L=gE+gS; L[:,1:]-=gE[:,:-1]; L[1:]-=gS[:-1]; return L
def hw(x,e,K,FO,B):
    b2=np.zeros_like(x);b1=4*x;ov=0
    for j in range(K-1,0,-1):
        n=(64*x+96*b1-3*(flux(b1,e,1)+12*b2)+32)>>6; ov+=(abs(n)>=2**(B-1)).sum(); b2,b1=b1,n
    t=(64*x+96*b1-3*(flux(b1,e,1)+24*b2))>>3; return ((585*t+(1<<(14-FO)))>>(15-FO))/2**FO,ov
def ex(x,e,K):
    x=x.astype(float);b2=0*x;b1=4*x
    for j in range(K-1,0,-1): b2,b1=b1,x+1.5*b1-3*flux(b1,e,0)/64-9/16*b2
    return (x+1.5*b1-3*flux(b1,e,0)/64-18/16*b2)/7
def lim(K,A,FO):
    t=np.linspace(-1,1,20001);r=.75;p=1/7*(1+2*sum(r**k*np.cos(k*np.arccos(t)) for k in range(1,K))+2*r**K/(1-r)*np.cos(K*np.arccos(t)))
    eta=.5+3*1.875/64; s=2/7*sum(r**j for j in range(1,K))*eta
    z=5.625/448+7/448+abs(p).max()*A*(1-56*585/32768)+.5/2**FO; return s+z,eta,s,z,abs(p).max()
for nm,K,A,FO,B in(('luma',4,128,0,12),('chroma',8,255,2,13)):
    print(nm,'limit %.3f eta %.3f states %.3f output %.3f max|p| %.3f'%lim(K,A,FO)); w=[];m=[];ov=0;sk=0
    for i in range(600):
        k=i%6; hi=A-(nm=='luma')
        x={0:rng.integers(-A,hi+1,(H,W)),1:np.full((H,W),rng.integers(-A,hi+1)),2:rng.choice([-A,hi],(H,W)),3:np.clip(rng.normal(0,rng.uniform(1,60),(H,W)),-A,hi).astype(int),
           4:np.add.outer(np.arange(H),np.arange(W))*rng.integers(-1,2)+rng.integers(-3,4,(H,W)),5:np.where(np.add.outer(np.arange(H),np.arange(W))%2,hi,-A)}[k].astype(np.int64)
        e=(rng.integers(0,9,(H,W-1)),rng.integers(0,9,(H-1,W))) if i%4 else (np.full((H,W-1),i//4%9),np.full((H-1,W),i//4%9))
        y,o=hw(x,e,K,FO,B)
        if o: sk+=1; continue
        d=y-ex(x,e,K); w.append(np.sqrt((d**2).mean())); m.append(abs(d).max())
    print('  max RMS %.3f median %.3f max pixel %.2f; cases %d, with saturation (left out) %d'%(max(w),np.median(w),max(m),len(w),sk))
