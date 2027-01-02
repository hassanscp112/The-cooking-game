"""Real ground out of one spot of a world: 1 to 2 km at 1 m, with the world's own rivers, slopes, rock, soil and coast. How to use it, what was measured and what is missing: GROUND.md.

The way, in short:
 1. ground_spot    cuts the spot out of the fine ground of step 6 (cells of 36.5 m, each the mean of 4.9 km of the Earth) and lowers what no rock could hold (heights 1 : 8, lengths 1 : 134)
 2. ground_rivers  turns the cells where rivers run into lines with a width, a fall, bends and a flat valley floor. How deep they lie comes from how high the world's land stands around them
 3. grow           lets the land rise while brooks cut (stream power), soil creeps (Roering's law) and slopes slide, until the mean of every cell is the world's. Where a cell is too low it rises
                   faster, where it is too high slower. First on loose points 24, 12 and 6 m apart, because on a square table valleys run along its lines; then on a table of 2 m.
                   A stream of the world that turns out to lie on a slope or a ridge is given up (small) or digs itself in (big); the ground finds its own way for the small one
 4. finish         the small forms at 1 m: beds, banks, pools and steps, old river beds, ledges of hard rock, cliffs and beaches, the bed of lakes and sea, the unevenness of natural ground
 5. ground_top     lays soil and damp on it (the laws of step 7), if the world has heat and rain
 6. ground_squares keeps it and hands out the squares of 512 m that tools/art/lands builds from
The same spot with the same seed is always the same ground. Ground beside finished ground takes over its edge (beside=). Whole lands in pieces: ground_land.py."""
import json, os, sys, time
import numpy as np
from scipy import ndimage
import ground_flow as gf
from ground_mesh import Mesh, creep, flood, down as downhill

CELL = 146.0                       # m: a cell of the world in the game. 2048 of them are 584 squares of 512 m, once round the world. The fine ground of step 6 has cells of CELL / 4
UP = 1 / 8                         # heights in the game : heights of the Earth

ROCKS = {  # lc: how far streams lie apart comes from creep against cutting (m); steep: steepest slope (rise over run); hard: how slowly streams cut; rough: how uneven its ground is underfoot; bands: how different its layers are, thick: m
    1: dict(name='granite and gneiss', rough=2.1, lc=14, steep=1.1, hard=1.3, bands=.15, thick=40.), 2: dict(name='folded hard rock', rough=2.0, lc=9, steep=1.25, hard=1.3, bands=.5, thick=14.),
    3: dict(name='sandstone', rough=1.1, lc=10, steep=1.15, hard=1.0, bands=.8, thick=12.), 4: dict(name='limestone', rough=1.3, lc=16, steep=1.25, hard=1.2, bands=.7, thick=16.),
    5: dict(name='clay and shale', rough=0.7, lc=6, steep=.75, hard=.6, bands=.3, thick=8.), 6: dict(name='basalt', rough=1.3, lc=12, steep=1.2, hard=1.2, bands=.8, thick=18.),
    7: dict(name='young lava and ash', rough=1.1, lc=10, steep=.8, hard=.8, bands=.4, thick=10.), 8: dict(name='loose sediment', rough=0.7, lc=8, steep=.6, hard=.5, bands=.1, thick=10.), 9: dict(name='salt and gypsum', rough=0.8, lc=6, steep=.6, hard=.5, bands=.2, thick=10.)}
TH = .45                           # slope of a stream goes with its water to the power of minus this
START = 800., 5000.                # m2, where it is dry (less than 300 mm of rain a year) and where it is green (more than 800): a stream begins where its ground times the square of its slope is more than this.
                                   # Roots hold the soil: 5000 gives the smooth slopes of Pennsylvania and Vermont with one or two brooks, bare dry land is combed by gullies (Montgomery and Dietrich 1988, Melton 1957)
ROUND = .035, .16                  # 1/m: how sharp a ridge may be, in gentle land (slope under .2) and in steep mountains (over .7)
STAND = .6                         # the land between cells of the world may be this steep, in parts of the steepest slope its rock can hold; the sides of its valleys need the rest
CURVE = .08                        # 1/m: how round hilltops are when the ground rises 1 m a step


BENT = {}


class Spot:
    """What the world knows about one place: small tables of cells, row 0 in the north. x0, z0: the place of their corner in metres of the game"""
    def __init__(s, height, cell=CELL / 4, x0=0., z0=0., **more):
        s.cell = cell; s.h = np.asarray(height, 'f8'); s.ny, s.nx = s.h.shape; s.x0, s.z0 = x0, z0
        s.land = np.ones(s.h.shape, 'u1'); s.area = np.full(s.h.shape, cell * cell); s.down = np.full(s.h.shape, -1); s.rock = np.full(s.h.shape, 2, 'u1'); s.hard = np.full(s.h.shape, .5)
        s.sea = s.lake = np.zeros(s.h.shape, bool); s.level = s.mud = np.zeros(s.h.shape); s.rain = np.full(s.h.shape, 900.); s.run = np.full(s.h.shape, 1.7e-4); s.bend = 0.       # run: m3/s of the Earth for every m2 of the game, 300 mm a year
        for k, v in more.items(): setattr(s, k, np.asarray(v))

    def shift(s, x, z):
        """The world's valleys run along its square cells, straight north or east for hundreds of metres. So the whole net of cells is bent like a cloth, by up to half a cell of the world, and rivers, rock and heights with it: what the world says of the place c stands at c + shift. bend: 1, 0 leaves it straight"""
        return [s.bend * (50 * gf.noise_at(x, z, 400., 601 + k, 1) + 70 * gf.noise_at(x, z, 900., 611 + k, 1)) for k in (0, 1)] if s.bend else [0., 0.]

    def shifts(s, X, Z):
        """the same for a table"""
        if not s.bend: return 0., 0.
        key = (s.bend, float(X[0]), float(Z[0]), len(X), len(Z), float(X[1] - X[0]))
        if key not in BENT:
            while len(BENT) > 2: BENT.pop(next(iter(BENT)))
            BENT[key] = [s.bend * (50 * gf.noise(X[0], Z[0], len(Z), len(X), key[-1], 400., 601 + k, 1) + 70 * gf.noise(X[0], Z[0], len(Z), len(X), key[-1], 900., 611 + k, 1)) for k in (0, 1)]
        return BENT[key]

    def place(s, p):
        """where things stand that the world knows at the places p"""
        q = p.copy()
        for _ in range(16 if s.bend else 0): q = p + np.stack(s.shift(q[:, 0], q[:, 1]), 1)
        return q

    def cells(s, p):
        """rows and columns (as broken numbers, for map_coordinates) of places in the world's cells"""
        x, z = s.shift(p[:, 0], p[:, 1]); return [(p[:, 1] - z - s.z0) / s.cell - .5, (p[:, 0] - x - s.x0) / s.cell - .5]

    def still(s, field, noise):
        """sea and lakes: where water stands, and how high. field(a, order) gives a table of cells at the places asked for, noise(long, k) soft noise there. The cells' corners are rounded and the shore gets its small bays"""
        wet = s.sea | s.lake
        if not wet.any(): return None, 0.
        m = field(ndimage.gaussian_filter(wet * 1., .7), 1) + .16 * noise(70., 61) + .05 * noise(18., 62); i = ndimage.distance_transform_edt(~wet, return_distances=False, return_indices=True); return m > .5, field(s.level[tuple(i)], 0)

    def water_at(s, p, seed):
        """the level of sea or lake at places, nan on land: the same shore that the finished ground will have"""
        yx = s.cells(p); lie, level = s.still(lambda a, o: ndimage.map_coordinates(np.asarray(a, 'f8'), yx, order=o, mode='nearest'), lambda long, k: gf.noise_at(p[:, 0], p[:, 1], long, seed + k, 3)); return np.where(lie, level, np.nan)

    def stand(s, part=STAND):
        """lowers what no rock could hold; keeps the world's own heights as .told"""
        s.told = s.h.copy(); wet = s.sea | s.lake; s.h = no_steeper(np.where(wet, s.level, s.h), s.cell, part * ndimage.gaussian_filter(np.array([ROCKS[int(r)]['steep'] for r in s.rock.ravel()]).reshape(s.rock.shape), 2.)); s.h = np.where(wet, np.minimum(s.told, s.level - .5), s.h); return s

    def soft(s, a, X, Z, order=3):
        """a table of cells as a smooth field at places X (columns), Z (rows)"""
        x, z = s.shifts(X, Z); y, x = (Z[:, None] - z - s.z0) / s.cell - .5 + 0 * X[None], (X[None] - x - s.x0) / s.cell - .5 + 0 * Z[:, None]
        return ndimage.map_coordinates(np.asarray(a, 'f8'), [y, x], order=order, mode='nearest')


def no_steeper(h, cell, steep):
    """heights of cells lowered where the land between them would be steeper than that: shrunk 1 : 134 along and 1 : 8 up, high mountains are 17 times as steep as on the Earth, and no rock stands so"""
    h = h.copy(); far = np.array([[2 ** .5, 1, 2 ** .5], [1, 0, 1], [2 ** .5, 1, 2 ** .5]]) * cell
    for _ in range(200):
        g = h.copy()
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                if di or dj:
                    n = np.pad(h, 1, mode='edge')[1 + di:1 + di + h.shape[0], 1 + dj:1 + dj + h.shape[1]]; g = np.minimum(g, n + steep * far[di + 1, dj + 1])
        if np.abs(g - h).max() < 1e-6: break
        h = g
    return h


def smooth_means(s, rounds=12):
    """heights at the middles of cells such that the smooth field through them has the world's heights as means"""
    c = s.h.copy(); k = 5; q = (np.arange(k) + .5) / k - .5
    Y = (np.arange(s.ny)[:, None] + q).ravel(); X = (np.arange(s.nx)[:, None] + q).ravel(); yx = np.meshgrid(Y, X, indexing='ij')
    for _ in range(rounds): c += .8 * (s.h - ndimage.map_coordinates(c, yx, order=3, mode='nearest').reshape(s.ny, k, s.nx, k).mean((1, 3)))
    return c


def grow(s, box, margin=192., finest=2., seed=7, rivers=None, tell=print, knobs=None):
    """The ground between x0, z0 and x1, z1 (metres). Gives a dict of tables with a point every `finest` metres, margin included.
    First on loose points, coarse to fine, so that valleys find their places; then on a square table for the small forms."""
    kn = dict(th=TH, curve=CURVE, lc=.6, steep=1., rough=.5, jit=.8, loose=2., least_rise=-.25, start=1., patchy=.7, mesh=((24, 120, 1.), (12, 120, .8), (6, 80, .4)), table=((2, 30, .15), (1, 10, .05))); kn.update(knobs or {})
    x0, z0, x1, z1 = box[0] - margin, box[1] - margin, box[2] + margin, box[3] + margin; th, D1 = kn['th'], 1. / kn['curve']; N = s.h.size
    table = lambda k: np.array([(ROCKS[int(r)][k]) for r in s.rock.ravel()], 'f8').reshape(s.rock.shape)
    lc, steep, hard = table('lc') * kn['lc'], table('steep') * kn['steep'], table('hard'); c = smooth_means(s) if not kn['loose'] else ndimage.gaussian_filter(np.where(s.sea | s.lake, s.level, s.h), kn['loose'] * .7); rise = np.ones(s.h.shape); M = z = None
    number = lambda y, x: np.clip(np.floor(y + .5), 0, s.ny - 1).astype(int) * s.nx + np.clip(np.floor(x + .5), 0, s.nx - 1).astype(int); cells = lambda P: number(*s.cells(P)); squares = lambda X, Z: number((Z[:, None] - (d := s.shifts(X, Z))[1] - s.z0) / s.cell - .5, (X[None] - d[0] - s.x0) / s.cell - .5)
    begin = np.exp(np.interp(s.rain, (300., 800.), np.log(START)))
    yes = np.bincount(squares(np.arange(x0 + 2, x1, 4.), np.arange(z0 + 2, z1, 4.)).ravel(), minlength=N).reshape(s.h.shape) * 16 > .6 * s.cell ** 2; yes &= ~(s.sea | s.lake); sure = yes      # cells of which most lies on the table
    spread = ndimage.distance_transform_edt(~yes, return_distances=False, return_indices=True)

    def count(cell, weight, flat):                             # cells where a river's flat ground takes more than a quarter say nothing about the hills beside it
        nonlocal yes, spread
        yes = sure & ((np.bincount(cell, weight * flat, N) / np.maximum(np.bincount(cell, weight, N), 1e-9)).reshape(s.h.shape) < .25); yes = yes if yes.any() else sure; spread = ndimage.distance_transform_edt(~yes, return_distances=False, return_indices=True)

    def steer(z, cell, weight, dt):                            # the ground rises faster where it is lower than the world says
        nonlocal rise
        mean = (np.bincount(cell, z * weight, N) / np.maximum(np.bincount(cell, weight, N), 1e-9)).reshape(s.h.shape); miss = np.where(yes, s.h - mean, 0)
        err = miss if not kn['loose'] else ndimage.gaussian_filter(miss * yes, kn['loose']) / np.maximum(ndimage.gaussian_filter(yes * 1., kn['loose']), .2)
        rise = np.clip(rise + .08 * err, kn['least_rise'], kn.get('most', 12.))[tuple(spread)]
        return miss
    c4 = 4.; FX, FZ = np.arange(x0 - 80, x1 + 81, c4), np.arange(z0 - 80, z1 + 81, c4); floor = rivers.floor(FX, FZ, c4) if rivers is not None else None
    plan = [(d, steps, dt, False) for d, steps, dt in kn['mesh']]
    if rivers is not None: plan = [(24, 120, 1., True), (24, 60, 1., True), (24, 60, 1., True)] + plan
    for d, steps, dt, trial in plan:
        t0 = time.time(); old = M; M = Mesh(x0, z0, x1, z1, d, seed + int(d), rivers); P = M.p; yx = s.cells(P); at = lambda a, o=1: ndimage.map_coordinates(np.asarray(a, 'f8'), yx, order=o, mode='nearest')
        bump = lambda long, k, o=3: gf.noise_at(P[:, 0], P[:, 1], long, seed + k, o)
        if z is None: z = at(c, 3) + 4. * bump(90., 0)
        else: i = old.tri.find_simplex(P); i[i < 0] = 0; T = old.tri.transform[i]; b = np.einsum('ijk,ik->ij', T[:, :2], P - T[:, 2]); z = (z[old.tri.simplices[i]] * np.column_stack([b, 1 - b.sum(1)])).sum(1) + .03 * d * bump(2.5 * d, 3, 1)
        fixed = M.open.copy(); fixed[M.river] = True; base = at(c, 3); z[M.open] = base[M.open]
        if len(M.river): z[M.river] = M.rz
        lie, level = s.still(at, bump)
        if lie is not None: fixed |= lie; z = np.where(lie, level, z); base = np.where(lie, level, base)
        if floor and d < 20:                                   # the flat ground beside rivers stays as they have made it
            fz, fw, fe = (ndimage.map_coordinates(f, [(P[:, 1] - FZ[0]) / c4, (P[:, 0] - FX[0]) / c4], order=1, mode='nearest') for f in floor); flat = (fe < 1) & ~fixed & ~M.open; z = np.where(flat, fz + .008 * fe * fw, z); fixed |= flat; count(cells(P), M.own, flat)
        LC, ST = at(lc), at(steep) * (1 + .25 * bump(45., 9)); SP = kn['start'] * at(begin) * np.exp(kn['patchy'] * bump(110., 13)); K = D1 / LC ** (1 + 2 * th) * np.exp(kn['rough'] * bump(60., 5)) / at(hard); cell = cells(P); own = M.own; n = max(1, int(np.ceil(D1 * dt / d / d / .12)))
        for it in range(steps):
            f, order = flood(z, fixed, M.ptr, M.nb); to, far = downhill(f, fixed, M.ptr, M.nb, M.far); A = gf.gather(order, to, own); U = at(rise); z = z + .3 * np.maximum(f - z, 0)      # hollows without a way out fill up with what washes in
            z = gf.cut(z, order, to, far, A, U * dt, K * dt, th, ST, fixed, SP); z = creep(z, np.full(len(z), D1 * dt), own, ST, fixed, M.ptr, M.nb, M.far, M.w, n); miss = steer(z, cell, own, dt)
        feed = lambda: rivers.fed(P[M.river], A[M.river], (x0 + d, z0 + d, x1 - d, z1 - d), 2 * d)
        if trial:
            if len(M.river): feed()
            wrong = rivers.settle(lambda p: M.at(z, p), still=None if lie is None else lambda p: s.water_at(p, seed)); tell(f'{wrong} points of rivers did not lie in valleys, {len(rivers.p)} left; off the world by {np.sqrt((miss[yes] ** 2).mean()):.2f} m'); floor = rivers.floor(FX, FZ, c4); continue
        if rivers is not None and len(M.river) and d > 8: feed(); floor = rivers.floor(FX, FZ, c4)
        tell(f'{d:4.0f} m: {len(z)} points, {steps} steps, {time.time() - t0:5.1f} s, off the world by {np.sqrt((miss[yes] ** 2).mean()):.2f} m, rise {np.percentile(rise[yes], (10, 50, 90)).round(2)}')
    for dx, steps, dt in [t for t in kn['table'] if t[0] >= finest]:
        t0 = time.time(); X, Z = np.arange(x0, x1 + .01, dx), np.arange(z0, z1 + .01, dx); n, m = len(Z), len(X); z = M.to(z, X, Z) if M else up(z, n, m); M = None
        I, J = int(round(z0 / dx)), int(round(x0 / dx)); ox = (gf.dice(I, J, n, m, 1, seed + 11) - .5) * kn['jit']; oz = (gf.dice(I, J, n, m, 1, seed + 12) - .5) * kn['jit']
        z = z + .05 * dx * gf.noise(x0, z0, n, m, dx, 3 * dx, seed + 3, 1); cell = squares(X, Z).ravel(); one = np.ones(n * m); own = np.full((n, m), float(dx * dx))
        LC, ST = s.soft(lc, X, Z, 1), s.soft(steep, X, Z, 1) * (1 + .25 * gf.noise(x0, z0, n, m, dx, 45., seed + 9, 3)); SP = kn['start'] * s.soft(begin, X, Z, 1) * np.exp(kn['patchy'] * gf.noise(x0, z0, n, m, dx, 110., seed + 13, 3)); K = D1 / LC ** (1 + 2 * th) * np.exp(kn['rough'] * gf.noise(x0, z0, n, m, dx, 60., seed + 5, 3)) / s.soft(hard, X, Z, 1)
        fixed = np.zeros((n, m), bool); rivers is not None and rivers.lay(X, Z, dx, z, fixed); lie, level = s.still(lambda a, o: s.soft(a, X, Z, o), lambda long, k: gf.noise(x0, z0, n, m, dx, long, seed + k, 3))
        if lie is not None: fixed |= lie; z = np.where(lie, level, z)
        lines = fixed.copy(); wide = np.zeros((n, m))
        if rivers is not None: fz, fw, fe = rivers.floor(X, Z, dx); flat = (fe < 1) & ~fixed; z = np.where(flat, fz + .008 * fe * fw, z); fixed |= flat; wide = np.clip(1.5 - fe, 0, 1); count(cell, one, flat.ravel())
        k = max(1, int(np.ceil(D1 * dt / dx / dx / .04))); shut = fixed | edge(n, m); DD = np.full((n, m), D1 * dt); lean = ndimage.gaussian_filter(np.hypot(*np.gradient(ndimage.gaussian_filter(z, 10 / dx), dx)), 30 / dx); top = np.interp(lean, (.2, .7), ROUND)
        for it in range(steps):
            if it % 5 == 0 or it < 2: f, order = gf.flood(z, fixed); z = z + .5 * np.maximum(f - z, 0)
            else: f = z
            to, far = gf.down(f, fixed, ox, oz, dx); A = gf.gather(order, to, own)
            z = gf.cut(z, order, to, far, A, s.soft(rise, X, Z, 1) * dt, K * dt, th, ST, shut, SP); z = gf.creep(z, DD, dx, ST, fixed, k); z = gf.round_tops(z, top, fixed, dx, 6); miss = steer(z.ravel(), cell, one, dt)
        tell(f'{dx:4.0f} m: {n} x {m}, {steps} steps, {time.time() - t0:5.1f} s, off the world by {np.sqrt((miss[yes] ** 2).mean()):.2f} m, rise {np.percentile(rise[yes], (10, 50, 90)).round(2)}')
    fixed = lines; f, order = gf.flood(z, fixed); z = np.maximum(z, f)           # land without a way out fills up
    f, order = gf.flood(z, fixed); to, far = gf.down(f, fixed, ox, oz, dx); A = gf.gather(order, to, own)
    flow = gf.gather(order, to, own * s.soft(s.run, X, Z, 1)); return dict(z=z, area=A, flow=flow, to=to, fixed=fixed, floor=wide, rim=edge(n, m), jitter=np.stack([ox, oz], -1).reshape(-1, 2) * dx, X=X, Z=Z, dx=dx, rise=rise, miss=miss, seen=yes)


def rocks_at(s, X, Z, dx, seed):
    """which rock lies where: the borders of the world's cells waver"""
    n, m = len(Z), len(X); d = s.shifts(X, Z); i, j = ((np.broadcast_to(a, (n, m)) - d[1 - k] + 30 * gf.noise(X[0], Z[0], n, m, dx, 90., seed + 91 + k, 4) - o) / s.cell for k, (a, o) in enumerate(((Z[:, None], s.z0), (X[None], s.x0))))
    return s.rock[np.clip(i.astype(int), 0, s.ny - 1), np.clip(j.astype(int), 0, s.nx - 1)].astype('u1')


def finish(s, g, rivers, dx=1., seed=7, tell=print, knobs=None, beds=None, part=None, only=False):
    """the small forms, on a table with a point every dx metres. only: nothing but the beds of the brooks, which it gives back, settled for the whole land. Gives a dict of tables: z ground, water its level (nan: dry), flow m3/s of the Earth, soil m, bare rock 0 to 1, floor 0 to 1 (valley floor), rock"""
    from ground_bed import Bed, feet, layers, shore, uneven, soft_step
    kn = dict(brook=1.6, bands=.6, uneven=1.); kn.update(knobs or {}); t0 = time.time(); b = beds or Bed(rivers, s, g, seed, kn['brook'])
    if part is not None: g = window(g, part)                    # only this part of a big piece of ground: x0, z0, x1, z1, margin included
    k = int(round(g['dx'] / dx)); X, Z = np.arange(g['X'][0], g['X'][-1] + .01, dx), np.arange(g['Z'][0], g['Z'][-1] + .01, dx); n, m = len(Z), len(X)
    near = ndimage.gaussian_filter(ndimage.maximum_filter((g['fixed'] | (g['floor'] > .02)) * 1., int(14 / g['dx'])), 3.); z = g['z']; z = ndimage.gaussian_filter(z, .6) * (1 - near) + ndimage.gaussian_filter(z, 3.4 / g['dx']) * near      # beside fixed points the square table shows as teeth
    z = up(z, n, m) if k > 1 else z; table = lambda key: s.soft(ndimage.gaussian_filter(np.array([ROCKS[int(r)][key] for r in s.rock.ravel()], 'f8').reshape(s.rock.shape), 1.), X, Z, 1); steep = table('steep')
    lie, level = s.still(lambda a, o: s.soft(a, X, Z, o), lambda long, k: gf.noise(X[0], Z[0], n, m, dx, long, seed + k, 3)); lie = np.zeros((n, m), bool) if lie is None else lie
    z, ledge = layers(z, X, Z, dx, table('bands') * kn['bands'], table('thick'), 1., seed); fl = rivers.floor(X, Z, dx); z, floor = feet(z, *fl, steep, lie, dx); z, pond, plev = b.old(z, fl[0], floor, X, Z, dx, lie, seed); slope = np.hypot(*np.gradient(ndimage.gaussian_filter(z, 2 / dx), dx))
    beach = cliff = np.zeros((n, m))
    if lie.any():
        lev = np.where(lie, level, 0.); waves = s.soft(ndimage.gaussian_filter(s.sea * 1., .8) + .35 * ndimage.gaussian_filter(s.lake * 1., 1.), X, Z, 1); bed = np.maximum(s.soft(np.where(s.sea, -s.h, np.where(s.lake, s.level - s.h, 0)), X, Z, 1), 0) + .6
        z, beach, cliff = shore(z, lie, lev, np.clip(waves * 2, 0, 1), bed, s.soft(s.hard, X, Z, 1), s.soft(s.mud, X, Z, 1), X, Z, dx, seed); floor = np.where(lie, 0, floor)
    z = z + kn['uneven'] * table('rough') * uneven(X, Z, n, m, dx, seed, slope, np.maximum(floor, beach))
    if only: b.beds(z, X[0], Z[0], dx, lie, seed, only=True); return b
    dug = z; z, water, flow, far = b.beds(z, X[0], Z[0], dx, lie, seed); pond &= np.isnan(water) & (z < plev) & (dug - z < .05); lump, k = ndimage.label(pond); pond &= np.bincount(lump.ravel(), minlength=k + 1)[lump] * dx * dx > 60; water = np.where(lie, np.where(z < level, level, np.nan), np.where(pond, plev, water)).astype('f4')
    bare = np.clip(soft_step((slope / steep - .85) / .35) + .9 * ledge * soft_step((slope - .45) / .3), 0, 1); soil = np.clip(1.1 * (1 - slope / steep), .05, 1) * (1 - bare) + 1.5 * floor
    tell(f'small forms at {dx} m: {time.time() - t0:.1f} s, {len(b.p)} points of rivers and brooks'); return dict(z=z, water=water, flow=flow, bare=bare, soil=soil, floor=floor, rock=rocks_at(s, X, Z, dx, seed), lie=lie, beach=beach, cliff=cliff, bar=b.bar if len(b.p) else np.zeros((n, m)), X=X, Z=Z, dx=dx, bed=b)


def window(g, part):
    i, j = ((g[k] >= a - .01) & (g[k] <= b + .01) for k, a, b in (('Z', part[1], part[3]), ('X', part[0], part[2]))); q = np.ix_(i, j); return dict({k: g[k][q] for k in ('z', 'fixed', 'floor')}, X=g['X'][j], Z=g['Z'][i], dx=g['dx'])


def sunk(s, z, X, Z, seed):
    """far land as grow gives it has sea and lakes filled to the brim: this lays their beds below the water, and tells where water stands (its level, nan elsewhere)"""
    n, m = z.shape; dx = X[1] - X[0]; lie, level = s.still(lambda a, o: s.soft(a, X, Z, o), lambda long, k: gf.noise(X[0], Z[0], n, m, dx, long, seed + k, 3))
    if lie is None: return z, np.full(z.shape, np.nan, 'f4')
    bed = np.maximum(ndimage.gaussian_filter(s.soft(np.where(s.sea, -s.h, np.where(s.lake, s.level - s.h, 0)), X, Z, 1), 5), .6); return np.where(lie, level - .5 - bed * (1 - np.exp(-.07 * ndimage.distance_transform_edt(lie, sampling=dx) / bed)), z), np.where(lie, level, np.nan).astype('f4')


def up(z, n, m): return ndimage.map_coordinates(z, np.meshgrid(np.linspace(0, z.shape[0] - 1, n), np.linspace(0, z.shape[1] - 1, m), indexing='ij'), order=3, mode='nearest')
def edge(n, m): e = np.ones((n, m), bool); e[1:-1, 1:-1] = False; return e


def make(s, box, seed=7, dx=1., tell=print, knobs=None, made=(), far=True, on=None):
    """everything for one spot: rivers, ground, small forms, the far land round it. Gives the tables near and the far table (1025 x 1025, a point every 4 m)"""
    from ground_rivers import Rivers
    from ground_squares import beside
    from ground_top import TOP, dress
    kn = dict(knobs or {}); least, drop = kn.pop('least', 20000.), kn.pop('drop', 1.); small = {k: kn.pop(k) for k in ('brook', 'bands', 'uneven') if k in kn}; new = lambda: Rivers(s, seed, least, water=getattr(s, 'water', None), drop=drop)
    R = new(); g = grow(s, box, finest=2., seed=seed, rivers=R, tell=tell, knobs=kn); f = finish(s, g, R, dx, seed, tell, small); f = beside(f, box, made)
    if on: f = beside(dress(*on, f, seed), box, made, which=TOP)      # on: world, row, column, for soil and damp
    if not far: return f, None
    cx, cz = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2; R = new(); w = grow(s, (cx - 2048, cz - 2048, cx + 2048, cz + 2048), 64., finest=4., seed=seed, rivers=R, tell=lambda t: None, knobs=kn | dict(mesh=((24, 120, 1.), (12, 60, .8)), table=((4, 12, .2),))); k = 16; h = w['z'][k:-k, k:-k]
    t = np.linspace(-2048, 2048, 1025); i, j = (cz + t - f['Z'][0]) / dx, (cx + t - f['X'][0]) / dx; near = ndimage.map_coordinates(ndimage.gaussian_filter(f['z'], 1.2 / dx), np.meshgrid(i, j, indexing='ij'), order=1, mode='nearest')
    d = np.maximum(np.maximum(box[0] - cx - t, t - box[2] + cx), 0)[None] + np.maximum(np.maximum(box[1] - cz - t, t - box[3] + cz), 0)[:, None]; u = np.clip(1 - d / 150., 0, 1); h, wet = sunk(s, h, t + cx, t + cz, seed); return f, dict(z=h * (1 - u) + near * u, water=wet)


def main(a):
    """python3 ground.py WORLD ROW COL [n=3] [seed=7] [to=FOLDER] [beside=FOLDER,FOLDER] [pictures=1]      row and column of grid f; n x n squares of 512 m"""
    from world import World, MINE
    import ground_spot as gs, ground_squares as gq
    o = dict(x.split('=') for x in a if '=' in x); name, row, col = [x for x in a if '=' not in x][:3]; row, col, n, seed = int(row), int(col), int(o.get('n', 3)), int(o.get('seed', 7)); to = o.get('to', f'{MINE}/{name}/ground/{row}_{col}'); t0 = time.time()
    w = World(name); s, box = gs.of_world(w, row, col, n); f, far = make(s, box, seed, on=(w, row, col), made=[x for x in o.get('beside', '').split(',') if x]); gq.save(to, f, far, dict(world=name, row=row, col=col, n=n, seed=seed, dx=f['dx'], margin=box[0] - float(f['X'][0]), box=box, square=[int(box[0] // 512), int(box[1] // 512)], rocks={k: v['name'] for k, v in ROCKS.items()}))
    print(f'{to}: {time.time() - t0:.0f} s')
    if o.get('pictures', '1') == '1':
        import ground_look as gl; gl.sheet(s, f, far, box, to)


if __name__ == '__main__': main(sys.argv[1:])
