"""Run the water cycle. Makes temp, rain, snow, evap, wet, runoff out of the winds, the heat of air and sea, and the mountains.

The way, in ten lines (the laws themselves stand at the head of s5_air.py and s5_ground.py):
1. The sea evaporates: faster in wind, in dry air, and where the water is warmer than the air above it (Kondo 1975).
2. The wind carries the water. Most of it travels between 500 and 3000 m, so three winds are mixed: near the ground, at 1500 m, at 3000 m. Storms mix it to and fro.
3. Mountains hold back the wind, the low layer more than the high ones. What can't get over goes round, piles up in front or falls there. Behind them it is dry.
4. It rains by itself where the air is damp, storms wring out a share of the water every day, and slopes lift it. Over the sea damp air rains easily, over land it has to be much damper.
5. What falls on land is snow or rain, fills the ground, and goes back to the air as far as sun, heat and roots allow: forests hand the water on inland.
6. The rest runs off. Over a year: rain = evaporation + runoff on every spot of land, and for the whole world rain = evaporation (reckoned on a ball, where wind and water live, also for our flat maps).
7. Air and ground need each other, so they take turns: first on coarse cells (156 km), then on finer ones down to 20 km, each starting from the last.
Nothing here knows a place on the map. Every number below has a meaning; they were found on the Americas and the seas around them, the rest of the Earth is the test.
Sources: Bretherton 2004 (rain and damp air), Smith and Barstad 2004 (slopes), Trenberth 2011 (the water balance of the air), Kondo 1975 (the sea), Priestley and Taylor 1972, FAO 56, Gao 2014 (roots)."""
import time
import numpy as np
from world import *
from .s5_air import DAYS, Air, shrink, grow, full, vapour
from .s5_guess import guess_up, guess_storms
from .s5_ground import Ground
from .s5_slopes import Slopes

AIR = dict(
    low0=.426, low_land=.462, mid=.423, high=.198,                 # how much of the wind near the ground, at 1500 m, at 3000 m carries the water; low_land: that much more near the ground over land, where trees and hills brake the wind measured at 10 m
    mix0=.43, mix1=5.39,                                           # to and fro mixing, 100 000 m2/s: always, and for every hPa of storms (over the sine of the latitude)
    damp_height=2610., climbs=6.18,                                # m: height at which 1/e of the water is left above the ground; a wind climbs that many times its own height before 1/e of it is left, the rest goes round
    pass_height=6340.,                                             # m: the same as damp_height for what slopes push up: how much of the water does not fit over the pass in front
    sea_damp=1.704, sea_steep=2.496,                               # rain by itself over the sea: exp(steep (dampness - damp)) of the water a day. Dampness: water there / water the air could hold, 0 to 1
    land_damp=1.034, land_steep=6.668,                             # the same over land: nothing for long, then a lot
    meet=1.61, warmer=.82, tower=.707,                             # winds that meet (1) or part (-1) over the sea; sea air 5 C warmer than all around; water 5 C warmer than the air above, also over the near coast: each adds that much inside exp()
    beside=2.04,                                                   # land beside a sea whose air is 5 C colder than all around: that much less inside exp(), so deserts lie on cold seas
    storm_rain=.12, storm_dry=.207, storm_damp=.587,               # share of the water that storms wring out a day, for every 4 hPa above .8; nothing below storm_dry, all from storm_damp on
    climb=.765, storm_climb=.644,                                  # storms: that many times more for every km a day that the mean wind climbs; for every m per km that the land rises against the wind of the storms, which comes from the equator and with the high wind
    lift=.642, lift_damp=.95, lift_storm=.099,                     # share of the water pushed up a slope that falls there, from that dampness on, for every hPa of storms that much earlier
    gust0=.05, gust1=.262,                                         # m/s: gusts that push air up slopes from all sides, always and for every hPa of storms
    front=150.,                                                    # km over which the air rises before and on a slope, so that the rain doesn't all fall on the one square where the mountain begins
    wide=1450., aloft=.064, cold_skin=1.17)                        # the free air above knows nothing of a small cold sea: km it is smoothed over, share of that smooth heat, C it may be colder than that at most
GROUND = dict(
    cloud0=.1, cloud1=.592, bright=.19, pt=.991,                   # clouds without and with damp air, light thrown back by the ground, evaporation against what the sun alone would give (Priestley and Taylor: 1.26 over wet grass)
    snow_at=2.71, days_differ=5.66, melt=1.5,                      # C below which half falls as snow, C that the days of a month differ, mm of snow that melt a day for every C
    ease=.59, quick=4.33, drain=.558, ice=3000.,                   # fullness of the ground from which plants drink freely, how late a filling ground sheds rain, mm a day that seep away from full ground, mm of snow that stay lying, the rest flows off as ice
    roots=2.44, store_least=141.5, store_most=500.0)               # roots reach that many times the lack of a dry season, mm of water within reach at least and at most
SEA = dict(ce=1.455e-3, near0=.716, near1=.245, gusts=24.2)     # how well the sea gives off water; damp of the air just above it: near0 + near1 * dampness of the column; (m/s)2 of wind that every hPa of storms adds
SLOPES = dict(drift_km=25., share_km=120., slope_wet=.15, high_wet=.7, breeze=1., breeze_storm=.7)
TURNS = ((128, 256, 7, 3), (256, 1024, 3, 3))     # cells of the air from pole to pole, cells of the ground, turns of air and ground, years the ground goes through each time


def carrier(w, k):
    """The three layers of wind that carry the water, (3, 12, 2, 256, 512), how stormy it is, and the high wind."""
    low = w.get('wind'); h = to_c(np.maximum(w.get('height'), 0) * (w.get('land') > 0)) / 1000; L = to_c(w.get('land') > 0)
    storms = w.get('storms') if w.has('storms') else guess_storms(w)
    up = w.get('wind_up') if w.has('wind_up') else guess_up(w)
    mid = k['mid'] * np.clip(1 - h / 2, 0, 1); near = k['low0'] * (1 + k['low_land'] * L * np.clip(1 - h, 0, 1))     # open land brakes the wind only near the ground
    calm = np.minimum(np.cos(np.radians(lats(CH))) / np.cos(np.radians(84)), 1)[:, None]                            # round the poles the cells are slivers: a wind that blows into them from all sides would drown them
    return calm * np.stack([near * low, mid * up[:, 0], (k['high'] + k['mid'] - mid) * up[:, 1]]), storms, up[:, 1]


def stirred(warm, wind):
    """How much better the sea gives off water when it is warmer than the air (it boils up), how much worse when it is colder (fog lies on it). Kondo 1975, no number of ours."""
    s = warm / wind ** 2; s = s * np.abs(s) / (np.abs(s) + .01); return np.where(s < 0, .1 + .03 * np.maximum(s, -3.3) + .9 * np.exp(4.8 * np.minimum(s, 0)), 1 + .63 * np.sqrt(np.maximum(s, 0)))


def sea_gives(w, air, storms, k=SEA):
    """Evaporation of the sea as e0 - e1 * water in the air, mm a second (grid c)."""
    wind = np.sqrt((w.get('wind') ** 2).sum(1) + 1 + k['gusts'] * storms); sst = w.get('sst'); g = 1.2 * k['ce'] * wind * stirred(sst - air, wind) * (1 - w.get('ice')); qs = .622 * .98 * vapour(sst) / 1013; qa = .622 * vapour(air) / 1013
    return g * (qs - k['near0'] * qa), g * k['near1'] * qa / np.maximum(full(air, 0), .1)


def run(w, AIR=AIR, GROUND=GROUND, SLOPES=SLOPES, TURNS=TURNS, tell=True):
    t0 = time.time(); air = w.get('air'); V, storms, high = carrier(w, AIR); e0, e1 = sea_gives(w, air, storms); land = w.get('land') > 0; warm = (w.get('sst') - air) * (1 - to_c(land)) * (1 - w.get('ice')); days = DAYS[:, None, None]
    temp = to_f(air) - .006 * np.maximum(w.get('height'), 0) * land; X = .6 * full(air, 0); E = np.where(shrink(land, 256) > 0, 30., 0) * np.ones((12, 1, 1)); ground = None; slopes = Slopes(w, SLOPES)
    for n, fine, turns, years in TURNS:
        g = lambda a: shrink(a, n) if a.shape[-2] >= n else grow(a, n); t = shrink(temp, fine)
        A = Air(w, n, AIR); L = shrink(land, n); a, u, v, s, wa, s0, s1 = (g(x) for x in (air, V[:, :, 0].sum(0), V[:, :, 1].sum(0), storms, warm, e0, e1)); X = g(X); hi = g(high); layers = np.stack([g(x) for x in V])
        if ground is None or ground.n != fine:
            old, ground = ground, Ground(w, GROUND, fine)
            if old: ground.learn(old); E = grow(E, fine) * (shrink(land, fine) > 0)
        for turn in range(turns):
            X, rain, rise, damp, count = A.carry(X, a, u, v, s, wa, shrink(E, n) / 86400 / days + (1 - L) * s0, (1 - L) * s1, hi, layers, good=1e-5 if (n, turn) == (TURNS[-1][0], turns - 1) else 1e-4)
            falls = slopes.rain(rain, X, u, v, s, AIR['damp_height']) if fine == H else np.maximum(grow(rain, fine), 0); ground.run(falls, t, grow(damp, fine), years)
            new = ground.spread(ground.evap) * (1 if fine == H else shrink(land, fine)); change = np.abs(new - E).mean() / max(E.mean(), 1e-9); E = new
            if tell: print(f'  {n:5} turn {turn + 1}: {count.max():.0f} sweeps, evaporation on land changed by {100 * change:.1f} %, {time.time() - t0:.0f} s', flush=True)
    sea = np.maximum(grow(s0 - s1 * X * A.phi, H), 0) * 86400 * days; G = ground.spread
    w.put('temp', temp); w.put('rain', falls); w.put('snow', G(ground.snow_)); w.put('evap', np.where(land, E, sea)); w.put('wet', np.where(land, G(ground.wet), 1)); w.put('runoff', G(np.where(ground.lake, np.maximum(ground.runoff.mean(0), 0), ground.runoff)))     # a lake evens out the year, and what it drinks from its rivers isn't runoff
    w.water = dict(rise=rise, damp=damp, store=ground.store, X=X, rain=rain, u=u, v=v, storms=s, A=A)
    if tell: balance(w)


def balance(w):
    """Does every drop come back? In 1000 km3 a year, on a globe as the air sees it."""
    A = np.cos(np.radians(lats(H)))[:, None] * (ROUND / 2 / H) ** 2 / 1e9; L = w.get('land') > 0; s = lambda n, m: float((A * m * w.get(n).sum(0, dtype='f8')).sum())
    a, b, c, d, r = s('rain', L), s('rain', ~L), s('evap', L), s('evap', ~L), s('runoff', L); lake = L & (w.get('land') == 2); drunk = float((A * lake * np.maximum((w.get('evap') - w.get('rain')).sum(0, dtype='f8'), 0)).sum())
    if w.flat: m = lambda n: w.get(n).sum(0, dtype='f8')[L].mean(); print(f'  (wind and water run on a ball, so these sums are those of a ball. On the flat map, all squares alike: land {100 * L.mean():.0f} % of the map, on it {m("rain"):.0f} mm of rain a year, {m("evap"):.0f} evaporate, {m("runoff"):.0f} run off)')
    print(f'  water in 1000 km3 a year: rain on land {a:.1f} (Earth 110 to 117), on the sea {b:.1f} (385 to 403); evaporation of land {c:.1f} (66 to 74), of the sea {d:.1f} (430 to 450); runoff {r:.1f} (40 to 46), of it lakes drink {drunk:.1f} again')
    print(f'  all rain / all evaporation {(a + b) / (c + d):.4f}, land: rain / (evaporation + runoff) {a / max(c + r - drunk, 1e-9):.4f}')
    return dict(rain_land=a, rain_sea=b, evap_land=c, evap_sea=d, runoff=r)


# How good it is (2027-01-02). Likeness of the rain of every month / of the year, land only, with the measured winds:
#   Americas .876 / .869 (tuned on), all other lands .877 / .899 (never seen). Sea .96 / .97 and .95 / .96. Against rain gauges, year: .74 and .86. Evaporation .91 and .89, snow .93 and .96 by month.
#   The biomes that s8_life makes out of this rain: 87.3 % of the land right within 300 km (Americas 82.0, rest 89.6). Out of the measured rain: 90.9 (87.2, 92.5). Numbers a hair apart move the half of the Americas by .8, so less than that means nothing.
#   Dry months 1.8 in the Americas (real 2.0), 5.2 elsewhere (5.3). Land with less than 250 mm: 3.9 % (3.4) and 24.2 % (26.8).
# With our own winds, storms and air (commit feceaf57) over the measured sea: land .57 and .76 by month, .58 and .82 by year; biomes 84.5 % (80.5, 86.3).
# Without wind_up and storms (stand-ins of s5_guess): land .43 and .50 by month.
# Worlds nobody tuned for: the mirrored Earth gives the mirror image (mean miss .005 mm a month), a world of sea gives belts, a square continent two deserts and a wet belt between, a wall in its west a wet side and a dry side.
# Still wrong: winter rain of the Mediterranean a quarter and of California two fifths too little, the summer there not dry enough; deserts on cold seas (Namib, Atacama) get 150 mm instead of 30, the Empty Quarter 140 instead of 20;
#   the south edge of the Sahara and Yemen get too much from May to July, because there a shallow damp wind slips under hot dry air, and here is one layer of water and not two; the mountains of inner Asia get too little in summer.
