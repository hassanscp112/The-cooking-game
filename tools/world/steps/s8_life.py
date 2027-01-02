"""Places the biomes and their life: biome, realm, kind, life.json.

How ecologists do it, and how it is done here:
1. A plant knows no map, only warmth, water and the hard season. s8_climate.py makes those numbers out of temp, rain and height.
2. Every biome has limits it can stand, each with a unit and a source (NICHES below), as in the plant tables of BIOME1 (Prentice 1992). A limit is soft: near it both neighbours can live. The biome that suffers least wins.
3. Cold has two reasons. Would the same spot be warm enough for a leafy forest down at the sea? Then the cold comes from the height (high meadow, mountain conifers), else from the latitude (tundra, northern pines).
4. Water from elsewhere makes its own lands: marsh where a river comes into flat land with a dry season, mangrove on warm flat coasts, ice where more snow falls than can melt.
5. Wild spots: every spot listens to its neighbours and to nature's list of who never lies beside whom; what is still too small goes to the land around it. Lands made by one place (marsh, mangrove, mountain top) may be small.
6. realm (s8_realms.py): who shares plants and animals, from how hard it was to wander from here to there, over ice-age land bridges too. kind (s8_kinds.py): which of our own lands stands there, by biome, rock and shape.
7. life.json (s8_book.py, s8_ways.py): plants, animals, food for every biome in every realm, and the ways the herds and birds take through the year.
Tuned on the Americas only; numbers from books went in unchanged wherever they did as well. Learning the map by machine (random forest) from the Americas gets 56 % of the east right, these limits about 72 %: laws travel, patterns don't.
Still wrong, and why: dry warm forest comes out as savanna (fire and grazers decide that, not the climate); the prairie east of the Mississippi, the pampas and the pine savanna of Florida (made by fire and people); marshes lie in the right countries but not on the spot (they need the real rivers of step 6: `flow` is used as soon as it is there, and `glacier`, `rock`, `form`, `shore`, `volcano`, `lake` too)."""
import heapq, math, os, sys
import numpy as np, numba as nb
from scipy.special import erfc
from scipy.ndimage import maximum_filter, minimum_filter, gaussian_filter1d, distance_transform_edt, label
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *
from steps.s8_climate import feel, LAPSE
from steps.s8_realms import realms
from steps.s8_kinds import kinds, KINDS
from steps.s8_ways import ways, thirst
from steps.s8_book import teachers, page
from steps.s8_shapes import round_, grown, uncross, unplus

ln = math.log
# ---- knobs ----
TREE = 480            # heat sum above 5 C (C days) without which no forest grows. BIOME1: 350, the west says 430 to 510
NORTH = 1850          # heat sum at the height of the sea that tells cold by height from cold by latitude. West 1880 to 1900
WARM = 17.5           # mean of the year, C, where the warm belt begins. Koeppen 18, west 17.7
WEST_COAST = .65      # ln(wettest cold month / driest hot month) above which the summer is the dry time. West .6
NEED = {              # how soft a limit is, in its own unit
    'mean': 1.5, 'cold': 2.5, 'hot': 1., 'heat': 80, 'heat_sea': 150, 'warm_days': 10, 'swing': 2., 'lift': 1.5, 'no_dry': 12, 'ln_moist': .2, 'ln_rain': .2, 'ln_wet3': .25, 'ln_summer': .3, 'summer_dry': .3, 'warm_rain': .08, 'ln_rough': .5, 'stream': .6, 'up': 8, 'coast': .1, 'sea': 40, 'fog': 4}
NICHES = [            # biome, name, favour, {what: (at least, at most)}
    (1, 'rainforest', 0, dict(mean=(WARM, None), no_dry=(-20, None), ln_rain=(ln(1400), None))),
    (2, 'dry warm forest on broken ground', 0, dict(mean=(20, None), no_dry=(None, -20), ln_rain=(ln(600), ln(1500)), ln_rough=(ln(200), None))),                  # cliffs and valleys stop the grass fires that keep a savanna open
    (3, 'pines on the mountains of the warm belt', 0, dict(mean=(12, 22), ln_rough=(ln(900), None), heat_sea=(6000, None), ln_rain=(ln(700), None), warm_rain=(.55, None))),
    (4, 'leafy forest', 0, dict(mean=(None, WARM), warm_days=(170, None), heat=(TREE, None), ln_moist=(.05, None), summer_dry=(None, WEST_COAST))),               # leaves pay when they have half a year; as much rain as thirst
    (4, 'evergreen leafy forest of mild winters', 0, dict(mean=(None, WARM), cold=(0, None), heat=(250, None), ln_moist=(.3, None), summer_dry=(None, .9))),       # south Chile, New Zealand: cool, wet, hardly any frost
    (5, 'mountain conifers', 0, dict(mean=(None, 11), lift=(4, None), heat_sea=(NORTH, None), heat=(TREE, None), ln_moist=(-.3, None))),
    (5, 'giant conifers, wet winters and dry summers', 0, dict(mean=(2, 11), summer_dry=(WEST_COAST, None), ln_moist=(.3, None), heat=(TREE, None), hot=(None, 18))),      # Waring and Franklin 1979: needles work all winter
    (6, 'northern pines', 0, dict(warm_days=(None, 170), heat=(TREE, None), heat_sea=(None, NORTH), ln_moist=(-.7, None))),                                     # little rain is enough: the frozen ground keeps it
    (7, 'savanna', 0, dict(mean=(WARM, None), no_dry=(None, -20), ln_wet3=(ln(190), None), swing=(None, 14), ln_rain=(None, ln(1600)))),                        # a short strong rain feeds grass: the Sahel begins at 150 to 200 mm
    (8, 'steppe', 0, dict(mean=(None, WARM), warm_days=(160, None), ln_moist=(ln(.38), .05), summer_dry=(None, WEST_COAST))),
    (10, 'high meadow above the trees', 0, dict(heat=(None, TREE), heat_sea=(NORTH, None), ln_moist=(-1.5, None))),
    (10, 'cold dry plateau', 0, dict(mean=(None, 12), lift=(15, None), ln_moist=(-1.6, .2))),
    (11, 'tundra', 0, dict(heat=(None, TREE), heat_sea=(None, NORTH))),
    (12, 'sunny dry hills', 0, dict(mean=(8, 19), cold=(2, None), ln_summer=(None, ln(110)), summer_dry=(.6, None), ln_rain=(ln(275), ln(1000)))),               # Aschmann 1973: 275 to 900 mm, two thirds of it in winter
    (13, 'desert', 0, dict(ln_moist=(None, ln(.38)), ln_wet3=(None, ln(190)))),                                                                                 # UNEP: arid below .2, half dry to .5
    (9, 'flooded grassland', .6, dict(heat=(1500, None), no_dry=(None, -20), stream=(2, None))),
    (14, 'mangrove', .3, dict(cold=(19, None), stream=(-3, None), up=(None, 20), coast=(.9, None))),
]
LISTEN = 1.5          # how much a spot listens to its neighbours
REACH = 1.6           # how far, in cells (20 km)
SMALL = {k: 50 for k in range(1, 16)} | {9: 6, 14: 1, 10: 8, 11: 12, 15: 2, 3: 12, 5: 20}      # cells a land must have; 50 are 20,000 km2, in our world about 1 km2
ICY = 60              # m of ice, mean of a spot, from which on it is a land of ice: nearly half of it is covered
APART = 2             # cells between impossible neighbours: what lies between them is a land, not a thread
FLAT = 12             # m: no real land is flatter than this over 60 km; worlds drawn smooth would drown in marsh without it
MELT, SWAY = 4., 5.   # mm of snow melted by a day one degree above zero; how much single days differ from the month's mean, C (the usual numbers of glacier science)
# pairs of biomes that never touch in nature: less than 0.5 % of the border of either (Ecoregions 2017, whole Earth)
NEVER = {(1, 6), (1, 8), (1, 11), (1, 12), (1, 15), (2, 4), (2, 5), (2, 6), (2, 8), (2, 11), (2, 12), (2, 15), (3, 6), (3, 8), (3, 9), (3, 11), (3, 12), (3, 15), (4, 11), (4, 14), (5, 9), (5, 14), (6, 7), (6, 9), (6, 12), (6, 13), (6, 14), (7, 11), (7, 15), (8, 11), (8, 14), (9, 11), (9, 15), (10, 11), (10, 14), (11, 12), (11, 13), (11, 14), (12, 14), (12, 15), (13, 15), (14, 15)}


@nb.njit(cache=True)
def quick_flow(z, sea, runoff, ground):
    """Rivers on the quick, until step 6 has made real ones: water fills every hollow and runs over its lowest edge. m3/s"""

    H, W = z.shape; down = np.full(H * W, -1, np.int64); done = np.zeros(H * W, np.bool_); order = np.empty(H * W, np.int64); n = 0; heap = [(0., 0)]; heap.pop()
    for r in range(H):
        for c in range(W):
            if sea[r, c]: done[r * W + c] = True; heapq.heappush(heap, (-1e4, r * W + c))
    if not heap: heap.append((float(z.min()), int(z.argmin()))); done[z.argmin()] = True
    while heap:
        l, i = heapq.heappop(heap); r, c = i // W, i % W
        if not sea[r, c]: order[n] = i; n += 1
        for a in range(-1, 2):
            for b in range(-1, 2):
                r2 = r + a; c2 = (c + b) % W
                if r2 < 0 or r2 >= H or done[r2 * W + c2]: continue
                j = r2 * W + c2; done[j] = True; down[j] = i; heapq.heappush(heap, (max(z[r2, c2], l + .01), j))
    q = np.zeros(H * W)
    for k in range(n - 1, -1, -1):
        i = order[k]; q[i] += runoff[i // W, i % W] * ground[i // W] * 1e3 / 3.156e7
        if down[i] >= 0: q[down[i]] += q[i]
    return q.reshape(H, W)


def around(f, a, n): return f(a, n, mode=('nearest', 'wrap'))
def around_soft(a, n): return gaussian_filter1d(gaussian_filter1d(np.asarray(a, 'f4'), n, axis=0, mode='nearest'), n, axis=1, mode='wrap')


def grounds(w):
    """{what: value for every land spot}, and where they are: (rows, columns)"""
    land, z = w.get('land'), np.asarray(w.get('height'), 'f4'); on = land == 1; row, col = np.where(on); up = np.maximum(z, 0) * (land > 0)
    T, P = np.asarray(w.get('temp'), 'f4')[:, on], np.asarray(w.get('rain'), 'f4')[:, on]; X = feel(T, P, lats(H)[row], z[on])
    for k in ('moist', 'rain', 'wet3', 'summer'): X['ln_' + k] = np.log(np.maximum(X[k], .02 if k == 'moist' else 3))
    rough = lambda n: (around(maximum_filter, up, n) - around(minimum_filter, up, n))[on]
    X['ln_rough'] = np.log(np.maximum(rough(5), 10)); X['up'] = up[on]; X['coast'] = around(maximum_filter, land == 0, 3)[on].astype('f4')
    sea = np.pad(w.get('land') == 0, ((0, 0), (60, 60)), mode='wrap'); dy, dx = w.cell(); X['to_sea'] = (distance_transform_edt(~sea, sampling=(1, .8))[:, 60:-60] * dy)[on].astype('f4')        # km, roughly
    if w.has('flow'): q = np.asarray(w.get('flow'), 'f8')
    else:
        dry = X['pet'] / np.maximum(X['rain'], 1); ro = np.zeros((H, W)); ro[on] = X['rain'] * ((1 + dry ** 2.6) ** (1 / 2.6) - dry)                                # Fu 1981: what the air does not take
        q = quick_flow(z.astype('f8'), land == 0, ro, w.area())
    X['stream'] = np.log1p(around(maximum_filter, np.where(land == 0, 0, q), 5)[on]) - 2 * np.log(np.maximum(rough(3), FLAT) + 3)                                                  # much water, little slope
    X['flow'] = np.where(land == 0, 0, q)[on]; X['snow'] = np.where(T < 1, P, 0).sum(0); X['melt'] = MELT * 30.44 * (SWAY / math.sqrt(2 * math.pi) * np.exp(-T ** 2 / 2 / SWAY ** 2) + T / 2 * erfc(-T / math.sqrt(2) / SWAY)).sum(0)
    X['ice'] = (around_soft(np.minimum(w.get('glacier'), 150), 1.)[on] - ICY) / 20 if w.has('glacier') else 4 * np.log((X['snow'] + 20) / (X['melt'] + 20))               # more than 0: ice wins
    X['ice'] = np.maximum(X['ice'], -10 * (T.max(0) + .3))                                         # a land that never thaws is ice, however little snow falls there (the inside of Antarctica)
    return X, row, col


def soft(x): return np.logaddexp(0, 2 * x) / 2


def suit(X, limits):
    """How well every spot keeps the limits: 0 is perfect, the more below the worse"""
    s = np.zeros(len(X['rain']), 'f4')
    for what, (lo, hi) in limits.items():
        if lo is not None: s -= soft((lo - X[what]) / NEED[what])
        if hi is not None: s -= soft((X[what] - hi) / NEED[what])
    return s


def suits(X): return np.stack([favour + suit(X, limits) for _, _, favour, limits in NICHES], 1)              # (spots, niches)


def quiet(S, ids, row, col, ice):
    """From one wish per spot to wide lands: (H, W) of biomes"""
    L = np.full((16, H, W), -60., 'f4')
    for k in range(1, 15):
        m = [i for i, b in enumerate(ids) if b == k]; L[k, row, col] = S[:, m].max(1)
    L[15, row, col] = L[:, row, col].max(0) + np.clip(ice, -8, 8); L[:, row, col] -= L[:, row, col].max(0); on = np.zeros((H, W), bool); on[row, col] = True
    cost = np.ones((16, 16), 'f4'); cost[np.arange(16), np.arange(16)] = 0
    for a, b in NEVER: cost[a, b] = cost[b, a] = 3
    cost[:, 0] = cost[0] = 0; cost[14, :] = cost[:, 14] = 0
    blur = lambda a: gaussian_filter1d(gaussian_filter1d(a, REACH, axis=-2, mode='nearest', truncate=2.5), REACH, axis=-1, mode='wrap', truncate=2.5)
    live = range(1, 16); E = L.copy(); wt = blur(on.astype('f4')) + 1e-3
    for turn in range(8):
        q = np.exp(2 * (E - E[1:].max(0))) * on; q[0] = 0; q /= np.maximum(q.sum(0), 1e-9); B = np.stack([blur(q[k]) if k else q[0] for k in range(16)]) / wt
        E = L - LISTEN * np.tensordot(cost, B, (1, 0)); E[0] = -99
    out = np.where(on, E.argmax(0), 0).astype('u1')
    ribbon = (out == 9) & ~round_(out == 9); dry = blur(blur((out == 13).astype('f4'))) / np.maximum(blur(blur((on & (out != 9)).astype('f4'))), 1e-3); ribbon &= dry < .8                 # a marsh is wide; only through a desert a river draws a green ribbon, as the Nile does
    E[9][ribbon] = -999; out[ribbon] = E[:, ribbon].argmax(0)
    for turn in range(4):                                                                  # what is too small goes to the land around it
        gone = np.zeros((H, W), bool)
        for k in live:
            part, n = label(out == k, np.ones((3, 3)))
            for r in np.where((part[:, 0] > 0) & (part[:, -1] > 0))[0]: part[part == part[r, -1]] = part[r, 0]
            size = np.bincount(part.ravel()); size[0] = 1 << 30; gone |= (size < SMALL[k])[part]
        island = label(on, np.ones((3, 3)))[0]; size = np.bincount(island.ravel()); gone &= (size > 80)[island]                                             # a small island is small by nature
        if not gone.any(): break
        have = np.stack([blur(((out == k) & ~gone).astype('f4')) for k in range(16)]); have[0] = 0; can = have > 1e-4
        out = np.where(gone & can.any(0), np.where(can, E + .5 * np.log(have + 1e-6), -999).argmax(0), out).astype('u1')
    bad = cost > 2; foes = np.zeros(16, bool); foes[[b if a == 14 else a for a, b in NEVER if 14 in (a, b)]] = True
    def ashore():                                                                          # a mangrove whose shore is too cool after all goes to that shore
        for turn in range(6):
            f = np.where(foes[out], out, 0); foe = np.maximum(np.maximum(np.roll(f, 1, 1), np.roll(f, -1, 1)), np.maximum(np.pad(f[1:], ((0, 1), (0, 0))), np.pad(f[:-1], ((1, 0), (0, 0))))); no = (out == 14) & (foe > 0); out[no] = foe[no]
            if not no.any(): break
    for again in range(3):
        for turn in range(40):                                                             # the last impossible neighbours: between them comes what gets on with both
            near = np.stack([grown(out == k, APART) for k in range(16)]); mine = np.take_along_axis(np.tensordot(bad, near, (1, 0)), out[None].astype('i8'), 0)[0] > 0
            if not mine.any(): break
            r, c = np.where(mine); ok = ~(np.tensordot(bad, near[:, r, c], (1, 0)) > 0); ok[[0, 9, 14, 15]] = False; e = np.where(ok, E[:, r, c], -999); pick = e.argmax(0)
            go = ok.any(0) & (np.random.default_rng(turn).random(len(r)) < .6); out[r[go], c[go]] = pick[go]
        ashore()
        if not uncross(out, live, on): break                                               # and nowhere a land that looks like a cross from above
    ashore()                                                                               # taking away crosses can bring one back
    return out


def book(w, b, k, r, share, lonely):
    """Who lives where: everything of life.json but the ways"""
    area = np.broadcast_to(w.area()[:, None], (H, W)); land = (w.get('land') > 0) & (b > 0) & (r > 0); sums = lambda a, n: np.bincount(r[land].astype(int) * n + a[land], area[land], minlength=(int(r.max()) + 1) * n).reshape(-1, n)
    B, K = sums(b, 16), sums(k, 64); areas = {i: {j: float(B[i, j]) for j in range(1, 16) if B[i, j] > 0} for i in range(1, len(B)) if B[i].sum() > 0}; family = teachers(areas, {i: float(K[i, 1]) for i in areas}, share)
    realms_ = {i: dict(like=family[i].split(' and ')[0], also=(family[i].split(' and ') + [None])[1], km2=int(B[i].sum()), lands={BIOMES[j]: int(v) for j, v in sorted(areas[i].items(), key=lambda x: -x[1])}, shares_with={int(j + 1): round(float(x), 2) for j, x in enumerate(share[i - 1]) if j + 1 != i and x > .02} if i <= len(share) else {}) for i in areas}
    life = {i: {BIOMES[j]: page(family[i], j) for j, v in areas[i].items() if v > 3000 and page(family[i], j)} for i in areas if family[i] != 'nobody'}
    for s in lonely:                                                                       # islands far out: some of their kinds live nowhere else
        i = int((90 - s['lat']) * H / 180), int((s['lon'] + 180) * W / 360) % W; j = int(b[i]) or int(around(maximum_filter, b[max(i[0] - 3, 0):i[0] + 4], 7)[min(i[0], 3), i[1]])
        if s['own'] > .1 and j and j != 15: s.update(biome=BIOMES[j], only_here=page('lonely islands', j))
    lands = {n: dict(name=KINDS[n][0], built=bool(KINDS[n][1]), like=KINDS[n][2], km2=int(K[:, n].sum()), realms=[i for i in areas if K[i, n] > 5000]) for n in KINDS if K[:, n].sum() > 0}
    about = 'realms: lands that share their life; like: the real part of the Earth whose kinds live there; also: a second one, then half of the kinds are from each. life: [realm][biome]. Food: when nature gives it, in the seasons of that land (south of the equator half a year later). own: share of an island\'s kinds that live nowhere else. lands: our own kinds of land; built false means nature puts them in this world and nobody has made them yet. herds: path has the place (latitude, longitude) in the middle of each month from January. birds: path from summer to winter.'
    return dict(about=about, realms=realms_, life=life, islands=lonely, lands=lands), family


def run(w):
    """Puts biome, kind and realm, tells life. Gives back what it worked with, for tests"""
    if not (w.get('land') == 1).any():                                                     # a world of water
        for n in ('biome', 'kind', 'realm'): w.put(n, np.zeros((H, W), 'u1'))
        w.tell('life', dict(realms={}, life={}, islands=[], lands={}, herds=[], birds=[], gates=[], salmon=[])); return None
    X, row, col = grounds(w); S = suits(X); ids = [n[0] for n in NICHES]
    b = quiet(S, ids, row, col, X['ice']); lake = w.get('land') == 2
    if lake.any(): b[lake] = around(maximum_filter, b, 3)[lake]                            # lakes belong to the land around them (score and pictures leave them out)
    unplus(b, w.get('land') > 0, NEVER); w.put('biome', b)                                # not even a plus of five cells
    full = lambda v, f=0.: (lambda a: (a.__setitem__((row, col), v), a)[1])(np.full((H, W), f, 'f4'))
    k = kinds(w, X, row, col, b, suit); k[lake] = around(maximum_filter, k, 3)[lake]; unplus(k, w.get('land') > 0, home=b); w.put('kind', k)
    r, share, lonely = realms(w, full(X['cold']), full(X['moist']), w.get('land') == 1); w.put('realm', r)
    life, family = book(w, b, k, r, share, lonely); T = np.asarray(w.get('temp'), 'f4')
    go, sky = ways(w, T, np.asarray(w.get('rain'), 'f4'), thirst(T, full(X['pet'])), b, full(X['stream'], -9), full(X['flow']), r, family); life.update(go); w.tell('life', life)
    return dict(X=X, row=row, col=col, biome=b, kind=k, realm=r, share=share, life=life, sky=sky)


if __name__ == '__main__':
    import score, time
    w = World('earth', 'real'); t = time.time(); run(w); print(f'{time.time() - t:.0f} s'); w = World('earth'); score.biomes(w, w.get('biome'))
