import io,contextlib,subprocess,numpy as np,json
import ragfgen as R, verify as V
from fractions import Fraction as F
H=W=41
with contextlib.redirect_stdout(io.StringIO()):
  rep=R.main('--rho 7/8 --reference order --stages 6 --norm rms --error 1 --width 41 --height 41 --out o_atk --name atk'.split())
p=rep['parameters'];c0=rep['center'];z=np.zeros((1,H,W),int);d=np.zeros((1,H,W));d[0,20,20]=1
x=np.where(V.exact(d,z,z,F(7,8),6)[0]>0,255,0)[None]
y,pk=V.integer(x-c0,z,z,p)
rec=np.zeros(x.shape,dtype=[("x","<i2"),("e","u1"),("s","u1")]);rec["x"]=x
open('in.bin','wb').write(np.int32(1).tobytes()+rec.tobytes())
subprocess.run(["verilator","--cc","--exe","--build","-Wno-fatal","-Wno-lint","-DRG_CHECK","--prefix","Vdut","--top-module","atk","--Mdir","ob","-CFLAGS",f"-O2 -DTW={W} -DTH={H} -DYMSB={p['BX']+p['FO']}","o_atk/atk.v","o_atk/rg_core.v","tb.cpp"],check=True,stdout=subprocess.DEVNULL)
print(subprocess.run(["ob/Vdut","in.bin","out.bin","0"],capture_output=True,text=True).stdout)
q=np.fromfile('out.bin','<i4').reshape(H,W)/2**p['FO'];m=y[0]/2**p['FO']+c0
print(rep['design']['error_total'],'state',pk,rep['design']['state_limit'],'centre: verilog',q[20,20],'model',m[20,20],'exact',np.clip(V.exact(x-c0,z,z,F(7,8),6)[0,20,20]+c0,0,255),'diff pixels',(q!=m).sum(),'RMS err',np.sqrt(((q-np.clip(V.exact(x-c0,z,z,F(7,8),6)[0]+c0,0,255))**2).mean()))
