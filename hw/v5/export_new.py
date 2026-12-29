"""Board files for version 5: trained numbers and expected images. python3 export_board.py  (processor only)"""
import torch; torch.Tensor.cuda=lambda s,*a,**k:s; torch.nn.Module.cuda=lambda s,*a,**k:s
import os,sys; from vec_auto import *; fn={}; exec('from transport import *',fn); hw,bright,KS=fn['hw'],fn['bright'],fn['KS']; O=HP+'/../pynq_v5/trained_v5/'
for n in('lolv2',): w,s,ab=config(loadnet(n)); np.array(w+s+ab,np.uint32).tofile(f'{O}net5_{n}.bin'); assert len(w)==5832
N=loadnet('lolv2'); run=lambda x,t:hw(bright(torch.tensor(x)[None].float(),torch.tensor(t[0])[None]),torch.tensor(t[1])[None],torch.zeros(1,1,dtype=torch.long),KS)[0].round().byte().numpy().transpose(1,2,0)
for W,H,p in((600,400,16),(1280,720,32),(1920,1080,64)):
    x=np.load(HP+f'/../pynq_lean/golden_{W}x{H}.npz')['x'][:2]; T=[make_tables(stats(a.transpose(2,0,1),p),N)[:2] for a in x]; np.savez_compressed(f'{O}golden5_{W}x{H}.npz',x=x,**{f'y{i}{j}':run(x[i].transpose(2,0,1),T[j]) for i in(0,1) for j in(0,1)}); print(W,H,flush=True)
