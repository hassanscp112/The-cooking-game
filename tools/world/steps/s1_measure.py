"""The shape of a world in numbers, the same for the Earth and for ours:   python3 -m steps.s1_measure world5 world7 ...   (from tools/world; the Earth's own numbers lie in s1_earth.json)
Everything is measured on the globe, on cells of 25 km, so the Earth and our worlds are treated alike. West (the Americas) is for tuning, east for the proof."""
import json, os, sys
import numpy as np
from .s1_globe import Globe

G = 256


def slope(x, y): return np.polyfit(np.log(x), np.log(y), 1)[0]


def coast(g, land, ds, dl, part=None):
    """How rough the coasts are: the ground within r km of the coast grows like r ** (2 - D). D is 1 for a smooth line, 1.25 for Britain. Also its length at a ruler of 50 km."""
    part = np.ones(g.N, bool) if part is None else part; d = np.where(land, ds, dl)[part] - g.cell / 2; r = np.array([38, 64, 102, 153, 204.])
    a = np.array([(d < k).sum() for k in r]) * g.area; return 2 - slope(r, a), a[1] / (2 * r[1])


def hull(x):
    """Share of its convex hull (on the globe) that a landmass fills."""
    from scipy.spatial import ConvexHull, Delaunay
    c = x.mean(0); c /= np.linalg.norm(c); a = np.cross(c, [0, 0, 1.] if abs(c[2]) < .9 else [1., 0, 0]); a /= np.linalg.norm(a); b = np.cross(c, a)
    d = np.clip(x @ c, -.999, 1); k = np.sqrt(2 / (1 + d)); p = np.stack([k * (x @ a), k * (x @ b)], 1)                       # equal areas
    return len(x) / (ConvexHull(p).volume / (4 * np.pi / (12 * G * G)))


def numbers(height, crust=None, age=None, part=None, shelf=-200.):
    """height on the cells of Globe(256). part: only this half of the world (a mask)."""
    g = Globe(G); a = g.area / 1e6; part = np.ones(g.N, bool) if part is None else part; land = height > 0; o = {}
    o['land, % of the surface'] = 100 * land[part].mean()
    o['shelf to 200 m, % of the surface'] = 100 * ((height <= 0) & (height > shelf))[part].mean()
    if crust is not None: o['continental crust, % of the surface'] = 100 * (crust > 0)[part].mean(); o['crust under water, %'] = 100 * (~land)[part & (crust > 0)].mean()
    lab, size = g.parts(land); size = size / 1e6; mid = np.array([part[lab == i].mean() > .5 for i in range(min(len(size), 400))]); big = [i for i in range(len(mid)) if mid[i] and size[i] > 1.9]
    o['landmasses over 2 million km2'] = len(big); o['their sizes, million km2'] = [round(float(size[i]), 1) for i in big]
    fill = [hull(g.x[lab == i]) for i in big if size[i] < 60]; o['how well they fill their hull'] = float(np.average(fill, weights=[size[i] for i in big if size[i] < 60])) if fill else 0
    isl = np.array([s for i, s in enumerate(size) if s < 1.9 and (i >= len(mid) or mid[i])])
    if len(mid) < len(size): isl = np.array([size[i] for i in range(len(size)) if size[i] < 1.9 and part[np.argmax(lab == i)]])
    o['islands over 10,000 km2'] = int((isl > .01).sum()); o['islands over 100,000 km2'] = int((isl > .1).sum()); o['land on islands, %'] = 100 * isl.sum() / (land[part].sum() * a)
    s = np.sort(isl[(isl > 2.5e-3) & (isl < 1)])[::-1]; o['islands: how fast they get rarer with size'] = -slope(s, np.arange(1, len(s) + 1)) if len(s) > 5 else 0
    ds = g.distance(~land); dl = g.distance(land)
    o['roughness of the coast (fractal number)'], c = coast(g, land, ds, dl, part); o['coast, 1000 km (ruler 130 km)'] = c / 1000; o['coast per land, km per 1000 km2'] = c / (land[part].sum() * g.area) * 1000
    o['land: km to the sea, half / tenth are further'] = [round(float(np.percentile(ds[land & part], p))) for p in (50, 90)]; o['sea: km to land, half / tenth are further'] = [round(float(np.percentile(dl[~land & part], p))) for p in (50, 90)]
    for r in (150, 400):
        open_ = g.distance(ds > r, r + 60) <= r; o[f'land in necks and peninsulas under {2 * r} km wide, %'] = 100 * (land & ~open_ & np.isin(lab, big))[part].sum() / land[part].sum()
        shut = g.distance(dl > r, r + 60) > r; o[f'bays and straits under {2 * r} km wide, % of land'] = 100 * (shut & ~land)[part].sum() / land[part].sum()
    o['shelf: mean width, km'] = float(((height <= 0) & (height > shelf))[part].sum() * g.area / c)
    low = height[part]; o['heights in m: lowest 5, 25, 50, 70.9, 85, 95, 99 %'] = [round(float(x)) for x in np.percentile(low, (5, 25, 50, 70.9, 85, 95, 99))]
    sea = height[part & ~land]; o['mean depth of the sea, m'] = float(sea.mean()); o['mean height of the land, m'] = float(height[part & land].mean()); o['land below 200 / 500 / 1000 m, %'] = [round(100 * float((height[part & land] < h).mean())) for h in (200, 500, 1000)]
    if age is not None:
        q = part & (crust == 0); o['sea floor: mean and greatest age, million years'] = [round(float(age[q].mean())), round(float(np.percentile(age[q], 99.5)))]
        o['sea floor younger than 20, 60, 100, 140, %'] = [round(100 * float((age[q] < t).mean())) for t in (20, 60, 100, 140)]
    return o


def table(rows):
    """rows: {name of a world: numbers}"""
    names = list(rows); keys = [k for k in rows[names[0]]]
    show = lambda v: f'{v:.2f}' if isinstance(v, float) and abs(v) < 10 else f'{v:.0f}' if isinstance(v, float) else ' '.join(map(str, v[:12])) if isinstance(v, list) else str(v)
    for k in keys: print(f'{k[:62]:62} ' + ' | '.join(f'{show(rows[n].get(k, "")):>20}' for n in names))


def halves(): lon = Globe(G).lon; return {'all': None, 'west': lon < -30, 'east': lon >= -30}


if __name__ == '__main__':
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from world import World
    earth = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 's1_earth.json'))); rows = {'Earth, west': earth['west'], 'Earth, all': earth['all']}; g = Globe(G)
    for name in sys.argv[1:]: w = World(name); rows[name] = numbers(*(g.from_map(w.get(k)) for k in ('base', 'crust', 'crust_age')))
    table({k: {q: v.get(q, '') for q in rows[sys.argv[1]]} for k, v in rows.items()} if len(sys.argv) > 1 else rows)
