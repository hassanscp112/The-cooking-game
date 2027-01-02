"""Step 7: soil, how well plants grow on it, and what one fine piece of ground is like (sunny side, shady side, wet hollow).

How nature makes soil (Jenny 1941): the climate, the life, the slope, the rock below and the time. So this step
1. works out what a soil feels (s7_ground.py): water that runs through the ground and washes lime, salt and food out; thirst; frost that stays; how long the soil has lain there since ice, flood, ash or wearing away began it
   anew; how far rock has turned to clay and rust; floods, hollows, dunes, salt flats, ash from volcanoes, dust blown out in front of the great ice; humus.
2. gives every one of 27 kinds of soil (World Reference Base 2022) the limits it lives in, straight out of the books, and what the rock below adds or takes (s7_kinds.py). The soil that suffers least has the best chance.
   Learned by numbers on the Americas: only how common each kind is, and the size of the rock's part. Nothing was fitted on the other half, but its map was looked at between rounds and made me read the limits of five again (salt, sand and bare rock in deserts, black earth and the dust it lies on), so the east is a fair test but not a blind one.
3. draws the map out of those chances in patches of some 50 km that follow rocks, plains and ranges, because nature's soils lie in patches too: what sand or clay a river or the wind once laid down somewhere, no climate tells.
4. fertile = food for plants in the ground (lime and potash, clay and humus that hold them), less what hurts: sour, salt, soda, stones, pure sand, standing water, frozen or thin ground.
5. for one fine piece of ground the same laws again, with the sun, water and steepness of every spot (s7_slopes.py): `soil_on`.
Measured against the real soil map (FAO and IIASA, HWSD 2, made by s7_earth.py) with s7_measure.py, 2027-01-01, Americas | rest of the Earth: share of the square that is the soil we name .26 | .22 (without knowledge .07, best .62);
mixture of soils within 100 km the same as in nature .52 | .47 (best .77 | .83); how well plants grow, likeness .75 | .67. Slopes on 18 real valleys with s7_valleys.py: forest prefers the side we call damper in all of them.
Still wrong: black earth of Ukraine and Russia is 20 % of the ground instead of 50 (the rest there is mostly its sisters, prairie and chestnut earth); the black clay of Sudan is missing (the Nile once flooded that plain); pale forest loam of
Russia comes out as brown clay earth; too much frozen ground in Siberia, where the rivers' step lays too much ancient ice."""
import os, sys, time, zlib
from concurrent.futures import ThreadPoolExecutor
from threading import Lock
import numpy as np, numba as nb
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.special import ndtr
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *
from ground_flow import noise_at
try: from .s7_ground import grounds; from .s7_kinds import *; from .s6_coast import FORMS
except ImportError: from s7_ground import grounds; from s7_kinds import *; from s6_coast import FORMS

PATCH = 50.        # km: how wide the patches are
PATCHY = .6        # 0: the likeliest soil everywhere, in wide even belts; 1: every soil exactly as often as its chance says
LISTEN = .5        # how much a spot listens to the ground 20 km around it (water, dust and mud move)
ICE = 20.          # m of ice on the ground that leave no soil to speak of
CELL_ = 146.       # m of the game that a cell of the world is wide (ground.CELL)
WAVER = .9         # of a cell of the world: how far the borders of rock and soil waver on fine ground
md = ('nearest', 'wrap')


def smooth(a, row, col, s=1.):
    """Mean of what lies on land around every spot; a: (n,) or (n, kinds)."""
    a = a if a.ndim > 1 else a[:, None]; k = np.zeros((H, W), 'f4'); k[row, col] = 1; k = np.maximum(gaussian_filter(k, s, mode=md), 1e-3)[row, col]; out = np.empty_like(a); p = np.zeros((H, W), 'f4')
    for g in range(a.shape[1]): p[row, col] = a[:, g]; out[:, g] = gaussian_filter(p, s, mode=md)[row, col] / k
    return out


@nb.njit(parallel=True, cache=True)
def _spread(a, east, south, rounds):
    """Lets noise spread to the neighbours, easily along even ground and hardly over a step or the border of a rock."""
    h, w = a.shape
    for _ in range(rounds):
        b = np.empty_like(a)
        for r in nb.prange(h):
            for c in range(w):
                e, l = (c + 1) % w, (c - 1) % w; q = a[r, c]; s = q + east[r, c] * (a[r, e] - q) + east[r, l] * (a[r, l] - q)
                if r < h - 1: s += south[r, c] * (a[r + 1, c] - q)
                if r > 0: s += south[r - 1, c] * (a[r - 1, c] - q)
                b[r, c] = s
        a = b
    return a


def luck(w, row, col, n):
    """What nobody can know from the climate: every kind of soil gets its own patches of good and bad luck (Gumbel's law, so the chances stay true). Patches follow the ground: they stay on one rock, in one plain, along one range.
    Same name of the world, same patches."""
    r = np.random.default_rng(zlib.crc32(w.name.encode()) + 7); up = np.maximum(np.asarray(w.get('height'), 'f4'), 0); land = w.get('land') > 0; rock = np.asarray(w.get('rock')).astype(int) if w.has('rock') else np.zeros((H, W), int)
    rough = np.log(20 + (np.maximum(np.maximum(w.get('peaks'), 0) - np.maximum(w.get('valley'), 0), 0) if w.has('valley') and w.has('peaks') else gaussian_filter(np.abs(up - gaussian_filter(up, 2, mode=md)), 1, mode=md) * 3)); far = (PATCH / w.cell()[0]) ** 2; out = np.empty((len(row), n), 'f4')
    def easy(axis): d = lambda a: np.abs(np.roll(a, -1, axis) - a); return (.22 * np.maximum(np.exp(-d(up) / (30 + .1 * up) - 1.2 * d(rough)) * np.where(d(rock) > 0, .12, 1), .05) * (land & np.roll(land, -1, axis))).astype('f4')
    east, south = easy(1), easy(0); rounds = int(far / .44 * 2.2)
    for g in range(n): out[:, g] = _spread(r.standard_normal((H, W)).astype('f4'), east, south, rounds)[row, col]
    out /= np.sqrt((out ** 2).mean(1, keepdims=True)); return -np.log(-np.log(np.clip(ndtr(out), 1e-5, .99)))      # no luck so great that a soil lies where it can't live


def chances(w):
    """Log of the chances of every soil (n, 32) for every spot on land, the numbers behind them, and where the spots are."""
    X, row, col = grounds(w); L = np.maximum(wishes(features(X, FORMS), rock=X['rock']), -40); real = np.array(sorted(SOILS)[:27]); S = np.full_like(L, -60); S[:, real] = (1 - LISTEN) * L[:, real] + LISTEN * smooth(np.maximum(L[:, real], -12), row, col); return S, X, row, col


def mixture(S): P = np.exp(S - S.max(1, keepdims=True)); return P / P.sum(1, keepdims=True)


def good(S, kind):
    """0 to 1, how well plants grow on it if there is water: half by its own kind, half by all that could lie in the square."""
    g = np.zeros(32, 'f4')
    for k in FOOD: g[k] = FOOD[k]
    return .5 * g[kind] + .5 * mixture(S) @ g


def run(w, log=print):
    t = time.time(); land = w.get('land')
    if not (land == 1).any(): w.put('soil', np.zeros((H, W))); w.put('fertile', np.zeros((H, W))); log('soil: no land'); return
    S, X, row, col = chances(w); kinds = np.array(sorted(FOOD)); pick = np.full(S.shape, -60., 'f4'); pick[:, kinds] = S[:, kinds] + PATCHY * luck(w, row, col, len(kinds)); kind = pick.argmax(1)
    soil = np.zeros((H, W), 'u1'); soil[row, col] = kind; fertile = np.zeros((H, W), 'f4'); fertile[row, col] = good(S, kind); water, ice = land == 2, np.zeros(land.shape, bool)
    if w.has('lake'): water |= np.isin(w.get('lake'), (1, 2))
    if w.has('glacier'): ice = np.asarray(w.get('glacier')) > ICE
    else: ice[row, col] = X['hot'] < 0                        # where no month thaws the snow piles up
    for here, code in ((water, 31), (ice, 30)): here &= land > 0; soil[here] = code; fertile[here] = 0
    w.put('soil', soil); w.put('fertile', fertile); a = np.broadcast_to(w.area()[:, None], soil.shape); n = np.bincount(soil[land > 0], a[land > 0], 32); w.tell('soils', {SOILS[k][1]: dict(share=round(float(n[k] / n[1:30].sum()), 4), fertile=round(float(FOOD[k]), 2), colour='#' + SOILS[k][2], bank=SOILS[k][3]) for k in np.argsort(-n) if k in FOOD})
    log(f'soil: {len(row)} squares of land, {(n[1:30] > 0).sum()} kinds, commonest ' + ', '.join(f'{SOILS[k][1]} {100 * n[k] / n[1:30].sum():.0f} %' for k in np.argsort(-n[:30])[:5] if k) + f', {time.time() - t:.0f} s')


def soil_on(w, row, col, ground, patch=None, floor=None, at=None, rock=None, hands=None):
    """Which soil lies where on one fine piece of ground (codes, same shape as ground.z): the laws of the whole world again, with the sun, the water and the steepness of every spot.
    row, col: the square of the world it lies in. ground: s7_slopes.Ground. patch: the soil the world's map has there; it is favoured. floor: 0 to 1, flat ground that a river has laid, where the maker of the ground knows it (nan where not); else it is guessed.
    at: (rows, columns), tables as big as z, where in the world every spot lies (with parts of cells). Then row, col and patch aren't needed: every spot gets the numbers and the soil map of its own place, so the soils change as softly as the world does and pieces of ground fit together. rock: codes of the rock below, as big as z, if the ground has its own (0 where not).
    How often a soil is found on the whole Earth says nothing about the foot of one slope, so the soils that belong to a place in a valley come by what defines them (ISRIC, World Reference Base): thin stony soil where rock lies within 25 cm, river earth where floods still reach, wet grey earth or peat where the ground water stands within half a metre. Nothing else is tuned here."""
    yes = lambda a: np.asarray(np.broadcast_to(a, ground.z.shape), 'f4'); mean = lambda f: yes(sum(ex.map(f, range(12))) / 12); ex = ThreadPoolExecutor(hands or os.cpu_count())
    warm = mean(ground.warm) - yes(np.mean(ground.T, 0)); tables = dict(sun=mean(ground.share), damp=mean(ground.damp), steep=ground.slope, above=ground.above, warm=warm - np.median(warm), deep=ground.deep, flow=ground.flow, water=ground.water); out = np.empty(ground.z.shape, 'u1')
    if at is None: X, r, c = _known(w); i = int(np.argmin((r - row) ** 2 + (c - col) ** 2)); know = lambda s: ({k: np.full(ground.z[s].size, v[i], v.dtype) for k, v in X.items()}, None)
    else: know = _place(w, *at)
    def strip(a):                                             # strip by strip, for the memory
        s = np.s_[a:a + 200]; x, here = know(s); g = {k: v[s].ravel() for k, v in tables.items()}; damp, steep, above, warm = g['damp'], g['steep'], g['above'], g['warm']; n = damp.size
        if rock is not None: q = np.asarray(rock)[s].ravel().astype(int); x['rock'] = np.where(q > 0, q, x['rock']); x['basalt'] = np.isin(x['rock'], (6, 7)).astype('f4')
        x['mean'] += warm; x['cold'] += warm; x['hot'] += warm; x['frost'] = np.clip(x['frost'] - .02 * warm, 0, 1); x['moist'] = x['moist'] * np.clip(1.5 - .5 * g['sun'], .6, 1.4)
        x['relief'] = np.maximum(8 * np.exp(steep / 6.5), 5); x['age'] = np.minimum(x['age'], np.log10(np.clip(g['deep'] / (.01 + 2e-3 * steep) * 1000, 1e3, 1e6)))      # steep ground counts as mountain, level ground as plain
        wet = np.clip((damp - .8) / .15, 0, 1); x['low'] = np.where(wet > 0, 60 * wet, np.where(above > 8, -40., 0.)); x['form'] = np.where(wet > .9, 7, np.where(np.isin(x['form'], (5, 6, 7)), 1, x['form'])); x['flood'] = np.exp(-above / 1.5) * (g['flow'] > 0) * np.clip(x['ln_flow'] + 1, 0, 1)
        L = wishes(features(x, FORMS), rock=x['rock']); L[:, [CODE['LP'], CODE['RG']]] += np.clip((steep - 30) / 5, 0, 4)[:, None]
        if here is not None:
            for k, much in here.items(): L[:, k] += much
        elif patch in FOOD: L[:, patch] += 1.
        best = L.max(1); level = steep < .08; runs = g['water'] < 300; give = lambda code, much: np.maximum(L[:, code], best + np.clip(much, -3, 3)); flood = np.where(level & runs, (1.8 - above) / .5, -3)
        if floor is not None: f = np.asarray(floor)[s].ravel(); flood = np.where(np.isfinite(f), (f - .5) / .15, flood)
        stands = np.where(level, np.minimum((damp - .95) / .015, (1.5 - above) / .4), -3); boggy = L[:, CODE['HS']] > L[:, CODE['GL']]
        L[:, CODE['LP']] = give(CODE['LP'], np.where(x['rock'] == 8, -3, (.25 - g['deep']) / .05)); L[:, CODE['FL']] = give(CODE['FL'], flood); wet = np.where(boggy, CODE['HS'], CODE['GL']); L[np.arange(n), wet] = np.maximum(L[np.arange(n), wet], best + np.clip(stands, -3, 3) + .5)
        out[s] = L.argmax(1).reshape(out[s].shape)
    list(ex.map(strip, range(0, len(out), 200))); ex.shutdown()
    out[ground.is_water] = CODE['WR']; return out


def _place(w, rows, cols):
    """The world's numbers between its cells. Numbers run on softly; what has a name (rock, shape of the land, soil of the map) changes along a wavering line."""
    X, r, c = _known(w); i, j = int(np.floor(rows.min())) - 4, int(np.floor(cols.min())) - 4; n, m = int(np.ceil(rows.max())) + 5 - i, int(np.ceil(cols.max())) + 5 - j; q = (c - j) % W; on = (r >= i) & (r < i + n) & (q < m)
    if not on.any(): on = np.zeros(len(r), bool); on[np.argmin((r - rows.mean()) ** 2 + (c - cols.mean()) ** 2)] = True
    which = np.full((n, m), -1); which[np.clip(r[on] - i, 0, n - 1), np.clip(q[on], 0, m - 1)] = np.flatnonzero(on); near = distance_transform_edt(which < 0, return_distances=False, return_indices=True); which = which[tuple(near)]      # the sea takes the numbers of the nearest land
    few = {k: v[which].astype('f4') for k, v in X.items() if k not in ('rock', 'form')}; soil = np.asarray(w.get('soil'))[r[which], c[which]] if w.has('soil') else np.zeros((n, m), int); patch = {k: (soil == k).astype('f4') for k in np.unique(soil) if k in FOOD}
    alone = Lock()
    def know(s):
        y, x = rows[s] - i, cols[s] - j; soft = lambda a, y, x: map_coordinates(a, [y, x], order=3, prefilter=False, mode='nearest').ravel().astype('f4'); out = {k: soft(v, y, x) for k, v in few.items()}
        place = lambda long, k: noise_at((cols[s].ravel() * CELL_).astype('f8'), (rows[s].ravel() * CELL_).astype('f8'), long, 900 + k, 5).reshape(y.shape)
        with alone: y, x = y + WAVER * place(500., 1), x + WAVER * place(500., 2)                 # numba may not be started from two threads at once
        cell = tuple(np.clip(np.round(a).astype(int), 0, b - 1).ravel() for a, b in ((y, n), (x, m)))
        out['rock'], out['form'] = (X[k][which[cell]] for k in ('rock', 'form')); return out, {k: soft(v, y, x) for k, v in patch.items()}
    return know


_last = {}
def _known(w):
    if w.name not in _last: _last.clear(); _last[w.name] = grounds(w)
    return _last[w.name]


if __name__ == '__main__': run(World(sys.argv[1] if len(sys.argv) > 1 else 'earth', *sys.argv[2:3]))
