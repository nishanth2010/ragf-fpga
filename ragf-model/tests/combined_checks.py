"""Combined design: joint upsampling without the fine stage, and sensitivity of contribution A to a wrong noise level."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'two_level_previous_frame.py')).read().split('out=[]')[0]; exec(src)
o=[]
for n,g in images():
    H,W=g.shape; g=g[:min(H,400)//8*8,:min(W,424)//8*8]; H2,W2=[v//8*8-16 for v in g.shape]; pv=lambda m:g[8+m:8+m+H2,8+m:8+m+W2] if m<=8 else None
    cur=pv(0); ye=exact(cur-128.,w_pot(cur,s),448.); r=[]
    for m in(0,4,8):
        p=pv(m); gc=np.round(down(p.astype(float),8)); yc=clenshaw(down(p-128.,8),w_pot(gc,s),.75,8); r.append(psnr(jb(yc,gc,cur,8),ye))
    o.append(r)
print('x8 upsample only: still, 4 px, 8 px',np.mean(o,0).round(1))
for ne in(1500.,6000.):
    import conditioned_weights as C; C.NE=ne
    D=[(n,g[40:296,60:380].astype(float)) for n,g in images()]; S=[C.make(g,i) for i,(n,g) in enumerate(D)]
    for rho,K in((.5,4),(.75,6)):
        T=lambda kind,k:np.mean([psnr(np.clip(C.run(x,C.weights(x,C.T_of(kind,x,E),k,True),rho,K),0,255),g) for (n,g),(x,E) in zip(D,S)])
        k0=max((.125,.18,.25,.35,.5),key=lambda k:T('joint+struct',k)); print(ne,rho,K,'k0',k0,'noise level x0.5,x0.7,x1,x1.4,x2:',[round(T('joint+struct',k0*m),2) for m in(.5,.7,1,1.4,2)],'best fixed',round(max(T('fixed',k) for k in(.125,.18,.25,.35,.5,.7)),2))
