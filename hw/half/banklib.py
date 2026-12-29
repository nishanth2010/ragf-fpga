"""Exact whole-number model of the lean version (processor only): weights from the stored bank made by ragf-model/step15/bank_make.py."""
import os,sys,numpy as np; H=os.path.dirname(os.path.abspath(__file__))+'/..'; sys.path[:0]=[H+'/../ragf-model/step8',H+'/v5']
from tabs import *; import cpu_model as C
def loadbank(g='lol'): q=np.load(H+f'/../results/step15/bank_{g}.npz'); return q['c'],q['bank']
def bank_tab(z,B): c,b=B; z=np.array(z[:3],np.int64); ix=((((z*c[:,:3]).sum(1)>>8)+c[:,3]+2048)>>12).clip(0,15); return np.stack([b[ix[t],t] for t in range(3)])
def tables(x,p,N,B): G,E,z=C.make_tables(C.stats(x,p),N); return G,bank_tab(z,B),z
def config(N,B):     # 3,882 words of network weights, 1,008 bank words, shifts, noise fit, index constants
    q=[]
    for w,_ in N.f:
        n=-(-w.shape[0]//4)*4; k=np.zeros((n,w.shape[1]),np.int64); k[:w.shape[0]]=w
        for a in range(0,n,4): q+=k[a:a+4].T.ravel().tolist()
    q=np.array(q)&4095; assert len(q)==1941*4; sh=[s for _,s in N.f]; assert all(1<=s<16 for s in sh)
    c,bk=B; bw=[int(sum(int(e)<<4*l for l,e in enumerate(bk[i,t,8*d:8*d+8]))) for i in range(16) for t in range(3) for d in range(21)]; assert abs(c[:,:2]).max()<32768 and abs(c[:,2]).max()<4096 and abs(c[:,3]).max()<2**18
    return [int(a|b<<12) for a,b in zip(q[::2],q[1::2])],bw,sum(s<<4*i for i,s in enumerate(sh)),[(b&65535)<<16|(a&65535) for a,b in N.a],[int((v[1]&65535)<<16|(v[0]&65535)) for v in c]+[int((v[3]&0x7ffff)<<13|(v[2]&0x1fff)) for v in c]
def words(N,B,Ns): w,bw,sh,ab,k=config(N,B); return w+bw+[sh,((1<<34)//Ns+1)>>1]+ab+k      # registers: 3882 x 1, 1008 x 3, then 2, 4, 5, 6, 7..12
