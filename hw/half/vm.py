"""Exact filter model of ragf-model/step15/vmodel.py, processor only."""
import os,sys; _R=os.path.dirname(os.path.abspath(__file__))+"/../../ragf-model"; sys.path[:0]=[_R+"/step8",_R+"/step9",_R+"/step6",_R+"/step5",_R+"/step4"]
import torch,torch.nn.functional as F,numpy as np; from int_model import split,join,guide,expo,fpass,D7
from int_model import flux
def fp2(x,E,S,K,B,SAT):   # the colour pass with rho = 1/2 instead of 3/4: first state 2x, output t/192
    lim=2**(B-1); b2=torch.zeros_like(x); b1=x*2
    for j in range(K-1,-1,-1):
        fe=torch.zeros_like(x); fs=torch.zeros_like(x); fe[...,:-1]=flux(E[...,:-1],b1[...,:-1]-b1[...,1:]); fs[...,:-1,:]=flux(S[...,:-1,:],b1[...,:-1,:]-b1[...,1:,:]); l=fe+fs; l[...,1:]-=fe[...,:-1]; l[...,1:,:]-=fs[...,:-1,:]; t=64*x+64*b1-2*(l+(8 if j else 16)*b2)
        if j==0: return t
        n=(t+32)>>6; SAT[0]=max(SAT[0],n.abs().max().item()); b1,b2=n.clamp(-lim,lim-1),b1
D3=lambda t,f=0:(((t>>3)*21845)+(1<<(18-f)))>>(19-f)     # 21845/65536 = 1/3 within 0.0015 %, 21845 = 5 x 17 x 257, as in hw/rtl_half
BASE=dict(K1=4,K2=4,Kc=8,cg="yB",BY=12,BC=13,cs=2)
def vhw(c,T,kern,**cf):
    C={**BASE,**cf}; y,co,cg=split(c); s=[0]; ys={'y0':y}
    for i,k in enumerate((C['K1'],C['K2'])):
        if k: E,S=expo(guide(y,kern[i]),T[:,i]); y=(D7(fpass(y-128,E,S,k,C['BY'],s))+128).clamp(0,255)
        ys['yAyB'[2*i:2*i+2]]=y
    gd=ys[C['cg']]; n=C['cs']; dn=lambda a:F.avg_pool2d(a[:,None].double(),n)[:,0].mul(n*n).round().long(); r=lambda a:(dn(a)+n*n//2)>>(2 if n==2 else 4)
    E,S=expo(r(gd),T[:,2]); pc=torch.stack([r(a) for a in(co,cg)],1); o=(D3(fp2(pc,E[:,None],S[:,None],C['Kc'],C['BC'],s),2) if C.get('rc')==.5 else D7(fpass(pc,E[:,None],S[:,None],C['Kc'],C['BC'],s),2)) if C['Kc'] else pc*4
    if n==2:
        p=F.pad(o.double(),(1,)*4,mode='replicate').long(); H,W=y.shape[1:]; r_=torch.arange(H).cuda(); q=torch.arange(W).cuda(); r0=(r_>>1)+1; q0=(q>>1)+1; r1=torch.where(r_%2==0,r0-1,r0+1); q1=torch.where(q%2==0,q0-1,q0+1)
        up=(9*p[...,r0,:][...,q0]+3*p[...,r1,:][...,q0]+3*p[...,r0,:][...,q1]+p[...,r1,:][...,q1]+32)>>6
    else: up=torch.floor(F.interpolate(o.double(),scale_factor=n,mode='bilinear',align_corners=False)/4+.5).long()
    return join(y,up[:,0],up[:,1]),s[0]
