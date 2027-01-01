"""Helper of s6_rivers: names the shapes of the land and the kinds of coast, and finds the water under the ground.
Everything on grid f. What goes in is one bag `m` of maps, see shapes()."""
import numpy as np
from numba import njit
from scipy.ndimage import gaussian_filter, maximum_filter, minimum_filter, uniform_filter, percentile_filter, distance_transform_edt

FORMS = {0: 'sea', 1: 'plain', 2: 'hills', 3: 'mountains', 4: 'tableland', 5: 'river plain', 6: 'delta', 7: 'marsh', 8: 'dunes', 9: 'salt flat', 10: 'stone desert', 11: 'canyon', 12: 'cave', 13: 'tower', 14: 'fjord',
         15: 'lake land', 16: 'moraine', 17: 'ice', 18: 'lake'}
SHORES = {0: 'none', 1: 'beach', 2: 'cliff', 3: 'rocky', 4: 'mud', 5: 'delta', 6: 'fjord', 7: 'ice cliff', 8: 'drowned valley', 9: 'lagoon', 10: 'reef'}
F = {v: k for k, v in FORMS.items()}; S = {v: k for k, v in SHORES.items()}
wrap = ('nearest', 'wrap')
gf = lambda a, s: gaussian_filter(np.asarray(a, 'f4'), s, mode=wrap)
most, least, mean = (lambda a, n, f=f: f(a, n, mode=wrap) for f in (maximum_filter, minimum_filter, uniform_filter))


def over_land(a, L, s):
    """Soft mean over land only."""
    w = gf(L, s); return gf(np.where(L, a, 0), s) / np.maximum(w, 1e-3)


def away(x, cell, far=300):
    """km to the nearest cell of x, and its number."""
    p = np.pad(~x, ((0, 0), (far, far)), mode='wrap'); d, (r, c) = distance_transform_edt(p, return_indices=True); W = x.shape[1]
    return (d * cell)[:, far:-far].astype('f4'), (r * W + (c - far) % W)[:, far:-far]


def open_sea(L, wind, cell, reach=12):
    """How hard waves beat on every coast, 0 to about 1: length of water (up to reach cells) in 16 directions, weighed by how often and how hard the wind comes from there. wind 12 x 2 x H x W, m/s."""
    out = np.zeros(L.shape, 'f4'); u, v = wind[:, 0], wind[:, 1]; speed = np.hypot(u, v)
    for a in np.arange(16) * np.pi / 8:
        dx, dy = np.cos(a), np.sin(a); free = np.ones(L.shape, 'f4'); way = np.zeros(L.shape, 'f4')                 # from the coast out to (dx, dy), dy to the north
        for i in range(1, reach + 1): free *= 1 - np.roll(_shift(L, int(round(dy * i))), -int(round(dx * i)), 1); way += free / reach
        onto = (np.clip(-(u * dx + v * dy), 0, None) ** 2).mean(0) / 30 + (speed ** 2).mean(0) / 400             # waves also come from storms far away
        out = np.maximum(out, np.sqrt(way) * np.minimum(onto, 1.5))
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
    """m to the water under the ground, on the whole of a cell. sinks: share of the runoff that goes deep. T: m2 a year that loose or porous ground lets through."""
    L = m['land'] > 0; low, z = np.where(L, m['low'], 0), np.maximum(m['z'], 0); hold = ~L | (m['lake'] == 1) | (m['lake'] == 2) | (m['q'] > 30)      # a river this big never falls dry, so it feeds the ground
    R = np.maximum(m['run'], .3) * sinks / 1000; hard = m['rock']; let = T * np.where((hard == 1) | (hard == 2) | (hard == 5), .2, np.where((hard == 4) | (hard == 3) | (hard == 8), 1.5, 1.)).astype('f4')
    def halve(a, how=np.mean): h, w = a.shape; return how(a.reshape(h // 2, 2, w // 2, 2), (1, 3))
    maps = [(low, hold, let, R, np.asarray(ew, 'f8'))]
    for i in range(4): l, f, t, r, e = maps[-1]; maps.append((halve(l), halve(f.astype('f4')) > .5, halve(t), halve(r), e.reshape(-1, 2).mean(1) * 2))
    h = None
    for i in range(4, -1, -1):                                                         # from coarse to fine, so that far ways are found quickly
        l, f, t, r, e = maps[i]; h = l.astype('f8').copy() if h is None else np.minimum(np.repeat(np.repeat(h, 2, 0), 2, 1), l); h[f] = l[f]; h = table(h, l.astype('f8'), f, t.astype('f8'), r.astype('f8'), cell * 1000 * 2 ** i, e * 1000, rounds)
    gap = np.where(L, low - h, 0); hill = np.maximum(z - low, 0); damp = np.clip(m['run'] / 300, 0, 1)                            # between the valleys it stands higher where it rains a lot
    return np.where(L, gap + hill * (1 - .9 * damp) + 2 * (1 - damp), 0).astype('f4'), np.where(L, gap, 0).astype('f4')


def shapes(m, cell, ew):
    """m: z, low, high (m: mean, river bed, top of the cell), land (0 1 2), q (m3/s), lake (0 to 3), laid (m), glacier (m), stay (share of an ice age under ice), run, dry, rain (mm a year), temp (C, year),
    cold (C, coldest month), rock (0 if nobody knows), wind (12 x 2, on f), sea_temp (C, coldest month), tide (m, or None), new (m of fresh delta ground, or None), flood (share under water). Gives form, shore."""
    z, L, q = m['z'], m['land'] > 0, m['q']; low, high = np.where(L, m['low'], 0), np.where(L, m['high'], 0); thirst = np.maximum((m['dry'] + m['rain']) / 1.25, 1); arid = m['rain'] / thirst
    rel = most(high, 3) - least(np.where(L, low, 9999), 3).clip(None, 9000); rel = np.where(L, np.minimum(rel, most(high, 3)), 0); rock = m['rock']; n = max(3, int(round(100 / cell)) | 1); edge = L & (least(L, 3) == 0)
    form = np.where(rel < 90, F['plain'], np.where(rel < 450, F['hills'], F['mountains'])).astype('u1')
    roof = percentile_filter(high, 75, n, mode=wrap); even = percentile_filter(high, 92, n, mode=wrap) - percentile_filter(high, 45, n, mode=wrap); cutin = roof - low
    form[(z > 500) & (even < 180) & (over_land(z, L, 120 / cell) < z + 300) & (rel < 700) & (rel >= 90)] = F['tableland']
    form[(rel < 90) & (q > 200) & (arid > .2)] = F['river plain']; form[(m['flood'] > .5) & (q > 100)] = F['marsh']
    # dry lands: sand gathers in low ground that is flat, the wind takes it from everywhere else and leaves stones
    basin = over_land(z, L, 350 / cell) + 60 - z; windy = np.sqrt((m['wind'] ** 2).sum(1).mean(0)); desert = (arid < .1) & L & (m['temp'] > -2); form[desert & (rel < 250)] = F['stone desert']
    form[(arid < .065) & L & (m['temp'] > 0) & (rel < 260) & (basin > 0) & (windy > 1.5)] = F['dunes']
    form[(cutin > 420) & (even < .55 * cutin) & (q > 15) & (arid < .6) & (m['stay'] < .3)] = F['canyon']
    soft = (rock == 4) & (m['run'] > 120) & (rel > 60); form[soft] = F['cave']; form[soft & (m['temp'] > 16) & (m['rain'] > 1000) & (rel > 150)] = F['tower']
    iced = m['stay'] > .55; form[iced & (rel < 350) & (m['temp'] < 12)] = F['lake land']; form[(m['stay'] > .02) & (m['stay'] <= .55) & (rel < 250)] = F['moraine']
    form[m['lake'] == 3] = F['salt flat']
    # coasts
    beat = open_sea(L, m['wind'], cell); up = np.where(edge, rel, 0); sea_ = ~L; shallow = mean(np.where(sea_, np.minimum(-z, 400), 0), 5) / np.maximum(mean(sea_, 5), .05); shore = np.zeros(L.shape, 'u1')
    mouth = edge & (q > 300); reach, which = away(mouth, cell); big = np.sqrt(1.27 * q.ravel()[which]) * 1.15; near = (reach < big) & L & (z < 25)
    grown = near if m.get('new') is None else near | ((most(m['new'], 3) > 2) & L & (z < 25)); form[grown] = F['delta']
    mud_river = away(edge & (q > 150), cell)[0] < 250; tide = m.get('tide'); tide = np.full(L.shape, 2., 'f4') if tide is None else tide
    shore[edge] = S['rocky']; flat = edge & (rel < 150); shore[flat] = S['beach']; shore[edge & (rel > 260) & (beat > .12)] = S['cliff']
    shore[flat & ((beat < .12) | (tide > 4.5) | (mud_river & (beat < .3) & (rel < 80)))] = S['mud']; shore[flat & (rel < 60) & (beat > .25) & (tide < 2.5) & (shallow < 40)] = S['lagoon']
    bay = mean(L, 5); shore[edge & (bay > .68) & (rel >= 60) & (rel < 400) & (m['stay'] < .5) & (q > 20)] = S['drowned valley']
    shore[edge & (m['sea_temp'] > 20) & ~mud_river & (shallow < 120) & (m['run'] < 1500) & (rel < 500)] = S['reef']
    fj = iced & (rel > 380) & (m['temp'] < 11); shore[edge & fj] = S['fjord']; form[fj & (most(edge & fj, 3) > 0)] = F['fjord']
    shore[edge & grown] = S['delta']; shore[edge & (m['glacier'] > 50)] = S['ice cliff']; form[m['glacier'] > 20] = F['ice']; form[m['land'] == 2] = F['lake']; form[~L] = 0; shore[~edge] = 0
    return form, shore
