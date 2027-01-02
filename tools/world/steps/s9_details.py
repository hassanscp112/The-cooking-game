"""Step 9: the small details, as rules. What is true at one spot at one hour: moss on the damp side, mist in the hollow, mushrooms after rain, paths that lead to water, the line the deer draw on the trees.

    from steps.s9_details import place, year, true_here, hour
    P = place(w, lat, lon)                          # what the big map knows about this place
    D = year(P, seed=1)                             # a year of days (the weather step's if it is there, else a stand-in)
    for r, strength, numbers in true_here(P, D, day=258, at=6.5, ground=dict(hollow=4., water=30.)): ...     # strongest first
    python3 run.py NAME 9                           # details.json: every rule, every law and the calendar of every land, for the game and for other programs
    steps/s9_small_details.gd                       # reads details.json inside the game (Godot 4.8): the same numbers, 9,900 of 9,900 values alike; a day takes .2 ms, all rules at one spot 1 ms

How it works. s9_laws: what nature counts from day to day and hour to hour, as sentences of arithmetic. s9_book: the rules; each has the conditions, how one sees it, why, and its source. A rule is as strong (0 to 1) as all its conditions multiplied; each condition is a line through a few points. s9_ground: puts the lasting ones on a piece of fine ground. s9_days: stand-in weather. s9_proof: tunes on sightings in the Americas, proves on the rest of the Earth.
Nothing here knows a name or a number of a single place, and no rule knows how many lands there are: a new land gets its details from its climate, rock and life.
What details.json holds: about, functions, quantities (with units), each_day, each_hour, rules, cast, lands (each land of this world: a typical spot, its numbers, its calendar: which rule comes true in which month and at which hour), coasts (what the shore of a land has on top)."""
import importlib.util, math, os
import numpy as np
from world import *
from steps.s9_laws import *
from steps.s9_laws import _F
from steps.s9_book import RULES, CAST
from steps.s9_days import made_up, from_step, smooth
from steps.s8_climate import feel

# ---- knobs ----
YEARS = 5             # so many made-up years stand behind the calendar of a land
SEEN = .5             # from this strength on a rule counts as true
FIRE = {1: 2000, 2: 12, 3: 15, 4: 400, 5: 90, 6: 130, 7: 4, 8: 12, 9: 12, 10: 250, 11: 800, 12: 45, 13: 600, 14: 2000, 15: 9999}       # years between two fires on one spot, order of size (JRC fire atlas, USDA fire regimes)
BARE = (4, 3, 6)      # biomes whose leafy trees are bare in winter (if the winter is below 6 C)

PLACE = {'lat': ('degrees', 'latitude, south below 0'), 'polar': ('degrees', 'the same without its sign'), 'up': ('m', 'height above the sea'), 'mean': ('C', 'mean of the year'), 'cold': ('C', 'coldest month'), 'hot': ('C', 'warmest month'), 'swing': ('K', 'between the two'), 'rain_year': ('mm', 'rain and snow in a year'),
         'moist': ('share', 'rain against the thirst of the air'), 'dry_months': ('months', 'with less rain (mm) than twice the heat (C)'), 'snow_year': ('mm', 'falls as snow in a year, as water'), 'snow_most': ('cm', 'deepest snow of a usual year'), 'sea_km': ('km', 'to the sea'), 'wind_year': ('m/s', 'mean wind at 10 m'), 'wind_main': ('degrees', 'where the strongest wind of the year comes from'),
         'tide': ('m', 'between low and high water'), 'fires': ('years', 'between two fires'), 'rough': ('m', 'height differences within 50 km'), 'icy': ('m', 'ice in the last ice age'), 'cold_day': ('day', 'coldest day of the year'), 'bare': ('0 or 1', 'leafy trees are bare in winter'), 'mast': ('0 to 1', 'how rich this year is in acorns and nuts; worked out with a year of days'),
         'basalt': ('0 or 1', 'rock of old lava'), 'limestone': ('0 or 1', 'rock that water makes holes in'), 'young_lava': ('0 or 1', 'black rock, younger than its plants'), 'rock_soft': ('0 or 1', 'sandstone, limestone, ash'), 'sea_or_dry': ('0 to 1', 'salt gets into the rock'), 'hot_water': ('0 or 1', 'hot springs'), 'soil_floods': ('0 to 1', 'share of the year under water'), 'fertile_spot': ('0 to 1', 'richer ground than around; .6 where animals or people rest'), 'reach': ('m', 'height or depth that belongs to the animal of the rule, out of cast')}
MORE_DAY = [('rain60', 'mm', 'rain fading with 60 days', 'rain60*exp(-dt/60)+rain0')]
AFTER = [('rain_tomorrow', '0 or 1', 'it rains tomorrow'), ('dry_tomorrow', '0 or 1', 'it stays dry tomorrow')]
MORE_HOUR = [('skin_gap', 'K', 'ground hotter than the air', 'skin-temp'), ('hole_gap', 'K', 'air against the mean of the year', 'abs(temp-mean)'), ('breath_shows', 'share', 'above 0: breath turns white', '(5.05+3*wet_air/100*vapour(temp))/4/vapour((34+3*temp)/4)-1'), ('before_rain', 'h', 'until the rain of today begins', 'pick(over(rain0,.2)*over(rain_from,hour),rain_from-hour,99)'), ('leaves_any', '0 to 1', 'leaves on the trees', 'pick(bare,leaves,1)')]
EACH_DAY += MORE_DAY; EACH_HOUR += MORE_HOUR
KNOWN = {**{k: v for k, v in PLACE.items()}, **{k: v[:2] for k, v in WEATHER.items()}, **{k: v[:2] for k, v in GROUND.items()}, **{a: (b, c) for a, b, c, _ in EACH_DAY + EACH_HOUR}, **{a: (b, c) for a, b, c in AFTER}, 'hour': ('hour', "sun's clock, 12 is noon"), 'day': ('day', '0 is the first of January'), 'dt': ('days', 'of nature in one day of the game')}


# ---- what the map says about a place ----
def place(w, lat, lon, sea=None):
    """One spot of the world, by latitude and longitude. {name: value}, with by_month for the weather. sea: km to the sea if you know it better than the map, whose squares are 20 km wide; a spot on the shore needs it (below 1)."""
    row, col = min(int((90 - lat) / 180 * H), H - 1), int((lon + 180) / 360 * W) % W; return places(w, [row], [col], sea)[0]


def places(w, rows, cols, sea=None):
    rows, cols = np.asarray(rows), np.asarray(cols); T, R, z = w.get('temp')[:, rows, cols].astype('f8'), np.maximum(w.get('rain')[:, rows, cols].astype('f8'), 0), np.maximum(w.get('height')[rows, cols].astype('f8'), 0); la, lo = lats(H)[rows], lons(W)[cols]; X = feel(T, R, la, z)
    r, c = rows // (H // CH), cols // (W // CW); v = w.get('wind')[:, :, r, c].astype('f8') if w.has('wind') else np.full((12, 2, len(rows)), 1.5); st = w.get('storms')[:, r, c].astype('f8') if w.has('storms') else np.full((12, len(rows)), 3.); blow = np.hypot(v[:, 0], v[:, 1]); gust = np.sqrt(blow ** 2 + 1.5 ** 2 + .6 * st ** 2); come = np.degrees(np.arctan2(-v[:, 0], -v[:, 1])) % 360
    one = lambda n, d: w.get(n)[rows, cols] if w.has(n) else np.full(len(rows), d); bio, kind, rock, realm, tide, lake = one('biome', 4), one('kind', 0), one('rock', 0), _realm(w)[rows, cols], one('tide', 1.).astype('f8'), one('lake', 0); far, rough = _far(w)[rows, cols] if sea is None else np.full(len(rows), float(sea)), _rough(w)[rows, cols]; icy = one('icy', 0.).astype('f8'); hot_w = one('volcano', 0); like = _family(w); fog = w.get('fog')[:, rows, cols] if w.has('fog') else None; out = []
    for i in range(len(rows)):
        t = T[:, i]; s = smooth(t); cold_day = float(np.argmin(s)); snow = float((R[:, i] * np.clip((2.5 - t) / 3, 0, 1)).sum()); sun = np.maximum(t + 17.8, 0) * _top(la[i]); pet = sun / max(sun.sum(), 1e-9) * X['pet'][i]; k = int(np.argmax(blow[:, i] * gust[:, i])); b = int(bio[i])
        out.append(dict(lat=float(la[i]), lon=float(lo[i]), polar=abs(float(la[i])), up=float(z[i]), mean=float(t.mean()), cold=float(t.min()), hot=float(t.max()), swing=float(t.max() - t.min()), rain_year=float(R[:, i].sum()), moist=float(X['moist'][i]), dry_months=float((R[:, i] < 2 * t).sum()), snow_year=snow, snow_most=0., sea_km=float(far[i]), wind_year=float(gust[:, i].mean()), wind_main=float(come[k, i]),
            tide=float(tide[i]), fires=float(FIRE.get(b, 500)), rough=float(rough[i]), icy=float(icy[i]), cold_day=cold_day, bare=float(b in BARE and t.min() < 6), mast=.3, basalt=float(rock[i] in (6, 7) or kind[i] == 16), limestone=float(rock[i] == 4 or kind[i] in (19, 21)), young_lava=float(rock[i] == 7 or kind[i] == 16), rock_soft=float(rock[i] in (3, 4, 7)) if w.has('rock') else .5, sea_or_dry=max(float(far[i] < 3), float(X['moist'][i] < .4)), hot_water=float(hot_w[i] >= 2), soil_floods=float(b == 9), fertile_spot=.6, reach=0.,
            _world=w, biome=b, kind=int(kind[i]), realm=int(realm[i]), family=like.get(int(realm[i]), 'europe'), rock=int(rock[i]), by_month=dict(temp=t.tolist(), rain=R[:, i].tolist(), pet=pet.tolist(), blow=blow[:, i].tolist(), gust=gust[:, i].tolist(), storm=st[:, i].tolist(), from_=come[:, i].tolist(), **({'fog': fog[:, i].astype('f8').tolist()} if fog is not None else {}))))
    return out


def _top(lat):
    """Sun above the air by month, MJ a m2 and day"""
    p = math.radians(lat); d = -.4091 * np.cos(2 * np.pi * (np.array([15.5, 45., 74.5, 105., 135.5, 166., 196.5, 227.5, 258., 288.5, 319., 349.5]) + 10) / 365); h = np.arccos(np.clip(-np.tan(p) * np.tan(d), -1, 1)); return np.maximum(37.6 * (h * np.sin(p) * np.sin(d) + np.cos(p) * np.cos(d) * np.sin(h)), 0)


def _keep(f):
    def g(w):
        if f.__name__ not in w.memory: w.memory[f.__name__] = f(w)
        return w.memory[f.__name__]
    return g


@_keep
def _far(w):
    """km to the sea"""
    from scipy.ndimage import distance_transform_edt as edt
    sea = w.get('land') == 0
    if not sea.any(): return np.full((H, W), 5000., 'f4')
    wide = np.concatenate([sea[:, -256:], sea, sea[:, :256]], 1); ew = np.mean([1.] if w.flat else np.cos(np.radians(lats(H)[H // 6:5 * H // 6]))); return (edt(~wide, sampling=(19.6, 19.6 * ew))[:, 256:-256]).astype('f4')


@_keep
def _rough(w):
    from scipy.ndimage import maximum_filter, minimum_filter
    if w.has('peaks') and w.has('valley'): return (np.maximum(w.get('peaks'), 0) - np.maximum(w.get('valley'), 0)).astype('f4')
    z = np.maximum(w.get('height'), 0); return (maximum_filter(z, 3, mode=('nearest', 'wrap')) - minimum_filter(z, 3, mode=('nearest', 'wrap'))).astype('f4')


@_keep
def _realm(w):
    """The realms that life.json speaks of: those of step 8, also when everything else is measured."""
    for d in (MINE, SHARED):
        if os.path.exists(f'{d}/{w.name}/realm.npy'): return np.load(f'{d}/{w.name}/realm.npy')
    return w.get('realm') if w.has('realm') else np.ones((H, W), 'u1')


@_keep
def _family(w):
    d = w.told('life'); return {int(k): v['like'] for k, v in d['realms'].items()} if d else {}


# ---- a year of days ----
def year(P, seed=0, years=1):
    """Every day of a year at this place, with all that grows from day to day. {name: (365,)}, with years > 1 {name: (365, years)}"""
    W_ = P.get('_days', {}).get((seed, years)) or (from_step([P], seed, years)[0] if _has_days(P.get('_world')) else made_up(P, seed, years))       # the weather step's own days, if this world has them
    return from_weather(P, W_ if years > 1 else {k: np.asarray(v).reshape(365) for k, v in W_.items()})


def _has_days(w): return w is not None and importlib.util.find_spec('steps.s5_days') is not None and all(w.has(n) for n in ('fog', 'thunder', 'dust', 'blizzard', 'wind_up'))


def from_weather(P, weather):
    """The same out of any year of weather (names in WEATHER), such as the game's own."""
    D = days(P, weather); wet = np.asarray(D['rain0']) > 1; D['rain_tomorrow'] = np.roll(wet, -1, 0) * 1.; D['dry_tomorrow'] = 1. - D['rain_tomorrow']; P['snow_most'] = float(np.max(D['snow_cm'], 0).mean())
    if np.ndim(wet) == 2 and wet.shape[1] > 2:                                 # all trees of a land bear together, when the last summer was much warmer than the one before (Kelly 2013); of four years or more one is always rich
        k = (np.arange(365) - int(P['cold_day'])) % 365; s = np.asarray(D['middle'])[(k > 135) & (k < 230)].mean(0); jump = np.roll(s, 1) - np.roll(s, 2); D['mast'] = np.broadcast_to(np.maximum(np.interp(jump, [.3, 1.5], [0., 1.]), 1. * (jump == jump.max()) * (len(jump) > 3)), wet.shape)
    return D


# ---- the rules ----
def fits(rule, P):
    """Can this rule be true here at all: land, biome, and somebody who plays its role"""
    b, k = rule['biomes'], rule['kinds']; shore = k and P['sea_km'] < 1 and (17 in k or 18 in k)            # every shore has rock here and sand there
    if (b or k) and not (shore or (b and P['biome'] in b) or (k and P['kind'] in k)): return False
    return not rule['who'] or P['family'] in CAST[rule['who']]


def strength(rule, E, skip=()):
    """How true the rule is with the values in E, 0 to 1"""
    s = 1.
    for q, pts in rule['when'].items():
        if q in skip: continue
        x, y = zip(*pts); s = s * np.interp(E[q], x, y)
    return s


def numbers(rule, E): return {k: work(t, E) for k, t in rule['numbers'].items()}


def true_here(P, D, day, at, ground=None, least=SEEN, lasts=None):
    """Everything that is true at this spot at this hour: [(rule, strength, numbers)], strongest first. lasts=True: only what the ground keeps, False: only what comes and goes"""
    E = hour(P, ground, {k: v[day] for k, v in D.items()}, at); out = []
    for r in RULES:
        if (lasts is not None and r['lasts'] != lasts) or not fits(r, P): continue
        if r['who']: E['reach'] = CAST[r['who']][P['family']][1]
        s = float(strength(r, E))
        if s >= least: out.append((r, s, {k: round(float(v), 2) for k, v in numbers(r, E).items()}))
    return sorted(out, key=lambda a: -a[1])


# ---- the calendar of a land ----
FRIENDLY = dict(hollow=3.5, damp_spot=.65, water=20., above=30., edge=15., trees=.5, slope=20., open=.9, deep=.8)       # ground on which the calendar is told: each rule asks for its own, so what it wants of the ground is taken as given
MONTH = np.repeat(np.arange(12), [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])


def calendar(P, seed=0, years=YEARS):
    """{rule: {'months': share of days in per cent for twelve months, 'hours': [from, to]}} of all that comes and goes here; and the dates of the year"""
    D = year(P, seed, years); E = hour(P, FRIENDLY, {k: np.asarray(v)[:, :, None] for k, v in D.items()}, np.arange(0, 24, 1.)[None, None, :] + .25); shape = (365, years, 24); out = {}
    for r in RULES:
        if r['lasts'] or not fits(r, P): continue
        if r['who']: E['reach'] = CAST[r['who']][P['family']][1]
        s = np.broadcast_to(strength(r, E, GROUND), shape); day = (s.max(2) >= SEEN).mean(1); m = np.array([day[MONTH == i].mean() for i in range(12)])
        if m.max() < .01: continue
        h = (s >= SEEN).mean((0, 1)); on = np.where(h >= .35 * h.max())[0]; gap = np.diff(np.r_[on, on[0] + 24]); k = int(np.argmax(gap)); out[r['id']] = dict(months=[int(round(100 * x)) for x in m], hours=[int(on[(k + 1) % len(on)]), int(on[k] + 1) % 24 or 24] if len(on) < 23 else [0, 24])
    first = lambda a: [None if not v.any() else int(np.argmax(v)) for v in np.moveaxis(a, 1, 0)]; mid = lambda v: None if any(x is None for x in v) else int(np.median(v)); roll = lambda a: np.roll(a, -int(P['cold_day']), 0); back = lambda d: None if d is None else int((d + P['cold_day']) % 365); dates = {}
    if P['bare']: dates['leaves_out'] = back(mid(first(roll(D['leaves']) > .5))); lv = roll(D['leaves']); dates['leaves_down'] = back(mid(first((lv < .5) & (np.arange(365)[:, None] > 180))))
    lo = roll(D['low']); dates['last_frost'] = back(mid([None if not v.any() else int(np.where(v)[0].max()) for v in np.moveaxis(lo[:182] < 0, 1, 0)])); f = [None if not v.any() else int(np.argmax(v)) + 182 for v in np.moveaxis(lo[182:] < 0, 1, 0)]; dates['first_frost'] = back(mid(f))
    return out, {**dates, 'snow_days': int(round((D['snow_cm'] > 1).sum(0).mean())), 'snow_most_cm': int(round(P['snow_most'])), 'ice_most_cm': int(round(D['ice'].max(0).mean())), 'wet_days': int(round((D['rain0'] >= 1).sum(0).mean())), 'frost_nights': int(round((D['low'] < 0).sum(0).mean())), 'mist_mornings': int(round((np.broadcast_to(E['mist'], shape)[:, :, 4:9].max(2) > .4).sum(0).mean())), 'dew_mornings': int(round((np.broadcast_to(E['dew'], shape)[:, :, 4:9].max(2) > .4).sum(0).mean()))}


def typical(w, coast=False):
    """One usual spot for every land of every family: [(row, col, km2)]. The cell whose climate is nearest to the middle of its land. coast=True: the same for the shore of every land that has one."""
    land = w.get('land') == 1; kind = w.get('kind') if w.has('kind') else w.get('biome') if w.has('biome') else None
    if kind is None or not land.any(): return []
    if coast: land = land & (_far(w) < 28)
    row, col = np.where(land & (kind > 0));
    if not len(row): return []
    k = kind[row, col].astype(int); like = _family(w); fam = np.array([hash_(like.get(int(x), '')) for x in range(256)])[_realm(w)[row, col]]; T, R = w.get('temp')[:, row, col].astype('f4'), w.get('rain')[:, row, col].astype('f4'); V = np.stack([T.min(0) / 6, T.max(0) / 4, np.log(R.sum(0) + 30) * 3, np.maximum(w.get('height')[row, col], 0) / 600, np.abs(lats(H)[row]) / 8]); out = []
    for key in np.unique(k * 1000 + fam):
        m = np.where(k * 1000 + fam == key)[0]; a = w.area()[row[m]]
        if a.sum() < (8000 if coast else 20000): continue
        v = V[:, m]; c = np.median(v, 1, keepdims=True); i = m[np.argmin(((v - c) ** 2).sum(0))]; out.append((int(row[i]), int(col[i]), float(a.sum())))
    return out


FAMILIES = ['', 'europe', 'east asia', 'south asia', 'africa', 'north america', 'south america', 'australia', 'lonely islands']
def hash_(name): return FAMILIES.index(name) if name in FAMILIES else 0


# ---- the step ----
def run(w):
    lands, coasts, inland = [], [], {}; names = {}; rocks = _rocks(w)
    try: names = {k: v[0] for k, v in importlib.import_module('steps.s8_kinds').KINDS.items()}
    except Exception: pass
    for coast in (False, True):
      spots = typical(w, coast); sea = .2 if coast else None
      here = places(w, *zip(*[(a, b) for a, b, _ in spots]), sea) if spots else []
      if here and _has_days(w):
        for P, W_ in zip(here, from_step(here, 0, YEARS)): P['_days'] = {(0, YEARS): W_}
      for (r, c, km2), P in zip(spots, here):
        cal, dates = calendar(P); keep = [x['id'] for x in RULES if x['lasts'] and fits(x, P) and _possible(x, P)]; key = (P['kind'] or P['biome'], P['family'])
        if coast: old = inland.get(key, ()); cal = {k: v for k, v in cal.items() if k not in old}; keep = [k for k in keep if k not in old]          # of a shore only what the land behind it hasn't
        else: inland[key] = {*cal, *keep}
        on_rock = {}
        for q, share in (rocks.get(key, {}) if not coast else {}).items():                              # what only the rock of some parts of this land brings
            Q = dict(P, **{q: 1000. if q == 'icy' else 1.}); more = [x['id'] for x in RULES if q in x['when'] and x['id'] not in keep and x['id'] not in cal and fits(x, Q) and _possible(x, Q)]
            if more: on_rock[q] = dict(share=share, rules=more)
        (coasts if coast else lands).append(dict(land=names.get(P['kind'], BIOMES.get(P['biome'], '')), kind=P['kind'], biome=P['biome'], family=P['family'], km2=int(km2), spot={k: round(v, 2) if isinstance(v, float) else v for k, v in P.items() if k not in ('by_month', 'reach', '_world', '_days')}, dates=dates, lasting=keep, **(dict(on_rock=on_rock) if on_rock else {}), calendar=cal))
    w.tell('details', dict(about='What is true at one spot at one hour. Work out each_day once a day in its order (a name not worked out yet has the value of yesterday), each_hour when you need it, then for every rule multiply the points of `when` (straight between two points, flat outside). kinds or biomes: where it can be, none is everywhere. who: a role of cast; no animal of this family in the role, no rule. lasts: placed once with the ground. numbers: sentences to work out with the same names. calendar: per cent of the days of each month on which it comes true, and the hours. on_rock: what comes on top where this rock lies, with its share of the land. coasts: the shore of a land, only what the land behind it does not have.',
        functions=FUNCTIONS, quantities={k: dict(unit=v[0], what=v[1]) for k, v in KNOWN.items()}, place=list(PLACE), weather={k: v[2] for k, v in WEATHER.items()}, ground={k: v[2] for k, v in GROUND.items()}, each_day=[[a, d] for a, _, _, d in EACH_DAY], each_hour=[[a, d] for a, _, _, d in EACH_HOUR], cast={k: {f: dict(who=a, reach=b) for f, (a, b) in v.items()} for k, v in CAST.items()}, rules=RULES, lands=lands, coasts=coasts))
    return lands


def _rocks(w):
    """{(land, family): {'limestone': share of the land, ...}} for what is under more than 2 % of it"""
    if not w.has('rock') and not w.has('icy') and not w.has('volcano'): return {}
    land = w.get('land') == 1; kind = w.get('kind') if w.has('kind') else w.get('biome'); like = _family(w); fam = np.array([hash_(like.get(int(x), '')) for x in range(256)])[_realm(w)]; key = (kind.astype(int) * 1000 + fam)[land]; a = np.broadcast_to(w.area()[:, None], (H, W))[land]; out = {}; rock = w.get('rock')[land] if w.has('rock') else np.zeros(len(key), 'u1')
    have = dict(limestone=rock == 4, basalt=np.isin(rock, (6, 7)), young_lava=rock == 7, hot_water=w.get('volcano')[land] >= 2 if w.has('volcano') else rock < 0, icy=w.get('icy')[land] > 400 if w.has('icy') else rock < 0); ks, i = np.unique(key, return_inverse=True); al = np.bincount(i, a)
    for q, m in have.items():
        for k, sh in zip(ks, np.bincount(i, a * m) / al):
            if sh > .02: out.setdefault((int(k) // 1000, (FAMILIES[int(k) % 1000] or 'europe')), {})[q] = round(float(sh), 2)
    return out


def _possible(rule, P):
    """A lasting rule can come true somewhere in this land: its conditions of the place hold, those of the ground are free"""
    E = {**{k: v for k, v in P.items()}, 'sun_share': 1.}; return all(np.interp(E[q], *zip(*pts)) > .15 for q, pts in rule['when'].items() if q in PLACE and q not in ('reach', 'fertile_spot', 'rock_soft')) and (rule['who'] is None or 'reach' not in rule['when'] or np.interp(CAST[rule['who']][P['family']][1], *zip(*rule['when']['reach'])) > .1)


def check():
    """Every word of every rule is known, every sentence can be worked out."""
    E = {k: np.float64(1.) for k in KNOWN}; bad = []
    for r in RULES:
        bad += [(r['id'], q) for q in r['when'] if q not in KNOWN] + [(r['id'], q, 'points') for q, p in r['when'].items() if any(a[0] >= b[0] for a, b in zip(p, p[1:]))]
        for k, t in r['numbers'].items():
            try: work(t, E)
            except Exception as e: bad.append((r['id'], k, t, str(e)))
        if r['who'] and r['who'] not in CAST: bad.append((r['id'], r['who']))
    return bad
