"""Board files for structure (b'): trained numbers and expected images, taken from the same exact-model vectors as the simulations. python3 export_board.py  (processor only)"""
import numpy as np,os; H=os.path.dirname(os.path.abspath(__file__)); B=H+'/../build/half/'; O=H+'/../pynq_half/'
u=lambda f,n:np.array([int(l,16) for l in open(f)],np.uint32)
px=lambda v,W,Hh:np.stack([v>>16&255,v>>8&255,v&255],-1).astype(np.uint8).reshape(Hh,W,3)
first=None
for W,Hh,n in((600,400,'f600'),(1280,720,'f720'),(1920,1080,'f1080')):
    c=u(B+n+'.c',None); Ns=int(c[4900]); w=c[:4900].copy(); w[4891]=0      # the reciprocal of the pixel count depends on the size: the driver fills it in
    if first is None: first=w; w.tofile(O+'net7_lol.bin')
    assert (w==first).all(); i=u(B+n+'.i',None); o=u(B+n+'.o',None); N=W*Hh
    x=[px(i[Ns:Ns+N],W,Hh),px(i[2*Ns+N:2*Ns+2*N],W,Hh)]; y=[px(o[k*N:(k+1)*N],W,Hh) for k in range(4)]
    g=np.load(H+f'/../pynq_v5/trained_v5/golden5_{W}x{Hh}.npz')['x']; assert (g[0]==x[0]).all() and (g[1]==x[1]).all()
    np.savez_compressed(O+f'golden7_{W}x{Hh}.npz',x=np.stack(x),y00=y[0],y11=y[1],y01=y[2],y10=y[3]); print(W,Hh,Ns,flush=True)
