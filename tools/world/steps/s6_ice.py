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
FLOW = 1.1e-5        # 1/(m3 a), 2 A (rho g)^3 / 5 for ice of about -8 C
LEVELS = np.arange(-500, 9001, 250.)


@njit(parallel=True, cache=True)
def tables(temp, fall, ground, out, drier, spread, melt):
    """Growth of ice (m of ice a year) for every cell and height of the ice's surface. temp, fall by month at `ground`."""
    for i in prange(out.shape[1]):
        for l in range(out.shape[0]):
            z = -500 + 250. * l; up = (z - ground[i]) * 6.0e-3; b = 0.
            for m in range(12):
                t = temp[m, i] - up; p = fall[m, i] * (exp(-drier * max(up, 0.)) if up > 0 else 1.)
                white = min(max((2.5 - t) / 5., 0.), 1.); warm = spread * exp(-t * t / (2 * spread * spread)) / sqrt(2 * pi) + t * .5 * erfc(-t / (spread * sqrt(2.)))
                b += p * white - warm * 30.44 * melt[i]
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
                v = min(flow * t0 ** 5 * (gx * gx + gy * gy), 4e8); D[r, c] = v; big = max(big, v)
            tops[r] = big
        dt = min(.22 * d * d / max(tops.max(), 1.), 20., years - t + 1e-6)
        for r in prange(1, h - 1):
            for c in range(w):
                e, g = c + 1, c - 1
                if wrap: e %= w; g %= w
                elif g < 0 or e >= w: continue
                if not live[r, c]: new[r, c] = 0; continue
                de = .5 * (D[r, c + 1] + D[r + 1, c + 1]); dg = .5 * (D[r, c] + D[r + 1, c]); dn = .5 * (D[r, c] + D[r, c + 1]); ds = .5 * (D[r + 1, c] + D[r + 1, c + 1])
                q = (de * (s[r, e] - s[r, c]) - dg * (s[r, c] - s[r, g]) + ds * (s[r + 1, c] - s[r, c]) - dn * (s[r, c] - s[r - 1, c])) / (d * d)
                l = min(max((s[r, c] + 500) / 250., 0.), grow.shape[0] - 1.001); i = int(l); b = grow[i, r, c] * (i + 1 - l) + grow[i + 1, r, c] * (l - i)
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


def colder(lat, sea_km, open_km, land=4., high=12., near_sea=3., within=900., dry=1500., least=.3, start=30.):
    """Summers of an ice age, where no ice lies: `land` C colder at the equator, `land + high` from 60 degrees on, `near_sea` more near the sea, because cold seas freeze over
    or lose their warm currents (Tierney and others 2020). sea_km: way to the sea, open_km: to the deep sea that is free of ice all year today; far from it little snow is left.
    Gives the change in C and what is left of snow and rain."""
    far = np.clip((np.abs(lat) - start) / (60 - start), 0, 1); cold = -(land + far * (high + near_sea * np.exp(-sea_km / within))); return cold.astype('f4'), np.maximum(np.exp(-np.maximum(open_km - 500, 0) / dry), least).astype('f4')


def ice(bed, temp, fall, ground, side, years, deep=1500., sea=0., start=None, wrap=True, sinks=True, drier=.05, flow=FLOW, calve=2., melt=MELT, ok=None, dark=1.):
    """Ice after `years`. All maps h x w with square cells of `side` m; temp C and fall mm by month, as they are at the height `ground`."""
    h, w = bed.shape; g = np.empty((len(LEVELS), h * w), 'f4'); tables(temp.reshape(12, -1).astype('f4'), fall.reshape(12, -1).astype('f4'), ground.ravel().astype('f4'), g, drier, SPREAD, (melt * np.broadcast_to(np.asarray(dark, 'f4'), bed.shape)).ravel().astype('f4')); g = g.reshape(-1, h, w)
    live = (bed > sea - deep) & (True if ok is None else ok); H = np.zeros((h, w), 'f4') if start is None else start.astype('f4').copy()
    return spread_out(H, bed.astype('f4'), g, live, float(side), float(years), flow, float(sea), calve, wrap, 3000. if sinks else 0., 50) + (g,)


def ice_age(bed, temp, fall, ground, lat, side, sea=-110., stages=6, years=12000, back=8., reach=500., start=None, wrap=True, ok=None, drier=.06, colds={}, frozen=None, dust=3., dust_km=1200., parched=.6, **kw):
    """The greatest ice of an ice age. The ice cools its own surroundings (`back` C, `reach` km around), that is how it gets far into lands that would melt it alone.
    Dust from dry ground around makes snow dark, so it melts faster (Krinner and others 2006: why Siberia stayed free of ice)."""
    from scipy.ndimage import gaussian_filter as gf, distance_transform_edt as edt
    lie = np.zeros(bed.shape, 'f4') if start is None else start; m = ('nearest', 'wrap') if wrap else 'nearest'; pad = bed.shape[1] // 2 if wrap else 1; km = side / 1000
    way = lambda x: edt(np.pad(~x, ((0, 0), (pad, pad)), mode='wrap' if wrap else 'edge'))[:, pad:-pad] * km
    deep = bed < sea - 300; cold, left = colder(lat, way(bed < 0), way(deep & (np.abs(lat) < 60 if frozen is None else frozen < .5)), **colds)
    thirst = np.clip(temp + 5, 0, None).sum(0) * 4.2; bare = gf(((fall.sum(0) < parched * thirst) & (bed > 0)).astype('f4'), dust_km * 1000 / side / 2, mode=m)      # Oudin's formula with a middling sun
    for i in range(stages):
        near = gf((lie > 50).astype('f4'), reach * 1000 / side / 2, mode=m); d = (cold - back * np.maximum(near, (lie > 50) * .5)).astype('f4'); lie, sunk, speed, n, g = ice(bed, temp + d, fall * left * np.exp(drier * d), ground, side, years, sea=sea, start=lie, wrap=wrap, ok=ok, dark=1 + dust * bare, **kw)
    return lie, sunk, speed, d, left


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
