"""Helper of s6_rivers: names the shapes of the land and the kinds of coast, and finds the water under the ground.
Everything on grid f. What goes in is one bag `m` of maps, see shapes()."""
import numpy as np
from numba import njit, prange
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, minimum_filter, uniform_filter, percentile_filter, distance_transform_edt

FORMS = {0: 'sea', 1: 'plain', 2: 'hills', 3: 'mountains', 4: 'tableland', 5: 'river plain', 6: 'delta', 7: 'marsh', 8: 'dunes', 9: 'salt flat', 10: 'stone desert', 11: 'canyon', 12: 'cave', 13: 'tower', 14: 'fjord',
         15: 'lake land', 16: 'moraine', 17: 'ice', 18: 'lake'}
SHORES = {0: 'none', 1: 'beach', 2: 'cliff', 3: 'rocky', 4: 'mud', 5: 'delta', 6: 'fjord', 7: 'ice cliff', 8: 'drowned valley', 9: 'lagoon', 10: 'reef'}
F = {v: k for k, v in FORMS.items()}; S = {v: k for k, v in SHORES.items()}
wrap = ('nearest', 'wrap')
gf = lambda a, s: gaussian_filter(np.asarray(a, 'f4'), s, mode=wrap)
most, least, mean = (lambda a, n, f=f: f(a, n, mode=wrap) for f in (maximum_filter, minimum_filter, uniform_filter))

def beside(a, dy, dx):
    """A map in which every spot takes its value from a little beside it (dy, dx cells): bends all straight edges."""
    h, w = a.shape; y, x = np.mgrid[0:h, 0:w]; return map_coordinates(a, [np.clip(y + dy, 0, h - 1), x + dx], order=1, mode='grid-wrap')


@njit(parallel=True, cache=True)
def crooked(z, wet, dy, dx, near=-25., far=-80.):
    """The floor of the sea comes in cells four times as wide, so the edge of a shelf would run in steps. Every spot takes its depth from a little beside it (dy, dx cells), which bends all edges. Not near the shore:
    from `near` to `far` (m) it sets in. Gives the new ground."""
    h, w = z.shape; out = z.copy()
    for r in prange(h):
        for c in range(w):
            if not wet[r, c] or z[r, c] > near: continue
            y = min(max(r + dy[r, c], 0.), h - 1.001); x = (c + dx[r, c]) % w; a = int(y); b = int(x); e = (b + 1) % w; fy = y - a; fx = x - b
            there = (min(z[a, b], -1.) * (1 - fx) + min(z[a, e], -1.) * fx) * (1 - fy) + (min(z[a + 1, b], -1.) * (1 - fx) + min(z[a + 1, e], -1.) * fx) * fy
            s = min((near - z[r, c]) / (near - far), 1.); out[r, c] = min(z[r, c] * (1 - s) + there * s, near)
    return out




def ranked(a, part, n):
    """The height that `part` % of the ground in a window of n cells stays below."""
    return percentile_filter(np.pad(a, ((0, 0), (n, n)), mode='wrap'), part, n, mode='nearest')[:, n:-n]


def over_land(a, L, s):
    """Soft mean over land only."""
    w = gf(L, s); return gf(np.where(L, a, 0), s) / np.maximum(w, 1e-3)


def away(x, cell, far=300):
    """km to the nearest cell of x, and its number."""
    p = np.pad(~x, ((0, 0), (far, far)), mode='wrap'); d, (r, c) = distance_transform_edt(p, return_indices=True); W = x.shape[1]
    return (d * cell)[:, far:-far].astype('f4'), (r * W + (c - far) % W)[:, far:-far]


def open_sea(L, reach=12, far=8):
    """How open a coast lies, 0 to 1: the share of 16 directions in which water goes on for at least `far` cells. In bays and behind islands it is small, there waves are weak."""
    out = np.zeros(L.shape, 'f4')
    for a in np.arange(16) * np.pi / 8:
        dx, dy = np.cos(a), np.sin(a); free, way = np.ones(L.shape, 'f4'), np.zeros(L.shape, 'f4')                 # from the coast out to (dx, dy), dy to the north
        for i in range(1, reach + 1): free *= 1 - np.roll(_shift(L, int(round(dy * i))), -int(round(dx * i)), 1); way += free
        out += (way >= far) / 16.
    return out


def _shift(L, n):
    """Row r shows what lies n rows further north."""
    L = L.astype('f4')
    if n == 0: return L
    b = np.ones_like(L)
    if n > 0: b[n:] = L[:-n]
    else: b[:n] = L[-n:]
    return b


@njit(cache=True)
def table(h, top, fixed, T, R, ns, ew, rounds, over=1.7):
    """Height of the water under the ground: it creeps from where rain sinks in to where the ground is lower than it, and comes out there. h start, top: lowest ground of a cell (water can't stand higher),
    fixed: sea, lakes, rivers that hold it. T m2 a year it lets through, R m a year that sinks in (less than 0 where the sun draws from shallow water)."""
    H, W = h.shape
    for it in range(rounds):
        big = 0.
        for odd in (0, 1):
            for r in range(H):
                a = ns / ew[r]; b = ew[r] / ns; A = ns * ew[r]
                for c in range((r + odd) % 2, W, 2):
                    if fixed[r, c]: continue
                    e, w = (c + 1) % W, c - 1; n, s = max(r - 1, 0), min(r + 1, H - 1); te, tw, tn, ts = (.5 * (T[r, c] + T[r, e]) * a, .5 * (T[r, c] + T[r, w]) * a, .5 * (T[r, c] + T[n, c]) * b, .5 * (T[r, c] + T[s, c]) * b)
                    x = (te * h[r, e] + tw * h[r, w] + tn * h[n, c] + ts * h[s, c] + R[r, c] * A) / (te + tw + tn + ts); x = min(h[r, c] + over * (x - h[r, c]), top[r, c]); big = max(big, abs(x - h[r, c])); h[r, c] = x
        if big < .02: break
    return h


def under_ground(m, cell, ew, sinks=.35, T=3e5, rounds=600):
    """m from the lowest ground of a cell down to the water under it (0: a spring, a river, a marsh). Hills in the cell stand higher above it by as much as they rise. sinks: share of the runoff that goes deep. T: m2 a year that loose or porous ground lets through."""
    L = m['land'] > 0; low, z = np.where(L, m['low'], 0), np.maximum(m['z'], 0); hold = ~L | (m['lake'] == 1) | (m['lake'] == 2) | (m['q'] > 30)      # a river this big never falls dry, so it feeds the ground
    R = np.maximum(m['run'], .3) * sinks / 1000; hard = m['rock']; let = T * np.where((hard == 1) | (hard == 2) | (hard == 5), .2, np.where((hard == 4) | (hard == 3) | (hard == 8), 1.5, 1.)).astype('f4')
    def halve(a, how=np.mean): h, w = a.shape; return how(a.reshape(h // 2, 2, w // 2, 2), (1, 3))
    maps = [(low, hold, let, R, np.asarray(ew, 'f8'))]
    for i in range(4): l, f, t, r, e = maps[-1]; maps.append((halve(l), halve(f.astype('f4')) > .5, halve(t), halve(r), e.reshape(-1, 2).mean(1) * 2))
    h = None
    for i in range(4, -1, -1):                                                         # from coarse to fine, so that far ways are found quickly
        l, f, t, r, e = maps[i]; h = l.astype('f8').copy() if h is None else np.minimum(np.repeat(np.repeat(h, 2, 0), 2, 1), l); h[f] = l[f]; h = table(h, l.astype('f8'), f, t.astype('f8'), r.astype('f8'), cell * 1000 * 2 ** i, e * 1000, rounds)
    damp = np.clip(m['run'] / 300, 0, 1); return np.where(L, low - h + 3 * (1 - damp) * ((low - h) > 1), 0).astype('f4')


def shapes(m, cell, ew):
    """m: z, low, high (m: mean, river bed, top of the cell), land (0 1 2), q (m3/s), lake (0 to 3), laid (m), glacier (m), stay (share of an ice age under ice), run, dry, rain (mm a year), temp (C, year),
    cold (C, coldest month), rock (0 if nobody knows), wind (12 x 2, on f), sea_temp (C, coldest month), tide (m, or None), new (m of fresh delta ground, or None), flood (share under water). Gives form, shore."""
    z, L, q = m['z'], m['land'] > 0, m['q']; low, high = np.where(L, m['low'], 0), np.where(L, m['high'], 0); thirst = np.maximum((m['dry'] + m['rain']) / 1.25, 1); arid = m['rain'] / thirst
    rel = most(high, 3) - least(np.where(L, low, 9999), 3).clip(None, 9000); rel = np.where(L, np.minimum(rel, most(high, 3)), 0); rock = m['rock']; n = max(3, int(round(100 / cell)) | 1); edge = L & (least(L, 3) == 0)
    form = np.where(rel < 90, F['plain'], np.where(rel < 600, F['hills'], F['mountains'])).astype('u1')
    roof = ranked(high, 75, n); even = ranked(high, 92, n) - ranked(high, 45, n); cutin = roof - low
    form[(z > 500) & (even < 180) & (over_land(z, L, 120 / cell) < z + 300) & (rel < 700) & (rel >= 90)] = F['tableland']
    form[(rel < 90) & (q > 200) & (arid > .2)] = F['river plain']; form[(m['flood'] > .5) & (q > 100)] = F['marsh']
    form[(rel < 22) & (m['run'] > 150)] = F['marsh']
    # dry lands: sand gathers in low flat ground, the wind takes it from everywhere else and leaves stones
    lower = lambda km: over_land(z, L, km / cell) - z; desert = (arid < .2) & L & (m['temp'] > 2); form[(arid < .1) & L & (m['temp'] > -2) & (rel < 300)] = F['stone desert']
    form[desert & (rel < 170) & (lower(350) > -50) & (lower(70) > -5)] = F['dunes']
    form[(q > 15) & (m['stay'] < .3) & (((arid < .65) & (cutin > 450) & (even < .75 * cutin)) | ((cutin > 1000) & (even < .5 * cutin)))] = F['canyon']      # in dry lands walls stand for long; elsewhere only where the river is much faster than the slopes
    soft = (rock == 4) & (m['run'] > 100) & (rel > 30); form[soft] = F['cave']; form[soft & (m['temp'] > 16) & (m['rain'] > 1400) & (rel > 200)] = F['tower']
    iced = m['stay'] > .55; form[iced & (rel < 350) & (m['temp'] < 12)] = F['lake land']; form[(m['stay'] > .02) & (m['stay'] <= .55) & (rel < 250)] = F['moraine']
    form[m['lake'] == 3] = F['salt flat']
    # coasts. `top` is the highest ground of the cell at the sea
    open_, top = open_sea(L), np.where(edge, high, 0); shallow = mean(np.where(~L, np.minimum(-z, 400), 0), 5) / np.maximum(mean(~L, 5), .05); shore = np.zeros(L.shape, 'u1')
    mouth = edge & (q > 300); reach, which = away(mouth, cell); big = np.sqrt(1.27 * q.ravel()[which]) * 1.15; near = (reach < big) & L & (z < 25)
    grown = near if m.get('new') is None else near | ((most(m['new'], 3) > 2) & L & (z < 25)); grown &= high < 120; form[grown] = F['delta']
    muddy, from_ = away(edge & (q > 300), cell); mud_river = muddy < 2 * np.sqrt(q.ravel()[from_]);              # km that the mud of a river travels along the coast
    tide = m.get('tide'); tide = np.full(L.shape, 2., 'f4') if tide is None else tide
    shore[edge] = S['rocky']; shore[edge & (top > 250) & (open_ > .2)] = S['cliff']; shore[edge & (top < 130) & (open_ > .12)] = S['beach']; shore[edge & (top < 20) & (shallow < 60) & (tide < 3) & (open_ > .2)] = S['lagoon']
    shore[edge & (top < 60) & ((open_ <= .12) | (tide > 4.5) | mud_river)] = S['mud']; shore[edge & (top >= 30) & (top < 350) & (open_ <= .25) & (q > 20) & (m['stay'] < .5)] = S['drowned valley']
    cloudy, from_ = away(edge & (q > 60), cell); clear = cloudy > 15 + 1.2 * np.sqrt(q.ravel()[from_]); shore[edge & (m['sea_temp'] > 21) & clear & ~mud_river & (m['run'] < 1200) & (open_ > .1) & (top < 250)] = S['reef']      # corals want warm clear water; under high walls the wall is what counts
    fj = iced & (rel > 380) & (m['temp'] < 11); shore[edge & fj] = S['fjord']; form[fj & (most(edge & fj, 3) > 0)] = F['fjord']
    shore[edge & grown] = S['delta']; shore[edge & (m['glacier'] > 50)] = S['ice cliff']; form[m['glacier'] > 75] = F['ice']; form[m['land'] == 2] = F['lake']; form[~L] = 0; shore[~edge] = 0
    return form, shore
