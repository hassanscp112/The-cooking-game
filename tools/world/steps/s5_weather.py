"""Give every land its weather. Makes fog, thunder, dust, blizzard, cyclone, monsoon, and (tell, after the lands are known) weather.json: for every kind of land and month the sky, and how a day goes.

The way, in ten lines (the laws stand in the files beside this one):
1. A month's mean says nothing about a day. So first: how damp the air is, how far night and day lie apart, how often it rains, how windy it can get (s5_sky).
2. Fog has two reasons. At sea: where the air of the wide land around is warmer than the water, a lid lies on the cold damp layer and it fills up; trails laid back along the wind show where the air comes from (s5_trails). On land: a calm clear night cools damp ground air below its dew point.
3. Thunder: ground air, lifted to 5,500 m, is warmer than what lies there. That needs heat, damp, rain, and land under it rather than sea; warm high land is the best place for it.
4. Dust: bare loose ground (dry this year and this month, no snow; mud of old rivers and lakes far more than rock), low basins more than mountains, and wind beyond a threshold; then it flies with the wind for a day and rain washes it out.
5. Snowstorm: snow falling or lying loose, frost, and wind; forests and hills break the wind.
6. Great tropical storms are born, travel and die one by one, 600 years of them (s5_storms).
7. Monsoon: the wind turns round between the dry and the wet half of the year, and brings the rain with it, in the summer (Wang and Ding 2008: 2 mm a day more than in winter, 55 % of the year's rain in five months); and the land behind, where the same rain falls.
8. Single days hang together: weather comes in spells and moves across the map with the wind (s5_days).
9. All numbers were found on the Americas (or come from books): about 1,100 weather stations there, 2,400 elsewhere are the test (s5_proof). No place is named anywhere.
Sources: stations GSOD and ISD (NOAA), storm tracks TC PRIMED (NOAA), clouds ERA5; Romps 2014 (thunder), Ginoux 2001 (dust from basins), Tippett 2011 (births of storms), Dorman 2020 (sea fog), Richardson 1981 and Wilks 1998 (days from months)."""
import time
import numpy as np
from scipy.ndimage import binary_dilation, gaussian_filter, maximum_filter, minimum_filter, distance_transform_edt
from scipy.special import ndtr
from world import *
from .s5_sky import Sky, smooth, sunlight, vapour, MD, DAYS
from .s5_trails import trails, TRAIL
from .s5_storms import storms
from .s5_words import tell
from .s5_days import days, hours

FOG = dict(sea=.62, times=.635, open=.86, top=500., reach=45., night=.6, start=-.85, cool=.21, cloud=1.44, flow=-.34, hot=-.49, snow=-.38, cold=-.27, swing=.14, stands=.15)     # top: m, above it no sea fog; reach: km, how far it drifts inland; night: most nights that can end in fog; stands: what stands above its surroundings stands in the clouds
THUNDER = dict(start=-4.73, lift=.10, rain=.58, sun=1.66, sea=.49, lake=.37, storm=.41, warm=.52, high=.28, flow=-.55, damp=-.15)   # lake: sea warmer than the wide land around, as the Mediterranean in autumn; high: warm land high up
DUST = dict(plants=.35, wet=.40, g0=2.4, g1=.71, from_=5.26, low=1., sand=.33, hard=.27, far=3.1)                         # from_: m/s, the wind that lifts dust; plants: rain over thirst of the year at which they hold the ground. Book number (UNEP: under .2 desert, over .5 grass), not fitted: most dust of the Americas comes from ploughed fields, and a new world has none; sand, hard: dust from sandstone and from hard rock against loose ground
SNOW = dict(freeze=-1.86, wind=3.18, storm=1.07, hills=.153, wood=.218, from_=14.1, steep=1.92, fall=1.62, lying=.72, cold=.233)   # freeze: C of the day under which snow flies; from_: m/s, the wind that drives it; lying: mm of water, so little snow is enough
MONSOON = dict(turn=80., wind=1.2, more=2., share=.55, warm=12., wide=700., inland=9)                                                    # inland: cells of 78 km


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
    wide = to_f(smooth(s.w.get('air'), 3000)); near = np.exp(-s.coast / 100)
    z = k['start'] + k['lift'] * np.minimum(lifted(s), 4) + k['rain'] * np.log(s.rain + .1) + k['sun'] * s.sun_ / 300 * (1 - .75 * np.minimum(s.w.get('snow'), 20) / 20) - k['sea'] * s.open ** 2 + k['lake'] * np.clip(s.sst - wide, -5, 12) / 5 * near + k['storm'] * s.storm + k['warm'] * np.maximum(s.sst - 26, 0) / 2 * np.exp(-s.coast / 500)
    z += k['high'] * s.h / 1000 * np.clip(s.t - 10, 0, 10) / 10 + k['flow'] * np.minimum(s.flow, 8) / 3 + k['damp'] * np.maximum(s.dew - 16, 0) / 5; return rise(z) * (1 - np.exp(-s.rain / .15))


def inland(a, land):
    """Values of the sea (grid c) carried to the land beside it, on grid f"""
    sea = to_c(land) < .5
    if not sea.any(): return np.zeros((12, H, W), 'f4')
    i = distance_transform_edt(np.pad(~sea, ((0, 0), (40, 40)), mode='wrap'), return_distances=False, return_indices=True); return to_f(np.stack([np.pad(b, ((0, 0), (40, 40)), mode='wrap')[tuple(i)][:, 40:-40] for b in a]))


def fog(s, drift, k=FOG):
    """(at sea and from the sea, by night on land)"""
    sea = k['sea'] * (1 - (1 - np.clip(inland(drift, s.land), 0, .995)) ** k['times']) * np.maximum(np.clip(s.open, 0, 1) ** k['open'], .7 * np.exp(-s.coast / k['reach'])) * np.exp(-s.h / k['top']); dark = (24 - s.light) / 12
    z = k['start'] + k['cool'] * (.5 * s.range * np.sqrt(dark) - (s.t - s.dew)) / 3 + k['cloud'] * (s.cloud - .6) + k['flow'] * s.flow / 2 + k['hot'] * np.maximum(s.t - 18, 0) / 10 + k['snow'] * np.minimum(s.w.get('snow'), 40) / 40 + k['cold'] * np.maximum(-s.t, 0) / 10 + k['swing'] * (s.swing - 3.5) / 2 - k['stands'] * np.clip(s.low, -1, 1)
    return sea, np.where(s.land, k['night'] * ndtr(z), 0)


def loose(s, k=DUST):
    """Share of days on which the ground gives dust (grid c)"""
    w = s.w; L = to_c(s.land); on = lambda a: to_c(np.where(s.land, a, 0)) / np.maximum(L, .05); rain = s.rain; pet = np.maximum(s.sun_ * .5 - 60, 5) * .0353 * (.4 + .02 * np.clip(s.t, 0, 30)); last = .5 * rain + .3 * np.roll(rain, 1, 0) + .2 * np.roll(rain, 2, 0)
    hi, lo = maximum_filter(s.h, (41, 41), mode=MD), minimum_filter(s.h, (41, 41), mode=MD); basin = on((hi - s.h) / np.maximum(hi - lo, 50)); V = np.hypot(w.get('wind')[:, 0], w.get('wind')[:, 1])
    rock = w.get('rock') if w.has('rock') else np.zeros((H, W), 'u1'); soft = on(np.where((rock == 8) | (rock == 9), 1, np.where(rock == 3, k['sand'], np.where(rock == 0, .5, k['hard']))))
    bare = np.exp(-(on(rain.mean(0) / np.maximum(pet.mean(0), .3)) / k['plants']) ** 1.5) * np.exp(-on(last / np.maximum(pet, .3)) / k['wet']) * np.exp(-on(w.get('snow')) / 5) * L
    gust = np.hypot(V, k['g0'] + k['g1'] * w.get('storms')); return (bare * soft * np.exp(-(k['from_'] / np.maximum(1.13 * gust, .5)) ** 2) * basin ** k['low'] * np.where(on(s.t) > -3, 1, .3)).astype('f4')


def blizzard(s, k=SNOW):
    wood = rise(s.t.max(0), 11, 2) * np.clip(s.rain.mean(0) * 365 / 400, 0, 1.5); g = (s.speed + k['storm'] * s.storm + k['wind']) * np.exp(-k['hills'] * np.minimum(s.rough, 300) / 200 - k['wood'] * wood); days = ndtr((k['freeze'] - s.t) / np.maximum(s.swing, 1))
    return np.clip(np.exp(-(k['from_'] / np.maximum(1.13 * g, .3)) ** k['steep']) * (1 - np.exp(-(s.rain * days * k['fall'] + np.minimum(s.w.get('snow'), 60) / k['lying']))) * days ** k['cold'], 0, 1)


def monsoon(w, k=MONSOON):
    def season(a): return (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + .5 * np.roll(a, 2, 0) + .5 * np.roll(a, -2, 0)) / 4
    d = DAYS[:, None, None]; rain = np.maximum(to_c(w.get('rain')), 0) / d; r = season(rain); hi = r.argmax(0); lo = (hi + 6) % 12; at = lambda a, i: np.take_along_axis(a, (i % 12)[None], 0)[0]
    sun = np.repeat(sunlight(lats(CH))[0][:, :, None], CW, 2)                                                      # rain in winter is no monsoon, but the work of storms
    V = [smooth(season(.5 * w.get('wind')[:, i] + .5 * w.get('wind_up')[:, 0, i]), 300) for i in (0, 1)]; u1, v1, u2, v2 = (at(V[i], j) for j in (hi, lo) for i in (0, 1)); a, b = np.hypot(u1, v1), np.hypot(u2, v2)
    turn = np.degrees(np.arccos(np.clip((u1 * u2 + v1 * v2) / np.maximum(a * b, 1e-6), -1, 1))); five = sum(at(rain * d, hi + i) for i in (-2, -1, 0, 1, 2)) / np.maximum((rain * d).sum(0), 1)
    wet = (at(r, hi) - at(r, lo) > k['more']) & (five > k['share']) & (at(w.get('air'), hi) > k['warm']) & (at(sun, hi) > at(sun, lo)); ok = wet & (turn > k['turn']) & (np.maximum(a, b) > k['wind']) & (np.minimum(a, b) > .3 * k['wind'])
    c = np.cos(np.radians(lats(CH)))[:, None]; near = smooth(to_c(w.get('land') > 0), 1200) > .12; share = smooth(ok.astype('f4'), k['wide']) / np.maximum(smooth(wet.astype('f4'), k['wide']), .05)
    p = k['inland']; pad = lambda x: np.pad(x, ((0, 0), (p, p)), mode='wrap'); far = pad(wet & near & (share > .5)); can = pad(wet & near)                 # behind the coast the same wind brings the same rain, though it need not turn there
    for i in range(p): far |= binary_dilation(far, np.ones((3, 3)) if i % 2 else None) & can
    far = smooth(far[:, p:-p].astype('f4'), 200) > .5
    return to_f(far[None].astype('f4'))[0] > .5


def run(w, talk=True):
    t0 = time.time(); s = Sky(w); pc = lambda a: np.clip(np.round(100 * a), 0, 100); say = lambda n: print(f'  {n}: {time.time() - t0:.0f} s', flush=True) if talk else None
    w.put('thunder', pc(thunder(s))); w.put('blizzard', pc(blizzard(s))); say('sky, thunder, snowstorms')
    gives = loose(s); drift, _, _, dust = trails(w, to_c(s.damp), gives); a, b = fog(s, drift); w.put('fog', pc(both(a, b))); w.put('dust', pc(1 - np.exp(-to_f(DUST['far'] * dust)))); say('fog, dust')
    great, any_, log, born = storms(w); w.put('cyclone', pc(1 - np.exp(-to_f(great)))); w.put('monsoon', monsoon(w)); say('tropical storms, monsoon'); w.weather = dict(sky=s, sea_fog=a, night_fog=b, any_storm=any_, storms=log, born=born)
