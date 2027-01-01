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
import time
import numpy as np
from scipy.ndimage import gaussian_filter, zoom
from world import *
import s6_flow as flow, s6_water as water, s6_carve as carve, s6_ice as ice_

K = 1.5e-6          # 1/a: how fast 1 m3 of water a year on rock of middling hardness cuts, for every m of fall per m. Tuned on the Andes, Rockies and Appalachians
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
    return b | dict(cell=cell, ew=ew)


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
            g.step(yrs)
        log(f'  rivers on {cm / 1000:.0f} km cells: {steps} steps of {yrs / 1e3:.0f},000 years, {time.time() - t0:.0f} s so far', flush=True)
    return g


def steepest(cell): return min(.43 * (2000 / cell) ** .62, .7)        # how steep ground gets on the whole between two cells so far apart (99.9 % of the real mountains of the west)
