"""The cook's two hands with sleeves: one chunky, warm, slightly knobbly pair for the whole game.
   python make_hands.py OUT_DIR SCANS_DIR
Hand space: palm centre is the origin, fingers point to -Z, back of the hand is +Y, the right thumb is at -X."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa
from scans import Scan  # noqa

OUT = sys.argv[1]
LINEN = Scan(os.path.join(sys.argv[2], 'cloth_burlap-dense'), .8, .92, (1.06, .95, .80), 128)      # worn brown linen, CC0 photo
A = lambda *x: np.array(x, float)

# joints in centimetres. Each finger: knuckle, middle joint, end joint, tip
F = {
    'Thumb': dict(j=[A(-2.5, -.9, 3.1), A(-5.0, -1.5, .9), A(-6.5, -2.0, -1.8), A(-7.3, -2.35, -4.1)], r=[1.75, 1.38, 1.26, 1.08]),
    'Index': dict(j=[A(-3.35, .25, -4.4), A(-3.85, .15, -8.2), A(-4.1, -.35, -10.7), A(-4.25, -.95, -12.7)], r=[1.25, 1.14, 1.05, .94]),
    'Middle': dict(j=[A(-1.0, .5, -4.9), A(-1.05, .4, -9.2), A(-1.08, -.15, -12.0), A(-1.1, -.8, -14.1)], r=[1.27, 1.17, 1.08, .97]),
    'Ring': dict(j=[A(1.3, .3, -4.6), A(1.75, .15, -8.6), A(1.95, -.4, -11.2), A(2.1, -1.05, -13.2)], r=[1.2, 1.1, 1.02, .92]),
    'Pinky': dict(j=[A(3.4, -.1, -3.7), A(4.25, -.3, -6.8), A(4.65, -.75, -8.9), A(4.9, -1.3, -10.6)], r=[1.08, .98, .9, .8]),
}
WRIST = A(0, 0, 5.4)
CUFF, ELBOW, END = 9.4, 33., 64.
names, parents, pos, seg = ['Wrist', 'Palm', 'Elbow'], [-1, 0, 0], [WRIST, A(0, 0, 3.), A(0, 0, ELBOW)], [None, None, None]
for n, f in F.items():
    for k in range(3):
        names.append(f'{n}{k + 1}')
        parents.append(1 if k == 0 else len(names) - 2)
        pos.append(f['j'][k])
        seg.append((f['j'][k], f['j'][k + 1], (f['r'][k] + f['r'][k + 1]) / 2))


def finger(p, f, tip=True):
    d = 9e9
    for k in range(3):
        d = smin(d, cone(p, f['j'][k], f['j'][k + 1], f['r'][k], f['r'][k + 1]), .12) if k else cone(p, f['j'][0], f['j'][1], f['r'][0], f['r'][1])
    for k in (1, 2):                                # joints are a little wider than the bones between them
        d = smin(d, sphere(p, f['j'][k] + A(0, .12, 0), f['r'][k] * 1.05), .25)
    pad = f['j'][3] * .72 + f['j'][2] * .28 + A(0, -.18, 0)   # soft pad under the tip
    d = smin(d, sphere(p, pad, f['r'][3] * 1.0), .35)
    return d


def palm(p):
    q = p.copy()
    q[..., 1] = q[..., 1] - .55 * (1 - (q[..., 0] / 4.6) ** 2)          # the back is arched, the palm is hollow
    t = np.clip((q[..., 2] + 5) / 10, 0, 1)
    q[..., 0] = q[..., 0] / (1.02 - .2 * t ** 1.5)
    d = box(q, (0, 0, .1), (4.55, 1.62, 5.0), 1.5) * .92
    d = smin(d, ellipsoid(p, (2.9, -.9, 1.8), (1.7, 1.35, 3.4)), .9)    # heel of the hand
    d = smin(d, ellipsoid(p, (-2.7, -.95, 2.0), (1.9, 1.55, 3.0)), 1.)  # ball of the thumb
    d = smax(d, -ellipsoid(p, (.3, -2.55, -.9), (2.0, 1.1, 2.7)), .8)   # hollow
    for f in list(F.values())[1:]:
        d = smin(d, sphere(p, f['j'][0] + A(0, .45, .15), 1.02), .55)   # knuckles
    d = smin(d, cone(p, (0, 0, 4.4), (0, .05, 13), 2.55, 2.75) * 1., 1.6)
    return d


def skin(p):
    fs = [finger(p, f) for f in F.values()]
    d = palm(p)
    r = 9e9
    for i, f in enumerate(fs):
        r = np.minimum(r, smin(f, d, .95 if i else 1.5))
    r = smax(r, p[..., 2] - 12.2, .4)
    return r


def sleeve(p):
    z = p[..., 2]
    t = np.clip((z - CUFF) / 30., 0, 1)
    a = np.arctan2(p[..., 1], p[..., 0])
    fold = .22 * np.sin(a * 3 + z * .55) + .16 * np.sin(a * 5 - z * .8 + 1) + .2 * np.sin(z * 1.1 + 2 * np.cos(a))
    r = np.hypot(p[..., 0], p[..., 1] * 1.06)
    R = 3.75 + 2.3 * t ** .8 + 1.2 * step(38, 64, z) + fold * step(0, .16, t)
    tube = np.maximum(np.abs(r - R) - .28, np.maximum(CUFF - .1 - z, z - END))
    # rolled-up cuff: two fat turns of linen
    for zc, rr, w in ((CUFF + .55, 3.95, .92), (CUFF + 1.9, 4.2, .86)):
        wob = .14 * np.sin(a * 4 + zc) + .1 * np.sin(a * 7)
        tube = smin(tube, np.hypot(r - rr - wob, (z - zc) * .85) - w, .16)
    return smax(tube, z - END, .3) * .8


def weights(v):
    d = np.empty((len(v), len(names)))
    d[:, 0] = cone(v, (0, 0, 12), WRIST + A(0, 0, .8), 2.6, 2.6)
    d[:, 1] = np.minimum(box(v, (0, 0, .2), (3.7, 1.0, 4.2), .6), cone(v, (-1.8, -.5, 3), (-2.4, -.6, .5), .6, .6)) - .55
    d[:, 2] = 99
    for i in range(3, len(names)):
        a, b, r = seg[i]
        d[:, i] = cone(v, a, b, r, r)
    for i in range(3, len(names)):                   # a finger bone only counts beyond its own joint
        a, b, r = seg[i]
        u = (b - a) / np.linalg.norm(b - a)
        along = (v - a) @ u
        d[:, i] += np.maximum(0, -along) * .55
    m = d.min(1, keepdims=True)
    w = np.exp(-((d - m) / .42) ** 2)
    k = np.argsort(-w, 1)[:, :4]
    ww = np.take_along_axis(w, k, 1)
    ww[ww < .03] = 0
    return k, ww / ww.sum(1, keepdims=True)


def basis_nail(f):
    a, b = f['j'][2], f['j'][3]
    u = (b - a) / np.linalg.norm(b - a)
    return b, u


N1, N2 = Noise(3), Noise(11)
SK = dict(base='#c98a5e', light='#e3ab7a', dark='#8d5236', red='#c0593c', deep='#5b2c22', nail='#eec3a0', edge='#7a3f2c')
SK = {k: hexc(v) for k, v in SK.items()}


def paint_skin(at):
    p, n, ao = at['p'], at['n'], at['ao']
    strokes = N1.fbm(p * [1.6, 1.6, .55], .8, 4)                          # brush marks run along the hand
    c = mix(SK['base'], SK['light'], step(.42, .66, strokes) * .55 + .35 * step(.1, .9, n[..., 1]))
    c = mix(c, SK['dark'], step(.56, .36, strokes) * .4)
    red = np.zeros(len(p))
    dark = np.zeros(len(p))
    for nm, f in F.items():
        for k in (0, 1, 2) if nm != 'Thumb' else (1, 2):                  # rosy knuckles with drawn creases on top
            j = f['j'][k]
            u = f['j'][min(k + 1, 3)] - f['j'][k]
            u = u / np.linalg.norm(u)
            q = p - j
            d = np.linalg.norm(q, axis=-1)
            up = step(.0, .5, n[..., 1])
            red = np.maximum(red, step(f['r'][k] * 1.9, f['r'][k] * .7, d) * (.75 if k == 0 else .6) * (.45 + .55 * up))
            if k:
                al = q @ u
                for o in (-.28, .12, .5):
                    dark = np.maximum(dark, step(.17, .05, np.abs(al - o + .12 * np.sin(q[..., 0] * 3))) * up * step(f['r'][k] * 1.5, f['r'][k] * .9, d) * .55)
                dark = np.maximum(dark, step(.2, .05, np.abs(al)) * step(.0, -.5, n[..., 1]) * step(f['r'][k] * 1.6, f['r'][k], d) * .7)
        tip = np.linalg.norm(p - f['j'][3], axis=-1)
        red = np.maximum(red, step(2.1, .5, tip) * .55)
    # palm lines
    lp = step(-.2, -.7, n[..., 1]) * step(-5.6, -4.6, p[..., 2]) * step(5.5, 4.5, p[..., 2])
    for fn in (lambda x, z: z + 2.6 - .10 * (x + 1.5) ** 2 + .15 * x, lambda x, z: z + .6 - .09 * (x + 3.4) ** 2 + .2 * x, lambda x, z: np.hypot(x + 3.4, (z - 2.6) * .8) - 2.9):
        dark = np.maximum(dark, lp * step(.2, .06, np.abs(fn(p[..., 0], p[..., 2]))) * .75)
    c = mix(c, SK['red'], red * .55)
    # tendons, lightly
    back = step(.6, .95, n[..., 1]) * step(5, 3, p[..., 2]) * step(-4.6, -3, p[..., 2])
    for x0 in (-2.6, -.8, .95, 2.6):
        c = mix(c, SK['light'], back * step(.42, .1, np.abs(p[..., 0] - x0 * (.75 + .25 * np.clip(-p[..., 2] / 4, -1, 1)))) * .3)
    c = mix(c, SK['deep'], dark)
    # nails
    for nm, f in F.items():
        b, u = basis_nail(f)
        side = np.cross(u, A(0, 1, 0)) if nm != 'Thumb' else np.cross(u, A(-.45, .9, 0))
        side /= np.linalg.norm(side)
        up = np.cross(side, u)
        q = p - (b + u * .12)
        x, z, y = q @ side / (f['r'][3] * .78), q @ u / (f['r'][3] * 1.05), q @ up
        e = np.maximum(np.abs(x) ** 2.4 + np.abs(z) ** 2.6, 0)
        on = step(.1, .3, y) * step(.25, .6, n @ up)
        c = mix(c, SK['edge'], step(1.75, 1.3, e) * on)
        c = mix(c, mix(SK['nail'], hexc('#fff0dc'), step(.45, .75, z)), step(1.0, .82, e) * on)
    c = mix(c, SK['deep'], np.clip(1 - ao, 0, 1) ** 1.2 * .75)
    dust = step(.62, .72, N2.fbm(p, .9, 3)) * .35                          # a cook's hands are never quite clean of flour
    c = mix(c, hexc('#ecd9b8'), dust * step(2, -4, p[..., 2]))
    return np.concatenate([c, np.ones((len(p), 1))], -1)


def paint_cloth(at):
    p, n, ao = at['p'], at['n'], at['ao']
    z = p[..., 2]
    a = np.arctan2(p[..., 1], p[..., 0])
    weave = N1.fbm(np.stack([a * 6, z * 1.8, a * 0], -1), .9, 4)
    c = LINEN.at(a / (2 * np.pi), z / 25.)
    c = c * (.80 + .4 * step(.35, .7, N2.fbm(p, .35, 3)))[:, None]                       # washed out here, dark with use there
    c = mix(c, hexc('#33241a'), step(.60, .74, N1.fbm(p + 40., .42, 3)) * .55)          # old stains
    c = c * (1 - .38 * step(CUFF + 3.4, CUFF + 1.2, z) * step(.5, .62, N2.fbm(p, 1.6, 2)))[:, None]      # the cuffs have seen the pot
    seam = step(.12, .05, np.abs(((z * 1.05) % 1.1) - .55)) * step(.09, .04, np.abs(a - 1.2)) * step(CUFF + 3.2, CUFF + 3.8, z)
    c = mix(c, hexc('#2c2018'), seam)
    # the band takes the player's colour: alpha 0 marks it
    band = step(CUFF + 2.95, CUFF + 3.1, z) * step(CUFF + 5.25, CUFF + 5.1, z)
    trim = step(.22, .1, np.minimum(np.abs(z - CUFF - 3.05), np.abs(z - CUFF - 5.15)))
    zig = np.abs((a * 3.2 / 1.) % 1 - .5) * 1.4 + CUFF + 3.75
    c = mix(c, mix(hexc('#ffffff') * .50, hexc('#ffffff') * .72, step(.4, .6, weave)), band)
    stitch = band * step(.24, .12, np.abs(z - zig))
    c = mix(c, hexc('#c9a66a'), stitch)
    c = mix(c, hexc('#4a2c20'), trim * .9)
    c = c * (.42 + .58 * ao)[:, None]
    mask = 1 - band * (1 - stitch) * (1 - trim)
    return np.concatenate([c, mask[:, None]], -1)


def part(f, lo, hi, cell, tris, size, paint, reach):
    v, t = mesh(f, lo, hi, cell, tris)
    n = normals_of(f, v)
    m, t, uv = unwrap(v, t, 3, size)
    v, n = v[m], n[m]
    ao = occlusion(f, v, n, reach)
    img = bake(size, uv, t, dict(p=v, n=n, ao=ao), paint)
    return v, n, uv, t, img


full = lambda p: np.minimum(skin(p), sleeve(p))
quick = '--quick' in sys.argv
hv = part(skin, (-10, -4.5, -17), (7.5, 4, 13), .3 if quick else .16, 2300, 256, paint_skin, 1.6)
sv = part(sleeve, (-9, -9, 8), (9, 9, 65), .4 if quick else .3, 900, 256, paint_cloth, 2.4)
# one picture for both, hand left, sleeve right
img = np.concatenate([hv[4], sv[4]], 1)
v = np.concatenate([hv[0], sv[0]])
n = np.concatenate([hv[1], sv[1]])
uv = np.concatenate([hv[2] * [.5, 1], sv[2] * [.5, 1] + [.5, 0]])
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
