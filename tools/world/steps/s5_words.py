"""The weather of every land in words and numbers the game can play (part of s5_weather): makes weather.json.

    python3 -m steps.s5_words NAME lat lon [real|ours]       the same sheet for one single spot, printed and written to weather_LAT_LON.json

What stands in it ("how_to_use" in the file says it again for the game):
    sorts     the 14 sorts of day, each with what the sky, the light, the clouds and the wind do and how it goes from night to night
    course    at which hours fog, thunder, dust, rain and wind come (measured)
    lands     every kind of land, its great pieces one by one, each with twelve months: heat, rain, wind, days of every sort, and the month in words;
              and one whole year, day after day, to be played as it stands
It lives 5 to 8 places per land through 5 years each (s5_days) and counts. So the words are never nicer than the numbers."""
import json, os, sys
import numpy as np
from scipy.ndimage import label, maximum_filter, distance_transform_edt
from world import *
from .s5_days import Days, COURSE, MONTH, hours
from .s5_sky import Sky

MONTHS = ('January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'); LONG = np.array([31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
WAYS = ('north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west')
SORTS = {                                                                                                            # from the rarest to the plainest; the first that fits is the day's name
    'great storm': ('A great tropical storm passes.', 'black-grey, torn clouds race by, bands of rain one after another', 'dim all day', 'rises for hours, howls, turns round when the middle has passed', 'The day before, the sky is strangely clear with long white feathers that all point to one spot. Then rain in bands, each stronger than the last. If the middle crosses the land, there is a still, bright half hour before the wind comes back from the other side.'),
    'snowstorm': ('Snow and strong wind together.', 'no sky, only white', 'flat and white, no shadows; at night a faint grey', 'strong, drives the snow along the ground and heaps it behind everything that stands', 'Sight falls below a hundred steps within minutes. Worst around noon. Afterwards the sky clears, the cold grows, and every hollow is filled.'),
    'dust storm': ('Wind lifts the dry ground.', 'yellow-brown, the sun a pale disc', 'orange, soft, without hard shadows', 'strong, hot or cold as the season, gusts', 'The morning is quiet and clear. From about ten the wind grows, at two or three in the afternoon the dust stands highest, after sunset it sinks and the stars come back.'),
    'thunderstorm': ('Thunder, lightning and a hard shower.', 'white heaps grow into towers, dark below, flat and wide on top', 'bright and hot until the cloud comes, then suddenly dark; after it gold light and clean air', 'still, then cold gusts run ahead of the rain', 'A clear or hazy morning. Heaps grow from eleven on. Between two and eight in the afternoon the storm breaks, an hour or two long. In the evening the ground steams.'),
    'snow': ('Snow falls, the wind stays weak.', 'even light grey, low', 'soft, bright from below, no shadows', 'weak', 'It begins most often before dawn and falls for hours. All sounds are dull. Towards evening it stops or thins out.'),
    'downpour': ('Very much rain in one day.', 'dark grey, low, hanging shreds of cloud', 'dim', 'gusty', 'Heavy rain for hours, short rests between. Paths turn into streams, brooks rise by evening and stay brown the day after.'),
    'showers': ('Short rain, sun between.', 'big white and grey heaps, blue between them', 'changes every few minutes, rainbows low in the morning and the late afternoon', 'fresh around each shower', 'A dry morning, showers from noon on, each ten to thirty minutes. The evening clears.'),
    'rain': ('Long quiet rain.', 'even grey from edge to edge', 'dull, colours dark and full because all is wet', 'steady', 'First high veils and a ring round the sun, hours later the grey sinks and the rain begins. It falls for six to twelve hours, at any time of the day. Behind it the wind turns and the sky breaks open.'),
    'fog': ('The ground lies in fog.', 'white, above it often blue', 'milky, then long beams between trees', 'almost none', 'The fog grows in the last hours of the night and is thickest at sunrise. Two to four hours after sunrise it lifts into low shreds, then the sun comes. In winter and by a cold sea it can stay all day.'),
    'windy': ('Dry and very windy.', 'fast clouds with sharp edges', 'light and shadow chase over the land', 'strong all day, strongest at one in the afternoon', 'The wind does not sleep at night. Grass runs in waves, trees roar, water has white heads.'),
    'drizzle': ('Fine rain that hardly wets.', 'low even grey', 'dull', 'weak', 'Drops as fine as dust for a few hours, mostly in the morning. Everything carries small beads of water.'),
    'grey': ('No rain and no sun.', 'closed grey cover', 'even, without shadows', 'weak to fresh', 'The cover hangs from morning to evening and sometimes breaks at sunset in a red line.'),
    'sun and clouds': ('Sun and white clouds.', 'blue with white heaps or veils', 'clear, shadows of clouds wander over the land', 'grows till one or two in the afternoon, sleeps at night', 'A clear morning. Small heaps rise before noon, are largest in the afternoon and melt towards evening.'),
    'clear': ('Not a cloud, or hardly one.', 'blue from edge to edge', 'hard and bright at noon, gold in the first and last hour', 'weak at night, some at noon', 'A cool or cold dawn, often with dew or frost. The warmest hour is between two and three in the afternoon. After sunset the heat leaves quickly and the stars stand sharp.')}
NAMES = list(SORTS)


def sort_days(o):
    """Number of the sort of every day, in the order of SORTS"""
    r, w, c, s = o['rain'], o['wind'], o['cloud'], o['snow'] > .5 * o['rain']; short = o['shower'] > .52; noon = 90 - np.abs(np.atleast_1d(o['lat'])[:, None] - 23.45 * np.sin(2 * np.pi * (np.arange(r.shape[-1]) % 365 - 79.5) / 365))
    shut = .8 - .2 * np.clip((38 - noon) / 20, 0, 1)                                                                 # a low sun sees the clouds from the side, so less of them is enough to hide it
    return np.select([o['storm'], o['blizzard'], o['dust'], o['thunder'], (r >= .2) & s, r >= 25, (r >= 1) & short, r >= 1, o['fog'], w >= 9, r >= .2, c > shut, c > .35], range(13), 13).astype('u1')


def way(u, v): return WAYS[int(round(np.degrees(np.arctan2(-u, -v)) / 45)) % 8]                                    # where the wind comes from
def num(x, n=0): x = round(float(x), n); return int(x) if n <= 0 else x
def runs(a):
    """Mean length of spells where a (places, days) is true"""
    a = np.pad(a, ((0, 0), (1, 1))); starts = (a[:, 1:] & ~a[:, :-1]).sum(); return float(a.sum() / max(starts, 1))


def season(lat, m, rain, temp):
    if abs(lat) >= 23.5 or np.ptp(temp) > 12: return ('winter', 'winter', 'spring', 'spring', 'spring', 'summer', 'summer', 'summer', 'autumn', 'autumn', 'autumn', 'winter')[m if lat >= 0 else (m + 6) % 12]
    if rain.max() < 2.5 * max(rain.min(), 5): return 'rain all the year' if rain.min() > 60 else 'dry all the year'
    return 'rainy season' if rain[m] > rain.mean() else ('hot dry season' if temp[m] > temp.mean() + .8 else 'dry season')


def words(x, year, above=0):
    """A month in three to five short sentences, out of its numbers"""
    hi, lo, d = x['day'], x['night'], x['days']; share = lambda *n: sum(d.get(k, 0) for k in n); a = 'Burning hot' if hi >= 40 else 'Hot' if hi >= 31 else 'Very warm' if hi >= 26 else 'Warm' if hi >= 20 else 'Mild' if hi >= 13 else 'Cool' if hi >= 6 else 'Cold' if hi >= -1 else 'Frost all day' if hi >= -12 else 'Bitter frost'
    b = 'hot nights' if lo >= 24 else 'warm nights' if lo >= 18 else 'mild nights' if lo >= 11 else 'cool nights' if lo >= 5 else 'cold nights, some with frost' if lo >= 0 else 'frost at night' if lo >= -10 else 'hard frost at night'; out = [f'{a} ({num(hi)} C by day), {b} ({num(lo)} C).' if hi >= -1 else f'{a} ({num(hi)} C by day, {num(lo)} C at night).']
    sky = [(share('clear'), 'clear sky'), (share('sun and clouds'), 'sun and white clouds'), (share('grey', 'drizzle'), 'closed grey sky'), (share('fog'), 'fog'), (share('rain', 'downpour', 'great storm'), 'long rain'), (share('showers', 'thunderstorm'), 'showers and sun in turn'), (share('snow', 'snowstorm'), 'snow'), (share('windy'), 'dry wind'), (share('dust storm'), 'dust')]; sky.sort(reverse=True); out.append(f'Most days: {sky[0][1]}' + (f', then {sky[1][1]}.' if sky[1][0] >= 4 else '.'))
    r, n = x['rain'], x['rainy_days'] + x['snowy_days']
    if n < 1: out.append('It does not rain.' if r < 3 else 'Rain is a rare event.')
    elif x['snowy_days'] > x['rainy_days']: out.append(f'Snow on {num(x["snowy_days"])} days' + (', light' if r / n < 3 else ', often deep' if r / n > 7 else '') + (f', rain on {num(x["rainy_days"])}.' if x['rainy_days'] >= 1.5 else '.'))
    else: out.append((f'Rain on {num(n)} days' if n >= 1.5 else 'Rain on one or two days') + (', short and heavy, mostly after noon' if x['short'] > .6 else ', long and soft' if x['short'] < .4 else ', some long, some short') + (', wet for days on end.' if x['wet_spell'] > 3 else '.') + (f' Snow on {num(x["snowy_days"])} more.' if x['snowy_days'] >= 1.5 else '') + (f' Dry for about {num(x["dry_spell"])} days between.' if x['dry_spell'] > 6 and n >= 1 else ''))
    w = x['wind']; out.append(('Still air' if w < 2 else 'Light wind' if w < 3.5 else 'Fresh wind' if w < 5.5 else 'Strong wind' if w < 8 else 'Storm-strong wind') + (f', mostly from the {x["wind_from"]}.' if x['steady'] > .3 else ' from every side.'))
    for k, least, text in (('fog_days', 3, 'Fog on {} mornings.'), ('thunder_days', 3, 'Thunder on {} days.'), ('dust_days', 1, 'Dust storms on {} days.'), ('snowstorm_days', 1, 'Snowstorms on {} days.')):
        if x[k] >= least: out.append(text.format(num(x[k])).replace('on 1 days', 'on one day'))
    if x['slopes_in_cloud'] >= 10: out.append(f'Clouds drift over the open slopes on {num(x["slopes_in_cloud"])} days.')
    elif x['tops_in_cloud'] >= 5 and above > 250: out.append(f'The highest tops stand in the clouds on {num(x["tops_in_cloud"])} days.')
    if x['great_storm'] >= 3: out.append(f'In {num(x["great_storm"])} of 100 years a great tropical storm comes this month.')
    if x['monsoon']: out.append('The monsoon blows from the sea and brings the rain.')
    return ' '.join(out)


def air(x, height):
    """Colour of a clear sky and how far one sees: rule of thumb from damp and dust (hygroscopic haze, Koschmieder), not measured"""
    far = 130 * max(1 - x['damp'] / 100, .08) ** .55 * np.exp(-.045 * x['dust_days']) * (1.25 if x['day'] < 5 else 1) * (1.3 if height > 1800 else 1)
    blue = 'yellowish and pale' if x['dust_days'] > 4 else 'very dark blue' if height > 2500 else 'pale and milky blue' if x['dew'] > 19 else 'soft blue' if x['damp'] > 72 else 'deep blue' if x['dew'] < 6 else 'bright blue'; return blue, num(np.clip(far, 12, 200))


def clouds(w, x, r, c, m):
    """What the clouds of a usual day look like and where they come from"""
    near = (w.get('land')[max(r - 6, 0):r + 7, np.arange(c - 8, c + 9) % W] == 0).any(); U = w.get('wind_up')[m, :, :, r // 4, c // 4].mean(0); st = w.get('storms')[m, r // 4, c // 4]; kind = 'low grey sheets from the sea that thin out at noon' if x['cloud'] > 55 and x['rainy_days'] + x['snowy_days'] < 5 and x['damp'] > 74 and near else 'heaps that grow into towers in the afternoon' if x['thunder_days'] > 4 else 'small white heaps in rows, all of one height' if st < 3 and x['day'] > 20 and x['rainy_days'] > 2 else 'few thin veils' if x['cloud'] < 35 else 'feathers and veils high up, then grey sheets, then heaps behind the rain' if st > 4.5 else 'white heaps by day, clear nights'
    return kind, way(*U)


def stand(w, lat, lon):
    """For every place: the low ground around (m, 100 km to every side) and the highest top near it (30 km)"""
    h = np.maximum(w.get('height'), 0); top = np.maximum(w.get('peaks'), h) if w.has('peaks') else h; land = w.get('land') > 0; out = []
    for a, b in zip(lat, lon):
        i, j = min(int((90 - a) / 180 * H), H - 1), int((b + 180) / 360 * W) % W; y = lambda n: np.clip(np.arange(i - n, i + n + 1), 0, H - 1)[:, None]; x = lambda n: np.arange(j - n, j + n + 1) % W; q = h[y(5), x(5)][land[y(5), x(5)]]
        out.append((min(float(np.percentile(q, 15)), float(h[i, j])) if len(q) else 0., float(top[y(1), x(1)].max()), float(h[i, j])))
    return np.array(out).T


def in_cloud(o, here, low, level):
    """Days on which the clouds touch ground that stands `level` m high, at least in the night or the morning. Clouds begin 125 m above the LOW ground for every C between its heat and its dew point, and lie deeper by night.
    Nothing here is fitted: it gives 315 days for Mount Washington (counted: 321 and 326) and 313 for the Fichtelberg (287), and a dry desert mountain gets 32"""
    up = (here - low)[:, None]; gap = .7 * o['low'] + .3 * o['mean'] + .006 * up - o['dew'] - .0018 * up; return (low[:, None] + 125 * np.maximum(gap, .4) < level[:, None]) & (o['cloud'] > .3) & (level - low > 150)[:, None]


def sheet(w, D, lat, lon, name, years=5, seed=1, keep=0, cells=None):
    """Twelve months of one land, counted in the places lat, lon (arrays); rain, fog, thunder, dust, snowstorms and great storms are the mean of all its cells (rows, columns)"""
    o = D.at(lat, lon, years); q = sort_days(o); P = len(q); m = np.tile(MONTH, years); r = np.clip(((90 - lat) / 180 * H).astype(int), 0, H - 1); c = ((lon + 180) / 360 * W).astype(int) % W; R_, C_ = (r, c) if cells is None else cells; at = lambda n: np.asarray(w.get(n)[:, R_, C_], 'f4').mean(1); z = float(np.median(np.maximum(w.get('height')[r, c], 0))); wet = o['rain'] >= 1; V = w.get('wind')[:, :, r // 4, c // 4].mean(2); rain, temp = at('rain'), at('temp'); mons = float(w.get('monsoon')[r, c].mean()) > .5 if w.has('monsoon') else False; out = []; cyc = at('cyclone'); mid = float(np.median(lat)); fogs, thu, du, bl = (at(n) for n in ('fog', 'thunder', 'dust', 'blizzard')); low, top, here = stand(w, lat, lon); slope, tops = in_cloud(o, here, low, here), in_cloud(o, here, low, top); high = num(np.median(top), -1)
    for k in range(12):
        i = m == k; g = lambda n: o[n][:, i]; snow = (g('snow') > .5 * g('rain')) & wet[:, i]; L = LONG[k]; u, v = V[k]; ang = np.radians(g('wind_from')); best = np.bincount((np.round(np.degrees(np.arctan2(np.sin(ang), np.cos(ang))) / 45).astype(int) % 8).ravel(), minlength=8)
        x = dict(month=MONTHS[k], season=season(mid, k, rain, temp), day=num(g('high').mean(), 1), night=num(g('low').mean(), 1), hottest=num(np.percentile(g('high'), 98)), coldest=num(np.percentile(g('low'), 2)), day_to_day=num(np.std(g('mean') - g('mean').mean(1, keepdims=True)), 1), rain=num(rain[k]), rainy_days=num((wet[:, i] & ~snow).mean() * L, 1), snowy_days=num(snow.mean() * L, 1), short=num((g('shower') * wet[:, i]).sum() / max(wet[:, i].sum(), 1), 2), wet_spell=num(runs(wet[:, i]), 1), dry_spell=num(min(runs(~wet[:, i]), 30), 1),
                 cloud=num(100 * g('cloud').mean()), damp=num(100 * D.sky.damp[k, r, c].mean()), dew=num(g('dew').mean()), cloud_base=num(125 * np.median(np.maximum(.95 * g('high') + .05 * g('low') - g('dew'), .4)), -1), wind=num(g('wind').mean(), 1), wind_from=WAYS[int(best.argmax())], steady=num(float(np.hypot(u, v)) / max(float(g('wind').mean()), .5), 2), sunrise=num(12 - g('light').mean() / 2, 1), sunset=num(12 + g('light').mean() / 2, 1),
                 fog_days=num(fogs[k] * L / 100, 1), slopes_in_cloud=num(slope[:, i].mean() * L), tops_in_cloud=num(tops[:, i].mean() * L), thunder_days=num(thu[k] * L / 100, 1), dust_days=num(du[k] * L / 100, 1), snowstorm_days=num(bl[k] * L / 100, 1), great_storm=num(cyc[k], 1), frost_nights=num((g('low') < 0).mean() * L), dew_mornings=num(((g('low') - g('dew') < 1.2) & (g('low') > 0) & (g('wind') < 4) & ~wet[:, i]).mean() * L), monsoon=bool(mons and season(mid, k, rain, temp) in ('rainy season', 'summer') and rain[k] > rain.mean()))
        n = np.bincount(q[:, i].ravel(), minlength=len(NAMES)) / i.sum() / P * L; x['days'] = {NAMES[j]: num(n[j], 1) for j in np.argsort(-n) if n[j] >= .05}; x['sky'], x['far_view_km'] = air(x, z); x['clouds'], x['clouds_from'] = clouds(w, x, int(np.median(r)), int(np.median(c)) if np.ptp(c) < W / 2 else int(c[0]), k); x['words'] = words(x, rain.sum(), high - z); out.append(x)
    # the year that is most like the mean of all, to be played day by day
    y = usual_year(o, years, keep); s = slice(y * 365, y * 365 + 365); f = lambda n, d=0: [num(v_, d) for v_ in o[n][keep, s]]
    return dict(name=name, at=[num(lat[keep], 2), num(lon[keep], 2)], height=num(z), tops=high, months=out, one_year={k_: ' '.join(map(str, v_)) for k_, v_ in dict(sort=q[keep, s].tolist(), high=f('high'), low=f('low'), rain=f('rain', 1), cloud=[num(100 * v_) for v_ in o['cloud'][keep, s]], wind=f('wind', 1), wind_from=f('wind_from')).items()})


HOW = ('Made by steps/s5_words.py from single days (steps/s5_days.py), which keep the means of every month. Lengths and heights are the Earth\'s, hours are by the sun (12 = highest). '
       'To play a land: take one_year of its piece, day after day (365 numbers in a row, split them at the spaces). sort[d] is a number in sort_names, its look and course stand in sorts. Or throw your own: months[m].days says how many days of each sort a month has; let a sort last wet_spell or dry_spell days. '
       'Heat of an hour: lowest at sunrise (night), highest at 14:30 (day), a half wave of the sine between them, after sunset falling fast first, then slowly. '
       'course: eight numbers for 0-3, 3-6, ... 21-24 hours; 1 is the mean of the day, 2 twice as often or as strong. Fog inland is gone two to four hours after sunrise, thunder comes between 13 and 20, dust between 10 and 18. '
       'day, night, hottest, coldest, dew in C; rain in mm a month (snow as water); wind in m/s at 10 m; cloud and damp in %; cloud_base: m above the ground where the clouds begin in the afternoon, mountains that stand higher are in fog; fog_days: in valleys and plains, where people live; slopes_in_cloud: days on which the clouds touch the open slopes at the height of this land, if only by night or in the morning; tops_in_cloud: the same for the highest tops near it (tops, m above the sea); great_storm in % of years; short: 0 long quiet rain, 1 short showers; steady: 1 the wind always comes from wind_from, 0 from every side. sky and far_view_km are a rule of thumb, all else is counted.')


def lands(w, most=3, least=.10):
    """[(number, name, rows, columns, km2)]: the great pieces of every kind of land"""
    if w.has('kind'):
        from .s8_kinds import KINDS
        a = w.get('kind'); names = {k: v[0] for k, v in KINDS.items()}
    elif w.has('biome'): a = w.get('biome'); names = BIOMES
    else: a = np.where(w.get('land') > 0, 1, 0).astype('u1'); names = {1: 'land'}
    A = np.broadcast_to(w.area()[:, None] if np.ndim(w.area()) == 1 else w.area(), (H, W)); out = []
    for n in names:
        M = a == n
        if M.sum() < 4: continue
        wide = maximum_filter(M, (17, 17), mode=('nearest', 'wrap')); lab, k = label(wide); left, right = lab[:, 0], lab[:, -1]                                # pieces up to 300 km apart belong together, but not across the equator: there the seasons turn round
        for x, y in zip(left, right):
            if x and y and x != y: lab[lab == y] = x
        lab = np.where(M, 2 * lab - (np.arange(H)[:, None] < H // 2), 0); size = np.bincount(lab.ravel(), weights=A.ravel()); size[0] = 0; total = size.sum()
        for p in np.argsort(-size)[:most]:
            if size[p] >= least * total and size[p] > 0: r, c = np.nonzero(lab == p); out.append((n, names[n], r, c, float(size[p])))
    return out


def tell(w, seed=1, years=5, places=6):
    """weather.json, after the kinds of land are known"""
    D = Days(w, seed, sky=(getattr(w, 'weather', None) or {}).get('sky')); rng = np.random.default_rng(seed); out = []; La, Lo = lats(H), lons(W)
    for n, name, r, c, size in lands(w):
        M = np.zeros((H, W), bool); M[r, c] = True; deep = distance_transform_edt(M)[r, c]; p = np.cos(np.radians(La[r])) * np.minimum(deep, 3); i = rng.choice(len(r), min(places, len(r)), replace=False, p=p / p.sum()); i = i[np.argsort(-deep[i])]
        x = sheet(w, D, La[r[i]], Lo[c[i]], name, years, seed, 0, (r, c)); m = np.median(La[r]); x = dict(kind=int(n), **x); x.update(size_km2=num(size, -3), half='north' if m > 0 else 'south'); out.append(x)
    w.tell('weather', dict(how_to_use=HOW, sort_names=NAMES, sorts={k: dict(zip(('is', 'sky', 'light', 'wind', 'goes'), v)) for k, v in SORTS.items()}, course={k: list(v) for k, v in COURSE.items()}, lands=out)); return out


def usual_year(o, years, k=0):
    """Which of these years is most like the mean of all: every month and the whole year, in heat and rain"""
    a = np.array([[[o[n][k][y * 365:y * 365 + 365][MONTH == m].mean() for m in range(12)] for y in range(years)] for n in ('mean', 'rain')]); a -= a.mean(1, keepdims=True); far = lambda b: np.abs(b) / np.maximum(b.std(1, keepdims=True), 1e-3)
    return int((far(a).mean(2) + far(a.mean(2))).sum(0).argmin())


SPOT = ('One spot and its weather. months: the twelve months in numbers and words (see weather.json for what each name means). year: one ordinary year, chosen from {} as the one most like their mean. year.days: 365 numbers each, from 1 January on, split them at the spaces. '
        'year.hours: 24 x 365 numbers each, hour h of day d is number 24 * d + h, by the sun (12 is its highest). sort is a number in sort_names. high, low, mean, dew, temp in C; rain and snow in mm of water (1 mm of snow lies about 1 cm deep); cloud, fog, thunder and dust in % (fog 100: one sees less than 200 m); wind and gust in m/s at 10 m over open ground; wind_from in degrees, 0 north, 90 east; base: m above this ground where the clouds begin, whatever mountain stands higher is in fog while cloud is above 30.')


def spot(w, lat, lon, seed=1, years=20, name='this spot'):
    """All of one spot: the sheet, and one ordinary year by the day and by the hour"""
    D = Days(w, seed, sky=(getattr(w, 'weather', None) or {}).get('sky')); x = sheet(w, D, np.array([lat]), np.array([lon]), name, years, seed); o = D.at(lat, lon, years); y = usual_year(o, years); i = slice(y * 365, y * 365 + 365)
    q = sort_days(o)[0, i]; o = {k: v[0, i] if np.ndim(v) == 2 else v[0] for k, v in o.items()}; h = [hours(o, d) for d in range(365)]; line = lambda a, d=0: ' '.join(str(num(v, d)) for v in np.ravel(a)); x.pop('one_year')
    day = dict(sort=line(q), **{k: line(o[k], 1) for k in ('high', 'low', 'mean', 'dew', 'rain', 'snow', 'wind', 'gust')}, cloud=line(100 * o['cloud']), wind_from=line(o['wind_from']), **{k: line(o[k] * 1) for k in ('thunder', 'fog', 'dust', 'blizzard', 'storm')}, sunrise=line(12 - o['light'] / 2, 1), sunset=line(12 + o['light'] / 2, 1))
    hour = {k: line([a[k] for a in h], 1) for k in ('temp', 'dew', 'wind', 'rain', 'snow')}; hour['base'] = line([np.round(a['base'], -1) for a in h]); hour.update({k: line([100 * a[k] for a in h]) for k in ('cloud', 'fog', 'thunder', 'dust') if k != 'dust' or o['dust'].any()})
    return dict(how_to_use=SPOT.format(years), sort_names=NAMES, sorts={k: dict(zip(('is', 'sky', 'light', 'wind', 'goes'), v)) for k, v in SORTS.items()}, **x, year=dict(days=day, hours=hour)), o


if __name__ == '__main__':
    w = World(sys.argv[1], use=sys.argv[4] if len(sys.argv) > 4 else 'real' if sys.argv[1] == 'earth' else 'ours'); a, b = float(sys.argv[2]), float(sys.argv[3]); x, _ = spot(w, a, b)
    for m in x['months']: print(f"{m['month']:9} ({m['season']}) {m['words']}")
    json.dump(x, open(f'weather_{a:g}_{b:g}.json', 'w'))
