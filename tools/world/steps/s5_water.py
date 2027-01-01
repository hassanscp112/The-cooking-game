"""Run the water cycle. Makes temp, rain, snow, evap, wet, runoff out of the winds, the heat of air and sea, and the mountains.

The way, in ten lines (the laws themselves stand at the head of s5_air.py and s5_ground.py):
1. The sea evaporates: faster in wind, in dry air and where the water is warmer than the air.
2. The wind carries the water. Most of it travels between 500 and 3000 m, so three winds are mixed: near the ground, at 1500 m, at 3000 m. Storms mix it to and fro.
3. Mountains hold back what is lower than their passes. What can't get over goes round, piles up in front or falls there. Behind them it is dry.
4. It rains where air is damp, so above all where winds meet and bring more than they take away; on slopes; and at fronts, where warm air climbs over cold air.
5. What falls on land is snow or rain, fills the ground, and goes back to the air as far as sun, heat and roots allow: forests hand the water on inland.
6. The rest runs off. Over a year: rain = evaporation + runoff on every spot of land, and for the whole world rain = evaporation.
7. Air and ground need each other, so they take turns: first on coarse cells (156 km), then on finer ones down to 20 km, each starting from the last.
Nothing here knows a place on the map. Every number below has a meaning; they were found on the Americas and the seas around them, the rest of the Earth is the test.
Sources: Bretherton 2004 (rain and damp air), Smith and Barstad 2004 (slopes), Trenberth 2011 (the water balance of the air), Priestley and Taylor 1972, FAO 56, Gao 2014 (roots)."""
import time
import numpy as np
from world import *
from .s5_air import DAYS, Air, shrink, grow, full, vapour
from .s5_guess import guess_up, guess_storms
from .s5_ground import Ground
from .s5_slopes import Slopes

AIR = dict(
    damp_height=2000., pass_height=5000., rain_damp=1.0, rain_steep=8., rain_storm=.03, gust0=2., gust1=1., mix0=1., mix1=2.5,
    lift=.5, lift_damp=.3, lift_storm=.03, front=.5, cold_skin=2., low0=.42, low_land=.6, mid=.35, high=.3, aloft=.6, wide=1500., local=0., front_from=2.5, mix_p=1.)
GROUND = dict(
    cloud0=.1, cloud1=.6, bright=.25, pt=1.1, snow_at=2., days_differ=3.7, melt=2.5, ease=.5, quick=4.3, drain=.9, ice=3000., roots=2.9, store_least=140., store_most=500.)
SEA = dict(ce=1.25e-3, near0=.60, near1=.28)
SLOPES = dict(drift_km=25., share_km=120., slope_wet=.15, high_wet=.7, breeze=1., breeze_storm=.7)
TURNS = ((128, 256, 7, 3), (256, 1024, 3, 3))     # cells of the air from pole to pole, cells of the ground, turns of air and ground, years the ground goes through each time


def carrier(w, k):
    """The wind that carries the water, (12, 256, 512) east and north, and how stormy it is."""
    low = w.get('wind'); h = to_c(np.maximum(w.get('height'), 0) * (w.get('land') > 0)) / 1000; L = to_c(w.get('land') > 0)
    storms = w.get('storms') if w.has('storms') else guess_storms(w)
    up = w.get('wind_up') if w.has('wind_up') else guess_up(w)
    mid = k['mid'] * np.clip(1 - h / 2, 0, 1); near = k['low0'] * (1 + k['low_land'] * L * np.clip(1 - h, 0, 1))     # open land brakes the wind only near the ground
    return near * low + mid * up[:, 0] + (k['high'] + k['mid'] - mid) * up[:, 1], storms


def sea_gives(w, air, storms, k=SEA):
    """Evaporation of the sea as e0 - e1 * water in the air, mm a second (grid c)."""
    wind = np.sqrt((w.get('wind') ** 2).sum(1) + 1 + 13 * storms); g = 1.2 * k['ce'] * wind * (1 - w.get('ice')); qs = .622 * .98 * vapour(w.get('sst')) / 1013; qa = .622 * vapour(air) / 1013
    return g * (qs - k['near0'] * qa), g * k['near1'] * qa / np.maximum(full(air, 0), .1)


def run(w, AIR=AIR, GROUND=GROUND, SLOPES=SLOPES, TURNS=TURNS, tell=True):
    t0 = time.time(); air = w.get('air'); V, storms = carrier(w, AIR); e0, e1 = sea_gives(w, air, storms); land = w.get('land') > 0; days = DAYS[:, None, None]
    temp = to_f(air) - .006 * np.maximum(w.get('height'), 0) * land; X = .6 * full(air, 0); E = np.where(shrink(land, 256) > 0, 30., 0) * np.ones((12, 1, 1)); ground = None; slopes = Slopes(w, SLOPES)
    for n, fine, turns, years in TURNS:
        g = lambda a: shrink(a, n) if a.shape[-2] >= n else grow(a, n); t = shrink(temp, fine)
        A = Air(w, n, AIR); L = shrink(land, n); a, u, v, s, s0, s1 = (g(x) for x in (air, V[:, 0], V[:, 1], storms, e0, e1)); X = g(X)
        if ground is None or ground.n != fine:
            old, ground = ground, Ground(w, GROUND, fine)
            if old: ground.learn(old); E = grow(E, fine) * (shrink(land, fine) > 0)
        for turn in range(turns):
            X, rain, rise, damp, count = A.carry(X, a, u, v, s, shrink(E, n) / 86400 / days + (1 - L) * s0, (1 - L) * s1)
            falls = slopes.rain(rain, X, u, v, s, AIR['damp_height']) if fine == H else np.maximum(grow(rain, fine), 0); ground.run(falls, t, grow(damp, fine), years)
            new = ground.spread(ground.evap) * (1 if fine == H else shrink(land, fine)); change = np.abs(new - E).mean() / E.mean(); E = new
            if tell: print(f'  {n:5} turn {turn + 1}: {count.max():.0f} sweeps, evaporation on land changed by {100 * change:.1f} %, {time.time() - t0:.0f} s', flush=True)
    sea = np.maximum(grow((1 - L) * (s0 - s1 * X * A.phi), H), 0) * 86400 * days; G = ground.spread
    w.put('temp', temp); w.put('rain', falls); w.put('snow', G(ground.snow_)); w.put('evap', np.where(land, E, sea)); w.put('wet', np.where(land, G(ground.wet), 1)); w.put('runoff', G(ground.runoff))
    w.water = dict(rise=rise, damp=damp, store=ground.store, X=X, rain=rain, u=u, v=v, storms=s, A=A)
    if tell: balance(w)


def balance(w):
    """Does every drop come back? In 1000 km3 a year."""
    A = w.area()[:, None] / 1e9; L = w.get('land') > 0; s = lambda n, m: float((A * m * w.get(n).sum(0, dtype='f8')).sum())
    a, b, c, d, r = s('rain', L), s('rain', ~L), s('evap', L), s('evap', ~L), s('runoff', L)
    print(f'  water in 1000 km3 a year: rain on land {a:.1f} (Earth 110 to 117), on the sea {b:.1f} (385 to 403); evaporation of land {c:.1f} (66 to 74), of the sea {d:.1f} (430 to 450); runoff {r:.1f} (40 to 46)')
    print(f'  all rain / all evaporation {(a + b) / (c + d):.4f}, land: rain / (evaporation + runoff) {a / (c + r):.4f}')
    return dict(rain_land=a, rain_sea=b, evap_land=c, evap_sea=d, runoff=r)
