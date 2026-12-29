import sys; sys.path.insert(0,''+__import__('os').path.dirname(__import__('os').path.dirname(__import__('os').path.abspath(__file__)))); sys.argv
exec(open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'two_level_fidelity.py')).read().split('rows=[]')[0].replace('def down(a): return a.reshape(a.shape[0]//4,4,a.shape[1]//4,4).mean((1,3))',''))
def down(a,q): return a.reshape(a.shape[0]//q,q,a.shape[1]//q,q).mean((1,3))
def jb(yc,gc,g,q):
    H,W=g.shape;Y=(np.arange(H)+.5)/q-.5;X=(np.arange(W)+.5)/q-.5
    y0=np.floor(Y).astype(int);x0=np.floor(X).astype(int);fy=(Y-y0)[:,None];fx=(X-x0)[None];n=d=0
    for dy in(0,1):
        for dx in(0,1):
            yy=np.clip(y0+dy,0,H//q-1)[:,None];xx=np.clip(x0+dx,0,W//q-1)[None]
            ws=np.where(dy,fy,1-fy)*np.where(dx,fx,1-fx)*2.0**-np.minimum(np.abs(g-gc[yy,xx]).astype(int)>>s,12)
            n=n+ws*yc[yy,xx];d=d+ws
    return n/d
def two(cur,prev,q,r,K,Kf):   # coarse field from prev frame, joint upsample + fine stage from current
    gc=np.round(down(prev.astype(float),q));yc=clenshaw(down(prev-128.,q),w_pot(gc,s),r,K)
    return clenshaw(jb(yc,gc,cur,q),w_pot(cur,s),.75,Kf)
out=[]
for n,g in images():
    g=g[:, :].copy(); H,W=g.shape; g=g[:min(H,400)//8*8]; W=min(W,424)//8*8
    cur=g[8:-8,8:W-8]; x=cur-128.; w=w_pot(cur,s); ye=exact(x,w,448.); H2,W2=cur.shape
    cur=cur[:H2//8*8,:W2//8*8]; ye=ye[:cur.shape[0],:cur.shape[1]]
    pv=lambda m:g[8+m:8+m+cur.shape[0],8+m:8+m+cur.shape[1]]
    R={'K32':clenshaw(cur-128.,w_pot(cur,s),15/16,32)}
    for q,r,K in((4,.875,16),(8,.75,8)):
        for m in(0,2,4,8): R['x%d prev-shift%d'%(q,m)]=two(cur,pv(m),q,r,K,4)
    out.append([psnr(v,ye) for v in R.values()])
for k,v in zip(R,np.array(out).T): print(k,np.round(v,1),'mean %.1f'%v.mean())
