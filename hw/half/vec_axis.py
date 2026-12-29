"""Smaller structure with stored tables. Whole-chain test files for the wrapper: python3 vec_axis.py W H pitch name K1 K2 KC CS  (choose the pitch so that at least 8193 pixels are sampled, the limit of the circuit)  (processor only).
Mode 1: image 0, image 1 (each made with its own tables). Mode 2: images 0,1,1 (each made with the tables of the image before)."""
import torch; torch.Tensor.cuda=lambda s,*a,**k:s; torch.nn.Module.cuda=lambda s,*a,**k:s
import os,sys; from banklib import *; HP=H+'/rule'; from cpu_model import *; _H=H; import onepass as O, transport as TR
W,H,p=map(int,sys.argv[1:4]); N=loadnet('lolv2'); B=loadbank(); small=not os.path.exists(HP+f'/../pynq_lean/golden_{W}x{H}.npz'); g=np.load(HP+f'/../pynq_lean/golden_{"600x400" if small else f"{W}x{H}"}.npz'); x=[a[100:100+H,200:200+W].transpose(2,0,1) if small else a.transpose(2,0,1) for a in g['x'][:2]]
import sys as _s; _a=_s.argv; _s.argv=_s.argv[:1]; import vm; _s.argv=_a; k1,k2,kc,cs,hc=map(int,sys.argv[5:10]); fn={}; exec('from transport import *',fn); bright,KS=fn['bright'],fn['KS']
def run(x,t): G,E=t; o,sat=vm.vhw(bright(torch.tensor(x)[None].float(),torch.tensor(G)[None]).long(),torch.tensor(E)[None].long(),KS,K1=k1,K2=k2,Kc=kc,cs=cs,cg='y0',**(dict(rc=.5) if hc else {})); return o[0].round().byte().numpy()
GT0=None
from banklib import tables as rtab; T=[rtab(a,p,N,B)[:2] for a in x]
st=lambda a:np.concatenate([a[:,r:r+8] for r in strip_rows(H,p)],1); f=lambda a:a.reshape(3,-1).T.astype(np.int64)
I=[st(x[0]),x[0],st(x[1]),x[1],x[0],x[1],x[1]]; Y=[run(x[0],T[0]),run(x[1],T[1]),run(x[0],T[1]),run(x[1],T[0]),run(x[1],T[1])]
hx=lambda L:'\n'.join('%06x'%(a<<16|b<<8|c) for a,b,c in np.concatenate([f(a) for a in L])); o=HP+f'/../build/half/{sys.argv[4]}'
open(o+'.i','w').write(hx(I)); open(o+'.o','w').write(hx(Y)); sr=strip_rows(H,p); c=words(N,B,I[0][0].size); assert len(c)==4900
open(o+'.c','w').write('\n'.join('%08x'%v for v in c+[I[0][0].size,len(sr)<<22|p<<11|sr[0]])); assert 8193<=I[0][0].size<=262143, "outside the range of the circuit"; print('NS',I[0][0].size,'strips',len(sr),sr[0],'words',len(c))
