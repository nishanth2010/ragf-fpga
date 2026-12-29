"""small.py <full design folder> <name> <W> <H> <out> : the same circuit, all free choices pinned, at a small size"""
import sys,json,ragfgen as R
d,n,W,H,o=sys.argv[1:6]; j=json.load(open(f'{d}/{n}.json')); s=dict(j['spec']); g=j['design']; p=j['parameters']; s.update(width=int(W),height=int(H),stages=g['stages'],fraction=g['state_fraction_bits'],guard=g['flux_guard_bits'],scale_bits=p['T'],out_bits_min=g['output_fraction_bits'],out_bits_max=g['output_fraction_bits'])
b,_=R.search(s,R.Filter(R.F(g['rho']))); r=R.emit(b,o); q=r['parameters']; assert {k:v for k,v in q.items() if k not in('W','H','R')}=={k:v for k,v in p.items() if k not in('W','H','R')},'not the same circuit'; print('same circuit apart from the image size',n)
