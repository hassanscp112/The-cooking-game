"""The big copper pot: a wide straight pot on a ring of stones with a fire in it, and the long ladle one stirs it with, both hands on the shaft.
   python3 tools/art/bigpot.py SCANS_DIR game/bigpot
Metres, Y up. The pot's zero and the stones' zero are on the ground in the middle; the mouth for the wood looks to +Z.
The ladle's zero is the middle of its bowl, its shaft goes up and back along +Z.
Vertex colours as in tripod.py: r shade, g second tile, b third tile, a what the fire sees."""
import math

import numpy as np

import tripod as kit                                 # the same tools: lathe, bent rods, tiles. It reads SCANS_DIR and the folder itself
from sdfkit import Glb, Noise
from tripod import N1, N2, TILE, Part, V, ends, iron, lathe, rod, rods, scans, smooth, unit

N3 = Noise(41)
BASE = .285                                          # the pot's underside, on top of the stones
RIM = .770
# the inside line [radius, height], also `holds` in game/bigpot/part.gd
HOLDS = [[.360, .300], [.425, .318], [.468, .365], [.486, .430], [.506, .600], [.520, .764]]
SHELL = [(0., BASE), (.36, BASE), (.430, .300), (.480, .355), (.498, .430), (.519, .600), (.531, .717)]                 # up into the lip: a gap there showed the soup
LIP = [(.531, .716), (.536, .744), (.552, .752), (.557, .762), (.550, .773), (.532, .774), (.520, .764)]
AROUND = 40


def pot():
    p = Part()

    def out(P, L):
        y = P[..., 1]
        a = np.arctan2(P[..., 2], P[..., 0])
        lick = .10 * np.sin(a * 5 + .7) + .07 * np.sin(a * 11 + 2.) + .22 * (N1(P, 6.) - .5)       # tongues of soot, as high as the flames ever licked
        up = np.exp(-((np.angle(np.exp(1j * (a - math.pi / 2)))) / .75) ** 2) * .17                 # highest over the mouth
        soot = 1.05 * smooth(.52 + up, .34 + up * .6, y + lick * .8)
        stain = .04 + .36 * N1(P * V(1, .5, 1), 4.) ** 1.5 + .12 * smooth(.62, .70, y) * N2(P, 9.)
        shade = .80 + .22 * N2(P, 7.)
        shade = shade * (1 - .30 * smooth(.672, .690, y))                                             # in the shade of the hoop and the rim
        return iron(P, None, shade, np.where(soot > .45, 0, np.clip(stain, 0, .62)), soot, 1.)
    lathe(p, SHELL, AROUND, out, u=2., wob=.0035, flip=True)
    lathe(p, LIP, AROUND, lambda P, L: iron(P, None, .92 + .08 * N2(P, 8.), .08 + .25 * N1(P, 7.), 0., .5), u=2., v0=.4, wob=.0035, flip=True)

    def inn(P, L):
        y = P[..., 1]
        crust = .55 * smooth(.60, .66, y) * smooth(.735, .70, y) * N1(P, 8.) * 1.5                    # where soups have stood
        return iron(P, None, .56 + .40 * smooth(.45, .76, y), np.clip(.05 + .36 * N1(P, 6.) ** 1.5 + .75 * crust, 0, .7), 0., .10 + .10 * smooth(.6, .76, y))
    lathe(p, [(r, y) for r, y in HOLDS[::-1]] + [(0, .300)], AROUND, inn, u=2., v0=.3, wob=.0035, flip=True)
    # the hoop under the rim: dark iron, held by rivets. It has no upright seams: with the hoop they would make crosses
    y0 = .676
    r0 = .5285
    hoop = [(r0 - .006, y0 - .020), (r0 + .0075, y0 - .018), (r0 + .0095, y0 + .018), (r0 - .001, y0 + .021)]
    lathe(p, hoop, AROUND, lambda P, L: iron(P, None, .80 + .2 * N2(P, 9.), 1., 0., .8), u=2., v0=y0, wob=.0035, flip=True, soft=False)
    for k in range(20):
        a = 2 * math.pi * (k + .5) / 20
        if abs(math.sin(a)) < .20:                   # the handles sit there
            continue
        dome(p, a, r0 + .009, y0, .0115, .0075, 1.)
    for sx in (-1, 1):                               # two bows of thick iron to carry it by, four strong people or nobody
        n = 9
        ear = []
        for t in np.linspace(0, 1, n):
            w = math.pi * t
            z = -.105 * math.cos(w) * (1 + .10 * math.sin(w) ** 2)
            ear.append(V(sx * (.522 + .092 * math.sin(w) ** .8), y0 - .004 - .012 * math.sin(w), z))
        rod(p, ear, .0145, 7, shade=.95, rust=1., see=.9, caps=False, start=V(0, 1, 0))
        for z in (-.105, .105):                      # a round foot at each end
            a = math.atan2(z, sx * .52)
            dome(p, a, r0 + .006, y0 - .002, .031, .016, 1., sides=8)
    return p


def dome(p, a, r, y, wide, high, rust, sides=6):
    """a rivet's head on the outside of the pot"""
    out, side = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
    c = out * r + V(0, y, 0)
    rows = [(1., -.004), (.80, high * .75), (0., high)]
    P = np.zeros((3, sides + 1, 3))
    for i, (w, h) in enumerate(rows):
        for k in range(sides + 1):
            t = 2 * math.pi * (k % sides) / sides + .3
            P[i, k] = c + (side * math.cos(t) + V(0, 1, 0) * math.sin(t)) * w * wide + out * h
    U = P[..., [0, 1]] / TILE + a
    n = (P - c) / np.maximum(np.linalg.norm(P - c, axis=-1, keepdims=True), 1e-9)
    p.grid(P, U, iron(P, n, .72 + .30 * smooth(-.6, .6, n[..., 1]), rust, 0, .8), flip=True)


# ------------------------------------------------------------ the ring of stones
MOUTH = math.radians(33)                             # half as wide as the wood needs


def stones():
    p = Part()
    g = np.random.default_rng(12)
    n = 9
    free = 2 * math.pi - 2 * MOUTH
    wide = g.uniform(.86, 1.14, n)
    wide = wide / wide.sum() * free
    a = math.pi / 2 + MOUTH
    for i in range(n):
        mid = a + wide[i] / 2
        a += wide[i]
        out = V(math.cos(mid), 0, math.sin(mid))
        side = V(math.sin(mid), 0, -math.cos(mid))
        r = .500 + g.uniform(-.008, .016)
        half = V(wide[i] * r / 2 * 1.02, BASE / 2 + .035, g.uniform(.096, .116))
        c = out * r + V(0, BASE - half[1], 0)
        stone(p, c, side, out, half, 100 + i)
    for k, (an, rr, s) in enumerate([(2.62, .66, .055), (5.35, .67, .045), (.30, .665, .05), (4.1, .68, .036)]):       # small ones wedged in from outside
        o = V(math.cos(an), 0, math.sin(an))
        stone(p, o * rr * .955 + V(0, s * .45, 0), V(o[2], 0, -o[0]), o, V(s * 1.25, s * .8, s), 200 + k)
    # what the fire has left: a flat heap of ash and burned earth that spills out of the mouth
    T, W, C = [], [], []
    rings, k = [0, .5, 1.], 30

    def spot(i, j):
        t = 2 * math.pi * j / k
        d = V(math.cos(t), 0, math.sin(t))
        far = .41 + .30 * max(0, math.sin(t)) ** 5 + .02 * math.sin(3 * t + 1) + .055 * max(0, math.sin(t)) * (math.sin(11 * t) + .7 * math.sin(17 * t + 1))
        q = d * far * rings[i]
        return q + V(0, [.030, .024, -.012][i], 0)
    for i in range(2):
        for j in range(k):
            q = [spot(i, j), spot(i + 1, j), spot(i + 1, (j + 1) % k), spot(i, (j + 1) % k)]
            w = [i, i + 1, i + 1, i]
            for t in ((0, 2, 1), (0, 3, 2)):
                tri = [q[x] for x in t]
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) < 1e-9:
                    continue
                T.append(tri), W.append([(x[0] / TILE, x[2] / TILE) for x in tri])
                C.append([(.95 - .10 * w[x], [1., .75, .30][w[x]], 0., .25 + .25 * (q[x][2] > .4)) for x in t])
    p.flat(T, W, C)
    return p


def stone(p, c, side, out, half, seed):
    """a field stone: a rounded block, knocked out of shape"""
    g = np.random.default_rng(seed)
    n = 3
    M = np.stack([side, V(0, 1, 0), out])
    kn = g.normal(0, 1, (7, 3))
    kn /= np.linalg.norm(kn, axis=1, keepdims=True)
    cut = g.uniform(.80, .97, 7)

    def put(q):
        ball = unit(q)
        o = ball * .30 * 1.20 + q * .70
        for w, d in zip(kn, cut):                    # split faces
            over = o @ w - d
            if over > 0 and abs(w[1]) < .75:
                o = o - w * over * .8
        o = o * (1 + .05 * (N3((q + seed) * 1.3)[()] - .5) * 2)
        return o * half
    T, W, C = [], [], []
    turn = g.uniform(0, 1, 2)
    for s in range(6):
        up = np.zeros(3)
        up[s // 2] = 1. if s % 2 == 0 else -1.
        if s == 3:
            continue                                 # it stands on that one
        a = V(up[1], up[2], up[0])
        b = np.cross(up, a)
        for i in range(n):
            for j in range(n):
                q = [put(up + a * ((i + x) * 2 / n - 1) + b * ((j + y) * 2 / n - 1)) for x, y in ((0, 0), (1, 0), (1, 1), (0, 1))]
                for t in ((0, 1, 2), (0, 2, 3)):
                    tri = np.array([q[x] for x in t])
                    k = unit(np.cross(tri[1] - tri[0], tri[2] - tri[0]))
                    w = np.abs(k).argmax()
                    uv = tri[:, [2, 1]] if w == 0 else tri[:, [0, 2]] if w == 1 else tri[:, [0, 1]]
                    world = tri @ M + c
                    f = k @ M
                    y = world[:, 1]
                    inner = max(0, -(f @ out))
                    burnt = np.clip(.95 * inner + .35 * smooth(BASE - .06, BASE, y) * (np.linalg.norm(world[:, [0, 2]], axis=1) < .56), 0, 1)
                    moss = np.clip(.62 * smooth(.16, .02, y) * max(0, f @ out) + .25 * smooth(.6, .95, f[1]) * (np.linalg.norm(world[:, [0, 2]], axis=1) > .56), 0, .62) * (burnt < .3)
                    ao = (.62 + .38 * smooth(-.02, .12, y)) * (1 - .35 * smooth(.55, 1., np.abs(tri[:, 0]) / half[0])) * (1 - .35 * inner)
                    T.append(world), W.append(uv / TILE + turn)
                    C.append(np.stack([ao, burnt, moss, np.where(inner > .3, .15, .9) + 0 * y], -1))
    p.flat(T, W, C)


# ------------------------------------------------------------ the ladle
LEAN = math.radians(27)                              # the shaft over level when the bowl stands level: held out in front of you with both hands
LONG = 1.46                                          # from the middle of the bowl to the shaft's end
WAY = V(0, math.sin(LEAN), math.cos(LEAN))
FROM = V(0, .020, .085)


def ladle():
    p = Part()
    prof = [(0, -.074), (.040, -.068), (.072, -.044), (.088, -.010), (.092, .012), (.0895, .019), (.0835, .017), (.080, -.010), (.066, -.038), (.036, -.060), (0, -.066)]

    def col(P, L):
        inside = (np.arange(P.shape[0]) >= 6)[:, None]
        return iron(P, None, np.where(inside, .60, .88), .10 + .22 * N1(P, 9.), 0, .9)
    lathe(p, prof, 18, col, u=.25, flip=True)
    end = FROM + WAY * (LONG - .085)
    neck = [V(0, -.040, .062), V(0, -.022, .083), V(0, .004, .098), FROM + WAY * .050, FROM + WAY * .13, FROM + WAY * .235]
    rod(p, neck, lambda i, an: [.016, .0165, .0150, .0140, .0150, .0205][i] * (1.35 if i < 2 and abs(math.cos(an)) > .5 else 1), 8, rust=.14, see=.9)
    # the shaft: an ash pole, not quite straight, thinner where two hands have held it for years
    ts = [0, .012, .10, .30, .44, .52, .66, .74, .88, .975, 1.]
    rs = [.0165, .0185, .0190, .0188, .0182, .0170, .0180, .0170, .0184, .0190, .0150]
    a, b = FROM + WAY * .205, end
    path = [a + (b - a) * t + V(.006 * math.sin(t * 5.2), 0, 0) for t in ts]
    P, U = rods(path, lambda i, an: rs[i], 8, TILE * .5, around=.125, rough=.05, seed=5)
    U[..., 0] += .31
    y = np.repeat(np.array(ts)[:, None], 9, 1)
    C = iron(P, None, .92 - .22 * smooth(.10, .0, y) + .06 * N2(P, 8.), 0., 0., .9)
    C[..., 2] = 1.
    p.grid(P, U, C)
    for k, o in ((0, -WAY), (-1, WAY)):
        ends(p, P[k], o, (.8, 0, 1, .9))
    for t in (.05,):                                 # the ring that holds the socket together
        q = a + (b - a) * t
        P, U = rods([q - WAY * .011, q - WAY * .0105, q + WAY * .0105, q + WAY * .011], lambda i, an: .0180 if i in (0, 3) else .0225, 8, TILE * .5, around=.125)
        p.grid(P, U, iron(P, None, .9, .2, 0, .9))
    return p


# ------------------------------------------------------------ pictures
def copper(scan, crop, sat, bright, tint, dents):
    """the flat part of a scanned copper pot, without seams, beaten all over with a round hammer"""
    c = scans.grade(scans.read(kit.os.path.join(kit.SCANS, scan), crop, 512), sat, bright, tint)
    s = 512
    m = np.minimum(np.arange(s), s - 1 - np.arange(s)) / (s * .16)
    m = np.clip(m, 0, 1)
    m = (m * m * (3 - 2 * m))
    y, x = m[:, None, None], m[None, :, None]        # no seam: where one copy has its edge another one has its middle
    c = (c * y * x + np.roll(c, s // 2, 0) * (1 - y) * x + np.roll(c, s // 2, 1) * y * (1 - x) + np.roll(c, (s // 2, s // 2), (0, 1)) * (1 - y) * (1 - x))
    c = scans.small(c, 256)
    flat = c.mean((0, 1))
    c = flat + (c - flat) * 1.5
    if dents:
        g = np.random.default_rng(3)
        n = 26                                       # so many across a tile
        y, x = np.mgrid[:256, :256] / 256. * n
        best, dx, dy, tone = np.full((256, 256), 9.), np.zeros((256, 256)), np.zeros((256, 256)), np.zeros((256, 256))
        px, py, pt = g.uniform(-.28, .28, (n, n)), g.uniform(-.28, .28, (n, n)), g.uniform(-1, 1, (n, n))
        for oy in range(-1, 2):
            for ox in range(-1, 2):
                iy, ix = np.floor(y).astype(int) + oy, np.floor(x).astype(int) + ox
                sx = ix + .5 + px[iy % n, ix % n] + .5 * (iy % 2)
                sy = iy + .5 + py[iy % n, ix % n]
                d = np.hypot(x - sx, y - sy)
                near = d < best
                best, dx, dy, tone = np.where(near, d, best), np.where(near, x - sx, dx), np.where(near, y - sy, dy), np.where(near, pt[iy % n, ix % n], tone)
        dish = np.clip(1 - (best / .62) ** 2, 0, 1)                             # round and shallow, and gone at the edge
        light = 1 + (.50 * dy + .22 * dx) * dish + .07 * tone * dish - .05 * (1 - dish)
        c = c * light[..., None]
    return np.clip(c, 0, 1)


if __name__ == '__main__':
    kit.save('copper', copper('copper_pot-stained', (.03, .60, .43, .98), 1.08, 1.16, (1.18, .84, .64), True))
    kit.save('dark', copper('iron_rust-heavy', None, .55, .50, (1.12, .96, .86), False))
    glb = Glb()
    m = {k: glb.material(k) for k in ('copper', 'stone', 'ladle')}
    n = pot().put(glb, 'Pot', m['copper'])
    n += stones().put(glb, 'Stones', m['stone'])
    n += ladle().put(glb, 'Ladle', m['ladle'])
    glb.save(kit.os.path.join(kit.OUT, 'bigpot.glb'))
    print('together', n)
