"""what the triangles of a shop are spent on: python count.py grocery"""
import sys, numpy as np
import foods
from make import OUT
from tiles import NAMES
j, acc = foods.read_glb(OUT + '/%s.glb' % sys.argv[1])
q = j['meshes'][0]['primitives'][0]
t, w = acc(q['indices']).reshape(-1, 3), acc(q['attributes']['TEXCOORD_1'])
n = np.bincount((w[t[:, 0], 0] % 64).astype(int), minlength=len(NAMES))
print(sys.argv[1], len(t), '  '.join('%s %d' % (NAMES[i], n[i]) for i in np.argsort(-n) if n[i]))
