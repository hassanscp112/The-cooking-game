"""The way a horse with a cart would take over made ground, and what one meets on it. Made to judge the ground from the road, not to build roads.

    python3 ground_way.py LAND [from=x,z to=x,z] [pictures=12]     LAND: a folder of ground_land.py (pieces) or of ground.py. x, z in metres from the north-west corner

Without from and to it takes the longest good way between two sides of the land. It writes way.png (the land with the way), way.json and way_1.png ...: what a walker sees along it, 1.7 m above the ground.

A cart's rules (a loaded farm cart behind one horse): easy up to 6 in 100, work up to 12, not more than 18 along the way; it tips over when the ground leans more than 25 in 100 sideways, unless the way is cut into the slope; water up to .5 m deep is a ford, deeper water needs a bridge; wet meadow slows it down."""
import glob, heapq, json, os, sys
import numpy as np
from numba import njit
from scipy import ndimage
from ground_squares import Made

CELL = 4                                                        # m, the table on which the way is looked for
GO = 1.8                                                        # m/s, a horse walking with a cart
STEPS = np.array([(a, b) for a in range(-3, 4) for b in range(-3, 4) if (a or b) and np.gcd(abs(a), abs(b)) == 1], np.int64)


def land(folder):
    """all pieces as one table with a point every metre: z, water, damp, bare, flow"""
    G = [Made(os.path.dirname(p)) for p in sorted(glob.glob(f'{folder}/*_*/ground.json'))] or [Made(folder)]; x0 = min(g.told['box'][0] for g in G); z0 = min(g.told['box'][1] for g in G); w, h = int(max(g.told['box'][2] for g in G) - x0), int(max(g.told['box'][3] for g in G) - z0)
    f = {}
    for g in G:
        m = int(g.margin); x, z = int(g.told['box'][0] - x0), int(g.told['box'][1] - z0); a, b = int(g.high * 512), int(g.wide * 512)
        for k in ('z', 'water', 'flow', 'bare', 'damp'):
            if k in g.t: f.setdefault(k, np.zeros((h, w), 'f4'))[z:z + a, x:x + b] = g.table(k)[m:m + a, m:m + b]
        g.memory.clear()
    return dict(f, dx=1., X=np.arange(w) * 1., Z=np.arange(h) * 1.)


@njit(cache=True)
def _cost(z, side, deep, damp, i, j, a, b, cell):
    """seconds from cell i, j to a, b"""
    l = np.hypot(a - i, b - j) * cell; s = abs(z[a, b] - z[i, j]) / l; ux, uz = (b - j) * cell / l, (a - i) * cell / l; lean = abs(-uz * side[0, a, b] + ux * side[1, a, b])
    k = 1 + (s / .07) ** 2
    if s > .12: k += 60 * (s - .12) / .06
    if s > .18: k += 400
    if lean > .10: k += ((lean - .10) / .12) ** 2
    if lean > .45: k += 60
    d = deep[a, b]
    if d > .05: k += 6
    if d > .5: k += 80
    if d > 2.5: k += 400
    return l / 1.8 * (k + 1.2 * max(damp[a, b] - .6, 0) / .4)


@njit(cache=True)
def _walk(z, side, deep, damp, steps, start, cell):
    n, m = z.shape; t = np.full((n, m), np.inf); back = np.full((n, m), -1, np.int64); heap = [(0., start[0] * m + start[1])]; t[start[0], start[1]] = 0
    while heap:
        u, p = heapq.heappop(heap); i, j = p // m, p % m
        if u > t[i, j]: continue
        for k in range(len(steps)):
            a, b = i + steps[k, 0], j + steps[k, 1]
            if a < 0 or b < 0 or a >= n or b >= m: continue
            v = u + _cost(z, side, deep, damp, i, j, a, b, cell)
            if v < t[a, b]: t[a, b] = v; back[a, b] = p; heapq.heappush(heap, (v, a * m + b))
    return t, back


def rough(f):
    """the tables of the search: heights as a made way would smooth them, lean, depth of water, damp"""
    k = CELL; cut = lambda a: a[:len(a) // k * k, :a.shape[1] // k * k].reshape(len(a) // k, k, -1, k); z = ndimage.gaussian_filter(cut(f['z']).mean((1, 3)).astype('f8'), 1.); gz, gx = np.gradient(ndimage.gaussian_filter(z, 1.), k)
    deep = np.where(np.isfinite(f['water']), f['water'] - f['z'], 0).clip(0); return z, np.stack([gx, gz]), cut(deep).max((1, 3)).astype('f8'), cut(f['damp'] if 'damp' in f else np.zeros_like(f['z'])).mean((1, 3)).astype('f8')


def find(f, a=None, b=None):
    """the way from a to b (x, z in m), a row of points every CELL metres or so"""
    r = rough(f); n, m = r[0].shape; cell = lambda p: (int(np.clip(p[1] / CELL, 0, n - 1)), int(np.clip(p[0] / CELL, 0, m - 1))); good = (r[2] < .02) & (np.hypot(*r[1]) < .12)
    if a is None:
        mid = np.zeros((n, m), bool); mid[n // 4:-n // 4, m // 4:-m // 4] = True; d = ndimage.distance_transform_edt(good) * mid; t, _ = _walk(*r, STEPS, np.array(np.unravel_index(d.argmax(), d.shape)), CELL); edge = np.zeros((n, m), bool); edge[3, 3:-3] = edge[-4, 3:-3] = edge[3:-3, 3] = edge[3:-3, -4] = True; e = np.argwhere(edge & good); q = t[e[:, 0], e[:, 1]]; e, q = e[np.argsort(q, kind='stable')], np.sort(q); e = e[q < np.median(q)]
        far = lambda p: e[np.argmax(np.hypot(*(e - p).T) - .002 * t[e[:, 0], e[:, 1]])]; A = far(e[0]); B = far(A)
    else: A, B = np.array(cell(a)), np.array(cell(b))
    t, back = _walk(*r, STEPS, A, CELL); p = B[0] * m + B[1]; way = []
    while p >= 0: way.append((p % m * CELL + CELL / 2, p // m * CELL + CELL / 2)); p = back[p // m, p % m]
    return np.array(way[::-1]), float(t[B[0], B[1]]), r, t


def told(f, way, r):
    """what one meets: slope along and across in parts of 100, fords, deep water, wet meadow"""
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]; s = np.arange(0, l[-1], 2.); p = np.stack([np.interp(s, l, ndimage.gaussian_filter1d(way[:, k], 1.5, mode='nearest')) for k in (0, 1)], 1); at = lambda a, o=1, c=1.: ndimage.map_coordinates(a, [p[:, 1] / c, p[:, 0] / c], order=o, mode='nearest'); z = at(f['z']); zz = at(r[0], 1, CELL); g = np.gradient(zz, 2.); d = np.gradient(p, axis=0); d /= np.hypot(*d.T)[:, None] + 1e-9; lean = np.abs(-d[:, 1] * at(r[1][0], 1, CELL) + d[:, 0] * at(r[1][1], 1, CELL)); deep = np.nan_to_num(at(np.nan_to_num(f['water'] - f['z'], nan=0), 0)).clip(0); lab, k = ndimage.label(deep > .03); fords = [dict(at=round(float(s[lab == i + 1].mean())), wide=int((lab == i + 1).sum() * 2), deep=(h := round(float(deep[lab == i + 1].max()), 2)), how='ford' if h < .6 else 'bridge') for i in range(k)]
    damp = at(f['damp']) if 'damp' in f else np.zeros(len(s)); return p, dict(metres=round(float(l[-1])), straight=round(float(np.hypot(*(way[-1] - way[0])))), up=round(float(np.clip(np.diff(zz), 0, None).sum()), 1), down=round(float(-np.clip(np.diff(zz), None, 0).sum()), 1), slope={q: round(float(np.percentile(np.abs(g), q)), 3) for q in (50, 90, 99, 100)}, lean={q: round(float(np.percentile(lean, q)), 3) for q in (50, 90, 99)}, over_12=round(float((np.abs(g) > .12).mean()), 3), over_18=round(float((np.abs(g) > .18).mean()), 3), wet=round(float((damp > .8).mean()), 3), water=fords, bumps=round(float(np.std(z - ndimage.gaussian_filter1d(z, 5))), 3)), zz


def main(a):
    from ground_look import colours, picture, view
    from PIL import Image, ImageDraw
    o = dict(x.split('=') for x in a if '=' in x); folder = [x for x in a if '=' not in x][0]; to = o.get('into', folder); os.makedirs(to, exist_ok=True); f = land(folder); p = [tuple(map(float, o[k].split(','))) if k in o else None for k in ('from', 'to')]; way, secs, r, t = find(f, *p); line, said, zz = told(f, way, r); dry = r[2] < .5; said['seconds'] = round(secs); said['land_a_cart_reaches'] = round(float(((t < 9e3) & dry).sum() / dry.sum()), 3); print(json.dumps(said))
    c = colours(dict({k: v[::2, ::2] for k, v in f.items() if getattr(v, 'ndim', 0) == 2}, dx=2.)); im = picture(np.moveaxis(c[0], 0, -1)); ImageDraw.Draw(im).line([tuple(q / 2) for q in line], fill=(190, 60, 30), width=5); many = int(o.get('pictures', 12)); wet = [max(w['at'] - w['wide'] / 2 - 14, 0) / 2 / len(line) for w in sorted(said['water'], key=lambda w: -w['wide'])[:many // 3]]; at = np.sort(np.r_[np.linspace(.01, .97, many - len(wet)), wet]); D = ImageDraw.Draw(im); said['seen_from'] = []
    for i, u in enumerate(at):
        k = int(u * len(line)); e = line[k]; q = line[min(k + 20, len(line) - 1)] if k + 20 < len(line) else e + (e - line[k - 20]); q = e + (q - e) / np.hypot(*(q - e)) * 60; x0, z0 = np.clip(e - 1400, 0, None).astype(int); w = np.s_[z0:int(e[1]) + 1400, x0:int(e[0]) + 1400]; g = {n: v[w] for n, v in f.items() if getattr(v, 'ndim', 0) == 2}; g.update(dx=1., X=f['X'][w[1]], Z=f['Z'][w[0]]); view(g, e, q, fov=70, over=1, far=1900., size=(1280, 720)).save(f'{to}/way_{i + 1}.png'); D.ellipse([*(e / 2 - 9), *(e / 2 + 9)], fill=(240, 220, 120)); D.text(tuple(e / 2 + 12), str(i + 1), fill=(255, 255, 255), font_size=44); said['seen_from'].append([round(float(v)) for v in e])
    im.save(f'{to}/way.png'); json.dump(said, open(f'{to}/way.json', 'w'), indent=1)


if __name__ == '__main__': main(sys.argv[1:])
