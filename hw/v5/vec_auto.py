"""Test files for the version 5 table maker: python3 vec_auto.py W H pitch name  (processor only). Same numbers as version 4; the constant sixth input of the table networks is folded into the bias."""
import os,sys; os.environ['CUDA_VISIBLE_DEVICES']=''
HP=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HP+'/../../ragf-model/step8'); from cpu_model import *
_ln=loadnet
def loadnet(n):      # five-input table networks, exactly equal to the six-input ones: input 2 was always -1.0, the bias input is +1.0
    N=_ln(n)
    for t in N.t:
        w,sh=t[0]; b=w[:,-1]-w[:,2]; assert abs(b).max()<2048,'folded bias does not fit 12 bits'; t[0]=(np.concatenate([w[:,:2],w[:,3:-1],b[:,None]],1),sh)
    run=N.run; N.run=lambda L,x:run(L,np.delete(x,2,0) if x.shape[0]==6 else x); N.five=True; return N
def config(N):
    R=np.zeros((486,24),np.int64); a=0
    for i,(w,_) in enumerate(N.f):
        for g in range(-(-w.shape[0]//24)): k=w[24*g:24*g+24]; R[a:a+w.shape[1],:k.shape[0]]=k.T; a+=w.shape[1]
    for i in(0,1):
        for t in N.t: w=t[i][0]; R[a:a+w.shape[1],:]=w.T; a+=w.shape[1]
    for j,t in enumerate(N.t): R[a:a+25,j]=t[2][0][0]
    q=R.reshape(-1)&4095; w2=[int(q[2*i]|q[2*i+1]<<12) for i in range(len(q)//2)]; sh=[x[1] for x in N.f]+[x[1] for t in N.t for x in t]; assert all(1<=x<16 for x in sh)
    s=sum(x<<(4*i) for i,x in enumerate(sh)); return w2,[s&0xffffffff,s>>32],[(b&65535)<<16|(a&65535) for a,b in N.a]
rc=lambda Ns:((1<<34)//Ns+1)>>1
def words(N,Ns): w,s,ab=config(N); return w+s+[rc(Ns)]+ab
if __name__=='__main__':
    W,H,p=map(int,sys.argv[1:4]); N=loadnet('lolv2'); g=np.load(HP+f'/../pynq_lean/golden_{W}x{H}.npz')['x']; X=[];T=[]
    for x in(g[0],g[1]):
        x=x.transpose(2,0,1); s=np.concatenate([x[:,a:a+8] for a in strip_rows(H,p)],1); G,E,z=make_tables(stats(x,p),N); t=np.zeros(2048,int); t[:768]=G.ravel(); [t.__setitem__(slice(768+256*k,768+256*k+168),E[k]) for k in range(3)]; X.append(s.reshape(3,-1).T.astype(int)); T.append(t); print(s.shape,z)
    o=HP+f'/../build/v5/{sys.argv[4]}'; X=np.concatenate(X); open(o+'.px','w').write('\n'.join('%06x'%(a<<16|b<<8|c) for a,b,c in X)); open(o+'.cfg','w').write('\n'.join('%08x'%v for v in words(N,s[0].size))); open(o+'.tab','w').write('\n'.join('%04x'%v for v in np.concatenate(T))); print('NS',s[0].size)
