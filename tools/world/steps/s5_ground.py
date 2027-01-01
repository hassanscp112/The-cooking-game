"""Water on and in the ground (part of s5_water): snow that lies and melts, a store that roots can reach, what goes back to the air and what runs off. Grid f, land only, in steps of five days.

Sun and heat say how much could evaporate (Priestley and Taylor 1972, radiation after FAO 56), the store says how much there is.
Snow: below about 1 C it falls as snow, above 0 C it melts, some mm a day for every degree; days inside a month differ by `days_differ` C, so a month of -2 C has thaws.
Roots grow as deep as the dry season asks (Gao 2014, Wang-Erlandsson 2016): the store holds what plants miss between two rains, so forests with a dry season keep drinking and keep giving water to the wind.
Every drop: rain + snow = evaporation + runoff + what stays behind, and over a year nothing stays behind."""
import numpy as np
from numba import njit, prange
from math import erf
from world import *

DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31], 'f4')
MID = np.cumsum(DAYS) - DAYS / 2


def sunlight(lat):
    """W/m2 at the top of the air, mean of day and night, (12, len(lat)); lat in radians."""
    d = .4093 * np.sin(2 * np.pi * (MID - 80.5) / 365.25)[:, None]; h = np.arccos(np.clip(-np.tan(lat) * np.tan(d), -1, 1))
    return 1361 / np.pi * (1 + .033 * np.cos(2 * np.pi * MID / 365.25)[:, None]) * (h * np.sin(lat) * np.sin(d) + np.cos(lat) * np.cos(d) * np.sin(h))


def thirst(t, sun, damp, high, white, k):
    """What could evaporate, mm a month: t heat (C), sun (W/m2 above the air), damp 0 to 1 of the column, height in m, white 0 to 1 share of ground under snow."""
    cloud = np.clip(k['cloud0'] + k['cloud1'] * damp, 0, 1); es = 6.112 * np.exp(17.62 * t / (243.12 + t)); e = es * np.clip(.35 + .55 * damp, .1, 1) / 10         # kPa
    clear = sun * (.75 + 2e-5 * high); down = clear * (1 - .67 * cloud); albedo = k['bright'] * (1 - white) + .6 * white
    lost = 5.67e-8 * (t + 273.15) ** 4 * (.34 - .14 * np.sqrt(e)) * (1 - .8 * cloud)
    soaks = .81 * (np.roll(t, -1, 0) - np.roll(t, 1, 0)) * (1 - white)                                           # the ground soaks up heat in spring and gives it back in autumn (FAO 56, 43)
    net = np.maximum(down * (1 - albedo) - lost - soaks, 0); p = 101.3 * np.exp(-high / 8200); s = es / 10 * 4284 / (243.12 + t) ** 2
    return k['pt'] * s / (s + .000665 * p) * net * 86400 / 2.45e6 * DAYS[:, None]


@njit(parallel=True, fastmath=True, cache=True)
def _year(rain, t, could, store, snow, water, lake, days, snow_at, differ, melt, ease, quick, drain, ice, years):
    """rain, t, could: (12, cells). store: mm that roots reach. Goes through `years` years and keeps the last. Gives snow (middle of the month), evap, wet, runoff, and the greatest lack in the year (mm)."""
    M, N = rain.shape; SN = np.zeros((M, N), np.float32); EV = np.zeros((M, N), np.float32); WE = np.zeros((M, N), np.float32); RU = np.zeros((M, N), np.float32); LA = np.zeros(N, np.float32)
    white_out = np.zeros((M, N), np.float32)
    for c in prange(N):
        sn = snow[c]; w = min(water[c], store[c]); C = store[c]; lack = 0.; most = 0.; first = 0.
        for y in range(years):
            last = y == years - 1
            if last: first = sn + w
            for m in range(M):
                ev = 0.; ru = 0.; T = t[m, c]; share = .5 * (1 + erf((snow_at - T) / (differ * 1.41421356)))
                z = T / differ; warm = differ * (np.exp(-.5 * z * z) * .39894228 + z * .5 * (1 + erf(z / 1.41421356)))                  # mean of the degrees above 0
                d = days[m] / 6
                for s in range(6):
                    p = rain[m, c] / 6; sn += p * share; p *= 1 - share; h = min(sn, melt * warm * d); sn -= h; p += h
                    cover = sn / (sn + 15.); pet = could[m, c] / 6 * (1 - .7 * cover)
                    if lake[c]: e = pet; ru += p - e; ev += e; w = C
                    else:
                        q = p * (w / C) ** quick; w += p - q
                        e = min(pet * min(1., w / C / ease), w); w -= e; ev += e
                        g = min(drain * (w / C) ** 4 * d, w); w -= g; ru += q + g
                        if w > C: ru += w - C; w = C
                    if sn > ice: ru += sn - ice; sn = ice
                    if s == 2 and last: SN[m, c] = sn; white_out[m, c] = cover
                    lack = max(lack + e - p, 0.); most = max(most, lack) if last else 0.
                if last: EV[m, c] = ev; RU[m, c] = ru; WE[m, c] = w / C
        if not lake[c]:                                              # what is still left over after the last year (ice that grows) flows off as ice
            more = sn + w - first
            if more > .5:
                for m in range(M): RU[m, c] += more / M
        snow[c] = sn; water[c] = w; LA[c] = most
    return SN, EV, WE, RU, LA, white_out


class Ground:
    def __init__(s, w, knobs, n=H):
        from .s5_air import shrink
        L = shrink(w.get('land'), n) if n < H else w.get('land'); s.n = n; s.k = knobs; s.i = np.flatnonzero((w.get('land') > 0) if n == H else (shrink(w.get('land') > 0, n) > .3)); N = len(s.i)
        h = np.maximum(w.get('height'), 0) * (w.get('land') > 0); s.high = (h if n == H else shrink(h, n)).ravel()[s.i].astype('f4'); s.sun = sunlight(np.radians(lats(n))).astype('f4')[:, s.i // (2 * n)]
        s.lake = ((w.get('land') == 2) if n == H else shrink(w.get('land') == 2, n) > .5).ravel()[s.i]; s.store = np.full(N, 150, 'f4'); s.snow = np.zeros(N, 'f4'); s.water = np.full(N, 75, 'f4'); s.white = np.zeros((12, N), 'f4')

    def learn(s, other):
        """Takes over store, water and snow from a coarser one."""
        from .s5_air import grow
        for n in ('store', 'water', 'snow'):
            m = np.full(other.n * 2 * other.n, np.nan, 'f4'); m[other.i] = getattr(other, n); m = m.reshape(other.n, -1); ok = np.isfinite(m); a = grow(np.where(ok, m, 0), s.n) / np.maximum(grow(ok, s.n), 1e-6)
            setattr(s, n, np.where(grow(ok, s.n) > .01, a, np.nanmean(m)).ravel()[s.i].astype('f4'))

    def pick(s, a): return np.ascontiguousarray(a.reshape(12, -1)[:, s.i], dtype='f4')

    def spread(s, a): o = np.zeros((12, s.n * 2 * s.n), 'f4'); o[:, s.i] = a; return o.reshape(12, s.n, 2 * s.n)

    def run(s, rain, t, damp, years=3):
        """rain mm a month, t C at the real ground, damp of the column: (12, n, 2n). Fills s.snow_, s.evap, s.wet, s.runoff (12, cells)."""
        k = s.k; t = s.pick(t); s.could = thirst(t, s.sun, s.pick(damp), s.high, s.white, k).astype('f4')
        s.snow_, s.evap, s.wet, s.runoff, s.lack, s.white = _year(s.pick(rain), t, s.could, s.store, s.snow, s.water, s.lake, DAYS, k['snow_at'], k['days_differ'], k['melt'], k['ease'], k['quick'], k['drain'], k['ice'], years)
        s.store = (.5 * s.store + .5 * np.minimum(k['store_least'] + k['roots'] * s.lack, k['store_most'])).astype('f4')
        return s
