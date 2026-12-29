"""Contribution B: tile order K in {2,4,6} against fixed order, accuracy measured to the K=6 filter; tile halo cost."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from conditioned_weights import *
D=[(n,g[40:296,60:380].astype(float)) for n,g in images()]; S=[make(g,i) for i,(n,g) in enumerate(D)]
B=16; tl=lambda a:a.reshape(a.shape[0]//B,B,a.shape[1]//B,B).mean((1,3)); up=lambda a:np.kron(a,np.ones((B,B)))
for rho in(.5,.75):
    ys=[]
    for (n,g),(x,E) in zip(D,S):
        w=weights(x,T_of('joint',x,E),1.,True); Y={K:run(x,w,rho,K) for K in(2,3,4,5,6)}
        rough=tl(np.abs(x-uf(x,3))); ys.append((g,Y,rough,exact(x-128.,w,mu_of(rho))+128))
    ref=lambda y,yy:np.mean((y-yy)**2)
    for K in(2,3,4,5,6): print(rho,'fixed K',K,'to exact %.1f dB'%(10*np.log10(255**2/np.mean([ref(Y[K],ex) for g,Y,_,ex in ys]))),'to truth %.2f'%np.mean([psnr(np.clip(Y[K],0,255),g) for g,Y,_,ex in ys]))
    al=np.concatenate([r.ravel() for _,_,r,_ in ys])
    for a,b in((.1,.4),(.2,.6),(.33,.67),(.5,.8)):
        ta,tb=np.quantile(al,[a,b]); m=[];mo=[];ko=[];sv=[]
        for g,Y,r,ex in ys:
            e={K:tl((Y[K]-ex)**2) for K in(2,4,6)}
            k=np.where(r<ta,2,np.where(r<tb,4,6)); m.append(np.mean(sum((k==K)*e[K] for K in e)))
            sv.append(psnr(np.clip(sum(up(k==K)*Y[K] for K in e),0,255),g)); mo.append(e)
        k=a*2+(b-a)*4+(1-b)*6
        # oracle with the same mix: greedily by error saved
        e2=np.concatenate([e[2].ravel() for e in mo]);e4=np.concatenate([e[4].ravel() for e in mo]);e6=np.concatenate([e[6].ravel() for e in mo])
        o=np.argsort(e2-e6);n=len(o);i,j=int(a*n),int(b*n);orc=(e2[o[:i]].sum()+e4[o[i:j]].sum()+e6[o[j:]].sum())/n
        print(rho,'tiles mean K %.2f'%k,'rule %.1f dB'%(10*np.log10(255**2/np.mean(m))),'oracle %.1f dB'%(10*np.log10(255**2/orc)),'to truth %.2f'%np.mean(sv))
print('halo overhead for independent tiles, K=6:',{t:round(((t+12)/t)**2,2) for t in(16,32,64)})
