"""What stands on the salt flat: giant cactuses, rocks of the old reef and an arch in it, a windbreak built of blocks cut out of the crust,
plates that the pressure has set on edge, dry grass, and pink birds that feed with their heads under water (nobody ever sees a face)."""
import numpy as np

import landkit as kit
from landbuild import clump, sprite
from landkit import NEAR, at, carve, line_far, nooks, noise, stamp, step, strew, table, thin_more, unit
from plants import Cards, Sheet, bare_shrub, grass_tuft


# ------------------------------------------------------------ cactuses
def column(axis, radii, ribs, per=2, deep=.17, first=0.):
    """a ribbed stem along `axis` (k, 3), closed on top. Corners, faces, triangles, colours (open, cork, golden, 1), uv (which rib, metres up)"""
    axis, radii = np.asarray(axis, float), np.asarray(radii, float)
    n, k = ribs * per, len(axis)
    way = unit(np.gradient(axis, axis=0))
    right = np.zeros_like(axis)
    r = unit(np.cross(way[0], [.31, 0, .95]))
    for i in range(k):                                         # the frame goes along without turning
        r = unit(r - way[i] * (r @ way[i]))
        right[i] = r
    fore = np.cross(right, way)
    a = np.arange(n + 1) / n * 2 * np.pi
    star = np.where(np.arange(n + 1) % per == 0, 1., 1 - deep) if per == 2 else np.ones(n + 1)
    out = np.cos(a)[None, :, None] * right[:, None] + np.sin(a)[None, :, None] * fore[:, None]
    v = axis[:, None] + out * (radii[:, None] * star[None])[..., None]
    up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(axis, axis=0), axis=1))])
    slope = np.gradient(radii, np.maximum(up, 1e-4) + np.arange(k) * 1e-6)
    nn = unit(out - way[:, None] * np.clip(slope, -3, 3)[:, None, None])
    c = np.ones((k, n + 1, 4))
    c[..., 0] = np.where(star > .99, 1., .42)[None] if per == 2 else .84
    tall = up[-1]
    c[..., 1] = (step(.9, .1, up + first) * .9)[:, None]
    c[..., 2] = (.35 + .65 * step(tall - 1.5, tall, up))[:, None]
    uv = np.stack(np.broadcast_arrays((np.arange(n + 1) / per)[None], (up + first)[:, None]), -1).copy()
    i = np.arange(k * (n + 1)).reshape(k, n + 1)
    t = np.concatenate([np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 3)])
    v, nn, c, uv = v.reshape(-1, 3), nn.reshape(-1, 3), c.reshape(-1, 4), uv.reshape(-1, 2)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * nn[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, nn, t, c, uv, (axis, radii, right, fore, up)


def join(parts):
    out, k = [[] for _ in range(5)], 0
    for v, n, t, c, uv in parts:
        for o, x in zip(out, (v, n, t + k, c, uv)):
            o.append(x)
        k += len(v)
    return [np.concatenate(o) for o in out]


def cactus(seed, tall, thick, arms):
    """arms: (how high it leaves the stem, towards where, how far out, how long). Never two at one height and never two on opposite sides: that would be a cross"""
    g = np.random.default_rng(seed)
    lean, turn = g.uniform(.01, .05) * tall, g.random() * 6.28
    mid = lambda y: np.stack([np.cos(turn) * lean * (y / tall) ** 2 * 1., y, np.sin(turn) * lean * (y / tall) ** 2], -1)
    end = lambda s: np.sqrt(np.clip(1 - np.clip((s - .0) / 1., 0, 1) ** 2, 0, 1))      # the round top
    stems = []
    y = np.concatenate([[-.35, 0], np.linspace(.35, tall - thick * 1.3, 5), tall - thick * 1.3 + thick * 1.3 * np.array([.40, .72, .93, 1.])])
    body = thick * (.70 + .30 * step(0, tall * .4, y)) * (1 - .10 * step(tall * .6, tall, y)) * (1 + .035 * np.sin(y * 2.1 + seed))
    top = np.where(y > tall - thick * 1.3, end((y - tall + thick * 1.3) / (thick * 1.3)), 1.)
    stems.append((mid(y), np.maximum(body * top, .012), 0.))
    for hs, way, off, long in arms:
        d = np.array([np.cos(way), 0, np.sin(way)])
        r = thick * g.uniform(.62, .76)
        s = np.linspace(0, 1, 5)
        bend = mid(np.full(5, hs)) + d * (off * np.sin(s * np.pi / 2))[:, None] + np.array([0, 1, 0]) * (off * .95 * (1 - np.cos(s * np.pi / 2)) + .22 * s)[:, None]
        u = np.concatenate([np.linspace(.3, long - r * 1.3, 3), long - r * 1.3 + r * 1.3 * np.array([.45, .82, 1.])])
        line = np.concatenate([bend, bend[-1] + np.array([0, 1, 0]) * u[:, None] + d * (.05 * u)[:, None]])
        rr = np.concatenate([r * np.array([.60, .76, .90, .98, 1.02]), r * np.where(u > long - r * 1.3, end((u - long + r * 1.3) / (r * 1.3)), 1.)])
        stems.append((line, np.maximum(rr, .010), hs))
    ribs = 13
    fine, plain, fins = [], [], Cards()
    for axis, radii, first in stems:
        m = ribs if axis is stems[0][0] else 8
        *one, frame = column(axis, radii, m, 2, first=first)
        fine.append(one)
        keep = np.unique(np.concatenate([[0], np.linspace(1, len(axis) - 1, 5 if first == 0 else 5).round().astype(int), [len(axis) - 2]]))
        *two, _ = column(axis[keep], radii[keep] * .97, 7, 1, first=first)
        plain.append(two)
        a, r, right, fore, up = frame
        cuts = np.linspace(max(.25, 0 if first == 0 else .1), up[-1] - .02, max(int(up[-1] / 1.25), 1) + 1)
        for j in range(m):                                     # the spines stand out along every rib
            b = 2 * np.pi * j / m
            for s0, s1 in zip(cuts[:-1], cuts[1:]):
                at_ = lambda s, x: np.array([np.interp(s, up, x[:, i]) for i in range(3)])
                p = [at_(s, a) + unit(at_(s, right) * np.cos(b) + at_(s, fore) * np.sin(b)) * (np.interp(s, up, r) * .97) for s in (s0, s1)]
                o = [unit(at_(s, right) * np.cos(b) + at_(s, fore) * np.sin(b)) for s in (s0, s1)]
                w = .115
                kk = sum(map(len, fins.v))
                fins.v.append(np.stack([p[0], p[0] + o[0] * w, p[1] + o[1] * w, p[1]]))
                fins.n.append(np.stack([o[0], o[0], o[1], o[1]]))
                fins.uv.append(np.array([[0, 1], [1, 1], [1, 0], [0, 0]], float))
                fins.c.append(np.tile([1., 0, 0, 1], (4, 1)))
                fins.t.append(np.array([[0, 1, 2], [0, 2, 3]]) + kk)
    return join(fine), join(plain), fins.got()


def spines(d, n, g):
    """seen from the side: at every hand's breadth a cushion with a tuft of long golden needles, dark at its root"""
    for y in np.arange(3, n, 7.2):
        for k in range(9):
            a = g.normal(0, .75)
            long = n * g.uniform(.45, .98)
            c = np.array([214, 172, 104]) * g.uniform(.72, 1.12) if g.random() < .8 else np.array([128, 88, 56])
            d.line([(0, y), (np.cos(a) * long, y + np.sin(a) * long * .16 + .0)], fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,), width=5 if k < 3 else 3)


# ------------------------------------------------------------ reef
def reef_rock(seed, size, squash):
    """a lump of old coral and algae: big and small bulges like a cauliflower"""
    s = np.array([1, squash, .82]) * size

    def f(p):
        q = np.linalg.norm(p / s, axis=-1)
        o = (q - 1) * s.min() * 1.15 + .30 * size * noise(p, size * .95, seed, 3)
        o = o - .13 * size * (noise(p, size * .42, seed + 1, 2, kind='lump') + .5)
        if size > 2:                                           # (a small one has too few corners for that). And no holes: two of them and a ledge make a face
            o = o - .055 * size * (noise(p, size * .25, seed + 2, 1, kind='lump') + .5)
        return np.maximum(o, -p[..., 1] - .52 * size)
    v, n, t = carve(f, -s * 1.95 - .1, s * 1.95 + .1, size * .062, size * .010)
    o = nooks(f, v, n, size * .5, 4)
    c = np.stack([.30 + .70 * o, step(.30, .02, v[:, 1] / size + .25) * .0, step(.70, .95, n[:, 1]) * step(.4, .8, o) * .52, np.ones(len(v))], 1)
    return v, n, t, c


def arch(where, way, y0):
    """a hole through the reef that one can walk through, 3 m high. way: through it"""
    w = np.array([way[0], 0, way[1]]) / np.hypot(*way)
    side = np.array([-w[2], 0, w[0]])

    def f(p):
        q = p - np.array([where[0], y0, where[1]])
        a, y, b = q @ side, q[..., 1], q @ w
        ring = np.hypot(a / 1.55, np.maximum(y - .9, 0) * 1.0) - 2.6      # legs below, a bow above
        ring = np.where(y < .9, np.abs(a) / 1.55 - 2.6, ring)
        fat = 1.05 + .55 * step(1.8, -2.5, y) + .22 * np.sin(a * 1.1 + 1) + .25 * step(0, 3, a)
        o = np.sqrt(ring ** 2 + (b * .72) ** 2) - fat
        o = o + .55 * noise(p, 3.1, 91, 4) - .20 * (noise(p, 1.0, 92, 2, kind='lump') + .5)
        return o - .11 * (noise(p, .5, 93, 2, kind='lump') + .5)
    mid = np.array([where[0], y0, where[1]])
    v, n, t = carve(f, mid - [7.4, 5., 7.4], mid + [7.4, 5.8, 7.4], .14, .025)
    o = nooks(f, v, n, 1.6, 4)
    c = np.stack([.30 + .70 * o, 0 * o, step(.70, .95, n[:, 1]) * .5, np.clip((v[:, 1] - y0) / 24, 0, 1)], 1)
    return v, n, t, c


# ------------------------------------------------------------ blocks, cubes, plates
def box(size, chamfer=0., g=None, rough=0.):
    """a block, its edges broken off a little. Middle of its lower face at 0"""
    hx, hy, hz = np.asarray(size, float) / 2
    faces = []
    for ax in range(3):
        for s in (-1, 1):
            n = np.zeros(3)
            n[ax] = s
            u, w = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]
            e = np.array([hx, hy, hz])
            m = np.array([[-1, -1], [1, -1], [1, 1], [-1, 1]], float)
            q = n * e[ax] + (m[:, :1] * (e @ u - chamfer)) * u + (m[:, 1:] * (e @ w - chamfer)) * w
            faces.append((q, n))
    if chamfer:                                                # hull of the six faces: slanted strips and corners
        from scipy.spatial import ConvexHull
        p = np.concatenate([q for q, _ in faces])
        if g is not None:
            p = p + g.normal(0, rough, p.shape)
        hull = ConvexHull(p)
        v, n, t = [], [], []
        for s, eq in zip(hull.simplices, hull.equations):
            q = p[s]
            if np.cross(q[1] - q[0], q[2] - q[0]) @ eq[:3] < 0:
                q = q[::-1]
            t.append(np.arange(3) + 3 * len(v))
            v.append(q)
            n.append(np.tile(eq[:3], (3, 1)))
        v, n, t = np.concatenate(v), np.concatenate(n), np.array(t)
    else:
        v, n, t = [], [], []
        for q, m in faces:
            if np.cross(q[1] - q[0], q[2] - q[0]) @ m < 0:
                q = q[::-1]
            t += [np.array([0, 1, 2]) + 4 * len(v), np.array([0, 2, 3]) + 4 * len(v)]
            v.append(q)
            n.append(np.tile(m, (4, 1)))
        v, n, t = np.concatenate(v), np.concatenate(n), np.array(t)
    v = v + [0, hy, 0]
    c = np.ones((len(v), 4))
    c[:, 0] = .74 + .26 * step(0, .12, v[:, 1])
    c[:, 1:3] = 0
    return v, n, t, c


def turned(v, n, yaw, tilt=0., way=0.):
    c, s = np.cos(yaw), np.sin(yaw)
    r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    a = np.array([np.cos(way), 0, np.sin(way)])
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    r = (np.eye(3) + np.sin(tilt) * k + (1 - np.cos(tilt)) * k @ k) @ r
    return v @ r.T, n @ r.T


def slab(seed):
    """a plate of crust that the pressure has lifted"""
    g = np.random.default_rng(seed)
    m = g.integers(5, 8)
    a = (np.arange(m) + g.uniform(-.28, .28, m)) / m * 2 * np.pi
    ring = np.stack([np.cos(a) * 1., np.sin(a) * .74], 1) * g.uniform(.72, 1.06, (m, 1))
    th = .085
    up, down = np.column_stack([ring[:, 0], np.full(m, th), ring[:, 1]]), np.column_stack([ring[:, 0] * .95, np.zeros(m), ring[:, 1] * .95])
    v, n, t, c = [], [], [], []
    k = 0
    for q, face, open_ in [(up, [0, 1, 0], 1.), (down, [0, -1, 0], .35)] + [(np.stack([up[i], up[(i + 1) % m], down[(i + 1) % m], down[i]]), None, .7) for i in range(m)]:
        f = unit(np.cross(q[1] - q[0], q[2] - q[0])) if face is None else np.array(face, float)
        if face is None and f @ q.mean(0) < 0:
            f = -f
        tr = [[0, i, i + 1] for i in range(1, len(q) - 1)]
        if np.cross(q[1] - q[0], q[2] - q[0]) @ f < 0:
            tr = [[x, z, y] for x, y, z in tr]
        v.append(q); n.append(np.tile(f, (len(q), 1))); t.append(np.array(tr) + k)
        c.append(np.tile([open_, .0 if face else .9, 0, 1], (len(q), 1)))
        k += len(q)
    return [np.concatenate(x) for x in (v, n, t, c)]


# ------------------------------------------------------------ pink birds
def bird(seed, sides=8):
    """one swept skin from the tail over the back and down the neck into the water, and two thin legs. Its head is under water, always"""
    g = np.random.default_rng(seed)
    reach, dip = g.uniform(-.06, .10), g.uniform(-.03, .05)     # the neck rises from the breast, bends over and hangs down between the feet and the food
    line = np.array([(-.50, .74), (-.42, .78), (-.28, .85), (-.10, .90), (.06, .90), (.17, .90), (.25, .94), (.32, 1.02), (.40, 1.06), (.485, 1.01), (.52 + dip, .86), (.49 + dip + reach * .3, .60), (.45 + dip + reach * .7, .30), (.46 + reach, -.06)])
    r = np.array([.010, .050, .110, .150, .135, .095, .054, .036, .031, .029, .027, .025, .024, .023])
    axis = np.column_stack([line, np.zeros(len(line))])
    axis[9:, 2] += np.linspace(0, g.normal(0, .08), len(axis) - 9)
    way = unit(np.gradient(axis, axis=0))
    side = np.tile([0., 0, 1], (len(axis), 1))
    over = np.cross(side, way)
    a = np.arange(sides + 1) / sides * 2 * np.pi
    ring = np.cos(a)[None, :, None] * side[:, None] * .86 + np.sin(a)[None, :, None] * over[:, None]
    v = (axis[:, None] + ring * r[:, None, None]).reshape(-1, 3)
    n = np.repeat(unit(ring), 1, 0).reshape(-1, 3)
    i = np.arange(len(v)).reshape(len(axis), sides + 1)
    t = np.concatenate([np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 3)])
    c = np.ones((len(v), 4))
    c[:, 0] = .62 + .38 * step(-.6, .5, n[:, 1])
    c[:, 1] = np.repeat(np.interp(np.arange(len(axis)), [0, 1, 3, 6, 10, 13], [1., .8, .35, .15, .30, .55]), sides + 1)      # how red
    c[:, 2] = np.repeat(np.clip((np.arange(len(axis)) - 8) / 5, 0, 1), sides + 1)                                        # how much it moves with the neck
    c[:, 3] = 0
    parts, k = [(v, n, t, c)], len(v)
    for s, (kx, fx) in ((-1, (-.05, .03)), (1, (-.02, .14 * g.random() - .02))):
        p = np.array([(.02, .76, .045 * s), (kx, .42, .05 * s), (fx, -.05, .055 * s)])
        for a_, b_, ra, rb in ((p[0], p[1], .021, .013), (p[1], p[2], .015, .011)):
            w = unit(b_ - a_)
            e1 = unit(np.cross(w, [0, 0, 1.]))
            e2 = np.cross(w, e1)
            q = np.arange(4) / 4 * 2 * np.pi
            o = np.cos(q)[:, None] * e1 + np.sin(q)[:, None] * e2
            vv = np.concatenate([a_ + o * ra, b_ + o * rb])
            tt = np.array([[j, (j + 1) % 4, (j + 1) % 4 + 4] for j in range(4)] + [[j, (j + 1) % 4 + 4, j + 4] for j in range(4)])
            cc = np.tile([.7, .8, 0, 1.], (8, 1))
            parts.append((vv, np.concatenate([o, o]), tt + k, cc))
            k += 8
    v, n, t, c = [np.concatenate(x) for x in zip(*parts)]
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    wrong = (w * n[t].mean(1)).sum(1) < 0
    t[wrong] = t[wrong][:, ::-1]
    return v, n, t, c


# ------------------------------------------------------------ and where all of it stands
def put(land, near, far, isle, edge, d_way, d_path, in_, PATH, ISLE, low_near, say):
    q = table(NEAR)
    g = np.random.default_rng(3)
    top = near.copy()
    dark = np.ones_like(near)
    foot = lambda p, sink=0.: np.column_stack([p[:, 0], at(near, p, NEAR) - sink, p[:, 1]])
    gz, gx = np.gradient(near, NEAR / (kit.N - 1))
    steep = np.hypot(gx, gz)
    THROUGH = np.array([-760., -1500.]) - ISLE                 # from the island to the fire mountain
    THROUGH = THROUGH / np.linalg.norm(THROUGH)
    ARCH = ISLE + [3., -3.]

    # the reef's rocks
    for i, (size, squash) in enumerate(((1.0, .72), (1.0, .55), (1.0, .85), (1.0, .64), (3.4, .74), (3.8, .60))):
        v, n, t, c = reef_rock(200 + i * 7, size, squash)
        for j, o in enumerate((.014, .036, .10) if i > 3 else (.034, .080, .17)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, size * o)
            land.shape('reef%d_%d' % (i, j), v2, n2, t2, 'reef' if i > 3 else 'stones', c2, kind=True)
    away = np.linalg.norm(q - ARCH, axis=-1)
    likely = np.clip(step(.02, .10, isle) * (.45 + .8 * step(.35, .9, steep)) * step(1.6, 2.6, d_path) * step(10, 13, away), 0, 1)
    top_at = q.reshape(-1, 2)[np.argmax(np.where(isle > 0, near, 0))]
    likely = likely * step(5, 9, np.linalg.norm(q - top_at, axis=-1))      # nothing piled up on the summit: it would stand there like a figure
    big = strew(NEAR, 10.5, likely * step(3.6, 5., d_path) * step(.10, .2, isle), 21, 2.)
    small = strew(NEAR, 2.6, np.clip(likely + .16 * step(-.10, .0, edge) * step(5, 9, d_path), 0, 1) * .8, 22, 1.2)
    small = small[np.linalg.norm(small[:, None] - big[None], axis=-1).min(1) > 3.4]
    kind = g.integers(4, 6, len(big))
    size = g.uniform(.65, 1.15, len(big))
    for i in (4, 5):
        m = kind == i
        land.crowd('reef%d' % i, foot(big[m], .9), [['reef%d_0' % i], ['reef%d_1' % i], ['reef%d_2' % i]], [11, 46, 900], size[m], seed=40 + i, cell=16, paint='reef')
    stamp(top, near, NEAR, big, size * 2.6, size * 6.)
    kind = g.integers(0, 4, len(small))
    size = g.uniform(.35, 1.0, len(small)) ** 1.4 * 1.3
    for i in range(4):
        m = kind == i
        land.crowd('reef%d' % i, foot(small[m], .12), [['reef%d_0' % i], ['reef%d_1' % i], ['reef%d_2' % i]], [6, 20, 160], size[m], seed=40 + i, cell=12)
    stamp(top, near, NEAR, small[size > .6], size[size > .6] * .8, size[size > .6] * 1.9)
    y0 = float(at(near, ARCH[None], NEAR)[0])
    v, n, t, c = arch(ARCH, THROUGH, y0)
    lods = []
    for o in (.045, .10, .24):
        t2, v2, n2, c2 = thin_more(v, n, c, t, o)
        lods.append([(v2, n2, t2, 'arch', c2)])
    land.lone('arch', (ARCH[0], y0 + 2, ARCH[1]), lods, [22, 70, 3000])
    a = np.array([-THROUGH[1], THROUGH[0]])
    for s in (-1, 1):
        stamp(top, near, NEAR, (ARCH + a * 4.1 * s)[None], [3.4], [2.8])
    say(len(big), 'big and', len(small), 'small rocks, arch', len(lods[0][0][2]))

    # cactuses
    sheet = Sheet(4, 2)
    sheet.cell(0, 0, spines, .08)
    straw = [(176, 146, 92), (150, 120, 74), (196, 168, 110), (124, 98, 62)]
    sheet.cell(1, 0, grass_tuft(straw, 30, .92, .30))
    sheet.cell(2, 0, grass_tuft(straw, 24, .70, .42, heads=[(186, 158, 104)]))
    sheet.cell(3, 0, bare_shrub((104, 96, 58), None, 11))
    leafy = [(98, 104, 62), (80, 86, 50), (118, 122, 78)]

    def tola(d, n, gg):                                         # a dry bush with small resinous leaves
        bare_shrub((92, 74, 52), None, 10)(d, n, gg)
        for _ in range(420):
            a, r = gg.uniform(-1.25, 1.25), gg.uniform(.35, .86) * n
            x, y = n * .5 + np.sin(a) * r * .52, n - 2 - np.cos(a) * r * .84
            c_ = leafy[gg.integers(3)]
            d.ellipse([x - 2, y - 1.6, x + 1.6, y + 1.4], fill=tuple(int(k * gg.uniform(.75, 1.15)) for k in c_) + (255,))
    sheet.cell(0, 1, tola)
    sheet.cell(1, 1, tola)
    land.picture('plants.png', sheet.done(), True)
    KINDS = [(301, 6.8, .30, []), (302, 5.2, .27, [(1.9, .6, .62, 1.7)]), (303, 8.6, .34, [(2.6, 2.2, .75, 3.1), (3.7, 4.0, .66, 2.0)]), (304, 3.1, .25, []), (305, 1.5, .20, []), (306, 7.4, .31, [(2.2, 5.0, .7, 2.6), (3.4, 3.2, .6, 1.5), (2.9, 1.2, .72, 2.2)])]
    pics, tall_ = [], []
    b0 = sheet.box(0, 0)
    for i, (seed, tall, thick, arms) in enumerate(KINDS):
        fine, plain, fins = cactus(seed, tall, thick, arms)
        v, n, t, c, uv = fine
        land.shape('cactus%d_0' % i, v, n, t, 'cactus', c, uv, kind=True)
        fv, fn, fuv, fc, ft = fins
        fuv = np.stack([b0[0] + (b0[2] - b0[0]) * fuv[:, 0], b0[1] + (b0[3] - b0[1]) * fuv[:, 1]], 1)
        land.shape('cactus%d_spines' % i, fv, fn, ft, 'spines', fc, fuv, kind=True)
        v, n, t, c, uv = plain
        land.shape('cactus%d_1' % i, v, n, t, 'cactus', c, uv, kind=True)
        v, n, t, c, uv = fine
        high = v[:, 1].max()
        gold = .16 + .5 * c[:, 2] * step(.75, 1., c[:, 0])
        pics.append(sprite([(v / high, n, t, gold)], .9 * i, 128))
        tall_.append(high)
    say('cactus', [len(land.kinds.j['meshes'])], land.tris['cactus2_0'], land.tris['cactus2_1'], land.tris['cactus2_spines'])
    blank = np.zeros((128, 128, 4), np.uint8)
    land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:] + [blank] * (8 - len(pics)), 1)], 0), True)
    grows = np.clip(step(.05, .16, isle) * step(1.7, 2.8, d_path) * step(1.5, .9, steep) * step(5.5, 7.5, away), 0, 1)
    where = strew(NEAR, 3.6 + 2.6 * step(-.2, .5, noise(q, 22, 71, 2)), grows, 23, 2.2)
    hero = np.array([(70.5, -66.5), (74.5, -56.5), (84., -69.), (88., -84.), (97., -79.5), (103., -98.), (110.5, -101.5), (108., -88.), (124., -86.), (131., -92.), (121., -103.)], float)
    hero_kind = np.array((2, 0, 5, 1, 0, 2, 3, 1, 5, 0, 2))
    free = (line_far(hero, PATH)[0] > 1.7) & (np.linalg.norm(hero - ARCH, axis=1) > 6) & (at(isle, hero, NEAR) > .04)
    hero, hero_kind = hero[free], hero_kind[free]
    where = np.concatenate([hero, where[np.linalg.norm(where[:, None] - hero[None], axis=-1).min(1) > 3.4]])
    where = where[(np.linalg.norm(where[:, None] - big[None], axis=-1).min(1) > 2.6) & (np.linalg.norm(where[:, None] - small[None], axis=-1).min(1) > .95)]
    kind = g.choice(6, len(where), p=[.24, .18, .14, .19, .13, .12])
    for p, k in zip(hero, hero_kind):
        kind[np.linalg.norm(where - p, axis=1) < .01] = k
    size = g.uniform(.80, 1.12, len(where))
    yaw = g.random(len(where)) * 6.28
    for i in range(6):
        m = kind == i
        land.crowd('cactus%d' % i, foot(where[m], .05), [['cactus%d_0' % i, 'cactus%d_spines' % i], ['cactus%d_1' % i]], [10, 44], size[m], yaw[m], seed=60 + i, cell=12)
    s = size * np.array(tall_)[kind]
    land.crowd('cactus_far', foot(where, .05), [[], ['sprite']], [44, 1500], s, 0., sprite=np.stack([kind % 4, kind // 4], 1), paint='cactus_far', cell=12)
    stamp(top, near, NEAR, where, s * .97, np.full(len(where), 1.1))
    say(len(where), 'cactuses')

    # grass and bushes: three pictures as the sides of a triangle, so that nobody who looks down sees them cross
    for name, boxes, wide, high in (('straw', (sheet.box(1, 0), sheet.box(2, 0)), .30, .55), ('tola', (sheet.box(0, 1), sheet.box(1, 1)), .52, .85), ('thorn', (sheet.box(3, 0),), .45, .70)):
        k = Cards()
        for i in range(3):
            a = 2 * np.pi * i / 3 + .3
            out = np.array([np.cos(a), 0, np.sin(a)])
            k.add(out * wide * .30 + [0, -.03, 0], np.array([-out[2], 0, out[0]]) * wide, out * high * .10 + [0, high, 0], boxes[i % len(boxes)], face=unit(out * .5 + [0, 1, 0]), col=(.55, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, 'dry', c, uv, kind=True)
    ground = np.clip(step(.04, .10, isle) * step(1.2, 2.2, d_path) * step(1.6, 1.0, steep), 0, 1)
    shore = step(4, 26, in_) * step(2.4, 4, d_way) * step(244, 236, np.abs(q).max(-1))
    a = strew(NEAR, 1.5, np.clip(ground * step(-.2, .3, noise(q, 9, 72, 2)) + shore * .55 * step(.0, .4, noise(q, 20, 73, 3)), 0, 1), 24, 1.2)
    b = strew(NEAR, 3.2, np.clip(ground * .35 + shore * .75 * step(-.2, .3, noise(q, 40, 74, 3)), 0, 1), 25, 1.2)
    a, b = (p[(np.linalg.norm(p[:, None] - big[None], axis=-1).min(1) > 2.) & (np.linalg.norm(p - ARCH, axis=1) > 5)] for p in (a, b))
    land.crowd('straw', foot(a), [['straw']], [46], g.uniform(.6, 1.3, len(a)), seed=71, cell=16)
    m = g.random(len(b)) < .75
    land.crowd('tola', foot(b[m]), [['tola']], [85], g.uniform(.6, 1.35, m.sum()), seed=72, cell=24)
    land.crowd('thorn', foot(b[~m]), [['thorn']], [60], g.uniform(.6, 1.2, (~m).sum()), seed=73, cell=24)
    say(len(a), 'tufts', len(b), 'bushes')

    # the windbreak: blocks sawn out of the crust, laid in a bow, open to the water and the mountain. Every joint lies over the middle of a block
    MID, OPEN = np.array([5.5, 31.]), np.arctan2(-.35, -1.)
    size = np.array([.62, .27, .36])
    for i in range(4):
        v, n, t, c = box(size * [1, 1, 1], .022, np.random.default_rng(i), .006)
        land.shape('block%d' % i, v, n, t, 'block', c, kind=True)
    v, n, t, c = box(size)
    land.shape('block', v, n, t, 'block', c, kind=True)
    R, rows = 3.5, 5
    each = (size[0] + .012) / R
    p, y, yaw = [], [], []
    for j in range(rows):
        half = 1.62 - .10 * j - (.32 if j == 3 else .72 if j == 4 else 0)
        m = int(round(2 * half / each))
        for i in range(m + 1):
            a = OPEN + np.pi + ((i - m / 2) + .5 * (j % 2 != m % 2)) * each + .10 * (j == 4)
            if j == 4 and (i % 5 == 3 or i > m - 1):
                continue
            p.append(MID + np.array([np.cos(a), np.sin(a)]) * (R + g.normal(0, .010)))
            y.append(j * size[1] + .003 * j)
            yaw.append(-a + np.pi / 2 + g.normal(0, .012))
    inside = [(2.15, -.55), (2.2, .10), (2.1, .78)]            # three to sit on, two for a table, some that were left over
    for r, a in inside:
        a = OPEN + np.pi + a
        for s in (-.5, .5):
            c_ = MID + np.array([np.cos(a), np.sin(a)]) * r + np.array([-np.sin(a), np.cos(a)]) * s * .66
            p.append(c_); y.append(0); yaw.append(-a + np.pi / 2 + g.normal(0, .05))
    for dx, dz, dy, w in ((4.7, 3.4, 0, .4), (5.4, 3.7, 0, .48), (5.0, 3.55, 1, .44), (4.2, 4.6, 0, 1.3), (6.3, 2.6, 0, 2.2), (-3.6, 4.4, 0, .9)):
        p.append(MID + [dx, dz]); y.append(dy * size[1]); yaw.append(w)
    p, y, yaw = np.array(p), np.array(y), np.array(yaw)
    feet = np.column_stack([p[:, 0], y - .02, p[:, 1]])
    kind = g.integers(0, 4, len(p))
    for i in range(4):
        m = kind == i
        land.crowd('block%d' % i, feet[m], [['block%d' % i], ['block']], [22, 420], g.uniform(.985, 1.0, m.sum()), yaw[m], seed=80 + i, cell=16)
    order = np.argsort(y)
    for (a_, b_), h in zip(p[order], y[order]):
        stamp(top, near, NEAR, [(a_, b_)], [h + size[1]], [.75])
    r = np.linalg.norm(q - MID, axis=-1)
    dark = dark * (1 - .22 * np.exp(-((r - R) / .55) ** 2) * (np.cos(np.arctan2(q[..., 1] - MID[1], q[..., 0] - MID[0]) - OPEN) < .1))
    say(len(p), 'blocks')

    # plates set on edge round the island
    for i in range(3):
        v, n, t, c = slab(95 + i)
        land.shape('slab%d' % i, v, n, t, 'slab', c, kind=True)
    rim = np.clip(step(-.16, -.06, edge) * step(.045, .0, isle) * step(4, 7, d_path), 0, 1)
    p = strew(NEAR, 1.7, rim * .75 * step(-.1, .35, noise(q, 13, 75, 2)), 26, 1.4)
    kind = g.integers(0, 3, len(p))
    out = unit(p - ISLE)
    tip = g.uniform(.06, .34, len(p))
    for i in range(3):
        m = kind == i
        land.crowd('slab%d' % i, foot(p[m], -.02), [['slab%d' % i]], [170], g.uniform(.55, 1.25, m.sum()), lean=out[m] * tip[m, None], seed=95 + i, cell=24)
    say(len(p), 'plates on edge')

    # the birds: they stand where the water is deepest, all more or less into the wind
    for i in range(3):
        v, n, t, c = bird(110 + i)
        land.shape('bird%d_0' % i, v, n, t, 'bird', c, kind=True)
        v, n, t, c = bird(110 + i, 5)
        land.shape('bird%d_1' % i, v, n, t, 'bird', c, kind=True)
    p = strew(NEAR, 1.25, np.clip(np.exp(-(((q[..., 0] + 104) / 17) ** 2 + ((q[..., 1] + 26) / 9) ** 2)) * .9 + np.exp(-(((q[..., 0] + 76) / 5) ** 2 + ((q[..., 1] + 6) / 4) ** 2)) * .35, 0, 1) * step(.5, .62, low_near), 27, .30)
    kind = g.integers(0, 3, len(p))
    yaw = np.where(g.random(len(p)) < .7, g.normal(.4, .5, len(p)), g.random(len(p)) * 6.28)
    for i in range(3):
        m = kind == i
        land.crowd('bird%d' % i, foot(p[m]), [['bird%d_0' % i], ['bird%d_1' % i]], [24, 700], g.uniform(.92, 1.22, m.sum()), yaw[m], seed=110 + i, cell=16)
    say(len(p), 'birds')
    for c_ in land.crowds:                                    # a big thing is seen as far as it reaches, not only as far as its foot
        if c_['name'].startswith(('cactus', 'reef')):
            for cell in c_['cells']:
                cell[3] += 7. if c_['name'].startswith('cactus') else 4.5
    return top, dark

