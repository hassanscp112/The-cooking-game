"""Do the posts and the roof of the thin cart touch anything on their way down, and do its four tongues fit into the notches?
   python checks/lowering.py CART_PHONE.glb thin.json     (only the posts in their own holes in the counter may show up)"""
import json
import os
import sys

import numpy as np
import bpy  # noqa: F401  brings mathutils
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'art'))
from phone_glb import Src, move
s=Src(sys.argv[1]); P={}
for n in s.j['nodes']:
    if 'mesh' in n:
        p,R,t=s.part(n['name']); P[n['name']]=(move(p,R,t)[0],p[3])
tree=lambda v,f: BVHTree.FromPolygons([tuple(q) for q in v],[tuple(map(int,t)) for t in f])
fixed={k:(v,tree(*v)) for k,v in P.items() if k not in('Cart_Posts','Cart_Roof','Cart_Flags')}
import math
info=json.load(open(sys.argv[2]))
def turned(k,a):
    i=int(k[-1])-1; o=np.array(info['catches'][i]); a=-math.copysign(a,o[2]); v=P[k][0]-o
    c,n=math.cos(a),math.sin(a)
    return np.stack([v[:,0], v[:,1]*c-v[:,2]*n, v[:,1]*n+v[:,2]*c],1)+o
print('tongue tipped: highest', turned('Catch_2',info['open'])[:,1].max().round(3), 'reach in z', turned('Catch_2',info['open'])[:,2].max().round(3))
def go(d,a):
    out={}
    for m in ('Cart_Posts','Cart_Roof'):
        v=P[m][0]-np.array([0,d,0]); t=tree(v,P[m][1])
        for k,(vf,tf) in fixed.items():
            if k.startswith('Catch'): tf=tree(turned(k,a),P[k][1])
            hit=t.overlap(tf)
            if hit:
                c=np.array([v[P[m][1][x]].mean(0) for x,b in hit]); out[m[5:]+'/'+k]=(len(hit), c.min(0).round(2).tolist(), c.max(0).round(2).tolist())
    return out
for d in info['lifts']: print('in the notch, down',d, go(d,0))
seen={}
for d in np.arange(0,.875,.01):
    for k,v in go(d,info['open']).items(): seen.setdefault(k,[]).append((round(float(d),2),v[0]))
print('on the way, tongues tipped:', {k:(len(v),v[0],v[-1]) for k,v in seen.items()})
