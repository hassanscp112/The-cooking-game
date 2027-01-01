"""Step 6: rivers, ice and waves work on the bare mountains, and water finds its way.

What happens, in order (each part in its own helper file):
 1. s6_water   what runs off every spot (from the water cycle's step, or from rain and heat alone)
 2. s6_flow    every spot gets a neighbour it drains to. A hollow stays closed where the sun takes more than its rivers bring: salt lakes, salt flats
 3. s6_carve   the mountains rise while rivers cut into them by water, slope and hardness of the rock, and lay down in plains, basins and the sea
 4. s6_ice     in ice ages snow piles up and flows; it scours round valleys, fjords and lake land, and the sea stands 110 m lower
 5. s6_coast   deltas, drowned valleys, kinds of coast; dunes, caves, stone towers; water under the ground
Worlds whose ground is carved already (the real Earth, its mirror: there is no layer `raw`) only get 2, the ice of today and 5.

Besides the layers of world.LAYERS it writes valley (m, the lowest ground in the cell, where its river runs), peaks (m, the highest) and the ground in
cells of 5 km (fine.npy, 4096 x 8192), which everything later can be cut out of."""
import os, sys, time
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy.ndimage import gaussian_filter, zoom
from world import *
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s6_flow as flow, s6_water as water, s6_carve as carve, s6_ice as ice_

K = 2.2e-6          # 1/a: how fast 1 m3 of water a year on rock of middling hardness cuts, for every m of fall per m. Tuned on the Andes, Rockies and Appalachians
HARDER = 1.0        # powers of ten between hard = 0 or 1 and the middle
YEARS = 6e6         # a: how long rivers work on the mountains
START = .3          # share of the mountains' height that stands when rivers begin; the rest rises while they cut
CUT = 10.           # km: how long a dam a river of 1 m3/s has cut through by now; grows with the root of the water
OPEN = 1.25         # open water gives off so many times what Oudin's formula says for plants
LOW_SEA = -110.     # m: the sea in an ice age

wrap = ('nearest', 'wrap')
gf = lambda a, s: gaussian_filter(np.asarray(a, 'f4'), s, mode=wrap)


def bigger(a, k):
    """Onto a grid k times finer, smooth, east and west joined."""
    if k == 1: return np.asarray(a, 'f4')
    p = np.pad(np.asarray(a, 'f4'), ((1, 1), (1, 1)), mode='edge'); p[:, 0], p[:, -1] = p[:, -2], p[:, 1]; h, w = a.shape
    from scipy.ndimage import map_coordinates
    y, x = (np.arange(h * k) + .5) / k + .5, (np.arange(w * k) + .5) / k + .5; i = np.clip(y.astype(int), 0, h); f = (y - i)[:, None].astype('f4'); q = p[i] * (1 - f) + p[i + 1] * f      # two times linear, in rows and then in columns
    j = np.clip(x.astype(int), 0, w); g = (x - j)[None].astype('f4'); return q[:, j] * (1 - g) + q[:, j + 1] * g


def smaller(a, k, how='mean'):
    h, w = a.shape; b = a.reshape(h // k, k, w // k, k); return getattr(b, how)((1, 3))


def ocean(w, z):
    """Sea at the start: below 0 and joined with the great ocean, or a deep sea of its own (like the Black Sea). Low ground inland is land."""
    from scipy.ndimage import label, minimum
    n, k = label(z <= 0, np.ones((3, 3)))
    for a, b in zip(n[:, 0], n[:, -1]):
        if a and b and a != b: n[n == b] = a
    size = np.bincount(n.ravel(), np.repeat(w.area(), W), k + 1); deep = minimum(z, n, np.arange(k + 1)); good = (size > 5e4) & (deep < -1200); good[size[1:].argmax() + 1] = True; good[0] = False
    return good[n]


def wetness(w):
    """mm a year: what runs off, and what open water loses more than it gets."""
    rain, temp = w.get('rain').astype('f4'), w.get('temp').astype('f4'); pet = water.thirst(temp, lats(H)).sum(0)
    if w.has('runoff'): run = np.maximum(w.get('runoff').astype('f4').sum(0), 0)
    elif w.has('evap'): run = np.maximum(rain.sum(0) - np.nan_to_num(w.get('evap').astype('f4')).sum(0), 0)
    else: run = water.bucket(rain, temp, lats(H))[0].sum(0)
    return run, OPEN * pet - rain.sum(0)


def noise(shape, cell, seed, sizes, amp=1.):
    """Uneven ground: sums of soft noise, sizes in km, each half as strong as the one before."""
    r = np.random.default_rng(seed); out = np.zeros(shape, 'f4')
    for i, s in enumerate(sizes): a = gf(r.normal(size=shape), s / cell / 2); out += a / a.std() * .5 ** i
    return out / out.std() * amp


def bare(w):
    """Everything the carving needs, on grid f, in one bag that can be cut into pieces."""
    raw = w.get('raw').astype('f4'); run, dry = wetness(w); has = lambda n, other: w.get(n).astype('f4') if w.has(n) else np.broadcast_to(np.float32(other), raw.shape)
    base = w.get('base').astype('f4') if w.has('base') else np.where(raw > 0, np.minimum(raw, gf(np.maximum(raw, 0), 15) * .5), raw)
    b = dict(raw=raw, run=run, dry=dry, up=has('uplift', 0) * 1e-6, hard=has('hard', .5), rock=has('rock', 0), base=base, sea=ocean(w, raw).astype('f4'), lat=np.repeat(lats(H)[:, None], W, 1).astype('f4')); cell, ew = w.cell()
    return b | dict(cell=cell, ew=np.maximum(ew, .2 * cell))


def lands(z, gap=1):
    """Cuts the world into boxes, one around every land with its shelf, so that several can be worked on at once. z on grid f. Gives [(r0, r1, c0, c1)] (c1 may run over the edge of the map)
    and for every cell the number of its box."""
    from scipy.ndimage import label, distance_transform_edt as edt, binary_dilation
    on = binary_dilation(np.pad(z > 0, ((0, 0), (4, 4)), mode='wrap'), iterations=gap)[:, 4:-4]; n, m = label(on, np.ones((3, 3)))
    for a, b in zip(n[:, 0], n[:, -1]):
        if a and b and a != b: n[n == b] = a
    parts = []
    for i in np.unique(n[n > 0]): k = n == i; parts.append([{i}, k.any(1), k.any(0)])
    def box(rows, cols, room=12):
        r = np.nonzero(rows)[0]; c = np.nonzero(cols)[0]; hole = np.diff(np.r_[c, c[0] + W]); j = hole.argmax()
        if hole[j] <= 2 * room + 1: c0, c1 = 0, W
        else: c0 = int(c[(j + 1) % len(c)]) - room; c1 = c0 + W - int(hole[j]) + 1 + 2 * room; c1 = c0 + W if c1 - c0 > W else c1
        return max(int(r[0]) - room, 0), min(int(r[-1]) + 1 + room, H), c0, c1
    size = lambda b: (b[1] - b[0]) * (b[3] - b[2]); parts.sort(key=lambda p: -size(box(p[1], p[2]))); done = []
    for p in parts:                                                       # small lands that lie in or close to a big one's box go along with it
        for d in done:
            both = box(d[1] | p[1], d[2] | p[2])
            if size(both) < 1.05 * size(box(d[1], d[2])) + .5 * size(box(p[1], p[2])): d[0] |= p[0]; d[1] = d[1] | p[1]; d[2] = d[2] | p[2]; break
        else: done.append(p)
    near = edt(np.pad(n == 0, ((0, 0), (200, 200)), mode='wrap'), return_distances=False, return_indices=True); near = np.pad(n, ((0, 0), (200, 200)), mode='wrap')[near[0], near[1]][:, 200:-200]
    who = np.zeros(m + 1, 'i2')
    for j, d in enumerate(done): who[list(d[0])] = j
    return [box(d[1], d[2]) for d in done], who[near]


def piece(b, r0, r1, c0, c1):
    """Rows r0 to r1, columns c0 to c1 (may run over the edge of the map)."""
    col = np.arange(c0, c1) % W; return {n: (a[r0:r1][:, col] if isinstance(a, np.ndarray) and a.ndim == 2 else a[r0:r1] if n == 'ew' else a) for n, a in b.items()}


def build(b, seed=1, plan=((1, 12, .45), (2, 9, .35), (4, 5, .2)), log=print, rim=False):
    """Lets rivers work on the bag `b`. plan: (how much finer than grid f, steps, share of the time). rim: the piece ends in the middle of land. Gives the Ground in its finest grid."""
    raw, base, cell = b['raw'], b['base'], b['cell']; many = lambda a, k: np.repeat(np.repeat(a, k, 0), k, 1); t0 = time.time(); g = None
    start = np.where(raw > 0, np.clip(base + START * (raw - base), 1, None), raw); rising = np.maximum(raw - start, 0) / (YEARS * .75); tall = np.clip(gf(np.maximum(raw, 0), 2) / 1500, 0, 1)
    z = start + noise(raw.shape, cell, seed, (400, 160, 60), 25.) * (raw > 0); folds = np.where((b['rock'] == 2) | (b['rock'] == 0), .28, np.where(b['rock'] == 1, .08, .14)) * tall
    for k, steps, share in plan:
        cm = cell * 1000 / k; yrs = YEARS * share / steps; rk = bigger(raw, k); band = carve.bands(rk, cm, seed + 7, wide=max(14e3, 2.5 * cm)) if k < 4 else bigger(band, 2)
        KK = K * 10 ** (HARDER * (1 - 2 * np.clip(bigger(b['hard'], k) + band * bigger(folds, k), 0, 1)))
        if g is not None: z = bigger(g.z.reshape(g.h, g.w), 2) + noise(rk.shape, cell / k, seed + k, (30, 12), 12.) * (rk > 0)
        old = g; edge = None
        if rim: edge = np.zeros(rk.shape, bool); edge[:2] = edge[-2:] = True; edge[:, :2] = edge[:, -2:] = True
        g = carve.Ground(z, bigger(rising + b['up'], k), KK, bigger(b['run'], k) / 1000, bigger(b['dry'], k) / 1000, cm, np.repeat(b['ew'] * 1000 / k, k), steep=steepest(cm), cutk=CUT, seed=seed, rim=edge,
                         wet=many(b['sea'], k) > 0 if old is None else many(old.wet.reshape(old.h, old.w), 2))
        if old is not None: g.years = old.years; g.laid = bigger(old.laid.reshape(old.h, old.w), 2).ravel()
        for i in range(steps):
            if g.years > YEARS * .75: g.lift = bigger(b['up'], k).ravel()
            if i == 0: g.water(3)
            g.step(yrs, look=i > 0)
        log(f'  rivers on {cm / 1000:.0f} km cells: {steps} steps of {yrs / 1e3:.0f},000 years, {time.time() - t0:.0f} s so far', flush=True)
    return g


def age_maps(H, bed, sunk, speed, warm, stay, gain, cell):
    """What the scouring needs of an ice age, on grid f: smooth speed (the steep edge of the ice is only there for a short time and digs little), and everything carried a little over the ice's edge."""
    lies = H > 50; n = 60 / cell; soft = gf(lies, n); fast = gf(np.where(lies, np.minimum(speed, 400), 0), n) / np.maximum(soft, .05); over = lambda a: ice_.over_edge(a, lies)[0]
    return dict(top=over(bed - sunk + H), H=over(H), speed=over(fast), warm=over(warm), stay=over(stay), gain=over(gain))


def iced(g, b, k, age, seed, **kw):
    """The ground after all ice ages. age: maps on grid f from age_maps(), cut like b."""
    sh = (g.h, g.w); z = g.z.reshape(sh)
    if age['H'].max() < 20: return z, np.zeros_like(z)
    rough = noise(sh, b['cell'] / k, seed + 31, (45, 20, 9), .6); soft = np.minimum((g.K.reshape(sh) / K) ** .5, 2)
    new, laid = ice_.scour(z, {n: bigger(a, k) for n, a in age.items()}, soft, rough, g.ns, g.ew, LOW_SEA, **kw)
    up = carve.rebound(z - new, g.ns, g.ew.mean()); return (new + up).astype('f4'), laid


def steepest(cell): return min(.43 * (2000 / cell) ** .62, .7)        # how steep ground gets on the whole between two cells so far apart (99.9 % of the real mountains of the west)


def ice_times(w, b, z):
    """The greatest ice and the ice of today on ground z (grid f). Done on cells of 40 km: on the round Earth on two maps around the poles, on a flat world just as it is."""
    temp, rain = w.get('temp').astype('f4'), w.get('rain').astype('f4'); ground = w.get('height') if not w.has('raw') else b['raw']; frozen = np.repeat(np.repeat(w.get('ice').max(0), 4, 0), 4, 1) if w.has('ice') else (np.abs(b['lat']) > 62) * 1.
    ground = np.asarray(ground, 'f4'); ground = np.where(ground > 0, ground, np.maximum(ground, 0))
    def go(bed, t, p, g, fz, lat, side, wrap, ok=None):
        now = ice_.ice(bed, t, p, g, side, 12000, wrap=wrap, sinks=False, ok=ok)[0]; r = ice_.ice_age(bed, t, p, g, lat, side, start=now, wrap=wrap, ok=ok, frozen=fz); return [now, r[0], r[1], r[2], r[3], r[5], r[6]]
    maps = (z, temp, rain, ground, frozen.astype('f4'))
    if w.flat: a = [bigger(x, 2) for x in go(*(np.stack([smaller(y, 2) for y in x]) if x.ndim == 3 else smaller(x, 2) for x in maps), np.repeat(lats(H // 2)[:, None], W // 2, 1), b['cell'] * 2000, True)]
    else:
        S, n = 40., 460; side = np.degrees(np.pi / 2 - 2 * np.arcsin(np.clip(np.hypot(*(np.mgrid[0:n, 0:n] - (n - 1) / 2)) * S / 12742, 0, 1))); poles = [go(*(ice_.polar(x, north, S, n) for x in maps), side, S * 1e3, False, side > 0) for north in (True, False)]
        a = [ice_.unpolar(x, y, S) for x, y in zip(*poles)]
    now, lie, sunk, fast, cold, stay, gain = a; warm = temp.mean(0) + cold - (z + lie - ground) * ice_.FALL; lie = np.where(lie > 30, lie, 0)
    return np.where(now > 30, now, 0), lie, age_maps(lie, z, sunk, fast, warm, stay, gain, b['cell'])


def after(g, b, k, age, seed, log=print):
    """Ice ages over the carved ground g, rivers on the shelf while the sea is low, the sea comes back, deltas grow into it, water of today."""
    sh = (g.h, g.w); z, till = iced(g, b, k, age, seed); g.z = z.astype('f4').ravel().copy(); g.laid = g.laid + till.ravel(); g.room[:] = 0
    g.zero, g.years, g.lift = LOW_SEA, 0., np.zeros_like(g.lift)
    for i in range(3): g.water(2); g.step(5e4, look=False)
    g.zero, g.shelf, g.keep = 0., (1., 1.5e-4), .6; g.wet = carve.shores(g.z, g.wet, 0., g.h); before = g.z.copy(); g.water(3); g.step(8e3, float_up=False, look=False); g.new = np.where(g.ends > 0, g.z - before, 0) * (before <= 0); g.water(4)
    return g


def run(w, log=print):
    """Worlds of ours: everything. The Earth and its mirror: what water, ice and wind do on the ground that is there."""
    t0 = time.time(); carved = w.has('raw'); b = bare(w) if carved else None
    if carved: f, fine = carve_world(w, b, log)
    return f, fine


def carve_world(w, b, log, k=4, seed=1, only=None):
    """All lands, one box each, several at once. Gives maps in fine cells (5 km)."""
    t0 = time.time(); boxes, own = lands(b['raw']); boxes = boxes if only is None else boxes[:only]; todo = sorted(range(len(boxes)), key=lambda i: -(boxes[i][1] - boxes[i][0]) * (boxes[i][3] - boxes[i][2])); quiet = lambda *a, **o: None
    log(f'  {len(boxes)} boxes, the biggest: {[boxes[i] for i in todo[:4]]}', flush=True); many = lambda a: np.repeat(np.repeat(a, k, 0), k, 1)
    def each(what):
        with ThreadPoolExecutor(min(4, os.cpu_count())) as pool: return dict(zip(todo, pool.map(what, todo)))
    g = each(lambda i: build(piece(b, *boxes[i]), seed + i, log=quiet)); log(f'  rivers have cut the mountains: {time.time() - t0:.0f} s', flush=True)
    def paste(get, out):
        for i in todo:
            r0, r1, c0, c1 = boxes[i]; col = np.arange(c0 * k, c1 * k) % (W * k); m = many(own[r0:r1][:, np.arange(c0, c1) % W] == i); a = get(i).reshape(m.shape); part = out[r0 * k:r1 * k][:, col]; part[m] = a[m]; out[r0 * k:r1 * k, col] = part
        return out
    sea = bigger(b['raw'], k); z = smaller(paste(lambda i: g[i].z, sea.copy()), k); now, lie, age = ice_times(w, b, z); log(f'  ice ages: {time.time() - t0:.0f} s', flush=True)
    each(lambda i: after(g[i], piece(b, *boxes[i]), k, piece(age, *boxes[i]), seed + i)); log(f'  ice has dug, the sea fell and rose: {time.time() - t0:.0f} s', flush=True)
    def index(i):
        r0, r1, c0, c1 = boxes[i]; d = g[i].down; n = (c1 - c0) * k; return np.where(d < 0, -1, (d // n + r0 * k) * (W * k) + (d % n + c0 * k) % (W * k)).astype('i4')
    blank = lambda kind, v=0: np.full((H * k, W * k), v, kind)
    f = dict(z=paste(lambda i: g[i].z, sea), q=paste(lambda i: g[i].q, blank('f4')), level=paste(lambda i: g[i].level, blank('f4', -1e9)), laid=paste(lambda i: g[i].laid, blank('f4')), sea=paste(lambda i: g[i].ends, blank('u1', 1)),
             sink=paste(lambda i: g[i].sink, blank('u1')), new=paste(lambda i: g[i].new, blank('f4')), down=paste(index, blank('i4', -1)))
    return dict(now=now, lie=lie, age=age, own=own), f
