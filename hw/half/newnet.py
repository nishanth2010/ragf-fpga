"""Uses the final trained numbers and stored tables of structure (b') in its test and export scripts: python3 newnet.py script.py <net name> args...   (loadnet('lolv2') then returns results/step16/net_<net name>.npz)"""
import sys,os,runpy,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,H+'/../../ragf-model/step8']; import torch; torch.Tensor.cuda=lambda s,*a,**k:s; torch.nn.Module.cuda=lambda s,*a,**k:s; import cpu_model as C
_l=C.loadnet; NM=sys.argv[2]; q=np.load(H+f'/../../results/step16/net_{NM}.npz')
def loadnet(n):
    N=_l(n); sh=q['sh']; f=[(q[f'f{i}'],int(sh[i])) for i in range(3)]; t=[[(q[f't{k}{i}'],int(sh[3+3*k+i])) for i in range(3)] for k in range(3)]
    assert [w.shape for w,_ in f]==[w.shape for w,_ in N.f] and [[w.shape for w,_ in a] for a in t]==[[w.shape for w,_ in a] for a in N.t]; N.f=f; N.t=t; N.a=[tuple(map(int,r)) for r in q['a']]; return N
C.loadnet=loadnet; import banklib as _B
def loadbank(g='lol'): b=np.load(H+f'/../../results/step16/bank_{NM}.npz'); return b['c'],b['bank']
_B.loadbank=loadbank; _B.loadnet=loadnet; sys.argv=[sys.argv[1]]+sys.argv[3:]; runpy.run_path(H+'/'+sys.argv[0],run_name='__main__')
