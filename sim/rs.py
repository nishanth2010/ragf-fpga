# Row sampling against all rows on scenes with bright lights, using the Verilog design itself (Verilator)
import numpy as np,glob,subprocess,os
from PIL import Image
from concurrent.futures import ThreadPoolExecutor as P
H,W=400,600; rng=np.random.default_rng(1); yy,xx=np.mgrid[:H,:W]; os.makedirs('w',exist_ok=True)
def crop(a): h,w=a.shape[:2]; return a[(h-H)//2:(h-H)//2+H,(w-W)//2:(w-W)//2+W]
S=[]
for f in sorted(glob.glob('im/*/*')):
    a=np.array(Image.open(f).convert('RGB'))
    if a.shape[0]>=H and a.shape[1]>=W: S.append((f,crop(a),'sdsd_sid' if 'sdsd' in f or 'sid' in f else 'lolv2'))
def rows(p): o=(p-8)//2//8*8; return [o+p*k for k in range((H-8-o)//p+1)]
def light(a,cs,r,glow):     # saturated discs with a soft halo, noise of the image kept elsewhere
    L=np.zeros((H,W),np.float32)
    for y,x in cs:
        d=np.hypot(yy-y,xx-x); L=np.maximum(L,np.where(d<=r,1,glow*np.exp(-(d-r)/(1.5*r))))
    return np.clip(a+255*L[...,None],0,255).round().astype(np.uint8)
def band(a,off,h):          # bright horizontal bands that lie between (off) the sampled strips
    b=a.astype(np.float32).copy()
    for r in rows(16): b[r+off:r+off+h]=np.clip(b[r+off:r+off+h]*1+160,0,255)
    return b.round().astype(np.uint8)
def pts(n): return list(zip(rng.integers(0,H,n),rng.integers(0,W,n)))
C={'no light added':lambda a:a,'1 large light, radius 40':lambda a:light(a,pts(1),40,.4),'5 lights, radius 12':lambda a:light(a,pts(5),12,.4),'40 small lights, radius 3':lambda a:light(a,pts(40),3,.4),
 '40 small lights, all between strips':lambda a:light(a,[(int(rng.choice(rows(16)))+12,x) for _,x in pts(40)],3,0),'half of the image lit':lambda a:np.concatenate([a[:200],np.clip(a[200:].astype(int)+100,0,255).astype(np.uint8)]),
 'bright bands only between strips':lambda a:band(a,9,6)}
J={'lolv2':[],'sdsd_sid':[]}; 
for i,(f,a,n) in enumerate(S):
    for j,(c,g) in enumerate(C.items()):
        b=g(a); b.tofile(f'w/{i}_{j}.x')
        for nm,p in(('all',8),('16',16),('64',64)):
            np.concatenate([b[r:r+8] for r in(range(0,H,8) if p==8 else rows(p))]).tofile(f'w/{i}_{j}_{nm}.s'); J[n].append(f'w/{i}_{j}.x w/{i}_{j}_{nm}.s w/{i}_{j}_{nm}.o')
def go(a): n,l=a; return subprocess.run(['./rs',f'nets/net5_{n}.bin'],input='\n'.join(l),text=True,capture_output=True).stdout
T=[(n,l[k::2]) for n,l in J.items() for k in(0,1)]
out=''.join(P(4).map(go,T)); assert out.count('ovf 0')==sum(map(len,J.values())),out[-300:]
R=lambda i,j,n:np.fromfile(f'w/{i}_{j}_{n}.o',np.uint8).astype(np.float64)
Z={l.split()[0]:l.split()[1:3] for l in out.splitlines()}
print(len(S),'scenes',{n:sum(s[2]==n for s in S) for n in J})
print('condition | spacing | PSNR between outputs: median, worst | mean brightness shift: median abs, worst | noise values (raw) max abs diff')
res={}
for j,c in enumerate(C):
    for n in('16','64'):
        q=[];m=[];z=[]
        for i in range(len(S)):
            A,B=R(i,j,'all'),R(i,j,n); q.append(10*np.log10(255**2/max(((A-B)**2).mean(),1e-3))); m.append(B.mean()-A.mean())
        res[c,n]=(q,m); print(f'{c:38s} {n:3s} {np.median(q):6.1f} {min(q):6.1f}  {np.median(np.abs(m)):5.2f} {max(m,key=abs):6.2f}  worst scene {S[int(np.argmin(q))][0]}')
np.save('res.npy',res,allow_pickle=True)
