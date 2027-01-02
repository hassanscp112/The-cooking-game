"""Step 4: the winds.   wind, wind_up, wind_top, pressure, air, rain_rough, storms   out of   height, land, sst, ice.

WAY. No rules of thumb: a real weather model (JAX-GCM with SPEEDY physics, see s4_air.py) blows over our mountains, seas and lands, in steps of half an hour.
Trade winds, westerlies, monsoons, storms and dry belts are not written anywhere, they come out. Plants, snow, wet soil and reflection of the land grow out of its own weather; every world begins bare.
What the model's physics gets wrong we mended by law, never by place: numbers here and at the head of s4_air.py, each with its reason, all measured on the Americas and proven on the rest of the Earth.
Weather is chance and nobody knows the one right law for tall clouds. So four runs stand side by side, one on every core, each from its own seed and with its own pair of cloud laws, and we keep the mean.
Two rounds, because the sea needs a wind first:  `first` (4 minutes) lets the ground settle on a coarse globe and gives a wind good enough for the sea;  `run` (8 minutes) goes on from that ground on a finer globe.
Wind makes the sea and the sea makes the wind, so they take turns: heat first, then three times `first` and heat going on (the later `first` take 2.3 minutes), then `run`. On the Earth it settles there.
`run` without `first` does both. More years (COUNT) make it a little better: one year of the four is as good as thirteen years of two kinds were.
At the end coasts are made sharp: the model knows the air over land, ice and open water of every cell apart, and the fine map says which of them a place is.
`quick` is the light way of our own: heat of the air from sun and sea, pressure from heat, wind from pressure and turning. 3 seconds, for quick looks and as a check.

Needs: pip install jcm==3.1.0 jax==0.10.2 jaxlib==0.10.2 flax==0.12.8 (the weather model; flax 0.12.10 doesn't fit this jax)."""
import os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *

MEMBERS = 4                 # runs side by side, one core each
SETTLE = (21, 45, 365, 365)  # fineness of the globe (waves round it), minutes a step, days to get used to it, days that count: here the ground settles and the plants come, for every world begins bare
AGAIN = (21, 45, 30, 365)   # the same when the ground has settled already and only the sea has changed: for short turns of wind and sea
COUNT = (31, 30, 60, 365)   # the same for the winds that we keep
KNEAD = dict(coast=1.0, slope=1.0, knead=8.0)
KINDS = (dict(free=dict(KNEAD, stir=0.0), ground=dict(stirred=0.0)), dict(free=dict(KNEAD, sea_old=1.0), ground=dict(stirred=0.0)), dict(free=dict(KNEAD, land_old=1.0)), dict(free=KNEAD))
                            # every run has its own of these changes of s4_air. Nobody knows how to sum up clouds smaller than a cell: the package's own tall clouds are better where the sea feeds them evenly, ours
                            # over hot land and the monsoons. So all four pairs of the two over sea and land, and their mean beats each, in the Americas as in the rest, like the mean of many models in the climate reports
HALF = 0.5                  # in the turns of wind and sea every new wind goes only this share of the way from the last one: a cold sea in the east makes a strong wind, that makes a colder sea, and so they swing from turn to turn.
                            # With it all seas of the Earth come closer every turn: 1.9, 1.8, 1.7 C of error after 1, 2, 3 turns, and a fourth changes no more
BLUR = 0.9                  # cells of the model's grid, takes the ripples of its waves away
DRAIN = dict(deep=100.0, drag=3e-3, wide=2.0, calm=3.0, most=25.0)     # m, depth of the cold air that runs down slopes; its drag on the ground; cells of grid c over which a slope is taken; K of cold that the wind stirs away before anything runs;
                            # m/s that no mean of a month goes beyond
FRESH = (-1.32, 0.34)       # K and share: air 2 m above water is as warm as the water, plus the first, plus this share of how much warmer the stirred air 400 m up is. Our model has that air too warm by
                            # a steady amount, because rain that dries up as it falls doesn't cool it. Measured on the seas round the Americas; on all other seas the error falls from 1.4 to 0.6 K
NIGHT = 2.0                 # K, air over land is cooler by this than our model says: its sun shines evenly all day, so it has no still cold nights, and those pull the mean of the day down. Less on high ground, where the wind blows through the
                            # night: full below 1000 m, nothing above 3000 m. Measured on the lands of the Americas
PULL = dict(deep=300.0, drag=3e-5, wide=2.5)   # the wind near the sea blows toward warm water, because the lowest kilometre takes on its warmth and grows light (Lindzen and Nigam 1987). The model's thick lowest layers
                            # follow the water only to eight tenths: m of air that is missing, 1/s drag of ground and clouds, cells of smoothing. It puts the calm belt in its place
BRISK = ((32, 48), (1.42, 1.22))     # the wind near the sea is stronger than the model's by this, for 32 and 48 rows from pole to pole: its lowest layer is 800 m thick, and the law that brings the wind down to 10 m holds only for the
                            # lowest hundred. It changes no direction. Measured on the seas of the Americas
HUM = ((32, 48), (0.66, 0.53))       # hPa, again for 32 and 48 rows: a coarse model's clouds go on and off and shake the pressure a little everywhere. That is no storm, so it goes out of the storms (squares add up). Only felt where
                            # there are none, near the equator. Measured on the Americas' side
COAST = dict(turn=1.45, cold=0.89, draw=0.46, stop=0.55, wide=(6.0, 4.0), belt=(2, 50))   # winds along the coasts, which cells of 400 km wash out. Land in the warm belts is a low all round, so air circles it: toward the
                            # equator on its west side, m/s; stronger by m/s for every K that the water is colder than the rest of its latitude (cold heavy air beside warm land); a little of it is drawn in, m/s; and the land stops this
                            # share of what blows at it. Reach in cells of grid c, latitudes between which it works. So deserts get their cold coasts. Fitted on the Americas: likeness there .78 to .86, high coasts .39 to .79;
                            # on all other coasts .83 to .86 and .63 to .72
WOODS = 0.4                 # share of the wind near the ground that full woods take away: trees are rougher than our model's ground. Measured on the Americas; the error on land falls from 1.85 to 1.75 m/s there, from 1.78 to 1.70 elsewhere
EAST = (1.8, 0.7, 30)       # m/s over sea, m/s over land, latitude: in the warm belts the model's wind from the east is too weak 3000 m up by this, full on the equator, nothing beyond. Measured on the Americas (the rest of the
                            # Earth asks for 1.3 and 0.7): likeness .79 to .84 there, .83 to .85 elsewhere
LAPSE = 0.006               # K a metre, how air is brought down to the height of the sea


def member(job):
    """One run on one core. rounds: list of (fineness, minutes a step, days to get used to it, days that count); the ground goes from one to the next.
    Gives back the means of every month of the last one on the model's own grid, and the ground on grid c, to go on from."""
    core, seed, height, land, sst, ice, kw, rounds, ground = job
    try: os.sched_setaffinity(0, {core})
    except (AttributeError, OSError): pass
    os.environ['XLA_FLAGS'] = os.environ.get('XLA_FLAGS', '') + ' --xla_cpu_multi_thread_eigen=false'; os.environ.setdefault('JAX_PLATFORMS', 'cpu')
    from steps import s4_air as air
    day = 0
    for k, (T, dt, wait, days) in enumerate(rounds):
        A = air.Air(height, land, sst, ice, T=T, dt=dt, **kw); carry = A.first(seed + 100 * k, ground and {k: A.grid.to(v) for k, v in ground.items()})
        if wait: carry, _ = A.run(carry, wait, day)
        carry, M = A.run(carry, days, day + wait); day += wait + days; ground = {k: A.grid.back(np.asarray(v, 'f8')).astype('f4') for k, v in carry[2].items()}
    return M, dict(orog=A.orog, land=A.land, tree=np.asarray(carry[2]['tree']), grass=np.asarray(carry[2]['grass'])), ground


def drain(height, chill):
    """Wind that cold heavy air makes as it runs down a slope, turned by the globe: what blows off Greenland and Antarctica all winter. chill: K, how much colder the ground is than the air above"""
    from scipy.ndimage import gaussian_filter
    y = np.radians(lats(CH))[:, None]; z = gaussian_filter(to_c(np.maximum(height, 0)), DRAIN['wide'], mode=('nearest', 'wrap')); dy = 6.371e6 * np.pi / CH; px = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) / (2 * dy * np.maximum(np.cos(y), .2)); py = -np.gradient(z, axis=0) / dy
    push = 9.81 * np.maximum(chill - DRAIN['calm'], 0) / 270; fx, fy = -push * px, -push * py; f = 2 * 7.292e-5 * np.sin(y); u = v = np.zeros_like(chill); r = np.full_like(chill, 2e-4)
    for _ in range(12): D = r * r + f * f; u, v = (r * fx + f * fy) / D, (r * fy - f * fx) / D; r = (r + DRAIN['drag'] / DRAIN['deep'] * np.hypot(u, v) + 2e-5) / 2
    k = DRAIN['most'] / np.hypot(DRAIN['most'], np.hypot(u, v)); return np.stack([u * k, v * k], 1)


def pull(sst):
    """What the warmth of the water adds to the wind near the sea."""
    from scipy.ndimage import gaussian_filter
    T = np.stack([gaussian_filter(np.asarray(t, 'f8'), PULL['wide'], mode=('nearest', 'wrap')) for t in sst]); y = np.radians(lats(CH))[:, None]; dy = 6.371e6 * np.pi / CH; f = 2 * 7.292e-5 * np.sin(y); r = PULL['drag']; g = 9.81 / 300 * PULL['deep']
    px = -g * (np.roll(T, -1, -1) - np.roll(T, 1, -1)) / (2 * dy * np.maximum(np.cos(y), .05)); py = g * np.gradient(T, axis=-2) / dy; return np.stack([-(r * px + f * py), f * px - r * py], 1) / (r * r + f * f)


def coasts(wind, landc, ice, sst):
    """What warm land and cold water add to the wind along a coast. wind: near the sea, as the model has it."""
    from scipy.ndimage import gaussian_filter
    la = lats(CH)[:, None]; side = np.where(la > 0, 1., -1.); wet = (1 - landc) * (1 - ice); a, b = COAST['belt']; belt = np.clip(np.sin(np.pi * (abs(la) - a) / (b - a)), 0, 1) * (abs(la) > a) * (abs(la) < b); sea = landc < .5
    def edge(s): y, x = np.gradient(gaussian_filter(np.asarray(landc, 'f8'), s, mode=('nearest', 'wrap'))); return np.stack([x, -y]) * s * np.sqrt(2 * np.pi)      # toward land, 1 at a straight coast, small beside islands
    e, n = (edge(s) for s in COAST['wide']); q = np.hypot(*n) + 1e-12; n /= q; round_ = np.stack([-e[1], e[0]]) * side * belt; cold = np.clip((sst * sea).sum(-1, keepdims=True) / np.maximum(sea.sum(-1), 1)[None, :, None] - sst, 0, 6)
    return wet[:, None] * (COAST['draw'] * e - (COAST['turn'] + COAST['cold'] * cold[:, None]) * round_ - COAST['stop'] * np.minimum(q, 1) * (wind * n).sum(1, keepdims=True) * n)


def fine(M, still, landc, ice, height=None, sst=None):
    """From the model's grid to grid c, with sharp coasts. M: means by month."""
    from scipy.ndimage import gaussian_filter
    from steps.s4_air import Grid
    G = Grid(M['slp'].shape[-1], M['slp'].shape[-2]); n = CH / G.n
    def up(a): b = G.back(a); return np.stack([gaussian_filter(x, BLUR * n, mode=('nearest', 'wrap')) for x in b.reshape(-1, CH, CW)]).reshape(b.shape) if BLUR else b
    f = np.broadcast_to(landc, ice.shape); i = (1 - f) * ice; s = (1 - f) * (1 - ice); mix = lambda l, c, o: f * up(M[l]) + i * up(M[c]) + s * up(M[o])
    M = dict(M, tL=M['tL'] + LAPSE * np.maximum(still['orog'], 0))
    pressure = up(M['slp']); weigh = np.cos(np.radians(lats(CH)))[:, None]; pressure += 1011 - (pressure * weigh).sum((-2, -1), keepdims=True) / (weigh.sum() * CW)
    M = dict(M, **{k: M[k] * np.interp(G.n, *BRISK) for k in ('uS', 'vS')}, **{k: M[k] * (1 - WOODS * still['tree']) for k in ('uL', 'vL') if 'tree' in still}); wind = np.stack([mix('uL', 'uI', 'uS'), mix('vL', 'vI', 'vS')], 1)
    if sst is not None: wind += ((1 - f) * (1 - ice))[:, None] * pull(sst)
    if height is not None and 'chill' in M: wind += landc * drain(height, np.maximum(up(M['chill']), 0))
    if sst is not None: wind += coasts(wind, landc, ice, np.asarray(sst, 'f8'))
    air = mix('tL', 'tI', 'tS') - 273.15
    if sst is not None and 'stir' in M: air += s * (sst + FRESH[0] + FRESH[1] * (up(M['stir']) - 273.15 - sst) - (up(M['tS']) - 273.15))
    if height is not None: air -= f * NIGHT * np.clip(1.5 - to_c(np.maximum(height, 0)) / 2000, 0, 1)
    high = up(M['up']); high[:, 1, 0] -= (EAST[0] + (EAST[1] - EAST[0]) * landc) * np.cos(np.radians(90 * np.minimum(abs(lats(CH)) / EAST[2], 1)))[:, None] ** 2
    return dict(wind=wind, pressure=pressure, air=air, wind_top=up(np.stack([M['u3'][:, 2], M['v3'][:, 2]], 1)), rain_rough=np.maximum(up(M['rain']), 0) * 86400 * 365 / 12, storms=np.sqrt(np.maximum(up(M['storm2']) / 2 - np.interp(G.n, *HUM) ** 2, .04)), wind_up=high)


def means(runs):
    n = np.maximum(sum(M['n'] for M, *_ in runs), 1); return {k: sum(M[k] for M, *_ in runs) / n.reshape((12,) + (1,) * (runs[0][0][k].ndim - 1)) for k in runs[0][0] if k != 'n'}, {k: sum(s[k] for _, s, _ in runs) / len(runs) for k in runs[0][1]}


def run(w, rounds=None, early=False, members=MEMBERS, kinds=KINDS, **kw):
    """The winds. Goes on from the ground that the last run on this world left, if its land is the same; else it lets the ground settle first."""
    from concurrent.futures import ProcessPoolExecutor; import multiprocessing as mp
    height, land, sst, ice = (np.asarray(w.get(k)) for k in ('height', 'land', 'sst', 'ice')); cores = sorted(os.sched_getaffinity(0)) if hasattr(os, 'sched_getaffinity') else list(range(os.cpu_count()))
    shape = np.stack([to_c(np.maximum(height, 0)), 3000 * to_c(land > 0)]).astype('f4'); how = repr((members, kinds, kw)); kept = f'{MINE}/{w.name}/s4_ground.npz'; grounds = [None] * members
    if os.path.exists(kept):
        z = np.load(kept)
        if str(z['how']) == how and abs(z['shape'] - shape).mean() < 10: grounds = [{k[2:]: z[k] for k in z.files if k.startswith(f'{m}_')} for m in range(members)]
    old = grounds[0] is not None; rounds = rounds or ((AGAIN if old else SETTLE,) if early else (COUNT,) if old else (SETTLE, COUNT))
    jobs = [(cores[k % len(cores)], k, height, land, sst, ice, {**kw, **{p: {**kinds[k % len(kinds)].get(p, {}), **kw.get(p, {})} for p in ('free', 'ground')}}, rounds, grounds[k]) for k in range(members)]
    with ProcessPoolExecutor(min(members, len(cores)), mp_context=mp.get_context('spawn')) as pool: runs = list(pool.map(member, jobs))
    M, still = means(runs)
    last = lambda k: f'{MINE}/{w.name}/{k}.npy'
    for k, a in fine(M, still, to_c(land > 0), ice, height, sst).items(): w.put(k, HALF * a + (1 - HALF) * np.load(last(k)) if early and old and os.path.exists(last(k)) else a)
    np.savez_compressed(kept, how=how, shape=shape, **{f'{m}_{k}': v for m, (_, _, g) in enumerate(runs) for k, v in g.items()}); return M, still


def first(w, **kw):
    """The first round, when heat and sea still wait for a wind: the ground settles on the coarse globe, and the wind of its last year is good enough for the sea. Called again it takes half the time, for short turns of sea and wind."""
    return run(w, early=True, **kw)


# ------------------------------------------------------------------ the light way
LIGHT = dict(
    clear=.82, dark=.16, snow=.85, back=2.07, cold=194.0,      # share of the sun that comes through clear air; reflection of bare and of snowy ground; W/m2 a K and W/m2 that go back to space
    spread=.40, sea=33.0, soil=1.6e7,                          # W/m2/K, how well the air carries heat away from here and how firmly the sea holds the air to its own warmth; J/m2/K, warmth a land stores
    follow=.315, equator=3.3, belt=8.2, polar=28.0,            # how far the belts follow the warmest latitude; hPa: low along it, highs at 32 degrees from it, lows at 63 degrees over open sea
    warm=1.06, blur=1.1,                                       # hPa a K, warm air is light; cells of smoothing
    drag_sea=2.06e-5, drag_land=6e-5, slow=.66,                # 1/s, drag near the ground; wind at 10 m as share of the wind above it
    drag_up=(1.3e-5, 1.0e-5))                                  # 1/s, at 1500 and 3000 m


def quick(w, g=LIGHT, n=64, m=128):
    """The light way: dict of wind, wind_up, pressure, air on grid c in a few seconds. Likeness to the real Earth about 0.75; `run` is the real thing."""
    import scipy.sparse as sp, scipy.sparse.linalg as sl
    from scipy.ndimage import gaussian_filter
    k = CH // n; c = lambda a: np.asarray(a, 'f8').reshape(a.shape[:-2] + (n, k, m, k)).mean((-3, -1)); F, S, I = c(to_c(w.get('land') > 0)), c(w.get('sst')), c(w.get('ice')); lat = lats(n); la = np.radians(lat); cs = np.cos(la); d = np.pi / n
    # heat of the air: sun, warmth going back to space, air mixing it round the globe, the sea holding on to its own
    edge = np.sin(np.arange(n + 1) * d); at = np.arange(n * m).reshape(n, m); R, C, V = [], [], []
    def link(i, j, x): x = np.broadcast_to(x, i.shape).ravel(); R.extend((i.ravel(), i.ravel())); C.extend((j.ravel(), i.ravel())); V.extend((x, -x))
    for s in (-1, 1): link(at, np.roll(at, s, 1), (1 / (cs * d) ** 2)[:, None])
    link(at[:-1], at[1:], (edge[1:-1] / cs[:-1] / d ** 2)[:, None]); link(at[1:], at[:-1], (edge[1:-1] / cs[1:] / d ** 2)[:, None])
    flow = sp.csr_matrix((np.concatenate(V), (np.concatenate(R), np.concatenate(C))), shape=(n * m, n * m)); dt = 365 * 86400 / 24; store = (g['soil'] * F + 1e5) / dt; hold = g['sea'] * (1 - F); A = sp.diags((g['back'] + store).ravel()) - g['spread'] * flow
    T = np.full((n, m), 10.); air = np.zeros((12, n, m))
    for i in range(24 * 4):
        x = (i % 24 + .5) / 2 - .5; a = int(np.floor(x)); b = x - a; now = lambda q: q[a % 12] * (1 - b) + q[(a + 1) % 12] * b; tilt = np.radians(23.44) * np.sin(2 * np.pi * ((i % 24 + .5) / 24 - .22)); h = np.arccos(np.clip(-np.tan(la) * np.tan(tilt), -1, 1))
        sun = 1361 / np.pi * (h * np.sin(la) * np.sin(tilt) + cs * np.cos(tilt) * np.sin(h)); dull = g['dark'] + (g['snow'] - g['dark']) * np.clip(-T / 10, 0, 1); near = hold * (1 - .85 * now(I))
        T = sl.spsolve((A + sp.diags(near.ravel())).tocsc(), (sun[:, None] * (1 - dull) * g['clear'] - g['cold'] + store * T + near * now(S)).ravel()).reshape(n, m)
        if i >= 72: air[i % 24 // 2] += T / 2
    # pressure: belts that follow the sun, lows over the open stormy seas, and warm air is light
    Z = air.mean(-1); weigh = cs * np.exp((Z - Z.max(1, keepdims=True)) / 1.5); hot = (weigh * lat).sum(1) / weigh.sum(1); p = np.zeros_like(air)
    for mo in range(12):
        x = lat - hot[mo] * g['follow']; belt = -g['equator'] * np.exp(-(x / 12) ** 2) + g['belt'] * np.exp(-((abs(x) - 32) / 13) ** 2)
        for s in (-1, 1): belt = belt - g['polar'] * (1 - F[(s * lat > 45) & (s * lat < 66)].mean()) ** 2 * np.exp(-((s * lat - 63) / 13) ** 2) * (1 + .15 * s * np.cos(2 * np.pi * (mo - .5) / 12))
        p[mo] = 1011 + (belt - (belt * cs).sum() / cs.sum())[:, None] - g['warm'] * (air[mo] - Z[mo][:, None]) * np.clip(1.25 - abs(np.sin(la)), .3, 1)[:, None]; p[mo] = gaussian_filter(p[mo], (g['blur'], g['blur'] * 1.3), mode=('nearest', 'wrap'))
    # wind: pushed by pressure, turned by the turning globe, held back by the ground; higher up cold air thins faster
    dx, dy, f = 6.371e6 * cs[:, None] * 2 * np.pi / m, 6.371e6 * d, 2 * 7.292e-5 * np.sin(la)[:, None]
    def blow(q, r): px, py = (np.roll(q, -1, -1) - np.roll(q, 1, -1)) / (2 * dx), -np.gradient(q, axis=-2) / dy; return np.stack([-(r * px + f * py), -(r * py - f * px)], 1) / (r * r + f * f)
    low = blow(p * 100 / 1.2, g['drag_sea'] * (1 - F) + g['drag_land'] * F) * g['slow']; up = np.stack([blow(p * 100 / 1.2 + 9.81 * z * air / 285, r) for z, r in zip((1500., 3000.), g['drag_up'])], 1)
    from scipy.ndimage import map_coordinates
    Y, X = np.meshgrid((np.arange(CH) + .5) / k - .5, (np.arange(CW) + .5) / k - .5 + 2, indexing='ij'); big = lambda a: np.stack([map_coordinates(np.pad(b, ((0, 0), (2, 2)), mode='wrap'), [Y, X], order=1, mode='nearest') for b in a.reshape(-1, n, m)]).reshape(a.shape[:-2] + (CH, CW))
    return dict(wind=big(low), wind_up=big(up), pressure=big(p), air=big(air))


if __name__ == '__main__': run(World(sys.argv[1] if len(sys.argv) > 1 else 'earth', use='real'))
