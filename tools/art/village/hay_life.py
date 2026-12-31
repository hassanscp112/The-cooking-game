"""What moves in the hay barn: the hill of hay over the one who sleeps there with two boots, and one hen.   python hay_life.py [OUT.glb]
The game bends them (game/village/hay/sleeper.gdshader and hen.gdshader). Corners of the hill say in COLOR: r how much light they get,
g which part they are (in eighths), b how much of the movement they share. The hen: hay_hen.py."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]
OUT = os.path.join(HERE, '..', '..', '..', 'game', 'village', 'hay', 'life.glb')

up3 = lambda *a: np.array(a, float)


class Skin:
    """triangles with a part and a share"""

    def __init__(self):
        self.v, self.u, self.c = [], [], []

    def tri(self, q, u, part, share, light=1., to=None):
        q, u = np.asarray(q, float), np.asarray(u, float)
        share, light = np.broadcast_to(share, 3).astype(float), np.broadcast_to(light, 3).astype(float)
        if to is not None and np.cross(q[1] - q[0], q[2] - q[0]) @ to < 0:
            q, u, share, light = q[::-1], u[::-1], share[::-1], light[::-1]
        self.v.append(q), self.u.append(u)
        self.c.append(np.stack([light, np.full(3, (part + .5) / 8), share, np.ones(3)], 1))

    def rings(self, R, part, share, light, mid=None, size=1., shift=0., shut=False):
        """R: (rings, sides, 3), a skin round them. u runs round it and v along it, in metres. shut: the first and the last ring are closed"""
        n, k = R.shape[:2]
        mid = R.mean(1) if mid is None else mid
        round_ = np.linalg.norm(R - np.roll(R, 1, 1), axis=2).sum(1).max()
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(R, axis=0), axis=2).mean(1))]) + shift
        a, b = R[:-1], R[1:]                               # which way round is outside? Asked once for the whole skin: where it closes, a single face can't tell
        turn = np.sum(np.cross(np.roll(a, -1, 1) - a, b - a) * ((a + b) / 2 - (mid[:-1] + mid[1:])[:, None] / 2)) < 0
        share, light = np.broadcast_to(np.asarray(share, float).reshape(-1, 1) if np.ndim(share) == 1 else share, (n, k)), np.broadcast_to(np.asarray(light, float).reshape(-1, 1) if np.ndim(light) == 1 else light, (n, k))
        for i in range(n - 1):
            for j in range(k):
                j1 = (j + 1) % k
                q = [(i, j), (i, j1), (i + 1, j1), (i + 1, j)]
                w = [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
                P = np.array([R[a] for a in q])
                U = np.array([[a / k * round_ * size, along[b]] for a, b in w])
                S, L = np.array([share[a] for a in q]), np.array([light[a] for a in q])
                for t in ([0, 1, 2], [0, 2, 3]):
                    t = t[::-1] if turn else t
                    if np.linalg.norm(np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])) > 1e-9:
                        self.tri(P[t], U[t], part, S[t], L[t])
        for i in (0, n - 1) if shut else ():
            for j in range(1, k - 1):
                t = [0, j + 1, j] if (i == 0) != turn else [0, j, j + 1]
                self.tri(R[i, t], np.full((3, 2), along[i]), part, share[i, t], light[i, t])


def sleeper():
    """the hill over the sleeper and the two boots, zero on the barn's floor under the middle of the hill"""
    import house_hay as hay
    from shapes import DYES, TILES, Pile
    s, w = Skin(), []
    q, o = hay.breath()
    v, u, c = (np.concatenate(x) for x in (q.of['hay'].v, q.of['hay'].u, q.of['hay'].c))
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    n = np.repeat(n[:, 1] / np.linalg.norm(n, axis=1), 3)
    c = np.stack([(.62 + .38 * np.clip(n, 0, 1)) * c[:, 0], np.full(len(v), .5 / 8), np.clip(v[:, 1] / .5, 0, 1), np.ones(len(v))], 1)
    s.v.append(v + [0, o[1], 0]), s.u.append(u), s.c.append(c), w.append(np.tile([TILES.index('hay'), 0.], (len(v), 1)))
    for sg in (-1, 1):
        p = Pile()
        hay.boot(p, up3(sg * .125, .32, .88), .22 * sg, 3 + sg)
        for k, b in p.of.items():
            if not b.v:
                continue
            a, _, dye = k.partition(':')
            v = np.concatenate(b.v)
            s.v.append(v), s.u.append(np.concatenate(b.u))
            s.c.append(np.stack([np.concatenate(b.c)[:, 0] * .85, np.full(len(v), (1.5 if sg < 0 else 2.5) / 8), np.clip((v[:, 1] - .32) / .30, 0, 1), np.ones(len(v))], 1))
            w.append(np.tile([TILES.index(a), DYES.index(dye)], (len(v), 1)))
    return s, np.concatenate(w)


if __name__ == '__main__':
    import hay_look  # noqa: F401  it reads the camp's forest from a file, else this takes a minute
    from kit import Glb, store
    g = Glb()
    mat = g.material('Life')
    import hay_hen
    hay_hen.put(g, 'Hen', mat)
    hay_hen.put(g, 'Hen_Weak', mat, .2)
    from shapes import PLAIN
    for name in ('Sleeper', 'Sleeper_Weak'):
        PLAIN[0] = name.endswith('Weak')
        s, w = sleeper()
        v, u, c = np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c)
        store(g, name, mat, v, u, c, w)
        print(name, len(v) // 3)
    g.save(sys.argv[1] if len(sys.argv) > 1 else OUT)
