"""Helper of s6_rivers: ice on land. Snow that outlives the summer piles up and flows away under its own weight (shallow ice, Glen's law) until
as much melts at the edge as falls in the middle. Works on maps with square cells; the round Earth is done as two maps, one around each pole.

Melting: positive degree days, with days that differ from the month's mean (Calov and Greve 2005). Colder and drier higher up on the ice itself."""
import numpy as np
from math import erfc, exp, sqrt, pi
from numba import njit, prange
from world import *

FALL = 6.0e-3        # C colder for every metre up, the same as in the whole system
SPREAD = 4.5         # C, how much days of one month differ
MELT = 7.            # mm of water that one degree melts in a day, snow and ice together
DRYAIR = 400.        # mm of water a year that wind and sun take straight from snow at 0 C; in the cold as much less as the air holds less vapour, a tenth at -25 C (the air of an ice age is dry: where hardly any snow falls no ice grows); more the higher it lies, and under the high sun of low latitudes, see sunny()
FULL = 30.           # C below zero at which the air is as good as full of vapour and takes nothing more: why the middle of Antarctica keeps its ice though hardly any snow falls there
FLOW = 1.1e-5        # 1/(m3 a), 2 A (rho g)^3 / 5 for ice of about -8 C
FASTEST = 4e7        # m2 a year: no ice spreads faster than this (200 m a year, 1 km thick, on a fall of 5 in 1000); keeps the steps of time long enough
LEVELS = np.arange(-500, 9001, 250.)


@njit(parallel=True, cache=True)
def tables(temp, fall, ground, out, drier, spread, melt, dryair):
    """Growth of ice (m of ice a year) for every cell and height of the ice's surface. temp, fall by month at `ground`."""
    for i in prange(out.shape[1]):
        for l in range(out.shape[0]):
            z = -500 + 250. * l; up = (z - ground[i]) * 6.0e-3; b = 0.
            for m in range(12):
                t = temp[m, i] - up; p = fall[m, i] * (exp(-drier * max(up, 0.)) if up > 0 else 1.)
                white = min(max((2.5 - t) / 5., 0.), 1.); warm = spread * exp(-t * t / (2 * spread * spread)) / sqrt(2 * pi) + t * .5 * erfc(-t / (spread * sqrt(2.)))
                b += p * white - warm * 30.44 * melt[i] - dryair[i] * (1 + .21e-3 * max(z, 0.)) / 12 * exp(22.46 * min(t, 0.) / (272.6 + min(t, 0.))) * max(1 + min(t, 0.) / FULL, .03)
            out[l, i] = b / 917.


@njit(parallel=True, cache=True)
def spread_out(H, bed, grow, live, area_side, years, flow, sea, calve, wrap, sink_time, smooth_every):
    """Lets the ice flow for `years`. H thickness, bed, grow: table of growth by level, live: cells that may carry ice. Gives the mean speed (m/a) too."""
    h, w = H.shape; d = area_side; s = np.empty((h, w), np.float32); D = np.zeros((h + 1, w + 1), np.float32); new = H.copy(); t = 0.; n = 0; sunk = np.zeros((h, w), np.float32)
    while t < years:
        for r in prange(h):
            for c in range(w): s[r, c] = max(bed[r, c] - sunk[r, c], -1e4) + H[r, c] if H[r, c] > 0 else max(bed[r, c] - sunk[r, c], sea)
        tops = np.zeros(h + 1, np.float32)
        for r in prange(1, h):
            big = 0.
            for c in range(w + 1):
                a = c - 1; b = c
                if wrap: a %= w; b %= w
                elif a < 0 or b >= w: D[r, c] = 0; continue
                t0 = H[r - 1, a] + H[r - 1, b] + H[r, a] + H[r, b]
                if t0 <= 0: D[r, c] = 0; continue
                t0 *= .25; gx = (s[r - 1, b] + s[r, b] - s[r - 1, a] - s[r, a]) / (2 * d); gy = (s[r, a] + s[r, b] - s[r - 1, a] - s[r - 1, b]) / (2 * d)
                v = min(flow * t0 ** 5 * (gx * gx + gy * gy), FASTEST); D[r, c] = v; big = max(big, v)
            tops[r] = big
        dt = min(.22 * d * d / max(tops.max(), 1.), 20., years - t + 1e-6)
        for r in prange(1, h - 1):
            for c in range(w):
                e, g = c + 1, c - 1
                if wrap: e %= w; g %= w
                elif g < 0 or e >= w: continue
                if not live[r, c]: new[r, c] = 0; continue
                l = min(max((s[r, c] + 500) / 250., 0.), grow.shape[0] - 1.001); i = int(l); b = grow[i, r, c] * (i + 1 - l) + grow[i + 1, r, c] * (l - i)
                if b <= 0 and H[r, c] <= 0 and H[r, e] <= 0 and H[r, g] <= 0 and H[r - 1, c] <= 0 and H[r + 1, c] <= 0 and H[r - 1, e] <= 0 and H[r - 1, g] <= 0 and H[r + 1, e] <= 0 and H[r + 1, g] <= 0: new[r, c] = 0; continue
                de = .5 * (D[r, c + 1] + D[r + 1, c + 1]); dg = .5 * (D[r, c] + D[r + 1, c]); dn = .5 * (D[r, c] + D[r, c + 1]); ds = .5 * (D[r + 1, c] + D[r + 1, c + 1])
                q = (de * (s[r, e] - s[r, c]) - dg * (s[r, c] - s[r, g]) + ds * (s[r + 1, c] - s[r, c]) - dn * (s[r, c] - s[r - 1, c])) / (d * d)
                x = H[r, c] + dt * (q + b); under = sea - (bed[r, c] - sunk[r, c])
                if under > 0 and x > 0:
                    if (not live[r, e]) or (not live[r, g]) or (not live[r + 1, c]) or (not live[r - 1, c]) or H[r, e] <= 0 or H[r, g] <= 0 or H[r + 1, c] <= 0 or H[r - 1, c] <= 0: x -= dt * calve * under / d * max(x, 50.)
                    if under > 700 and x < under * 1.12: x = 0.
                new[r, c] = max(x, 0.)
        H, new = new, H; t += dt; n += 1
        if sink_time > 0 and n % smooth_every == 0:
            dtt = dt * smooth_every
            for r in prange(h):
                for c in range(w): sunk[r, c] += (.28 * H[r, c] - sunk[r, c]) * (1 - exp(-dtt / sink_time))
    speed = np.zeros((h, w), np.float32)
    for r in prange(1, h - 1):
        for c in range(1, w - 1):
            if H[r, c] > 10:
                gx = (s[r, c + 1] - s[r, c - 1]) / (2 * d); gy = (s[r + 1, c] - s[r - 1, c]) / (2 * d); speed[r, c] = flow * H[r, c] ** 4 * sqrt(gx * gx + gy * gy) ** 3
    return H, sunk, speed, n


def sunny(lat):
    """What sun and dry air take from snow, by latitude: glaciers of the tropics and of Tibet lose most of their ice that way. 1 from 55 degrees on."""
    return (DRYAIR * np.maximum(np.cos(np.radians(lat)) ** 2 / .33, 1)).astype('f4')


def colder(lat, sea_km, open_km, land=4., high=17., near_sea=3., within=900., dry=1500., least=.3, start=20.):
    """Summers of an ice age, where no ice lies: `land` C colder at the equator, `land + high` from 60 degrees on, `near_sea` more near the sea, because cold seas freeze over
    or lose their warm currents (Tierney and others 2020). sea_km: way to the sea, open_km: to the deep sea that is free of ice all year today; far from it little snow is left.
    Gives the change in C and what is left of snow and rain."""
    far = np.clip((np.abs(lat) - start) / (60 - start), 0, 1); cold = -(land + far * (high + near_sea * np.exp(-sea_km / within))); return cold.astype('f4'), np.maximum(np.exp(-np.maximum(open_km - 500, 0) / dry), least).astype('f4')


def ice(bed, temp, fall, ground, side, years, deep=1500., sea=0., start=None, wrap=True, sinks=True, drier=.05, flow=FLOW, calve=2., melt=MELT, ok=None, dark=1., dryair=DRYAIR):
    """Ice after `years`. All maps h x w with square cells of `side` m; temp C and fall mm by month, as they are at the height `ground`."""
    h, w = bed.shape; g = np.empty((len(LEVELS), h * w), 'f4'); tables(temp.reshape(12, -1).astype('f4'), fall.reshape(12, -1).astype('f4'), ground.ravel().astype('f4'), g, drier, SPREAD, (melt * np.broadcast_to(np.asarray(dark, 'f4'), bed.shape)).ravel().astype('f4'), np.broadcast_to(np.asarray(dryair, 'f4'), bed.shape).ravel().copy()); g = g.reshape(-1, h, w)
    live = (bed > sea - deep) & (True if ok is None else ok); H = np.zeros((h, w), 'f4') if start is None else start.astype('f4').copy()
    return spread_out(H, bed.astype('f4'), g, live, float(side), float(years), flow, float(sea), calve, wrap, 3000. if sinks else 0., 50) + (g,)


def ice_age(bed, temp, fall, ground, lat, side, sea=-110., stages=6, years=10000, back=8., reach=500., start=None, wrap=True, ok=None, drier=.06, colds={}, frozen=None, dust=10., dust_km=1000., parched=1., **kw):
    """The greatest ice of an ice age. The ice cools its own surroundings (`back` C, `reach` km around), that is how it gets far into lands that would melt it alone.
    Dust from dry ground around makes snow dark, so it melts faster (Krinner and others 2006: why Siberia stayed free of ice).
    Gives thickness, how far the ground sank, the mean speed while the ice grew (m/a), the change in C, what is left of the snow, the share of the time that ice lay there, what it gained or melted a year on the whole (m)."""
    from scipy.ndimage import gaussian_filter as gf, distance_transform_edt as edt
    lie = np.zeros(bed.shape, 'f4') if start is None else start; m = ('nearest', 'wrap') if wrap else 'nearest'; pad = bed.shape[1] // 2 if wrap else 1; km = side / 1000
    way = lambda x: edt(np.pad(~x, ((0, 0), (pad, pad)), mode='wrap' if wrap else 'edge'))[:, pad:-pad] * km
    deep = bed < sea - 300; cold, left = colder(lat, way(bed < 0), way(deep & (np.abs(lat) < 60 if frozen is None else frozen < .5)), **colds)
    thirst = np.clip(temp + 5, 0, None).sum(0) * 4.2; bare = gf(((fall.sum(0) < parched * thirst) & (bed > 0)).astype('f4'), dust_km * 1000 / side / 2, mode=m)      # Oudin's formula with a middling sun
    fast, stay, more = (np.zeros(bed.shape, 'f4') for _ in range(3))
    for i in range(stages):
        near = gf((lie > 50).astype('f4'), reach * 1000 / side / 2, mode=m); d = (cold - back * np.maximum(near, (lie > 50) * .5)).astype('f4'); lie, sunk, speed, n, g = ice(bed, temp + d, fall * left * np.exp(drier * d), ground, side, years, sea=sea, start=lie, wrap=wrap, ok=ok, dark=1 + dust * bare, **kw); fast += speed / stages; stay += (lie > 50) / stages
        l = np.clip((bed - sunk + lie + 500) / 250, 0, len(LEVELS) - 1.001); j = l.astype(int); take = lambda q: np.take_along_axis(g, q[None], 0)[0]; more += np.where(lie > 0, np.clip(take(j) * (j + 1 - l) + take(j + 1) * (l - j), -8, 3), 0) / stages
    return lie, sunk, fast, d, left, stay, more


def snow_line(temp, fall, ground, on, gather=2.5, drier=.05, dryair=DRYAIR):
    """The height (m) from which on more snow falls in a year than melts, for the cells `on`; 9999 where there is none. gather: wind and avalanches bring so many times more snow into the
    hollows of high mountains than falls on the whole."""
    i = np.nonzero(on.ravel())[0]; g = np.empty((len(LEVELS), len(i)), 'f4'); out = np.full(on.size, 9999, 'f4'); tables(temp.reshape(12, -1)[:, i].astype('f4'), gather * fall.reshape(12, -1)[:, i].astype('f4'), ground.ravel()[i].astype('f4'), g, drier, SPREAD, np.full(len(i), MELT, 'f4'), np.broadcast_to(np.asarray(dryair, 'f4'), on.shape).ravel()[i])
    out[i] = np.where((g > 0).any(0), LEVELS[(g > 0).argmax(0)], 9999); return out.reshape(on.shape)


def glaciers(sheet, line, ground, low, high, rough=0., tongues=2.5, thick=150., near=4., reach=800., uneven=.35):
    """Ice of today on grid f. line: two snow lines, for open land and for the hollows of high mountains.
    Wide sheets are what the flowing ice of the coarse map says, made smooth, and with an edge that follows the ground: it lies further out where the land stands high over the snow line, further in
    where that is not so (`reach` m make the whole difference), it pours out through valleys, and it is uneven (`rough`, about -1 to 1, times `uneven`). Single mountains are smaller than the coarse map's cells: there ice lies on what stands above the
    snow line, and its tongues reach so far down that it covers `tongues` times as much ground. Tuned on Alaska and the southern Andes (59 and 24 of their 87 and 29 thousand km2, the rest comes
    from the coarse map); High Asia then gets 120 where 98 are real. Mean m of ice."""
    from scipy.ndimage import gaussian_filter as gf
    mode = ('nearest', 'wrap'); soft = gf(sheet.astype('f4'), near * .8, mode=mode); over = np.clip((ground + soft - line[0]) / reach, -1, 1)
    lie = np.clip((ground - gf(ground.astype('f4'), 6, mode=mode)) / 300, -1, 1)          # ice pours out through low ground and is held up by high ground
    wide = gf((sheet > 50).astype('f4'), near, mode=mode); wide = wide + np.sqrt(np.clip(4.5 * wide * (1 - wide), 0, 1)) * (.15 * over - .2 * lie + uneven * np.clip(rough, -1.5, 1.5)); wide = np.clip((wide - .5) / .08, 0, 1) * np.maximum(soft * np.sqrt(np.clip((wide - .5) / .4, 0, 1)), 80) * (soft > 15)          # thin at the edge, thicker and thicker inward, as ice stands
    share = np.clip(tongues * (high - line[1]) / np.maximum(high - low, 50), 0, 1); return np.where(wide > 50, wide, np.maximum(wide, share * thick)).astype('f4'), line[1] - (tongues - 1) * np.maximum(high - line[1], 0)


def close_up(ice, ends, ground, k, bigger):
    """The same ice on cells k times finer, m: sheets with a soft edge, and in the mountains everything that stands higher than the ends of the tongues there. ice, ends: the two things glaciers() gives."""
    sheet = bigger(np.where(ice > 155, 1, np.clip(ice / 150, 0, 1) * (ice >= 79.9)), k); tongue = np.clip((ground - bigger(np.minimum(ends, 9000), k)) / 4, 0, 150) * (bigger(ice, k) > 1)
    return np.where(sheet > .5, np.maximum(bigger(ice, k), 75), np.where(tongue > 15, tongue + 30, 0)).astype('u2')


def polar(a, north, side=20., n=920):
    """A layer of the round Earth (grid f) as a map around the pole, equal areas, `side` km cells."""
    from scipy.ndimage import map_coordinates
    Y, X = np.mgrid[0:n, 0:n] * 1. - (n - 1) / 2; rho = np.hypot(X, Y) * side; c = 2 * np.arcsin(np.clip(rho / (2 * 6371), 0, 1)); lat = np.degrees(np.pi / 2 - c); lon = np.degrees(np.arctan2(X, Y)) if north else np.degrees(np.arctan2(X, -Y))
    if not north: lat = -lat
    a = np.asarray(a); co = [np.clip((90 - lat) / 180 * H - .5, 0, H - 1), (lon + 180) / 360 * W - .5 + 2]
    return np.stack([map_coordinates(np.pad(b.astype('f4'), ((0, 0), (2, 2)), mode='wrap'), co, order=1, mode='nearest') for b in a.reshape(-1, H, W)]).reshape(a.shape[:-2] + (n, n))


def unpolar(north, south, side=20.):
    """The two maps back onto grid f."""
    from scipy.ndimage import map_coordinates
    la, lo = np.meshgrid(lats(H), lons(W), indexing='ij'); n = north.shape[0]; rho = 2 * 6371 * np.sin(np.radians(90 - abs(la)) / 2) / side; t = np.radians(lo); x = rho * np.sin(t) + (n - 1) / 2; c = (n - 1) / 2
    return np.where(la > 0, map_coordinates(north, [rho * np.cos(t) + c, x], order=1), map_coordinates(south, [-rho * np.cos(t) + c, x], order=1)).astype('f4')


def over_edge(a, lies, n=2):
    """Carries the values of iced cells n cells out over the ice's edge, so that the finer map knows how high the ice stood at the coast."""
    from scipy.ndimage import uniform_filter as mean
    a, k = np.where(lies, a, 0).astype('f4'), lies.astype('f4')
    for i in range(n): w = mean(k, 3, mode=('nearest', 'wrap')); new = (k == 0) & (w > 1e-6); a = np.where(new, mean(a * k, 3, mode=('nearest', 'wrap')) / np.maximum(w, 1e-6), a); k[new] = 1
    return a, k > 0


def scour(z, age, soft, rough, ns, ew, sea, power=12., sheet=3., passes=3, till=.12, law=.15, usual=100., pick=2.5, plane=.1):
    """What all ice ages together took from the ground. z ground (m), age: fine maps of the ice as the coarse map knows it (see age_maps in s6_rivers): top its surface, H thick, speed (m a
    year), warm C at its surface, stay share of the time it lay there, gain m of ice a year. soft 1 is middling rock, rough about -1 to 1 (joints and bands of rock, where ice plucks or not),
    ns, ew (by row) size of a cell in m, sea its height then.
    Between mountains ice gathers in the valleys like water: what falls above has to pass, so it runs fast there and digs fjords and trough lakes, deepest where most ice passes, with a sill at
    the end. Over low hills it moves as one sheet and planes them off. Thin ice on high plateaus is frozen to the ground and does nothing.
    power, sheet: m dug for every m a year of speed, in valleys and under sheets. law: small tongues dig nearly as much as big ones (power of speed / usual), so all valleys grow deeper.
    pick: how much more a sheet digs in hollows, where it is thick and warm, than on tops; plane: how much it evens out low hills. All tuned on the relief of North America. till: share that stays on land near the ice's edge. Gives ground, loose ground laid down."""
    from scipy.ndimage import gaussian_filter as gf
    from s6_flow import steps_of, ways, gather_dry
    top, thick, warm, stay = age['top'], age['H'], age['warm'], age['stay']; new = z.copy(); lies = thick > 20; cell = ns; h, w = z.shape
    if not lies.any(): return z, np.zeros_like(z)
    far = steps_of(float(ns), np.broadcast_to(np.asarray(ew, 'f8'), (h,)).copy()); area = np.repeat(ns * np.broadcast_to(ew, (h,)), w); blank = np.zeros(h * w, np.float64)
    for i in range(passes):
        flat = gf(new, 20e3 / cell); fine = np.where(lies, np.maximum(top - new, 0), 0); face = np.where(lies, np.maximum(top + .5 * (new - flat), new), new); ends = (~lies | (new < sea - 600)).ravel().astype('u1')
        down, level, order = ways(face.astype('f4').ravel(), ends, far, .3); gain = (age['gain'] * lies).ravel() * area; through = gather_dry(np.maximum(gain, 0), np.maximum(-gain, 0), down, order).reshape(h, w)
        tongue = np.minimum(through / (cell * np.maximum(fine, 150)), 1500); tongue = .5 * tongue + .5 * gf(tongue, .7); tongue = usual * (tongue / usual) ** law
        hill = np.sqrt(gf((new - flat) ** 2, 20e3 / cell)); c = np.clip(hill / (.12 * np.maximum(thick, 400)) - .3, 0, 1)
        bed = np.clip((warm + .02 * fine + 5) / 8, 0, 1)                                                # is the ice at its bed warm enough to slide?
        dig = bed * stay * soft * (c * power * tongue * np.clip(1 + .5 * rough, .3, 2) + (1 - c) * sheet * np.minimum(age['speed'], 300) * np.clip(.6 + 1.4 * rough + pick * np.clip(hill / 80, 0, 1) ** 2 * np.clip((flat - new) / np.maximum(hill, 10), -2, 2), 0, 4)) / passes; floor = sea - .8 * fine      # ice that floats does not dig
        new = np.maximum(new - dig, np.minimum(floor, new)).astype('f4')
        flat = gf(new, 12e3 / cell); new += (flat - new) * plane * (1 - c) * bed * stay * np.clip(fine / 1500, 0, 1)
    gone = np.maximum(z - new, 0); w = np.clip(1 - stay * 1.2, 0, 1) * lies * np.clip((warm + 16) / 8, 0, 1)
    if till <= 0: return new, np.zeros_like(z)
    edge = gf(w, 20e3 / cell) * np.clip(1 + 2.4 * gf(rough, 2), .2, 3) * (new > sea); s = 350e3 / cell / 2
    near = lambda a: gf(gf(a, s), s) if max(a.shape) < 4 * s else _far(a, s)
    laid = edge * near(gone * till) / np.maximum(near(edge), 2e-3); laid = np.minimum(laid, 160)
    return new + laid, laid


def _far(a, s):
    """A very wide soft mean, done on fewer cells."""
    from scipy.ndimage import gaussian_filter as gf, zoom
    k = max(1, int(s // 6)); h, w = a.shape; p = np.pad(a, ((0, -h % k), (0, -w % k)), mode='edge'); b = gf(p.reshape(p.shape[0] // k, k, -1, k).mean((1, 3)), s * 1.41 / k); return np.repeat(np.repeat(b, k, 0), k, 1)[:h, :w]
