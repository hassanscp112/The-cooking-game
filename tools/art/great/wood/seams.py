"""Do neighbouring pieces say the same along their common edge? seams.py LAND [X Z MANY]. Tables in steps of 255, height in metres (half a float: 4 to 8 mm coarse on a steep piece)"""
import sys, numpy as np
from maker import Load
L = Load(sys.argv[1]); x, z, n = map(int, sys.argv[2:5] or (2398, 4790, 7)); T = {(i, j): L.make(x + i * 32, z + j * 32, 1) for i in range(n) for j in range(n)}; worst = [0, 0]
for (i, j), o in T.items():
    for d, a, b in (((1, 0), np.s_[1:-1, -2:], np.s_[1:-1, :2]), ((0, 1), np.s_[-2:, 1:-1], np.s_[:2, 1:-1])):
        q = T.get((i + d[0], j + d[1]))
        if q is None: continue
        t = max(int(np.abs(o[k][a].astype(int) - q[k][b]).max()) for k in ("LAYERS", "MORE")); h = float(np.abs(o["HIGH"][a][..., 0].astype(float) + o["INFO"][0] - q["HIGH"][b][..., 0] - q["INFO"][0]).max())
        if t > 2 or h > .008: print("piece", (i, j), "to", d, "tables", t, "height", h)
        worst = [max(worst[0], t), max(worst[1], h)]
print("worst: tables", worst[0], "of 255, height %.4f m" % worst[1]); sys.exit(worst[0] > 2 or worst[1] > .008)
