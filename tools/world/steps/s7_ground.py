"""Helper of s7_soil: what makes a soil, as numbers for every spot on land. Jenny 1941: climate, life, relief, the rock below, and time.

Each is worked out from laws that are known apart from any soil map:
- water that runs through the ground (a bucket by month) and washes lime, salts and at last all food for plants out of it
- thirst: what sun and heat would take, against what falls
- frost that never leaves the ground (Nelson and Outcalt 1987: frost against warmth of the year)
- time: how long the same soil has been lying there. Ice, floods, ash and dunes begin it anew; on slopes it is carried away as fast as Montgomery and Brandon 2002 measured
- weathering: time x water x heat (twice as fast every 10 degrees), how far the rock has turned into clay and rust
- wet ground: water that can't get away, from the rivers' step
- humus: what grows in a year (Lieth 1975) against how fast it rots"""
import math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, minimum_filter, distance_transform_edt
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *

MID = np.array([15.5, 45., 74.5, 105., 135.5, 166., 196.5, 227.5, 258., 288.5, 319., 349.5]); DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
HOLD = 150.           # mm of water that a metre of ground keeps for the roots
ICE_GONE = 1.3e4      # years since the great ice melted
LAYER = 1.5           # m of ground that counts as the soil
md = ('nearest', 'wrap')
around = lambda f, a, n: f(a, n, mode=md)


def thirst(T, P, lat, up):
    """mm a month that sun and heat would take from wet ground (12, n): Priestley and Taylor 1972, clouds guessed from the rain, as in s8_climate."""
    ph = np.radians(lat); pres = np.exp(-up / 8434); out = np.zeros(T.shape, 'f4')
    for m in range(12):
        d = MID[m]; dec = -.4091 * math.cos(2 * math.pi * (d + 10) / 365); near = 1 + .033 * math.cos(2 * math.pi * d / 365); h = np.arccos(np.clip(-np.tan(ph) * math.tan(dec), -1, 1)); t = T[m]
        top = 118.08 / math.pi * near * (h * np.sin(ph) * math.sin(dec) + np.cos(ph) * math.cos(dec) * np.sin(h)); clear = .85 - .5 * (1 - np.exp(-P[m] / DAYS[m] / 3)); net = .77 * (.25 + .5 * clear) * (1 + 2.67e-5 * up) * top - (.2 + .8 * clear) * (107 - t) * .0864
        s = 4098 * .6108 * np.exp(17.27 * t / (t + 237.3)) / (t + 237.3) ** 2; out[m] = np.maximum(1.26 * s / (s + .0665 * pres) * net / (2.501 - .00236 * t), 0) * DAYS[m] * (t > -10)
    return out


def bucket(T, P, pet, hold=HOLD):
    """Water through the ground, mm a month, and how full it is (0 to 1), (12, n) each. Snow waits for the warmth; a tenth of the rain runs past the soil."""
    wet, snow = np.full(T.shape[1], hold * .5, 'f4'), np.zeros(T.shape[1], 'f4'); through, full = np.zeros_like(T), np.zeros_like(T)
    for year in range(4):
        for m in range(12):
            cold = np.clip((2.5 - T[m]) / 5, 0, 1); snow += P[m] * cold; melt = np.minimum(snow, np.maximum(T[m] + 2.5, 0) * 2.5 * DAYS[m]); snow = np.minimum(snow - melt, 2000); wet = wet + .9 * (P[m] * (1 - cold) + melt)
            wet = np.maximum(wet - pet[m] * np.clip(1.3 * wet / hold, 0, 1), 0); over = np.maximum(wet - hold, 0); wet -= over; through[m], full[m] = over, wet / hold
    return through, full


def flooded(w, up, lowest, land, cell, big=1000., reach=90., rise=12.):
    """How much of the ground lies in the reach of a big river's floods (0 to 1): near to it and hardly above it."""
    if not w.has('flow'): return np.zeros(up.shape, 'f4')
    river = (np.asarray(w.get('flow')) > big) & (land > 0); dy, dx = cell
    if not river.any(): return np.zeros(up.shape, 'f4')
    p = np.pad(~river, ((0, 0), (40, 40)), mode='wrap'); d, (i, j) = distance_transform_edt(p, return_indices=True); d, i, j = d[:, 40:-40] * dy, i[:, 40:-40], (j[:, 40:-40] - 40) % W
    return (np.exp(-np.maximum(d - dy, 0) / reach) * np.exp(-np.maximum(lowest - lowest[i, j], 0) / rise)).astype('f4')


def grounds(w):
    """{what: value for every spot on land}, and where they are (rows, columns)."""
    land = w.get('land'); on = land == 1; row, col = np.where(on); z = np.asarray(w.get('height'), 'f4'); up = np.maximum(z, 0) * (land > 0); pick = lambda a: np.asarray(a)[on].astype('f4'); get = lambda n, other: pick(w.get(n)) if w.has(n) else np.full(len(row), other, 'f4')
    T, P = (np.asarray(w.get(n), 'f4')[:, on] for n in ('temp', 'rain')); X = {}; X['lat'] = lats(H)[row].astype('f4'); pet = thirst(T, P, X['lat'], up[on]); through, full = bucket(T, P, pet)
    X['mean'], X['cold'], X['hot'], X['rain'], X['pet'] = T.mean(0), T.min(0), T.max(0), P.sum(0), pet.sum(0); X['moist'] = X['rain'] / np.maximum(X['pet'], 50); X['through'] = through.sum(0); X['dry_months'] = (full < .25).sum(0).astype('f4'); X['full'] = full.mean(0)
    s = np.argsort(T, 0, kind='stable'); X['summer_dry'] = np.log((np.take_along_axis(P, s[:3], 0).sum(0) + 10) / (np.take_along_axis(P, s[9:], 0).sum(0) + 10))
    frost, thaw = (np.maximum(-T, 0) * DAYS[:, None]).sum(0), (np.maximum(T, 0) * DAYS[:, None]).sum(0); X['frost'] = np.sqrt(frost) / (np.sqrt(frost) + np.sqrt(thaw) + 1e-3); X['heat'] = (np.maximum(T - 5, 0) * DAYS[:, None]).sum(0)
    # relief: what stands in the cell, and the country around
    lo, hi = (w.get('valley'), w.get('peaks')) if w.has('valley') and w.has('peaks') else (around(minimum_filter, up, 3), around(maximum_filter, up, 3)); lo = np.maximum(np.asarray(lo, 'f4'), 0); hi = np.maximum(np.asarray(hi, 'f4'), lo); X['relief'] = pick(np.maximum(hi - lo, 1)); X['up'] = up[on]
    wide = np.pad(up, ((0, 0), (16, 16)), mode='wrap'); X['low'] = pick((gaussian_filter(wide, 3) - wide)[:, 16:-16])                                                   # m below the country around
    # time
    icy = get('icy', 0); R = np.minimum(.5 * X['relief'], 1400); wear = .01 + 2.5e-4 * R / (1 - (R / 1500) ** 2) * np.clip(X['rain'] / 800, .15, 1.5); age = LAYER / wear * 1000; age = np.where(icy > 50, np.minimum(age, ICE_GONE), age)
    flow = get('flow', 0); X['ln_flow'] = np.log10(np.maximum(flow, .1)); X['deep_water'] = get('deep_water', 20); X['sediment'] = get('sediment', 0); X['icy'] = icy; X['age'] = np.log10(np.clip(age, 1e3, 1e6)); X['wear'] = wear
    grow = np.minimum(3000 / (1 + np.exp(1.315 - .119 * X['mean'])), 3000 * (1 - np.exp(-.000664 * X['rain']))); X['grow'] = grow; rot = np.exp(.07 * (np.clip(T, 0, None) - 15)) * (T > 0) * np.clip(full * 1.5, .1, 1); X['humus'] = np.log10(grow / np.maximum(rot.mean(0), .02) / 1000 + 1e-2)
    X['weather'] = np.log10(np.clip(age, 1e3, 1e6) * (X['through'] + 20) / 1000 * np.exp(.069 * (X['mean'] - 15)))
    X['flood'] = pick(flooded(w, up, lo, land, w.cell()))
    # dust: the wind blew it out of the bare ground before the great ice; it lies thick for a thousand km around and makes the best fields (loess)
    iced = (np.asarray(w.get('icy')) > 50) if w.has('icy') else np.zeros_like(on); off = distance_transform_edt(~np.pad(iced, ((0, 0), (128, 128)), mode='wrap'))[:, 128:-128] * w.cell()[0] if iced.any() else np.full(on.shape, 9999.); X['dust'] = pick(np.where(iced, 0, np.exp(-np.maximum(off - 300, 0) / 700)))
    # rock and what fire has strewn over it
    rock = get('rock', 0).astype(int); X['rock'] = rock; fire = w.get('volcano') >= 2 if w.has('volcano') else np.zeros_like(on); dy, dx = w.cell(); far = distance_transform_edt(~np.pad(fire, ((0, 0), (40, 40)), mode='wrap'))[:, 40:-40] * dy if fire.any() else np.full(on.shape, 9999.); X['fire'] = np.minimum(pick(far), 2000)
    X['form'] = get('form', 0).astype(int); sea = np.pad(land == 0, ((0, 0), (60, 60)), mode='wrap'); X['to_sea'] = pick(distance_transform_edt(~sea)[:, 60:-60] * dy); X['uplift'] = get('uplift', 0); X['old'] = np.log10(np.clip(get('crust_age', 500), 1, 4000)); X['basalt'] = ((rock == 6) | (rock == 7)).astype('f4'); X['hot_spot'] = get('hot', 9999)
    return X, row, col
