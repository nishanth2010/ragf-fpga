import re,sys
from collections import Counter
C=Counter(); cur=None; out=open(sys.argv[2],'w')
for l in open(sys.argv[1]):
    m=re.match(r'  (RAMB\w+|\w+) (#\(|\\|\w)',l)
    if m: cur=m[1]
    q=re.match(r"\s*\.(INITP?_\w+)\((\d+)'(\w)([0-9a-fxX]+)\)",l)
    if q and cur.startswith('RAMB'):
        n,w,b,v=q.groups()
        if len(n)==6 and n[-1] in 'AB' : C[cur,'latch']+=1; continue
        if cur=='RAMB36E1':
            assert set(v)<=set('0xX'),(n,v); C[cur,'zero']+=1; continue
        if set(v)<=set('0xX'): C[cur,'zero']+=1; continue
        C[cur,n[:5],'kept']+=1
    out.write(l)
print(C)
