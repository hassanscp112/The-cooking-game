"""Helper of s9_details, for the game's tools: puts the small details on one real piece of ground. Where the paths run, where the wood is open, which patch burnt when, where each pit, heap and ant hill lies, how the mist fills this hollow at half past six.

    from steps.s9_details import place, year
    from steps.s7_slopes import Ground, climate_at
    from steps.s9_ground import Details
    P = place(w, lat, lon); D = year(P, seed=1); g = Ground(z, cell, climate_at(w, row, col))        # z: heights in m, rows from north to south; cell: m, 2 to 15 is best
    d = Details(g, P, D, seed=1)                  # trees=..., burnt=... if you know better which cells carry wood (0 to 1) or how many years ago they burnt
    d.trees, d.burnt, d.traffic                   maps: crowns (0 to 1), years since fire, how many animals walk here (0 to 1, above .25 one sees a path)
    d.paths()                                     lines [[(x, y), ...]] in m from the north-west corner, with their traffic
    d.map('mist_lies_in_the_hollows', day, hour)  how true a rule is on every cell, 0 to 1; lasting rules need no day
    d.things('a_pit_and_a_mound')                 [(x, y, strength, {numbers})]: single things, thrown by seed, as many per hectare as the rule says and only where it holds
    d.now(day, hour, least=.5)                    {rule: share of this ground where it is true}, what one meets here at this hour
    d = on_made('.../ground/749_1465')            the same on ground that ground.py made out of a map spot; d.at(x, y) brings a place into the metres of that spot

Where the laws come from:
- Paths: a walker takes the way that costs the least strength; climbing 100 m costs as much as 800 to 1000 m on the flat and gets dearer above 15 degrees, so steep slopes are taken slantwise (Minetti 2002). A trodden way is easier, so everyone takes it (Helbing 1997, active walkers): many small lines join into few, like brooks, towards the water.
- Fire: twice as fast for every 10 degrees uphill, half as fast downhill (McArthur 1967), faster with the wind, slower on damp ground, stops at water.
- Trees: they stand where water and deep ground are; in dry lands only along the brooks, in wet lands everywhere but on rock, in bogs, and where it burnt."""
import math
import numpy as np, numba as nb
from scipy.ndimage import distance_transform_edt, gaussian_filter, label
from steps.s9_details import *
from steps.s9_details import _F
from steps.s7_slopes import Ground, climate_at

# ---- knobs ----
COVER = {1: .97, 2: .75, 3: .7, 4: .86, 5: .9, 6: .85, 7: .22, 8: .05, 9: .15, 10: .06, 11: .03, 12: .35, 13: .012, 14: .9, 15: 0.}      # share of the land under trees, if nobody gives it (order of size: MODIS tree cover of untouched land)
GLADE = 60.           # m: usual width of a clearing
BURN_HA = 15.         # ha: middle size of one fire on a small piece of ground
EASY = .35            # a well trodden way costs so much of an untrodden one
ROUNDS = 6            # so often the animals walk and find the ways of the round before
SEE_PATH = .25        # traffic from which one sees a path

ON_LAND = ('trees', 'ground', 'flowers and fruit', 'fire and food')      # groups of rules that never lie in a river or lake

MOVES = np.array([(0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1), (1, 2), (2, 1), (1, -2), (2, -1), (-1, 2), (-2, 1), (-1, -2), (-2, -1)])


@nb.njit(cache=True)
def _less(h, k, v):                               # a small heap: push
    i = len(h); h.append((v, k))
    while i > 0:
        p = (i - 1) >> 1
        if h[p][0] <= h[i][0]: break
        h[p], h[i] = h[i], h[p]; i = p


@nb.njit(cache=True)
def _pop(h):
    top = h[0]; last = h.pop(); n = len(h)
    if n:
        h[0] = last; i = 0
        while True:
            a = 2 * i + 1
            if a >= n: break
            if a + 1 < n and h[a + 1][0] < h[a][0]: a += 1
            if h[i][0] <= h[a][0]: break
            h[i], h[a] = h[a], h[i]; i = a
    return top


@nb.njit(cache=True)
def _effort(s):
    """Strength per metre of way on a slope of s (rise over run), both ways taken together, flat is 1 (Minetti 2002)."""
    s = min(abs(s), .45) if abs(s) <= .45 else .45 + 4 * (abs(s) - .45)
    up = 280.5 * s ** 5 - 58.7 * s ** 4 - 76.8 * s ** 3 + 51.9 * s ** 2 + 19.6 * s + 2.5; down = -280.5 * s ** 5 - 58.7 * s ** 4 + 76.8 * s ** 3 + 51.9 * s ** 2 - 19.6 * s + 2.5
    return (up + max(down, 1.2)) / 5.


@nb.njit(cache=True)
def _ways(z, cell, ease, goal, moves):
    """Cheapest way from every cell to a goal: cost, next cell, order."""
    h, w = z.shape; cost = np.full(h * w, 1e18); nxt = np.full(h * w, -1, np.int64); order = np.empty(h * w, np.int64); k = 0; heap = [(0., 0)]; heap.pop(); done = np.zeros(h * w, np.bool_)
    for i in range(h * w):
        if goal.ravel()[i]: cost[i] = 0.; _less(heap, i, 0.)
    while len(heap):
        c, i = _pop(heap)
        if done[i]: continue
        done[i] = True; order[k] = i; k += 1; r, q = i // w, i % w
        for m in range(moves.shape[0]):
            y, x = r + moves[m, 0], q + moves[m, 1]
            if y < 0 or x < 0 or y >= h or x >= w or done[y * w + x]: continue
            j = y * w + x; d = cell * math.sqrt(moves[m, 0] ** 2 + moves[m, 1] ** 2); n = c + d * _effort((z[y, x] - z[r, q]) / d) * .5 * (ease[r, q] + ease[y, x])
            if n < cost[j]: cost[j] = n; nxt[j] = i; _less(heap, j, n)
    return cost, nxt, order[:k]


@nb.njit(cache=True)
def _walk(nxt, order, who):
    t = who.copy()
    for k in range(order.size - 1, -1, -1):
        i = order[k]
        if nxt[i] >= 0: t[nxt[i]] += t[i]
    return t


@nb.njit(cache=True)
def _burn(z, cell, slow, start, cells, wx, wy, moves):
    """The cells one fire takes, the quickest first."""
    h, w = z.shape; out = np.zeros((h, w), np.bool_); best = {start: 0.}; heap = [(0., start)]; n = 0
    while len(heap) and n < cells:
        t, i = _pop(heap); r, q = i // w, i % w
        if out[r, q]: continue
        out[r, q] = True; n += 1
        for m in range(16):
            y, x = r + moves[m, 0], q + moves[m, 1]
            if y < 0 or x < 0 or y >= h or x >= w or out[y, x] or slow[y, x] > 50: continue
            d = cell * math.sqrt(moves[m, 0] ** 2 + moves[m, 1] ** 2); up = math.degrees(math.atan((z[y, x] - z[r, q]) / d)); a = (moves[m, 1] * wx - moves[m, 0] * wy) / math.sqrt(moves[m, 0] ** 2 + moves[m, 1] ** 2)
            v = t + d * slow[y, x] / (2. ** (min(max(up, -10.), 30.) / 10.) * math.exp(.7 * a)); j = y * w + x
            if j not in best or v < best[j]: best[j] = v; _less(heap, j, v)
    return out


class Details:
    def __init__(s, ground, P, D=None, seed=0, trees=None, burnt=None):
        """ground: an s7_slopes.Ground. P: s9_details.place. D: s9_details.year."""
        s.g, s.P, s.D, s.seed = ground, dict(P), D, int(seed); s.z, s.cell = ground.z.astype('f8'), ground.cell; s.shape = s.z.shape; s.rng = lambda *k: np.random.default_rng([s.seed, *k]); g = ground
        s.warm_month = int(np.argmax(g.T)); wet = np.stack([g.damp(m) for m in range(12)]); s.wetness = wet.mean(0); mid = float(np.median(s.wetness)); s.damp_spot = np.clip(.5 + (s.wetness - mid) * 1.2, 0, 1)
        s.shelter = np.clip(g.windy() / max(.75 * g.gusts.mean(), .1), 0, 2); south = math.cos(math.radians(0 if s.P['lat'] < 0 else 180)); s.sunny_side = np.cos(np.radians(g.side)) * south * np.clip(np.sin(np.radians(g.angle)) / .35, 0, 1)
        s.wet = g.is_water if g.is_water.any() else g.flow >= max(np.quantile(g.flow, .998), 20 * s.cell); s.dry_bed = not g.is_water.any(); s.water, s.above = g.water, g.above            # no brook that runs all year: where the water gathers after rain
        if s.dry_bed: s.water, k = distance_transform_edt(~s.wet, return_indices=True); s.water = (s.water * s.cell).astype('f4'); s.above = np.maximum(s.z - s.z[tuple(k)], 0).astype('f4')
        s.burnt = s._fires() if burnt is None else np.asarray(burnt, 'f4'); s.trees = s._wood() if trees is None else np.asarray(trees, 'f4'); wood = s.trees > .4
        s.edge = (np.where(wood, distance_transform_edt(wood), distance_transform_edt(~wood)) * s.cell).astype('f4') if wood.any() and not wood.all() else np.full(s.shape, 999., 'f4'); s.open = np.clip(g.sky * (1 - .85 * s.trees), .1, 1); s.traffic = s._paths(); s.rest = s._rest()

    # ---- what stands and what burnt ----
    def _noise(s, width, k):
        a = gaussian_filter(s.rng(1, k).standard_normal(s.shape), width / s.cell / 2, mode='wrap'); return a / a.std()

    def _fires(s):
        F = s.P['fires']; burnt = np.full(s.shape, 999., 'f4'); ha = s.z.size * s.cell ** 2 / 1e4; r = s.rng(2); past = min(3 * F, 1500)
        if F > 5000: return burnt
        slow = np.clip(.4 + 2.5 * s.wetness, .5, 4); slow = np.where(s.g.is_water, 99., slow * np.exp(.6 * s._noise(20, 6) + .5 * s._noise(70, 7))); a = math.radians(s.P['wind_main'] + 180); size = min(BURN_HA, ha / 6)
        for year_ in np.sort(r.uniform(0, past, min(int(r.poisson(ha * past / F / size)), 400)))[::-1]:                       # old ones first, young ones over them
            i = int(r.integers(s.z.size)); n = int(np.clip(size * r.lognormal(-.3, .8), .05, ha / 2) * 1e4 / s.cell ** 2) + 1
            if slow.flat[i] < 50: burnt[_burn(s.z, s.cell, slow, i, n, math.sin(a), math.cos(a), MOVES)] = year_
        return burnt

    def _wood(s):
        g = s.g; share = COVER.get(s.P['biome'], .3); dry = np.clip((1.1 - s.P['moist']) / .6, 0, 1); bog = np.clip((s.wetness - .85) / .12, 0, 1) * (1 - dry)
        like = (.5 + 1.5 * dry) * (s.damp_spot - .5) * 2 + .6 * np.clip(g.deep / .6, 0, 1) - 1.2 * bog - 2 * np.clip((g.angle - 38) / 12, 0, 1) + .55 * s._noise(GLADE, 0) + .2 * s._noise(GLADE / 4, 1); like = np.where(g.is_water, -9, like)
        land = ~g.is_water; cut = np.quantile(like[land] if land.any() else like, 1 - share); t = np.clip(.5 + (like - cut) / .5, 0, 1) * (1 if share > .3 else .7); dies = float(np.interp(s.P['fires'], [10, 60], [.15, .97])); return (t * (1 - dies * np.interp(s.burnt, [2, 15], [1, 0]))).astype('f4')        # a fire every few years only runs through the grass

    # ---- who walks where ----
    def _paths(s):
        """Everyone grazes somewhere and drinks once a day."""
        g = s.g; wet = s.wet
        bank = wet & (gaussian_filter(g.angle, 1) < np.quantile(g.angle[wet], .5) + 1); food = np.clip(1.15 - s.trees, .1, 1) * np.clip((28 - g.angle) / 14, 0, 1) * np.clip((1800 - s.water) / 900, 0, 1) * ~wet; spots = np.where(s.rng(3).random(s.shape) < min(.02 * (s.cell / 5) ** 2, 1), food, 0)            # single herds and not a carpet
        rough = (1 + .7 * (s.trees > .85) + 6 * np.clip((g.angle - 32) / 8, 0, 1) + 2 * wet) * np.exp(.25 * s._noise(25, 4) + .3 * s._noise(90, 5)); ease = rough.copy(); total = spots.sum() + 1e-9
        for k in range(ROUNDS):
            cost, nxt, order = _ways(s.z, s.cell, ease, bank, MOVES); t = _walk(nxt, order, spots.ravel().astype('f8')).reshape(s.shape) / total; s._nxt, s._order, s._t = nxt, order, t; ease = rough * (EASY + (1 - EASY) * np.exp(-gaussian_filter(t, .7) * 1500 * (k + 1) / ROUNDS))
        return np.where(wet & (not s.dry_bed), 0, np.clip((np.log10(np.maximum(t, 1e-9)) + 3.6) / 2.6, 0, 1)).astype('f4')

    def _rest(s):
        """Where animals lie and people would camp: flat, dry feet, sheltered, near water and near a path. That is where the ground gets rich."""
        g = s.g; near = np.exp(-distance_transform_edt(s.traffic < SEE_PATH) * s.cell / 25) if (s.traffic >= SEE_PATH).any() else 0.; return np.clip(1.6 * near * np.clip((9 - g.angle) / 6, 0, 1) * np.clip((s.above - .8) / 1, 0, 1) * np.clip(1.5 - s.shelter, 0, 1) * np.exp(-s.water / 200) * np.clip(1.2 - s.trees, .2, 1), 0, 1).astype('f4')

    def paths(s, least=SEE_PATH):
        """[(traffic, [(x, y), ...])] in m from the north-west corner: each from where it begins to where it meets a bigger one or the water."""
        t = s.traffic.ravel(); on = t >= least; came = np.zeros(t.size, int)
        if not on.any(): return []
        i = np.where(on & (s._nxt >= 0))[0]; np.add.at(came, s._nxt[i], 1); used = np.zeros(t.size, bool); out = []; w = s.shape[1]
        for a in sorted((int(k) for k in i if came[k] == 0), key=lambda k: -len_(s._nxt, on, k)):
            line = [a]; used[a] = True
            while s._nxt[line[-1]] >= 0 and len(line) < 20000:
                b = int(s._nxt[line[-1]]); line.append(b)
                if used[b] or not on[b]: break
                used[b] = True
            if len(line) * s.cell > 25: out.append((round(float(t[line].mean()), 2), [(round((k % w + .5) * s.cell, 1), round((k // w + .5) * s.cell, 1)) for k in line]))
        return [(t, _soft(l)) for t, l in out]

    # ---- the rules on this ground ----
    def ground(s, month):
        """Everything about the ground that the rules ask for (GROUND in s9_laws), for every cell."""
        g = s.g; return dict(slope=g.angle, sunny_side=s.sunny_side, sun_share=g.share(month) * (1 - .8 * s.trees), open=s.open, trees=s.trees, edge=s.edge, hollow=gaussian_filter(g.cold_air(month), 30 / s.cell), damp_spot=np.clip(.5 + (g.damp(month) - np.median(g.damp(month))) * 1.2, 0, 1), water=s.water, above=s.above, shelter=s.shelter, deep=g.deep, burnt=s.burnt)

    def _all(s, day, hour_):
        month = int(np.searchsorted(np.cumsum([31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]), (day if day is not None else 196) % 365, 'right')); key = (day, hour_)
        if getattr(s, '_last', (None,))[0] != key:
            D = {k: np.asarray(v)[int(day or 0) % 365] for k, v in (s.D or {}).items()}
            if day is not None:                                                                             # snow goes by sun and hollow, not everywhere at once
                melt = np.clip(s.g.snow(month) / max(float(np.median(s.g.snow(month))), 1.), 0, 3) if np.median(s.g.snow(month)) > 1 else 1.; D['snow_cm'] = D['snow_cm'] * melt; D['snow'] = D['snow'] * melt
            E = hour({**s.P, 'fertile_spot': s.rest}, s.ground(month), D, 12. if hour_ is None else hour_); s._last = (key, E)
        return s._last[1]

    def map(s, rule, day=None, hour=None):
        """0 to 1 for every cell."""
        r = rule if isinstance(rule, dict) else next(r for r in RULES if r['id'] == rule)
        if not fits(r, s.P): return np.zeros(s.shape, 'f4')
        E = s._all(day, hour); E['reach'] = CAST[r['who']][s.P['family']][1] if r['who'] else 0.; a = np.broadcast_to(strength(r, E), s.shape).astype('f4'); return np.where(s.g.is_water, 0, a).astype('f4') if r['group'] in ON_LAND else a

    def now(s, day, hour, least=SEEN):
        out = {r['id']: float((s.map(r, day, hour) >= least).mean()) for r in RULES if not r['lasts']}; return dict(sorted(((k, round(v, 3)) for k, v in out.items() if v > 0), key=lambda a: -a[1]))

    def things(s, rule, day=None, hour=None, per_ha=None):
        """Single things. One chance per square of the land, so they neither stand in a row nor lie in heaps."""
        r = next(r for r in RULES if r['id'] == rule); E = s._all(day, hour); m = s.map(r, day, hour); n = {k: work(t, E) for k, t in r['numbers'].items()}; w, h = s.shape[1] * s.cell, s.shape[0] * s.cell
        if per_ha is None: per_ha = next((float(np.max(v)) * f for k, v in n.items() for q, f in (('logs_per_ha', 1), ('per_ha', 1), ('per_km2', .01), ('per_1000_m2', 10), ('dams_per_km', .1)) if k == q), 1e4 / float(np.mean(n['apart_m'])) ** 2 if 'apart_m' in n else 1.)
        side = 100 / math.sqrt(max(per_ha, 1e-4)); ny, nx = max(int(h / side), 1), max(int(w / side), 1); q = s.rng(5, sum(map(ord, rule))); x, y, u = (np.arange(nx)[None] + q.random((ny, nx))) * w / nx, (np.arange(ny)[:, None] + q.random((ny, nx))) * h / ny, q.random((ny, nx)); i, j = np.minimum((y / s.cell).astype(int), s.shape[0] - 1), np.minimum((x / s.cell).astype(int), s.shape[1] - 1); on = u < m[i, j] * (~s.g.is_water[i, j] if r['group'] in (*ON_LAND, 'animals') else 1)
        at = lambda v, a, b: round(float(v if np.ndim(v) == 0 else np.broadcast_to(v, s.shape)[a, b]), 2); return [(round(float(a), 1), round(float(b), 1), round(float(m[c, d]), 2), {k: at(v, c, d) for k, v in n.items()}) for a, b, c, d in zip(x[on], y[on], i[on], j[on])]


def on_made(folder, w=None, P=None, D=None, sky=None, seed=1, cell=4., **kw):
    """Details on ground that ground.py made. Without P, D and sky the world of that spot is asked: what land it is, its weather, its sun. Their own rivers, lakes, sea and depth of soil are used."""
    from ground_squares import Made
    m = Made(folder); t = m.told; k = max(int(round(cell / m.dx)), 1); mean = lambda a: np.asarray(a, 'f4')[:len(a) // k * k, :len(a) // k * k].reshape(len(a) // k, k, len(a) // k, k).mean((1, 3)); w = w or (World(t['world']) if P is None or sky is None else None)
    if P is None: P = place(w, 90 - (t['row'] + .5) * 180 / H, (t['col'] + .5) * 360 / W - 180)
    z = mean(m.table('z')); sky = {**(sky or climate_at(w, t['row'], t['col'])), 'up': float(np.median(z))}            # heights in the game are an eighth of the world's, so the weather of the map belongs to the middle of this ground
    g = Ground(z, k * m.dx, sky, water=mean(np.isfinite(m.table('water'))) > .5); g._kept['deep'] = mean(m.table('soil')); d = Details(g, P, D if D is not None else year(P, seed), seed, **kw)
    d.at = lambda x, y: (round(x - m.margin, 1), round(y - m.margin, 1)); d.made = m; return d


def len_(nxt, on, k):
    n = 0
    while k >= 0 and on[k] and n < 20000: k = int(nxt[k]); n += 1
    return n


def _soft(line):
    """The corners of the cells rubbed off."""
    a = np.array(line, 'f8'); b = np.pad(a, ((3, 3), (0, 0)), 'edge'); c = sum(b[i:len(b) - 6 + i] for i in range(7)) / 7; c[0], c[-1] = a[0], a[-1]; return [(round(float(x), 1), round(float(y), 1)) for x, y in c]
