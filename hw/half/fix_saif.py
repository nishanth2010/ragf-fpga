"""Make a Vivado-simulator activity file readable for Vivado's power tool: python3 fix_saif.py in.saif out.saif
Renames the test-bench scope (its name holds parameter values) and removes the escape marks around signal names."""
import re,sys
o=open(sys.argv[2],'w')
for i,l in enumerate(open(sys.argv[1]),1):
    if i==12: l='   (INSTANCE tb\n'
    m=re.match(r'^(\s*\((?:INSTANCE\s+)?)\\\\?(.*?)\\?\s*( \(T0.*|)$',l.rstrip('\n'))
    if m and ('INSTANCE' in l or '(T0' in l): l=m[1]+m[2].rstrip('\\ ')+m[3]+'\n'
    o.write(l)
