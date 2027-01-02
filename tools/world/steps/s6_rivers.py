"""Step 6: rivers, ice and waves work on the bare mountains, and water finds its way.

What happens, in order (each part in its own helper file):
 1. s6_water   what runs off every spot (from the water cycle's step, or from rain and heat alone)
 2. s6_flow    every spot gets a neighbour it drains to. A hollow stays closed where the sun takes more than its rivers bring: salt lakes, salt flats
 3. s6_carve   the mountains rise while rivers cut into them by water, slope and hardness of the rock, and lay down in plains, basins and the sea
 4. s6_ice     in ice ages snow piles up and flows; it scours round valleys, fjords and lake land, and the sea stands 110 m lower
 5. s6_coast   deltas, drowned valleys, kinds of coast; dunes, caves, stone towers; water under the ground
Worlds whose ground is carved already (the real Earth, its mirror: there is no layer `raw`) only get 2, the ice of today and 5.

Besides the layers of world.LAYERS it writes valley (m, the lowest ground in the cell, where its river runs), peaks (m, the highest), icy (m of ice in the ice ages) and the ground in
cells of 5 km (fine.npy, 4096 x 8192; fine_more.npz: q its rivers, lake, sea, down the number of the cell it drains to, level the height of the water, m, ice its thickness, m), which everything later can be cut out of.
Proof on any world: s6_proof.py. Real ground to compare with: Terrarium heights; rivers, basins and water of TDX-Hydro and GEOGloWS, climate of ERA5; forms from the places of places.json."""
import os, sys, time
from concurrent.futures import ThreadPoolExecutor
for _n, _v in (('OMP_WAIT_POLICY', 'passive'), ('GOMP_SPINCOUNT', '0'), ('KMP_BLOCKTIME', '0')): os.environ.setdefault(_n, _v)        # threads that wait must sleep: else a busy machine makes the ice 30 times slower
import numpy as np
from scipy.ndimage import gaussian_filter
from world import *
import no_river_cross
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s6_flow as flow, s6_water as water, s6_carve as carve, s6_ice as ice_, s6_coast as coast, s6_shapes as shapes
from s6_coast import FORMS, SHORES                # codes of the layers form and shore, with their words

K = 2.2e-6          # 1/a: how fast 1 m3 of water a year on rock of middling hardness cuts, for every m of fall per m. Tuned on the Andes, Rockies and Appalachians
HARDER = 1.0        # powers of ten between hard = 0 or 1 and the middle
YEARS = 6e6         # a: how long rivers work on the mountains
START = .3          # share of the mountains' height that stands when rivers begin; the rest rises while they cut
HIGHEST = (1.12, 250.)   # no ground stands higher than the unworn mountains around it times this and m more: frost, ice and slides take what rises further
CUT = 10.           # km: how long a dam a river of 1 m3/s has cut through by now; grows with the root of the water
OPEN = 1.25         # open water gives off so many times what Oudin's formula says for plants
FLOORS = (.7, 150, 60, 40)   # m: how uneven floors of mud are, and how wide in km their waves: old river arms, natural banks, fans. On dead flat ground rivers would run straight as a ruler
UNEVEN = 10.         # m of wide swells and hollows in the bare ground when rivers begin
BLOCKS = .05         # the same for every m the land is high: high land is broken into blocks that stand higher and lower, so that dry plateaus hold basins without a way out
HILLS = .04          # m of hills and hollows smaller than a big cell for every m the land is high (under 700 m still less): high land is broken land, low land is river plain
THIN_AIR = .21       # and so much more for every km of height, where the sun is strong and the air dry (Titicaca loses 1,650 mm a year where the formula says 910)
HUMID = 60.         # mm a year that run off even the driest land on the average of millions of years: deserts were green again and again, and their dead valleys are from then
LOW_SEA = -110.     # m: the sea in an ice age
LOW_TIME = 6e4      # a: how long rivers ran out over the dry shelf, in all ice ages that still show
WAVES = 5e6          # m3 a year that waves and tides take from every river mouth: the Elbe, the Loire or the Hudson bring less and keep open bays, the Po and the Rhone more and build deltas
FLOOD = 60.         # root of the m3/s that put all of a flat cell of 20 km under water
SALTY = .5            # salt is left on the ground only where less than this share of what open water loses falls as rain (Uyuni .1, Etosha .2, Chad .15)
LOBES = 50.          # km: how far the edge of the old ice runs out in lobes and back again. Ice is reckoned in cells of 40 km and would end along a straight line on even ground
WETTER = 4.         # so many times more water reached closed basins in the wettest times: the salt flats of today
DRAWN = 10.          # m3/s: from here on a river is a river on the map; three of them never meet in one point from three sides (no plus)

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
    elif w.has('evap'): run = .5 * np.maximum(rain.sum(0) - np.nan_to_num(w.get('evap').astype('f4')).sum(0), 0) + .5 * water.bucket(rain, temp, lats(H))[0].sum(0)        # two guesses, each wrong somewhere else
    else: run = water.bucket(rain, temp, lats(H))[0].sum(0)
    high = np.maximum(w.get('raw') if w.has('raw') else w.get('height'), 0) / 1000; return run, OPEN * (1 + THIN_AIR * high) * pet - rain.sum(0)


def noise(shape, cell, seed, sizes, amp=1.):
    """Uneven ground: sums of soft noise, sizes in km, each half as strong as the one before."""
    r = np.random.default_rng(seed); out = np.zeros(shape, 'f4')
    for i, s in enumerate(sizes): a = gf(r.normal(size=shape), s / cell / 2); out += a / a.std() * .5 ** i
    return out / out.std() * amp


def bare(w):
    """Everything the carving needs, on grid f, in one bag that can be cut into pieces."""
    raw = w.get('raw').astype('f4'); run, dry = wetness(w); has = lambda n, other: w.get(n).astype('f4') if w.has(n) else np.broadcast_to(np.float32(other), raw.shape)
    base = w.get('base').astype('f4') if w.has('base') else np.where(raw > 0, np.minimum(raw, gf(np.maximum(raw, 0), 15) * .5), raw)
    b = dict(raw=raw, run=run, dry=dry, up=has('uplift', 0) * 1e-6, hard=has('hard', .5), rock=has('rock', 0), base=np.minimum(base, raw), sea=ocean(w, raw).astype('f4'), lat=np.repeat(lats(H)[:, None], W, 1).astype('f4')); cell, ew = w.cell()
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


def ragged(old, cell, seed):
    """The ground of `old` on a grid twice as fine (cell km), with a coast that is not made of squares: bays and headlands of 60 km down to single cells, strong where the coast is high and rocky, weak where it is low and waves straighten it."""
    sh = (old.h, old.w); z, wet = old.z.reshape(sh), old.wet.reshape(sh) > 0; L = (~wet).astype('f4'); p = bigger(L, 2); near = bigger(gf(L, .8), 2); full = bigger(z, 2)
    up, down = bigger(gf(np.maximum(z, 1) * L, .8), 2) / np.maximum(near, 1e-3), bigger(gf(np.minimum(z, -1) * (1 - L), .8), 2) / np.maximum(1 - near, 1e-3)
    q = .5 * p + .5 * near + noise(p.shape, cell, seed, (70, 25, 10), 1.) * (.1 + .28 * np.clip(up / 200, 0, 1)) - .5; band = (near > .02) & (near < .98)          # q above 0: land
    new = np.where(q > 0, np.maximum(up * np.clip(.35 + 1.3 * q, 0, 1), 1), np.minimum(down * np.clip(-2 * q, .05, 1), -1)); same = np.where(q > 0, p > .999, p < .001)
    return np.where(band & ~same, new, full).astype('f4')


def build(b, seed=1, plan=((1, 12, .45), (2, 9, .35), (4, 5, .2)), log=print, rim=False):
    """Lets rivers work on the bag `b`. plan: (how much finer than grid f, steps, share of the time). rim: the piece ends in the middle of land. Gives the Ground in its finest grid."""
    raw, base, cell = b['raw'], b['base'], b['cell']; many = lambda a, k: np.repeat(np.repeat(a, k, 0), k, 1); t0 = time.time(); g = None
    start = np.where(raw > 0, np.clip(base + START * (raw - base), 1, None), raw); rising = np.maximum(raw - start, 0) / (YEARS * .75); tall = np.clip(gf(np.maximum(raw, 0), 2) / 1500, 0, 1)
    z = start + noise(raw.shape, cell, seed, (400, 160, 60)) * (raw > 0) * (UNEVEN + BLOCKS * gf(np.maximum(raw, 0), 2)); folds = np.where((b['rock'] == 2) | (b['rock'] == 0), .28, np.where(b['rock'] == 1, .08, .14)) * tall
    from scipy.ndimage import maximum_filter; n = int(60 / cell) | 1; highest = gf(maximum_filter(np.maximum(raw, 0), n, mode=wrap), n / 3) * HIGHEST[0] + HIGHEST[1]
    floor = np.clip(noise(raw.shape, cell, seed + 11, FLOORS[1:]), -2, 2) * FLOORS[0]
    for k, steps, share in plan:
        cm = cell * 1000 / k; yrs = YEARS * share / steps; rk = bigger(raw, k); band = carve.bands(rk, cm, seed + 7, wide=max(14e3, 2.5 * cm)) if k < 4 else bigger(band, 2)
        KK = K * 10 ** (HARDER * (1 - 2 * np.clip(bigger(b['hard'], k) + band * bigger(folds, k), 0, 1)))
        high = gf(np.maximum(rk, 0), 20 * k / cell); hills = np.clip(HILLS * high * np.minimum(high / 700, 1), 2, 60)
        if g is not None: z = ragged(g, cell / k, seed + 3 * k); z += noise(rk.shape, cell / k, seed + k, (30, 12)) * np.clip(z / 20, 0, 1) * hills
        old = g; edge = None
        if rim: edge = np.zeros(rk.shape, bool); edge[:2] = edge[-2:] = True; edge[:, :2] = edge[:, -2:] = True
        g = carve.Ground(z, bigger(rising + b['up'], k), KK, bigger(b['run'], k) / 1000, bigger(b['dry'], k) / 1000, cm, np.repeat(b['ew'] * 1000 / k, k), steep=steepest(cm), humid=HUMID / 1000, cutk=CUT, seed=seed, rim=edge, top=bigger(highest, k),
                         wet=many(b['sea'], k) > 0 if old is None else many(old.wet.reshape(old.h, old.w), 2))
        g.wave = bigger(floor, k).ravel().astype('f4')
        if old is not None: g.years = old.years; g.laid = bigger(old.laid.reshape(old.h, old.w), 2).ravel()
        for i in range(steps):
            if g.years > YEARS * .75: g.lift = bigger(b['up'], k).ravel()
            if i == 0: g.water(3 if old is None else 1)
            g.step(yrs, look=i > 0)
        log(f'  rivers on {cm / 1000:.0f} km cells: {steps} steps of {yrs / 1e3:.0f},000 years, {time.time() - t0:.0f} s so far', flush=True)
    g.run = bigger(b['run'], k).ravel() / 1000                            # from here on the rain of today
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
    up = carve.rebound(z - new, g.ns, g.ew.mean()); new = np.where(z > 0, new + up, new); new = np.where((z <= 0) & (new > -2) & (laid < 100), -2, new); new = np.minimum(new, np.maximum(g.top.reshape(sh), z)); return new.astype('f4'), laid             # what was sea stays sea, but for the biggest moraines


def steepest(cell): return min(.43 * (2000 / cell) ** .62, .7)        # how steep ground gets on the whole between two cells so far apart (99.9 % of the real mountains of the west)


def ice_times(w, b, z):
    """The greatest ice and the ice of today on ground z (grid f). Done on cells of 40 km: on the round Earth on two maps around the poles, on a flat world just as it is.
    Heat and rain are as the water cycle found them on the ground it knew: the layer `height` of the turn before, with its ice on it, or `raw` in the first turn. Taking them for the heat of bare ground would keep every ice of the turn before for ever."""
    temp, rain = w.get('temp').astype('f4'), w.get('rain').astype('f4'); ground = w.get('height'); frozen = np.repeat(np.repeat(w.get('ice').max(0), 4, 0), 4, 1) if w.has('ice') else (np.abs(b['lat']) > 62) * 1.
    ground = np.asarray(ground, 'f4'); ground = np.where(ground > 0, ground, np.maximum(ground, 0))
    def go(bed, t, p, g, fz, lat, side, wrap, ok=None):
        dry = ice_.sunny(lat); first = ice_.ice(bed, t, p, g, side, 5000, wrap=wrap, sinks=False, ok=ok, dryair=dry)[0]; r = ice_.ice_age(bed, t, p, g, lat, side, start=first, wrap=wrap, ok=ok, frozen=fz, dryair=dry)
        now = ice_.ice(bed, t, p, g, side, 12000, wrap=wrap, ok=ok, start=r[0], dryair=dry)[0]; return [now,           # the ice of today is what 12,000 warm years have left of it; some of it only lasts because it is there (Greenland)
                r[0], r[1], r[2], r[3], r[5], r[6]]
    maps = (z, temp, rain, ground, frozen.astype('f4'))
    if w.flat: a = [bigger(x, 2) for x in go(*(np.stack([smaller(y, 2) for y in x]) if x.ndim == 3 else smaller(x, 2) for x in maps), np.repeat(lats(H // 2)[:, None], W // 2, 1), b['cell'] * 2000, True)]
    else:
        S, n = 40., 460; side = np.degrees(np.pi / 2 - 2 * np.arcsin(np.clip(np.hypot(*(np.mgrid[0:n, 0:n] - (n - 1) / 2)) * S / 12742, 0, 1))); poles = [go(*(ice_.polar(x, north, S, n) for x in maps), side, S * 1e3, False, side > 0) for north in (True, False)]
        a = [ice_.unpolar(x, y, S) for x, y in zip(*poles)]
    now, lie, sunk, fast, cold, stay, gain = a; warm = temp.mean(0) + cold - (z + lie - ground) * ice_.FALL; lie = np.where(lie > 30, lie, 0)
    return np.where(now > 30, now, 0), lie, age_maps(lie, z, sunk, fast, warm, stay, gain, b['cell'])


def after(g, b, k, age, seed, log=print):
    """Ice ages over the carved ground g, rivers on the shelf while the sea is low, the sea comes back, deltas grow into it, water of today."""
    sh = (g.h, g.w); z, till = iced(g, b, k, age, seed); g.z = z.astype('f4').ravel().copy(); g.laid = g.laid + till.ravel(); g.room[:] = 0; old = g.wet.copy()
    g.zero, g.years, g.lift = LOW_SEA, 0., np.zeros_like(g.lift)
    for i in range(3): g.step(LOW_TIME / 3)
    g.zero, g.shelf, g.keep, g.waves = 0., (1., 1e-5), .8, WAVES; g.wet = carve.shores(g.z, old | g.wet, 0., g.h); before = g.z.copy()
    for i in range(5): g.water(1, quick=True); g.step(8e3 / 5, float_up=False, look=False)         # 8,000 years since the sea stands where it stands. A delta that has grown carries its river further out
    g.new = np.where(g.ends > 0, g.z - before, 0) * (before <= 0); g.water(3)
    return g


def run(w, log=print):
    """Worlds of ours: everything. The Earth and its mirror: what water, ice and wind do on the ground that is there."""
    t0 = time.time()
    if w.has('raw'): m, fine = carve_world(w, bare(w), log)
    else: m, fine = found_world(w, log), None
    for n, a in finish(w, m, fine).items(): w.put(n, a) if n in LAYERS else np.save(f'{MINE}/{w.name}/{n}.npy', a)
    if fine: os.makedirs(f'{MINE}/{w.name}', exist_ok=True); np.save(f'{MINE}/{w.name}/fine.npy', fine['z']); np.savez_compressed(f'{MINE}/{w.name}/fine_more.npz', **{n: fine[n] for n in ('q', 'lake', 'sea', 'down', 'level', 'ice')})
    log(f'  rivers, ice and coasts: {time.time() - t0:.0f} s', flush=True)


def found_world(w, log=print):
    """Water on ground that is carved already. Uses the layers valley, peaks and bed (ground under the ice), if they are there."""
    z, land = w.get('height').astype('f4'), w.get('land'); other = lambda n, a: w.get(n).astype('f4') if w.has(n) else a
    low, high, bed = other('valley', z), other('peaks', z), other('bed', z); run, dry = wetness(w); cell, ew = w.cell(); area = np.repeat(w.area(), W); mm = 1e-3 / 31.557; sea = land == 0
    now, lie, age = ice_times(w, dict(lat=np.repeat(lats(H)[:, None], W, 1), cell=cell), bed); now = np.maximum(z - bed, 0) if w.has('bed') else now; far = flow.steps_of(cell * 1000, ew * 1000); own = np.where(sea, 0, run).ravel() * area * mm; loss = (np.maximum(dry + run, 0) * ~sea).ravel() * area * mm
    down, level, order, q, sink, room = flow.settle(low.ravel(), sea.ravel().astype('u1'), own, loss, area, far, CUT); pits = np.nonzero((sink > 0) & ~sea.ravel())[0]
    stand, pan = flow.closed_lakes(low.ravel(), pits, q, loss, WETTER, H, area, flow.gather(area * ~sea.ravel(), down, order), flow.roots(down, order)); water_ = (stand > low.ravel()).reshape(H, W); from scipy.ndimage import label, maximum_filter
    n, k = label(land == 2, np.ones((3, 3))); end = np.zeros(H * W, bool); end[pits] = True; salty = np.zeros(k + 1, bool); salty[n[maximum_filter(end.reshape(H, W), 3)]] = True; salty[0] = False; water_ |= salty[n]      # a lake where water ends is salt
    return dict(z=z, low=low, high=high, sea=sea, down=down, q=q.astype('f4'), fresh=(land == 2) & ~water_ & ~pan.reshape(H, W).astype(bool), salt=water_ * 1., pan=pan.reshape(H, W) * (w.get('rain').astype('f4').sum(0) < SALTY * (dry + w.get('rain').astype('f4').sum(0))) * 1., laid=None, now=now, lie=lie, age=age, run=run, dry=dry, new=None)


def finish(w, m, fine=None):
    """Out of the river net and the ice: water lost on the way, lakes, shapes of the land, coasts, water under the ground. Gives all layers."""
    sea, z = m['sea'], m['z']; cell, ew = w.cell(); lobes = [noise((H, W), cell, 21 + i, (400, 180, 90), LOBES / cell) for i in (0, 1)]; bent = lambda a: coast.beside(a.astype('f4'), *lobes); area = np.repeat(w.area(), W); mm = 1e-3 / 31.557; own = np.where(sea, 0, m['run']).ravel() * area * mm; loss = (np.maximum(m['dry'] + m['run'], 0) * ~sea).ravel() * area * mm
    down = m['down'].copy(); m['q'] = m['q'].copy(); flow.no_crossing(down.reshape(-1), m['q'].reshape(-1), H, DRAWN); order = flow.from_ends(down); salt, pan, fresh = m['salt'] > .4, m['pan'] > .4, m['fresh'] > .4; lake = np.where(salt, 2, np.where(pan & ~fresh, 3, np.where(fresh, 1, 0))).astype('u1')
    low = m['low'].copy(); ends = sea | (down.reshape(H, W) < 0)
    flat = flow.marshes(low.ravel(), low.ravel(), ends.ravel().astype('u1'), H) * np.clip(np.sqrt(m['q'].ravel()) / FLOOD, 0, 1) * (m['q'].ravel() > 50); flat = np.maximum(flat, (m['fresh'] * ~sea).ravel())
    first = flow.gather(own, down, order); q = flow.gather_dry(own, loss * flat, down, order); q = m['q'].ravel() * q / np.maximum(first, 1e-6)        # the fine net knows better how much comes together, this one what gets lost
    temp, rain = w.get('temp').astype('f4'), w.get('rain').astype('f4'); up = (np.maximum(w.get('height'), 0) - np.maximum(z, 0)) * ice_.FALL; many = lambda a: bigger(a.astype('f4'), 4)
    if not w.has('bed'):
        ground = np.maximum(w.get('height'), 0); line = [ice_.snow_line(temp, rain, ground, ~sea & on, gather=x, dryair=ice_.sunny(np.repeat(lats(H)[:, None], W, 1))) for x, on in ((1., m['now'] + gf(m['now'], 4) > 0), (2.5, m['high'] > 300))]
        m['now'], ends = ice_.glaciers(bent(m['now']), line, np.maximum(z, 0), m['low'], m['high'], noise((H, W), cell, 11, (300, 120, 50))); m['now'] = m['now'] * ~sea
    def round_off(on, a):                                                 # no lake, salt flat or field of ice in the shape of a plus
        def switch(k, c):
            if not sea[k]: a[k] = a[c]
        flow.no_plus(on, np.where(sea, -1e9, -low), switch)
    for c in ((1, 2), (3,)):                                              # the same for bigger ones
        on = np.isin(lake, c)
        def fill(y, x): a, b = np.nonzero(on[max(y[0] - 3, 0):y[0] + 4, max(x[0] - 3, 0):x[0] + 4]); kind = lake[max(y[0] - 3, 0) + a[0], max(x[0] - 3, 0) + b[0]] if len(a) else c[-1]; o = lake[y, x] == 0; lake[y[o], x[o]] = kind; on[y, x] = True
        shapes.mend(on, shapes.wide(on), np.where(sea | (lake > 0), 1e9, 1.), fill)
    round_off((lake == 1) | (lake == 2), lake); round_off(lake == 3, lake); round_off(lake > 0, lake); round_off(m['now'] > 75, m['now'])
    if fine is not None:
        ice = ice_.close_up(m['now'], ends, fine['z'], 4, bigger); ice[fine['sea']] = 0; flow.no_plus(ice > 0, np.where(fine['sea'], -1e9, fine['z']), lambda k, c: ice.__setitem__(k, ice[c] * (not fine['sea'][k]))); fine['ice'] = ice
    under = (m['now'] > 75) & (gf((m['now'] > 75).astype('f4'), 3) > .6); lake[under] = 0                     # no rivers and lakes on top of a wide field of ice. Its water runs under it and comes out at the edge
    if fine is not None: on = (fine['ice'] > 0) & np.repeat(np.repeat(under, 4, 0), 4, 1); fine['level'][on] = fine['z'][on]; fine['q'] = np.where(on, 0, fine['q']).astype('f4'); fine['lake'][on] = 0
    wind = np.stack([np.stack([many(x) for x in y]) for y in w.get('wind')]) if w.has('wind') else np.full((12, 2, H, W), 3., 'f4'); warm_sea = many(w.get('sst').min(0)) if w.has('sst') else temp.min(0)
    bag = dict(z=z, low=low, high=m['high'], land=np.where(sea, 0, np.where((lake == 1) | (lake == 2), 2, 1)).astype('u1'), q=q.reshape(H, W) * ~sea * ~under, lake=lake, glacier=m['now'], stay=bent(m['age']['stay'] * (m['lie'] > 30)), run=m['run'], dry=m['dry'], rain=rain.sum(0),
               temp=temp.mean(0) + up, cold=temp.min(0) + up, rock=w.get('rock') if w.has('rock') else np.zeros((H, W), 'u1'), wind=wind, sea_temp=warm_sea, tide=w.get('tide').astype('f4') if w.has('tide') else None, new=m['new'], flood=flat.reshape(H, W))
    form, shore = coast.shapes(bag, cell, ew); [round_off((form == c) & ~sea, form) for i in range(6) for c in np.unique(form) if c not in (0, coast.F['lake'], coast.F['ice'])]; [round_off((shore == c) & ~sea, shore) for i in range(6) for c in np.unique(shore) if c]; form[bag['land'] == 2] = coast.F['lake']; form[m['now'] > 75] = coast.F['ice']; deep = coast.under_ground(bag, cell, ew); rel = np.maximum(m['high'] - low, 0)
    laid = m['laid'] if m['laid'] is not None else np.where(sea, 0, 150 * np.exp(-rel / 60) * (bag['stay'] < .5)); laid = laid + (form == coast.F['dunes']) * 60. + (form == coast.F['delta']) * 20.
    glacier = np.where(sea, 0, m['now']); height = np.where(sea, np.minimum(z, 0), np.maximum(z, .1)) + (glacier if w.has('raw') else 0)
    return dict(height=height, land=bag['land'], flow=bag['q'], down=down.reshape(H, W), lake=lake * ~sea, glacier=glacier, sediment=np.minimum(laid, 6e4), form=form, shore=shore, deep_water=np.minimum(deep, 3e4), valley=low.astype('f4'), peaks=m['high'].astype('f4'), icy=np.where(sea, 0, bent(m['lie'])).astype('f4'))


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
    from scipy.ndimage import distance_transform_edt as edt
    def ground(i):                                                        # the sea floor of a box runs softly into that around it
        r0, r1, c0, c1 = boxes[i]; mine = np.pad(own[r0:r1][:, np.arange(c0, c1) % W] == i, ((0, 0), (8, 8)), mode='wrap') if c1 - c0 == W else np.pad(own[r0:r1][:, np.arange(c0, c1) % W] == i, ((0, 0), (8, 8)))
        mine = np.pad(mine, ((8, 8), (0, 0))); mine[:8] = mine[8] & (r0 == 0); mine[-8:] = mine[-9] & (r1 == H); f = bigger(np.clip((edt(mine)[8:-8, 8:-8] - 1) / 6, 0, 1), k); a = g[i].z.reshape(f.shape); o = sea[r0 * k:r1 * k][:, np.arange(c0 * k, c1 * k) % (W * k)]
        return np.where((a < 0) & (o < 0), a * f + o * (1 - f), a)
    sea = bigger(b['raw'], k); z = smaller(paste(ground, sea.copy()), k); now, lie, age = ice_times(w, b, z); log(f'  ice ages: {time.time() - t0:.0f} s', flush=True)
    each(lambda i: after(g[i], piece(b, *boxes[i]), k, piece(age, *boxes[i]), seed + i)); log(f'  ice has dug, the sea fell and rose: {time.time() - t0:.0f} s', flush=True)
    def index(i):
        r0, r1, c0, c1 = boxes[i]; d = g[i].down; n = (c1 - c0) * k; return np.where(d < 0, -1, (d // n + r0 * k) * (W * k) + (d % n + c0 * k) % (W * k)).astype('i4')
    blank = lambda kind, v=0: np.full((H * k, W * k), v, kind); b_ = b; z = paste(ground, sea.copy()); wet = paste(lambda i: g[i].ends, blank('u1', 1)) > 0; q = paste(lambda i: g[i].q, blank('f4')); down = paste(index, blank('i4', -1)).ravel()
    level = paste(lambda i: g[i].level, blank('f4', -1e9)); sink = paste(lambda i: g[i].sink, blank('u1')) > 0; mm = 1e-3 / 31.557; area = np.repeat(np.repeat(w.area(), k) / k ** 2, W * k)
    net = down.reshape(z.shape)
    def to_land(c, mid): z[c] = level[c] = max(z[c], 1.); wet[c] = sink[c] = False; net[c] = next((r * W * k + x % (W * k) for r in range(c[0] - 1, c[0] + 2) for x in range(c[1] - 1, c[1] + 2) if wet[r, x % (W * k)]), -1)
    def to_sea(c, mid): z[c] = level[c] = min(z[c], -1.); wet[c] = sink[c] = True; net[c] = -1
    spots = shapes.places(dict(land=~wet, water=wet)); ids = lambda c: c[0] * W * k + c[1]
    def land_in(y, x):
        steps, to = shapes.ways_out(y, x, lambda c: wet[c], W * k)
        for c, n in steps.items():
            if n: z[c] = level[c] = .7 + .5 * n; wet[c] = sink[c] = False; dry_land[c] = True; net[c] = ids(to[c])
    def sea_in(y, x): z[y, x] = level[y, x] = np.minimum(z[y, x], -14); wet[y, x] = sink[y, x] = True; net[y, x] = -1
    dry_land = ~wet; n = shapes.mend(dry_land, spots['land'], np.where(wet, -z, 1e9), land_in); n += shapes.mend(wet, spots['water'], np.where(wet, 1e9, np.maximum(z, 0)), sea_in); del dry_land
    log(f'  islands and bays that looked like a cross: {n} changes, {time.time() - t0:.0f} s', flush=True)
    for i in range(2): flow.no_plus(~wet, z, to_land); flow.no_plus(wet.copy(), -z, to_sea)          # islands and bits of sea
    flow.open_rings(down, z.ravel()); pits = np.nonzero((sink & ~wet).ravel())[0]; loss = many(np.maximum(b['dry'] + b['run'], 0)).ravel() * area * mm; flow.dry_up(z.reshape(-1), level.reshape(-1), (sink | wet).ravel(), q.ravel(), loss, H * k); stand, pan = flow.closed_lakes(z.ravel(), pits, q.ravel().astype('f8'), loss, WETTER, H * k, area, flow.gather(area * ~wet.ravel(), down, flow.from_ends(down)), flow.roots(down, flow.from_ends(down))); stand = stand.reshape(z.shape); pan = pan.reshape(z.shape) > 0
    fall = w.get('rain').astype('f4').sum(0); pan &= many(fall < SALTY * (b['dry'] + fall))           # in green land the ground round such a lake is a meadow, not salt
    code = np.where((level > z + 3) & ~sink & ~wet & ~pan, 1, np.where(stand > z, 2, np.where(pan, 3, 0))).astype('u1'); worth = np.where(wet, -1e9, np.where((code.ravel()[down] % 3 > 0).reshape(z.shape) & (net >= 0), 1e4, 0) - z)
    def to_lake(c, mid):
        if wet[c]: return
        code[c] = code[mid]; level[c], stand[c] = level[mid], stand[mid]; z[c] = min(z[c], level[mid] - 4 if code[mid] == 1 else stand[mid] - 1)
        at, me = mid[0] * W * k + mid[1], c[0] * W * k + c[1]; way = at
        for _ in range(12): way = down[way] if way >= 0 and way != me else way
        if way != me: net[c] = at                                         # its water goes into the lake now, unless the lake runs out over it
    def to_flat(c, mid):
        if not wet[c] and code[c] == 0: code[c] = 3
    water_, flats = code % 3 > 0, code == 3; spots = shapes.places(dict(lake=water_, flat=flats))
    def lake_in(y, x):
        r, c = y[0], x[0]; a = np.arange(r - 9, r + 10).clip(0, H * k - 1); o = np.arange(c - 9, c + 10) % (W * k); i, j = np.nonzero(water_[a][:, o])
        if not len(i): return
        t = np.argmin((i - 9) ** 2 + (j - 9) ** 2); mid = (a[i[t]], o[j[t]]); way, path = ids(mid), set()
        for _ in range(300):
            way = down[way]
            if way < 0: break
            path.add((int(way // (W * k)), int(way % (W * k))))
        steps, to = shapes.ways_out(y, x, lambda c: water_[c] or c in path, W * k)
        for c, n in steps.items():
            if (n or c in path) and not wet[c]:
                code[c] = code[mid]; level[c], stand[c] = level[mid], stand[mid]; z[c] = min(z[c], level[mid] - 4 if code[mid] == 1 else stand[mid] - 1); water_[c] = True
                if c not in path: net[c] = ids(to[c])                     # its water goes into the lake now, unless the lake runs out over it
    def flat_in(y, x): o = (code[y, x] == 0) & ~wet[y, x]; code[y[o], x[o]] = 3; flats[y, x] = True
    n = shapes.mend(water_, spots['lake'], np.where(wet, 1e9, np.maximum(z, 0)), lake_in); n += shapes.mend(flats, spots['flat'], np.where(wet | (code > 0), 1e9, 1.), flat_in)
    log(f'  lakes and salt flats that looked like a cross: {n} changes, {time.time() - t0:.0f} s', flush=True)
    flow.no_plus(code % 3 > 0, worth, to_lake); flow.no_plus(code == 3, np.where(code > 0, -2e9, worth), to_flat); flow.no_plus(code > 0, worth, to_flat); fresh, salt, pan = code == 1, code == 2, code == 3
    much = smaller(wet.astype('f4'), k); seas = shapes.coast_line(much)
    part = lambda x: smaller(x.astype('f4'), k); dry_ = ~wet; share = np.maximum(part(dry_), 1e-6); flow.through_bays(down, wet.ravel(), many(seas).ravel(), H * k); flow.open_rings(down, z.ravel()); flow.no_crossing(down, q.ravel(), H * k, DRAWN); no_river_cross.part(down, q.ravel(), (wet | (code % 3 > 0)).ravel(), z.ravel(), H * k); flow.no_crossing(down, q.ravel(), H * k, DRAWN); flow.open_rings(down, z.ravel()); order = flow.from_ends(down); q = flow.gather(np.where(wet, 0, many(b['run'])).ravel() * area * mm, down, order).astype('f4').reshape(z.shape)
    level = np.where(salt, stand, np.where(fresh, level, z)).astype('f4'); flow.run_down(z.reshape(-1), level.reshape(-1), code.reshape(-1), wet.ravel(), down, order); z = coast.crooked(z, wet, *(bigger(noise((H, W), w.cell()[0], 41 + i, (160, 80, 45)), k) * 1.25 * k for i in (0, 1))); level = np.where(salt | fresh, level, z)
    net, fl = flow.coarser(down, q.ravel(), seas.ravel(), H * k, k)
    f = dict(z=np.where(seas, part(np.where(wet, z, 0)) / np.maximum(1 - part(dry_), 1e-6), part(np.where(wet, 0, z)) / share), low=smaller(np.where(wet, 1e5, z), k, 'min'), high=np.where(seas, 0, np.maximum(smaller(np.where(wet, -1e5, z), k, 'max'), 1)), sea=seas, down=net, q=fl,
             fresh=part(fresh) / share, salt=part(salt) / share, pan=part(pan) / share, laid=part(paste(lambda i: g[i].laid, blank('f4'))), new=part(paste(lambda i: g[i].new, blank('f4')) * dry_), now=now, lie=lie, age=age, run=b['run'], dry=b['dry'])
    f['low'] = np.where(seas, np.minimum(f['z'], 0), np.where(f['low'] > 9e4, 1, f['low'])).astype('f4')
    log(f'  lakes and the river net: {time.time() - t0:.0f} s', flush=True)
    return f, dict(z=z, q=q, sea=wet, lake=code, level=level, down=down)
