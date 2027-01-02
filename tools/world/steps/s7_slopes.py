"""Helper of s7_soil, and the part of it that the game's tools and step 9 call: what one small piece of ground is like. One valley has a sunny and a shady side; this says how much.

    from steps.s7_slopes import Ground, climate_at, spot
    sky = climate_at(w, row, col)                 # what the big map says for this place (row, column on grid f)
    g = Ground(z, cell, sky)                      # z: heights in m (rows from north to south, columns from west to east), cell: m. Any size, from 1 m to about 100 m a cell
    g.sunny(month)          MJ/m2 a day on the ground as it lies, with shadows and clouds         g.sunny(month, hour)  W/m2 at that hour of the sun's clock (12 is noon)
    g.share(month)          the same against flat open ground: 1 is as much, .3 is deep shade
    g.warm(month, hour)     C just above the ground (10 cm)                                       g.warm(month)         mean of the day and night
    g.ground_warm(month)    mean heat of the ground's skin, C: what seeds, snow and insects feel
    g.cold_air(month)       K that air gathering in hollows is colder at dawn than on the slopes
    g.windy(month)          m/s at 2 m                                                            g.windy(month, from_=270) with wind out of the west
    g.damp(month)           0 to 1, water in the soil a root can reach                            g.snow(month)         mm of water lying as snow
    g.lack                  mm a year that plants would drink but don't get. The best single number for forest or open ground (Stephenson 1990)
    g.deep                  m of loose ground over the rock
    g.water, g.above        m to the nearest water, m above it                                    g.flow                m2 of land that drains through here, per m of width
    spot(sky, slope=20, side=0)                   the same for one single slope of 20 degrees that looks north: {name: twelve months}
Months go from 0 (January) to 11. All results are numpy arrays as big as z.

How to use it on a piece of ground that is going to be built:
1. Take z about 200 m wider than the piece on every side, so that hills outside throw their shadow and send their water, and cut the edge off afterwards. 1 to 2 m a cell is fine for a land of 500 m, 5 to 10 m for a whole valley.
2. If the piece has its own river or lake, give it as water=mask; then only brooks are added, no ponds. Without it, leave out g.is_water when plants are placed: under a pond z is still the bottom of the hollow.
3. Compare spots of one piece with each other (the dampest tenth, the sunniest tenth) rather than with fixed numbers: that holds in every climate.
4. Forest or open: g.lack and g.damp. Moss, fern: damp and little g.share. Flowers, thyme, lizards: much g.share and g.ground_warm. Late frost, mist at dawn: g.cold_air. Bent trees, bare crest: g.windy(). Thin grass, rock showing: g.deep under .2.
5. Soil and the colour of bare ground: s7_soil.soil_on, which knows all of this.

    import numpy as np
    from world import World, H, W
    from steps.s7_slopes import Ground, climate_at; from steps.s7_soil import soil_on; from steps.s7_kinds import SOILS
    w = World('world4'); row, col = 400, 900                    # the square of the map (land, after steps 1 to 7)
    g = Ground(z, 2., climate_at(w, row, col))
    summer = [m for m in range(12) if g.T[m] > 5]; damp = np.mean([g.damp(m) for m in summer], 0); sun = np.mean([g.share(m) for m in summer], 0)
    fern = (damp > np.quantile(damp, .75)) & (sun < np.quantile(sun, .4)) & ~g.is_water
    soil = soil_on(w, row, col, g, patch=int(w.get('soil')[row, col])); colour = {k: '#' + SOILS[k][2] for k in np.unique(soil)}

Where the laws come from:
- Sun: where it stands by latitude, day and hour; shadows from the real skyline in 32 directions; light through clear air after Meinel 1976, with clouds after Angstrom (FAO 56).
- Warmth: balance of the ground (sun in, heat out to the sky, rest to damp and to air; the wind carries it off), FAO 56 numbers. Day and night differ as Hargreaves 1985 found, read backwards.
- Cold air: a thin skin of air cools on clear calm nights, runs downhill and fills hollows. Strength by depth of the hollow, as measured in a small English valley (COLPEX).
- Wind: faster over crests, twice the height against half the length (Taylor and Lee 1984); behind an obstacle half the wind at 5 heights, 90 % at 20 heights (wind breaks).
- Snow: melts by warmth and sun together (Hock 1999).
- Damp: a bucket by month. Sun decides how much it loses, the land above how much runs in (Beven and Kirkby 1979).
- Depth: rock turns to soil .05 mm a year, half as fast under every 35 cm more (Heimsath 1997), creep carries it from crests into hollows (diffusion, 3 to 10 l per m and year), none stays on slopes above 40 degrees."""
import heapq, math, os, sys
import numpy as np, numba as nb
from scipy.special import ndtr
from scipy.ndimage import gaussian_filter, maximum_filter, minimum_filter, distance_transform_edt, label, map_coordinates, maximum, minimum_position
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *

# ---- knobs ----
SIDES = 32            # directions of the skyline
AIR = .7              # share of sunlight that clear air lets through when the sun is overhead (Meinel)
BRIGHT = .2           # share of sunlight that grass and earth throw back (FAO 56: .23)
DRINKS = .8           # share of the heat that goes into water where the ground is wet
ROUGH = .03           # m: grass
CREEP = .004          # m2 a year: how fast soil creeps downhill (Braun 2001: .003, others .001 to .01)
MAKES, HALF = 5e-5, .35    # m a year of new soil from bare rock; m of cover that halve it (Heimsath 1997: .05 mm, h0 = .5 m)
STEEP = 40.           # degrees: steeper ground keeps no soil
CRACKS = .5           # how much water thin-soiled slopes still hold in the cracks of their rock, against a metre of earth (Rempe and Dietrich 2018)
HOLLOW = .25          # how much wetter hollows are than crests that lie in the same sun
YEARS_DIFFER = .4     # how much drier or wetter than the mean a dry or a wet year is
DRY_AIR = .3          # share of the thirst that comes from dry wind and is the same on every side (Penman: a quarter to a third)
SWAY = 4.             # C: how much single days differ from the mean of their month
COLD = .95            # K that air is colder at dawn in a hollow 1 m deep, mean of all clear calm nights; grows with depth to the power .35. Clun valley, 130 m deep: more than 1 K in 45 % of the nights, more than 4 K in 12 % (Price 2011)
CREST = 4.3           # how strongly wind speeds up over a crest: tuned so that a ridge gets twice its height against half its length (Taylor and Lee 1984)
PIT = 2.              # m: deeper hollows without a way out keep their water, shallower ones are noise in the heights
SEEP = 2500.          # mm a year that sink into the ground below a pond (loam)
STREAM = .002         # m3/s: from so much water on there is a brook the whole year
MID = np.array([15.5, 45., 74.5, 105., 135.5, 166., 196.5, 227.5, 258., 288.5, 319., 349.5]); DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])


def climate_at(w, row, col):
    """What the big map knows about one cell of grid f, for Ground and spot.
    row, col may also be tables as big as z (with parts of cells, 400.5 lies between rows 400 and 401): then every spot gets the climate of its own place and nothing jumps where two pieces of ground meet."""
    if np.ndim(row):
        take = lambda a, r, c: np.stack([_between(b, r, c) for b in a.reshape(-1, *a.shape[-2:])]).reshape(a.shape[:-2] + r.shape); k, l = H // CH, W // CW; r_, c_ = (row + .5) / k - .5, (col + .5) / l - .5
        wind = take(np.asarray(w.get('wind'), 'f4'), r_, c_) if w.has('wind') else np.zeros((12, 2), 'f4'); storms = take(np.asarray(w.get('storms'), 'f4'), r_, c_) if w.has('storms') else np.full(12, 3., 'f4')
        return dict(lat=float(np.interp(np.mean(row), np.arange(H), lats(H))), up=_between(np.maximum(np.asarray(w.get('height'), 'f4'), 0), row, col), temp=take(np.asarray(w.get('temp')), row, col), rain=np.maximum(take(np.asarray(w.get('rain')), row, col), 0), wind=wind, storms=storms, sand=None)
    get = lambda n, other=None: np.asarray(w.get(n)[..., row, col], 'f4') if w.has(n) else other; r, c = row // (H // CH), col // (W // CW)
    wind = np.asarray(w.get('wind')[:, :, r, c], 'f4') if w.has('wind') else np.zeros((12, 2), 'f4'); storms = np.asarray(w.get('storms')[:, r, c], 'f4') if w.has('storms') else np.full(12, 3., 'f4')
    return dict(lat=float(lats(H)[row]), up=float(max(w.get('height')[row, col], 0)), temp=get('temp'), rain=get('rain'), wind=wind, storms=storms, sand=None)


def _between(a, r, c):
    """A table of the world (round, so columns go on at the other side) at places between its cells, without a step or a kink."""
    i, j = int(np.floor(r.min())) - 3, int(np.floor(c.min())) - 3; n, m = int(np.ceil(r.max())) + 4 - i, int(np.ceil(c.max())) + 4 - j; b = np.asarray(a[np.clip(np.arange(i, i + n), 0, a.shape[0] - 1)][:, np.arange(j, j + m) % a.shape[1]], 'f4')
    return map_coordinates(b, [r - i, c - j], order=3, prefilter=False, mode='nearest').astype('f4')


def _blur(a, width):
    """gaussian_filter, on fewer points where it is wide"""
    k = int(width / 8)
    if k < 2: return gaussian_filter(a, width, mode='nearest')
    n, m = (-(-v // k) for v in a.shape); b = np.pad(a, ((0, n * k - a.shape[0]), (0, m * k - a.shape[1])), mode='edge').reshape(n, k, m, k).mean((1, 3)); b = gaussian_filter(b, width / k, mode='nearest'); y, x = ((np.arange(v) + .5) / k - .5 for v in a.shape)
    return map_coordinates(b, np.meshgrid(y, x, indexing='ij'), order=1, mode='nearest')


@nb.njit(parallel=True, cache=True)
def _skyline(z, cell, sides, far):
    """tan of the height of the skyline, (sides, h, w). Side 0 looks north, then east, south, west. Rays grow longer step by step."""
    h, w = z.shape; out = np.zeros((sides, h, w), np.float32); steps = []; d = 1.
    while d * cell < far and d < max(h, w): steps.append(d); d = max(d + 1, d * 1.18)
    D = np.array(steps)
    for a in nb.prange(sides):
        s, c = math.sin(2 * math.pi * a / sides), -math.cos(2 * math.pi * a / sides)
        for r in range(h):
            for q in range(w):
                best = 0.
                for k in range(D.size):
                    y, x = r + c * D[k], q + s * D[k]
                    if y < 0 or x < 0 or y > h - 1 or x > w - 1: break
                    i, j = min(int(y), h - 2), min(int(x), w - 2); f, g = y - i, x - j
                    t = (z[i, j] * (1 - f) * (1 - g) + z[i + 1, j] * f * (1 - g) + z[i, j + 1] * (1 - f) * g + z[i + 1, j + 1] * f * g - z[r, q]) / (D[k] * cell)
                    if t > best: best = t
                out[a, r, q] = best
    return out


@nb.njit(cache=True)
def _flood(z, out, cell):
    """Fills hollows up from the outlets (out: True), so that from everywhere the way goes down. Gives the filled ground, the order from the outlets inwards, and the next cell on the way out."""
    h, w = z.shape; f = z.astype(np.float64).ravel(); n = h * w; done = np.zeros(n, np.bool_); order = np.empty(n, np.int64); k = 0; heap = [(0., 0)]; heap.pop(); down = np.full(n, -1, np.int64)
    for i in range(n):
        if out.ravel()[i]: done[i] = True; heapq.heappush(heap, (f[i], i))
    while heap:
        l, i = heapq.heappop(heap); order[k] = i; k += 1; r, c = i // w, i % w
        for a in range(-1, 2):
            for b in range(-1, 2):
                y, x = r + a, c + b
                if y < 0 or x < 0 or y >= h or x >= w or done[y * w + x]: continue
                j = y * w + x; done[j] = True; down[j] = i; f[j] = max(f[j], l + 1e-4 * cell); heapq.heappush(heap, (f[j], j))
    return f.reshape(h, w), order, down


@nb.njit(cache=True)
def _run(f, order, down, cell):
    """Lets water run to all lower neighbours, more to the steeper ones (m2 of land that drains through every cell), and, as brooks do, all of it to the steepest one."""
    h, w = f.shape; n = h * w; f = f.ravel(); q = np.full(n, cell * cell); one = q.copy(); end = down < 0
    for k in range(n - 1, -1, -1):
        i = order[k]; r, c = i // w, i % w; s = 0.; best = 0.
        if end[i]: continue
        for a in range(-1, 2):
            for b in range(-1, 2):
                y, x = r + a, c + b
                if (a or b) and 0 <= y < h and 0 <= x < w:
                    t = (f[i] - f[y * w + x]) / (1.4142 if a and b else 1.)
                    if t > 0: s += t ** 1.1
                    if t > best: best = t; down[i] = y * w + x
        one[down[i]] += one[i]
        if s <= 0: q[down[i]] += q[i]; continue
        for a in range(-1, 2):
            for b in range(-1, 2):
                y, x = r + a, c + b
                if (a or b) and 0 <= y < h and 0 <= x < w:
                    t = (f[i] - f[y * w + x]) / (1.4142 if a and b else 1.)
                    if t > 0: q[y * w + x] += q[i] * t ** 1.1 / s
    return q.reshape(h, w), one.reshape(h, w)


@nb.njit(cache=True)
def _pond(z, start, cells, wet):
    """Fills a hollow from its deepest spot with so many cells of water, lowest first; over the rim it stops."""
    h, w = z.shape; seen = np.zeros(h * w, np.bool_); heap = [(float(z.ravel()[start]), start)]; seen[start] = True; top = -1e9; k = 0
    while heap and k < cells:
        l, i = heapq.heappop(heap); r, c = i // w, i % w
        if l < top - 1e-3 or r == 0 or c == 0 or r == h - 1 or c == w - 1: return k                # found a way out
        top = max(top, l); wet[r, c] = True; k += 1
        for a in range(-1, 2):
            for b in range(-1, 2):
                y, x = r + a, c + b
                if 0 <= y < h and 0 <= x < w and not seen[y * w + x]: seen[y * w + x] = True; heapq.heappush(heap, (float(z[y, x]), y * w + x))
    return k


def _drain(z, cell):
    """Small dips are noise and get filled; a hollow deeper than PIT keeps its water: everything around runs to its deepest spot."""
    out = np.zeros(z.shape, bool); out[[0, -1]] = True; out[:, [0, -1]] = True; rim = out.copy()
    for _ in range(12):
        f, order, down = _flood(z, out, cell); deep = f - z > PIT
        if not deep.any(): break
        parts, n = label(f - z > 1e-3 * cell, np.ones((3, 3))); tall = maximum(f - z, parts, np.arange(1, n + 1)); low = minimum_position(z, parts, np.arange(1, n + 1))
        for p, t in zip(low, tall):
            if t > PIT: out[p] = True
    q, one = _run(f, order, down, cell); return q, one, order, down, np.flatnonzero((out & ~rim).ravel())


@nb.njit(cache=True)
def _above(z, order, down, water):
    """Height above the water that this ground drains into; where it leaves the piece of ground without meeting any, water is taken to lie 10 m deeper."""
    h, w = z.shape; f = z.ravel(); base = np.empty(h * w, np.float32)
    for i in order: base[i] = f[i] if water.ravel()[i] else f[i] - 10 if down[i] < 0 else min(base[down[i]], f[i])
    return (f - base).reshape(h, w)


def _above_zero(t, sway):
    """Mean of what lies above 0 C when single hours differ from t by sway (Calov and Greve 2005)."""
    x = t / sway; return sway * (np.exp(-x * x / 2) * .39894 + x * ndtr(x))


def sun_at(lat, month, hour):
    """(sine of the sun's height, its direction in radians clockwise from north, distance factor). hour by the sun's clock."""
    p = math.radians(lat); d = -.4091 * math.cos(2 * math.pi * (MID[month] + 10) / 365); t = (np.asarray(hour) - 12) * math.pi / 12
    s = math.sin(p) * math.sin(d) + math.cos(p) * math.cos(d) * np.cos(t); east = -math.cos(d) * np.sin(t); north = math.cos(p) * math.sin(d) - math.sin(p) * math.cos(d) * np.cos(t)
    return s, np.arctan2(east, north) % (2 * math.pi), 1 + .033 * math.cos(2 * math.pi * MID[month] / 365)


class Ground:
    def __init__(s, z, cell, climate, water=None, years=15000., far=8000., stream=STREAM):
        """water: True where a river, lake or sea lies (without it brooks and ponds are found from the flow). years: since ice or a flood last scoured the ground bare."""
        s.z = np.asarray(z, 'f4'); s.cell, s.c, s.lat, s.years = float(cell), climate, climate['lat'], years; gy, gx = np.gradient(s.z.astype('f8'), s.cell); s.east, s.north = (-gx).astype('f4'), gy.astype('f4')
        s.slope = np.hypot(gx, gy).astype('f4'); s.angle = np.degrees(np.arctan(s.slope)); s.side = (np.degrees(np.arctan2(s.east, s.north)) % 360).astype('f4')            # which way the slope looks: 0 north, 90 east, 180 south
        kind = 'f8' if np.ndim(climate['temp']) < 2 else 'f4'; s.T, s.P = np.asarray(climate['temp'], kind), np.asarray(climate['rain'], kind); s.days = DAYS.reshape((12,) + (1,) * (s.P.ndim - 1)).astype(kind); s.lift = ((climate['up'] - s.z) * 6e-3).astype('f4'); s.line = _skyline(s.z, s.cell, SIDES, far)
        s.sky = np.clip((1 / (1 + s.line ** 2)).mean(0) * .5 * (1 + 1 / np.sqrt(1 + s.slope ** 2)) ** .5 * 2 ** .5, .05, 1).astype('f4')                                   # share of the sky this ground sees
        s.clear = .85 - .5 * (1 - np.exp(-s.P / s.days / 3)); s.swing = ((.25 + .5 * s.clear) / .17) ** 2                                                                  # share of sunny hours; warmest minus coldest hour
        v = np.asarray(climate['wind'], kind); s.blow = np.hypot(v[:, 0], v[:, 1]); s.come = np.degrees(np.arctan2(-v[:, 0], -v[:, 1])) % 360; s.gusts = np.sqrt(s.blow ** 2 + 1.5 ** 2 + .6 * np.asarray(climate.get('storms', np.full(12, 3.)), kind) ** 2)
        s._kept = {}; s._water(water, stream)

    def _once(s, key, make):
        if key not in s._kept: s._kept[key] = make()
        return s._kept[key]

    # ---- sun ----
    def _light(s, month, hour):
        """Sun on the ground as it lies and on flat open ground, W/m2."""
        up, way, near = sun_at(s.lat, month, hour); top = 1361 * near * up
        if up <= .01: return np.zeros_like(s.z), 0.
        beam = 1361 * near * AIR ** ((1 / (up + .05)) ** .678) * s.clear[month]; total = (.25 + .5 * s.clear[month]) * top; soft = np.maximum(total - beam * up, .12 * top); total = soft + beam * up
        a = way / (2 * math.pi) * SIDES; i, f = int(a) % SIDES, a % 1; line = s.line[i] * (1 - f) + s.line[(i + 1) % SIDES] * f; flat = math.sqrt(1 - up * up)
        lit = np.clip((up / max(flat, 1e-3) - line) / .03 + .5, 0, 1); face = np.maximum(up + flat * (s.east * math.sin(way) + s.north * math.cos(way)), 0) / np.sqrt(1 + s.slope ** 2)
        return (beam * lit * face + soft * s.sky + BRIGHT * total * (1 - s.sky)).astype('f4'), total

    def _day(s, month):
        def make():
            a, b = np.zeros_like(s.z), 0.
            for h in np.arange(.25, 24, .5): x, y = s._light(month, h); a += x; b += y
            return a * .0018, b * .0018
        return s._once(('day', month), make)

    def sunny(s, month, hour=None): return s._light(month, hour)[0] if hour is not None else s._day(month)[0]
    def share(s, month): a, b = s._day(month); return a / b if np.min(b) > .05 else np.where(np.broadcast_to(b, a.shape) > .05, a / np.maximum(b, .05), s.sky)

    # ---- wind ----
    def _wind(s, from_):
        """Wind against open flat ground, out of one direction (degrees)."""
        def crests():                                                                             # how much faster over every crest, the same out of every direction
            fast = np.zeros_like(s.z)
            for L in (30., 100., 300., 1000.):                                                    # half lengths of hills, m
                if 1.5 * s.cell < L < .25 * s.cell * max(s.z.shape): fast = np.maximum(fast, CREST * (s.z - _blur(s.z, L / s.cell)) / L)
            return np.clip(1 + fast, 1, 2)
        def make():
            a = (from_ % 360) / 360 * SIDES; i, f = int(a) % SIDES, a % 1; t = s.line[i] * (1 - f) + s.line[(i + 1) % SIDES] * f; lee = 1 - np.exp(-1 / (8 * np.maximum(t, 1e-3))); return (lee * s._once('crests', crests)).astype('f4')
        if np.ndim(from_):                                                                        # every spot has its own: between the two nearest of 32 directions
            u = np.asarray(from_) % 360 / 11.25; i = np.floor(u).astype(int) % 32; f = (u % 1).astype('f4'); out = np.zeros_like(s.z)
            for k in np.unique(np.concatenate([np.unique(i), (np.unique(i) + 1) % 32])): out += np.where(i == k, 1 - f, np.where((i + 1) % 32 == k, f, 0)) * s._wind(k * 11.25)
            return out
        return s._once(('wind', round(from_ / 11.25) % 32), make)

    def windy(s, month=None, from_=None):
        """m/s at 2 m. Without a direction: half the time out of the main one, else out of any. Without a month: the year."""
        if month is None: return np.mean([s.windy(m, from_) for m in range(12)], 0)
        speed = .75 * s.gusts[month]
        if from_ is not None: return speed * s._wind(from_)
        main = s.blow[month] / s.gusts[month]; any_ = s._once('any wind', lambda: np.mean([s._wind(d) for d in range(0, 360, 45)], 0)); return s._once(('windy', month), lambda: speed * (main * s._wind(s.come[month]) + (1 - main) * any_))

    # ---- water ----
    def _water(s, water, stream):
        P, T = s.P, s.T; pet = s._thirst(1.); run = np.maximum(np.maximum(P - pet, 0).sum(0) - 50, .02 * P.sum(0)); q, one, s.order, s.down, pits = _drain(s.z, s.cell); s.flow = (q / s.cell).astype('f4'); s.stream = (one * run / 1000 / 3.156e7).astype('f4')      # m3/s
        wet = (s.stream > stream) if water is None else np.asarray(water, bool) | (s.stream > stream); s.is_water = wet
        loss = (np.maximum((pet - P).sum(0), 0) + SEEP) / 1000; lasts = np.broadcast_to(run / 1000 / loss, s.z.shape).ravel()                                                 # m a year that a pond loses to the air and the ground
        for i in pits if water is None else (): _pond(s.z, i, int(one.ravel()[i] * lasts[i] / s.cell ** 2), wet)
        s.water = (distance_transform_edt(~wet) * s.cell).astype('f4') if wet.any() else np.full_like(s.z, 1e5); s.above = np.maximum(_above(s.z, s.order, s.down, wet), 0)

    def _thirst(s, sun):
        """mm a month that air and sun would take; sun against flat ground (number, or function of the month)."""
        out = []
        for m in range(12):
            t = s.T[m]; top = sum(max(float(sun_at(s.lat, m, h)[0]), 0) for h in np.arange(.5, 24)) * 1361 * .0036; k = sun(m) if callable(sun) else sun; net = (1 - BRIGHT) * (.25 + .5 * s.clear[m]) * top * k - (.2 + .8 * s.clear[m]) * (107 - t) * .0864
            e = 4098 * .6108 * np.exp(17.27 * t / (t + 237.3)) / (t + 237.3) ** 2; out.append(np.maximum(1.26 * e / (e + .0665 * np.exp(-s.c['up'] / 8434)) * net / 2.45, 0) * DAYS[m] * (t > -10))
        return np.array(out) if not callable(sun) else out

    def _buckets(s):
        """Soil water (0 to 1), snow (mm), by month, and what plants lack (mm a year): the mean of dry, normal and wet years."""
        def make():
            sun = [s.share(m) for m in range(12)]; flat = s._thirst(1.); pet = [(1 - DRY_AIR) * a + DRY_AIR * b for a, b in zip(s._thirst(lambda m: sun[m]), flat)]; hold = (CRACKS + (1 - CRACKS) * np.clip(s.deep, 0, 1.5)) * 150
            run_in = np.log(np.maximum(s.flow, s.cell) / np.maximum(s.slope, .01)); run_in = np.clip((run_in - np.median(run_in)) / 6, -.5, 1.2); near = np.exp(-s.above / .6) * np.exp(-s.water / 300); D, S = np.zeros((12,) + s.z.shape, 'f4'), np.zeros((12,) + s.z.shape, 'f4'); lack = np.zeros_like(s.z)
            air = [s.T[m] + s.lift for m in range(12)]; cold = [np.clip((2.5 - t) / 5, 0, 1) for t in air]; can = [(1.8 + .22 * s.sunny(m)) * _above_zero(air[m], np.sqrt(SWAY ** 2 + s.swing[m] ** 2 / 8)) * DAYS[m] for m in range(12)]      # mm of snow the warmth of the month could melt
            for rich in (1 - YEARS_DIFFER, 1., 1 + YEARS_DIFFER):
                wet, snow = .5 * hold, np.zeros_like(s.z)
                for year in range(3):
                    for m in range(12):
                        fall = rich * s.P[m]; snow = snow + fall * cold[m]; melt = np.minimum(snow, can[m]); snow = snow - melt; wet = wet + fall * (1 - cold[m]) + melt; want = pet[m] * np.where(snow > 10, .15, 1); take = np.minimum(want * np.clip(1.3 * wet / hold, 0, 1), wet * .95); wet = wet - take
                        over = np.maximum(wet - .75 * hold, 0); wet = np.minimum(wet, hold) - .5 * np.minimum(over, .25 * hold)
                        if year == 2: feed = float(np.clip(over.mean() / 40, 0, 1)); D[m] += np.clip(np.maximum(wet / hold + HOLLOW * run_in * (.3 + .7 * feed), near), 0, 1) / 3; S[m] += snow / 3; lack += (want - take) * (1 - near) / 3
            return D, S, np.maximum(lack, 0)
        return s._once('buckets', make)

    def damp(s, month): return s._buckets()[0][month]
    def snow(s, month): return s._buckets()[1][month]
    @property
    def lack(s): return s._buckets()[2]

    # ---- soil ----
    @property
    def deep(s):
        """m of loose ground: what rock makes against what creeps away, over the years since ice or flood; crests are thin, feet of slopes thick."""
        def make():
            n = max(6. / s.cell, .6); z = gaussian_filter(s.z.astype('f8'), n, mode='nearest'); gy, gx = np.gradient(z, s.cell); k = CREEP / np.clip(1 - (np.hypot(gx, gy) / math.tan(math.radians(STEEP + 4))) ** 2, .08, 1)
            gain = np.gradient(k * gy, s.cell, axis=0) + np.gradient(k * gx, s.cell, axis=1); warm = np.clip(.3 + .05 * s.T.mean(0) + .0004 * s.P.sum(0), .2, 2.5); h = np.full(s.z.shape, .05); dt = s.years / 60             # m a year that stays (+) or goes (-)
            for i in range(60): h = np.clip(h + dt * (1.3 * MAKES * warm * 2 ** (-h / HALF) + gain), .02, 12)
            return (h * np.clip((STEEP - np.degrees(np.arctan(s.slope))) / 8, 0, 1)).astype('f4')
        return s._once('deep', make)

    # ---- warmth ----
    def _hollow(s):
        """m below the rim, where air can't run off, for hollows and valleys of every width."""
        def make():
            out = np.zeros_like(s.z)
            for R in (20., 60., 200., 600., 1800.):
                n = int(R / s.cell) * 2 + 1
                if 3 <= n <= min(s.z.shape): out = np.maximum(out, gaussian_filter(minimum_filter(maximum_filter(s.z, n, mode='nearest'), n, mode='nearest'), .12 * R / s.cell) - s.z)      # smoothed: the filters are square, lakes of cold air are not
            return gaussian_filter(out, 1)
        return s._once('hollow', make)

    def ground_warm(s, month): return s.warm(month, None, 1.)

    def cold_air(s, month):
        d = s._hollow(); night = sum(sun_at(s.lat, month, h)[0] < 0 for h in np.arange(.5, 24)); floor = s._once('floor', lambda: gaussian_filter(maximum_filter(d, int(min(600 / s.cell, 150)) * 2 + 1), max(2, min(100 / s.cell, 40)))); fill = np.clip((d / np.maximum(floor, 1) - .35) / .5, 0, 1)
        return (COLD * np.maximum(d, 0) ** .35 * fill * s.clear[month] * (1 - math.exp(-night / 5)) * np.exp(-np.maximum(.75 * s.gusts[month] - 1, 0) / 6) * np.clip(1.3 - s.slope, .3, 1)).astype('f4')

    def warm(s, month, hour=None, part=.35):
        """part: how much of the heat of the ground's skin is felt: .35 at the height of a flower, 1 in the skin itself."""
        if hour is None: return np.mean([s.warm(month, h, part) for h in range(1, 24, 2)], 0)
        t = s.T[month]; up = sun_at(s.lat, month, hour)[0]; rise = next((h for h in np.arange(0, 12.1, .25) if sun_at(s.lat, month, h)[0] > 0), 12.); h = hour % 24                                 # coldest at sunrise, warmest at three
        if rise <= h <= 15: day = -math.cos(math.pi * (h - rise) / max(15 - rise, 1))
        else: day = math.cos(math.pi * ((h - 15) % 24) / (24 - 15 + rise))
        air = t + .5 * s.swing[month] * day + s.lift; net = (1 - BRIGHT) * s._light(month, hour)[0] - (.2 + .8 * s.clear[month]) * (107 - t) * s.sky; flow = net * np.where(net > 0, .85 * (1 - DRINKS * s.damp(month)), .5)
        carry = math.log(2 / ROUGH) * math.log(20 / ROUGH) / (.41 ** 2 * np.maximum(s.windy(month), .7)); skin = np.clip(flow * carry / 1200, -6, 32); dawn = np.exp(-((h - rise + 12) % 24 - 12) ** 2 / (18 if h < rise or h > 15 else 3)) if up < .2 else 0.
        return np.where(s.snow(month) > 15, np.minimum(air + .6 * part * skin, air), air + part * skin).astype('f4') - s.cold_air(month) * dawn


def spot(climate, slope=0., side=180., **kw):
    """One slope without anything around it: slope in degrees, side it looks to (0 north, 90 east, 180 south)."""
    n, cell = 21, 10.; y, x = np.mgrid[0:n, 0:n] * cell; t = math.tan(math.radians(slope)); a = math.radians(side); z = climate['up'] - t * (x * math.sin(a) - y * math.cos(a)); z = z - z[n // 2, n // 2] + climate['up']; g = Ground(z, cell, climate, **kw); m = n // 2
    at = lambda f: np.array([float(f(i)[m, m]) for i in range(12)]); return dict(sunny=at(g.sunny), share=at(g.share), noon=at(lambda i: g.warm(i, 13.)), night=at(lambda i: g.warm(i, 5.)), warm=at(g.warm), damp=at(g.damp), snow=at(g.snow), windy=at(g.windy), deep=float(g.deep[m, m]))


if __name__ == '__main__':
    w = World('earth', 'real'); lat, lon = (float(x) for x in sys.argv[1:3]) if len(sys.argv) > 2 else (40., -105.5); c = climate_at(w, int((90 - lat) / 180 * H), int((lon + 180) / 360 * W))
    for name, a in (('flat', (0, 180)), ('25 degrees north', (25, 0)), ('25 degrees south', (25, 180)), ('25 degrees west', (25, 270))):
        print(name); [print(f'  {k:6}', np.round(v, 2)) for k, v in spot(c, *a).items()]
