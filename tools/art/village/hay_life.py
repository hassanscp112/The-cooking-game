"""What moves in the hay barn: the hill of hay over the one who sleeps there with two boots, and one hen.   python hay_life.py [OUT.glb]
The game bends them (game/village/hay/sleeper.gdshader and hen.gdshader). Corners of the hill say in COLOR: r how much light they get,
g which part they are (in eighths), b how much of the movement they share. Those of the hen say it in UV2: x the part * 100 + the light * 100, y the share * 100.
The hens have a mop of feathers on their head like the old crested kinds: nobody sees a face, an eye or a beak."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]
OUT = os.path.join(HERE, '..', '..', '..', 'game', 'village', 'hay', 'life.glb')

BODY, HEAD, LEG_L, LEG_R, WING_L, WING_R, CREST, TAIL = range(8)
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


def hen():
    """looks along +z, stands on zero. About 0.45 m high with its mop"""
    s, g = Skin(), np.random.default_rng(4)
    a = np.linspace(0, 2 * np.pi, 9)[:-1]
    # breast to tail
    rows = [(.178, .262, .002, .002), (.150, .250, .072, .080), (.06, .222, .110, .108), (-.05, .222, .116, .106), (-.14, .258, .088, .084), (-.20, .305, .034, .046), (-.215, .325, .002, .002)]
    R = np.array([[[np.cos(t) * rx, y + np.sin(t) * ry * (1. if np.sin(t) > 0 else 1.08), z] for t in a] for z, y, rx, ry in rows])
    light = .72 + .28 * np.clip((R[..., 1] - .13) / .16, 0, 1)
    s.rings(R, BODY, 0., light)
    # its tail stands up like a hand of cards
    for k, t in enumerate(np.linspace(-1, 1, 5)):
        o = up3(t * .50, 1. - .22 * abs(t), -.62)
        o /= np.linalg.norm(o)
        w = np.cross(o, [t * .35, .35, 1.])
        w /= np.linalg.norm(w)
        b, l = up3(t * .020, .275, -.165), .165 - .03 * abs(t)
        q = [b - w * .014, b + w * .014, b + o * l * .72 + w * .036, b + o * l + w * .008, b + o * l * .70 - w * .034]
        uv = [[0, 0], [.028, 0], [.05, .11], [.03, .16], [-.02, .11]]
        n = np.cross(w, o)
        for sg in (1, -1):
            for t3 in ([0, 1, 2], [0, 2, 4], [4, 2, 3]):
                s.tri(np.array(q)[t3] + n * .002 * sg, np.array(uv)[t3], TAIL, 0., [.62, .62, 1.] if t3[0] == 0 and t3[2] == 2 else .92, n * sg)
    # neck: a collar of long feathers that lies over the breast
    c = np.array([[0, .235, .105], [0, .32, .150], [0, .415, .185]])
    r = np.array([.094, .074, .050])
    b = np.linspace(0, 2 * np.pi, 8)[:-1]
    R = np.array([[c[i] + r[i] * up3(np.cos(t), .15 * np.sin(t) + (-.03 * (k % 2) if i == 0 else 0), np.sin(t)) for k, t in enumerate(b)] for i in range(3)])
    s.rings(R, HEAD, [0., .55, 1.], [.80, .95, .70])
    # the mop: long feathers that fall to all sides, over everything a hen has in front
    m = up3(0, .425, .195)
    b = np.linspace(0, 2 * np.pi, 7)[:-1]
    R = np.array([[m + up3(np.cos(t) * q, y, np.sin(t) * q * 1.1) for t in b] for y, q in ((.074, .012), (.048, .048), (-.030, .052), (-.050, .006))])
    s.rings(R, CREST, 1., [1., .92, .55, .35])
    for k in range(17):
        front = k >= 11
        t = (k + .4 * g.random()) / 11 * 2 * np.pi if not front else np.pi / 2 + (k - 13.5) * .42      # two rows of them where a face would be
        o, w = up3(np.cos(t), 0, np.sin(t)), up3(-np.sin(t), 0, np.cos(t))
        l = .9 + .35 * g.random()
        top = m + o * .012 + [0, .078 + .006 * front, 0]
        mid = m + o * (.066 + .012 * g.random() + .008 * front) * l + [0, .044 - .02 * g.random(), 0]
        tip = m + o * (.082 + .010 * g.random()) * l - [0, (.040 + .030 * g.random()) * l + .008 * front, 0]
        wide = .017 + .007 * g.random()
        u = k * .07
        for sg in (1, -1):
            for q, uv, lt in (((top, mid - w * wide, mid + w * wide), ((u, 0), (u - .01, .05), (u + .01, .05)), (.80, 1., 1.)), ((mid - w * wide, tip, mid + w * wide), ((u - .01, .05), (u, .12), (u + .01, .05)), (1., .72, 1.))):
                s.tri(q, uv, CREST, 1., np.array(lt) * (1. if sg > 0 else .55), (o + [0, .6, 0]) * sg)
    for sg, leg, wing in ((-1, LEG_L, WING_L), (1, LEG_R, WING_R)):
        # feathers down to the foot, three toes
        f = np.linspace(0, 2 * np.pi, 6)[:-1]
        x = sg * .050
        R = np.array([[[x + np.cos(t) * q, y, z + np.sin(t) * q * 1.15] for t in f] for y, q, z in ((.190, .056, -.012), (.110, .030, -.008), (.085, .010, -.002), (.004, .009, .004))])
        s.rings(R, leg, 1., [.62, .70, .80, .75])
        for t in (-.6, 0., .6):
            o = up3(np.sin(t), 0, np.cos(t))
            w = up3(o[2], 0, -o[0]) * .011
            p = up3(x, .012, .012)
            s.tri([p - w, p + w, p + o * .070 - [0, .008, 0]], [[.9, .9], [.91, .9], [.9, .95]], leg, 1., .55, up3(0, 1, 0))
        # a wing lies on its side. Its inner face is only seen when it flaps
        P = np.array([[.098, .285, .085], [.121, .285, .02], [.117, .290, -.07], [.085, .300, -.165], [.112, .215, .060], [.128, .205, -.02], [.118, .215, -.10], [.112, .165, .0], [.108, .175, -.06]]) * [sg, 1, 1]
        for t3 in ([0, 1, 4], [1, 5, 4], [1, 2, 5], [2, 6, 5], [2, 3, 6], [4, 5, 7], [5, 8, 7], [5, 6, 8]):
            q = P[t3]
            U = np.stack([-q[:, 2] + .5, .3 - q[:, 1]], 1)
            s.tri(q, U, wing, 1., .78 + .22 * (q[:, 1] - .16) / .13, up3(sg, .15, 0)), s.tri(q, U, wing, 1., .5, up3(-sg, 0, 0))
    return s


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
    for name, (s, w) in dict(Hen=(hen(), None), Sleeper=sleeper()).items():
        v, u, c = np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c)
        if w is None:                                              # each hen brings a colour of its own, so what a corner knows goes into its second place in the picture
            w, c = np.stack([np.floor(c[:, 1] * 8) * 100 + np.round(np.clip(c[:, 0], 0, .99) * 100), np.round(c[:, 2] * 100)], 1), np.ones_like(c)
        store(g, name, mat, v, u, c, w)
        print(name, len(v) // 3)
    g.save(sys.argv[1] if len(sys.argv) > 1 else OUT)
