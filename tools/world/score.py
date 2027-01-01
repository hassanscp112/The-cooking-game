"""How near are we to the real Earth?   python3 score.py [layer ...]   (or from a step: import score; score.show(w, 'rain'))
West is the Americas (180 W to 30 W), east is everything else. TUNE ON THE WEST ONLY, then look at the east: what only works where it was tuned is no law of nature.
A number for one place on the map is never put into a step."""
import json, os, sys
import numpy as np
from world import *

PLACES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'places.json')))


def spot(a, lat, lon):
    """The value at a place, of any layer."""
    n, m = a.shape[-2:]
    return a[..., int((90 - lat) / 180 * n), int((lon + 180) / 360 * m) % m]


def parts(n, m):
    lo = np.broadcast_to(lons(m), (n, m)); west = lo < -30
    return {'all': np.ones((n, m), bool), 'west': west, 'east': ~west}


def numbers(w, name, ours=None, where='land'):
    """{part: {bias, error, like}} ; error is the usual miss (rms), like is 1 when the pattern is the same."""
    a = np.asarray(w.get(name) if ours is None else ours, 'f8'); b = np.asarray(w.real(name), 'f8')
    n, m = a.shape[-2:]; land = w.real('land'); land = land if n == H else (to_c(land > 0) > .5)
    mask = (land > 0) if where == 'land' else (land == 0) if where == 'sea' else np.ones((n, m), bool)
    mask = mask & (np.abs(lats(n)) < 85)[:, None]
    out = {}
    for p, q in parts(n, m).items():
        k = np.broadcast_to((mask & q) * w.area(n)[:, None], a.shape); k = k / k.sum(); d = a - b
        ma, mb = (k * a).sum(), (k * b).sum(); va, vb = (k * (a - ma) ** 2).sum(), (k * (b - mb) ** 2).sum()
        out[p] = dict(bias=(k * d).sum(), error=(k * d * d).sum() ** .5, like=(k * (a - ma) * (b - mb)).sum() / max((va * vb) ** .5, 1e-12), real_mean=mb, real_spread=vb ** .5)
    return out


def show(w, name, ours=None, where='land'):
    for p, v in numbers(w, name, ours, where).items(): print(f'{name:10} {where:4} {p:4}  ' + '  '.join(f'{k} {x:8.2f}' for k, x in v.items()))


def biomes(w, ours=None, near=300):
    """Share of the land with the right biome: exactly there, and somewhere within `near` km. Then, for every biome, what it became."""
    from scipy.ndimage import distance_transform_edt
    a, b = (w.get('biome') if ours is None else ours), w.real('biome'); A = np.broadcast_to(w.area()[:, None], a.shape)
    ok = (b > 0) & (a > 0); close = np.zeros(a.shape, bool); d = w.cell()[0]
    for k in np.unique(b[ok]):
        m = a == k
        if m.any(): close |= (b == k) & (distance_transform_edt(~np.pad(m, ((0, 0), (40, 40)), mode='wrap'), sampling=(1, .7))[:, 40:-40] * d < near)
    for p, q in parts(H, W).items():
        k = ok & q & (b != 15); s = A[k].sum(); print(f'biome {p:4}  right {100 * A[k & (a == b)].sum() / s:5.1f} %   right within {near} km {100 * A[k & close].sum() / s:5.1f} %')
    for k in np.unique(b[ok]):
        m = ok & (b == k); s = A[m].sum(); c = sorted(((A[m & (a == j)].sum() / s, BIOMES[j]) for j in np.unique(a[m])), reverse=True)[:4]
        print(f'  {BIOMES[k]:20} {s / 1e6:6.1f} million km2, became ' + ', '.join(f'{n} {100 * x:.0f} %' for x, n in c))


def places(w, names=('temp', 'rain')):
    """Ours against real at places everybody knows: coldest and warmest month, rain of the year, wettest month, biome."""
    print(f'{"":26}' + ''.join(f'{t:>19}' for t in ('coldest C', 'warmest C', 'rain mm a year', 'wettest month')) + '   biome')
    for p in PLACES['places']:
        row = ''
        t, tr, r, rr = (spot(x, p['lat'], p['lon']) if x is not None else None for x in (w.get('temp') if w.has('temp') else None, w.real('temp'), w.get('rain') if w.has('rain') else None, w.real('rain')))
        f = lambda x, y, g: f'{g(x) if x is not None else "":>9} ({g(y):>6})'
        row = f(t, tr, lambda x: f'{x.min():.0f}') + f(t, tr, lambda x: f'{x.max():.0f}') + f(r, rr, lambda x: f'{x.sum():.0f}') + f(r, rr, lambda x: str(x.argmax() + 1))
        b = BIOMES.get(int(spot(w.get('biome'), p['lat'], p['lon'])), '-') if w.has('biome') else ''
        print(f'{p["name"]:26}{row}   {b} ({BIOMES.get(int(spot(w.real("biome"), p["lat"], p["lon"])), "sea")})')


if __name__ == '__main__':
    w = World('earth')
    for n in sys.argv[1:] or [n for n in LAYERS if w.has(n) and w.real(n) is not None]:
        if n == 'biome': biomes(w)
        elif n not in ('land', 'realm', 'height'):
            show(w, n, where='sea' if n in ('sst', 'ice') else 'all' if LAYERS[n][1] == 'c' else 'land')
    if not sys.argv[1:] and (w.has('temp') or w.has('rain')): places(w)
