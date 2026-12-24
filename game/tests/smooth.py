"""How smoothly does the hand move? Reads what tests/play.gd `trace` wrote down.
For every part of the run: the hardest start or stop (change of speed within one frame, in m/s), and the shake (mean change of push)."""
import sys

import numpy as np

for f in sys.argv[1:]:
    rows = [l.split() for l in open(f)]
    mark = np.array([r[0] for r in rows])
    d = np.array([[float(x) for x in r[1:]] for r in rows])
    dt = d[:, 0].mean()
    print(f.split('/')[-1], '  %.1f ms a frame' % (dt * 1000))
    print('%-10s %28s %28s %22s' % ('', 'right hand: hardest jolt', 'left hand', 'head / view turn'))
    for m in dict.fromkeys(mark):
        k = np.where(mark == m)[0]
        if len(k) < 6 or m == '-':
            continue
        out = []
        for a, b in ((1, 4), (8, 11), (15, 18), (18, 20)):
            p = d[k[0]:k[-1] + 1, a:b]
            v = np.diff(p, axis=0) / dt
            j = np.linalg.norm(np.diff(v, axis=0), axis=1)
            push = np.diff(np.diff(v, axis=0), axis=0) / dt
            out += [j.max(), np.linalg.norm(push, axis=1).mean()]
        print('%-10s %14.2f %13.1f %14.2f %13.1f %10.2f %11.2f' % (m, out[0], out[1], out[2], out[3], out[4], out[6]))
