"""Where did this air come from? (part of s5_weather) From every cell of sea and land (grid c) trails are laid backwards along the wind, 60 hours long, 24 of them: the mean wind of the month with a gust from every side.
Then the air walks each trail forwards. Over warm water it fills with damp within half a day; over cold water it lies still and keeps what it has for a day and a half, and only cools from below.
When it arrives with more water than the water here lets it hold, there is sea fog. That alone finds Newfoundland, the Kurils, California in summer and Namibia, without a word about any of them.
In the same walk the air picks up dust from bare dry ground and lets it fall again on the way."""
import numpy as np
from numba import njit, prange
from world import *
from .s5_sky import smooth


@njit(inline='always')
def _es(t): return 6.112 * np.exp(17.62 * t / (243.12 + t))


@njit(parallel=True, fastmath=True, cache=True)
def _walk(cells, u, v, gust, ts, eq, sea, rise, wash, cosl, steps, hours, sides, tau_warm, tau_cold, dry, fall, full, soft, torn):
    """cells: which ones to ask, row * 2N + column. ts: heat of the surface; eq: water (hPa) the air takes on over it; rise: dust that the ground gives (share of days); wash: share of dust that rain takes in `hours`.
    Gives for every cell and month: share of trails that end in fog, mean of (water brought / water this surface lets stay), mean of (air - surface) in C, mean dust that arrives"""
    M, N, K = u.shape; C = len(cells); O = np.zeros((4, M, C), np.float32); cell = 20037.5 / N
    fw = 1 - np.exp(-hours / tau_warm); fc = 1 - np.exp(-hours / tau_cold); ff = np.exp(-hours / fall)
    for c in prange(C):
        j = cells[c] // K; i = cells[c] % K; pj = np.zeros(steps + 1, np.int64); pi = np.zeros(steps + 1, np.int64); pj[0] = j; pi[0] = i
        for m in range(M):
            f1 = 0.; r1 = 0.; d1 = 0.; u1 = 0.; n1 = 0.; here = _es(ts[m, j, i])
            for a in range(sides):
                th = 2 * np.pi * (a + .5) / sides
                for b in range(3):                                                            # a third of the days each: gusts after Rayleigh's law
                    amp = (.60, 1.18, 1.95)[b]; gx = np.cos(th) * amp; gy = np.sin(th) * amp; y = float(j); x = float(i)
                    for s in range(steps):
                        g = gust[m, pj[s], pi[s]]; x -= (u[m, pj[s], pi[s]] + gx * g) * 3.6 * hours / (cell * cosl[pj[s]]); y += (v[m, pj[s], pi[s]] + gy * g) * 3.6 * hours / cell
                        y = min(max(y, 0.), N - 1.); pj[s + 1] = int(y + .5); pi[s + 1] = int(np.floor(x + .5)) % K
                    q = pj[steps]; p = pi[steps]; T = ts[m, q, p]; e = eq[m, q, p]; du = 0.
                    for s in range(steps, 0, -1):
                        q = pj[s]; p = pi[s]; t = ts[m, q, p]; f = fw if t > T - .3 else fc; T += (t - T) * f; w = eq[m, q, p]
                        e += (w - e) * (f if w > e or sea[q, p] < .5 else f * dry); e = min(e, _es(T)); du += (1 - du) * rise[m, q, p] * (hours / 24); du *= ff * (1 - wash[m, q, p])
                    r = e / here; W2 = (u[m, j, i] + gx * gust[m, j, i]) ** 2 + (v[m, j, i] + gy * gust[m, j, i]) ** 2
                    f1 += np.exp(-W2 / torn ** 2) / (1 + np.exp(-(r - full) / soft)); r1 += r; d1 += T - ts[m, j, i]; u1 += du; n1 += 1
            O[0, m, c] = f1 / n1; O[1, m, c] = r1 / n1; O[2, m, c] = d1 / n1; O[3, m, c] = u1 / n1
    return O


# lid: where the air of the wide land around (3,000 km; `near` of it from 1,000 km) is warmer than the sea, a lid of warm air lies on the cold layer below and no dry air comes down: the layer fills to sea_damp.
# Where it is colder (winter), the sea stirs it and it stays at sea_dry. In the middle at `lid` C, `soft_lid` C wide.
TRAIL = dict(hours=3., steps=20, sides=12, tau_warm=12., tau_cold=40.6, dry=.80, gust0=1.5, gust1=.445, sea_dry=.651, sea_damp=.917, lid=2.34, soft_lid=3.84, near=.35, fall=24., wash=.05, full=.842, soft=.02, torn=11.9)


def trails(w, damp, rise=None, k=TRAIL, cells=None):
    """damp of the land (12, 256, 512); rise: share of days on which the ground gives dust. Gives (4, 12, 256, 512): sea fog, fullness, warmth over the surface, dust"""
    u, v = (np.ascontiguousarray(w.get('wind')[:, i], 'f4') for i in (0, 1)); sea = (to_c(w.get('land') > 0) < .5).astype('f4'); land = to_c(w.get('land') > 0) >= .5; pole = np.clip((np.abs(lats(CH)) - 62) / 10, 0, 1)[:, None]
    def even(x): return (x * (1 - pole) + pole * np.where(land, x, smooth(np.where(land, 0, x), 500) / np.maximum(smooth(1. - land, 500), .05))).astype('f4')       # near the poles the sea is counted in long rows of cells joined together: rub their edges away
    sst, ice = even(w.get('sst')), even(w.get('ice')); ts = np.where(sea > .5, sst, w.get('air')).astype('f4')
    ts = np.where((sea > .5) & (ice > 0), ts * (1 - ice) + ice * np.minimum(even(w.get('air')), 0), ts).astype('f4')                                    # ice is as cold as the air, melting ice stays at 0
    e = 6.112 * np.exp(17.62 * ts / (243.12 + ts)); air = w.get('air'); over = (1 - k['near']) * smooth(air, 3000) + k['near'] * smooth(air, 1000) - sst; wet = k['sea_dry'] + (k['sea_damp'] - k['sea_dry']) / (1 + np.exp(-np.clip((over - k['lid']) / k['soft_lid'], -30, 30))); wet = np.where(ice > .5, np.maximum(wet, (k['sea_damp'] + k['sea_dry']) / 2), wet)
    eq = np.where(sea > .5, wet, damp) * e; rain = np.maximum(w.get('rain_rough') if w.has('rain_rough') else to_c(w.get('rain')), 0) / 30
    z = np.zeros_like(ts) if rise is None else np.asarray(rise, 'f4'); all_ = cells is None; cells = np.arange(CH * CW) if all_ else np.asarray(cells, 'i8')
    o = _walk(cells, u, v, (k['gust0'] + k['gust1'] * w.get('storms')).astype('f4'), ts, eq.astype('f4'), sea, z, np.minimum(k['wash'] * rain, .6).astype('f4'), np.maximum(np.cos(np.radians(lats(CH))), .05),
              int(k['steps']), k['hours'], int(k['sides']), k['tau_warm'], k['tau_cold'], k['dry'], k['fall'], k['full'], k['soft'], k['torn'])
    return o.reshape(4, 12, CH, CW) if all_ else o
