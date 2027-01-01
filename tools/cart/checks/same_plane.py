"""Finds faces in the same plane, which would flicker in the game. python same_plane.py full|light [straw] [thin]"""
# faces that lie in the same plane and overlap: they would flicker in the game
import bpy, sys, numpy as np
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..'))
import scene as S, base, kit
from mathutils.bvhtree import BVHTree
from mathutils import Vector
if 'thin' in sys.argv: __import__('config').use('thin')
for r in ('straw','wood','cloth'):
    if r in sys.argv: base.C['roof']=r
S.reset()
if 'light' in sys.argv:
    import phone_mesh; parts,wheels,kp,slots=phone_mesh.build()
else: parts,wheels,bays=base.build(True); kp,slots=kit.build(bays)
rng=np.random.default_rng(2); V=[];F=[];O=[];M=[]
for p in list(parts)+list(kp):
    if p.name=='Counter_Top_Right': continue
    b=len(V); A=np.concatenate(p.V); V+=[Vector(v) for v in A]
    for f,m in zip(p.F,p.M): F.append([b+i for i in f]); O.append(p.name); M.append(m)
T=BVHTree.FromPolygons(V,F); bad={}
P=np.array([v[:] for v in V])
for i,f in enumerate(F):
    q=P[f]; n=np.zeros(3)
    for k in range(len(q)): n+=np.cross(q[k],q[(k+1)%len(q)])
    a=np.linalg.norm(n)/2
    if a<4e-5: continue
    n/=2*a
    hits=0; N=6
    for _ in range(N):
        w=rng.dirichlet(np.ones(len(q))); c=w@q
        for loc,nn,j,d in T.find_nearest_range(Vector(c),.0004):
            if j!=i and O[j]+M[j] and abs(nn.dot(Vector(n)))>.9995 and nn.dot(Vector(n))>0 and not set(F[j])&set(f):
                hits+=1; who=j; break
    if hits>=N//2:
        # visible from outside?
        vis=T.ray_cast(Vector(q.mean(0)+n*.003),Vector(n))[0] is None or T.ray_cast(Vector(q.mean(0)+n*.003),Vector(n))[3]>.05
        k=(O[i],M[i],O[who],M[who],'open' if vis else 'hidden'); r=bad.setdefault(k,[0,0,None]); r[0]+=1; r[1]+=a; r[2]=np.round(q.mean(0),2)
for k,v in sorted(bad.items(),key=lambda t:-t[1][1]):
    if k[4]=='open': print(k,v[0],'area cm2',round(v[1]*1e4,1),v[2])
print('hidden kinds',sum(k[4]=='hidden' for k in bad))
