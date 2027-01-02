"""Looks through a finished world for anything that reads as a cross or a plus from above, which must never be in the game (firm rule).

    python3 crosses.py world16 [FOLDER]      lists every suspicious shape and lays picture sheets of them into FOLDER (default: crosses/ beside the world's own layers)
    python3 crosses.py test                  hides 80 crosses in seas and on coasts and tells how many it finds
In a program: finds = crosses.look(World('world16')); each is a dict: what, score 0 to 1, row, col (grid f), arm (cells of grid f), view ('map': as the flat map of the game shows it, 'globe': as the globe does)

What it looks at: land, sea, lakes, ice, ranges, every kind of land (biome), groups of them, our own lands (kind), rock and soil on the 20 km grid; coast, lakes and meeting rivers on the 5 km ground. Arms from 1.5 cells to 110 (a continent).
How: from every spot in the middle of something it looks along a ring of 72 directions. Four separate arms that reach the ring, about a quarter turn apart and with open gaps between them, are a find. Shapes are smoothed a little at every size, and gaps
between islands are bridged, so that ragged or broken crosses count as well. Patches of a few cells are looked at cell by cell (no_cross.py). It gives ten false alarms rather than miss one: a person or Claude has to look at the sheets and decide. Score .7 and more first."""
import multiprocessing, os, sys
import numpy as np
from scipy.ndimage import binary_closing, distance_transform_edt, gaussian_filter, label, map_coordinates, maximum_filter, zoom
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import *
import no_cross

K = 72                                                  # directions of the ring
ARMS = (2.3, 3, 4.2, 6, 8.5, 12, 17, 24, 34, 48, 68, 96)     # cells
LEAST = .4                                              # fainter finds are not told
WRAP = dict(mode=('nearest', 'wrap'))
CODES = ('above', 'rock:', 'soil:', 'kind:')
GROUPS = {'woods': (1, 2, 3, 4, 5, 6, 14), 'dry land': (12, 13), 'grass': (7, 8, 9, 10), 'cold land': (11, 15)}


def find(mask, arms=ARMS, views=('map', 'globe'), least=LEAST, bridge=True, thin=.7):
    """[(score, row, column, arm, view)] for a map of yes and no that goes round the world"""
    out = []; h0, w0 = mask.shape
    for s0 in arms:
        k = max(1, int(s0 // 12)); m0 = mask[:h0 // k * k, :w0 // k * k].reshape(h0 // k, k, w0 // k, k).mean((1, 3)) if k > 1 else mask.astype('f4'); s = s0 / k; h, w = m0.shape      # big shapes on a coarser map
        ways = [gaussian_filter(m0.astype('f4'), .09 * s, **WRAP) if s > 4 else m0.astype('f4')]
        if bridge:
            n = int(round(max(1, .16 * s))); p = np.pad(m0 > .5, ((n, n), (n + 1, n + 1)), mode='wrap'); p[:n] = p[-n:] = False; y, x = np.mgrid[-n:n + 1, -n:n + 1]; ways.append(binary_closing(p, np.hypot(y, x) <= n + .3)[n:-n, n + 1:-n - 1].astype('f4'))
        for m in ways:
            on = m > .5; d = distance_transform_edt(np.pad(on, ((1, 1), (60, 60)), mode='wrap') & np.pad(np.ones((h, w), bool), ((1, 1), (60, 60)), constant_values=((False, False), (True, True))))[1:-1, 60:-60]
            core = maximum_filter((d >= maximum_filter(d, 3, **WRAP) - .05) & on, 3, **WRAP); r, c = np.nonzero(core & on & (d < thin * s)); lat = 90 - (r + .5) * 180 / h; near = np.abs(lat) < 78; r, c, lat = r[near], c[near], lat[near]
            for v in views:
                for lo in range(0, len(r), 60000): out += [(a, (y + .5) * k - .5, (x + .5) * k - .5, s0, v) for a, y, x in _ring(m, r[lo:lo + 60000], c[lo:lo + 60000], s, lat[lo:lo + 60000], v == 'globe') if a >= least]
    out.sort(reverse=True); keep = []
    for o in out:
        if all(np.hypot(o[1] - q[1], (o[2] - q[2] + w0 / 2) % w0 - w0 / 2) > .6 * max(o[3], q[3]) or max(o[3], q[3]) > 2.5 * min(o[3], q[3]) for q in keep): keep.append(o)
        if len(keep) >= 400: break
    return keep


def _ring(m, r, c, s, lat, globe):
    if not len(r): return []
    t = np.arange(K) * 2 * np.pi / K; wide = 1 / np.cos(np.radians(lat)) if globe else np.ones(len(r)); w = m.shape[1]; wider = lambda a: a | np.roll(a, 1, 1) | np.roll(a, -1, 1)
    at = lambda far: map_coordinates(m, [(r[:, None] - far * s * np.sin(t)).ravel(), ((c[:, None] + far * s * np.cos(t) * wide[:, None]) % w).ravel()], order=1, mode='nearest').reshape(len(r), K) > .5
    a92, a75, a55, a35 = at(.92), at(.75), wider(wider(at(.55))), wider(wider(at(.35))); best = {}
    for ring in (a92 & wider(a75) & a55 & a35, a75 & a55 & a35, at(1.1) & wider(a92) & wider(wider(a75)) & a55 & a35):
        for a, i, j, mid, row in _four(ring, r, c):
            a *= _fit(m, i, j, s, mid, wide[row])
            if a > best.get((i, j), 0): best[i, j] = a
    return [(round(a, 2), i, j) for (i, j), a in best.items()]


_x = np.linspace(-1.5, 1.5, 31); _V, _U = np.meshgrid(-_x, _x, indexing='ij'); _IN = np.hypot(_U, _V) <= 1.5; _U, _V = _U[_IN], _V[_IN]


def _fit(m, r, c, s, mid, wide):
    """0 to 1: how well a drawn cross with these four arms covers what is there, half an arm further than its own end included (share of both together that they have in common: .4 and less is nothing, .75 is all). An arm may run on, like a stem"""
    on = map_coordinates(m, [r - s * _V, (c + s * _U * wide) % m.shape[1]], order=1, mode='nearest') > .5; t = np.radians(mid); along = _U[:, None] * np.cos(t) + _V[:, None] * np.sin(t); aside = np.where(along > 0, np.abs(-_U[:, None] * np.sin(t) + _V[:, None] * np.cos(t)), 9.); arm = aside.argmin(1); k = np.arange(len(arm)); off, along = np.minimum(aside[k, arm], np.hypot(_U, _V)), along[k, arm]; best = 0.
    for b in (.1, .15, .21, .28, .36):
        bar = off <= b; tip = bar & (along > 1.05); runs = np.array([on[tip & (arm == a)].mean() > .5 if (tip & (arm == a)).any() else False for a in range(4)]); drawn = bar & (~tip | runs[arm]); best = max(best, (on & drawn).sum() / max((on | drawn).sum(), 1))
    return float(np.clip((best - .4) / .35, 0, 1))


def _four(ring, r, c):
    """which rings have four arms, and how much they look like a cross"""
    up = ring & ~np.roll(ring, 1, 1); got = []
    for i in np.nonzero(up.sum(1) == 4)[0]:
        a = np.nonzero(up[i])[0]; b = np.nonzero(ring[i] & ~np.roll(ring[i], -1))[0]; b = np.array([b[b >= x][0] if (b >= x).any() else b[0] + K for x in a]); long = (b - a + 1) * 360 / K; mid = (a + b) / 2 * 360 / K; step = np.diff(np.append(mid, mid[0] + 360)); gap = step - (long + np.roll(long, -1)) / 2
        skew = np.abs(step - 90).max(); thick = long.max(); score = np.clip(1.25 - skew / 45, 0, 1) * np.clip(1.4 - thick / 90, 0, 1) * np.clip(gap.min() / 25, 0, 1)
        if score > 0: got.append((float(score), int(r[i]), int(c[i]), mid, i))
    return got


def tiny(mask, most=60):
    """patches of up to `most` cells in which arms of one, two or three cells meet: too small for the ring"""
    lab, _ = label(mask); size = np.bincount(lab.ravel()); out = []
    for r, c, k in no_cross.find(mask):
        n = size[lab[r, c]]
        if n <= most: out.append((round(float(min(1, .5 + .5 * 3 * k * k / n * 5 / 3)), 2), r + (k - 1) / 2, c + (k - 1) / 2, 1.5 * k))
    return sorted(out, reverse=True)


def rivers(more, least=60.):
    """places on the fine ground where four streams meet crosswise"""
    q = np.where(more['sea'] | (more['lake'] % 3 > 0), 0, more['q']); out = []
    for least, arms in ((least, (5, 8)), (600., (8, 13, 20))):
        on = q > least; near = maximum_filter(on, 3, **WRAP).astype('f4'); r, c = np.nonzero(on); n = sum(np.roll(np.roll(on, i, 0), j, 1)[r, c].astype(int) for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j); r, c = r[n > 2], c[n > 2]
        for s in arms:
            for lo in range(0, len(r), 60000): out += [(a, y, x, s) for a, y, x in _ring(near, r[lo:lo + 60000], c[lo:lo + 60000], s, 90 - (r[lo:lo + 60000] + .5) * 180 / q.shape[0], False) if a > .6]
    out.sort(reverse=True); keep = []
    for o in out:
        if all(np.hypot(o[1] - p[1], o[2] - p[2]) > 1.2 * max(o[3], p[3]) for p in keep): keep.append(o)
    return keep


def maps(w):
    """{name: map of yes and no}, {name: fine map}"""
    land = np.asarray(w.get('land')); top = np.asarray(w.get('peaks') if w.has('peaks') else w.get('height')); see = {'land': land > 0, 'sea': land == 0}
    for m in (1000, 2000, 3000, 4500): see[f'above {m} m'] = (land > 0) & (top > m)
    if w.has('lake'): see['lake'] = np.isin(w.get('lake'), (1, 2)) | (land == 2)
    if w.has('glacier'): see['ice'] = np.asarray(w.get('glacier')) > 20
    if w.has('biome'):
        b = np.asarray(w.get('biome')); see |= {n: np.isin(b, g) & (land > 0) for n, g in GROUPS.items()}
        from steps.s8_life import BIOMES
        see |= {(v if isinstance(v, str) else v[0]): b == k for k, v in BIOMES.items()}
    from steps.s2_mountains import NAMES; from steps.s7_kinds import SOILS; from steps.s8_kinds import KINDS
    for layer, names in (('rock', NAMES), ('soil', SOILS), ('kind', KINDS)):
        if w.has(layer): a = np.asarray(w.get(layer)); see |= {f'{layer}: {v if isinstance(v, str) else v[layer == 'soil']}': (a == k) & (land > 0) for k, v in names.items() if (a == k).any()}
    p = w._where('fine_more', '.npz'); more = dict(np.load(p)) if p else {}
    return see, ({'small land': ~more['sea'].astype(bool), 'small water': more['sea'].astype(bool), 'small lake': more['lake'] % 3 > 0} if 'sea' in more else {}), more


_MAPS = {}


def _one(key):
    """all finds in one map"""
    small, n = key; m = _MAPS[key]
    if small: big = [(a, round((r + .5) / 4 - .5, 2), round((c + .5) / 4 - .5, 2), s / 4, v) for a, r, c, s, v in find(m, (3, 4, 6, 9), bridge=n != 'small water') + [(*o, 'map') for o in tiny(m)]]
    else: big = [(a, round(r, 1), round(c, 1), s, v) for a, r, c, s, v in find(m, *((ARMS[:8], ('map',)) if n.startswith(CODES[1:]) else (ARMS, ('map', 'globe'))), bridge=n in ('land', 'lake', 'ice') or n.startswith('above'), least=LEAST if n in ('land', 'sea', 'lake', 'ice') else .7 if n.startswith(CODES) else .55) + [(*o, 'map') for o in tiny(m)]]
    return [dict(what=n, score=a, row=r, col=c, arm=s, view=v) for a, r, c, s, v in big]


def look(w, tell=print):
    see, fine, more = maps(w); _MAPS.clear(); _MAPS.update({(0, n): m for n, m in see.items()} | {(1, n): m for n, m in fine.items()}); out = []
    with multiprocessing.get_context('fork').Pool(min(4, os.cpu_count())) as p:
        for a in p.imap_unordered(_one, sorted(_MAPS, key=lambda k: -k[0]), chunksize=1): out += a
    if 'q' in more: out += [dict(what='rivers', score=a, row=round((r + .5) / 4 - .5, 2), col=round((c + .5) / 4 - .5, 2), arm=s / 4, view='map') for a, r, c, s in rivers(more)[:40]]
    out.sort(key=lambda o: -o['score']); keep = []
    for o in out:
        if all(o['what'].split()[-1] != p['what'].split()[-1] or np.hypot(o['row'] - p['row'], o['col'] - p['col']) > .7 * max(o['arm'], p['arm']) or max(o['arm'], p['arm']) > 2.5 * min(o['arm'], p['arm']) for p in keep): keep.append(o)
    return sorted(keep, key=lambda o: (o['what'] in GROUPS or o['what'].startswith(('above', 'rivers')) or o['what'] not in ('land', 'sea', 'lake', 'ice', 'small land', 'small water', 'small lake'), -o['score']))      # coasts and water first


def sheets(w, finds, folder, each=40, size=330):
    """close pictures of all finds as the map shows them, the best first"""
    from PIL import Image, ImageDraw
    os.makedirs(folder, exist_ok=True); [os.remove(f'{folder}/{f}') for f in os.listdir(folder) if f.startswith(w.name + '_') and f.endswith('.png')]; see, fine, more = maps(w); land, top = np.asarray(w.get('land')), np.asarray(w.get('peaks') if w.has('peaks') else w.get('height')); sea = more.get('sea', zoom(land == 0, 4, order=0)).astype(bool); T = []
    q = more.get('q'); q = None if q is None else q * ~sea; lakes = fine.get('small lake'); big = None
    for o in finds:
        k = max(2.6 * o['arm'], 2.5); t = (np.arange(size) + .5) / size * 2 * k - k; wide = 1 / np.cos(np.radians(90 - (o['row'] + .5) * 180 / H)) if o['view'] == 'globe' else 1; fy, fx = o['row'] + .5 + t, o['col'] + .5 + t * wide; y, x = np.clip(fy.astype(int), 0, H - 1), np.floor(fx).astype(int) % W; Y, X = np.clip((fy * 4).astype(int), 0, 4 * H - 1), np.floor(fx * 4).astype(int) % (4 * W); cut, sharp = (lambda m: m[y][:, x]), (lambda m: m[Y][:, X])
        P = cut(top); im = np.full((size, size, 3), (125, 145, 85), 'u1'); im[P > 1000] = (170, 155, 100); im[P > 2000] = (195, 160, 115); im[P > 3000] = (220, 200, 170); im[P > 4500] = (240, 235, 225)
        if o['what'] in see and o['what'] not in ('land', 'sea', 'lake') and not o['what'].startswith('above'): im[:] = (150, 150, 140); im[cut(see[o['what']])] = (215, 120, 40) if o['what'] != 'ice' else (250, 250, 255)
        if lakes is not None: im[sharp(lakes)] = (70, 130, 190)
        if q is not None and (o['what'] == 'rivers' or k < 14): im[sharp(q) > (60 if k < 8 else 300)] = (50, 100, 190)
        im[sharp(sea)] = (22, 40, 75); I = Image.fromarray(im); D = ImageDraw.Draw(I); D.rectangle((0, 0, size, 15), fill=(0, 0, 0)); D.text((3, 2), f"{o['what']} {o['score']}  {o['row']:.0f},{o['col']:.0f}  arm {o['arm']:.1f} {o['view'] if o['view'] == 'globe' else ''}", fill='yellow'); D.rectangle((0, 0, size - 1, size - 1), outline=(0, 0, 0)); T.append(np.asarray(I))
    names = []
    for i in range(0, len(T), each): a = T[i:i + each]; a += [a[0] * 0] * (-len(a) % 8); names.append(f'{folder}/{w.name}_{i // each + 1}.png'); Image.fromarray(np.concatenate([np.concatenate(a[j:j + 8], 1) for j in range(0, len(a), 8)], 0)).save(names[-1])
    return names


def test(n=80, seed=3):
    r = np.random.default_rng(seed); m = gaussian_filter(r.standard_normal((H, W)), 30, mode='wrap'); m = m / m.std() + .35 * (lambda a: a / a.std())(gaussian_filter(r.standard_normal((H, W)), 4, mode='wrap')) > 1.1; y, x = np.mgrid[0:H, 0:W]; wob = gaussian_filter(r.standard_normal((2, H, W)), (0, 4, 4)); wob /= wob.std(); put = []
    while len(put) < n:
        R, C = int(r.integers(170, 854)), int(r.integers(100, 1948)); s = float(r.choice([3, 4, 6, 9, 14, 22, 35])); b = np.s_[max(R - int(2 * s) - 2, 0):R + int(2 * s) + 3, C - int(2 * s) - 2:C + int(2 * s) + 3]
        if m[b].mean() > .3 or any(np.hypot(R - p[0], C - p[1]) < 2.5 * (s + p[2]) for p in put): continue
        wd = max(s * r.uniform(.13, .33), .6); t = r.uniform(0, np.pi / 2); lean = np.radians(r.uniform(-12, 12)); long = r.uniform(1, 1.8); u, v = x[b] - C + wob[0][b] * s * .07, R - y[b] + wob[1][b] * s * .07; i, j = u * np.cos(t) + v * np.sin(t), -u * np.sin(t + lean) + v * np.cos(t + lean); m[b] |= ((abs(i) < s * 1.05) & (abs(j) < wd)) | ((j < s * 1.05) & (j > -s * long) & (abs(i) < wd)); put.append((R, C, s, round(wd / s, 2)))
    f = find(m); hit = [max([q[0] for q in f if np.hypot(p[0] - q[1], p[1] - q[2]) < p[2]] or [0]) for p in put]; print(f'{sum(h > 0 for h in hit)} of {n} found, {sum(h >= .7 for h in hit)} of them with .7 or more; {len(f)} finds in all; missed (row, column, arm, half width to arm):', [p for p, h in zip(put, hit) if not h])


if __name__ == '__main__':
    if sys.argv[1] == 'test': test(); sys.exit()
    w = World(sys.argv[1]); f = look(w); folder = sys.argv[2] if len(sys.argv) > 2 else f'{MINE}/{w.name}/crosses'
    for o in f: print(f"{o['score']:.2f}  {o['what']:22s} row {o['row']:6.1f}  column {o['col']:6.1f}  arm {o['arm']:5.1f}  {o['view']}")
    print(f'{w.name}: {len(f)} places to look at, {sum(o["score"] >= .7 for o in f)} with .7 or more'); print('\n'.join(sheets(w, f, folder)))
