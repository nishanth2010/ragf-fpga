import re,sys
from collections import Counter
for w in sys.argv[1:]:
    t=open(f'a{w}/memdump.txt').read()
    c=Counter()
    for cell in t.split('cell $mem_v2')[1:]:
        s=int(re.search(r'parameter \\SIZE (\d+)',cell)[1]);wd=int(re.search(r'parameter \\WIDTH (\d+)',cell)[1])
        n=cell.split('\n')[0]
        c[(s,wd)]+=1
    b=sum(k[0]*k[1]*v for k,v in c.items()); print(w,'macros',sum(c.values()),'bits',b, b/1024,'Kib')
    for k,v in sorted(c.items(),key=lambda z:-z[0][0]*z[0][1]*z[1]): print(k,v,k[0]*k[1]*v)
