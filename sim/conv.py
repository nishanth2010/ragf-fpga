import numpy as np
D={s:f'golden/golden5_{s}.npz' for s in ('600x400','1280x720','1920x1080')}
P={400:16,720:32,1080:64}
def strip_rows(H,p): o=(p-8)//2//8*8; return [o+p*k for k in range((H-8-o)//p+1)]
for s in ('600x400','1280x720','1920x1080'):
    W,H=map(int,s.split('x')); g=np.load(f'{D[s]}'); r=strip_rows(H,P[H]); x=g['x']
    x.tofile(s+'.x'); np.stack([g[k] for k in('y00','y01','y10','y11')]).tofile(s+'.y')
    np.concatenate([x[:,a:a+8] for a in r],1).tofile(s+'.s'); Ns=8*W*len(r)
    np.array([Ns,((1<<34)//Ns+1)>>1,len(r)<<22|P[H]<<11|r[0]],np.uint32).tofile(s+'.p'); print(s,len(r),Ns)
