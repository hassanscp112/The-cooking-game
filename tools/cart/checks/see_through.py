"""Looks at the light cart from many places and finds spots where one sees the inside of a piece: there the game shows a hole.
   python see_through.py straw|wood|cloth [thin]"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import numpy as np
import base, scene as S, phone_mesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
if 'thin' in sys.argv:
    __import__('config').use('thin')
for r in ('straw', 'wood', 'cloth'):
    if r in sys.argv:
        base.C['roof'] = r
S.reset()
parts, wheels, kit, slots = phone_mesh.build()
V, F, who = [], [], []
for p in parts:
    b = len(V)
    V += [Vector(q) for q in np.concatenate(p.V)]
    F += [[b + k for k in f] for f in p.F]
    who += [f'{p.name}/{m}' for m in p.M]
tree = BVHTree.FromPolygons(V, F)
rng = np.random.default_rng(4)
bad, n = {}, 0
for k in range(150):
    a, far = rng.uniform(0, 2 * np.pi), rng.uniform(1.0, 5.0)
    eye = Vector((np.cos(a) * (far + 1.0), np.sin(a) * far, rng.uniform(.5, 2.0) if k % 3 else rng.uniform(2.5, 5)))
    if k % 5 == 0:
        eye = Vector((rng.uniform(-1.3, 1.3), rng.uniform(-.6, .6), rng.uniform(1.2, 1.9)))
    for q in rng.uniform((-2.3, -1.4, .1), (2.3, 1.4, 3.6), (900, 3)):
        d = (Vector(q) - eye).normalized()
        at, nn, i, _ = tree.ray_cast(eye, d)
        n += 1
        if at is not None and nn.dot(d) > .02:
            bad.setdefault(who[i], []).append([round(float(x), 2) for x in at])
print(n, 'looks')
for k, v in sorted(bad.items(), key=lambda x: -len(x[1])):
    print(len(v), k, v[:3])
