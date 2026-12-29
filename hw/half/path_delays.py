"""xsim 2024.2 can leave the output of a cell with several different input delays (seen on CARRY4) at a value its steady inputs do not allow, after a short pulse on one input.
Second step after wire_delays.py: every CARRY4, MUXF7, MUXF8 and LUT2..LUT5 becomes a module with one delay buffer per input-to-output path, followed by the plain logic function.
Each buffer gets the value Vivado wrote for that path. Logic, delays and timing checks are unchanged. Usage: path_delays.py in.v in.sdf out.v out.sdf"""
import re,sys
iv,isdf,ov,osdf=sys.argv[1:]; V=open(iv).read(); S=open(isdf).read()
T=['CARRY4','MUXF7','MUXF8','LUT2','LUT3','LUT4','LUT5']; n={}
def ren(m): n[m.group(2)]=n.get(m.group(2),0)+1; return m.group(1)+'P_'+m.group(2)+m.group(3)
V=re.sub(r'^(  )('+'|'.join(T)+r')(\s*#\(|\s*\\|\s+[A-Za-z_]|\s*\n)',ren,V,flags=re.M)
d=lambda i,o,a,b:f'  WDEL p_{a}_{b}(.I({i}),.O({o}));\n'
M='`timescale 1 ps / 1 ps\n'
b='module P_CARRY4(output [3:0] CO,output [3:0] O,input CI,input CYINIT,input [3:0] DI,input [3:0] S);\n'
for k in range(4):
    for o in ('O','CO'):
        t=f'{o}{k}'; pins=['CI','CYINIT']+[f'S{j}' for j in range(k+1)]+[f'DI{j}' for j in range(k+(o=='CO'))]
        for p in pins: b+=f'  wire {p}_{t};\n'+d(re.sub(r'(\D+)(\d)$',r'\1[\2]',p),f'{p}_{t}',p,t)
        c=f'(((CI_{t}!==1\'bz)&&CI_{t})||((CYINIT_{t}!==1\'bz)&&CYINIT_{t}))'
        for j in range(k): c=f'((S{j}_{t}&{c})|(~S{j}_{t}&DI{j}_{t}))'
        b+=f'  assign {o}[{k}]='+(f'S{k}_{t}^{c}' if o=='O' else f'(S{k}_{t}&{c})|(~S{k}_{t}&DI{k}_{t})')+';\n'
M+=b+'endmodule\n'
for t in ('MUXF7','MUXF8'): M+=f'module P_{t}(output O,input I0,input I1,input S); wire a,b,s;\n'+d('I0','a','I0','O')+d('I1','b','I1','O')+d('S','s','S','O')+'  assign O=s?b:a;\nendmodule\n'
for k in (2,3,4,5):
    M+=f"module P_LUT{k} #(parameter [{2**k-1}:0] INIT=0)(output O,"+','.join(f'input I{j}' for j in range(k))+f'); wire [{k-1}:0] i;\n'+''.join(d(f'I{j}',f'i[{j}]',f'I{j}','O') for j in range(k))+f'  LUT{k} #(.INIT(INIT)) l(.O(O),'+','.join(f'.I{j}(i[{j}])' for j in range(k))+');\nendmodule\n'
open(ov,'w').write(V+'\n'+M)
c=0; q=0
def cell(m):
    global c,q
    c+=1; r=[]
    for a,o,x in re.findall(r'\(IOPATH (\S+) (\S+) (\([^)]*\) \([^)]*\))\)',m.group(3)):
        q+=1; f=lambda s:s.replace('[','').replace(']',''); r.append(f'(CELL\n  (CELLTYPE "WDEL")\n  (INSTANCE {m.group(2)}/p_{f(a)}_{f(o)})\n  (DELAY\n    (ABSOLUTE\n      (IOPATH I O {x})\n    )\n  )\n)\n')
    return ''.join(r)
S=re.sub(r'\(CELL\s+\(CELLTYPE "('+'|'.join(T)+r')"\)\s*\(INSTANCE (\S+)\)(.*?)\n\)\n',cell,S,flags=re.S); open(osdf,'w').write(S)
print('cells in netlist',sum(n.values()),n,'cells in delay file',c,'path delays',q)
