"""The shawarma tower: a clay hearth like a bottle with an open front, on a foot of field stones; and what turns before it, a slab of a trunk with an
iron bar that stands on it.
   python3 tools/art/tower.py game/tower
Metres, Y up. Zero is on the ground, you stand at +Z. The coals (kebab/coals.gd, standing on edge) lean in the niche behind the meat. They are held by
the clay alone: no grate and no rails, so that nothing crosses the bar.
Vertex colours as in game/look/scan.gdshader: r shade, g soot (burned), b moss, a what the camp fire sees."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spit  # noqa: E402
from sdfkit import Glb, Noise, mesh, normals_of, occlusion, smax, smin  # noqa: E402
from solids import *  # noqa: E402

spit.IN = (-9., -9.)                 # these stones have no fire between them
AXIS = -.03                          # the bar stands here (z); the same numbers are in game/tower/tower.gd
SLAB = (.470, .540, .195)            # the turning slab: from, to, how wide
MIDDLE = .968                        # half way up the meat
TIP = 1.475
LEDGE = .335                         # where the pan stands
NICHE = (.222, 1.268, -.345)         # half as wide, where its arch begins, its back wall
N1 = Noise(5)


def wide(y):
    """the bottle: half as wide and half as deep at this height, cm"""
    k = smooth(112., 166., y)
    lip = smooth(176., 184., y) * 1.6
    return 31. - 21.6 * k + lip, 18.5 - 9.1 * k + lip


def clay(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    w, d = wide(y)
    lump = (N1(p, .11) - .5) * 2.4 + (N1(p, .30) - .5) * .8
    q = (np.abs(x / w) ** 2.7 + np.abs((z + 31.5) / d) ** 2.7) ** (1 / 2.7)
    body = smax((q - 1) * np.minimum(w, d) * .93, np.maximum(40. - y, y - 186.), 2.2)
    cheeks = smax((np.sqrt(((np.abs(x) - 26.2) / 5.4) ** 2 + ((z + 16.) / 10.) ** 2) - 1) * 5., np.maximum(42. - y, y - 128.), 6.)      # they bend round the meat
    body = smin(body, cheeks, 5.)
    hearth = smax(smax(np.abs(x) - 30.5, np.abs(z + 14.) - 32., 5.), np.maximum(28. - y, y - 46.5), 1.6)
    ledge = smax(smax(np.abs(x) - 36.5, np.abs(z - 15.) - 23.5, 3.5), np.maximum(26. - y, y - 33.5), 1.4)
    f = smin(smin(body, hearth, 2.5), ledge, 1.6) + lump * smooth(26, 40, y) * .75
    nw, ny, nz = NICHE[0] * 100, NICHE[1] * 100, NICHE[2] * 100
    for z0 in (-9., -29.):                                                     # two knobs the long knife lies on
        k = (np.sqrt(((x - 33.5) / 4.) ** 2 + ((y - 85.9) / 1.9) ** 2 + ((z - z0) / 2.1) ** 2) - 1) * 1.9
        f = smin(f, k, .8)
    arch = np.maximum(np.hypot(x, np.maximum(y - ny, 0)) - nw, 0 * x - 99)
    hole = smax(smax(arch, 47.2 - y, 1.), nz - z, 3.)
    pipe = np.maximum(np.hypot(x, z + 31.5) - 5.6, 130. - y)
    return smax(smax(f, -hole, 1.8), -pipe, 1.2)


def hearth(glb, mat):
    p = Part()
    v, t = mesh(clay, (-42, 24, -56), (42, 190, 44), 1.6, 2300)
    n = normals_of(clay, v, .4)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (fn * n[t[:, 0]]).sum() < 0:
        t = t[:, ::-1]
        fn = -fn
    q = v[t] / 100.
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    k = np.abs(fn).argmax(1)
    uv = np.stack([np.where(k[:, None] == 0, q[..., 2], q[..., 0]), np.where(k[:, None] == 1, q[..., 2], q[..., 1])], -1) / TILE * 1.7
    occ = occlusion(clay, v, n, 9., .8)[t]
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    inside = smooth(.03, -.01, np.maximum(np.hypot(x, np.maximum(y - NICHE[1], 0)) - NICHE[0], .46 - y)) * smooth(-.10, -.20, z)
    over = smooth(1.36, 1.50, y) * smooth(.20, .05, np.abs(x)) * smooth(-.34, -.22, z) * smooth(1.80, 1.62, y)      # smoke has licked up over the arch
    top = smooth(1.72, 1.84, y)
    soot = np.clip(np.maximum(np.maximum(inside * .95, over * .8), top * .9), 0, 1)
    moss = smooth(.50, .28, y) * smooth(-.10, -.45, z) * .6
    shade = (.50 + .50 * occ) * (.86 + .14 * smooth(.3, .8, y)) * (1 - .55 * inside) * (1 - .35 * over)
    p.flat(q, uv, np.stack([shade, soot, moss, .75 - .4 * inside], -1))
    g = np.random.default_rng(21)
    for i, y in enumerate((.075, .205)):
        s = .05 * (i % 2)
        h = (.075, .068)
        spit.course(p, (-.36 + s, .315), (.36 - s, .315), y, h, .20, g)
        spit.course(p, (-.32 + s, -.43), (.32 - s, -.43), y, h, .20, g)
        for e in (-1, 1):
            spit.course(p, (e * .315, -.40 + s), (e * .315, .27 - s), y, h, .19, g)
    for e in (-1, 1):
        spit.course(p, (e * .262, -.42), (e * .262, .12), .330, (.066, .060), .19, g)
    spit.course(p, (-.24, -.418), (.24, -.418), .335, (.066, .060), .19, g)
    p.put(glb, 'Tower', mat)


def turning(glb, mat):
    """in the space of the meat: Z is the bar and goes up, zero is half way up the meat"""
    p = Part()
    lo, hi, R = SLAB[0] - MIDDLE, SLAB[1] - MIDDLE, SLAB[2]
    g = np.random.default_rng(14)
    k = 22
    an = np.arange(k) * 2 * math.pi / k
    w = 1 + .020 * np.sin(2 * an + .4) + .014 * np.sin(5 * an) + g.uniform(-.008, .008, k)
    ring = lambda z, r: np.array([[math.cos(an[j % k]) * r * w[j % k], math.sin(an[j % k]) * r * w[j % k], z] for j in range(k + 1)])
    B = np.stack([ring(lo, R - .010), ring(lo + .012, R), ring(hi - .012, R), ring(hi, R - .012)])
    U = np.stack(np.broadcast_arrays(np.arange(k + 1) / k * .65, np.array([0, .012, hi - lo - .012, hi - lo])[:, None] / TILE * 1.2), -1)
    p.grid(B, U, np.ones(B.shape[:2] + (4,)) * [.95, 0, 1., .7], soft=False)
    e = ring(hi, R - .012)
    T = np.array([[[0, 0, hi], e[j], e[j + 1]] for j in range(k)])
    p.flat(T, .5 + T[..., :2] / R * .455, np.ones((k, 3, 4)) * [.95, 1., 0, 1.])
    q = Part()                                                                # the iron dish the meat stands on, and the bar
    prof = np.array([(.0001, .006), (.128, .006), (.150, .016), (.154, .015), (.148, .004), (.130, -.004)])
    lathe(q, prof, 20, lambda P, L: np.ones(P.shape[:2] + (4,)) * [1.25, 0, 0, .8], u=2.4, soft=False, flip=True, wob=.008)
    M = np.array([[1., 0, 0], [0, 0, -1.], [0, 1., 0]])                       # Y up becomes Z up
    p.join(q, M, (0, 0, hi))
    r = .017
    prof = [(hi - .02, r), (TIP - MIDDLE - .060, r), (TIP - MIDDLE - .020, .012), (TIP - MIDDLE, .003)]
    P = np.array([[[math.cos(2 * math.pi * j / 8) * a, math.sin(2 * math.pi * j / 8) * a, z] for j in range(9)] for z, a in prof])
    U = np.stack(np.broadcast_arrays(np.arange(9) / 8 * .10, P[:, :1, 2] / TILE), -1)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.9, 0, 0, .6], soft=False)
    c = P[-1]
    p.flat([[[0, 0, TIP - MIDDLE + .002], c[j], c[j + 1]] for j in range(8)], np.zeros((8, 3, 2)) + .2, np.ones((8, 3, 4)) * [.9, 0, 0, .6])
    p.put(glb, 'Tower_Turning', mat)


if __name__ == '__main__':
    glb = Glb()
    m = glb.material('Tower')
    hearth(glb, m)
    turning(glb, m)
    glb.save(os.path.join(sys.argv[1], 'tower.glb'))
