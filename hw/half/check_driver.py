"""Runs the set-up part of the board driver without a board and compares every register write with the simulation's set-up words."""
import sys,types,os,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); sys.dont_write_bytecode=True; sys.path.insert(0,H+'/../pynq_half')
class Reg(dict):
    def __init__(s,W,Hh): s.log=[]; s[1]=W; s[2]=Hh; s[3]=0x52414737
    def __setitem__(s,k,v): dict.__setitem__(s,k,v); s.log.append((k,v)) if k>3 else None
class A(np.ndarray): physical_address=0x10000000
al=lambda sh,t:np.zeros(sh,t).view(A)
import re
for W,Hh,n in((600,400,'f600'),(1280,720,'f720'),(1920,1080,'f1080')):
    r=Reg(W,Hh); p=types.ModuleType('pynq'); hw=open(H+f'/../pynq_half/ragf7_{W}x{Hh}.hwh').read(); assert 'INSTANCE="ragf4"' in hw and 'INSTANCE="dma"' in hw
    p.Overlay=lambda f:(os.stat(f),types.SimpleNamespace(ragf4=types.SimpleNamespace(mmio=types.SimpleNamespace(array=r)),ip_dict={'dma':{'phys_addr':0}}))[1]; p.allocate=al; p.Clocks=type('C',(),{}); p.MMIO=lambda a,l:types.SimpleNamespace(array={}); sys.modules['pynq']=p
    import ragf7; d=ragf7.Ragf7(f'{W}x{Hh}'); c=[int(l,16) for l in open(H+f'/../build/half/{n}.c')]; g=r.log
    pick=lambda a:[int(v) for k,v in g if k==a]; assert g[0]==(0x710,0) and pick(0x711)==c[:3882] and pick(0x713)==c[3882:4890] and pick(0x712)==[c[4890]] and all(pick(0x714+i)==[c[4891+i]] for i in range(9)) and pick(0x702)==[c[4900]] and pick(0x703)==[c[4901]]
    q=np.load(H+f'/../pynq_half/golden7_{W}x{Hh}.npz'); assert q['x'].shape==(2,Hh,W,3); print(W,Hh,'same',len(g),'register writes,',d.tx[1].n,'descriptors')
