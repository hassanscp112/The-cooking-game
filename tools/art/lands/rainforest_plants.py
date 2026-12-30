"""What grows in the rainforest: the sheet with its leaves (cut out of CC0 scans), giants on roots like walls, roots that stand on their own, palms, ferns,
climbers, and the small strange things: jugs that hang from leaves, mushrooms."""
import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw
from scipy import ndimage

from landkit import carve, curve, noise, nooks, step, thin_more, unit
from plants import Cards, Sheet

SCANS = '/mnt/project-files/cc0/scans-rainforest'
D = 128


# ------------------------------------------------------------ many round sticks at once
@njit(cache=True, parallel=True)
def _sticks(p, s, k, reach):
    out = np.empty(len(p))
    for i in prange(len(p)):
        x, y, z = p[i]
        o = reach
        for j in range(len(s)):
            ax, ay, az, bx, by, bz, ra, rb = s[j]
            r = ra if ra > rb else rb
            m = o + r + k
            if x < min(ax, bx) - m or x > max(ax, bx) + m or y < min(ay, by) - m or y > max(ay, by) + m or z < min(az, bz) - m or z > max(az, bz) + m:
                continue
            ux, uy, uz = bx - ax, by - ay, bz - az
            q = ux * ux + uy * uy + uz * uz + 1e-12
            t = min(max(((x - ax) * ux + (y - ay) * uy + (z - az) * uz) / q, 0.), 1.)
            dx, dy, dz = x - ax - t * ux, y - ay - t * uy, z - az - t * uz
            d = np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)
            h = min(max(.5 + .5 * (o - d) / k, 0.), 1.)
            o = o + (d - o) * h - k * h * (1 - h)
        out[i] = o
    return out


def sticks(p, s, k=.1, reach=2.):
    """distance to bent roots and boughs that grow together where they meet. s: rows of a (3), b (3), ra, rb"""
    p = np.asarray(p, float)
    return _sticks(p.reshape(-1, 3), np.asarray(s, float), k, reach).reshape(p.shape[:-1])


def chain(points, r0, r1, gap=.5):
    """a bent stick as short straight ones"""
    c = curve(points, gap)
    r = np.linspace(r0, r1, len(c)) if np.isscalar(r1) else np.interp(np.linspace(0, 1, len(c)), np.linspace(0, 1, len(r1)), r1)
    return np.column_stack([c[:-1], c[1:], r[:-1], r[1:]])


def tube(points, r, sides=5, v0=0.):
    """a hose along points; r: a number or one for each point"""
    p = np.asarray(points, float)
    r = np.broadcast_to(np.asarray(r, float), len(p))
    w = unit(np.gradient(p, axis=0))
    e = unit(np.cross(w[0], [.31, .17, .93]))
    v, n = [], []
    for i in range(len(p)):
        e = unit(e - w[i] * (e @ w[i]))
        f = np.cross(w[i], e)
        a = np.arange(sides) / sides * 2 * np.pi
        ring = np.cos(a)[:, None] * e + np.sin(a)[:, None] * f
        v.append(p[i] + ring * r[i])
        n.append(ring)
    v, n = np.concatenate(v), np.concatenate(n)
    t = []
    for i in range(len(p) - 1):
        for j in range(sides):
            a, b, c, d = i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j
            t += [[a, b, c], [a, c, d]]
    t = np.array(t)
    x = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (x * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, n, t


def join(*parts):
    """several (v, n, t, c) as one"""
    k = np.cumsum([0] + [len(p[0]) for p in parts])
    return np.concatenate([p[0] for p in parts]), np.concatenate([p[1] for p in parts]), np.concatenate([p[2] + a for p, a in zip(parts, k)]), np.concatenate([p[3] for p in parts])


# ------------------------------------------------------------ the sheet
_cut = {}


def leaves_of(folder, turn=0, least=.004, tall=260):
    import leaves
    if (folder, turn) not in _cut:
        out = [m.crop(m.getchannel('A').getbbox()) for m in leaves.cut(SCANS, folder, turn, least)]
        out = [m for m in out if .06 < m.width / m.height < 16]
        _cut[folder, turn] = [m.resize((max(8, int(m.width * tall / m.height)), tall), Image.LANCZOS) for m in out]
    return _cut[folder, turn]


def _small(im, k=4):
    a = np.asarray(im, float)
    q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(D, k, D, k, 4).mean((1, 3))
    hard = q[..., 3] > 96
    return np.dstack([np.where(hard[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), hard * 255]).astype(np.uint8)


def heap(kinds, seed, many, size, bright, spread=.40, sat=.7, tint=(.90, 1., .66), hang=0., flat=.9):
    """the end of a bough with its leaves. kinds: [(folder, turn)]"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = [m for f, t in kinds for m in leaves_of(f, t)]
    im = Image.new('RGBA', (D * 4,) * 2)
    for i in range(many):
        k = i / many
        a, r = i * 2.39996 + g.normal(0, .3), spread * (1 - k * .96) ** .62 * g.uniform(.82, 1.08)      # from the rim inwards, so that the middle closes
        foot = np.array([.5 + np.cos(a) * (r - size * .45), .5 - np.sin(a) * (r - size * .45) * flat]) * D * 4
        way = a + g.normal(0, .6)
        way = np.arctan2(np.sin(way) - hang, np.cos(way))
        leaf = leaves.tone(all_[g.integers(len(all_))], sat, (bright[0] + (bright[1] - bright[0]) * k) * g.uniform(.72, 1.12), np.array(tint) * [g.uniform(.92, 1.10), 1, g.uniform(.85, 1.1)])
        leaves.lay(im, leaf, foot, way, D * 4 * size * g.uniform(.75, 1.15))
    return _small(im)


def shoots(seed, kinds, stems, size, bright, sat=.6, tint=(.90, 1., .66), wood=(70, 66, 38)):
    """young trees that wait for a gap in the roof: thin bare stems of all heights, a few leaves at the top of each"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = [m for f, t in kinds for m in leaves_of(f, t)]
    im = Image.new('RGBA', (D * 4,) * 2)
    d = ImageDraw.Draw(im)
    q = D * 4
    for i in np.argsort(-((np.arange(stems) * .618) % 1)):     # the tall ones behind
        h = .34 + .60 * ((i * .618) % 1)
        x0 = .5 + ((i * .382) % 1 - .5) * .46
        x1 = np.clip(x0 + (x0 - .5) * .6 * h + g.normal(0, .05), .12, .88)
        t = np.linspace(0, 1, 9)
        line = [((x0 + (x1 - x0) * k ** 1.6) * q, (1 - h * k) * q) for k in t]
        d.line(line, fill=wood + (255,), width=6)
        many = g.integers(4, 7)
        for j in range(many + 2):
            p = line[-1] if j >= 2 else line[5 + j]
            a = np.pi * (.5 + (.82 * (j - 2) / max(many - 1, 1) * 2 - .82)) if j >= 2 else (np.pi * (.12 if j else .88))
            leaf = leaves.tone(all_[g.integers(len(all_))], sat, (bright[0] + (bright[1] - bright[0]) * h) * g.uniform(.75, 1.15), np.array(tint) * [g.uniform(.92, 1.12), 1, g.uniform(.85, 1.1)])
            leaves.lay(im, leaf, np.array(p), a + g.normal(0, .15), q * size * g.uniform(.75, 1.15))
    return _small(im)


def lone_leaf(folder, i, turn=0, sat=.7, bright=.7, tint=(.92, 1., .68), wide=1., stalk=0.):
    """one leaf over the whole cell, stem at the lower edge"""
    import leaves
    all_ = leaves_of(folder, turn, tall=512)
    all_ = [m for m in all_ if .7 < m.width / m.height < 1.4] if folder == 'calathea_orbifolia_01' else all_
    m = leaves.tone(all_[i % len(all_)], sat, bright, tint)
    h = int(D * 4 * (1 - stalk))
    w = min(int(m.width * h / m.height * wide), D * 4)
    im = Image.new('RGBA', (D * 4,) * 2)
    im.alpha_composite(m.resize((w, h), Image.LANCZOS), ((D * 4 - w) // 2, 0))
    return _small(im)


def feather(seed, folder='LeafSet013', turn=0, many=19, long=.36, up=.62, bright=(.45, .85), sat=.75, tint=(.80, 1., .62), wood=(74, 84, 40), taper=(.35, 1., .30), droop=.0, thin=1.):
    """a palm's or a tree fern's frond: a rib with single leaves at both sides"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = leaves_of(folder, turn)
    n = D * 4
    im = Image.new('RGBA', (n, n))
    d = ImageDraw.Draw(im)
    for i in range(many):
        k = i / (many - 1)
        y = n * (.97 - .86 * k)
        ln = n * long * np.interp(k, [0, .45, 1], taper)
        for q in (-1, 1):
            a = np.pi / 2 + q * (up + .25 * (1 - k)) + g.normal(0, .06)
            m = leaves.tone(all_[g.integers(len(all_))], sat, (bright[0] + (bright[1] - bright[0]) * k) * g.uniform(.85, 1.1), tint)
            m = m.resize((max(3, int(m.width * thin)), m.height))
            leaves.lay(im, m, (n * .5, y), a - q * droop, ln * g.uniform(.9, 1.08))
    d.line([(n * .5, n - 1), (n * .5, n * .08)], fill=wood + (255,), width=9)
    return _small(im)


def fan(seed, many=17, sat=.8, bright=(.55, .85), tint=(.78, 1., .60)):
    """a fan palm's leaf: long folds that stand round one point like a cook's spread knives, their ends cut off"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = leaves_of('LeafSet013', 0)
    n = D * 4
    im = Image.new('RGBA', (n, n))
    order = sorted(range(many), key=lambda i: -abs(i - many // 2) + g.random() * .5)
    for i in order:
        a = np.pi / 2 + (i / (many - 1) - .5) * 5.1
        m = leaves.tone(all_[g.integers(len(all_))], sat, bright[0] + (bright[1] - bright[0]) * (.5 + .5 * np.cos(i * 2.6)), tint)
        m = m.crop((0, int(m.height * .16), m.width, m.height)).resize((int(m.width * 1.9), m.height))
        leaves.lay(im, m, (n * .5, n * .56), a, n * .46 * g.uniform(.93, 1.05))
    ImageDraw.Draw(im).line([(n * .5, n - 1), (n * .5, n * .56)], fill=(84, 92, 48, 255), width=10)
    return _small(im)


def curtain(seed, folder, strings=7, size=.12, bright=(.45, .8), sat=.7, tint=(.86, 1., .62)):
    """climbers that hang down, from the upper edge"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = leaves_of(folder, 90 if folder == 'LeafSet023' else 0)
    n = D * 4
    im = Image.new('RGBA', (n, n))
    d = ImageDraw.Draw(im)
    for s in range(strings):
        x = n * (.10 + .80 * (s + g.uniform(.2, .8)) / strings)
        end = n * g.uniform(.45, .98)
        pts = [(x + 14 * np.sin(y / 70 + s), y) for y in np.arange(0, end, 16)]
        d.line(pts, fill=(70, 66, 40, 255), width=6)
        for i, (px, py) in enumerate(pts):
            if i % 2 == s % 2 or g.random() < .3:
                m = leaves.tone(all_[g.integers(len(all_))], sat, g.uniform(*bright), tint)
                a = -np.pi / 2 + g.choice([-1, 1]) * g.uniform(.3, 1.1)
                leaves.lay(im, m, (px, py), a, n * size * g.uniform(.7, 1.2))
    return _small(im)


def threads(seed, tone, many=26, wide=.8, thick=(3, 9)):
    """thin roots that hang down in the air, or moss"""
    g = np.random.default_rng(seed)
    n = D * 4
    im = Image.new('RGBA', (n, n))
    d = ImageDraw.Draw(im)
    for s in range(many):
        x = n * (.5 + (g.random() - .5) * wide)
        end = n * g.uniform(.25, 1.) * (1 - .4 * abs(x / n - .5) * 2)
        f, o = g.uniform(60, 140), g.random() * 6
        pts = [(x + 9 * np.sin(y / f + o), y) for y in np.arange(0, end, 12)]
        c = np.array(tone) * g.uniform(.65, 1.2)
        if len(pts) > 1:
            d.line(pts, fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,), width=int(g.uniform(*thick)))
    return _small(im)


def skin(seed):
    """a hanging jug's skin: a leaf's veins, green below, dark red blots and a red lip"""
    g = np.random.default_rng(seed)
    src = Image.open(SCANS + '/potted_plant_02/colour.jpg').convert('RGB').crop((560, 520, 900, 860)).resize((D, D), Image.LANCZOS)
    a = np.asarray(src, float)
    l = (a @ [.3, .59, .11]) / 128
    yy, xx = np.mgrid[:D, :D] / D
    p = np.stack([np.cos(xx * 2 * np.pi) * 1.0, np.sin(xx * 2 * np.pi) * 1.0, yy * 5], -1)
    b = noise(p, .55, seed, 3)
    base = np.array([104, 116, 56])[None, None] * (1 - yy[..., None] * .25) + np.array([40, 6, -10]) * yy[..., None]
    red = np.array([92, 32, 28])
    m = step(.02, .16, b + .12 * (1 - yy))[..., None]
    c = (base * (1 - m) + red * m) * (.55 + .5 * l[..., None])
    lip = yy < .10
    c[lip] = (np.array([134, 40, 30]) * (.62 + .5 * (np.sin(xx * 2 * np.pi * 24) > 0)[..., None]))[lip]
    return np.dstack([np.clip(c * (1 + .08 * g.standard_normal((D, D)))[..., None], 0, 255), np.full((D, D), 255)]).astype(np.uint8)


def torch(seed):
    """torch ginger, which cooks in Borneo cut into their soup: a red cone of many scales on a bare stem"""
    g = np.random.default_rng(seed)
    n = D * 4
    im = Image.new('RGBA', (n, n))
    d = ImageDraw.Draw(im)
    for x, top, sz in ((.30, .34, .8), (.64, .06, 1.05), (.84, .52, .55)):
        x, y = x * n, top * n
        d.line([(n * (.5 + (x / n - .5) * .4), n), (x, y + 176 * sz)], fill=(80, 90, 48, 255), width=13)
        for k in range(8):                                     # scale over scale like an artichoke: the outer ones low and open, the inner ones closed round the tip
            f = k / 7
            w = 40 * sz * np.sin(np.pi * (.74 - .66 * f)) ** .9
            for j in range(8):
                u = j / 7 * 2 - 1
                px, py = x + u * w, y + 176 * sz * (1 - f) + 26 * sz * f + 10 * sz * abs(u)
                c = np.array([128, 34, 34]) * (.60 + .55 * (1 - abs(u + .2))) * g.uniform(.82, 1.12) + np.array([30, 16, 14]) * (1 - f)
                hh = 34 * sz * (1 - .3 * f)
                d.polygon([(px - 13 * sz, py), (px - 9 * sz + u * 7, py - hh * .7), (px + u * 12 * sz, py - hh), (px + 9 * sz + u * 7, py - hh * .7), (px + 13 * sz, py), (px, py + 8 * sz)], fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,))
    return _small(im)


def rings(seed):
    """a trunk sawn through: a ring for every wet season, one long crack from the middle, moss along the lower rim"""
    a = np.linspace(-1, 1, D * 4)
    x, y = np.meshgrid(a, a)
    p = np.stack([x, y], -1)
    r = np.hypot(x, y) * (1 + .05 * noise(p, 1.1, seed, 2)) + .03 * noise(p, .5, seed + 1, 2)
    grow = r * 15 + .8 * noise(np.stack([r * 6, 0 * r], -1), 1., seed + 2, 2)
    ring = .5 + .5 * np.sin(grow * 2 * np.pi)
    grain = noise(p * [1, 1], .035, seed + 3, 2)
    c = np.array([138, 98, 60]) * (.70 + .30 * ring + .10 * grain + .12 * noise(p, .7, seed + 4, 2))[..., None]
    c = np.where((r < .62)[..., None], c * [.86, .74, .64], c)     # the heart is darker
    ang = np.arctan2(y, x) - .9 - .5 * noise(p, .5, seed + 5, 2)
    c = np.where(((np.abs(ang) * r < .016 * (1.1 - r)) & (r < .86))[..., None], c * .35, c)
    c = np.where((r > .93)[..., None], np.array([66, 48, 34]) * (1 + .25 * grain)[..., None], c)
    c = np.where((y * .8 + .5 * noise(p, .5, seed + 6, 3) > .52)[..., None], np.array([62, 78, 36]) * (1 + .35 * grain)[..., None], c)
    return _small(np.dstack([np.clip(c, 0, 255), (r < 1.) * 255.]))


def fallen(seed):
    """big dead leaves flat on the ground"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = leaves_of('LeafSet018') + leaves_of('anthurium_botany_01', 0)[:3] + leaves_of('weed_plant_02')[:3]
    n = D * 4
    im = Image.new('RGBA', (n, n))
    for i in range(11):
        t = [(1.25, .80, .45), (1.3, .70, .42), (1.05, .86, .55), (.86, .9, .52)][g.integers(4)]
        m = leaves.tone(all_[g.integers(len(all_))], .55, g.uniform(.34, .62), t)
        c = np.array([.5 + (g.random() - .5) * .62, .5 + (g.random() - .5) * .62]) * n
        leaves.lay(im, m, c, g.random() * 6.28, n * g.uniform(.24, .36))
    return _small(im)


CELLS = {}


def sheet():
    """painted once: it takes a minute"""
    import hashlib
    import os
    src = open(__file__).read()
    f = '/tmp/rainforest_sheet_%s.npz' % hashlib.md5(src[src.index('# ---'):src.index('\nclass Leafage')].encode()).hexdigest()[:10]
    if os.path.exists(f):
        z = np.load(f, allow_pickle=True)
        CELLS.update(z['cells'].item())
        return z['a']
    a = _sheet()
    np.savez(f, a=a, cells=CELLS)
    return a


def _sheet():
    s = Sheet(8, 3, D)

    def put(name, i, j, rgba):
        s.paste(i, j, rgba)
        CELLS[name] = s.box(i, j)
    dark = (.84, 1., .66)
    put('crown0', 0, 0, heap([('island_tree_01', 0)], 1, 130, .150, (.40, 1.0), sat=.62, tint=(.88, 1.02, .70)))
    put('crown1', 1, 0, heap([('LeafSet022', 0), ('LeafSet018', 0)], 2, 120, .155, (.22, .56), sat=.60, tint=(.92, 1., .62)))
    put('crown2', 2, 0, heap([('anthurium_botany_01', 0), ('island_tree_01', 0)], 3, 130, .135, (.44, 1.0), sat=.60, tint=(.82, 1., .74)))
    put('vines', 3, 0, curtain(4, 'LeafSet023', 7, .13, (.26, .55), .62, (.86, 1., .62)))
    put('fern', 4, 0, lone_leaf('fern_02', 0, sat=.72, bright=1.15, tint=(.90, 1.02, .62), wide=2.2))
    put('treefern', 5, 0, feather(6, 'fern_02', 0, 21, .40, .95, (.62, 1.25), .72, (.86, 1.02, .62), taper=(.55, 1., .22), thin=1.7))
    put('ear', 6, 0, lone_leaf('potted_plant_02', 0, sat=.62, bright=.46, tint=(.86, 1., .68), wide=1.05))
    put('pleated', 7, 0, lone_leaf('calathea_orbifolia_01', 0, sat=.68, bright=1.0, tint=(.86, 1.02, .66)))
    put('fan', 0, 1, fan(7))
    put('banana', 1, 1, lone_leaf('LeafSet018', 1, sat=.66, bright=.50, tint=(.80, 1., .60), wide=1.25))
    put('strap', 2, 1, lone_leaf('LeafSet018', 0, sat=.62, bright=.46, tint=(.86, 1., .58), wide=.62))
    put('palmate', 3, 1, heap([('pachira_aquatica_01', 0)], 9, 13, .46, (.55, 1.05), .34, .68, (.88, 1., .68)))
    put('seedlings', 4, 1, shoots(10, [('LeafSet022', 0), ('island_tree_01', 0)], 8, .17, (.52, .95), .60, dark))
    put('sedge', 5, 1, lone_leaf('LeafSet013', 0))
    put('creeper', 6, 1, heap([('LeafSet004', 180), ('LeafSet023', 90)], 12, 62, .16, (.30, .85), .44, .62, (.86, 1., .66), hang=.8))
    put('rings', 7, 1, rings(13))
    put('feather', 0, 2, feather(14, 'LeafSet013', 0, 23, .42, .80, (.46, .92), .78, (.78, 1., .58), taper=(.6, 1., .42)))
    put('skin', 1, 2, skin(15))
    put('torch', 2, 2, torch(16))
    put('fallen', 3, 2, fallen(17))
    put('threads', 4, 2, threads(18, (96, 78, 56)))
    put('moss', 5, 2, threads(19, (84, 100, 48), 60, .95, (5, 14)))
    put('dark', 6, 2, heap([('island_tree_01', 0)], 20, 64, .22, (.62, 1.2), .39, .62, (.84, 1.02, .66), hang=.3))
    # waterside grass, drawn blade by blade: no scan of it here
    from plants import grass_tuft
    s.cell(5, 1, grass_tuft([(58, 78, 34), (48, 66, 30), (70, 92, 40), (44, 60, 32)], 30, .95, .42, wide=2))
    s.cell(7, 2, grass_tuft([(66, 84, 38), (50, 68, 32), (80, 98, 46)], 22, .5, .7, wide=1))
    CELLS['blades'] = s.box(7, 2)
    return s.done()


# ------------------------------------------------------------ leaves with a bend in them
class Leafage:
    def __init__(self):
        self.p, self.k = [], 0

    def leaf(self, foot, way, long, wide, box, droop=.8, parts=3, fold=.18, roll=0., open_=(.5, 1.), sway=(.0, 1.), stem=0.):
        """a leaf or a frond from its foot along `way`, bending down on its way; fold: how far its rims stand over the rib. stem: a bare stalk first"""
        foot, way = np.asarray(foot, float), unit(np.asarray(way, float))
        side = np.cross(way, [0, 1., 0])
        side = unit(side) if np.linalg.norm(side) > .05 else np.array([1., 0, 0])
        c, s = np.cos(roll), np.sin(roll)
        u0, v0, u1, v1 = box
        p, w = foot.copy(), way.copy()
        rows = []
        for i in range(parts + 1):
            f = i / parts
            up = unit(np.cross(side, w))
            e = side * c + up * s
            rows.append((p.copy(), e, up, f))
            w = unit(w + np.array([0, -droop / parts * (1.2 + .6 * f), 0]))
            p = p + w * long / parts
        v, n, uv, col, t = [], [], [], [], []
        for q, e, up, f in rows:
            for x in ((-1, 0, 1) if fold else (-1, 1)):
                v.append(q + e * x * wide / 2 + up * fold * wide * .5 * abs(x))
                n.append(unit(up * 1.0 + np.array([0, .6, 0]) + e * x * .35))
                uv.append([u0 + (u1 - u0) * (x * .5 + .5), v1 + (v0 - v1) * f])
                col.append([open_[0] + (open_[1] - open_[0]) * f, sway[0] + (sway[1] - sway[0]) * f, f, 1])
        m = 3 if fold else 2
        for i in range(parts):
            for j in range(m - 1):
                a = i * m + j
                t += [[a, a + 1, a + m + 1], [a, a + m + 1, a + m]]
        self.p.append((np.array(v), np.array(n), np.array(uv), np.array(col, float), np.array(t) + self.k))
        self.k += len(v)

    def card(self, at, right, up, box, face=None, col=(.7, .3, 0, 1), top=None):
        c = Cards()
        c.add(at, right, up, box, face, col, top)
        v, n, uv, cc, t = c.got()
        self.p.append((v, n, uv, cc, t + self.k))
        self.k += len(v)

    def raw(self, v, n, uv, c, t):
        self.p.append((v, n, uv, c, t + self.k))
        self.k += len(v)

    def got(self):
        """v, n, t, c, uv: as Land.shape wants them"""
        v, n, uv, c, t = (np.concatenate(x) for x in zip(*self.p))
        return v, n, t, c, uv


def ring(l, g, many, foot, long, wide, box, up=(.5, 1.1), droop=1., parts=3, start=0., fold=.18, **k):
    """leaves all round. up: how steeply the outer and the inner ones stand"""
    for i in range(many):
        a = start + i * 2.39996 + g.normal(0, .12)
        f = i / max(many - 1, 1)
        e = up[0] + (up[1] - up[0]) * f + g.normal(0, .06)
        d = np.array([np.cos(a) * np.cos(e), np.sin(e), np.sin(a) * np.cos(e)])
        s = g.uniform(.82, 1.12)
        l.leaf(np.asarray(foot) + d * [.04, 0, .04], d, long * s, wide * s, box if isinstance(box, tuple) else box[g.integers(len(box))], droop * g.uniform(.8, 1.2), parts, fold, g.normal(0, .15), **k)


def stalked(l, g, many, high, size, box, wide=1., spread=.55, parts=2, tone=(.55, 1.)):
    """big leaves on long bare stalks (elephant ears, fan palms). The stalks are thin strips"""
    u0, v0, u1, v1 = CELLS['threads']
    for i in range(many):
        a = i * 2.39996 + g.normal(0, .2)
        h = high * g.uniform(.55, 1.05)
        o = np.array([np.cos(a), 0, np.sin(a)])
        top = o * h * spread * g.uniform(.7, 1.1) + np.array([0, h, 0])
        mid = top * .5 + np.array([0, h * .12, 0]) - o * h * .06
        e = np.cross(o, [0, 1., 0]) * .014 * (1 + size)
        um = (u0 + u1) / 2
        for p, q in ((np.zeros(3) + o * .03, mid), (mid, top)):
            v = np.stack([p - e, p + e, q + e, q - e])
            l.raw(v, np.tile([0, .8, .6], (4, 1)), np.array([[um, v0 + .004]] * 4), np.array([[.6, .1 * (k > 1), .5, 1] for k in range(4)], float), np.array([[0, 1, 2], [0, 2, 3]]))
        s = size * g.uniform(.75, 1.15)
        way = unit(o * 1. + [0, g.uniform(-.25, .25), 0])
        l.leaf(top - way * s * .22 + [0, .02, 0], way, s, s * wide, box, .9, parts, .16, g.normal(0, .3), open_=tone, sway=(.5, 1.))


# ------------------------------------------------------------ giants
def giant(seed, tall, r, wings, reach, high, fork, bark, limbs=5, crown=11., heaps=8, cards=6, card=5.4, boxes=None, thick=.17, lean=.02, mossy=.5):
    """a forest giant: wings: how many roots stand out from its foot like walls, reach: how far they go, high: how high they climb up the trunk.
    fork: where its first bough is, crown: how wide its crown reaches from the middle. Gives its fine shape, two plainer ones and its leaves"""
    g = np.random.default_rng(seed)
    a0 = np.sort((np.arange(wings) + g.uniform(-.30, .30, wings)) / wings * 2 * np.pi)
    ln = reach * g.uniform(.72, 1.12, wings)
    hi = high * g.uniform(.70, 1.15, wings)
    bend = g.normal(0, .16, wings)
    top = np.array([g.normal(0, lean) * tall, tall, g.normal(0, lean) * tall])
    mid = lambda y: top * np.clip(np.asarray(y) / tall, 0, 1)[..., None] ** 1.6 * [1, 0, 1]
    r_at = lambda y: r * (.62 + .38 * np.exp(-np.maximum(y, 0) / (high * 1.6))) * (1 - .30 * np.clip(y / tall, 0, 1))
    cut_y = high * 1.45

    def f(p):
        q = p - mid(p[..., 1])
        x, y, z = q[..., 0], p[..., 1], q[..., 2]
        rho = np.hypot(x, z) + 1e-6
        o = rho - r_at(y)
        for a, L, H, b in zip(a0, ln, hi, bend):
            k = np.clip(rho / L, 0, 1.3)
            w = a + b * np.sin(k * 2.6) * k                    # it winds a little on its way out
            across = x * -np.sin(w) + z * np.cos(w)
            along = x * np.cos(w) + z * np.sin(w)
            crest = H * np.maximum(1 - k, 0) ** 1.55 * (1 + .10 * np.sin(k * 9 + a * 7)) + .16
            th = thick * (.55 + .75 * k ** 2 + .9 * np.maximum(1 - y / (H * .7 + .1), 0) * .35)
            e = np.maximum(np.maximum(np.abs(across) - th * .5, (y - crest) * .55), np.maximum(-along + .1, along - L))
            h = np.clip(.5 + .5 * (o - e) / .30, 0, 1)
            o = o + (e - o) * h - .30 * h * (1 - h)
        return o + .035 * noise(p * [1, .22, 1], .5, seed, 2, kind='lump') + .05 * noise(p, 1.3, seed + 3, 2)
    b = reach * 1.16 + .2
    v, n, t = carve(f, (-b, -.7, -b), (b, cut_y, b), .105, .012)
    keep = ~((v[t][:, :, 1] > cut_y - .16).all(1))
    t = t[keep]
    ao = nooks(f, v, n, 1.3, 4)
    green = step(.25, .75, .55 * n[:, 1] + .55 * noise(v, .9, seed + 7, 3) + .30 * step(2.6, .2, v[:, 1])) * mossy * 1.35
    c = np.stack([.30 + .70 * ao, green, 0 * ao, 0 * ao + 1], 1)
    out = []
    ys = np.concatenate([[cut_y - .35], np.linspace(cut_y + 3, fork, 4), [fork + (tall - fork) * .45, tall * .93]])
    for off, sides in ((.02, 11), (.07, 8), (.22, 6)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        tv, tn, tt = tube(mid(ys) + np.stack([0 * ys, ys, 0 * ys], 1), r_at(ys) * np.interp(ys, [fork, tall], [1, .35]), sides)
        tc = np.stack([np.full(len(tv), .92), step(.1, .5, noise(tv, 2.2, seed + 8, 2)) * mossy * .8 * step(26, 8, tv[:, 1]), 0 * tv[:, 0], 0 * tv[:, 0] + 1], 1)
        parts = [(v2, n2, t2, c2), (tv, tn, tt, tc)]
        out.append(parts)
    hp = []
    for i in range(limbs):
        a = i * 2.39996 + g.random()
        y0 = fork + (tall - fork) * (.02 + .5 * i / limbs)
        e = np.array([np.cos(a), 0, np.sin(a)])
        end = mid(y0) + e * crown * g.uniform(.52, .80) + [0, y0 + (tall - fork) * g.uniform(.38, .62), 0]
        st = mid(y0) + [0, y0, 0]
        m = st * .55 + end * .45 + [0, -.05 * tall * .2, 0]
        for q, (parts, sides) in enumerate(zip(out, (6, 5, 4))):
            tv, tn, tt = tube(curve([st, m, end], 3.6 if q == 0 else 6), np.linspace(r * .36, r * .10, len(curve([st, m, end], 3.6 if q == 0 else 6))), sides)
            parts.append((tv, tn, tt, np.tile([.75, .15, 0, 1.], (len(tv), 1))))
        hp.append(end)
    hp += [mid(tall * .97) + [0, tall * .97, 0]]
    while len(hp) < heaps:
        a = len(hp) * 2.39996 + .8
        hp.append(mid(tall * .9) + np.array([np.cos(a) * crown * .52, fork + (tall - fork) * g.uniform(.55, .95), np.sin(a) * crown * .52]))
    trunk = [join(*parts) for parts in out]
    leaf = []
    for share, big in ((1., 1.), (.55, 1.35), (.3, 1.8)):
        k = Cards()
        g2 = np.random.default_rng(seed + 50)
        for h in hp:
            many = max(2, int(round(cards * share)))
            for j in range(many):
                a, y = j * 2.39996 + g2.random(), g2.uniform(-.35, .8)
                o = np.array([np.cos(a), 0, np.sin(a)]) * np.sqrt(max(1 - y * y, 0))
                at = h + np.array([o[0] * crown * .30, y * crown * .15, o[2] * crown * .30]) * g2.uniform(.5, 1.1)
                out_ = unit(o * .6 + [0, .9 + .4 * y, 0])
                tilt = unit(out_ + g2.normal(0, .42, 3))       # a tray of leaves that lies more than it stands: from below one looks up into it
                e = unit(np.cross(tilt, g2.normal(0, 1, 3)))
                w = np.cross(tilt, e)
                s = card * big * g2.uniform(.75, 1.2) * .5
                k.add(at - w * s, e * s, w * s * 2, boxes[g2.integers(len(boxes))], face=unit(out_ + [0, .3, 0]), col=(np.clip(.62 + .38 * y, .3, 1), .7, 0, 1))
        lv, ln_, luv, lc, lt = k.got()
        leaf.append((lv, ln_, lt, lc, luv))
    return dict(trunk=trunk, leaves=leaf, tall=tall, wide=crown * 2, f=f)


def slim(seed, tall, r, crown, boxes, heaps=4, cards=4, card=3., stilts=0, stilt=2.2, bend=.05, lift=.62):
    """a tree in the shade of the big ones: a thin bent trunk with a few trays of leaves. stilts: it stands on so many legs, `stilt` metres over the ground"""
    g = np.random.default_rng(seed)
    a = g.random() * 6.28
    side = np.array([np.cos(a), 0, np.sin(a)])
    line = lambda k: side * tall * bend * np.sin(np.asarray(k) * 2.4)[..., None] + np.array([0, tall, 0]) * np.asarray(k)[..., None]
    out = []
    for n_, s_ in ((8, 6), (4, 4), (3, 3)):
        k = np.linspace(stilt / tall if stilts else -.02, .97, n_)
        tv, tn, tt = tube(line(k), r * (1.12 - .72 * k) * (1 + .7 * np.exp(-k * tall / .5) * (not stilts)), s_)
        parts = [(tv, tn, tt, np.stack([np.full(len(tv), .9), .55 * step(0, .4, noise(tv, 1.1, seed, 2)), 0 * tv[:, 0], 0 * tv[:, 0] + 1], 1))]
        g2 = np.random.default_rng(seed + 9)
        for i in range(stilts):
            b = 2 * np.pi * (i + g2.uniform(-.25, .25)) / stilts
            o = np.array([np.cos(b), 0, np.sin(b)])
            y = stilt * g2.uniform(.75, 1.25)
            w = stilt * g2.uniform(.40, .62)
            pts = curve([line(np.array([y / tall]))[0], line(np.array([y / tall]))[0] + o * w * .55 - [0, y * .16, 0], o * w * .92 + [0, y * .38, 0], o * w * 1.05 - [0, .25, 0]], [.4, .8, 1.3][len(out)])
            v_, n__, t_ = tube(pts, np.linspace(r * .50, r * .34, len(pts)), [5, 4, 3][len(out)])
            parts.append((v_, n__, t_, np.tile([.8, .3, 0, 1.], (len(v_), 1))))
        out.append(join(*parts))
    leaf = []
    for share, big in ((1., 1.), (.6, 1.3), (.4, 1.6)):
        k = Cards()
        g2 = np.random.default_rng(seed + 50)
        for i in range(heaps):
            f = lift + (1 - lift) * (i + .5) / heaps
            b = i * 2.39996 + g2.random()
            h = line(np.array([f]))[0] + np.array([np.cos(b), .12, np.sin(b)]) * crown * (.62 * (1 - .55 * (f - lift) / (1 - lift)))
            for j in range(max(1, int(round(cards * share)))):
                y = g2.uniform(-.2, .6)
                c = j * 2.39996 + g2.random()
                o = np.array([np.cos(c), 0, np.sin(c)])
                at = h + o * crown * .30 * g2.uniform(.3, 1) + [0, y * crown * .22, 0]
                tilt = unit(np.array([0, 1., 0]) + o * .35 + g2.normal(0, .3, 3))
                e = unit(np.cross(tilt, g2.normal(0, 1, 3)))
                w = np.cross(tilt, e)
                s = card * big * g2.uniform(.75, 1.2) * .5
                k.add(at - w * s, e * s, w * s * 2, boxes[g2.integers(len(boxes))], face=unit(tilt + [0, .4, 0]), col=(np.clip(.7 + .3 * y, .35, 1), .8, 0, 1))
        lv, ln_, luv, lc, lt = k.got()
        leaf.append((lv, ln_, lt, lc, luv))
    return dict(trunk=out, leaves=leaf, tall=tall, wide=crown * 2)


# ------------------------------------------------------------ small strange things
def jug(high=.34, wide=.20, sides=9):
    """a leaf that has turned into a jug with a lid and catches rain (Nepenthes rajah, Borneo): wide belly, wide mouth. Its foot hangs at (0, 0, 0)"""
    prof = [(0, .02), (.06, .55), (.22, .92), (.45, 1.), (.68, .88), (.86, .80), (.94, .98), (1., 1.02), (.98, .80), (.80, .62)]
    v, n, uv, c, t = [], [], [], [], []
    for i, (y, r) in enumerate(prof):
        for j in range(sides + 1):
            a = 2 * np.pi * j / sides
            tilt = .12 * y * np.sin(a)
            v.append([np.cos(a) * r * wide / 2, (y + tilt * .6) * high, np.sin(a) * r * wide / 2])
            n.append(unit(np.array([np.cos(a), .15 if i < 8 else -.4, np.sin(a)]) * (1 if i < 8 else -1)))
            uv.append([j / sides, 1 - min(y, 1) if i < 8 else .02 + .4 * (i - 7)])
            c.append([.95 if i < 8 else .35 - .15 * (i - 8), 0, y, 1])
    m = sides + 1
    for i in range(len(prof) - 1):
        for j in range(sides):
            a = i * m + j
            t += [[a, a + 1, a + m + 1], [a, a + m + 1, a + m]]
    lid = []
    for j in range(7):                                         # the lid stands behind the mouth, half open, like a pot's
        a = np.pi * 2 * j / 6
        lid.append([np.cos(a) * wide * .46, high * 1.10 + (.5 - .5 * np.sin(a)) * wide * .10 + (np.sin(a) + 1) * wide * -.10 + .10 * wide, np.sin(a) * wide * .46 - wide * .10])
    k = len(v)
    v += [[0, high * 1.17, -wide * .12]] + lid[:6]
    n += [[0, 1, 0]] * 7
    uv += [[.5, .72]] + [[.5 + .3 * np.cos(np.pi * 2 * j / 6), .72 + .16 * np.sin(np.pi * 2 * j / 6)] for j in range(6)]
    c += [[1, 0, 1, 1]] * 7
    t += [[k, k + 1 + j, k + 1 + (j + 1) % 6] for j in range(6)]
    # what holds the lid
    b = k + 7
    v += [[-.02, high * .97, -wide * .50], [.02, high * .97, -wide * .50], [.02, high * 1.13, -wide * .52], [-.02, high * 1.13, -wide * .52]]
    n += [[0, 0, -1]] * 4
    uv += [[.5, .3]] * 4
    c += [[.8, 0, 1, 1]] * 4
    t += [[b, b + 1, b + 2], [b, b + 2, b + 3]]
    return np.array(v, float), np.array(n, float), np.array(uv, float), np.array(c, float), np.array(t)


def caps(seed, many=9, spread=.22, r=(.03, .075), high=(.05, .16), plain=False):
    """a troop of mushrooms with thin stems: flat umbrellas, never pointed"""
    g = np.random.default_rng(seed)
    parts = []
    for i in range(many):
        a, d = i * 2.39996, spread * np.sqrt((i + .5) / many)
        x, z = np.cos(a) * d, np.sin(a) * d
        q, h = g.uniform(*r), g.uniform(*high)
        lean = g.normal(0, .02, 2)
        v = [[x, h + q * .42, z]]
        n = [[0, 1, 0]]
        s = 5 if plain else 7
        for f, y, up in ((1., .02, .5), (.55, -.02, -.8)) if plain else ((.62, .33, .8), (1., .02, .35), (.55, -.02, -.8)):
            for j in range(s):
                b = 2 * np.pi * j / s
                v.append([x + lean[0] + np.cos(b) * q * f, h + q * y, z + lean[1] + np.sin(b) * q * f])
                n.append(unit(np.array([np.cos(b) * (1 - abs(up)), up, np.sin(b) * (1 - abs(up))])))
        t = [[0, 1 + (j + 1) % s, 1 + j] for j in range(s)]
        for k in range(1 if plain else 2):
            for j in range(s):
                a_, b_ = 1 + k * s + j, 1 + k * s + (j + 1) % s
                t += [[a_, b_, b_ + s], [a_, b_ + s, a_ + s]]
        m = len(v)
        for y in (-.03, h):
            for j in range(4):
                b = 2 * np.pi * j / 4
                v.append([x + np.cos(b) * q * .16, y, z + np.sin(b) * q * .16])
                n.append([np.cos(b), 0, np.sin(b)])
        for j in range(4):
            a_, b_ = m + j, m + (j + 1) % 4
            t += [[a_, b_ + 4, b_], [a_, a_ + 4, b_ + 4]]
        v, n = np.array(v), np.array(n, float)
        c = np.ones((len(v), 4))
        c[:, 0] = np.where(n[:, 1] < -.3, .45, 1)
        c[m:, 0] = .6
        t = np.array(t)
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        bad = (w * n[t].mean(1)).sum(1) < 0
        t[bad] = t[bad][:, ::-1]
        parts.append((v, n, t, c))
    return join(*parts)


def shelves(seed, many=5):
    """bracket mushrooms that stand out from a trunk like plates on a wall (towards +z)"""
    g = np.random.default_rng(seed)
    parts = []
    for i in range(many):
        w, y, x = g.uniform(.10, .22), i * g.uniform(.10, .16), g.normal(0, .09)
        s = 6
        v, n = [[x, y + .02, 0]], [[0, 1, 0]]
        for k, (f, h, up) in enumerate(((1., 0, .5), (.8, -.035, -.7))):
            for j in range(s):
                a = np.pi * j / (s - 1)
                v.append([x + np.cos(a) * w * f, y + h, np.sin(a) * w * f])
                n.append(unit(np.array([np.cos(a) * .5, up, np.sin(a) * .5])))
        t = [[0, 1 + j + 1, 1 + j] for j in range(s - 1)] + [q for j in range(s - 1) for q in ([1 + j, 2 + j, 2 + j + s], [1 + j, 2 + j + s, 1 + j + s])]
        v, n, t = np.array(v), np.array(n, float), np.array(t)
        q = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        bad = (q * n[t].mean(1)).sum(1) < 0
        t[bad] = t[bad][:, ::-1]
        c = np.ones((len(v), 4))
        c[:, 0] = np.where(n[:, 1] < 0, .45, 1.)
        parts.append((v, n, t, c))
    return join(*parts)
