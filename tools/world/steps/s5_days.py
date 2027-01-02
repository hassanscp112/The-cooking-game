"""Single days (part of s5_weather): out of the means of a month a real year, day after day, for any place.

    from steps.s5_days import days, hours
    y = days(w, lat, lon, seed)          one year: y['rain'][d] ..., d = 0 is the 1st of January. The same world, place and seed give the same year
    h = hours(y, d)                      how day d goes, hour by hour (0 to 23, by the sun: at 12 it stands highest)

1. Weather is made of hidden waves that lie over the whole globe and move on with the wind (sums of random waves, one seed). So it hangs together: two villages 50 km apart have nearly the same rain and the same cold spell, two lands 3,000 km apart have not.
   How far and how long: cold and warm air 1,000 km and 3 days, storms and their rain 600 km, showers 110 km and hours (measured at 3,500 stations).
2. Each day then asks: how high does the wave stand against what this month allows? So over many years every month keeps its means: rain, days of rain, heat, cloud, wind, fog, thunder (Richardson 1981, Wilks 1998).
3. Things go together as they do outside: rain comes with cloud and wind; a rainy day is mild in winter and cool in summer; a clear sky makes a warm noon and a cold night; fog needs calm and damp; dust needs wind; thunder needs rain and heat.
4. Great tropical storms cross the map one by one (s5_storms) and bring their own wind and rain.
5. The course of a day is measured too (hourly reports of 515 stations of the Americas; 1,091 elsewhere show the same): COURSE."""
import numpy as np
from numba import njit, prange
from scipy.special import ndtr, ndtri, gamma
from world import *
from .s5_sky import Sky, smooth, vapour, dewpoint, sunlight, DAYS
from .s5_storms import one_year

#       name: (km, days, share of the wind above that moves it)
WAVES = {'front': (620, 2.6, .55), 'shower': (110, .8, .3), 'season': (2500, 45., 0.), 'air': (900, 3.3, .22), 'east': (750, 3., .3), 'north': (750, 3., .3), 'veil': (350, 1.2, .4), 'damp': (450, 2., .3), 'mist': (220, 1.5, .1), 'bolt': (90, .7, .2), 'grit': (350, 1., .3), 'hour': (250, .5, .2), 'local': (45, 1.8, 0.), 'here': (45, 1.2, 0.)}
NWAVES, BLOCK = 220, 8                                                               # waves in each; after so many days new ones take over, softly

# share of all reports in each three hours of the day (0-3, 3-6, ... 21-24), against the day's mean
COURSE = {'fog inland': (1.25, 2.35, 2.20, .55, .20, .25, .38, .70), 'fog sea': (1.15, 1.35, 1.30, .87, .70, .72, .82, .98), 'fog cold': (1.06, 1.28, 1.55, 1.04, .64, .68, .78, .95),
          'thunder inland': (.82, .68, .50, .54, 1.27, 1.70, 1.46, 1.02), 'thunder sea': (1.15, 1.10, 1.0, .85, .90, .95, .97, 1.08), 'thunder coast': (.64, .67, .52, .78, 1.83, 1.88, 1.05, .63),
          'dust': (.38, .32, .55, 1.27, 1.98, 1.90, 1.02, .58), 'rain': (.97, 1.02, 1.07, 1.0, .99, 1.0, .98, .97), 'snow': (.97, 1.03, 1.12, 1.09, 1.0, .92, .92, .95),
          'wind land': (.80, .78, .92, 1.17, 1.28, 1.24, .96, .86), 'wind sea': (.96, .97, .98, 1.04, 1.07, 1.03, .98, .97), 'cloud': (.89, .95, 1.05, 1.07, 1.08, 1.06, .98, .91)}


@njit(parallel=True, fastmath=True, cache=True)
def _sum(x, e, n, U, V, K, om, ph, t, block):
    """Hidden field at places x (P, 3) on days t: waves K (1/km), om (1/day), ph (blocks, waves); U, V (P, 12) km a day"""
    P, T, N = len(x), len(t), len(K); o = np.zeros((P, T), np.float32); a = np.sqrt(2 / N)
    for p in prange(P):
        for i in range(T):
            b = int(np.floor(t[i] / block)); f = t[i] / block - b; s = 0.
            for c in range(2):
                q = b + c; w = np.cos(f * np.pi / 2) if c == 0 else np.sin(f * np.pi / 2); dt = t[i] - q * block; m = int((q * block % 365) / 30.42) % 12; dx = -U[p, m] * dt; dy = -V[p, m] * dt; r = 0.
                x0 = x[p, 0] + e[p, 0] * dx + n[p, 0] * dy; x1 = x[p, 1] + e[p, 1] * dx + n[p, 1] * dy; x2 = x[p, 2] + n[p, 2] * dy
                for k in range(N): r += np.cos(K[k, 0] * x0 + K[k, 1] * x1 + K[k, 2] * x2 + om[k] * t[i] + ph[q, k])
                s += w * r
            o[p, i] = a * s
    return o


def _smooth_year():
    """(365, 12): days out of monthly means, going gently from month to month and still keeping every mean"""
    m = np.repeat(np.arange(12), [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]); n = np.bincount(m); mid = np.cumsum(n) - n / 2; d = np.arange(365) + .5; A = np.zeros((365, 12))
    for i, x in enumerate(d):
        b = np.searchsorted(mid, x) % 12; a = (b - 1) % 12; gap = (mid[b] - mid[a]) % 365; f = ((x - mid[a]) % 365) / gap; A[i, a] += 1 - f; A[i, b] += f
    M = np.stack([A[m == j].mean(0) for j in range(12)]); return A @ np.linalg.inv(M), m


YEAR, MONTH = _smooth_year(); _g = np.linspace(-4, 4, 81); _w = np.exp(-_g ** 2 / 2); _w /= _w.sum(); SHARP = 1.7
_a = np.linspace(-9, 9, 181); _c = np.array([(1 / (1 + np.exp(-(a + SHARP * _g))) * _w).sum() for a in _a])
def expit(x): return 1 / (1 + np.exp(-np.clip(x, -30, 30)))
def unit(**k):
    """Waves added so that the sum is again a wave of height 1: unit(front=(z, .7), own=(y, .5)); every wave stands for itself"""
    s = sum(z * f for z, f in k.values()); return s / np.maximum(np.sqrt(sum(np.square(f) for z, f in k.values())), 1e-6)


class Days:
    def __init__(s, w, seed=1, sky=None):
        s.w, s.seed, s.sky = w, int(seed), sky or Sky(w); s.made = {}; U = w.get('wind_up').mean(2)                                     # wind between 1500 and 3000 m: it moves the weather
        s.up = np.stack([smooth(U[:, i], 1500) for i in (0, 1)], 1) * 86.4; s.V = w.get('wind'); L = w.get('land') > 0; s.land = L

    def month(s, name, r, c):
        """(places, 12) of one field"""
        if name not in s.made:
            w = s.w; s.made[name] = np.asarray({'fog': lambda: w.get('fog') / 100., 'thunder': lambda: w.get('thunder') / 100., 'dust': lambda: w.get('dust') / 100., 'blizzard': lambda: w.get('blizzard') / 100.}.get(name, lambda: getattr(s.sky, name))(), 'f4')
        a = s.made[name]; return a[:, r, c].T if a.ndim == 3 else np.repeat(a[r, c][:, None], 12, 1)

    def waves(s, name, x, e, n, u, v, t):
        km, tau, drift = WAVES[name]; rng = np.random.default_rng([s.seed, sorted(WAVES).index(name)]); q = np.sqrt(2 * rng.exponential(1, NWAVES)); K = rng.standard_normal((NWAVES, 3)) / np.maximum(q, .12)[:, None] / (km * .9); om = np.clip(rng.standard_cauchy(NWAVES), -60, 60) / tau
        block = max(BLOCK, 3 * tau); ph = rng.uniform(0, 2 * np.pi, (int(t[-1] // block) + 2, NWAVES)); return _sum(x, e, n, u * drift, v * drift, K, om, ph, t, float(block))

    def at(s, lat, lon, years=1):
        """Dictionary of arrays (places, 365 * years)"""
        lat, lon = np.atleast_1d(np.asarray(lat, 'f8')), np.atleast_1d(np.asarray(lon, 'f8')); r = np.clip(((90 - lat) / 180 * H).astype(int), 0, H - 1); c = ((lon + 180) / 360 * W).astype(int) % W; j, i = r // 4, c // 4; la, lo = np.radians(lat), np.radians(lon); P = len(lat); T = 365 * years; t = np.arange(T) + .5
        x = 6371 * np.stack([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)], 1); e = np.stack([-np.sin(lo), np.cos(lo), 0 * lo], 1); n = np.stack([-np.sin(la) * np.cos(lo), -np.sin(la) * np.sin(lo), np.cos(la)], 1); u, v = s.up[:, 0, j, i].T, s.up[:, 1, j, i].T
        Y = np.tile(YEAR, (years, 1)).T; day = lambda a, lo_=None: (lambda b: b if lo_ is None else np.maximum(b, lo_))(a @ Y); g = lambda k, lo_=None: day(s.month(k, r, c), lo_); share = lambda k: np.clip(s.month(k, r, c) @ Y, 0, .995)
        Z = {k: s.waves(k, x, e, n, u, v, t) for k in WAVES}; land = s.land[r, c][:, None]; storm = g('storm', .1); temp = g('t')
        # rain
        p = share('wetdays'); wide = np.clip(.22 + .38 * storm - .012 * (temp - 10), .12, .85); zr = unit(a=(Z['front'], np.sqrt(wide)), b=(Z['shower'], np.sqrt(1 - wide)), c=(Z['season'], .10)); F = ndtr(zr); wet = F > 1 - p; much = np.maximum(s.month('rain', r, c) / np.maximum(s.month('wetdays', r, c), .003), 1.3)
        much = np.minimum(much, 90) @ Y; k = np.clip(.90 - .008 * np.maximum(temp - 5, 0), .68, .90); q = np.clip((F - 1 + p) / np.maximum(p, 1e-4), 1e-6, 1 - 1e-6); rain = np.where(wet, 1 + np.maximum(much - 1, .3) * (-np.log1p(-q)) ** (1 / k) / gamma(1 + 1 / k), 0)
        few = np.minimum(.03 + .05 * storm, .6 * p); drip = ~wet & (F > 1 - p - few); rain = np.where(drip, .2 + .8 * (F - 1 + p + few) / np.maximum(few, 1e-4), rain)
        # cloud, heat, damp
        cl = expit(np.interp(share('cloud'), _c, _a) + SHARP * unit(a=(zr, .8), b=(Z['veil'], .6))); cl = np.where(wet, np.maximum(cl, .55), cl)
        go = np.clip(1.3 * (-.334 + .14 * storm - .112 * (temp - temp.mean(1, keepdims=True)) / 10 + .15 * g('sea') + .04 * np.ptp(s.month('t', r, c), 1)[:, None] / 10), -.55, .5); swing = 1.08 * g('swing', .5); own = np.clip(.5 / swing, .05, .4); za = go * zr + np.sqrt(1 - go ** 2) * unit(a=(Z['air'], np.sqrt(1 - own)), b=(Z['season'], np.clip(.10 * swing + .05, .2, .65)), c=(Z['here'], np.sqrt(own))); mean = temp + swing * za
        span = np.clip(1 + .62 * (share('cloud') - cl) + np.minimum(.12 + .05 * swing, .45) * unit(a=(Z['damp'], .7), b=(Z['here'], -.5)), .25, 2.2) * g('range'); low, high = mean - span / 2, mean + span / 2
        gap = np.maximum(temp - g('dew'), .5); sp = np.minimum(3.05 * (1 - np.exp(-gap / 9)) / gap, .33); dry = gap * np.maximum(1 + sp * unit(a=(zr, -.45), b=(za, np.clip(.05 * (gap - 2.5), 0, .6)), c=(Z['damp'], .75)), .15) ** 2 / (1 + sp * sp); dew = np.minimum(mean - dry, low + 1.)      # how far the dew point lies below: moves by half of itself where it is damp, by 5 C in deserts, more on hot days and less with rain (1,600 stations)
        # wind: the month's mean wind and a gust from the side on which the storm passes
        U, V = (s.V[:, h, j, i].T @ Y for h in (0, 1)); gust = 1.5 + .72 * 5 * storm; stir = np.exp(.16 * np.minimum(storm, 1.6) * zr); a, b = U + gust * Z['east'] * stir, V + gust * Z['north'] * stir; G = np.hypot(a, b); m2 = U ** 2 + V ** 2 + 2 * gust ** 2; k = np.clip(.68 + .22 * storm, .7, 1.05); strong = (G / np.sqrt(m2)) ** k * g('speed', .8) * (1.03 + .08 * k) * np.exp(.24 * Z['local'] - .029); zw = ndtri(np.clip(1 - np.exp(-G ** 2 / m2), 1e-4, 1 - 1e-4))
        # fog, thunder, dust, snowstorm: on so many days, and on those that suit them
        zc = (cl - share('cloud')) * 3; pf = share('fog'); pt = share('thunder'); pd = share('dust'); pb = share('blizzard'); far = g('sea') > .5
        fog = ndtr(unit(a=(zw, -.55), b=(Z['damp'], -.35), c=(Z['mist'], .75))) > 1 - pf; thunder = ndtr(unit(a=(zr, .8), b=(za, .25), c=(Z['bolt'], .55)) / np.sqrt(1 + .32 * go)) > 1 - pt; dust = (ndtr(unit(a=(zw, .8), b=(zr, -.3), c=(Z['grit'], .5))) > 1 - pd) & (rain < 3); bliz = ndtr(unit(a=(zw, .8), b=(zr, .35), c=(Z['grit'], .45))) > 1 - pb
        strong = np.where(fog & ~far, np.minimum(strong, .55 * g('speed') + .4), strong); dew = np.where(fog, np.maximum(dew, low), dew); rain = np.where(thunder, np.maximum(rain, .5), rain); cl = np.where(thunder, np.maximum(cl, .5), cl); strong = np.where(dust, np.maximum(strong, 6.5), strong); strong = np.where(bliz, np.maximum(strong, 8.5), strong)
        # great tropical storms
        blow = np.zeros((P, T), 'f4'); turn = np.zeros((P, T), 'f4')
        for yr in range(years):
            way = one_year(s.w, s.seed * 1000 + yr)
            if len(way) == 0: continue
            wl, wo = np.radians(way[:, 2]), np.radians(way[:, 3]); wx = np.stack([np.cos(wl) * np.cos(wo), np.cos(wl) * np.sin(wo), np.sin(wl)], 1); D = 6371 * np.arccos(np.clip(x / 6371 @ wx.T, -1, 1)); power = way[None, :, 4] * .514 * np.where(D < 35, D / 35 * .8 + .2, (35 / np.maximum(D, 35)) ** .55); wetness = 160 * (way[None, :, 4] / 80) * np.exp(-D / 170) / 4
            for pl in np.nonzero((D < 600).any(1))[0]:
                near = np.nonzero(D[pl] < 600)[0]; dd = np.clip(way[near, 1].astype(int), 0, 364) + yr * 365; top = np.zeros(T); np.maximum.at(top, dd, power[pl, near]); more = np.zeros(T); np.add.at(more, dd, wetness[pl, near]); hit = top > 9; best = np.zeros(T, int); o = np.argsort(power[pl, near]); best[dd[o]] = near[o]; blow[pl] = np.where(hit, top, 0); rain[pl] = np.maximum(rain[pl], more * (more > 3))
                ang = np.arctan2(way[best, 2] - lat[pl], (way[best, 3] - lon[pl] + 180) % 360 - 180); turn[pl] = np.degrees(ang) * 1.                         # direction to the storm, against the clock from east
        tropic = blow > 14; rough = land * .25; strong = np.where(blow > 0, np.maximum(strong, blow * (.72 - rough)), strong); cl = np.where(blow > 0, np.maximum(cl, .85), cl); from_ = np.degrees(np.arctan2(-a, -b)) % 360; side = np.where(lat > 0, 1, -1)[:, None]; from_ = np.where(blow > 0, (90 - turn - side * 90) % 360, from_)
        white = expit((1.3 - mean) / .6); o = dict(rain=rain, snow=white * rain, high=high, low=low, mean=mean, cloud=cl, wind=strong, wind_from=from_, dew=dew, thunder=thunder, fog=fog & ~tropic, dust=dust, blizzard=bliz & (mean < 1), storm=tropic, gust=np.maximum(strong * (1.9 - .25 * ~land) + 1.5 * thunder, blow))
        o = {k: np.asarray(v_, v_.dtype if v_.dtype == bool else 'f4') for k, v_ in o.items()}; o.update(lat=lat, lon=lon, hour=ndtr(Z['hour']).astype('f4'), shower=(1 - wide).astype('f4'), coast=np.broadcast_to(far, (P, T)), light=(np.tile(sunlight_day(lat), (1, years))).astype('f4')); return o


def sunlight_day(lat):
    """(places, 365) hours of daylight"""
    d = .4093 * np.sin(2 * np.pi * (np.arange(365) - 79.5) / 365); return 24 / np.pi * np.arccos(np.clip(-np.tan(np.radians(np.clip(lat, -89.5, 89.5)))[:, None] * np.tan(d), -1, 1))


def days(w, lat, lon, seed=1):
    """One year at one place, 365 numbers each: rain (mm, snow as water), snow (mm of it), high, low, mean, dew (C), cloud (0 to 1), wind, gust (m/s), wind_from (degrees), thunder, fog, dust, blizzard, storm (yes or no)"""
    if getattr(w, 'days_', None) is None or w.days_.seed != int(seed): w.days_ = Days(w, seed, sky=(getattr(w, 'weather', None) or {}).get('sky'))
    o = w.days_.at(lat, lon); return {k: v[0] for k, v in o.items()}


DEW = ((-.25, -.5, -.65, .05, .5, .5, .35, 0., -.25), (.3, .35, .7, .85, -.25, -1.3, -.85, .05, .3))                         # C: dew point of an hour against the day's: damp land (least at dawn, when dew has fallen) and dry land (least in the afternoon, when dry air comes down); 80 stations of the Americas, the others are alike


def course(name, h):
    """A value of COURSE at hour h (array), gently"""
    a = np.array(COURSE[name]); return np.interp((np.asarray(h, 'f8') - 1.5) % 24, np.arange(9) * 3., np.append(a, a[0]))


def hours(y, d, k=None):
    """How day d of the year y goes: 24 values each. temp, dew, cloud, wind, rain (mm in the hour), snow, fog, dust, thunder (0 to 1, how strong), sun (height, -1 to 1), base (m above this ground where the clouds begin; higher mountains stand in fog), by the sun's clock"""
    g = (lambda n, i=d: y[n][i % len(y['rain'])]) if k is None else (lambda n, i=d: y[n][k][i % y['rain'].shape[1]]); h = np.arange(24) + .5; lat = np.radians(float(y['lat'] if k is None else y['lat'][k])); dec = .4093 * np.sin(2 * np.pi * (d % 365 - 79.5) / 365); up = np.sin(lat) * np.sin(dec) - np.cos(lat) * np.cos(dec) * np.cos(h * np.pi / 12)
    L = float(g('light')); rise, top = 12 - L / 2, 12 + min(L, 20) * .2; low, high, next_, before = g('low'), g('high'), g('low', d + 1), g('high', d - 1); set_ = 12 + L / 2
    if L < 1 or L > 23: rise, set_, top = 4., 18., 14.5
    warm = np.where(h < rise, 0, np.sin(np.clip((h - rise) / (top - rise), 0, 1) * np.pi / 2)); ev = low + (high - low) * np.cos(np.clip((set_ - top) / (rise + 24 - top), 0, 1) * np.pi / 2) ** .8; fall = lambda x, a, b: b + (a - b) * np.exp(-2.2 * x / max(rise + 24 - set_, 1)); ys = low + (before - low) * np.cos(np.clip((set_ - top) / (rise + 24 - top), 0, 1) * np.pi / 2) ** .8
    temp = np.where(h < rise, fall(h + 24 - set_, ys, low), np.where(h <= top, low + (high - low) * warm, np.where(h < set_, high + (ev - high) * np.clip((h - top) / max(set_ - top, .1), 0, 1) ** 1.5, fall(h - set_, ev, next_))))
    coast, cold = bool(g('coast')), g('mean') < 2; thunder = bool(g('thunder')); rain = float(g('rain')); o = dict(hour=np.arange(24), temp=temp, sun=up); sea = 'sea' if coast else 'land'; o['wind'] = g('wind') * course('wind ' + sea, h); o['cloud'] = np.clip(g('cloud') * (1 + (course('cloud', h) - 1) * (1.6 if g('cloud') < .7 else .5)), 0, 1)
    # rain falls in one piece: showers short and mostly in the afternoon, rain of a wide storm long and at any hour
    name = ('thunder coast' if coast else 'thunder inland') if thunder else ('snow' if cold else 'rain'); q = np.cumsum(course(name, h)); at = float(np.interp(g('hour') * q[-1], q, h)); rate = 7. if thunder else (1.1 + 4. * g('shower') ** 2) * (.5 if cold else 1); n = np.clip(rain / rate, .8, 20); x = np.clip(1 - np.abs((h - at + 12) % 24 - 12) / (n / 2 + .5), 0, 1) ** .7
    o['rain'] = rain * x / max(x.sum(), 1e-6); o['snow'] = o['rain'] * (g('snow') / rain if rain > 0 else 0); o['cloud'] = np.maximum(o['cloud'], np.minimum(.98, 1.6 * np.clip(1 - np.abs((h - at + 12) % 24 - 12) / (n / 2 + 2.5), 0, 1)) * (rain > .5)); o['thunder'] = np.where(x > 0, x, 0) * thunder
    wide = float(np.clip((g('mean') - g('dew') - 4) / 8, 0, 1)); o['dew'] = np.minimum(g('dew') + (1 - wide) * np.interp((h - 1.5) % 24, np.arange(9) * 3., DEW[0]) + wide * np.interp((h - 1.5) % 24, np.arange(9) * 3., DEW[1]), temp)
    f = course('fog cold' if cold and not coast else 'fog sea' if coast else 'fog inland', h); o['fog'] = np.clip((f - (.55 if coast else .75)) / .9, 0, 1) * bool(g('fog')); o['dust'] = np.clip(course('dust', h) / 1.9, 0, 1) * bool(g('dust')); o['cloud'] = np.maximum(o['cloud'], o['fog'] * .9)
    o['base'] = np.where(o['fog'] > .1, 0, 125 * np.maximum(temp - o['dew'], .4) * np.where(o['rain'] > .1, .6, 1)); return o                         # 125 m for every C between heat and dew point (Espy, Lawrence 2005): mountains that stand higher are in the clouds
