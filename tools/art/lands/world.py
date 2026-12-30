"""All finished lands on one big map, to try how it feels to go from one to the next: every land stands there as it was built, and between them lie squares made of both neighbours.
Only a test: PLAN is thrown away when the real map comes, the rest is not. Read by game/lands/realm.gd.

    LANDS_KEEP=~/.cache/world/keep python3 snow.py      once for every land: its tables, which are not in its pictures
    python3 world.py plan                               map.png in ~/.cache/world: heights, whose ground, roads (20 s)
    python3 world.py [far] [squares] [X_Z ...]          everything, or only these parts

x and z in metres, a square goes from 512 x to 512 (x + 1). A land's own (0, 0, 0) lies in the middle of its square; it is never turned, because its shade is painted."""
import json
import os
import struct
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

import country
from country import Country, HALO, at, inner, skirt
from landbuild import GAME, GLB_IMPORT, Land
from landkit import FAR, N, NEAR, few, noise, shade_pictures, shade_top, sky_seen, slope_picture, table

KEEP = os.path.expanduser('~/.cache/world/keep/')
CACHE = os.path.expanduser('~/.cache/world/')
WORLD = 8192.
M = 2049                                                       # points of the world's table: every 4 m
# west to east, north to south. '': sea in the west, mountains in the east. forest: where the camp and the village belong; until then a border like all others
PLAN = [['cliffs', 'pine', 'snow', 'volcanic', ''],
        ['', 'autumn', 'green', 'caves', 'steppe'],
        ['', 'terraces', 'forest', 'meadow', 'canyon'],
        ['', 'towers', 'bloom', 'sunny', 'salt'],
        ['beach', 'rainforest', 'marsh', 'savanna', 'desert']]
DRY = ('rainforest',)                                          # its water lies in a hollow of its own, not at the edge
SEA = ('cliffs', 'beach')                                      # these lie at the sea: never lifted
ROOM = dict(green=(180, 60), desert=(150, 60))                    # so many metres beyond its square (x, z) a land's own shape goes on untouched
WALLS = dict(green=9, desert=5)                               # lands whose rock walls stand before the ground: so many cells it steps back
WAYS = dict(volcanic=3, desert=3, salt=-1, terraces=1, towers=1, caves=1)                     # which channel of `lies` is the trodden way, if not the first
# what may go on growing beyond a land's edge: everything that stands there more than eight times, but not these
NOT = ('prints', 'hall', 'home', 'bridge', 'mashoof', 'loaded', 'tarada', 'buffalo', 'yard', 'stage', 'log', 'pole', 'tunnel', 'hurdle', 'slabs', 'gourd', 'seam', 'swims', 'pads', 'crab', 'fish', 'boat', 'stake', 'lamp',
       'net', 'rope', 'wall', 'cock', 'hedge', 'sheaf', 'stack', 'fence', 'post', 'glow', 'drop', 'column', 'hangs', 'cling', 'ivy', 'ladder', 'jar', 'basket', 'raft', 'hut', 'house', 'on_', 'gate', 'nests', 'sleeve', 'ropes', 'beards', 'shelves', 'boards', 'roof', 'sails', 'coral', 'stag0', 'stag1', 'weed', 'mussel', 'shell', 'bit',
       'heap', 'swing', 'cork', 'crop')

lands = {}


class Known:
    """a finished land: its tables, its plants, where it lies"""

    def __init__(self, name, col, row):
        self.name, self.square = name, (2 * (col - 2), 2 * (row - 2))
        self.middle = np.array([(self.square[0] + .5) * NEAR, (self.square[1] + .5) * NEAR])
        self.high = 0.
        z = np.load(KEEP + name + '.npz')
        self.far, self.near, self.top_far, self.top_near = (z[k] for k in ('far', 'near', 'top_far', 'top_near'))
        self.lies = z['lies_near']
        self.told = json.load(open(os.path.join(GAME, name, 'places.json')))
        self.line = np.array(self.told.get('line') or np.zeros((0, 3)), float)
        self.water = self.told.get('water')
        self.room = np.array(ROOM.get(name, (0, 0)), float)
        self.k = 0
        if name in WALLS:                                      # beyond its square the ground climbs behind the rock and not through it: it steps back
            q = np.abs(table(FAR, len(self.far))).max(-1)
            back = ndimage.grey_erosion(self.far, footprint=np.hypot(*np.mgrid[-WALLS[name]:WALLS[name] + 1, -WALLS[name]:WALLS[name] + 1]) <= WALLS[name])
            self.far = np.where(q > NEAR / 2 + 1, back, self.far)

    def off(self, p, room=True):
        """how far places are from its square"""
        q = np.abs(np.asarray(p, float) - self.middle) - NEAR / 2 - (self.room if room else 0)
        return np.linalg.norm(np.maximum(q, 0), axis=-1)

    def height(self, p):
        q = np.asarray(p, float) - self.middle
        return at(self.far, q, wide=FAR) + self.high


def read():
    for row, r in enumerate(PLAN):
        for col, n in enumerate(r):
            if n and n != 'forest' and os.path.exists(KEEP + n + '.npz') and os.path.exists(os.path.join(GAME, n, 'places.json')):
                lands[n] = Known(n, col, row)
    for k, n in enumerate(sorted(lands)):
        lands[n].k = k + 1
    # how high each lies: neighbours should agree halfway
    names = [n for n in lands if n not in SEA]
    a, b = [], []
    for i, n in enumerate(names):
        for m in lands:
            d = lands[m].middle - lands[n].middle
            if m != n and np.abs(d).sum() < 1500:
                g = np.linspace(-200, 200, 21)
                mid = (lands[m].middle + lands[n].middle) / 2
                p = mid + g[:, None] * np.array([abs(d[1]), abs(d[0])]) / np.linalg.norm(d)
                e = np.median(lands[n].height(p)) - np.median(lands[m].height(p))
                e = np.clip(e, -60, 60)
                w = np.zeros(len(names))
                w[i] = 1
                if m in names:
                    w[names.index(m)] = -1
                a.append(w), b.append(-e)
        w = np.zeros(len(names))
        w[i] = .35
        a.append(w), b.append(.35 * 14.)
    o = np.linalg.lstsq(np.array(a), np.array(b), rcond=None)[0]
    for n, h in zip(names, o):
        lands[n].high = float(np.round(max(h, 3. - min(lands[n].near.min(), lands[n].water or 1e9)), 2))


def bent(p, seed):
    """a slow wandering, about -1 to 1"""
    return noise(np.concatenate([p, np.full(p.shape[:-1] + (1,), 7. * seed)], -1).reshape(-1, 3), 170., seed, 3).reshape(p.shape[:-1])


def nearness(p):
    """how far each place is from each land, wandering, so that no border is a straight line. Close to a land's edge it is always its own"""
    out = []
    for n, l in lands.items():
        d = l.off(p)
        out.append(d + bent(p, l.k) * 70. * np.clip(d / 120., 0, 1) + noise(np.concatenate([p, np.full(p.shape[:-1] + (1,), 3. * l.k)], -1).reshape(-1, 3), 24., l.k + 40, 2).reshape(d.shape) * 16. * np.clip(d / 60., 0, 1))
    return np.maximum(np.stack(out), 0.)


def whose(p):
    d = nearness(p)
    return np.array([l.k for l in lands.values()])[d.argmin(0)]


def sea_off(p):
    """how far from the open sea in the west (below 0: in it). Coast lands bring their own"""
    d = np.full(p.shape[:-1], 1e9)
    for row, r in enumerate(PLAN):
        if not r[0]:
            z = np.abs(p[..., 1] - (2 * (row - 2) + .5) * NEAR) - 520
            d = np.minimum(d, np.hypot(np.maximum(p[..., 0] + 1500 + bent(p, 77) * 60, 0), np.maximum(z, 0)))
    return d


def land_heights(p):
    """the land without roads"""
    d = np.maximum(np.stack([l.off(p) for l in lands.values()]) + np.stack([bent(p, l.k) * 40. * np.clip(l.off(p) / 120., 0, 1) for l in lands.values()]), 0)
    w = 1. / (d + 6.) ** 3
    least = d.min(0)                                           # far from all squares a land's mountains must not be half its neighbour's plain
    w *= np.exp(-(d - least) / 140. * np.clip((least - 150.) / 300., 0, 1))
    west = np.clip((p[..., 0] + 1760. + bent(p, 78) * 60.) / 260., 0, 1)      # out there is only sea and what the coast lands bring
    w *= np.stack([np.ones(west.shape) if n in SEA else np.maximum(west, l.off(p) < 1e-6) for n, l in lands.items()])
    s = sea_off(p)
    h = np.stack([l.height(p) for l in lands.values()])
    w_sea = 1. / (s + 6.) ** 3 * .8
    w_sea = np.where(d.min(0) < 1e-6, 0, w_sea)
    out = ((w * h).sum(0) + w_sea * -9.) / (w.sum(0) + w_sea)
    # water stays within its land: a little way beyond the edge the ground lies higher than it
    for l in lands.values():
        if l.water is not None and l.name not in SEA + DRY:
            o = l.off(p, False)
            floor = l.water + l.high + np.clip((o - 6.) / 34., 0, 1) * 1.9 - 6. * (1 - np.clip(o / 30., 0, 1)) - 120. * np.clip((o - 70.) / 160., 0, 1)
            out = np.where(o > 0, out + np.maximum(floor - out, 0) * np.clip(o / 24., 0, 1), out)
    return out


# ------------------------------------------------------------ roads
def ends(l):
    """where its way leaves its square: ('N' or 'S' ..., place)"""
    out = {}
    if len(l.line):
        for e, q in ((l.line[0], l.line[1:]), (l.line[-1], l.line[::-1][1:])):
            if np.abs(e[[0, 2]]).max() < 210:
                continue
            i = np.flatnonzero((np.abs(l.line[:, [0, 2]]) <= 256).all(1))
            p = l.line[i[0] if e is l.line[0] or (e == l.line[0]).all() else i[-1]][[0, 2]]
            side = 'WE'[int(p[0] > 0)] if abs(p[0]) > abs(p[1]) else 'NS'[int(p[1] > 0)]
            p = p.copy()
            p[0 if side in 'WE' else 1] = 256. * np.sign(p[0 if side in 'WE' else 1])
            out[side] = p + l.middle
    return out


def roads(h):
    """cheapest ways over the land from end to end, and west to east from one of them to the next. h: table of heights every 8 m"""
    n = h.shape[0]
    c = WORLD / (n - 1)
    p = table(WORLD, n)
    shut = np.min([l.off(p, False) for l in lands.values()], 0) < 14
    shut |= h < 1.2
    h = ndimage.gaussian_filter(h, 1.6)
    for l in lands.values():
        if l.water is not None:
            shut |= (l.off(p, False) < 60) & (h < l.water + l.high + 1.)
    where = lambda q: tuple(np.round((np.asarray(q)[::-1] / WORLD + .5) * (n - 1)).astype(int))
    gates, starts = {}, []
    out_of = dict(N=(0, -1), S=(0, 1), W=(-1, 0), E=(1, 0))
    for m, l in lands.items():
        for side, q in ends(l).items():
            v = np.array(out_of[side], float)
            for t in np.arange(0, 40, 4.):                     # straight out of the land
                j, i = where(q + v * t)
                shut[j - 1:j + 2, i - 1:i + 2] = False
            gates[(m, side)] = q
    i, j = np.meshgrid(np.arange(n), np.arange(n))
    a, b, w = [], [], []
    for dx, dz in ((1, 0), (0, 1), (1, 1), (1, -1), (2, 1), (1, 2), (2, -1), (1, -2)):
        x, z = i + dx, j + dz
        ok = (x >= 0) & (x < n) & (z >= 0) & (z < n)
        ok[ok] &= ~shut[j[ok], i[ok]] & ~shut[z[ok], x[ok]]
        u, v = j[ok] * n + i[ok], z[ok] * n + x[ok]
        far = np.hypot(dx, dz) * c
        s = np.abs(h.ravel()[u] - h.ravel()[v]) / far
        a.append(u), b.append(v), w.append(far * (1 + (s / .07) ** 2))
    g = coo_matrix((np.concatenate(w), (np.concatenate(a), np.concatenate(b))), shape=(n * n, n * n)).tocsr()

    def path(s, e):
        d, back = dijkstra(g, directed=False, indices=s, return_predecessors=True, limit=60000)
        if not np.isfinite(d[e]):
            return None
        q = [e]
        while q[-1] != s:
            q.append(back[q[-1]])
        q = np.array(q[::-1])
        return np.stack([(q % n) * c - WORLD / 2, (q // n) * c - WORLD / 2], 1)
    node = lambda q: where(q)[0] * n + where(q)[1]
    free = np.flatnonzero(~shut)
    tree = cKDTree(np.stack([(free % n) * c - WORLD / 2, (free // n) * c - WORLD / 2], 1))

    def smooth(q, head=None, tail=None):
        if head is not None:
            q = np.concatenate([[head], q[1:]])
        if tail is not None:
            q = np.concatenate([q[:-1], [tail]])
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
        t = np.arange(0, s[-1], 2.)
        q = np.stack([np.interp(t, s, q[:, k]) for k in (0, 1)], 1)
        long = len(q)
        r = np.stack([ndimage.gaussian_filter1d(q[:, k], 9., mode='nearest') for k in (0, 1)], 1)
        e = np.clip(np.minimum(np.arange(long), np.arange(long)[::-1]) / 14., 0, 1)[:, None]
        return q * (1 - e) + r * e
    out = []
    hubs = {}
    for col in range(5):                                       # north to south, and in the middle of each a place where the ways cross
        for row in range(-1, 5):
            up = PLAN[row][col] if row >= 0 else ''
            low = PLAN[row + 1][col] if row < 4 else ''
            s, e = gates.get((up, 'S')), gates.get((low, 'N'))
            mid = np.array([(2 * (col - 2) + .5) * NEAR, (2 * (row - 2) + 1.5) * NEAR])
            if s is not None and e is not None:
                q = path(node(s), node(e))
                if q is not None:
                    q = smooth(q, s, e)
                    out.append(q)
                    hubs[(col, row)] = q[np.abs(q[:, 1] - mid[1]).argmin()]
                    continue
            if row in (-1, 4) or not (up or low):
                continue
            at_ = free[tree.query(mid)[1]]
            hubs[(col, row)] = np.array([(at_ % n) * c - WORLD / 2, (at_ // n) * c - WORLD / 2])
            for one, turn in ((s, False), (e, True)):
                if one is not None:
                    q = path(node(one), at_)
                    if q is not None:
                        out.append(smooth(q, one)[::-1] if turn else smooth(q, one))
        if col and PLAN[2][col] == 'forest' and (col, 1) in hubs and (col, 2) in hubs:
            q = path(node(hubs[(col, 1)]), node(hubs[(col, 2)]))
            if q is not None:
                out.append(smooth(q, hubs[(col, 1)], hubs[(col, 2)]))
    for (col, row), a_ in list(hubs.items()):
        if (col + 1, row) in hubs:
            b_ = hubs[(col + 1, row)]
            q = path(node(a_), node(b_))
            if q is not None:
                out.append(smooth(q, a_, b_))
    print(len(gates), 'ends,', len(out), 'roads,', round(sum(map(len, out)) * 2 / 1000, 1), 'km')
    return out, hubs, gates


class Way:
    """all roads: how far a place is from one, and how high that lies"""

    def __init__(self, them, h=None):
        self.p = np.concatenate(them)
        self.id = np.concatenate([np.full(len(q), i) for i, q in enumerate(them)])
        self.tree = cKDTree(self.p)
        if h is not None:
            y = []
            for q in them:
                a = at(h, q, wide=WORLD)
                e = np.clip(np.minimum(np.arange(len(q)), np.arange(len(q))[::-1]) / 12., 0, 1)
                y.append(a * (1 - e) + ndimage.gaussian_filter1d(a, 14., mode='nearest') * e)
            self.y = np.concatenate(y)
            for q, z, i in zip(them, y, range(len(them))):   # where one begins on another it begins at that one's height
                for end in (0, -1):
                    near = [k for k in self.tree.query_ball_point(q[end], 4.) if self.id[k] < i]
                    if near:
                        d = self.y[near].mean() - z[end]
                        m = np.flatnonzero(self.id == i)
                        s = np.arange(len(m)) if end == 0 else np.arange(len(m))[::-1]
                        self.y[m] += d * np.clip(1 - s / 25., 0, 1)

    def off(self, p):
        d, k = self.tree.query(p, workers=-1, distance_upper_bound=60.)
        return np.minimum(d, 60.), np.minimum(k, len(self.p) - 1)

    def carve(self, h, p, base=None):
        """a bed for it, level from side to side"""
        d, k = self.off(p)
        d3, k3 = self.tree.query(p, k=6, workers=-1, distance_upper_bound=60.)
        w = 1 / (np.minimum(d3, 1e3) + .4) ** 2
        y = (self.y[np.minimum(k3, len(self.p) - 1)] * w).sum(-1) / w.sum(-1)
        edge = np.min([l.off(p, False) for l in lands.values()], 0)
        s = np.clip((22. - d) / 18.5, 0, 1)
        return h + (y - h) * (s * s * (3 - 2 * s)) * np.clip(edge / 12., 0, 1)


def plan():
    """heights every 4 m, roads"""
    read()
    f = CACHE + 'plan.npz'
    p = table(WORLD, M)
    h = land_heights(p)
    them, hubs, gates = roads(h[::2, ::2])
    way = Way(them, h)
    h = way.carve(h, p)
    own = whose(p)
    if 'green' in lands:                                        # north of the valley no rock stands before its ground any more, and a step of 150 m on a net of 4 m is a row of spikes: it leans back
        l = lands['green']
        steep = ndimage.gaussian_filter(ndimage.binary_dilation(np.hypot(*np.gradient(h, 4.)) > 1.8, iterations=5).astype(float), 3)
        steep *= np.clip((l.middle[1] - NEAR / 2 - 70 - p[..., 1]) / 60, 0, 1) * (np.abs(p[..., 0] - l.middle[0]) < 700) * (p[..., 1] > l.middle[1] - 900)
        steep *= np.clip((way.off(p.reshape(-1, 2))[0].reshape(h.shape) - 14) / 30, 0, 1)
        h += (ndimage.gaussian_filter(h, 7) - h) * np.clip(steep, 0, 1)
    np.savez(f, h=h.astype(np.float32), own=own.astype(np.uint8), roads=np.concatenate([np.column_stack([q, np.full(len(q), i)]) for i, q in enumerate(them)]), y=way.y)
    calm = h if 'rainforest' not in lands else np.where(own == lands['rainforest'].k, ndimage.gaussian_filter(h, 14), h)      # its brooks lie across each other on the map
    gz, gx = np.gradient(calm, 4.)
    light = np.clip(.75 - gx * .5 + gz * .3, .2, 1.3)
    g = np.random.default_rng(4)
    look = dict(cliffs=(.45, .50, .42), pine=(.20, .32, .24), snow=(.86, .89, .93), volcanic=(.24, .25, .25), autumn=(.72, .36, .16), green=(.34, .55, .24), caves=(.47, .52, .40), steppe=(.66, .62, .34), terraces=(.40, .58, .38),
                meadow=(.60, .66, .30), canyon=(.72, .34, .20), towers=(.36, .50, .36), bloom=(.66, .42, .40), sunny=(.76, .66, .36), salt=(.90, .88, .84), beach=(.86, .78, .58), rainforest=(.14, .38, .18), marsh=(.46, .52, .34),
                savanna=(.78, .60, .28), desert=(.86, .66, .44))
    tints = np.full((32, 3), .5)
    for l in lands.values():
        tints[l.k] = look[l.name]
    c = tints[own] * light[..., None]
    c[h < 0] = [.2, .4, .6]
    im = (np.clip(c, 0, 1) * 255).astype(np.uint8)
    for q in them:
        a = np.round((q / WORLD + .5) * (M - 1)).astype(int).clip(1, M - 2)
        for dx in (-1, 0, 1):
            im[a[:, 1], a[:, 0] + dx] = im[a[:, 1] + dx, a[:, 0]] = [84, 52, 32]
    Image.fromarray(im[300:1820, 300:1820]).save(CACHE + 'map.png')
    steep = [np.abs(np.gradient(way.y[way.id == i]) / 2).max() for i in range(len(them))]
    print({n: l.high for n, l in lands.items()}, 'steepest', np.round(steep, 2))


# ------------------------------------------------------------ what is built
def glb(f):
    """a glb's own list, and its numbers"""
    b = open(f, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def rim_of(l):
    """which points of its four edges are corners of its ground's triangles, so that the neighbour can have the same: (N, N), True there"""
    j, b = glb(os.path.join(GAME, l.name, 'land.glb'))
    out = np.zeros((N, N), bool)
    for nd in j['nodes']:
        if nd['name'].startswith('near_'):
            a = j['accessors'][j['meshes'][nd['mesh']]['primitives'][0]['attributes']['POSITION']]
            v = np.frombuffer(b, np.float32, a['count'] * 3, j['bufferViews'][a['bufferView']]['byteOffset']).reshape(-1, 3)
            q = np.round((v[:, [0, 2]] / NEAR + .5) * (N - 1)).astype(int).clip(0, N - 1)
            out[q[:, 1], q[:, 0]] = True
    return out


def plants(l):
    """its crowds that may go on beyond its edge: (what it told of them, rows, is it a picture for far away)"""
    j, _ = glb(os.path.join(GAME, l.name, 'kinds.glb'))
    size = {}
    for nd in j['nodes']:
        if 'mesh' in nd:
            a = j['accessors'][j['meshes'][nd['mesh']]['primitives'][0]['attributes']['POSITION']]
            lo, hi = np.array(a['min']), np.array(a['max'])
            size[nd['name']] = (lo[1], hi[1], np.hypot(*np.maximum(np.abs(lo), np.abs(hi))[[0, 2]]))
    all_ = np.fromfile(os.path.join(GAME, l.name, 'places.bin'), np.float32).reshape(-1, 20)
    out = []
    for c in l.told['crowds']:
        i = np.concatenate([np.arange(q[4], q[4] + q[5]) for q in c['cells']]).astype(int)
        far = c['lods'][-1] == ['sprite'] and c['until'][-1] >= 5000
        if (len(i) < 8 and not far) or c['name'].startswith(NOT) or not c['cell'] or (c['until'][-1] >= 5000 and not far):
            continue
        s = np.array([(0, 1, .5) if k == 'sprite' else size[k] for f in c['lods'] for k in f])
        out.append((c, all_[i].astype(np.float64), far, (s[:, 0].min(), s[:, 1].max(), s[:, 2].max())))
    return out


def beyond(l, rows):
    """what stands within its square once more beyond each of its edges and corners, as in a mirror, in the world's places. `was`: where it stood"""
    p = rows[:, [3, 11]]
    ok = (np.abs(p) < 255.5).all(1)
    rows, p = rows[ok], p[ok]
    out, was = [], []
    for ix in (-1, 0, 1):
        for iz in (-1, 0, 1):
            if ix or iz:
                q = np.stack([ix * 512. - p[:, 0] if ix else p[:, 0], iz * 512. - p[:, 1] if iz else p[:, 1]], 1)
                m = rows.copy()
                m[:, [3, 11]] = q + l.middle
                out.append(m), was.append(p)
    return np.concatenate(out), np.concatenate(was)


def grown(l, h, way, ground, squares):
    """its plants on the borders: (told, rows with their feet on the new ground, is it a picture, size). ground(p): how high it is there"""
    out = []
    for c, rows, far, size in plants(l):
        r, was = beyond(l, rows)
        p = r[:, [3, 11]]
        i = np.floor(p / NEAR).astype(int)
        ok = np.isin(i[:, 0] * 1000 + i[:, 1], [s[0] * 1000 + s[1] for s in squares])
        r, was, p = r[ok], was[ok], p[ok]
        old = at(l.near, was, wide=NEAR)
        d = nearness(p)
        first = np.sort(d, 0)
        luck = country._dice(np.round(was[:, 0] * 8), np.round(was[:, 1] * 8), 5)[0]      # by its place, so that a tree and its picture agree
        ok = (whose(p) == l.k) & (luck > .34 * np.clip(1 - (first[1] - first[0]) / 90., 0, 1))
        ok &= way.off(p)[0] > 3.6
        if l.water is not None:
            ok &= old > l.water - .35
        e = 1.5
        gx, gz = (ground(p + [e, 0]) - ground(p - [e, 0])) / (2 * e), (ground(p + [0, e]) - ground(p - [0, e])) / (2 * e)
        ok &= np.hypot(gx, gz) < .85
        y = ground(p)
        ok &= y > .4
        r[:, 7] += y - old
        if ok.sum():
            out.append((c, r[ok], far, size))
    return out


def tell(name, c, rows, size, base, cell=None, far=False):
    """a crowd as throng.gd reads it"""
    cell = cell or c['cell']
    k = np.floor(rows[:, [3, 11]] / cell).astype(int)
    order = np.lexsort((k[:, 0], k[:, 1]))
    r, k = rows[order], k[order]
    cut = np.concatenate([[0], np.nonzero((np.diff(k, axis=0) != 0).any(1))[0] + 1, [len(r)]])
    big = np.sqrt((r[:, [0, 1, 2]] ** 2 + r[:, [4, 5, 6]] ** 2 + r[:, [8, 9, 10]] ** 2).max(1))
    tall = np.abs(r[:, 5])
    cells = []
    for a, b in zip(cut[:-1], cut[1:]):
        q = r[a:b][:, [3, 7, 11]]
        mid = (q.min(0) + q.max(0)) / 2
        lo, hi = (q[:, 1] + size[0] * tall[a:b]).min(), (q[:, 1] + size[1] * tall[a:b]).max()
        thick = (np.linalg.norm(q[:, [0, 2]] - mid[[0, 2]], axis=1) + size[2] * big[a:b]).max()
        half = (hi - lo) / 2
        cells.append([*np.round(mid, 1).tolist(), round(float(np.hypot(thick, half)) + .2, 1), base + int(a), int(b - a), round(float((lo + hi) / 2 - mid[1]), 1), round(float(thick) + .2, 1), round(float(half) + .2, 1)])
    out = dict(name=name, lods=c['lods'], until=c['until'], paint=c['paint'], cell=cell, cells=cells)
    if far:
        out.update(lods=[['sprite']], until=[2600.], gives_way=True)
    return out, r.astype(np.float32)


class World(Country):
    def table(self):
        return table(WORLD, M)


def squares():
    """all that lie between lands, and round them as far as one can go"""
    mine = [l.square for l in lands.values()]
    h = np.load(CACHE + 'plan.npz')['h']
    dry = lambda x, z: h[(z + 8) * 128:(z + 9) * 128 + 1, (x + 8) * 128:(x + 9) * 128 + 1].max() > .5
    return [(x, z) for z in range(-5, 6) for x in range(-5, 6) if (x, z) not in mine and dry(x, z)]


def fine_heights(c, s, z, way):
    """a border square's heights with a halo, as the lands beside it have them at their edges"""
    q = c.places(s)
    k = (q / WORLD + .5) * (M - 1)
    h = ndimage.map_coordinates(z['h'].astype(float), [k[..., 1], k[..., 0]], order=3, mode='nearest')
    d = np.min([l.off(q, False) for l in lands.values()], 0)
    h += (noise(np.concatenate([q, np.zeros(q.shape[:-1] + (1,))], -1).reshape(-1, 3), 9., 3, 3).reshape(h.shape)) * .16 * np.clip(d / 20., 0, 1) * np.clip((way.off(q)[0] - 2.) / 6., 0, 1)
    for l in lands.values():
        o = l.off(q, False)
        if o.min() < 90:
            e = np.clip(q - l.middle, -NEAR / 2, NEAR / 2)      # the nearest place on its edge
            miss = at(l.near, e, wide=NEAR) + l.high - ndimage.map_coordinates(z['h'].astype(float), [((e + l.middle) / WORLD + .5)[..., 1] * (M - 1), ((e + l.middle) / WORLD + .5)[..., 0] * (M - 1)], order=3, mode='nearest')
            t = np.clip(1 - o / 26., 0, 1)
            h = np.where(o > 0, h + miss * t * t * (3 - 2 * t), at(l.near, e, wide=NEAR) + l.high)
    return h


def square(s):
    """one border square"""
    import time
    began = time.time()
    np.seterr(all='ignore')
    z = np.load(CACHE + 'plan.npz')
    c = World.__new__(World)
    c.wide, c.squares = WORLD, []
    way = Way.__new__(Way)
    way.p, way.id, way.y = z['roads'][:, :2], z['roads'][:, 2], z['y']
    way.tree = cKDTree(way.p)
    o = Land('world/%d_%d' % s)
    mid = c.middle(s)
    h = fine_heights(c, s, z, way)
    q = c.places(s)
    small = lambda a: a[::2, ::2]
    # its own edges: the same points as the neighbour has
    g, must = country.same_edge(inner(h))
    for l in lands.values():
        dx, dz = s[0] - l.square[0], s[1] - l.square[1]
        if abs(dx) + abs(dz) == 1:
            r = rim_of(l)
            mine = (slice(None), 0 if dx == 1 else -1) if dx else (0 if dz == 1 else -1, slice(None))
            theirs = (slice(None), -1 if dx == 1 else 0) if dx else (-1 if dz == 1 else 0, slice(None))
            must[mine] = r[theirs]
            must[0 if dx else slice(None), 0 if dz else slice(None)] |= False
            for a in (0, -1):
                for b in (0, -1):
                    must[a, b] = True
            g[mine] = l.near[theirs] + l.high
    k = (N - 1) // 4
    must[::k, 32:-32:32] = must[32:-32:32, ::k] = True
    d = np.min([l.off(inner(q), False) for l in lands.values()], 0)
    near_way = way.off(inner(q))[0]
    v, t = few(g, NEAR, np.where(near_way < 8, .05, .09 + .5 * np.clip(np.hypot(*np.gradient(g, .5)) - .25, 0, 2)), must)
    where = whose(inner(q)[::4, ::4])
    cut = ((v[t][:, :, [0, 2]].mean(1) / NEAR + .5) * 4).astype(int).clip(0, 3)
    edge = lambda v: np.stack([v[:, 0] <= -NEAR / 2 + .01, v[:, 0] >= NEAR / 2 - .01, v[:, 2] <= -NEAR / 2 + .01, v[:, 2] >= NEAR / 2 - .01], 1)
    pieces = {}
    own = whose(q[HALO:-HALO:2, HALO:-HALO:2][:-1, :-1] + .5)
    for i in range(16):
        u, back = np.unique(t[(cut[:, 0] + cut[:, 1] * 4) == i], return_inverse=True)
        w, f, _ = skirt(v[u], back.reshape(-1, 3), edge, .5)
        o.shape('near_%d' % i, w + [mid[0], 0, mid[1]], np.tile([0, 1., 0], (len(w), 1)), f, 'near')
        a, b = (i // 4) * 128, (i % 4) * 128
        for n in np.unique(own[max(a - 6, 0):a + 134, max(b - 6, 0):b + 134]):      # a border wanders by a few dots
            pieces.setdefault(int(n), []).append(i)
    much = 1. - np.clip((way.off(q[HALO:-HALO:2, HALO:-HALO:2][:-1, :-1] + .5)[0] - 1.3) / 1.9, 0, 1)
    o.picture('owners.png', np.dstack([own, (much * 255 + .5).astype(np.uint8), np.zeros_like(own)]).astype(np.uint8))
    # plants
    told, rows, many = [], [], 0
    top = h.copy()
    ground = lambda p: at(h, p, mid)
    for l in lands.values():
        if l.off(np.clip(l.middle, mid - 256, mid + 256), False) > 520 or l.k not in pieces:
            continue
        mine = []
        for cr, r, far, size in grown(l, h, way, ground, [s]):
            tc, r = tell(cr['name'], cr, r, size, many)
            mine.append(tc), rows.append(r)
            many += len(r)
            if size[1] * np.abs(r[:, 5]).max() > 1.6 and not far:
                from landkit import stamp
                stamp(top, h, WIDE_, r[:, [3, 11]] - mid, size[1] * np.abs(r[:, 5]) * .96, 2 * size[2] * np.sqrt((r[:, [0, 2]] ** 2).sum(1)) * .62)
        told.append(dict(land=l.name, crowds=mine))
    for n in pieces:
        l = next(l for l in lands.values() if l.k == n)
        if not any(t_['land'] == l.name for t_ in told):
            told.append(dict(land=l.name, crowds=[]))
    for t_ in told:
        t_['pieces'] = pieces.get(lands[t_['land']].k, [])
    seen = sky_seen(h, WIDE_) * (.50 + .50 * np.clip(sky_seen(top, WIDE_, (2, 4, 8, 16)) + (top > h + .3) * .5, 0, 1))
    o.picture('near_faces.png', small(inner(slope_picture(h, WIDE_, seen))))
    out = z['h'].astype(float)
    out = out[::2, ::2].copy()
    p = table(WORLD, len(out))
    out[(np.abs(p - mid) < WIDE_ / 2 - 2).all(-1)] = -1000

    def further(to):
        return at(shade_top(out, WORLD, to, 2500.) + out, q, wide=WORLD)
    for n, e in zip('ab', shade_pictures(top, WIDE_, .7, h, further)):
        o.picture('shade_near_%s.png' % n, small(inner(e)))
    small(g).astype(np.float32).tofile(o.file('heights.bin'))
    (np.concatenate(rows) if rows else np.zeros((0, 20), np.float32)).tofile(o.file('places.bin'))
    json.dump(told, open(o.file('places.json'), 'w'), separators=(',', ':'))
    json.dump([t_['land'] for t_ in told], open(o.file('names.json'), 'w'))
    for b in o.busy:
        b.result()
    o.glb.save(o.file('land.glb'))
    if not os.path.exists(o.file('land.glb.import')):
        open(o.file('land.glb.import'), 'w').write(GLB_IMPORT)
    print(s, sum(len(a) for a in rows), 'plants', len(t), 'triangles', [t_['land'] for t_ in told], '%.0f s' % (time.time() - began), flush=True)


WIDE_ = country.WIDE


def far():
    """the land that always lies there, in squares, and the trees on it as pictures"""
    z = np.load(CACHE + 'plan.npz')
    h, own = z['h'].astype(float), z['own']
    way = Way.__new__(Way)
    way.p, way.y = z['roads'][:, :2], z['y']
    way.tree = cKDTree(way.p)
    o = Land('world')
    p = table(WORLD, M)
    off = np.maximum(np.max([np.abs(p[..., 0] - 256), np.abs(p[..., 1] - 256)], 0) - 2816, 0)
    b = np.linspace(-WORLD / 2, WORLD / 2, 17)
    pieces = {}
    for j, (tol, grows) in enumerate(((1.1, .006), (4., .012))):
        m = np.zeros((M, M), bool)
        m[::128, ::16] = m[::16, ::128] = True
        v, t = few(h, WORLD, tol + grows * off, m)
        c = np.floor(v[t][:, :, [0, 2]].mean(1) / NEAR).astype(int)
        for x in range(-8, 8):
            for zz in range(-8, 8):
                u, back = np.unique(t[(c[:, 0] == x) & (c[:, 1] == zz)], return_inverse=True)
                edge = lambda v: np.stack([np.abs(v[:, 0] - x * NEAR) < .01, np.abs(v[:, 0] - (x + 1) * NEAR) < .01, np.abs(v[:, 2] - zz * NEAR) < .01, np.abs(v[:, 2] - (zz + 1) * NEAR) < .01], 1)
                w, f, _ = skirt(v[u], back.reshape(-1, 3), edge, 6. + 10 * j)
                o.shape('far%d_%d_%d' % (j, x, zz), w, np.tile([0, 1., 0], (len(w), 1)), f, 'far')
                i, k = (x + 8) * 128, (zz + 8) * 128
                pieces['%d_%d' % (x, zz)] = [int(n) for n in np.unique(own[max(k - 4, 0):k + 133, max(i - 4, 0):i + 133])]
        print('far', j, len(t), flush=True)
    much = 1. - np.clip((way.off(p)[0] - 1.8) / 3., 0, 1)
    o.picture('owners.png', np.dstack([own, (much * 255 + .5).astype(np.uint8), np.zeros_like(own)]).astype(np.uint8))
    # trees far away
    told, rows, many = [], [], 0
    top = h.copy()
    all_ = squares()
    ground = lambda q: at(h, q, wide=WORLD)
    for l in lands.values():
        mine = []
        got = [(c, r, s) for c, r, f, s in grown(l, h, way, ground, all_) if f]
        for c in l.told['crowds']:                             # its own, within its square and further out, where no other land is
            if c['lods'][-1] != ['sprite'] or c['until'][-1] < 5000:
                continue
            i = np.concatenate([np.arange(q[4], q[4] + q[5]) for q in c['cells']]).astype(int)
            r = np.fromfile(os.path.join(GAME, l.name, 'places.bin'), np.float32).reshape(-1, 20)[i].astype(float)
            q = r[:, [3, 11]] + l.middle
            within = (np.abs(r[:, [3, 11]]) < 256).all(1)
            k = np.floor(q / NEAR).astype(int)
            taken = np.isin(k[:, 0] * 1000 + k[:, 1], [a * 1000 + b_ for a, b_ in all_] + [m.square[0] * 1000 + m.square[1] for m in lands.values()])
            ok = within | (~taken & (np.abs(q) < WORLD / 2 - 8).all(1) & (whose(q) == l.k))
            r[:, 7] += np.where(within, l.high, ground(q) - at(l.far, r[:, [3, 11]], wide=FAR))
            r[:, [3, 11]] = q
            if ok.any():
                got.append((c, r[ok], (0, 1, .5)))
        by = {}
        for c, r, s in got:
            by.setdefault(c['paint'], []).append(r)
        for paint, r in by.items():
            r = np.concatenate(r)
            tc, r = tell(l.name + '_' + paint, dict(lods=[['sprite']], until=[2600.], paint=paint), r, (0, 1, .5), many, 128., True)
            mine.append(tc), rows.append(r)
            many += len(r)
            i = np.round((r[:, [3, 11]] / WORLD + .5) * (M - 1)).astype(int).clip(0, M - 1)
            np.maximum.at(top, (i[:, 1], i[:, 0]), r[:, 7] + r[:, 5] * .7)
        told.append(dict(land=l.name, k=l.k, square=list(l.square), high=l.high, water=l.water, crowds=mine))
        print(l.name, sum(len(c['cells']) for c in mine), 'cells', flush=True)
    np.concatenate(rows).tofile(o.file('places.bin'))
    print(many, 'far trees', flush=True)
    seen = sky_seen(h, WORLD) * (.50 + .50 * np.clip(sky_seen(top, WORLD, (2, 4, 8, 16)) + (top > h + .3) * .5, 0, 1))
    o.picture('far_faces.png', slope_picture(h, WORLD, seen))
    for n, e in zip('ab', shade_pictures(top, WORLD, .7, h)):
        o.picture('shade_far_%s.png' % n, e)
    h[::2, ::2].astype(np.float32).tofile(o.file('heights.bin'))
    # whose light: soft over the whole border
    d = np.maximum(nearness(p[::8, ::8]), 0)
    w = 1 / (d + 14.) ** 3
    w /= w.sum(0)
    (w * 255 + .5).astype(np.uint8).tofile(o.file('whose.bin'))
    shape = lambda a: [[round(float(v), 2) for v in q] for q in a]
    way_ = [shape(np.column_stack([z['roads'][z['roads'][:, 2] == i][:, :2], z['y'][z['roads'][:, 2] == i]])[::4]) for i in np.unique(z['roads'][:, 2])]
    ways = {}
    for l in lands.values():
        ways[l.name] = WAYS.get(l.name, 0)
    json.dump(dict(squares=[[*l.square, l.name] for l in lands.values()] + [[*s, ''] for s in all_], lands=[l.name for l in lands.values()], wide=WORLD, look=next(iter(lands)), each=told, pieces=pieces, ways=ways,
                   roads=way_, line=[]), open(o.file('country.json'), 'w'), separators=(',', ':'))
    for b in o.busy:
        b.result()
    o.glb.save(o.file('land.glb'))
    if not os.path.exists(o.file('land.glb.import')):
        open(o.file('land.glb.import'), 'w').write(GLB_IMPORT)


WATERY = 'brook river trickle flood lakes lake mere ice pool water'.split()
OPEN = ('beach',)                                              # its sea goes on as far as one sees


def clips():
    """a finished land's rivers, walls and falls go on far beyond its square, over ground that is somebody else's here. What of them still has a place goes into parts_LAND.glb"""
    z = np.load(CACHE + 'plan.npz')
    h, own = z['h'].astype(float), z['own']
    across = ndimage.maximum_filter(h, (3, 25))      # the green valley's walls run north and south: this is what lies straight behind them
    told = {}
    for l in lands.values():
        if l.name in OPEN:
            continue
        j, raw = glb(os.path.join(GAME, l.name, 'land.glb'))
        gone, nodes, meshes, views, acc, blob = [], [], [], [], [], bytearray()

        def read_(i):
            a, v = j['accessors'][i], j['bufferViews'][j['accessors'][i]['bufferView']]
            t = {5126: 'f4', 5125: 'u4', 5123: 'u2', 5121: 'u1', 5122: 'i2', 5120: 'i1'}[a['componentType']]
            n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
            size = np.dtype(t).itemsize * n
            step = v.get('byteStride', size)
            at_ = v.get('byteOffset', 0) + a.get('byteOffset', 0)
            b = np.frombuffer(raw, np.uint8, step * (a['count'] - 1) + size, at_)
            b = np.lib.stride_tricks.as_strided(b, (a['count'], size), (step, 1)).copy()
            return b.view(t).reshape(a['count'], n), a

        def put(x, a, target):
            while len(blob) % 4:
                blob.append(0)
            b = x.tobytes()
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(b), target=target))
            blob.extend(b)
            e = dict(bufferView=len(views) - 1, componentType=a['componentType'], count=len(x), type=a['type'])
            if a.get('normalized'):
                e['normalized'] = True
            if a['type'] == 'VEC3' and a['componentType'] == 5126:
                e['min'], e['max'] = x.min(0).tolist(), x.max(0).tolist()
            acc.append(e)
            return len(acc) - 1
        for n in j['nodes']:
            if 'mesh' not in n or n['name'].startswith(('near_', 'far', 'coast', 'isle', 'sea')):
                continue
            p = j['meshes'][n['mesh']]['primitives'][0]
            v, _ = read_(p['attributes']['POSITION'])
            if np.abs(v[:, [0, 2]]).max() < NEAR / 2 + 14:
                continue
            t, ia = read_(p['indices'])
            t = t.reshape(-1, 3)
            mid = v[t].mean(1) + n.get('translation', [0, 0, 0])
            q = mid[:, [0, 2]] + l.middle
            i = np.round((q / WORLD + .5) * (M - 1)).astype(int).clip(0, M - 1)
            bad = own[i[:, 1], i[:, 0]] != l.k
            if n['name'].startswith(tuple(WATERY)):
                over = mid[:, 1] + l.high - at(h, q, wide=WORLD)
                bad |= (over < .05) | (over > 9)
            keep = ~(bad & (np.abs(mid[:, [0, 2]]).max(1) > NEAR / 2 + 1))
            low = {}
            if n['name'].startswith('wall') and l.name == 'green':      # it stands no higher than the land straight behind it: where that sinks to a neighbour, the rock does
                a_ = v[:, [0, 2]] + l.middle
                cap = at(across, a_, wide=WORLD) + 4 - l.high
                # and at the south end it runs down into the ground where its land ends. At the other end the hill goes on behind it
                inside = at(ndimage.distance_transform_edt(own == l.k) * WORLD / (M - 1), a_, wide=WORLD)
                cap = np.where(v[:, 2] < 0, cap, np.minimum(cap, at(h, a_, wide=WORLD) - l.high - 6 + np.maximum(inside - 24, 0) * 1.1))
                low = {'POSITION': np.where((np.abs(v[:, [0, 2]]).max(1) > NEAR / 2 + 2)[:, None] & (v[:, 1] > cap)[:, None], np.stack([v[:, 0], cap, v[:, 2]], 1), v).astype(np.float32)}
            if n['name'].startswith('row'):                        # hedges and rows go up and down with the new ground
                a_ = v[:, [0, 2]]
                low = {'POSITION': np.column_stack([v[:, 0], v[:, 1] + np.where(np.abs(a_).max(1) > NEAR / 2, at(h, a_ + l.middle, wide=WORLD) - l.high - at(l.far, a_, wide=FAR), 0), v[:, 2]]).astype(np.float32)}
            if keep.all() and not low:
                continue
            if keep.sum() < 3:
                gone.append(n['name'])
                continue
            u, back = np.unique(t[keep], return_inverse=True)
            e = {k: put(low.get(k, read_(i_)[0])[u], read_(i_)[1], 34962) for k, i_ in p['attributes'].items()}
            meshes.append(dict(name=n['name'], primitives=[dict(attributes=e, indices=put(back.reshape(-1).astype(np.uint32), dict(componentType=5125, type='SCALAR'), 34963), material=p['material'])]))
            nodes.append(dict({k: x for k, x in n.items() if k != 'mesh'}, mesh=len(meshes) - 1))
            print(l.name, n['name'], int(keep.sum()), 'of', len(t))
        told[l.name] = gone
        f = os.path.join(GAME, 'world', 'parts_%s.glb' % l.name)
        if not nodes:
            for e in (f, f + '.import'):                       # with the second one still there the game goes on using what it took from the first
                if os.path.exists(e):
                    os.remove(e)
            continue
        while len(blob) % 4:
            blob.append(0)
        a = json.dumps(dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, materials=j['materials'], accessors=acc, bufferViews=views,
                            buffers=[dict(byteLength=len(blob))], **{k: j[k] for k in ('extensionsUsed',) if k in j})).encode()
        a += b' ' * (-len(a) % 4)
        with open(f, 'wb') as o:
            o.write(struct.pack('<4sII', b'glTF', 2, 28 + len(a) + len(blob)) + struct.pack('<I4s', len(a), b'JSON') + a + struct.pack('<I4s', len(blob), b'BIN\0') + bytes(blob))
        if not os.path.exists(f + '.import'):
            open(f + '.import', 'w').write(GLB_IMPORT)
    json.dump(told, open(os.path.join(GAME, 'world', 'gone.json'), 'w'))


if __name__ == '__main__':
    what = sys.argv[1:]
    if what == ['plan'] or not what:
        plan()
    else:
        read()
    if not what or 'far' in what:
        far()
        clips()
    if 'clips' in what:
        clips()
    some = [tuple(map(int, w.split('_'))) for w in what if '_' in w]
    if not what or 'squares' in what or some:
        with Pool(int(os.environ.get('HANDS', 4))) as pool:
            pool.map(square, some or squares(), 1)
