"""What grows where: the fields of layout.json, and between them short grass at the houses, pasture, tall green along walls and ways, reeds at the brook, the floor of the wood.
build.py asks here for the two pictures the game reads it from (game/village/carpet.gdshader and land.gdshader)."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

import plan as at
import stand
from kit import step

NO = {k: i for i, k in enumerate(stand.KINDS)}
TRUNKS = np.array([[t[1], t[3], t[5]] for t in at.TREES])
_n = lambda q, k, scale, many=3: at.N1.fbm(at.lift(q, k), scale, many) - .5


def _points(lines, gap=.4):
    out = []
    for l in lines:
        l = np.array(l, float)
        out += [a + (b - a) * np.linspace(0, 1, max(int(np.hypot(*(b - a)) / gap), 2))[:, None] for a, b in zip(l, l[1:])]
    return np.concatenate(out)


EDGES = cKDTree(_points([l[1:] for l in at.L['fences'] + at.L['walls']]))
_POLYS = [(NO[k], turn, at.camp._ring([[*p, 0] for p in poly])[:, :2]) for k, turn, *poly in at.L['fields']]


def rows(q, turn, gap, wide=.5):
    """0 to 1 across rows that lie so many metres apart; 1 on a row"""
    t = np.radians(turn)
    s = (q[:, 0] * np.sin(t) + q[:, 1] * np.cos(t) + .10 * np.sin(q[:, 0] * .31) ) / gap
    return step(.5, .5 - wide, np.abs(s - np.floor(s) - .5) + .0)


def kinds(q):
    """(which kind of field, how thick it stands)"""
    q = np.atleast_2d(q)
    rag = 1.6 * _n(q, 5., .8) + .5 * _n(q, 6., 2.4, 2)
    big = _n(q, 71., .10)
    lim, w, a = at.bounds(q), at.water(q), at.ahead(q)
    ways = np.min([np.abs(at.road.at(q)[1]) - at.HALF, np.abs(at.lane.at(q)[1]) - .95, np.abs(at.steps.at(q)[1]) - .85, np.abs(at.hill.at(q)[1]) - .75], 0)
    ways[(at.road.at(q)[0] > at.road.s[-1] - .2)] = 9.
    house = np.min([at.of_house(q, h) for h in at.L['houses']], 0)
    places = np.min([at.box(q, f['at'], np.array(f['half']), f['turn']) for f in at.L['places']], 0)
    edge = EDGES.query(q)[0]
    d, i = cKDTree(TRUNKS[:, :2]).query(q)
    trunk = d / TRUNKS[i, 2]
    k = np.full(len(q), NO['pasture'])
    k[(np.minimum(house, places) + 3. * big + .6 * rag < 4.6)] = NO['lawn']
    k[(np.abs(big + .22) < .05) & (house > 4) & (k == NO['pasture'])] = NO['hay']
    cover = np.clip(.90 + 1.3 * _n(q, 47., .16), .55, 1.)
    turn = np.zeros(len(q))
    inside = np.zeros(len(q))                                    # metres to the edge of the field one stands in
    for n, t, poly in _POLYS:
        m = at.camp.inside(poly, q + np.stack([rag, _n(q, 8., .8) * 1.6], 1) * .25)
        k[m] = n
        turn[m] = 0 if t is None else t
        cover[m] = 1.
        inside[m] = cKDTree(poly).query(q[m])[0]
    row = np.ones(len(q))
    for kind, gap, wide in (('lavender', 1.15, .34), ('stubble', .5, .45), ('mown', 2.6, .5)):
        for t in {t for n, t, _ in _POLYS if n == NO[kind]}:
            m = (k == NO[kind]) & (turn == t)
            r = rows(q[m], t, gap, wide)
            row[m] = np.where(r > .5, 1., 0.) if kind == 'lavender' else .62 + .38 * r if kind == 'stubble' else .72 + .28 * r
    cover *= row
    grain = np.isin(k, [NO['wheat'], NO['stubble']])
    k[grain & (inside < .9 + .5 * rag) & (inside > 0)] = NO['margin']      # poppies and cornflowers where the scythe does not reach
    # tall green where nobody mows and nobody walks
    tall = (edge < .55 + .3 * rag) | (trunk < .95) & (q[:, 0] > 58) | (house < .50 + .25 * rag)
    side = (ways > .35) & (ways < 1.15 + .6 * rag) & (_n(q, 91., .22) > -.03) & (house > 2.2) & (places > .6)
    soft = np.isin(k, [NO[x] for x in ('lawn', 'pasture', 'orchard', 'damp', 'dry', 'hay')])
    k[(tall | side) & soft] = NO['verge']
    k[(tall & np.isin(k, [NO['mown'], NO['weeds']]))] = NO['verge']
    under = (trunk > .95) & (trunk < 3.2 + rag) & (big < .05) & np.isin(k, [NO['pasture'], NO['hay']])
    k[under] = NO['weeds']
    wood = 1 - step(40., 56., q[:, 0] + 5. * np.sin(q[:, 1] * .21))
    south = (at.brook.at(q)[1] * _SOUTH > 1.5) & (q[:, 0] > 56)
    m = (wood + .5 * rag > .5) & ~np.isin(k, [NO['damp']]) | south
    k[m & (k != NO['verge'])] = NO['wood']
    cover[m] = np.clip(.62 + 2.2 * _n(q[m], 48., .22), .10, 1.)
    bank = (w > -.15) & (w < 1.0 + .7 * rag) & (np.hypot(*(q - at.L['dip']['at']).T) > 1.5) & (ways > .3)
    k[bank] = NO['bank']
    cover[bank] = np.clip(.75 + 3. * _n(q[bank], 33., .25), .0, 1.)
    return k, np.clip(cover, 0, 1)


_SOUTH = 1. if at.brook.at(np.array([[90., 100.]]))[1][0] > 0 else -1.


def bare(q):
    """1: nothing may stand here (ways, floors, water, beds, stones), 0: it may"""
    from things import DUG, _trod, steep
    q = np.atleast_2d(q)
    rag = .8 * _n(q, 5., .8) + .3 * _n(q, 5., 2.4, 2)
    out = step(.18, .62, _trod(q, rag))
    out = np.maximum(out, step(.10, -.22, at.water(q)))
    for h in at.L['houses']:
        out = np.maximum(out, step(.10, .02, at.of_house(q, h)))
        for x0, z0, x1, z1 in list(h.get('mown', ())) + [st[:4] for st in at.HOUSES[h['name']].get('steps', ())]:      # paths, floors and paving of its own, in its frame
            out = np.maximum(out, step(.12, -.05, at.box(at.into(h['at'], h['turn'], q), ((x0 + x1) / 2, (z0 + z1) / 2), (abs(x1 - x0) / 2, abs(z1 - z0) / 2), 0)))
    for x, z, long, t in at.L['beds'] + DUG:
        out = np.maximum(out, step(.10, -.08, at.box(q, (x, z), (long / 2, .60), np.degrees(-t))))
    o = at.L['oven']
    out = np.maximum(out, step(o['r'] + 1.7, o['r'] + 1.2, np.hypot(*(q - o['at']).T)))
    out = np.maximum(out, step(.40, .22, EDGES.query(q)[0]) * (EDGES.query(q)[0] < .22))
    d, i = cKDTree(TRUNKS[:, :2]).query(q)
    out = np.maximum(out, step(.62, .48, d / TRUNKS[i, 2]))
    out = np.maximum(out, step(1.0, 1.6, steep(q)))
    out = np.maximum(out, step(.05, -.05, np.abs(at.ravine.at(q)[1]) - at.L['ravine']['half'] - 4.4))
    u, b = at.on_bridge(q)
    out = np.maximum(out, (u > -.3) & (u < at.BR_LONG + .3) & (np.abs(b) < at.BR['wide'] / 2 + .3))
    return out


def no_cart():
    """where feet may go and carts may not (ripe wheat, lavender, beds, the stepped passage): (cell, x0, z0, wide, long, metres to the nearest edge in 5 cm, 128 = on it, less = inside)"""
    from scipy.ndimage import distance_transform_edt
    cell, n = .5, (SIZE[0] // 2, SIZE[1] // 2)
    x, z = np.meshgrid(LO[0] + cell * np.arange(n[0]), LO[1] + cell * np.arange(n[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    k, _ = kinds(q)
    no = np.isin(k, [NO['wheat'], NO['lavender']]) | (np.abs(at.steps.at(q)[1]) < at.L['steps']['wide'] / 2 + .1) & (at.steps.at(q)[0] > 2.4) & (at.steps.at(q)[0] < at.steps.s[-1] - .3)
    from things import DUG
    for bx, bz, long, t in at.L['beds'] + DUG:
        no |= at.box(q, (bx, bz), (long / 2 + .1, .7), np.degrees(-t)) < 0
    no = no.reshape(n[1], n[0])
    d = (distance_transform_edt(~no) - distance_transform_edt(no)) * cell
    return cell, n, np.clip(np.round(d / .05) + 128, 0, 255).astype(np.uint8)


def far_kinds(q):
    """the same for the land nobody comes to yet: strips of field, hedges between them (0), pasture and woods"""
    q = np.atleast_2d(q)
    k, _ = kinds(q)
    big = _n(q, 17., .012)
    lim = at.bounds(q)
    out = np.where(q[:, 0] < 52, NO['wood'], np.where(big > .06, NO['hay'], np.where(big < -.10, NO['dry'], NO['pasture'])))
    dim = np.ones(len(q))
    for x, z, wide, long, turn, what in at.L['patchwork']:
        p = at.into((x, z), turn, q)
        p = p + np.stack([3.2 * np.sin(p[:, 1] * .043 + x), 2.6 * np.sin(p[:, 0] * .05 + z)], 1)
        u, v = p[:, 0] / wide + .5, p[:, 1] / long + .5
        m = (u > 0) & (u < 1) & (v > 0) & (v < 1)
        half = (v > .5).astype(int)
        s = u * len(what) + .37 * half
        i = np.floor(s).astype(int)
        out = np.where(m, np.array([NO[w] for w in what])[(i + 3 * half) % len(what)], out)
        e = np.minimum(np.abs(s - np.round(s)) * wide / len(what), np.abs(v - np.where(v > .75, 1, np.where(v < .25, 0, .5))) * long)
        dim = np.where(m & (e < 1.1), .42, dim)                       # a hedge
    south = (at.brook.at(q)[1] * _SOUTH > 1.5) & (q[:, 0] > 56) & (lim < 70)
    out = np.where(south, NO['wood'], out)
    return np.where(lim < 9, k, out), np.where(lim < 9, 1., dim)


def up(q, e):
    """which way the ground faces: x and z of its normal"""
    f = lambda a, b: at.height(q + [a, b], feet=False)
    n = np.stack([f(-e, 0) - f(e, 0), np.full(len(q), 2 * e), f(0, -e) - f(0, e)], 1)
    return (n / np.linalg.norm(n, axis=1, keepdims=True))[:, [0, 2]]


CELL, LO, SIZE = at.MAP_CELL, at.MAP_LO, at.MAP_SIZE
FAR = (-80., -170., 440., 512)                                   # where the far picture begins, how wide it is, its dots


def near_map(sky):
    x, z = np.meshgrid(LO[0] + CELL * np.arange(SIZE[0]), LO[1] + CELL * np.arange(SIZE[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    k, c = kinds(q)
    c = c * (1 - bare(q))
    n = up(q, .3)
    n = np.stack([gaussian_filter(n[:, i].reshape(SIZE[1], SIZE[0]), .8).ravel() for i in (0, 1)], 1)
    a = np.stack([k * 16 + np.round(c * 15), np.clip(sky(q), 0, 1) * 255, n[:, 0] * 127 + 128, n[:, 1] * 127 + 128], 1)
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8).reshape(SIZE[1], SIZE[0], 4), 'RGBA')


def far_map():
    x0, z0, wide, n = FAR
    u = (np.arange(n) + .5) / n * wide
    x, z = np.meshgrid(x0 + u, z0 + u)
    q = np.stack([x.ravel(), z.ravel()], 1)
    k, dim = far_kinds(q)
    m = np.concatenate([up(q[i:i + 40000], .9) for i in range(0, len(q), 40000)])
    m = np.stack([gaussian_filter(m[:, i].reshape(n, n), 1.2).ravel() for i in (0, 1)], 1)
    a = np.stack([k * 16 + 15, dim * 255, m[:, 0] * 127 + 128, m[:, 1] * 127 + 128], 1)
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8).reshape(n, n, 4), 'RGBA')


def gusts(n=256):
    """a cloudy picture without an edge, for the wind in the fields and for what keeps together"""
    g = np.random.default_rng(3)
    f = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]) * n
    a = np.fft.ifft2(np.fft.fft2(g.standard_normal((n, n))) * np.where(f > 0, np.maximum(f, 2.) ** -1.7, 0) * np.exp(-(f / 60) ** 2)).real
    a = (a - a.mean()) / a.std()
    return Image.fromarray(np.clip(127.5 + 46 * a, 0, 255).astype(np.uint8), 'L')


def table(sheet):
    """what the shaders ask: how big each kind stands, its pictures, how its colour is turned, and its colour from far away"""
    r = lambda a: [[round(float(v), 4) for v in row] for row in a]
    return dict(stand=r([v[0] for v in stand.GROWS.values()]), looks=[list(v[1]) for v in stand.GROWS.values()], hue=r([v[2] for v in stand.GROWS.values()]), afar=r(stand.afar(sheet)), far=list(FAR[:3]))


if __name__ == '__main__':
    import sys
    from PIL import ImageDraw
    sheet = stand.sheet()
    col = stand.afar(sheet) * 255
    im = np.asarray(near_map(lambda q: np.ones(len(q))))
    k, c = im[..., 0] // 16, (im[..., 0] % 16) / 15.
    a = col[k] * c[..., None] + np.array([120, 92, 66]) * (1 - c[..., None])
    Image.fromarray(a.astype(np.uint8)).resize((1920, 1320), 0).save(sys.argv[1])
    f = np.asarray(far_map())
    a = col[f[..., 0] // 16] * f[..., 1:2] / 255.
    Image.fromarray(a.astype(np.uint8)).resize((1024, 1024), 0).save(sys.argv[2])
    gusts().save(sys.argv[3])
