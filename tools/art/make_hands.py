"""The cook's two hands: slim felt mittens with an oval of leather in the palm, out of a wide worn sleeve. The travelers have the same ones.
   python make_hands.py OUT_DIR SCANS_DIR
Hand space: palm centre is the origin, fingers point to -Z, back of the hand is +Y, the right thumb is at -X.
All four fingers are in one block. It still has the bones of four, so that it can follow a tapered handle."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa
from scans import Scan  # noqa

OUT, SCANS = sys.argv[1], sys.argv[2]
scan = lambda n, *a: Scan(os.path.join(SCANS, n), *a)
FELT = scan('cloth_felt-dirty', .5, 1.10, (1.10, .97, .80), 128)
FELT.c = FELT.c * .55 + FELT.c.mean((0, 1)) * .45                    # calmer: at 360 lines every hair is a dot
HIDE = scan('leather_worn-dark', .55, 1.05, (1.08, .95, .74), 128)
LINEN = scan('cloth_burlap-dense', .5, .80, (1.05, .97, .86), 128)
A = lambda *x: np.array(x, float)

# joints in centimetres. Each finger: knuckle, middle joint, end joint, tip
F = {
    'Thumb': dict(j=[A(-1.9, -.5, 3.0), A(-3.9, -1.0, 1.1), A(-5.0, -1.3, -1.0), A(-5.5, -1.5, -2.9)], r=[1.45, 1.32, 1.27, 1.12]),
    'Index': dict(j=[A(-2.35, .12, -3.2), A(-2.35, .10, -5.8), A(-2.25, -.05, -7.8), A(-2.05, -.25, -9.0)], r=[1.50, 1.44, 1.36, 1.22]),
    'Middle': dict(j=[A(-.80, .18, -3.4), A(-.80, .16, -6.2), A(-.78, .0, -8.4), A(-.72, -.2, -9.7)], r=[1.55, 1.48, 1.38, 1.22]),
    'Ring': dict(j=[A(.80, .18, -3.4), A(.80, .16, -6.2), A(.78, .0, -8.3), A(.72, -.2, -9.6)], r=[1.55, 1.48, 1.38, 1.22]),
    'Pinky': dict(j=[A(2.35, .12, -3.1), A(2.35, .10, -5.6), A(2.25, -.05, -7.4), A(2.05, -.25, -8.5)], r=[1.48, 1.42, 1.34, 1.20]),
}
WRIST = A(0, 0, 5.4)
CUFF, ELBOW, END = 8.6, 33., 64.
names, parents, pos, seg = ['Wrist', 'Palm', 'Elbow'], [-1, 0, 0], [WRIST, A(0, 0, 3.), A(0, 0, ELBOW)], [None, None, None]
for n, f in F.items():
    for k in range(3):
        names.append(f'{n}{k + 1}')
        parents.append(1 if k == 0 else len(names) - 2)
        pos.append(f['j'][k])


def chain(p, f, k0=.1):
    d = cone(p, f['j'][0], f['j'][1], f['r'][0], f['r'][1])
    for k in (1, 2):
        d = smin(d, cone(p, f['j'][k], f['j'][k + 1], f['r'][k], f['r'][k + 1]), k0)
    return d


def block(p):
    """the four fingers in their one felt pocket, with the palm"""
    d = 9e9
    for f in list(F.values())[1:]:
        d = np.minimum(d, chain(p, f)) if np.isscalar(d) else smin(d, chain(p, f), .55)
    t = np.clip((p[..., 2] + 4) / 9, 0, 1)
    q = p.copy()
    q[..., 0] = q[..., 0] / (1.0 - .24 * t ** 1.6)                        # narrower towards the wrist
    palm = box(q, (0, .05, .6), (3.82, 1.58, 4.6), 1.5) * .9
    d = smin(d, palm, .8)
    return smin(d, cone(p, (0, 0, 4.4), (0, .05, 15), 2.35, 2.45), 1.4)


def thumb(p):
    return chain(p, F['Thumb'], .25)


def mitten(p):
    d = smin(block(p), thumb(p), .7)
    return smax(d, p[..., 2] - 12.8, .3)


def hem(p):
    """the mitten ends in a hem, and its knitted wrist comes out from under it"""
    return smax(mitten(p), p[..., 2] - 5.15, .25)


def wrist(sides=16):
    """even rings: a tube with few, uneven sides gets drawn lines all over"""
    rings = [4.2, 5.4, 6.3, 7.2, 8.1, 9.2, 12.6]
    a = np.arange(sides) / sides * 2 * np.pi
    v = []
    for z in rings:
        lo, hi = np.full(sides, .5), np.full(sides, 5.)
        for _ in range(30):                                               # where the arm ends, that way
            m = (lo + hi) / 2
            out = mitten(np.stack([np.cos(a) * m, np.sin(a) * m, np.full(sides, z)], -1)) > 0
            hi, lo = np.where(out, m, hi), np.where(out, lo, m)
        r = lo - .16
        v += [(np.cos(b) * q, np.sin(b) * q, z) for b, q in zip(a, r)]
    t = []
    for i in range(len(rings) - 1):
        for k in range(sides):
            q = [i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k]
            t += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    return np.array(v), np.array(t)


def sleeve(sides=16):
    """rings again, from deep inside round the fold, over the turn-up and up the arm. Its picture is unrolled along the way."""
    c = CUFF
    #        z, radius, light, how much of the folds it has
    prof = [(c + 5.6, .15, .05, 0.), (c + 5.5, 3.10, .10, .2), (c + 1.6, 3.32, .22, .4), (c + .35, 3.52, .55, .6), (c - .12, 3.86, 1., .8), (c - .05, 4.20, 1., 1.), (c + .45, 4.42, 1., 1.),
            (c + 1.9, 4.50, 1., 1.), (c + 3.4, 4.56, 1., 1.), (c + 4.15, 4.60, 1., 1.), (c + 4.42, 4.36, .7, 1.), (c + 4.40, 3.98, .30, .9), (c + 5.0, 3.94, .42, .5), (c + 6.4, 3.98, .95, .4)]
    for z in (17.6, 20.4, 23.4, 26.6, 29.8, 33., 36.4, 40.5, 46., 54., END):
        prof.append((z, 3.92 + 1.5 * np.clip((z - c) / 30., 0, 1) ** 1.2 + 1.3 * step(38, 64, z), 1., 1.))
    a = np.linspace(-np.pi, np.pi, sides + 1) - np.pi / 2                 # the seam of the picture runs underneath
    v, way, s = [], [], 0.
    for i, (z, r, l, k) in enumerate(prof):
        if i:
            s += np.hypot(z - prof[i - 1][0], r - prof[i - 1][1])
        up = step(c + 5, c + 10, z)
        fold = (1 - up) * (.10 * np.sin(a * 3 + 1) + .07 * np.sin(a * 5)) + up * (.17 * np.sin(a * 3 + z * .5) + .12 * np.sin(a * 5 - z * .7 + 1) + .20 * np.sin(z * .9 + 2 * np.cos(a)))
        rr = r + fold * k
        v.append(np.stack([np.cos(a) * rr, np.sin(a) * rr / 1.05, np.full(len(a), z)], -1))
        way.append(np.stack([np.full(len(a), s), a, np.full(len(a), l)], -1))
    m = sides + 1
    t = np.array([q for i in range(len(prof) - 1) for k in range(sides) for q in
                  ((i * m + k, i * m + k + 1, (i + 1) * m + k + 1), (i * m + k, (i + 1) * m + k + 1, (i + 1) * m + k))])
    v, way = np.concatenate(v), np.concatenate(way)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, t[:, k], f)
    n[::m] = n[m - 1::m] = n[::m] + n[m - 1::m]
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    # as many dots per centimetre along the arm as round it, a little fewer above the elbow
    e = way[:, 0]
    knee = e[np.searchsorted(v[::m, 2][7:], ELBOW + 4) * m + 7 * m]
    u = np.where(e < knee, e / knee * .72, .72 + .28 * (e - knee) / np.maximum(e.max() - knee, 1e-6))
    uv = np.stack([u, (a[None] - a[0]).repeat(len(prof), 0).ravel() / (2 * np.pi)], -1)
    return v, n, uv, t, way


def weights(v):
    """the block bends like cloth: softly from finger to finger and round every joint"""
    n = len(names)
    w = np.zeros((len(v), n))
    fs = list(F.values())
    # along the block: palm, then first, second and third bones
    x = np.array([f['j'][0][0] for f in fs[1:]])
    s = np.clip(np.interp(v[:, 0], x, np.arange(4.)), 0, 3)
    side = np.maximum(0, 1 - np.abs(s[:, None] - np.arange(4)))
    is_thumb = np.clip(.5 + .5 * (block(v) - thumb(v)) / .55, 0, 1)
    back = step(8.2, 5.2, v[:, 2])                                        # 1 on the hand, 0 up the arm
    for i in range(4):
        f = fs[i + 1]
        z = [q[2] for q in f['j']]
        a1, a2, a3 = (1 - step(zz - .95, zz + .95, v[:, 2]) for zz in z[:3])
        c = 3 + 3 * (i + 1)
        w[:, c + 2] = side[:, i] * a3
        w[:, c + 1] = side[:, i] * (a2 - a2 * a3)
        w[:, c] = side[:, i] * (a1 - a1 * a2)
        w[:, 1] += side[:, i] * (1 - a1)
    w *= (1 - is_thumb)[:, None]
    f = fs[0]
    al = np.zeros((len(v), 3))
    for k in range(3):                                                    # how far past each thumb joint
        u = f['j'][k + 1] - f['j'][max(k - 1, 0)]
        al[:, k] = step(-.8, .8, (v - f['j'][k]) @ (u / np.linalg.norm(u)))
    w[:, 5] += is_thumb * al[:, 2]
    w[:, 4] += is_thumb * al[:, 1] * (1 - al[:, 2])
    w[:, 3] += is_thumb * (1 - al[:, 1]) * (.35 + .65 * al[:, 0])
    w[:, 1] += is_thumb * (1 - al[:, 1]) * .65 * (1 - al[:, 0])
    w[:, 1:] *= back[:, None]
    w[:, 0] = 1 - back
    k = np.argsort(-w, 1)[:, :4]
    ww = np.take_along_axis(w, k, 1)
    ww[ww < .02] = 0
    return k, ww / ww.sum(1, keepdims=True)


N1, N2 = Noise(3), Noise(11)
INK, THREAD = hexc('#2a1f18'), hexc('#c7ab7c')


def stitches(along, across, gap=.75, wide=.13, long=.27):
    """a running seam: short threads along a line"""
    return step(wide, wide * .5, np.abs(across)) * step(long, long * .7, np.abs((along / gap) % 1 - .5) * gap)


def paint_felt(at):
    p, n, ao = at['p'], at['n'], at['ao']
    x, y, z = p.T
    c = FELT.at(x / 15 + .13, z / 15 + y / 22)
    c = c * (.84 + .36 * step(.32, .7, N1.fbm(p, .35, 3)))[:, None]
    # a leather palm, sewn on: a plain oval, so it never looks like a sign
    under = step(.05, .30, -n[:, 1])
    out = np.hypot(x / 1.75, (z - .7) / 2.9) + .05 * (N2.fbm(p, .7, 2) - .5)
    hide = step(1.02, .98, out) * under
    c = mix(c, HIDE.at(x / 13 + .4, z / 13) * (.85 + .3 * N1.fbm(p, .8, 3))[:, None], hide)
    c = mix(c, INK, step(.055, .02, np.abs(out - 1)) * under * .75)
    # the seam round the wrist, and a darn on the back
    c = mix(c, INK, step(.3, .12, np.abs(z - 4.55)) * .35)
    a = np.arctan2(y, x)
    c = mix(c, THREAD, stitches(a * 2.3, z - 4.55, .62))
    if SIDE_DARN:
        q = np.abs(x - 1.15) * .95, np.abs(z + .9)
        on = step(.25, .5, n[:, 1])
        patch = step(1.38, 1.30, np.maximum(q[0], q[1])) * on
        c = mix(c, LINEN.at(x / 9, z / 9) * [.74, .62, .56], patch)
        rim = np.maximum(q[0], q[1])
        c = mix(c, INK, step(.16, .05, np.abs(rim - 1.36)) * on * .7)
        c = mix(c, THREAD, step(.34, .24, np.abs(rim - 1.36)) * step(.11, .06, np.abs(((x + z) / .62) % 1 - .5) * .62) * on)
    c = mix(c, hexc('#1d1511'), step(.60, .74, N1.fbm(p + 20., .45, 3)) * .45 * step(1, -5, z))      # soot at the tips
    knit = step(5.0, 5.3, z)
    c = mix(c, c * [.70, .66, .62] * (.86 + .28 * step(-.4, .4, np.sin(a * 16)))[:, None], knit)      # ribs
    c = c * (.50 + .50 * ao)[:, None]
    return np.concatenate([c, np.ones((len(p), 1))], -1)


def paint_cloth(at):
    p, (s, a, lit) = at['p'], at['way'].T
    z = p[:, 2]
    r = np.hypot(p[:, 0], p[:, 1])
    c = LINEN.at(a / (2 * np.pi) * 2, s / 15.)
    c = c * (.90 + .24 * N2.fbm(p, .22, 3))[:, None]                                       # a little paler here, darker there
    c = mix(c, hexc('#33241a'), step(.66, .80, N1.fbm(p + 40., .30, 3)) * .45)          # two or three old stains
    c = c * (.86 + .26 * step(-.6, .8, np.sin(a * 5 + .8 * np.sin(s * .16) + 1) + .5 * np.sin(a * 11 - s * .1)))[:, None]      # soft folds run along the arm
    s0 = s - FOLD                                                                         # along the turn-up, from the fold back
    up = step(4.95, 4.75, s0)
    c = mix(c, c * [.84, .82, .80], up)                                                    # it shows the inside of the cloth
    c = mix(c, THREAD * .8, stitches(a * 4.5, s0 - 4.3, .8) * up)
    # the band on it takes the player's colour: alpha 0 marks it
    band = step(1.35, 1.45, s0) * step(3.55, 3.45, s0)
    weave = .80 + .20 * step(-.3, .3, np.sin(s0 * 9.) * np.sin(a * 26))
    c = mix(c, np.stack([weave * (.75 + .5 * (N2.fbm(p, .5, 3)))] * 3, -1), band)
    c = mix(c, INK, step(.12, .05, np.minimum(np.abs(s0 - 1.4), np.abs(s0 - 3.5))) * .5)
    c = mix(c, INK, step(.13, .06, np.abs(a + .35) * r) * step(5.6, 6.0, s0) * .6)       # the sewn edge up the arm
    c = c * lit[:, None]
    return np.concatenate([c, 1 - band[:, None]], -1)


def part(f, lo, hi, cell, tris, size, paint, reach, more=None):
    v, t = mesh(f, lo, hi, cell, tris)
    n = normals_of(f, v)
    if more:
        t = np.concatenate([t, more[1] + len(v)])
        v, n = np.concatenate([v, more[0]]), np.concatenate([n, normals_of(mitten, more[0])])
    m, t, uv = unwrap(v, t, 3, size)
    v, n = v[m], n[m]
    ao = occlusion(f, v, n, reach)
    img = bake(size, uv, t, dict(p=v, n=n, ao=ao), paint)
    return v, n, uv, t, img


SIDE_DARN = True
quick = '--quick' in sys.argv
hv = part(hem, (-8.5, -4.5, -12.5), (6, 4, 6.5), .3 if quick else .16, 1350, 256, paint_felt, 1.4, wrist())
v, n, uv, t, way = sleeve()
FOLD = way[5 * 17, 0]
sv = (v, n, uv, t, bake((512, 256), uv, t, dict(p=v, way=way), paint_cloth))
print('mitten', (hv[0].max(0) - hv[0].min(0)).round(1), 'tip', hv[0][:, 2].min().round(1), 'sleeve', np.hypot(v[:, 0], v[:, 1])[:17 * 11].max().round(1) * 2, 'across')
# one picture for both: the hand on the left third, the sleeve on the rest
img = np.concatenate([hv[4], sv[4]], 1)
v = np.concatenate([hv[0], sv[0]])
n = np.concatenate([hv[1], sv[1]])
uv = np.concatenate([hv[2] * [1 / 3, 1], sv[2] * [2 / 3, 1] + [1 / 3, 0]])
t = np.concatenate([hv[3], sv[3] + len(hv[0])])
k, w = weights(v)
e = step(ELBOW - 5, ELBOW + 5, sv[0][:, 2])            # the sleeve bends softly at the elbow
k[len(hv[0]):] = [0, 2, 0, 0]
w[len(hv[0]):] = np.stack([1 - e, e, e * 0, e * 0], -1)
picture(os.path.join(OUT, 'hand.png'), img)
g = Glb()
mat = g.material('Hand')
P = np.array(pos) * .01
sk = g.skeleton(names, parents, P)
g.add('Hand', v * .01, n, uv, t, mat, sk, k, w)
g.save(os.path.join(OUT, 'hand_right.glb'))
g = Glb()                                           # the left hand is the same hand in a mirror
mat = g.material('Hand')
X = A(-1, 1, 1)
sk = g.skeleton(names, parents, P * X)
g.add('Hand', v * .01 * X, n * X, uv, t[:, ::-1], mat, sk, k, w)
g.save(os.path.join(OUT, 'hand_left.glb'))
json.dump({n: dict(j=[(q * .01).round(5).tolist() for q in f['j']], r=[round(r * .01, 5) for r in f['r']]) for n, f in F.items()}, open(os.path.join(OUT, 'hand.json'), 'w'), separators=(',', ':'))
print('hand', len(hv[3]), '+ sleeve', len(sv[3]), 'triangles;', len(t), 'triangles', len(v), 'points')
