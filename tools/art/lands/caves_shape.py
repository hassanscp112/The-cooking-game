"""The shape of the friendly caves: a pale limestone hill between a green land (east) and a dry one (west), and a way through it that a cart can take.
East mouth and porch, a bent passage, a great hall with a clear pool under three holes in its roof, a passage between columns, a still low hall, the west mouth.
All places in metres, x to the east, z away from the midday sun."""
import numpy as np
from scipy import ndimage

from caves_rock import Plan, Volume
from landkit import NEAR, curve, line_far, noise, smax, smin, step, table

WATER = 0.
EAST, WEST = np.array([84., 61.]), np.array([-113., 45.])      # the two mouths
TO_EAST, TO_WEST = np.array([.74, .67]), np.array([-.98, .20])
HALL = np.array([0., -12.])                                   # the great hall
STILL = np.array([-70., 26.])                                 # the still one
HOLE = np.array([-4., -20.])                                  # the big hole over the pool
HOLES = [(HOLE, 7.8, 5.6, .5), (np.array([-25., -13.]), 2.9, 2.3, 1.2), (np.array([18., -24.]), 3.3, 2.5, -.4)]      # where, how wide each way, turned
ISLE = np.array([4., -9.5])                                   # the garden the light falls on
WAY = curve([(226, 196), (188, 158), (150, 128), (118, 98), (96, 76), (84, 62), (70, 49), (56, 37), (47, 24), (40, 14), (28, 8.5), (14, 9.5), (0, 11), (-13, 9.6), (-25, 6), (-36, 7), (-46, 14), (-54, 24),
             (-62, 34), (-74, 37.5), (-86, 37), (-98, 41), (-113, 45), (-134, 50), (-166, 62), (-200, 66), (-240, 58)], 1.)
FLOOR = 1.15


def egg_in(p, c, r, turn=0.):
    c_, s = np.cos(turn), np.sin(turn)
    d = p - np.asarray(c, float)
    a, b = d[..., 0] * c_ + d[..., 1] * s, -d[..., 0] * s + d[..., 1] * c_
    q = np.hypot(a / r[0], b / r[1]) + 1e-6
    return (1 - q) * np.where(q < .01, min(r), np.hypot(a, b) / q)


# ------------------------------------------------------------ the hill
def hill(p, land):
    """how high the hill stands at places (.., 2) over `land`, the open land's height there"""
    d = p - np.array([-10., 6.])
    q = np.sqrt((d[..., 0] / 116) ** 2 + (d[..., 1] / 86) ** 2)
    inside = (1 - q) * 86 + 9 * noise(p, 58, 11, 3) + 2.6 * noise(p, 17, 12, 2)
    # at a mouth the hill ends in a cliff across the way, which gets lower to both sides and is lost in the slope
    sheer = np.zeros(q.shape)
    top = 41. + 9 * noise(p, 60, 13, 3) + 4 * step(-10, -50, p[..., 1])
    for m, out, tall in ((EAST, TO_EAST, 21.), (WEST, TO_WEST, 17.)):
        r = p - m
        along, across = r @ out, r @ np.array([-out[1], out[0]])
        side = np.abs(across + 5 * noise(p, 30, 15, 2))
        near = np.exp(-(across / 31) ** 4) * step(-52, -18, along)
        front = -along + 4.2 * noise(p, 21, 14, 3) + 1.2 * noise(p, 5, 15, 2) + .012 * np.maximum(side - 8, 0) ** 2
        inside = inside * (1 - near) + front * near
        sheer = np.maximum(sheer, near * step(30, 12, side))
        crown = tall * (1.0 - .62 * step(9, 30, side)) + 4.5 * noise(p, 15, 16, 3) + 1.8 * noise(p, 5, 17, 2)
        top = top - (top - crown) * np.exp(-(np.maximum(along + 6, 0) / 20) ** 2) * step(-58, -8, along) * np.exp(-(across / 40) ** 4)
    k = 34 - 31.2 * sheer
    high = np.where(inside > 0, top * (1 - np.exp(-np.maximum(inside, 0) / k)), 0)
    high = np.maximum(high, 0)
    high = high + step(4, 16, high) * (3.0 * (noise(p, 24, 18, 4, .55, kind='crest') - .45) + 1.2 * noise(p, 8, 19, 2)) * (1 - .6 * sheer)
    # hollows on top, where the roof has come down
    for (c, a, b, turn), low, wide in zip(HOLES, (26.2, 25.4, 25.4), (15., 8., 8.)):
        r = np.hypot(*(p - c).T).T
        high = high - np.maximum(high - low, 0) * np.exp(-(r / wide) ** 4)
        high = high - 2.6 * np.exp(-(r / (a * 1.25)) ** 4)
    return land + high


# ------------------------------------------------------------ the cave from above
def plan():
    k = Plan((-132, -58), (106, 86))
    p = k.p
    walk, s, side = line_far(p, WAY)
    k.walk, k.s, k.side = walk, s, side
    line = lambda a, b: WAY[(np.abs(np.linalg.norm(WAY - np.asarray(a, float), axis=1)).argmin()):(np.abs(np.linalg.norm(WAY - np.asarray(b, float), axis=1)).argmin()) + 1]
    out = lambda m, to, far: m + to * far
    porch = k.egg((66, 45), (16, 11.5), .73, 1.4, 21)
    mouth = k.pipe(np.array([(66., 46.), EAST - TO_EAST * 4, EAST + TO_EAST * 9]), (9.5, 8.0, 9.4, 12.5), 2.6, 22, 7.)
    k.room('porch', np.maximum(porch, mouth), 10.8, 9., 2.2)
    k.room('bend', k.pipe(line((62, 42), (34, 11)), (6., 4.6, 4.4, 5.6, 4.7, 6.), 1.0, 23, 7.), 7.2, 4.6, 2.4)
    k.room('nook', k.egg((52, 21), (6.5, 5.), .3, .9, 24, 6.), 5.4, 4., 2.2)      # a pocket in the bend
    hall = np.maximum(np.maximum(k.egg(HALL, (37, 25), .04, 3.2, 25), k.egg((-21, 1), (17, 12.5), -.2, 1.6, 26)), k.egg((25, 2), (15, 11.5), .3, 1.6, 27))
    k.room('hall', hall, 21.4, 19., 1.85)
    k.room('columns', k.pipe(line((-28, 5), (-60, 32)), (6.5, 6.4, 7.2, 7.0, 6.), 1.2, 28, 8.), 8.6, 6.2, 2.4)
    k.room('still', k.egg(STILL, (23, 16.5), .12, 1.8, 29), 10.6, 13., 2.)
    k.room('out', np.maximum(k.pipe(line((-80, 37), (-108, 44)), (6., 5., 5.2, 6.4), 1.0, 30, 7.), k.pipe(np.array([WEST - TO_WEST * 8, WEST, WEST + TO_WEST * 9]), (6., 7.6, 11.), 2.2, 31, 6.)), 8.4, 6.2, 2.2)
    low = step(14, 11, k.roof)                                 # the smaller rooms: no arch as if drawn with a compass
    k.roof = np.where(k.roof > 0, np.maximum(k.roof * (1 + low * (.34 * noise(p, 7.5, 37, 3) + .10 * noise(p, 2.6, 38, 2))), np.minimum(k.roof, np.where(walk < 3, 5.2, 0))), k.roof)
    uneven = noise(p, 19, 36, 3)
    k.roof = k.roof - np.maximum(k.roof - 9, 0) * .42 * step(-.25, .45, uneven) * step(.8, 1.5, np.min([np.linalg.norm(p - c, axis=-1) / (a + 3) for c, a, b, _ in HOLES], axis=0))
    # ---------------------------------------------------- the floor
    f = FLOOR + .22 * noise(p, 9, 32, 3) * step(1.6, 4, walk) + .05 * noise(p, 2.2, 33, 2)
    wall = np.maximum(4.2 - k.inside, 0)                       # it rises towards the walls, where stones and old runs of lime lie
    f = f + (.075 * wall ** 2 * (1 + .6 * noise(p, 7, 34, 2))) * step(1.8, 4.6, walk)
    pool = np.maximum(k.egg((1, -17), (30, 15.5), .03, 2.4, 41, 11.), k.egg((-17, -8), (13, 9.), .5, 1.2, 42, 8.))
    pool = np.minimum(pool, (walk - 4.4) * .9)
    k.pool = pool
    bank = -pool * .34 + .10 * noise(p, 3.1, 43, 2)
    f = smin(f, smax(bank, -.9 - .16 * np.maximum(pool, 0) + .35 * noise(p, 9, 44, 2), .9), .5)
    d = np.hypot(*(p - ISLE).T).T * (1 + .16 * noise(p, 6, 45, 2))
    f = smax(f, 1.55 * (1 - (d / 7.4) ** 2) + .16 * noise(p, 1.9, 46, 2), .5)
    k.isle = 7.4 - d
    still = np.minimum(k.egg((-68, 21), (22, 12.5), .10, 1.2, 47, 9.), np.where(side > 0, walk - 3.2, -walk - 3.2) * .9)
    k.still = still
    f = smin(f, smax(-still * .38 + .05 * noise(p, 2.6, 48, 2), -1.5 - .10 * np.maximum(still, 0), .9), .35)
    f, k.steps = gours(k, f)
    k.floor = f
    return k


# ------------------------------------------------------------ pools behind rims of lime, one below the other
GOURS = [dict(top=np.array([39.5, -25.]), to=np.array([-.88, .47]), high=4.7, many=7, wide=2.35, seed=61, spread=1.05)]


def gour_at(p, f, inside):
    """at places p, with the floor f there: how high the stairs are, how much they are there (0 to 1), how high their water stands (-9: none), and the floor of the rough rock below them"""
    high, on_, levels, bed = f.copy(), np.zeros(f.shape), np.full(f.shape, -9.), f.copy()
    for g in GOURS:
        d = p - g['top']
        r = np.hypot(d[..., 0], d[..., 1])
        a = np.abs(np.arctan2(d @ np.array([-g['to'][1], g['to'][0]]), d @ g['to']))
        side = a * np.maximum(r, 1.) + .5 * noise(p, 3., g['seed'] + 2, 2)
        most = g['spread'] * np.maximum(r, 1.)
        q = np.maximum((r + 1.15 * noise(p, 3.4, g['seed'], 2) + .95 * np.abs(np.sin(a * 6.5 + 2.4 * noise(p, 7, g['seed'] + 1, 2))) * step(1, 5, r)) / g['wide'], 0)
        i = np.clip(np.floor(q), 0, g['many'] - 1)
        u = np.clip(q - i, 0, 1.4)                             # 0 at the upper edge of a basin, 1 at its rim
        fall = (g['high'] - WATER - .05) / g['many']
        top = g['high'] - fall * i
        low = top - .36 * np.sin(np.pi * np.clip(u * 1.12, 0, 1)) ** .7 * step(0, .2, u) + .11 * np.exp(-((u - .92) / .055) ** 2) + .02 * noise(p, .8, g['seed'] + 3, 2)
        low = low - fall * step(.955, 1.02, u) * .55 + (fall * .45) * step(.05, 0., u) * (i > 0)
        edge = step(most - .9, most - .1, side)                # and at its sides a rim too
        low = low + (.16 + np.maximum(top - low, 0)) * edge
        on = step(most + 1.1, most, side) * step(g['many'] + .25, g['many'] + .02, q)
        high = high * (1 - on) + low * on
        bed = bed * (1 - on) + (low - .38) * on
        levels = np.where((side < most - .3) & (q < g['many']) & (u < .95) & (inside > -.9), top - .025, levels)
        on_ = np.maximum(on_, on)
    return high, on_, levels, bed


def gours(k, f):
    """stairs of small basins that spread like a fan below the spot where water comes out of the wall"""
    high, on, levels, k.bed = gour_at(k.p, f, k.inside)
    k.under = f
    return np.where(on > .5, high, f), levels


def basins(k, cell=.15):
    """the same stairs as a fine skin of their own, for the rock's cells are too big for their thin rims. Gives its corners and triangles, and the water's"""
    out = []
    for g in GOURS:
        w = g['many'] * g['wide'] + 2.5
        x, z = [np.arange(c - w, c + w, cell) for c in g['top']]
        p = np.stack(np.meshgrid(x, z, indexing='ij'), -1)
        f, inside = k.at(k.under, p), k.at(k.inside, p)
        high, on, levels, _ = gour_at(p, f, inside)
        y = np.where(on < .999, f - .42 * (1 - on) + (high - f) * on, high)
        m, n = p.shape[:2]
        a = (np.arange(m - 1)[:, None] * n + np.arange(n - 1)).ravel()
        quads = np.column_stack([a, a + 1, a + n + 1, a, a + n + 1, a + n]).reshape(-1, 2, 3)
        here = lambda what: quads[what.ravel()[np.stack([a, a + 1, a + n, a + n + 1])].all(0)].reshape(-1, 3)
        v = np.column_stack([p[..., 0].ravel(), y.ravel(), p[..., 1].ravel()])
        sheets = []
        for l in np.unique(levels[levels > -5]):
            t = here(levels == l)
            u, back = np.unique(t, return_inverse=True)
            sheets.append((np.column_stack([v[u, 0], np.full(len(u), l), v[u, 2]]), back.reshape(-1, 3), np.clip(l - v[u, 1], 0, 1)))
        out.append((v, here((on > .02) & (inside > -1.2)), sheets))
    return out


PLAIN = [(np.array([-6.3, 5.8, -35.]), 3.4)]                    # where ledge and hollow made a dark mark like a cross on the wall: kept smooth
COLUMNS = [                                                   # x, z, how thick in the middle, at its foot, at the roof. Under .85 in the middle they break in two, and the lower half is a pale cone with a point: never
    (-35.2, -5.6, 1.4, 3.0, 3.6), (-32.0, -2.4, .95, 1.6, 2.2), (24.5, -6.5, 1.15, 2.6, 3.2), (27.9, -4.4, .95, 1.5, 2.0), (14, 17.6, 1.2, 2.4, 3.0),
    (-34.5, 14.5, .95, 1.9, 2.2), (-37.5, 1.2, 1.05, 2.1, 2.5), (-42., 20.6, 1.25, 2.4, 2.6), (-45.2, 18.4, .90, 1.3, 1.6), (-47., 7.4, .95, 1.7, 2.2), (-52.2, 14.8, .9, 1.5, 1.9), (-50.8, 32.2, 1.1, 2.3, 2.4), (-59., 23.8, .95, 1.6, 2.0),
    (-86.5, 25.5, 1.1, 2.4, 2.8), (-82.9, 28.8, .95, 1.4, 1.8), (-60, 14.5, 1.0, 2.0, 2.4),
    (57.5, 50.5, 1.2, 2.6, 2.8), (43.5, 27.5, .95, 1.6, 1.9)]


def build(high, cell=.42):
    """high: how high the hill stands (a function of places), Returns plan and volume"""
    k = plan()
    vol = Volume((-128, -5, -50), (102, 41, 80), cell)
    ax, ay, az = vol.ax
    x, z = np.meshgrid(ax, az, indexing='ij')
    xz = np.stack([x, z], -1)
    get = lambda t: k.at(t, xz)
    fl, w = get(k.bed), get(k.inside)
    roof = fl * 0 + FLOOR + get(k.roof)
    h = high(xz)
    grad = lambda t, most: np.sqrt(1 + np.minimum(sum(g ** 2 for g in np.gradient(t, cell)), most ** 2))
    gf, gr, gh = grad(fl, 2.), grad(roof, 5.), grad(h, 6.)
    away = np.minimum(np.linalg.norm(xz - EAST, axis=-1), np.linalg.norm(xz - WEST, axis=-1))
    y = ay[None, :, None]
    rock = (y - h[:, None]) / gh[:, None]                      # below 0 in the hill
    air = np.minimum((y - fl[:, None]) / gf[:, None], np.minimum((roof[:, None] - y) / gr[:, None], w[:, None] * .95 + .5))      # over 0 in the cave
    for c, a, b, turn in HOLES:                                # chimneys that widen towards the top and towards the hall
        e = egg_in(xz, c, (a, b), turn) + .55 * noise(xz, 4.2, 71, 3) + .30 * noise(xz, 1.5, 72, 2)
        flare = 1.6 * step(24.5, 30, ay)[None, :, None] + 2.4 * step(22.5, 18.5, ay)[None, :, None]
        shaft = np.minimum(e[:, None] * .9 + flare, (y - 15.5) * .8)
        air = np.maximum(air, shaft)
    f = np.maximum(rock, air).astype(np.float32)
    # ---------------------------------------------------- lumps and runnels, only near the skin
    m = np.abs(f) < 2.6
    q = vol.places(m)
    ij = np.argwhere(m)
    inner = (air[m] > rock[m]) | (rock[m] < -2.5)
    up = (q[:, 1] - fl[ij[:, 0], ij[:, 2]])
    walk = k.at(k.walk, q[:, [0, 2]])
    three = lambda sx, sy: q * [sx, sy, sx]
    calm = step(.15, 1.3, up)                                  # the floor stays as it is
    lump = noise(q, 7.5, 81, 3, .5, kind='lump')
    small = noise(q, 2.4, 82, 3, .5)
    run = noise(three(1, .16), 1.9, 83, 2, .5, kind='lump')     # runnels straight down
    lime = step(-.05, .22, noise(q * [1, .35, 1], 17, 84, 2))      # where water has laid lime over the rock
    bells = np.clip(noise(q, 4.4, 85, 2) - .12, 0, 1) * step(3.5, 6., up)
    warp = q + (1.1 * noise(q, 13, 88, 2))[:, None] * np.array([0, 1., 0])
    beds = noise(warp * [.16, 1, .16], 2.7, 89, 2, .5, kind='lump')      # the old layers of the sea floor it was once: ledges all round
    thinbeds = noise(warp * [.2, 1, .2], .95, 98, 2, .5)
    cut = noise(q + 1.5 * noise(q, 9, 86, 2)[:, None], 3.6, 87, 3, .55, kind='crest')      # the raw hill outside: torn
    g = np.where(inner, calm * (1.5 * (lump - .1) * (1 - .5 * lime) + .42 * small * (1 - .7 * lime) + .55 * (.35 - run) * lime + 1.9 * bells + (1 - .8 * lime) * (1.15 * (beds - .15) + .42 * thinbeds)), (-1.5 * (cut - .45) + .5 * small - .5 * (lump - .1)) * step(.5, 3.2, q[:, 1] - FLOOR))      # level ground before the mouths
    g = g * step(2.6, 1.4, np.abs(f[m]))
    for spot, wide in PLAIN:
        g = g * (1 - np.exp(-(np.linalg.norm((q - spot) * [1, .8, .7], axis=1) / wide) ** 4))
    low = walk < 2.7
    g = np.where(low & (up < 4.2) & inner, np.maximum(g, -.1), g)      # nothing grows into the way
    fm = f[m] + g
    k.lime = lambda p: step(-.05, .22, noise(p * [1, .35, 1], 17, 84, 2))
    # ---------------------------------------------------- columns
    f[m] = fm
    for i, (cx, cz, mid, foot, top) in enumerate(COLUMNS):
        a0, a1, b0, b1 = (int((v - l) / cell) for v, l in ((cx - 5, vol.lo[0]), (cx + 5, vol.lo[0]), (cz - 5, vol.lo[2]), (cz + 5, vol.lo[2])))
        px, py, pz = np.meshgrid(ax[a0:a1], ay, az[b0:b1], indexing='ij')
        c = np.stack([px, py, pz], -1)
        y0, y1 = k.at(k.floor, (cx, cz)), FLOOR + k.at(k.roof, (cx, cz))
        t = py - y0
        lean = .35 * np.sin(py * .35 + i * 2)
        r = np.hypot(px - cx - lean, pz - cz - .3 * np.sin(py * .28 + i))
        want = mid + (foot - mid) * np.exp(-np.maximum(t, 0) / (.55 * foot)) + (top - mid) * np.exp(-np.maximum(y1 - py, 0) / (.85 * top))
        ring = .16 * mid * noise(np.stack([0 * py + i, py, 0 * py], -1), 1.15, 90 + i, 2)
        flute = noise(c * [1, .10, 1], .95 * max(mid, .8), 91, 2, .5, kind='lump')
        s = r - want * (1 + .22 * (flute - .2)) - ring + .15 * noise(c, 1.4, 92, 2)
        s = np.maximum(s, py - y1 - 4.)
        f[a0:a1, :, b0:b1] = smin(f[a0:a1, :, b0:b1], s.astype(np.float32), .7)
    soft = ndimage.gaussian_filter(f, 1.05)                     # water has rounded everything inside
    f = np.where((air > rock)[:] | (rock < -2.), soft, f).astype(np.float32)
    # what hangs in the air has fallen down
    name, n = ndimage.label(f < 0)
    if n > 1:
        size = np.bincount(name.ravel())
        size[0] = 0
        f[(name > 0) & (name != size.argmax())] = .3
    # a hollow nobody can reach is rock
    name, n = ndimage.label(f >= 0)
    if n > 1:
        size = np.bincount(name.ravel())
        size[0] = 0
        f[(name > 0) & (name != size.argmax())] = -.3
    vol.v = np.ascontiguousarray(f)
    vol.inner = np.ascontiguousarray(ndimage.gaussian_filter(np.clip(air - rock, -6, 6), 1.).astype(np.float32))      # over 0: this skin is a wall of the cave, below: it lies out in the weather
    return k, vol
