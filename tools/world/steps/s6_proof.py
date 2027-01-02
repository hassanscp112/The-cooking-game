"""Numbers that real rivers have, asked of any world this step has made:   python3 steps/s6_proof.py world4   (or earth, mirror)

1. Hack: the longest river of a basin grows with the basin's area to the power .55 to .6 on the Earth
2. rivers fall less the more ground they drain: slope goes with area to the power -.3 to -.6
3. how much water runs off (the Earth: about 270 mm a year), how much land drains to no sea (the Earth: 18 % without the ice)
4. summits: how high the carved ground stands over the bare mountains it was made of
5. water never climbs, and no river runs in a ring
6. only for the Earth: the 23 great rivers of places.json, where they run and what they carry"""
import json, os, sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.dirname(os.path.dirname(os.path.abspath(__file__)))]
import numpy as np
from world import *
import s6_flow as flow


def network(w):
    """Hack's law and slope against area, out of the layers flow, down, valley."""
    down, low, land = w.get('down').ravel(), w.get('valley').ravel(), w.get('land').ravel() > 0; cell, ew = w.cell(); area = np.repeat(w.area(), W) * land; n = np.arange(len(down)); order = flow.from_ends(down)
    dc = np.abs(down % W - n % W); far = np.where(down >= 0, np.hypot((down // W - n // W) * cell, np.minimum(dc, W - dc) * np.asarray(ew)[n // W]), 0); big = flow.gather(area, down, order); long = np.zeros(len(down))
    for c in order[::-1]:
        if down[c] >= 0 and land[c]: long[down[c]] = max(long[down[c]], long[c] + far[c])
    end = land & ((down < 0) | ~land[np.maximum(down, 0)]) & (big > 3e3); a, b = np.polyfit(np.log(big[end]), np.log(np.maximum(long[end], 1)), 1)
    fall = np.where(far > 0, (low - low[np.maximum(down, 0)]) / np.maximum(far, 1) / 1000, 0); k = land & (fall > 0) & (w.flat | (np.abs(np.repeat(lats(H), W)) < 60)); e = 10 ** np.arange(3, 6.6, .5)
    mean = [fall[k & (big > x) & (big <= y)].mean() for x, y in zip(e, e[1:])]; s = np.polyfit(np.log(np.sqrt(e[:-1] * e[1:])), np.log(mean), 1)[0]
    root = flow.roots(down, order); inland = land & land[root]
    print(f'  longest river = {np.exp(b):.2f} * area^{a:.3f} (real: 1.4 * area^.55 to .6), slope = area^{s:.2f} (real: -.3 to -.6), {end.sum()} basins'); print(f'  land without a way to the sea {100 * area[inland].sum() / area.sum():.0f} % (Earth 18)')


def ground(w):
    """Runoff, summits, water that climbs."""
    land = w.get('land') > 0; A = w.area()[:, None] * land
    if w.has('runoff'): print(f"  runoff {(w.get('runoff').sum(0) * A).sum() / A.sum():.0f} mm a year (Earth about 270)")
    p = f'{MINE}/{w.name}/fine.npy'
    if not w.has('raw') or not os.path.exists(p): return
    z = np.load(p); raw = w.get('raw'); more = np.load(p.replace('fine', 'fine_more').replace('npy', 'npz')); down, level, sea = (more[n].ravel() for n in ('down', 'level', 'sea')); flow.from_ends(down)            # stops if there is a ring
    print(f"  highest ground {raw.max():.0f} m bare, {z.max():.0f} m carved; mean of land {raw[raw > 0].mean():.0f} and {z[z > 0].mean():.0f} m"); i = np.nonzero((down >= 0) & (sea == 0))[0]; up = z.ravel()[down[i]] - np.maximum(z.ravel()[i], level[i])
    print(f'  water climbs more than 3 m in {(up > 3).sum()} of {len(i)} cells of 5 km')


def rivers(w, r=5):
    """The great rivers of the Earth."""
    q = w.get('flow'); near = []
    for p in json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'places.json')))['rivers']:
        i, j, k = int((90 - p['lat']) / 180 * H), int(((-p['lon'] if w.name == 'mirror' else p['lon']) + 180) / 360 * W), int(r / max(np.cos(np.radians(p['lat'])), .3)); x = q[i - r:i + r + 1][:, np.arange(j - k, j + k + 1) % W].max() / p['flow']
        near.append((p['lon'] < -30, x)); print(f"   {p['name']:28} x {x:.2f}")
    for n, west in (('Americas (tuned on)', True), ('the rest (never seen)', False)): x = np.array([b for a, b in near if a == west]); print(f'  {n}: {(np.abs(np.log(np.maximum(x, 1e-3))) < np.log(1.5)).sum()} of {len(x)} rivers carry what they carry within a factor 1.5')


if __name__ == '__main__':
    for name in sys.argv[1:]:
        w = World(name, 'real' if name in ('earth', 'mirror') else 'mine') if name in ('earth', 'mirror') else World(name); print(name); network(w); ground(w)
        if name in ('earth', 'mirror'): rivers(w)
