"""How much of the sky each corner of the village sees, with everything that stands in its way, and how weather has treated it: damp at the foot of a wall, moss where the sun never
comes, bare stone where the plaster fell off.   pip install embreex"""
import numpy as np
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh

import plan as at
from kit import step, unit

REACH = 3.5                                                    # metres: what is further away takes no light


class Sky:
    def __init__(self, tris):
        self.scene = rtcs.EmbreeScene()
        TriangleMesh(self.scene, np.asarray(tris, np.float32).reshape(-1, 3, 3))

    def seen(self, v, n=None, rays=40, seed=1):
        """v: corners of triangles, one after the other. n: which way they look, or None: each triangle as it lies. 0 dark hole, 1 open field"""
        if n is None:
            t = v.reshape(-1, 3, 3)
            n = np.repeat(unit(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])), 3, 0)
            mid = np.repeat(t.mean(1), 3, 0)
        else:
            n, mid = np.broadcast_to(np.asarray(n, float), v.shape), v
        key = np.concatenate([np.round(v * 200), np.round(n * 4)], 1).astype(np.int64)
        _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
        P, N, M = v[first], n[first], mid[first]
        to = M - P
        P = P + to * np.minimum(.03 / np.maximum(np.linalg.norm(to, axis=1), 1e-6), .4)[:, None] + N * .012
        g = np.random.default_rng(seed)
        a = np.where((np.abs(N[:, 1]) < .9)[:, None], [0., 1, 0], [1., 0, 0])
        X = unit(np.cross(a, N))
        Y = np.cross(N, X)
        sum_ = np.zeros(len(P))
        off = g.random((len(P), 2))
        for k in range(rays):
            u, w = (off[:, 0] + k / rays) % 1, (off[:, 1] + k * .618034) % 1
            r = np.sqrt(u * .985)
            d = X * (r * np.cos(6.2832 * w))[:, None] + Y * (r * np.sin(6.2832 * w))[:, None] + N * np.sqrt(1 - r * r)[:, None]
            h = self.scene.run((P).astype(np.float32), (d * REACH).astype(np.float32), query='DISTANCE')
            sum_ += np.clip(h, 0, 1) ** .8
        return (sum_ / rays)[back.reshape(-1)]


def noise(v, k, scale, many=3):
    """soft patches that run round corners"""
    q = np.stack([v[:, 0] + .83 * v[:, 1], v[:, 2] - .71 * v[:, 1]], 1)
    return at.N1.fbm(at.lift(q, k), scale, many)


def weather(stuff, v, n, c, lawn=True):
    """the corner colours: shade, the second tile, the third. v, n: corners and which way their face looks"""
    stuff, _, dye = stuff.partition(':')
    if dye:                                                      # what is painted, dyed or grown has a colour of its own
        return c
    up = v[:, 1] - at.height(v[:, [0, 2]], feet=False)
    if stuff == 'plaster':
        a = noise(v, 11., .55)
        c[:, 1] = step(.60, .70, a + .16 * step(.9, .2, up)) * .95       # here it fell off
        c[:, 2] = np.clip(step(.75, .05, up + .9 * (noise(v, 12., 1.3) - .5)) * .95, 0, 1) * (1 - .6 * c[:, 1])
        c[:, 0] *= .72 + .28 * step(-.05, .75, up + .5 * (noise(v, 13., .8) - .5))
    elif stuff == 'straw':
        a = noise(v, 21., .42) + .10 * step(.2, -.6, n[:, 2]) - .05
        c[:, 2] = step(.56, .70, a) * .95 * step(-.1, .35, n[:, 1])
        c[:, 0] *= .84 + .26 * noise(v, 22., .9)
    elif stuff in ('field', 'stone', 'cobble'):
        a = noise(v, 31., .9)
        trod = (n[:, 1] > .6) & (up < .6)                              # where feet go moss only keeps to a few places
        a = a - .34 * ((n[:, 1] > .6) & (up > .5) & (up < 1.7))           # sills, ledges and boards one leans on: hands and brooms keep them clean
        c[:, 2] = np.maximum(c[:, 2] * (stuff == 'cobble'), np.where(trod, step(.60, .80, a) * .72, np.clip(step(.44, .72, a + .24 * step(.5, .0, up) + .14 * (n[:, 1] > .6)) * .9, 0, 1)))
    elif stuff in ('wood', 'beam', 'pale', 'bark'):
        c[:, 2] = np.clip(step(.42, .02, up + .5 * (noise(v, 41., 1.6) - .5)) * .8, 0, 1) * np.where(n[:, 1] > .6, .35, 1.)
    return c
