"""Finds bits of the cart that touch nothing. python floating.py full|light [straw] [thin]"""
# inside each part: pieces that touch nothing else of the whole cart (floating bits)
import bpy, sys, numpy as np
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..'))
import scene as S, base, kit
from mathutils.bvhtree import BVHTree
from mathutils import Vector
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
light='light' in sys.argv
if 'thin' in sys.argv: __import__('config').use('thin')
for r in ('straw','wood','cloth'):
    if r in sys.argv: base.C['roof']=r
S.reset()
if light:
    import phone_mesh; parts,wheels,kp,slots=phone_mesh.build()
else:
    parts,wheels,bays=base.build(True); kp,slots=kit.build(bays)
P=[]
for p in list(parts)+list(kp):
    A=np.concatenate(p.V); F=[list(f) for f in p.F]
    e=np.array([(f[i],f[(i+1)%len(f)]) for f in F for i in range(len(f))])
    n,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(A),len(A))),directed=False)
    fl=np.array([lab[f[0]] for f in F])
    mats=[p.M[i] if len(p.M)==len(F) else '?' for i in range(len(F))]
    for c in np.unique(fl):
        idx=np.where(lab==c)[0]; mp={v:i for i,v in enumerate(idx)}
        G=[[mp[v] for v in F[i]] for i in np.where(fl==c)[0]]
        a=A[idx]; P.append((p.name,mats[np.where(fl==c)[0][0]],a,G,a.min(0),a.max(0)))
print(len(P),'pieces')
T=[BVHTree.FromPolygons([Vector(v) for v in q[2]],q[3]) for q in P]
lo=np.array([q[4] for q in P]); hi=np.array([q[5] for q in P])
for i,q in enumerate(P):
    near=np.where((lo<=q[5]+.03).all(1)&(hi>=q[4]-.03).all(1))[0]
    d=9;w=''
    for j in near:
        if j==i: continue
        if T[i].overlap(T[j]): d=0;break
        for a,b in ((i,j),(j,i)):
            pts=P[a][2][::max(1,len(P[a][2])//150)]
            m=min((T[b].find_nearest(Vector(v),d+.001)[3] or 9) for v in pts)
            if m<d: d=m;w=P[j][0]+'/'+P[j][1]
        if d<.0012: break
    if d>.0025: print(f'{d*1000:6.1f} mm  {q[0]:22s} {q[1]:8s} at {np.round((q[4]+q[5])/2,2)} size {np.round(q[5]-q[4],3)} nearest {w}')
