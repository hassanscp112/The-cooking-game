"""Great tropical storms (part of s5_weather): where they are born, where they go, whom they hit.

1. Born: over sea at 26 C and more, warmer than the rest of the tropics, where the air already turns (not at the equator), where it rains, and where the wind high up (12 km) and the wind low down agree; else they are torn apart
   (Tippett, Camargo, Sobel 2011: count of births = exp(sum of reasons)). Number per month and cell are means, so births are thrown with a seed, YEARS years long.
2. Path: carried by the wind at 1500, 3000 and 12,000 m, and by their own turning to the west and away from the equator (beta drift).
3. Strength: grows in days towards what the sea's heat allows (DeMaria and Kaplan 1994), less where the winds disagree; dies within a day over land (Kaplan and DeMaria 1995) and over cold water.
All numbers were found on the storms of the Atlantic and the eastern Pacific, 1990 to 2019; western Pacific, Indian Ocean, Australia and the empty South Atlantic are the test."""
import numpy as np
from numba import njit, prange
from world import *
from .s5_sky import smooth

BIRTH = dict(one=-9.85, turn=1.77, warmer=.36, cold=.12, rain=1.04, shear=-1.43)
PATH = dict(u=(-1.03, .19, .48, .15, .06), v=(1.39, -.16, .85, .04, 1.61), gust=1.3, keep=.90)                  # C and m/s; `keep` from one 6 hour step to the next
GROW = dict(days=1.7, share=.39, torn=.92, land=.18, base=26.7, reach=150., great=64.)                          # kt and km
YEARS = 600


def shear_guess(w):
    """Wind at 12 km, if no one has worked it out: wind at 1500 m plus what the heat difference between south and north adds on the way up"""
    lat = lats(CH); c = np.maximum(np.cos(np.radians(lat)), .05)[:, None]; f = 2 * 7.292e-5 * np.sin(np.radians(lat))[:, None]; f = np.where(f < 0, -1, 1) * np.maximum(np.abs(f), 3e-5); d = ROUND / 2 / CH * 1e3
    t = smooth(w.get('air'), 3000); gx = (np.roll(t, -1, -1) - np.roll(t, 1, -1)) / (2 * d * c); gy = -np.gradient(t, axis=-2) / d; k = 9.81 / 273 * 9000 / f; up = w.get('wind_up')[:, 0]
    return np.stack([up[:, 0] - k * gy, up[:, 1] + k * gx], 1).astype('f4')


def reasons(w):
    lat = lats(CH); c = np.cos(np.radians(lat))[:, None]; d = ROUND / 2 / CH * 1e3; f = 2 * 7.292e-5 * np.sin(np.radians(lat))[:, None]; up = w.get('wind_up'); top = w.get('wind_top') if w.has('wind_top') else shear_guess(w)
    u, v = up[:, 0, 0], up[:, 0, 1]; z = smooth((np.roll(v, -1, -1) - np.roll(v, 1, -1)) / (2 * d * c) + np.gradient(u * c, axis=-2) / d / c, 300); turn = np.where(np.sign(z + f) == np.sign(f), np.abs(z + f), 0) * 1e5
    sst = w.get('sst'); sea = to_c(w.get('land') == 0); A = c * (np.abs(lat) < 20)[:, None] * (sea > .5) + 1e-9; rain = w.get('rain_rough') if w.has('rain_rough') else to_c(w.get('rain'))
    F = dict(one=1, turn=np.minimum(turn, 3.7), warmer=sst - (sst * A).sum((1, 2), keepdims=True) / A.sum(), cold=np.minimum(sst - 26.5, 0), rain=np.log(smooth(np.maximum(rain, 0), 300) + 10) - 5, shear=np.hypot(top[:, 0] - u, top[:, 1] - v) / 10)
    return F, sea, up, top


def births(w, k=BIRTH):
    """Storms (34 kt and more) born a year, by month, per cell of grid c"""
    F, sea, up, top = reasons(w); lat = lats(CH); x = sum(k[n] * F[n] for n in k); return (np.exp(np.minimum(x, 3)) * sea * np.cos(np.radians(lat))[:, None] * (np.abs(lat) < 40)[:, None] * (sea > .3) / 16).astype('f4'), F, sea, up, top


@njit(fastmath=True, cache=True)
def _live(born, month0, sst, shear, sea, su, sv, years, seed, pu, pv, gust, keep, days, share, torn, land, base, reach, great, lat, cell, trace=False):
    M, N, K = sst.shape; great_ = np.zeros((M, N, K), np.float32); any_ = np.zeros((M, N, K), np.float32); np.random.seed(seed); stamp = np.full((2, M, N, K), -1, np.int32); cum = np.cumsum(born.ravel()); total = np.random.poisson(cum[-1] * years); deg = np.pi / 180; log = []; way = [(0., 0., 0., 0., 0.)]
    for s in range(total):
        q = np.searchsorted(cum, np.random.random() * cum[-1]); m = q // (N * K); j = q // K % N; i = q % K; y = j + np.random.random() - .5; x = i + np.random.random() - .5; v = 34.; gx = np.random.normal() * gust; gy = np.random.normal() * gust
        t = np.random.random() * 30.4; mine = share * np.exp(.45 * np.random.normal()); best = v
        for step in range(120):
            jj = min(max(int(y + .5), 0), N - 1); ii = int(np.floor(x + .5)) % K; la = lat[jj]; hemi = 1. if la > 0 else -1.; c = max(np.cos(la * deg), .2); mm = (m + int(t // 30.4)) % M
            if trace: way.append((float(s), ((m * 30.4375 + t) % 365.25), 90 - (y + .5) * 180 / N, (x + .5) * 360 / K - 180, v))
            if v >= 34:
                r = int(reach / cell / c) + 1; rj = int(reach / cell) + 1
                for a in range(max(jj - rj, 0), min(jj + rj + 1, N)):
                    for b in range(ii - r, ii + r + 1):
                        if ((a - y) * cell) ** 2 + ((b - x) * cell * c) ** 2 < reach ** 2:
                            bb = b % K
                            if stamp[0, mm, a, bb] != s: stamp[0, mm, a, bb] = s; any_[mm, a, bb] += 1
                            if v >= great and stamp[1, mm, a, bb] != s: stamp[1, mm, a, bb] = s; great_[mm, a, bb] += 1
            far = max(abs(la) - 20, 0) / 10
            vx = pu[0] + pu[1] * su[mm, 0, jj, ii] + pu[2] * su[mm, 1, jj, ii] + pu[3] * su[mm, 2, jj, ii] + pu[4] * far + gx
            vy = (pv[0] + pv[1] * sv[mm, 0, jj, ii] * hemi + pv[2] * sv[mm, 1, jj, ii] * hemi + pv[3] * sv[mm, 2, jj, ii] * hemi + pv[4] * far) * hemi + gy
            e = np.sqrt(1 - keep ** 2) * gust; gx = keep * gx + e * np.random.normal(); gy = keep * gy + e * np.random.normal()
            x += vx * 21.6 / cell / c; y -= vy * 21.6 / cell; t += .25
            if y < 1 or y > N - 2: break
            jj = int(y + .5); ii = int(np.floor(x + .5)) % K; T = sst[mm, jj, ii]
            if sea[jj, ii] > .5:
                top = (28.2 + 55.8 * np.exp(.1813 * (T - 30))) * 1.944 if T > 20 else 15.; aim = top * mine * 1.6 * np.exp(-torn * shear[mm, jj, ii] * .5) + 8
                aim = min(aim, top); v += (aim - v) * .25 / (days if aim > v else 1.5)
            else: v = base + (v - base) * np.exp(-land * 6)
            best = max(best, v)
            if v < 28 or abs(lat[jj]) > 62: break
        log.append((float(m), lat[j], float(i), best, step * .25, lat[min(max(int(y), 0), N - 1)]))
    return great_ / years, any_ / years, log, way


def storms(w, seed=1, years=YEARS, path=PATH, grow=GROW, birth=BIRTH):
    """Great storms (64 kt, 33 m/s and more) within 150 km, a year, by month (12, 256, 512); the same for all storms from 17 m/s; list of (month, lat, column, strongest wind kt, days, last latitude)"""
    born, F, sea, up, top = births(w, birth); su = np.stack([up[:, 0, 0], up[:, 1, 0], top[:, 0]], 1).astype('f4'); sv = np.stack([up[:, 0, 1], up[:, 1, 1], top[:, 1]], 1).astype('f4')
    if born.sum() < .05: z = np.zeros((12, CH, CW), 'f4'); return z, z, [], born
    a, b, log, _ = _live(born.astype('f8'), 0, w.get('sst').astype('f4'), F['shear'].astype('f4'), sea.astype('f4'), su, sv, years, seed, np.array(path['u']), np.array(path['v']), path['gust'], path['keep'], grow['days'], grow['share'], grow['torn'], grow['land'], grow['base'], grow['reach'], grow['great'], lats(CH), ROUND / 2 / CH)
    return a, b, log, born


def one_year(w, seed, path=PATH, grow=GROW, birth=BIRTH):
    """The storms of one year: rows (number of the storm, day of the year, lat, lon, wind in kt), one every 6 hours"""
    if not hasattr(w, 'storm_ground'): w.storm_ground = births(w, birth)
    born, F, sea, up, top = w.storm_ground
    if born.sum() < .05: return np.zeros((0, 5), 'f4')
    su = np.stack([up[:, 0, 0], up[:, 1, 0], top[:, 0]], 1).astype('f4'); sv = np.stack([up[:, 0, 1], up[:, 1, 1], top[:, 1]], 1).astype('f4')
    way = _live(born.astype('f8'), 0, w.get('sst').astype('f4'), F['shear'].astype('f4'), sea.astype('f4'), su, sv, 1, seed, np.array(path['u']), np.array(path['v']), path['gust'], path['keep'], grow['days'], grow['share'], grow['torn'], grow['land'], grow['base'], grow['reach'], grow['great'], lats(CH), ROUND / 2 / CH, True)[3]
    return np.array(way[1:], 'f4').reshape(-1, 5)
