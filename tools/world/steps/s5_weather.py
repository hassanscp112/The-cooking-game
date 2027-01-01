"""Give every land its weather. Makes fog, thunder, dust, blizzard, cyclone, monsoon, and (tell, after the lands are known) weather.json: for every kind of land and month the sky, and how a day goes.

The way, in ten lines (the laws stand in the files beside this one):
1. A month's mean says nothing about a day. So first: how damp the air is, how far night and day lie apart, how often it rains, how windy it can get (s5_sky).
2. Fog has two reasons. At sea: warm damp air drifts over cold water; trails are laid back along the wind to see where the air comes from (s5_trails). On land: a long calm clear night over damp ground cools the air below its dew point.
3. Thunder: ground air, lifted to 5,500 m, is warmer than what lies there. That needs heat, damp, rain, and land under it rather than sea; mountains start it.
4. Dust: bare loose ground (dry this year and this month, no snow), low basins more than mountains, and wind beyond a threshold; then it flies with the wind for a day and rain washes it out.
5. Snowstorm: snow falling or lying loose, frost, and wind; forests and hills break the wind.
6. Great tropical storms are born, travel and die one by one, 600 years of them (s5_storms).
7. Monsoon: the wind turns round between the dry and the wet half of the year, and brings the rain with it (Wang and Ding 2008: 2 mm a day more than in winter, 55 % of the year's rain in five months).
8. Single days hang together: weather comes in spells and moves across the map with the wind (s5_days).
9. All numbers were found on the Americas: 1,140 weather stations there, 2,450 elsewhere are the test. No place is named anywhere.
Sources: stations GSOD and ISD (NOAA), storm tracks TC PRIMED (NOAA), clouds ERA5; Romps 2014 (thunder), Ginoux 2001 (dust from basins), Tippett 2011 (births of storms), Dorman 2020 (sea fog), Richardson 1981 and Wilks 1998 (days from months)."""
import time
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, minimum_filter, distance_transform_edt
from scipy.special import ndtr
from world import *
from .s5_sky import Sky, smooth, vapour, MD, DAYS
from .s5_trails import trails, TRAIL
from .s5_storms import storms

FOG = dict(sea=.72, open=.75, top=500., night=.6, start=-1.25, cool=.47, calm=.35, low=.10, long=.265, rain=.22)     # top: m, above it no sea fog; low: more of it in basins (theory, the coarse stations can't show it)
THUNDER = dict(start=-1.671, lift=.186, rain=.673, sea=.878, hills=-1.286, storm=.21, warm=.883, flow=-.5, damp=-.934)
DUST = dict(plants=.71, wet=.65, g0=1.5, g1=.65, heat=.65, from_=7.0, low=2.26, near=.3, far=3.04)                    # from_: m/s, the wind that lifts dust; plants: rain over thirst of the year at which they hold the ground
SNOW = dict(g0=5.5, g1=2.5, from_=13.4, warm=-6.3, fall=.3, lying=14.2, most=1., wood=.19, steep=2.3, hills=.13)
MONSOON = dict(turn=80., wind=1.2, more=2., share=.55, warm=12., wide=700.)


def rise(a, lo=0., wide=1.): return 1 / (1 + np.exp(-np.clip((a - lo) / wide, -30, 30)))
def both(*p):
    q = 1.
    for x in p: q = q * (1 - x)
    return 1 - q


def lifted(s):
    """C: how much warmer than the air at 5,500 m the ground air of an afternoon would be up there"""
    x = np.linspace(-80, 20, 401); full = 1004 * (x + 273.15) + 9.81 * 5700 + 2.5e6 * .622 * vapour(x) / 500; wide = to_f(smooth(s.w.get('air'), 3000)); up = -31.0 + .99 * wide + .08 * np.maximum(wide - 15, 0) + .55 * np.maximum(-wide, 0)
    q = .622 * s.damp * vapour(s.t) / (1013 * np.exp(-s.h / 8000)); have = 1004 * (s.t + .35 * s.range + 273.15) + 9.81 * s.h + 2.5e6 * q; return np.interp(have, full, x).astype('f4') - up


def thunder(s, k=THUNDER):
    z = k['start'] + k['lift'] * np.minimum(lifted(s), 4) + k['rain'] * np.log(s.rain + .1) - k['sea'] * s.open ** 2 + k['hills'] * np.minimum(s.rough, 400) / 400 + k['storm'] * s.storm + k['warm'] * np.maximum(s.sst - 26, 0) / 2 * np.exp(-s.coast / 500)
    z += k['flow'] * np.minimum(s.flow, 8) / 3 + k['damp'] * np.maximum(s.dew - 16, 0) / 5; return rise(z) * (1 - np.exp(-s.rain / .15))


def inland(a, land):
    """Values of the sea (grid c) carried to the land beside it, on grid f"""
    sea = to_c(land) < .5
    if not sea.any(): return np.zeros((12, H, W), 'f4')
    i = distance_transform_edt(np.pad(~sea, ((0, 0), (40, 40)), mode='wrap'), return_distances=False, return_indices=True); return to_f(np.stack([np.pad(b, ((0, 0), (40, 40)), mode='wrap')[tuple(i)][:, 40:-40] for b in a]))


def fog(s, drift, k=FOG):
    """(at sea and from the sea, by night on land)"""
    sea = np.clip(k['sea'] * inland(drift, s.land), 0, .97) * np.clip(s.open, 0, 1) ** k['open'] * np.exp(-s.h / k['top']); dark = (24 - s.light) / 12
    z = k['start'] + k['cool'] * (.5 * s.range * np.sqrt(dark) - (s.t - s.dew)) / 3 - k['calm'] * s.flow / 2 + k['low'] * np.clip(s.low, -1, 1) + k['long'] * (dark - 1) + k['rain'] * np.log(s.rain + .1) / 2
    return sea, np.where(s.land, k['night'] * ndtr(z), 0)


def loose(s, k=DUST):
    """Share of days on which the ground gives dust (grid c)"""
    L = to_c(s.land); on = lambda a: to_c(np.where(s.land, a, 0)) / np.maximum(L, .05); rain = s.rain; pet = np.maximum(s.sun_ * .5 - 60, 5) * .0353 * (.4 + .02 * np.clip(s.t, 0, 30)); last = .5 * rain + .3 * np.roll(rain, 1, 0) + .2 * np.roll(rain, 2, 0)
    hi, lo = maximum_filter(s.h, (41, 41), mode=MD), minimum_filter(s.h, (41, 41), mode=MD); basin = on((hi - s.h) / np.maximum(hi - lo, 50)); V = s.w.get('wind'); V = np.hypot(V[:, 0], V[:, 1])
    bare = np.exp(-(on(rain.mean(0) / np.maximum(pet.mean(0), .3)) / k['plants']) ** 1.5) * np.exp(-on(last / np.maximum(pet, .3)) / k['wet']) * np.exp(-on(s.w.get('snow')) / 5) * L
    gust = np.sqrt(V ** 2 + (k['g0'] + k['g1'] * s.w.get('storms') + k['heat'] * np.clip(on(s.range) - 8, 0, 10) / 8) ** 2); return (bare * np.exp(-(k['from_'] / np.maximum(1.13 * gust, .5)) ** 2) * basin ** k['low'] * np.where(on(s.t) > -3, 1, .3)).astype('f4')


def blizzard(s, k=SNOW):
    hot = s.t.max(0); wood = rise(hot, 11, 2) * np.clip(s.rain.mean(0) * 365 / 400, 0, 1.5); g = np.sqrt(s.flow ** 2 + (k['g0'] + k['g1'] * s.storm) ** 2) * np.exp(-k['hills'] * np.minimum(s.rough, 300) / 200 - k['wood'] * wood)
    cold = rise(-s.t, k['warm'], 3); return np.clip(k['most'] * np.exp(-(k['from_'] / np.maximum(1.13 * g, .3)) ** k['steep']) * (1 - np.exp(-(s.rain * cold * k['fall'] + np.minimum(s.w.get('snow'), 60) / 60 * k['lying']))) * cold * 1.79, 0, 1)


def monsoon(w, k=MONSOON):
    def season(a): return (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + .5 * np.roll(a, 2, 0) + .5 * np.roll(a, -2, 0)) / 4
    d = DAYS[:, None, None]; rain = np.maximum(to_c(w.get('rain')), 0) / d; r = season(rain); hi = r.argmax(0); lo = (hi + 6) % 12; at = lambda a, i: np.take_along_axis(a, (i % 12)[None], 0)[0]
    V = [smooth(season(.5 * w.get('wind')[:, i] + .5 * w.get('wind_up')[:, 0, i]), 300) for i in (0, 1)]; u1, v1, u2, v2 = (at(V[i], j) for j in (hi, lo) for i in (0, 1)); a, b = np.hypot(u1, v1), np.hypot(u2, v2)
    turn = np.degrees(np.arccos(np.clip((u1 * u2 + v1 * v2) / np.maximum(a * b, 1e-6), -1, 1))); five = sum(at(rain * d, hi + i) for i in (-2, -1, 0, 1, 2)) / np.maximum((rain * d).sum(0), 1)
    wet = (at(r, hi) - at(r, lo) > k['more']) & (five > k['share']) & (at(w.get('air'), hi) > k['warm']); ok = wet & (turn > k['turn']) & (np.maximum(a, b) > k['wind']) & (np.minimum(a, b) > .3 * k['wind'])
    c = np.cos(np.radians(lats(CH)))[:, None]; near = smooth(to_c(w.get('land') > 0), 1200) > .12; share = smooth(ok.astype('f4'), k['wide']) / np.maximum(smooth(wet.astype('f4'), k['wide']), .05)
    return to_f((wet & near & (share > .5))[None].astype('f4'))[0] > .5


def run(w, tell=True):
    t0 = time.time(); s = Sky(w); pc = lambda a: np.clip(np.round(100 * a), 0, 100); say = lambda n: print(f'  {n}: {time.time() - t0:.0f} s', flush=True) if tell else None
    w.put('thunder', pc(thunder(s))); w.put('blizzard', pc(blizzard(s))); say('sky, thunder, snowstorms')
    gives = loose(s); drift, _, _, dust = trails(w, to_c(s.damp), gives); a, b = fog(s, drift); w.put('fog', pc(both(a, b))); w.put('dust', pc(1 - np.exp(-to_f(DUST['near'] * gives + DUST['far'] * dust)))); say('fog, dust')
    great, any_, log, born = storms(w); w.put('cyclone', pc(1 - np.exp(-to_f(great)))); w.put('monsoon', monsoon(w)); say('tropical storms, monsoon'); w.weather = dict(sky=s, sea_fog=a, night_fog=b, any_storm=any_, storms=log, born=born)
