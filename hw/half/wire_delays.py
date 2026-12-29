"""xsim 2024.2 reports the wire (INTERCONNECT) delays of Vivado's delay file as annotated but does not apply them, seen on an eight-register test circuit.
This makes them explicit: a delay cell WDEL is put in front of every cell input that has a wire delay, and the delay file gives each one its Vivado value as an ordinary cell delay.
Logic, cell delays and timing checks are unchanged. Usage: wire_delays.py in.v in.sdf out.v out.sdf top"""
import os,re,sys,collections
iv,isdf,ov,osdf,TOP=sys.argv[1:]; UN=os.environ['XILINX_VIVADO']+'/data/verilog/src/unisims/'
V=open(iv).read(); S=open(isdf).read(); un=lambda s:s.replace('\\','').strip()
D=[(a,d) for a,d in re.findall(r'\(INTERCONNECT \S+ (\S+) (\([^)]*\) \([^)]*\))\)',S)]
ID=r'(?:\\\S+ |[A-Za-z_]\w*)'
def close(s,i):   # index after the parenthesis matching s[i]
    d=0
    while True:
        c=s[i]
        if c=='\\': i=s.index(' ',i)      # escaped name, may hold brackets
        elif c=='"': i=s.index('"',i+1)
        elif c=='(': d+=1
        elif c==')':
            d-=1
            if d==0: return i+1
        i+=1
mods={}   # name -> (start,end,instances)
heads=[m for m in re.finditer(r'^module (\S+)\s',V,re.M)]
names={un(m.group(1)) for m in heads}
inst=re.compile(r'^  (?:\(\*.*?\*\)\s*\n\s*)*([A-Za-z_\\]\S*)\s*(#?\()?',re.M)
def scan(b,e):
    r=[]; i=b
    for m in re.finditer(r'^  ('+ID+r')( #\(|\s*\n?\s*(?='+ID+r'\s*\n?\s*\(\.))',V[b:e],re.M):
        t=un(m.group(1))
        if t in('input','output','wire','reg','assign','inout','initial','tri0','tri1','parameter','supply0','end','module'): continue
        j=b+m.end()
        if m.group(2).startswith(' #('): j=close(V,j-1)
        n=re.compile(r'\s*('+ID+r')\s*\(').match(V,j)
        if not n: continue
        r.append((t,un(n.group(1)),b+m.start(),n.end()-1,close(V,n.end()-1)))
    return r
for h in heads: e=V.index('\nendmodule',h.start()); mods[un(h.group(1))]=(h.start(),e,scan(h.end(),e))
path={}   # leaf path -> (module, instance)
def walk(m,p):
    for t,n,*_ in mods[m][2]:
        if t in names: walk(t,p+n+'/')
        else: path[p+n]=(m,n)
walk(TOP,'')
need=collections.defaultdict(set); miss=0; dl=[]
for a,d in D:
    i,p=a.rsplit('/',1) if '/' in a else ('',a)
    raw=i; i=un(i)
    if i not in path: miss+=1; continue
    b=re.match(r'(\w+)(?:\[(\d+)\])?$',un(p)); need[path[i]].add(b.group(1)); dl.append((raw,b.group(1),int(b.group(2) or 0),d))
W={}
def width(t,p):
    if (t,p) not in W: m=re.search(r'input\s*(?:wire\s*)?(?:\[(\d+):0\])?\s*(?:\w+\s*,\s*)*'+p+r'\b',open(UN+t+'.v').read()); W[t,p]=int(m.group(1) or 0)+1
    return W[t,p]
ed=[]; used=set()
for m,(s,e,I) in mods.items():
    for t,n,st,a,z in I:
        ps=need.get((m,n)); 
        if t in names or not ps: continue
        pre=[]; i=a+1
        while True:
            q=re.compile(r'[\s,]*\.(\w+)\(').match(V,i)
            if not q: break
            j=close(V,q.end()-1); p=q.group(1); x=V[q.end():j-1]
            if p in ps and x.strip():
                w=width(t,p); o=f'\\{n}__{p}_w '; k=f'\\{n}__{p}_i '; pre.append(f'  wire [{w-1}:0] {o},{k};\n  assign {k}= {x} ;\n'+''.join(f'  WDEL \\{n}__{p}_d_{b} (.I({k}[{b}]),.O({o}[{b}]));\n' for b in range(w))); ed.append((q.end(),j-1,o)); used.add((m,n,p))
            i=j
        ed.append((st,st,''.join(pre)))
out=[];c=0
for s,e,x in sorted(ed): out.append(V[c:s]); out.append(x); c=e
out.append(V[c:]); V2=re.sub(r'initial begin\s*\$sdf_annotate[^\n]*\nend','',''.join(out)); open(ov,'w').write(V2+'\n`timescale 1 ps / 1 ps\nmodule WDEL(input I,output O); buf(O,I); specify (I=>O)=0; endspecify endmodule\n')
k=[m.start() for m in re.finditer(r'\(CELL\s',S[:S.index('(INTERCONNECT')])][-1]; o=[S[:k]]; g=0
for i,p,b,d in dl:
    if (*path[un(i)],p) not in used: g+=1; continue
    o.append(f'(CELL\n  (CELLTYPE "WDEL")\n  (INSTANCE {i}__{p}_d_{b})\n  (DELAY\n    (ABSOLUTE\n      (IOPATH I O {d})\n    )\n  )\n)\n')
print('wire delays',len(D),'placed',len(dl)-g,'unknown cells',miss,'pins not found',g)
open(osdf,'w').write(''.join(o)+')\n')
