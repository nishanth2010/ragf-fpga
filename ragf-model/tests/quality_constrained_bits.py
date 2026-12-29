"""Contribution C: word lengths chosen from image-quality loss rather than arithmetic accuracy."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from conditioned_weights import *
D=[(n,g[40:296,60:380].astype(float)) for n,g in images()]; S=[make(g,i) for i,(n,g) in enumerate(D)]
for rho,K in((.5,4),(.75,6),(.75,8)):
    P=[(g,x,weights(x,T_of('joint',x,E),1.,True)) for (n,g),(x,E) in zip(D,S)]; pk=[]
    for g,x,w in P+[(None,np.zeros_like(P[0][1]),P[0][2])]: p=[];clenshaw(x-128.,w,rho,K,None,p);pk.append(p)
    ib=(np.ceil(np.log2(np.max(pk,0)*1.001)).astype(int)+1)[::-1]; base=[run(x,w,rho,K) for g,x,w in P]; t=np.log2(1/rho)
    for f0 in range(-6,2):
        for tag in('one format','stage-wise'):
            F=[f0-(int(j*t) if tag!='one format' else 0) for j in range(K+1)]
            b=[max(1,i+f) for i,f in zip(ib,F[1:])]; b=b if tag!='one format' else [max(b)]*K
            y=[run(x,w,rho,K,F) for g,x,w in P]; c=lambda a:np.clip(a,0,255)
            dp=np.mean([psnr(c(o),g)-psnr(c(v),g) for v,o,(g,_,_) in zip(y,base,P)]); ds=np.mean([ssim(c(o),g,data_range=255)-ssim(c(v),g,data_range=255) for v,o,(g,_,_) in zip(y,base,P)])
            print(rho,K,tag,'f0',f0,'arith %.1f dB'%np.mean([psnr(v,o) for v,o in zip(y,base)]),'PSNR loss %.3f SSIM loss %.4f'%(dp,ds),'max bits',max(b),'bits/col',2*sum(b)+8*K)
