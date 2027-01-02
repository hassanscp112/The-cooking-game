"""Where ground.py gets its spot from: a world of ours, a place of the real Earth at the game's scale (made from the public height tiles), or a table of true heights."""
import io, os, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from scipy import ndimage
from ground import CELL, ROCKS, UP, Spot, no_steeper
import ground_rivers as gr
from world import World, H, W, ROUND, SHARED

F = CELL / 4                                                    # a fine cell of step 6 in the game, 4.9 km of the Earth
ALONG = ROUND * 1000 / W / CELL                                 # metres of the Earth in a metre of the game: 134
PAD = 64                                                        # fine cells around the spot that are only looked at, so that rivers come in with their water
TILES = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png'


def squares(x, z, n):
    """the n x n squares of 512 m around a place: number of the first one (x, z)"""
    return int(round(x / 512 - n / 2)), int(round(z / 512 - n / 2))


def _spread(h, n): return ndimage.maximum_filter(h, n) - ndimage.minimum_filter(h, n)


def _narrow(h, sea, lake):
    """arms of the sea and lakes one cell wide are too narrow to keep their shape when their corners are rounded: they become broad rivers that stand as high as the water they belong to. A small pond all by itself is only the river that runs through it. Gives h, sea, lake, and where the broad ones are"""
    n, k = ndimage.label(sea); size = np.bincount(n.ravel(), minlength=k + 1); edge = np.zeros(k + 1, bool); edge[np.concatenate([n[0], n[-1], n[:, 0], n[:, -1]])] = True; inside = (~edge & (size < 60))[n] & sea      # bits of sea that lie in the land
    sea = sea & ~inside; lake = lake | (inside & (size[n] >= 12)); river = inside & (size[n] < 12); h = np.where(river, .1, h)
    wet = sea | lake; thin = wet & (ndimage.gaussian_filter(wet * 1., .7) < .6)
    for _ in range(8):                                          # what is left of an arm when its tip is gone, until only water stays that the finished shore will show as water
        more = wet & ~thin & (ndimage.gaussian_filter((wet & ~thin) * 1., .7) < .52)
        if not more.any(): break
        thin |= more
    n, k = ndimage.label(wet, np.ones((3, 3))); alone = ndimage.maximum(~thin & wet, n, np.arange(k + 1)) if k else np.zeros(1)
    return np.where(thin & sea, .1, h), sea & ~thin, lake & ~thin, thin & (np.asarray(alone)[n] > 0) | river


def _own(run, h, q_rim=None):
    """m3/s every fine cell brings: run in mm a year"""
    return np.maximum(run, 0) * (F * ALONG) ** 2 / 1000 / 31.557e6


def _finish(h, own, sea, lake, x0, z0, **more):
    """rivers out of heights and water. h in metres of the game"""
    from ground_flow import flood
    f, _ = flood(np.where(sea, -1., h).astype('f8'), sea.copy()); level = np.where(sea, 0., np.where(lake, f, -1e9))
    down, q = gr.drain(np.where(sea, -1., h), own, sea); area = gr.drain(np.where(sea, -1., h), np.full(h.shape, F * F), sea)[1]
    return Spot(h, F, x0, z0, down=down, water=q, area=area, run=own / F ** 2, sea=sea, lake=lake, level=level, **more).stand()


def of_world(w, row, col, n=3, at=None):
    """A spot of n x n squares around cell (row, col) of grid f. Gives the spot and its box. at: the number of its first square instead"""
    sx, sz = at or squares((col + .5) * CELL, (row + .5) * CELL, n); i0, j0 = int(sz * 512 // F) - PAD, int(sx * 512 // F) - PAD; k = int(np.ceil(n * 512 / F)) + 2 * PAD + 1
    I, J = np.clip(np.arange(i0, i0 + k), 0, 4 * H - 1), np.arange(j0, j0 + k) % (4 * W); pick = lambda a: np.asarray(a)[I][:, J]; coarse = lambda a: np.asarray(a)[I // 4][:, J // 4]
    fine = w.fine(); more = w._where('fine_more', '.npz'); more = dict(np.load(more)) if more else {}
    if fine is None: fine = ndimage.zoom(w.get('height'), 4, order=1)
    h = pick(fine).astype('f8') * UP; sea = pick(more['sea']) > 0 if 'sea' in more else coarse(w.get('land')) == 0; lake = (pick(more['lake']) % 3 > 0) if 'lake' in more else coarse(w.get('land')) == 2
    h = np.where(sea, np.minimum(h, -.4), np.maximum(h, .15)); h, sea, lake, thin = _narrow(h, sea, lake); own = np.full(h.shape, F * F)
    soft = lambda name, d: ndimage.zoom(coarse(w.get(name))[::4, ::4].astype('f8'), 4, order=1)[:k, :k] if False else (coarse(w.get(name)).astype('f8') if w.has(name) else np.full(h.shape, d))
    q = pick(more['q']).astype('f8') if 'q' in more else coarse(w.get('flow')).astype('f8') if w.has('flow') else None
    route = h - .0 if q is None else h - 1.5 * np.log10(1 + np.maximum(q, 0))                          # water keeps to where the world's rivers run
    down, a = gr.drain(np.where(sea, -50., route), own, sea); q = a / F ** 2 * .3 if q is None else q
    if thin.any():                                              # what comes down to them goes on through them
        q = np.where(thin, np.maximum(q, 150.), q).ravel(); d = down.ravel()
        for c in np.argsort(a.ravel()):
            if d[c] >= 0 and thin.ravel()[d[c]]: q[d[c]] = max(q[d[c]], q[c])
        q = q.reshape(h.shape)
    from ground_flow import flood, noise_at
    X, Z = (a.ravel() for a in np.meshgrid((np.arange(j0, j0 + k) + .5) * F, (np.arange(i0, i0 + k) + .5) * F)); x, z = (a + 120 * noise_at(X, Z, 800., 501 + o, 2) + 50 * noise_at(X, Z, 220., 511 + o, 3) for o, a in enumerate((X, Z))); there = lambda name: np.asarray(w.get(name))[np.clip((z / CELL).astype(int), 0, H - 1), np.floor(x / CELL).astype(int) % W].reshape(h.shape)      # no border between two rocks is a straight line
    f, _ = flood(np.where(sea, -1., h), sea.copy()); s = Spot(h, F, j0 * F, i0 * F, down=down, area=a, water=q, sea=sea, lake=lake, level=np.where(sea, 0., np.where(lake, f, -1e9)), rock=np.maximum(there('rock'), 1) if w.has('rock') else np.full(h.shape, 2), hard=there('hard').astype('f8') if w.has('hard') else np.full(h.shape, .5), rain=coarse(np.asarray(w.get('rain')).sum(0)) if w.has('rain') else np.full(h.shape, 900.), relief=np.maximum(soft('peaks', 0) - soft('valley', 0), 0) * UP if w.has('peaks') else 1. * _spread(h, 4)).stand()
    s.bend = 1.; return s, (sx * 512., sz * 512., (sx + n) * 512., (sz + n) * 512.)


def tiles(lat, lon, half, zoom, n, cache=os.path.expanduser('~/.cache/worlds/tiles')):
    """Real heights, n x n points over 2 * half km around a place, north on top, true in shape (as seen straight from above)"""
    os.makedirs(cache, exist_ok=True); t = (np.arange(n) + .5) / n * 2 * half - half; x, y = np.meshgrid(t, -t); R = 6371.; r = np.hypot(x, y); c = np.maximum(r, 1e-9) / R; a = np.radians(lat)
    la = np.arcsin(np.cos(c) * np.sin(a) + y / np.maximum(r, 1e-9) * np.sin(c) * np.cos(a)); lo = np.radians(lon) + np.arctan2(x * np.sin(c), np.maximum(r, 1e-9) * np.cos(a) * np.cos(c) - y * np.sin(a) * np.sin(c))
    N = 2 ** zoom; px = (np.degrees(lo) / 360 + .5) * N * 256 - .5; py = (1 - np.arcsinh(np.tan(la)) / np.pi) / 2 * N * 256 - .5
    i0, i1, j0, j1 = int(py.min() // 256), int(py.max() // 256) + 1, int(px.min() // 256), int(px.max() // 256) + 1
    def get(ij):
        p = f'{cache}/{zoom}_{ij[1]}_{ij[0]}.png'
        if not os.path.exists(p): b = urllib.request.urlopen(TILES % (zoom, ij[1] % N, ij[0]), timeout=60).read(); open(p, 'wb').write(b)
        b = np.asarray(Image.open(p).convert('RGB')).astype('f4'); return ij, b[..., 0] * 256 + b[..., 1] + b[..., 2] / 256 - 32768
    big = np.zeros(((i1 - i0 + 1) * 256, (j1 - j0 + 1) * 256), 'f4')
    with ThreadPoolExecutor(16) as pool:
        for (i, j), b in pool.map(get, [(i, j) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1)]): big[(i - i0) * 256:(i - i0 + 1) * 256, (j - j0) * 256:(j - j0 + 1) * 256] = b
    return ndimage.map_coordinates(big, [py - i0 * 256, px - j0 * 256], order=1, mode='nearest')


def of_earth(row, col, n=3, truth=None):
    """A place of the real Earth shrunk as our world is: 134 : 1 along, 8 : 1 up. truth: metres of the game between points of a second table, with what really is there, to compare"""
    w = World('earth', 'real'); lat, lon = 90 - (row + .5) * 180 / H, (col + .5) * 360 / W - 180; sx, sz = squares((col + .5) * CELL, (row + .5) * CELL, n); cx, cz = (sx + n / 2) * 512, (sz + n / 2) * 512
    k = int(np.ceil(n * 512 / F)) + 2 * PAD; k += k % 2; sub = 5; z = tiles(lat, lon, k * F * ALONG / 2000, 7, k * sub); rel = (ndimage.maximum_filter(z, 4 * sub) - ndimage.minimum_filter(z, 4 * sub)).reshape(k, sub, k, sub).mean((1, 3)) * UP; z = z.reshape(k, sub, k, sub).mean((1, 3))
    x0, z0 = cx - k * F / 2, cz - k * F / 2; at = lambda a: a[np.clip(row + np.round((np.arange(k) - k / 2 + .5) / 4).astype(int), 0, H - 1)][:, (col + np.round((np.arange(k) - k / 2 + .5) / 4 / np.cos(np.radians(lat))).astype(int)) % W]
    run = np.maximum(at(w.get('rain').sum(0)) - at(w.get('evap').astype('f4').sum(0)), 30.); sea = (at(w.get('land')) == 0) & (z < 1); rock = SHARED + '/../offers/mountains/earth/rock.npy'; rock = at(np.load(rock)) if os.path.exists(rock) else np.full((k, k), 2)
    h = np.where(sea, np.minimum(z * UP, -.4), np.maximum(z * UP, .15)); own = _own(run, h); s = _finish(h.astype('f8'), own, sea, np.zeros_like(sea), x0, z0, rock=np.maximum(rock, 1), relief=rel); box = (sx * 512., sz * 512., (sx + n) * 512., (sz + n) * 512.)
    if truth is None: return s, box
    m = int(n * 512 / truth); zoom = 10 if truth * ALONG < 300 else 8; return s, box, tiles(lat, lon, n * 512 * ALONG / 2000, zoom, m) * UP
