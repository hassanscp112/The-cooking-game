"""Helper of s7_soil: soil, damp, sun and the rest for ground that ground.py has made out of the map.

    from steps.s7_piece import lay, land
    land('FOLDER')        a whole finished land (ground_land.py): lays soil and damp over all its pieces anew and saves them; the ground itself stays as it is. 5 to 10 minutes for 13 x 13 squares. From the shell: python3 -m steps.s7_piece FOLDER [to=OTHER_FOLDER] [hands=2]. hands: how many things at a time; left out, as many as there are processors. It takes up to 9 GB, a little less with hands=1, and stops at the start if there is less. It says 'laid over N pieces' at the end: if that line is missing, the soils are the old ones
    t = lay(w, row, col, f['z'], f['dx'], water=f['water'], bare=f['bare'], depth=f['soil'], floor=f['floor'], X=f['X'], Z=f['Z'], rock=f['rock'])      one piece. f: what ground.finish gives (margin included). With a folder: m = Made(folder), m.table('z') and so on
    t['kind']       u1, which soil (numbers and names in s7_kinds.SOILS, WR is water)
    t['damp']       0 to 1, water in reach of roots, mean of the months when things grow           t['lack']    mm a year that plants lack
    t['sun']        1 is as much as open flat ground gets in those months, .3 deep shade           t['heat']    C of the skin of bare ground at one o'clock in the warmest month
    t['cold']       K that a hollow is colder at dawn                                              t['wind']    m/s at 2 m, mean of the year
    t['deep']       m of loose ground over the rock                                                t['above']   m above the nearest water
All tables are as big as z. The laws are worked out every `step` metres (4: a land of 1 km takes about half a minute) and laid smoothly over the finer ground; the soil's borders are roughened so that no squares show.
A land of 13 squares is 45 cells of the map wide, 900 km of the Earth. So every spot gets the climate and the mixture of soils of its own place (X, Z: where the rows and columns lie in the world, m). Until 2027-01-02 a piece took those of its middle, and the soils changed along ruler-straight lines where two pieces met.
Water, shade and cold air don't stop at a piece's edge either, so for a land `land` is better than piece by piece.
colours(t): red, green, blue of the bare ground (0 to 1, as the eye sees it), darker where it is damp, the rock's own colour left to whoever paints the rock."""
import glob, json, os, sys, time
from concurrent.futures import ThreadPoolExecutor
from threading import Lock
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from ground_flow import noise
from steps.s7_kinds import CODE, SOILS
from steps.s7_slopes import Ground, climate_at
from steps.s7_soil import soil_on

CELL = 146.           # m of the game that a cell of the world is wide (ground.CELL)
DARK = .45            # how much darker soaked earth is than dry earth (Lobell and Asner 2002: a third to a half)
HIGH = 8.             # m of the Earth in one metre up of the game (ground.UP)
ROUGH = 5.            # m: how far the soils' borders waver
ALONE = Lock()        # numba may not be started from two threads at once
NEEDS = 8.            # GB of memory that the laws take for a land of 13 x 13 squares, one thread at a time
EACH = 1.3            # GB of memory that one piece of 1921 x 1921 points takes while it is laid
ROUND = 1000.         # m of far land round a land that still throw shade on it and send it water


def free():
    """GB of memory that nobody uses"""
    try: return next(int(l.split()[1]) for l in open('/proc/meminfo') if l.startswith('MemAvailable')) / 2 ** 20
    except (OSError, StopIteration): return 99.           # not Linux: nobody knows


def laws(w, z, cell, X, Z, wet=None, floor=None, rock=None, high=HIGH, hands=None):
    """the tables on a coarse grid. X, Z: where its columns and rows lie in the world, m; wet: True where water lies"""
    at = np.meshgrid(np.asarray(Z, 'f8') / CELL - .5, np.asarray(X, 'f8') / CELL - .5, indexing='ij'); g = Ground(z, cell, climate_at(w, *at), water=wet)
    g.lift = ((g.c['up'] - g.z * high) * 6e-3).astype('f4')        # a hill of the game stands for one eight times as high, and is as cold on top
    with ThreadPoolExecutor(hands or os.cpu_count()) as ex: list(ex.map(g._day, range(12)))      # the sun of twelve months, the longest part, on all processors
    warm = [float(t.mean()) for t in g.T]; hot = int(np.argmax(warm)); grows = [np.clip((t - 4) / 2, 0, 1) + (1e-3 if m == hot else 0) for m, t in enumerate(g.T)]; much = sum(grows); mean = lambda f: sum(f(m) * grows[m] for m in range(12)) / much
    t = dict(damp=mean(g.damp), lack=g.lack, sun=mean(g.share), heat=g.warm(hot, 13, 1.), cold=g.cold_air(hot), wind=sum(g.windy(m) for m in range(12)) / 12, deep=g.deep, above=g.above); t = {k: np.asarray(np.broadcast_to(v, g.z.shape), 'f4') for k, v in t.items()}
    t['kind'] = soil_on(w, None, None, g, floor=floor, at=at, rock=rock, hands=hands); return t


def fine(t, x0, z0, cell, X, Z, water=None, bare=None, depth=None, seed=7):
    """coarse tables (first point at x0, z0) laid over the fine points X, Z. The borders waver by noise that belongs to places, so pieces fit together"""
    dx = float(X[1] - X[0]); i, j = np.meshgrid((np.asarray(Z, 'f8') - z0) / cell, (np.asarray(X, 'f8') - x0) / cell, indexing='ij'); out = {a: map_coordinates(b, [i, j], order=1, mode='nearest') for a, b in t.items() if a != 'kind'}
    for k, a in enumerate((i, j)):
        for long in (30., 8.):
            with ALONE: a += noise(float(X[0]), float(Z[0]), len(Z), len(X), dx, long, seed + 40 + 7 * k + int(long), 2) * ROUGH * (long / 30) ** .7 * 1.5 / cell
    kind = t['kind']; out['kind'] = map_coordinates(kind, [i, j], order=0, mode='nearest')
    if water is not None:                                     # the fine table knows the shore better
        dry = ~water & (out['kind'] == CODE['WR']); bank = _banks(kind); out['kind'][dry] = bank[tuple(np.clip(np.round(a[dry]).astype(int), 0, n - 1) for a, n in zip((i, j), kind.shape))]; out['kind'][water] = CODE['WR']
    if depth is not None: out['deep'] = np.minimum(out['deep'], np.maximum(depth, .02) * 2)
    if bare is not None: out['deep'] = out['deep'] * (1 - np.clip(bare, 0, 1))
    return out


def lay(w, row, col, z, dx=1., water=None, bare=None, depth=None, floor=None, step=4., seed=7, high=HIGH, X=None, Z=None, rock=None):
    """tables for a piece of ground. water: its level, nan where dry (or True where water lies); bare: 0 to 1 rock showing; depth: m of loose ground as the maker of the ground has it; floor: 0 to 1 flat ground laid by a river; X, Z: where its columns and rows lie in the world, m (else the middle lies in the middle of row, col); rock: codes of the rock below (0 where not known)"""
    z = np.asarray(z, 'f4'); k = max(1, int(round(step / dx))); n, m = (-(-s // k) for s in z.shape); wet = None if water is None else (np.asarray(water) if np.asarray(water).dtype == bool else np.isfinite(water))
    X = (col + .5) * CELL + (np.arange(z.shape[1]) - (z.shape[1] - 1) / 2) * dx if X is None else np.asarray(X, 'f8'); Z = (row + .5) * CELL + (np.arange(z.shape[0]) - (z.shape[0] - 1) / 2) * dx if Z is None else np.asarray(Z, 'f8')
    few = lambda a: np.pad(np.asarray(a, 'f4'), ((0, n * k - z.shape[0]), (0, m * k - z.shape[1])), mode='edge').reshape(n, k, m, k).mean((1, 3)); mid = (k - 1) / 2 * dx; x, y = X[0] + mid + np.arange(m) * k * dx, Z[0] + mid + np.arange(n) * k * dx
    t = laws(w, few(z), dx * k, x, y, None if wet is None or not wet.any() else few(wet) > .25, None if floor is None else few(floor), None if rock is None else np.pad(np.asarray(rock), ((0, n * k - z.shape[0]), (0, m * k - z.shape[1])), mode='edge')[k // 2::k, k // 2::k], high)
    return fine(t, x[0], y[0], dx * k, X, Z, wet, bare, depth, seed)


def _banks(kind):
    """the nearest dry soil for every spot: what lies on a bank where the coarse table says water"""
    wet = kind == CODE['WR']; return kind if not wet.any() else np.full_like(kind, CODE['FL']) if wet.all() else kind[tuple(distance_transform_edt(wet, return_distances=False, return_indices=True))]


def land(folder, to=None, w=None, tell=print, hands=None):
    """soil and damp for all pieces of a finished land at once. to: another folder for the new tables (the pieces with everything else as it was)"""
    if free() < (NEEDS if hands == 1 else NEEDS + 1): raise MemoryError(f'laying the soils takes up to {NEEDS + 1:.0f} GB ({NEEDS:.0f} with hands=1), only {free():.1f} GB are free. Nothing was changed: {folder} still has its old soils')      # else the system kills the program in the middle without a word
    from ground_squares import Made
    from ground_top import TOP
    from world import World
    t0 = time.time(); F = np.load(f'{folder}/far.npz'); pieces = {os.path.basename(os.path.dirname(p)): Made(os.path.dirname(p)) for p in sorted(glob.glob(f'{folder}/*_*/ground.json'))}; told = [g.told for g in pieces.values()]; w = w or World(told[0]['world'])
    box = [f(t['box'][i] for t in told) for i, f in enumerate((min, min, max, max))]; keep = lambda a, lo, hi: (a > lo - ROUND) & (a < hi + ROUND); r, c = keep(F['Z'], box[1], box[3]), keep(F['X'], box[0], box[2]); X, Z = F['X'][c].astype('f8'), F['Z'][r].astype('f8'); z = F['z'][r][:, c].astype('f4'); wet = np.isfinite(F['water'][r][:, c]); step = float(X[1] - X[0])
    floor, rock = np.full(z.shape, np.nan, 'f4'), np.zeros(z.shape, 'u1')
    for g in pieces.values():                                 # inside the land the pieces know better
        b, m = g.told['box'], int(g.margin); i, j = np.flatnonzero((Z >= b[1]) & (Z < b[3])), np.flatnonzero((X >= b[0]) & (X < b[2])); s = np.ix_((m + np.round((Z[i] - b[1]) / g.dx)).astype(int), (m + np.round((X[j] - b[0]) / g.dx)).astype(int)); d = np.ix_(i, j)
        floor[d], rock[d] = g.table('floor')[s], g.table('rock')[s]; water = np.isfinite(g.table('water')).astype('f4'); wet[d] = sum(water[s[0] + p, s[1] + q] for p in (-1, 0, 1) for q in (-1, 0, 1)) > 2
        i, j = np.flatnonzero((Z >= b[1] - m + 4) & (Z < b[3] + m - 4)), np.flatnonzero((X >= b[0] - m + 4) & (X < b[2] + m - 4)); d = np.ix_(i, j); s = np.ix_((m + np.round((Z[i] - b[1]) / g.dx)).astype(int), (m + np.round((X[j] - b[0]) / g.dx)).astype(int)); off = np.maximum(np.maximum(box[0] - X[j], X[j] - box[2] + step), 0)[None] + np.maximum(np.maximum(box[1] - Z[i], Z[i] - box[3] + step), 0)[:, None]
        u = np.where(off > 0, np.clip(1 - off / (m - 8), 0, 1), 0); z[d] = z[d] * (1 - u) + gaussian_filter(g.table('z'), 1.2)[s] * u; wet[d] = np.where(u > .5, water[s] > 0, wet[d]); g.memory.clear()      # beyond the land's edge far land and the outer pieces' margins turn into each other, without a ledge
    tell(f'{folder}: {z.shape[0]} x {z.shape[1]} points, {time.time() - t0:.0f} s'); t = laws(w, z, step, X, Z, wet, floor, rock, hands=hands); tell(f'the laws: {time.time() - t0:.0f} s')
    def over(one):
        name, g = one; b, n, m = g.told['box'], *g.table('z').shape; water = np.isfinite(g.table('water')); new = fine(t, X[0], Z[0], step, b[0] - g.margin + np.arange(m) * g.dx, b[1] - g.margin + np.arange(n) * g.dx, water, g.table('bare'), g.table('soil'), g.told['seed'])
        a = {k: g.t[k] for k in g.t.files} | {k: (np.round(new[k], 1) if v == 'f2' else np.clip(np.round(new[k] * much), 0, 255)).astype(v) for k, (v, much) in TOP.items()}; to_ = f'{to or folder}/{name}'; g.t.close(); g.memory.clear()
        os.makedirs(to_, exist_ok=True); np.savez_compressed(f'{to_}/new.npz', **a); os.replace(f'{to_}/new.npz', f'{to_}/ground.npz'); json.dump(g.told, open(f'{to_}/ground.json', 'w'), indent=1)
    many = hands or int(np.clip((free() - 1) / EACH, 1, os.cpu_count())); tell(f'{many} pieces at a time, {free():.1f} GB free')
    with ThreadPoolExecutor(many) as ex: list(ex.map(over, pieces.items()))
    tell(f'laid over {len(pieces)} pieces: {time.time() - t0:.0f} s'); return t, X, Z


def colours(t):
    """colour of the bare ground, 0 to 1"""
    look = np.zeros((256, 3), 'f4')
    for c, s in SOILS.items(): look[c] = [int(s[2].lstrip('#')[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = look[t['kind']]; wet = np.clip((t['damp'] - .5) / .5, 0, 1); return c * (1 - DARK * wet[..., None] ** 2)


if __name__ == '__main__': a = dict(x.split('=', 1) for x in sys.argv[2:]); land(sys.argv[1], a.get('to'), hands=int(a.get('hands', 0)) or None)
