"""What stands and hangs in the friendly caves: lamps, water, lime in all its shapes, the garden under the big hole, ivy, glow-worms, and the plain land before both mouths.
Also the pictures that tell every shader how much light the air holds and where the sun finds a way in."""
import hashlib
import inspect
import os
import pickle

import numpy as np
from PIL import Image
from scipy import ndimage

import landkit as kit
from landkit import CELL_NEAR, NEAR, FAR, at, carve, few, nooks, noise, smin, smax, stamp, step, strew, thin_more, unit

G = np.random.default_rng(7)
SLICES = '[remap]\n\nimporter="3d_texture"\ntype="CompressedTexture3D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=false\nslices/horizontal=1\nslices/vertical=%d\n'
trees = []                                                     # (places, tops, wides) that throw shade: near, far


# ------------------------------------------------------------ lamps
LAMPS_AT = [(69.5, 48.5, 1), (58, 38, -1), (47.5, 24.5, 1), (38, 11.5, -1), (16, 9.2, 1), (-9, 10.2, 1), (-30, 6.2, -1), (-40.5, 9.2, 1), (-50, 18.6, -1), (-57.5, 28.6, 1), (-67.5, 36.3, 1), (-80, 37.3, 1), (-91.5, 38.4, -1), (-103, 42.6, 1)]
LAMPS_FAR = [(-60.5, 13.6), (-88.5, 30.2), (-21., -23.), (27.5, -16.)]                 # on the other shores, for their light on the water
SEAT = .46                                                     # how high the stone under a lamp is


def lamps(k):
    """clay lamps on flat stones beside the way: x, y of the flame, z, how strong"""
    from caves_shape import WAY
    out = []
    along = unit(np.gradient(WAY, axis=0))
    for x, z, s in LAMPS_AT:
        i = np.linalg.norm(WAY - [x, z], axis=1).argmin()
        q = WAY[i] + s * 2.75 * np.array([-along[i, 1], along[i, 0]])
        out.append((q[0], k.at(k.floor, q) + SEAT + .22, q[1], 1.5))
    for p in LAMPS_FAR:                                        # the nearest dry spot
        q = np.argwhere((k.floor > .22) & (k.floor < 1.3) & (k.inside > .7))
        q = k.p[q[:, 0], q[:, 1]]
        q = q[np.linalg.norm(q - p, axis=1).argmin()]
        out.append((q[0], k.at(k.floor, q) + SEAT + .22, q[1], 1.5))
    return np.array(out)


# ------------------------------------------------------------ water
def flat(m, lo, cell, y):
    """a level sheet over all True squares of a table, row by row"""
    v, t = [], []
    for j in range(m.shape[0]):
        d = np.diff(np.concatenate([[0], m[j].astype(int), [0]]))
        for a, b in zip(np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]):
            i = len(v)
            x0, x1, z0, z1 = lo[0] + a * cell, lo[0] + b * cell, lo[1] + j * cell, lo[1] + (j + 1) * cell
            v += [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]
            t += [(i, i + 2, i + 1), (i, i + 3, i + 2)]
    return np.array(v, float), np.array(t)


def waters(land, k, shape):
    n = lambda v: np.tile([0, 1., 0], (len(v), 1))
    deep = ndimage.minimum_filter(k.floor, 5) < shape.WATER + .10
    s = 4                                                      # squares of a metre
    for name, w in (('hall', k.pool), ('still', k.still)):
        m = deep & (ndimage.maximum_filter(w, 9) > 0) & (k.inside > -1.2)
        h, l = (m.shape[0] // s) * s, (m.shape[1] // s) * s
        v, t = flat(m[:h, :l].reshape(h // s, s, l // s, s).any((1, 3)), k.lo, k.cell * s, shape.WATER)
        land.shape('water_' + name, v, n(v), t, 'pool', np.tile([1., 0, 0, 1], (len(v), 1)))
    v, t = [], []
    for y in np.unique(k.steps[k.steps > -5]):
        a, b = flat(k.steps == y, k.lo - k.cell / 2, k.cell, y)
        t.append(b + sum(map(len, v)))
        v.append(a)
    v, t = np.concatenate(v), np.concatenate(t)
    land.shape('water_basins', v, n(v), t, 'basin', np.tile([0., 0, 0, 1], (len(v), 1)))


# ------------------------------------------------------------ the light in the air
def light_grid(land, light, cell):
    a = light.air(cell)
    a = np.sqrt(np.clip(a, 0, 1))
    n = a.shape[:3]
    pic = lambda c: (np.clip(np.stack(c, -1), 0, 1) * 255 + .5).astype(np.uint8).transpose(1, 2, 0, 3).reshape(n[1] * n[2], n[0], len(c))
    zero = 0 * a[..., 0] + 1
    for name, c in (('grid_a', [a[..., 0], a[..., 9], zero, zero]), ('grid_b', [a[..., i] for i in range(1, 5)]), ('grid_c', [a[..., i] for i in range(5, 9)])):
        Image.fromarray(pic(c)).save(land.file(name + '.png'))
        open(land.file(name + '.png.import'), 'w').write(SLICES % n[1])
    land.told['grid'] = dict(lo=[float(v) for v in light.args[1]], cell=cell, n=[int(v) for v in n])


def rooms(land, k, zone):
    """which part of the cave each spot lies in (1 to 6, 0: none) and how high its roof is, a point every metre: caves.gd hides what one cannot see from there"""
    p = k.p[::4, ::4]
    z = np.where(k.inside[::4, ::4] > -.6, zone(np.stack([p[..., 0], 0 * p[..., 0], p[..., 1]], -1)) + 1, 0)
    Image.fromarray(np.dstack([z, np.clip((k.roof[::4, ::4] + 3) * 6, 0, 255), 0 * z]).astype(np.uint8)).save(land.file('rooms.png'))
    land.png_import('rooms.png')
    land.told['rooms'] = dict(lo=[float(v) for v in k.lo], cell=float(k.cell * 4))


def sees(vol, k, shape, zone, places, zones, near):
    """from which part of the cave one sees which others, and the land outside (east 6, west 7, up through the holes 8): by many straight lines"""
    from caves_rock import _go
    g = np.random.default_rng(5)
    lo, hi, inv = vol.lo, vol.lo + (vol.n - 1) * vol.cell, 1 / vol.cell
    free = np.argwhere((k.inside > 1.2) & (k.floor > -.9))
    eyes = [[] for _ in range(9)]
    q = k.p[free[:, 0], free[:, 1]]
    f = k.floor[free[:, 0], free[:, 1]]
    e = np.column_stack([q[:, 0], np.maximum(f, 0) + 1.9, q[:, 1]])
    z = zone(e)
    for i in range(6):
        j = np.nonzero(z == i)[0]
        eyes[i] = e[g.choice(j, 70)]
    out = {}
    for i, (m, to) in ((6, (shape.EAST, shape.TO_EAST)), (7, (shape.WEST, shape.TO_WEST))):
        a, b = g.uniform(-.7, .7, 70), g.uniform(3, 45, 70)
        to = unit(to)
        d = np.outer(np.cos(a), to) + np.outer(np.sin(a), [-to[1], to[0]])
        q = m + d * b[:, None]
        eyes[i] = np.column_stack([q[:, 0], at(near, q, NEAR) + 1.9, q[:, 1]])
        q = m + to * 7 + np.outer(g.uniform(-9, 9, 200), [-to[1], to[0]])
        out[i] = np.column_stack([q[:, 0], g.uniform(2, 9, 200), q[:, 1]])
    c = g.integers(0, 3, 70)
    a, b = g.uniform(0, 6.3, 70), g.uniform(4, 14, 70)
    q = np.array([shape.HOLES[i][0] for i in c]) + np.column_stack([np.cos(a), np.sin(a)]) * (np.array([shape.HOLES[i][1] for i in c]) + b)[:, None] * .8
    eyes[8] = np.column_stack([q[:, 0], at(near, q, NEAR) + 1.9, q[:, 1]])
    q = np.concatenate([c_ + g.uniform(-.5, .5, (70, 2)) * a_ for c_, a_, _, _ in shape.HOLES])
    out[8] = np.column_stack([q[:, 0], np.full(len(q), 26.5), q[:, 1]])
    got = []
    for i in range(9):
        row = []
        for j in range(9):
            t = places[zones == j] if j < 6 else out[j]
            t = t[g.choice(len(t), min(len(t), 260), replace=False)]
            hit = 0
            for a in eyes[i]:
                d = t - a
                far = np.linalg.norm(d, axis=1)
                d = d / far[:, None]
                for b in range(len(t)):
                    r = _go(vol.v, lo, hi, inv, a[0], a[1], a[2], d[b, 0], d[b, 1], d[b, 2], 0., far[b] - .5)
                    hit += r < 0 or r >= far[b] - .5
            row.append(hit)
        got.append([j for j in range(9) if row[j] > 2 or i == j])
    return got


HIGH = (23.5, 25.0)                                            # two heights at which one looks whether the sun gets through the holes
GATE = (30., 18.)                                              # how wide and high the pictures of the mouths are


def openings(land, vol, shape):
    """pictures of the ways the sun gets in, as distances to the rock: the holes at two heights, and the two mouths upright"""
    x0, x1, z0, z1 = -34., 26., -38., -2.
    a, b = np.meshgrid(np.linspace(x0, x1, 480), np.linspace(z0, z1, 288))
    c = []
    for i, y in enumerate(HIGH):
        q = np.stack([a, 0 * a + y, b], -1).reshape(-1, 3)
        d = vol.at(q).reshape(a.shape) + .22 * noise(np.stack([a, b], -1), .9, 301 + i, 3)      # leaves hang over the edge
        c.append(d)
    c.append(np.minimum(*c))
    land.picture('holes.png', (np.clip(np.stack(c, -1) / 4 + .5, 0, 1) * 255 + .5).astype(np.uint8))
    land.told['holes'] = dict(at=[x0, z0, x1 - x0, z1 - z0], high=list(HIGH), them=[[float(c_[0]), float(c_[1]), r1, r2, turn] for c_, r1, r2, turn in shape.HOLES])
    out = []
    a, b = np.meshgrid(np.linspace(-GATE[0] / 2, GATE[0] / 2, 240), np.linspace(0, GATE[1], 144))
    for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST)):
        to = unit(to)
        side = np.array([-to[1], to[0]])
        q = m + a[..., None] * side - to * 1.
        d = vol.at(np.stack([q[..., 0], b, q[..., 1]], -1).reshape(-1, 3)).reshape(a.shape)
        out.append(np.where(b > .4, d, np.maximum(d, .2 - np.abs(a) * .02)) + .15 * noise(np.stack([a, b], -1), .8, 311, 2))
    out.append(out[0])
    land.picture('gates.png', (np.clip(np.stack(out, -1) / 4 + .5, 0, 1) * 255 + .5).astype(np.uint8))
    land.told['gates'] = dict(at=[[float(v) for v in (*(m - unit(to)), *unit(to))] for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST))], size=list(GATE))


def kept(name, make, *told):
    """what takes long and seldom changes: kept beside the tools' other caches until this code changes"""
    key = hashlib.md5((inspect.getsource(make) + repr(told)).encode()).hexdigest()[:12]
    f = os.path.join(os.path.expanduser('~/.cache/caves'), '%s_%s.pickle' % (name, key))
    if not os.path.exists(f):
        os.makedirs(os.path.dirname(f), exist_ok=True)
        pickle.dump(make(*told), open(f, 'wb'))
    return pickle.load(open(f, 'rb'))


# ------------------------------------------------------------ where the roof is
def ceiling(vol, xz, y0, far=30.):
    """how high the rock over each place is, and which way it faces there"""
    y = np.asarray(y0, float).copy()
    going = np.ones(len(xz), bool)
    for _ in range(int(far / .2)):
        going &= vol.at(np.column_stack([xz[:, 0], y, xz[:, 1]])) > 0
        if not going.any():
            break
        y[going] += .2
    p = np.column_stack([xz[:, 0], y, xz[:, 1]])
    for _ in range(4):                                         # onto the skin
        p[:, 1] += np.clip(vol.at(p), -.2, .2) * .7
    return p, vol.faces(p, .5), ~going


# ------------------------------------------------------------ lime
def lathe(rings, sides, turn=0.):
    """rings: (how high, how wide)"""
    a = turn + np.arange(sides) / sides * 2 * np.pi
    v = np.concatenate([np.column_stack([np.cos(a) * r, np.full(sides, y), np.sin(a) * r]) for y, r in rings])
    t = []
    for i in range(len(rings) - 1):
        for j in range(sides):
            p, q = i * sides + j, i * sides + (j + 1) % sides
            t += [(p, q, q + sides), (p, q + sides, p + sides)]
    return v, np.array(t)


def outward(v, t, n):
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    k = (w * n[t].mean(1)).sum(1) < 0
    t = t.copy()
    t[k] = t[k][:, ::-1]
    return t


def straws(land, name, seed, many, sides):
    """thin tubes of lime that hang close together, each with a drop's worth of end"""
    g = np.random.default_rng(seed)
    v, n, t = [], [], []
    for i in range(many):
        r, a = .75 * g.random() ** .6, g.random() * 2 * np.pi
        long, wide = g.uniform(.25, 1.5) * (1.15 - r), g.uniform(.016, .026)
        q, u = lathe([(.45, wide * 1.5), (-long * .5, wide), (-long, wide * .8)], sides, a)
        m = unit(q * [1, 0, 1])
        u = outward(q, u, m)
        t.append(u + sum(map(len, v)))
        v.append(q + [np.cos(a) * r, 0, np.sin(a) * r])
        n.append(m)
    v, n, t = map(np.concatenate, (v, n, t))
    c = np.column_stack([np.ones(len(v)), step(.1, -1., v[:, 1]), 0 * v[:, 0], np.ones(len(v))])
    land.shape(name, v, n, t, 'straw', c, kind=True)


def cone(seed, sides):
    """a metre of lime that hangs from the roof: ringed and fluted, blunt at its end"""
    def f(p):
        y = -p[..., 1]
        k = np.clip(y, 0, 1)
        lean = .05 * np.sin(y * 3 + seed)
        r = np.hypot(p[..., 0] - lean, p[..., 2] - .04 * np.cos(y * 4 + seed))
        a = np.arctan2(p[..., 2], p[..., 0])
        want = (.155 * (1 - k) ** .85 + .020) * (1 + .13 * noise(np.stack([y * 0 + seed, y, y * 0], -1), .13, seed, 2)) * (1 + .13 * np.sin(a * 3 + seed + y * 1.4) + .06 * np.sin(a * 7 + seed)) + .10 * step(.10, -.14, y)
        return np.maximum(r - want, np.maximum(y - 1., -y - .3))
    return f


def stump(seed):
    """what has grown up from the ground where it drips: a wide low heap of plates, each smaller than the one below and with a torn edge, like terraces.
    Always at least twice as wide as high, so that nobody can see a figure in it"""
    g = np.random.default_rng(seed)
    plates, y, w, c = [], -.3, 1.30, np.zeros(2)
    for i in range(g.integers(5, 7)):
        h = g.uniform(.07, .15) + (.3 if i == 0 else 0)
        plates.append((c.copy(), w, y, y + h, i))
        y += h * .92
        c = c + g.normal(0, .16, 2)
        w *= g.uniform(.66, .90)

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for c_, w, y0, y1, i in plates:
            q = p[..., [0, 2]] - c_
            r = np.hypot(q[..., 0], q[..., 1]) * np.array([.82, 1., 1.18])[seed % 3] ** np.where(np.abs(q[..., 0]) > 0, 1, 1)
            a = np.arctan2(q[..., 1], q[..., 0])
            round_ = np.stack([np.cos(a) * 1.4, np.sin(a) * 1.4 + i * 3, 0 * a + seed], -1)
            edge = w * (1 + .42 * noise(round_, 1.1, seed, 2) + .05 * np.abs(np.sin(a * 9 + i)))
            k = np.clip((y1 - p[..., 1]) / (y1 - y0), 0, 1)
            side = r - edge + .30 * (y1 - y0) * k ** 2 + .05 * (1 - k)      # its rim hangs over a little
            top = p[..., 1] - y1 + .05 * noise(p, .5, seed + i, 2) - .02
            o = smin(o, smax(side, smax(top, y0 - .05 - p[..., 1], .04), .06), .05)
        return np.maximum(o, -.35 - p[..., 1])
    return f


def drapes(land, vol, k, shape, light, put, zone, zones):
    """sheets of lime that hang like cloth, each grown along the line a drop runs down the slanting roof. They follow the real roof, so they are part of the rock and not of a crowd"""
    from caves_rock import Light
    big = 260.
    grid = kit.table(big, 521)
    ins, wk = k.at(k.inside, grid), k.at(k.walk, grid)
    room = lambda name, w: step(-1, 2, k.at(k.rooms[name], grid)) * w
    want = np.maximum.reduce([room('columns', 1.), room('still', .9), room('bend', .8), room('out', .6), room('porch', .35)]) * step(.3, 1.2, ins) * (1 - room('hall', 1.))
    q = strew(big, 2.7, np.clip(want * step(-.05, .2, noise(grid, 11, 404, 2)), 0, 1), 24, 1.6)
    V, N, T, C, U = [], [], [], [], []
    for i, one in enumerate(q):
        g = np.random.default_rng(700 + i)
        p, n, ok = ceiling(vol, one[None], np.array([max(k.at(k.floor, one), 0) + 2.4]))
        if not ok[0] or n[0, 1] > -.2:
            continue
        way_ = unit(n[0, [0, 2]] + g.normal(0, .15, 2))
        long = g.uniform(2.2, 5.5)
        nx, ny = 20, 3
        x = np.linspace(-.5, .5, nx) * long
        bend = lambda h_: (.05 + .22 * h_) * np.sin(x * g0 + i) + .10 * h_ * np.sin(x * g0 * 2.1 + i * 2)
        g0 = g.uniform(3.6, 5.)
        foot = one + np.outer(x, way_) + np.outer(bend(0.), [-way_[1], way_[0]])
        r, _, ok = ceiling(vol, foot, np.full(nx, p[0, 1] - 2.2).clip(max(k.at(k.floor, one), 0) + 1.5))
        if not ok.all() or np.abs(np.diff(r[:, 1])).max() > .75:
            continue
        tall = g.uniform(.6, 1.9)
        fl = k.at(k.floor, foot)
        room_ = r[:, 1] - np.maximum(fl, 0) - np.where(k.at(k.walk, foot) < 2.8, 3.3, 1.0)
        much = tall * np.sin(np.pi * np.linspace(.03, .97, nx)) ** .6 * (.75 + .35 * noise(np.column_stack([x, 0 * x + i]), 1.3, 5, 2))
        much = np.minimum(much, room_)
        if much.max() < .35 or much.min() < 0:
            continue
        h = np.linspace(0, 1, ny)
        side = np.array([-way_[1], 0, way_[0]])
        v = np.stack([np.column_stack([one[0] + x * way_[0], r[:, 1] + .12 - h_ * (much + .12), one[1] + x * way_[1]]) + np.outer(bend(h_), side) for h_ in h], 1)
        n_ = unit(np.cross(np.gradient(v, axis=0), np.gradient(v, axis=1)))
        j = np.arange(nx * ny).reshape(nx, ny)
        t = np.stack([j[:-1, :-1], j[1:, :-1], j[1:, 1:], j[:-1, 1:]], -1).reshape(-1, 4)
        t = np.concatenate([t[:, [0, 1, 2]], t[:, [0, 2, 3]]])
        v, n_ = v.reshape(-1, 3), n_.reshape(-1, 3)
        hh = np.tile(h, nx)
        u = np.column_stack([np.repeat(x, ny) + i * 3, hh * np.repeat(much, ny)])
        o = sum(map(len, V))
        V += [v + n_ * .025, v - n_ * .025]
        N += [n_, -n_]
        T += [outward(v, t, n_) + o, outward(v, t, -n_) + o + len(v)]
        C += [np.column_stack([hh, hh])] * 2
        U += [u, u]
    V, N, T, C, U = map(np.concatenate, (V, N, T, C, U))
    l = Light(vol, V - [0, .1, 0], N, light.lamps, rays=70, turns=0, ready=light)
    got = np.sqrt(np.clip(l.got, 0, 1))
    z = zone(V[T].mean(1))
    for i, name in enumerate(zones):
        if (z == i).any():
            u, back = np.unique(T[z == i], return_inverse=True)
            put('drape_%s_0' % name, V[u], N[u], back.reshape(-1, 3), 'drape', np.column_stack([got[u, 0], got[u, 9], C[u, 0], 1 + 0 * got[u, 0]]), U[u], l.got[u, 1:9], 0 * got[u, 0])


def boulder(seed):
    flat_ = np.array([[1.15, .75, 1.], [1.4, .9, .95], [.95, .8, 1.25]][seed % 3])
    return lambda p: np.maximum((np.linalg.norm(p / flat_, axis=-1) - 1) * .7 + .34 * noise(p, 1.15, 90 + seed, 3, kind='lump') + .04 * noise(p, .3, 95 + seed, 2), -.5 - p[..., 1])


def lamp_stone():
    """a flat stone and on it a round clay bowl with oil"""
    rock = lambda p: smax(np.hypot(p[..., 0], p[..., 2]) - .40 - .08 * noise(p, .5, 131, 2) + .10 * p[..., 1], np.maximum(p[..., 1] - SEAT + .015 * noise(p, .3, 132, 2), -.3 - p[..., 1]), .05)

    def bowl(p):
        y = p[..., 1] - SEAT
        r = np.hypot(p[..., 0], p[..., 2])
        w = .085 + .070 * np.sqrt(np.clip(y / .10, 0, 1))
        return np.maximum(np.maximum(r - w, y - .105), -np.maximum(np.maximum(w - .03 - r, .045 - y) * -1, -9) * 1.) if False else np.maximum(np.maximum(r - w, y - .105), np.maximum(-y - .02, np.minimum(w - .024 - r, y - .05)))
    return rock, bowl


# ------------------------------------------------------------ pictures of leaves
def sheet_(scans):
    from plants import Sheet, bare_shrub, flowers, grass_tuft, leaf_clump, spruce_bough
    s = Sheet(4, 4)
    s.paste(0, 0, leaf_clump(scans, 'leaves_beech', 1, sat=.55, bright=(.40, .80), tint=(.88, 1., .62), size=.25))
    s.paste(1, 0, leaf_clump(scans, 'leaves_oak-green', 2, many=30, sat=.62, bright=(.36, .74), tint=(.90, 1.02, .66), size=.26))
    s.paste(2, 0, leaf_clump(scans, 'leaves_oak-green', 3, many=44, sat=.30, bright=(.50, .95), tint=(1.0, 1.02, .82), size=.17))      # small and grey, for the dry side
    s.paste(3, 0, leaf_clump(scans, 'leaves_ivy', 4, many=30, sat=.55, bright=(.38, .82), tint=(.88, 1.02, .66), size=.24))
    import leaves
    from plants import _cut
    ivy = _cut(scans, 'leaves_ivy', 0, .004)
    for j, (seed, end) in enumerate(((5, 0), (6, 1))):         # a string of ivy, and its end
        g = np.random.default_rng(seed)
        k, d = 4, 128 * 4
        im = Image.new('RGBA', (d, d))
        for i in range(26 if not end else 17):
            y = (i + .5) / 26 * d
            x = d * (.5 + .05 * np.sin(y / d * 2 * np.pi))
            leaf = leaves.tone(ivy[g.integers(len(ivy))], .55, g.uniform(.42, .92), (.88, 1.02, .66))
            q = 1 if i % 2 else -1
            leaves.lay(im, leaf, (x + q * d * .02, y), -np.pi / 2 + q * g.uniform(.5, 1.25), d * g.uniform(.13, .19) * (1 - .45 * end * i / 17))
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(128, k, 128, k, 4).mean((1, 3))
        hard = q[..., 3] > 90
        o = np.dstack([np.where(hard[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), hard * 255]).astype(np.uint8)
        stem = 64 + np.round(6.4 * np.sin(np.arange(128) / 128 * 2 * np.pi)).astype(int)
        for y in range(128 if not end else 84):
            if o[y, stem[y], 3] == 0:
                o[y, stem[y]] = (66, 56, 38, 255)
        s.paste(j, 1, o)
    fern = [(74, 104, 44), (60, 88, 38), (90, 120, 52), (52, 78, 36)]
    s.cell(2, 1, spruce_bough(fern, (92, 92, 48)))
    s.cell(3, 1, spruce_bough([(96, 124, 54), (78, 106, 46), (110, 136, 62)], (104, 100, 54)))
    lush = [(74, 98, 40), (60, 84, 36), (88, 112, 46), (52, 74, 34), (100, 122, 54), (68, 90, 44)]
    straw = [(158, 138, 84), (140, 120, 72), (172, 152, 96), (122, 108, 64), (120, 118, 62)]
    s.cell(0, 2, grass_tuft(lush, 46, .80, .36))
    s.cell(1, 2, grass_tuft(lush, 40, .96, .24, heads=[(132, 126, 84), (118, 108, 74), (140, 134, 96)]))
    s.cell(2, 2, grass_tuft(straw, 38, .86, .34, heads=[(164, 142, 92), (150, 128, 80)]))
    s.cell(3, 2, flowers([(214, 210, 196), (202, 200, 186)], (72, 92, 44), (62, 86, 40), .62, 9))
    s.cell(0, 3, flowers([(206, 172, 60), (216, 184, 74)], (72, 92, 44), (70, 94, 40), .74, 10))
    s.cell(1, 3, flowers([(112, 92, 150), (128, 104, 162)], (72, 92, 44), (62, 86, 42), .88, 7, 'spike'))
    s.cell(2, 3, bare_shrub((92, 74, 54), many=10))
    s.cell(3, 3, grass_tuft([(64, 86, 38), (50, 72, 34), (78, 100, 44)], 34, .60, .6, wide=2))
    return s, s.done()


def tuft(boxes, wide, tall, low=.45, lean=.22):
    """a tuft of grass: three pictures as the sides of a triangle. From above no two of them cross"""
    from plants import Cards
    k = Cards()
    for i in range(3):
        a = 2 * np.pi * i / 3 + .4
        out = np.array([np.cos(a), 0, np.sin(a)])
        side = np.array([-np.sin(a), 0, np.cos(a)])
        k.add(out * wide * .30 - [0, .04, 0], side * wide * .52, out * lean * tall + [0, tall, 0], boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    return k.got()


def fern(box, seed, many=8, long=.85):
    """fronds that rise and bow over, in a ring"""
    from plants import Cards
    g = np.random.default_rng(seed)
    k = Cards()
    for i in range(many):
        a = 2 * np.pi * (i + g.uniform(-.25, .25)) / many
        d, e = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        l = long * g.uniform(.8, 1.2)
        u0, v0, u1, v1 = box[i % 2]
        half = (v0 + v1) / 2
        p0, p1, p2 = d * .05, d * l * .42 + [0, l * .52, 0], d * l * .95 + [0, l * (.52 + g.uniform(-.12, .06)), 0]
        k.add(p0, e * l * .26, p1 - p0, (u0, half, u1, v1), face=unit(d * .3 + [0, 1, 0]), col=(.35, 0, 0, 1), top=(.8, .5, 1, 1))
        k.add(p1, e * l * .26, p2 - p1, (u0, v0, u1, half), face=(0, 1, 0), col=(.8, .5, 1, 1), top=(1, 1, 1, 1))
    return k.got()


def string(boxes, seed, many, size=.8):
    """ivy that hangs down freely, in pieces one under the other"""
    from plants import Cards
    g = np.random.default_rng(seed)
    k = Cards()
    a = g.random() * 6
    p = np.zeros(3)
    for i in range(many):
        q = p + [g.normal(0, .05), -size * .97, g.normal(0, .05)]
        e = np.array([np.cos(a), 0, np.sin(a)]) * size * .5
        k.hang(p, e, q - p, boxes[1 if i == many - 1 else 0], face=(-np.sin(a), .3, np.cos(a)), col=(1, i / many, 0, 1), top=(1, (i + 1) / many, 0, 1))
        p = q
        a += g.normal(0, .12)
    return k.got()


def grown_tree(a, b):
    from plants import leafy_tree
    t = leafy_tree(*a, **b)
    del t['f']
    return t


# ------------------------------------------------------------ plants and stones
def grow(land, near, k, light, shape, vol, collar, d, dry, say, grey, scans=()):
    from landbuild import sprite
    from plants import fewer_cards
    if grey:
        return
    g = np.random.default_rng(11)
    up = lambda xz: np.column_stack([xz[:, 0], at(near, xz, NEAR), xz[:, 1]])
    inn = lambda xz: np.column_stack([xz[:, 0], k.at(k.floor, xz), xz[:, 1]])
    size = lambda n, a, b: g.uniform(a, b, n)

    def outside(name, p, lods, until, size_, seed, cell, **more):
        """a crowd in three parts: before the east mouth, before the west one, up on the hill"""
        h = p[:, 1] - at(land.open_, p[:, [0, 2]], NEAR)
        part = np.where(h > 7, 2, np.where(p[:, 0] > -10, 0, 1))
        for i, w in enumerate(('_east', '_west', '_top')):
            j = part == i
            if j.any():
                land.crowd(name + w, p[j], lods, [9, *until[1:]] if i == 2 and len(until) > 1 and until[0] > 9 else until, np.broadcast_to(size_, len(p))[j], seed=seed + i * 10, cell=cell, **{a: (np.asarray(b)[j] if np.ndim(b) else b) for a, b in more.items()})

    # -------------------------------------------------------- its shapes
    def lods(name, f, lo, hi, cell, offs, paint, colour, uv=None):
        v, n, t = carve(f, lo, hi, cell, offs[0] * .6)
        c = colour(v, n)
        for j, off in enumerate(offs):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('%s_%d' % (name, j), v2, n2, t2, paint, c2, kind=True)

    for i in range(3):
        f = cone(41 + i * 3, 8)
        lods('cone%d' % i, f, (-.45, -1.08, -.45), (.45, .32, .45), .035, (.008, .03), 'hung', lambda v, n: np.column_stack([np.ones(len(v)), step(0, -1, v[:, 1]), 0 * v[:, 0], np.ones(len(v))]))
        f = stump(51 + i)
        lods('stump%d' % i, f, (-2.2, -.36, -2.2), (2.2, 1.6, 2.2), .05, (.016, .06), 'hung', lambda v, n, f=f: np.column_stack([.35 + .65 * nooks(f, v, n, .4, 4), step(-.2, .3, v[:, 1]), 0 * v[:, 0], np.ones(len(v))]))
        f = boulder(i)
        for paint, name in (('stone', 'boulder'), ('rock', 'outer')):
            lods('%s%d' % (name, i), f, (-2, -.6, -2), (2, 1.7, 2), .08, (.055, .16), paint, lambda v, n, f=f: np.column_stack([.4 + .6 * nooks(f, v, n, .7, 4), step(.35, .85, n[:, 1] + .45 * noise(v, .6, 98, 3)), 0 * v[:, 0], np.ones(len(v))]))
    for i in range(2):
        straws(land, 'straws%d_0' % i, 61 + i, 20, 4)
        straws(land, 'straws%d_1' % i, 61 + i, 9, 3)
    rock, bowl = lamp_stone()
    v, n, t = carve(rock, (-.7, -.32, -.7), (.7, .7, .7), .05, .025)
    land.shape('seat', v, n, t, 'stone', np.column_stack([.6 + 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0], 1 + 0 * v[:, 0]]), kind=True)
    v, n, t = carve(bowl, (-.2, SEAT - .04, -.2), (.2, SEAT + .13, .2), .012, .005)
    land.shape('bowl', v, n, t, 'clay', np.column_stack([1 + 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0], 1 + 0 * v[:, 0]]), kind=True)

    # -------------------------------------------------------- lamps
    seats = light.lamps[:, :3] - [0, SEAT + .22, 0]
    land.crowd('lamps', seats, [['seat', 'bowl']], [90], 1., seed=3, cell=64)
    land.told['flames'] = [[round(float(c), 2) for c in q] for q in light.lamps[:, :3] - [0, .115, 0]]

    # -------------------------------------------------------- lime from the roof
    big = 260.
    grid = kit.table(big, 1041)
    ins, fl, wk = k.at(k.inside, grid), k.at(k.floor, grid), k.at(k.walk, grid)
    hole = np.min([np.linalg.norm(grid - c, axis=-1) - max(a, b) for c, a, b, _ in shape.HOLES], axis=0)
    wet = step(.02, .30, noise(grid, 15, 401, 2))
    dripping = step(-.05, .35, noise(grid, 5.5, 402, 2))
    room = lambda name, w=1.: step(-1, 2, k.at(k.rooms[name], grid)) * w
    want = np.maximum.reduce([room('columns', .9), room('still', .8), room('hall', .34), room('bend', .45), room('out', .30), room('porch', .30)]) * step(.4, 1.6, ins) * step(1.5, 4, hole)
    taken = []

    def hang(name, much, gap, seed, deep, many, limit, sizes, down=-.55):
        q = strew(big, gap, np.clip(much, 0, 1), seed, 1.6)
        p, n, ok = ceiling(vol, q, k.at(k.floor, q) + 2.4)
        s = sizes(len(p))
        free = p[:, 1] - k.at(k.floor, q)
        ok &= (n[:, 1] < down) & (free - s * limit > np.where(k.at(k.walk, q) < 2.6, 3.2, 1.2)) & (free > 3)
        return p[ok] + [0, deep, 0], n[ok], s[ok]
    p, _, s = hang('straws', want * wet * dripping * 1.3, 1.05, 21, .05, 0, 1.5, lambda n: size(n, .7, 1.25))
    j = g.random(len(p)) < .5
    for i in range(2):
        land.crowd('straws%d' % i, p[j == bool(i)], [['straws%d_0' % i], ['straws%d_1' % i]], [9, 26], s[j == bool(i)], seed=22 + i, cell=16)
    say(len(p), 'bunches of straws')
    p, _, s = hang('cones', want * step(.0, .3, noise(grid, 9, 403, 2)) * .9, .85, 23, .06, 0, 1.0, lambda n: .7 + 2.2 * g.random(n) ** 2.6, -.80)
    kind = g.integers(0, 3, len(p))
    for i in range(3):
        j = kind == i
        land.crowd('cone%d' % i, p[j], [['cone%d_0' % i], ['cone%d_1' % i]], [10, 60], s[j], seed=26 + i, cell=16, squash=g.uniform(.8, 1.25, j.sum()))
    say(len(p), 'cones')
    under = p[s > 1.0]
    # -------------------------------------------------------- lime and stones on the ground
    fl_all = lambda q: k.at(k.floor, q)
    calm = step(3.6, 4.6, wk) * step(.6, 1.4, ins) * (fl > -.7)
    q = under[:, [0, 2]]
    q = q[(k.at(k.walk, q) > 4.4) & (fl_all(q) > -.5) & (k.at(k.inside, q) > .6) & (k.at(k.isle, q) < -1) & (k.at(k.steps, q) < -5)]
    more = strew(big, 3.4, calm * step(5, 1.5, ins) * wet * .5 * (k.at(k.isle, grid) < -1) * (k.at(k.steps, grid) < -5), 31, 1.)
    q = np.concatenate([q[::2], more])
    keep = kit._apart(q.copy(), np.full(len(q), 2.7), big, 2.7)
    q = q[keep]
    kind = g.integers(0, 3, len(q))
    s = size(len(q), .45, 1.05)
    for i in range(3):
        j = kind == i
        land.crowd('stump%d' % i, inn(q[j]) - [0, .06, 0], [['stump%d_0' % i], ['stump%d_1' % i]], [12, 70], s[j], seed=33 + i, cell=32)
    say(len(q), 'heaps of lime')
    shore = step(.55, .15, np.abs(fl - .02))
    edge = step(3.2, 1.0, ins) * step(3.2, 4.2, wk)
    q = strew(big, 1.25, np.clip(.75 * edge * step(-.05, .3, noise(grid, 8, 405, 2)) + .16 * shore * (wk > 3) + .05 * calm, 0, 1) * (ins > .3) * (k.at(k.steps, grid) < -5), 32, 1.)
    s = .16 + .62 * g.random(len(q)) ** 2.4
    kind = g.integers(0, 3, len(q))
    for i in range(3):
        j = kind == i
        land.crowd('boulder%d' % i, inn(q[j]) - [0, .05, 0], [['boulder%d_0' % i], ['boulder%d_1' % i]], [8, 50], s[j], seed=36 + i, cell=32)
    say(len(q), 'stones inside')

    # -------------------------------------------------------- the garden under the big hole, and green wherever light falls in
    sheet, pic = kept('sheet', sheet_, scans)
    land.picture('plants.png', pic, True)
    b = lambda i, j: sheet.box(i, j)

    def card(name, got, paint):
        v, n, uv, c, t = got
        land.shape(name, v, n, t, paint, c, uv, kind=True)

    for paint, end in (('grown', ''), ('grass', '_out')):
        card('tuft0' + end, tuft([b(0, 2), b(3, 3)], .62, .42), paint)
        card('tuft1' + end, tuft([b(1, 2), b(0, 2)], .56, .66), paint)
        card('white' + end, tuft([b(3, 2)], .50, .42), paint)
        for i in range(2):
            card('fern%d%s' % (i, end), fern([b(2, 1), b(3, 1)], 81 + i, 8 + i, .80), paint)
    q3 = np.stack([grid[..., 0], fl + .6, grid[..., 1]], -1)
    a = light.sky_at(q3.reshape(-1, 3)).reshape(fl.shape)
    lit = step(.030, .16, a) * (fl > .10) * (ins > .3) * step(2.0, 2.8, wk) * (k.at(k.steps, grid) < -5)
    isle = step(0, 1.5, k.at(k.isle, grid)) * (fl > .16)
    q = strew(big, .46, np.clip(isle * .95 + lit * .40 * step(-.05, .25, noise(grid, 4, 411, 3)), 0, 1), 41, 1.4)
    kind = g.random(len(q))
    for name, lo, hi, s0, s1 in (('tuft0', 0, .62, .6, 1.15), ('tuft1', .62, .86, .6, 1.1), ('white', .86, 1, .7, 1.1)):
        j = (kind >= lo) & (kind < hi)
        land.crowd(name, inn(q[j]), [[name]], [46], size(j.sum(), s0, s1), seed=42, cell=16)
    say(len(q), 'tufts inside')
    fq = strew(big, 1.5, np.clip(isle * .75 * step(-.1, .2, noise(grid, 5, 412, 2)) + step(.015, .08, a) * (fl > .2) * (ins > .3) * step(2.6, 3.4, wk) * .42 * step(.0, .3, noise(grid, 6, 413, 2)) * (k.at(k.steps, grid) < -5), 0, 1), 43, 1.2)
    j = g.random(len(fq)) < .5
    for i in range(2):
        land.crowd('fern%d' % i, inn(fq[j == bool(i)]), [['fern%d' % i]], [60], size((j == bool(i)).sum(), .7, 1.3), seed=44 + i, cell=32)
    say(len(fq), 'ferns inside')

    # -------------------------------------------------------- trees
    pics_, sizes = [], []

    def tree(name, one, paints, part, bigger, offs=.10):
        v, n, c, t = one['v'], one['n'], one['c'], one['t']
        lv, ln, luv, lc, lt = one['leaves']
        land.shape(name + '_0', v, n, t, paints[0], c, one['uv'], kind=True)
        land.shape(name + '_l0', lv, ln, lt, paints[1], lc, luv, kind=True)
        if part:
            t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, one['uv'], c, t, offs, crumbs=True), v, n, c, one['uv'])
            land.shape(name + '_1', v1, n1, t1, paints[0], c1, u1, kind=True)
            fv, fn, fu, fc, ft = fewer_cards(one['leaves'], part, bigger)
            land.shape(name + '_l1', fv, fn, ft, paints[1], fc, fu, kind=True)
        big_ = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        pics_.append(sprite([(v / big_, n, t, np.full(len(v), .02)), (lv / big_, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic))
        sizes.append(big_)
    leafy = lambda *a, **b_: kept('tree', grown_tree, a, b_)
    tree('little', leafy(301, 6.4, 6.4, [b(0, 0), b(1, 0)], .14, 10, 10, 1.25, fork=.30, flat=.45), ('stem', 'leafy'), 0, 1)
    tree('round0', leafy(302, 12.5, 12., [b(0, 0), b(1, 0)], .40, 15, 12, 2.2), ('bark', 'leaves'), .36, 1.62)
    tree('round1', leafy(303, 9., 7.4, [b(1, 0), b(0, 0)], .24, 11, 11, 1.7, fork=.26), ('bark', 'leaves'), .36, 1.62)
    tree('dry0', leafy(304, 6.4, 7.2, [b(2, 0)], .34, 13, 11, 1.4, fork=.24), ('bark', 'leaves'), .36, 1.6)
    land.picture('trees.png', np.concatenate(pics_, 1), True)
    spot = np.array([[shape.ISLE[0] - 1.6, shape.ISLE[1] - 1.4]])
    land.crowd('little', inn(spot) - [0, .1, 0], [['little_0', 'little_l0']], [140], 1., .6, seed=5, cell=64)

    # -------------------------------------------------------- ivy
    for i, many in enumerate((2, 3, 5)):
        for paint, end in (('leafy', ''), ('leaves', '_out')):
            card('string%d%s' % (i, end), string([b(0, 1), b(1, 1)], 91 + i, many), paint)
    feet, sizes_ = [], []
    for (c, r1, r2, turn), much in zip(shape.HOLES, (46, 14, 18)):
        for a_ in (np.arange(much) + g.uniform(-.3, .3, much)) / much * 2 * np.pi:
            if noise(np.array([[np.cos(a_) * 3 + c[0], np.sin(a_) * 3 + c[1]]]), 2.4, 421, 2)[0] < -.12:
                continue
            w = np.array([np.cos(a_), 0, np.sin(a_)])
            p = np.array([c[0], 24.2 + g.uniform(-.8, 1.), c[1]])
            for _ in range(80):
                p = p + w * .2
                if vol.at(p[None])[0] < .12:
                    break
            feet.append(p - w * .16)
    feet = np.array(feet)
    kind = g.choice(3, len(feet), p=[.35, .35, .30])
    for i in range(3):
        j = kind == i
        land.crowd('string%d' % i, feet[j], [['string%d' % i]], [120], size(j.sum(), .85, 1.35), seed=92 + i, cell=64)
    feet = []
    for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST)):      # over the mouths
        side = np.array([-to[1], to[0]])
        for a_ in np.arange(-9, 9.01, .42):
            if noise(np.array([[a_, m[0]]]), 3.2, 431, 2)[0] < .02 - .35 * (m[0] > 0):
                continue
            q = m + side * (a_ + g.uniform(-.2, .2))
            best = None
            for along in np.arange(-3, 4, .25):                # the lip: the lowest rock over the open mouth
                p, n, ok = ceiling(vol, (q + to * along)[None], np.array([shape.FLOOR + 1.6]), 16)
                if ok[0] and p[0, 1] > 4.2:
                    best = p[0]
            if best is not None:
                feet.append(best + [0, .1, 0])
    feet = np.array(feet).reshape(-1, 3)
    kind = g.choice(2, len(feet), p=[.6, .4])
    for i in range(2):
        j = kind == i
        outside('stringout%d' % i, feet[j], [['string%d_out' % i]], [120], size(j.sum(), .7, 1.15), 95 + i, 64)
    say(len(feet), 'strings of ivy over the mouths')

    # -------------------------------------------------------- outside: enough to see how the hill lies in a green and in a dry land
    pn = kit.table(NEAR)
    ring = collar(pn)
    high = near - land.open_
    top_ = step(2, 6, high)
    slope = np.hypot(*np.gradient(near, CELL_NEAR))
    free_ = step(3.2, 6, d) * (ring < -1) + top_ * (ring < 1) * step(1.5, 5, hole_at(pn, shape)) * (high > 2)
    free_ = np.clip(free_, 0, 1)
    g_ = 9.5
    q = strew(NEAR - 24, g_, np.where(top_ > .5, .55, .24 * step(.05, .3, noise(pn, 48, 441, 3))) * free_ * step(5, 11, np.maximum(d, high * 3)) * step(1.35, .9, slope) * step(7, 11, hole_at(pn, shape)), 51, 1.2)
    dq = at(dry, q, NEAR)
    kind = np.where(g.random(len(q)) < dq, 2, g.integers(0, 2, len(q)))
    kind = np.where((kind < 2) & (at(high, q, NEAR) > 12), 1, kind)
    s = size(len(q), .75, 1.15)
    f = up(q) - [0, .15, 0]
    allp, alls, allk = f, s * np.array(sizes[1:])[kind], kind
    for i, name in enumerate(('round0', 'round1', 'dry0')):
        j = kind == i
        outside(name, f[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [22, 70], s[j], 52 + i, 32)
    outside('trees_in', allp, [[], ['sprite']], [70, 9000], alls, 5, 32, yaw=0., sprite=np.column_stack([allk + 1, 0 * allk]), paint='far_trees')
    trees.append((NEAR, q, alls * .92, alls * .8))
    say(len(q), 'trees near')
    pf = kit.table(FAR)
    r = np.abs(pf).max(-1)
    fw = land.woods * (r > NEAR / 2 + 6) * step(1000, 700, np.hypot(pf[..., 0], pf[..., 1]))
    q = strew(FAR, 11.5 + np.clip((np.hypot(pf[..., 0], pf[..., 1]) - 300) / 60, 0, 12), np.clip(fw * .8 + .03 * (r > NEAR / 2 + 6) * (r < 700), 0, 1), 55, 1.)
    dq = at(land.dryf, q, FAR)
    kind = np.where(g.random(len(q)) < dq, 2, g.integers(0, 2, len(q)))
    s = size(len(q), .8, 1.25) * np.array(sizes[1:])[kind]
    land.crowd('far_trees', np.column_stack([q[:, 0], at(land.far_, q, FAR) - .4, q[:, 1]]), [['sprite']], [9000], s, 0., sprite=np.column_stack([kind + 1, 0 * kind]), paint='far_trees', cell=256)
    trees.append((FAR, q, s * .9, s * .8))
    say(len(q), 'trees far')
    card('straw_out', tuft([b(2, 2)], .56, .50), 'grass')
    card('yellow_out', tuft([b(0, 3)], .50, .50), 'grass')
    card('blue_out', tuft([b(1, 3)], .46, .66), 'grass')
    near_way = np.maximum(step(30, 7, d) * (high < 3), step(20, 9, hole_at(pn, shape)) * (high > 3) * .55)
    ok = (ring < 1.2) * step(1.9, 2.8, np.where(high < 3, d, 9)) * step(1.6, 1.1, slope) * (hole_at(pn, shape) > 1.2)
    q = strew(NEAR - 24, .72, np.clip(near_way * ok * (.55 + .45 * step(-.3, .2, noise(pn, 9, 451, 3))), 0, 1), 56, 1.)
    dq, luck = at(dry, q, NEAR), g.random(len(q))
    thirsty = g.random(len(q)) < dq
    names = np.where(thirsty, np.where(luck < .8, 4, 5), np.select([luck < .55, luck < .83, luck < .90, luck < .96], [0, 1, 2, 3], 6))
    for i, name in enumerate(('tuft0_out', 'tuft1_out', 'white_out', 'yellow_out', 'straw_out', None, 'blue_out')):
        j = names == i
        if name and j.any():
            outside(name.replace('_out', ''), up(q[j]), [[name]], [40], size(j.sum(), .7, 1.3), 57 + i, 12)
    say(len(q), 'tufts outside')
    rim_ = step(6, 1, np.abs(ring + 2)) * (d > 3.6)
    q = strew(NEAR - 24, 1.7, np.clip(.62 * rim_ * (high < 9) + .012 * free_ + .10 * step(.7, 1.1, slope) * (ring < 0), 0, 1), 58, .8)
    s = .22 + 1.1 * g.random(len(q)) ** 2.6
    kind = g.integers(0, 3, len(q))
    for i in range(3):
        j = kind == i
        outside('outer%d' % i, up(q[j]) - [0, .08, 0], [['outer%d_0' % i], ['outer%d_1' % i]], [9, 70], s[j], 63 + i, 32)
    say(len(q), 'stones outside')
    fq = strew(NEAR - 24, 2.0, np.clip(.34 * (step(7, 1, np.abs(ring + 2)) + step(12, 4, hole_at(pn, shape))) * (1 - dry) * (d > 3.4) * step(1.6, 1.1, slope) * (ring < 1.5) * (hole_at(pn, shape) > 1.5), 0, 1), 59, .8)
    j = g.random(len(fq)) < .5
    for i in range(2):
        outside('fernout%d' % i, up(fq[j == bool(i)]), [['fern%d_out' % i]], [45], size((j == bool(i)).sum(), .8, 1.5), 66 + i, 32)

    # -------------------------------------------------------- glow-worms under the roof of the still hall, and what falls down from the roof
    q = strew(big, .33, step(.8, 2.5, k.at(k.rooms['still'], grid)) * step(-.15, .35, noise(grid, 4.2, 461, 3)) * .85 * (light_dark(light, grid, fl)), 71, 1.)
    p, n, ok = ceiling(vol, q, k.at(k.floor, q).clip(0) + 2.2)
    p, n = p[ok & (n[:, 1] < -.2)], n[ok & (n[:, 1] < -.2)]
    p = p + n * .05
    r = np.column_stack([p, g.random(len(p))])
    r.astype(np.float32).tofile(land.file('worms.bin'))
    say(len(p), 'glow-worms')
    drops = []
    for x, z in ((-9, -8), (-16, -4), (9, -19), (21, -13), (-1, -27), (-63, 22), (-74, 16), (-79, 24), (-57, 20), (-69, 27.5)):
        p, _, _ = ceiling(vol, np.array([[x, z]], float), np.array([2.2]))
        drops.append([x, z, round(float(g.uniform(3.4, 7.5)), 2), round(float(p[0, 1]), 2)])
    land.told['drops'] = drops


def hole_at(p, shape):
    """metres from the rim of the nearest hole"""
    return np.min([-shape.egg_in(p, c, (a, b), turn) for c, a, b, turn in shape.HOLES], axis=0)


def light_dark(light, grid, fl):
    q = np.stack([grid[..., 0], fl.clip(0) + 5, grid[..., 1]], -1).reshape(-1, 3)
    return step(.05, .01, light.sky_at(q)).reshape(fl.shape)


def shade(near, far, land):
    a, b = near.copy(), far.copy()
    for wide, places, tops, wides in trees:
        stamp(a if wide == NEAR else b, near if wide == NEAR else far, wide, places, tops, wides)
    return a, b
