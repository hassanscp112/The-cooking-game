"""What belongs to grilling fish: the stakes beside the fire, the reed basket in the pool with leaves over its rim, the herb brush, the tamarind bowl
and the big tray. Centimetres in here, metres in the game.   python tools/art/make_seafood.py SCANS_DIR OUT_DIR
Everything shares one picture, gear.png (512 x 512)."""
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import Glb, Noise, bake, box, cone, ellipsoid, mesh, mix, normals_of, occlusion, picture, smax, smin, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
SHEET = 512
sheet = np.zeros((SHEET, SHEET, 3))
glb = Glb()
mat = glb.material('Gear')
soft, fine = Noise(3), Noise(9)
total = 0


def finish(name, v, t, room, paint, f=None, reach=3., shade=1., more=None):
    """room: x, y, w, h in the sheet. paint(place, normal) -> colour. more: places, normals, uv, corners that belong to the same mesh"""
    global total
    x, y, w, h = room
    n = normals_of(f, v) if f else None
    m, idx, uv = unwrap(v, t, 2, max(w, h))
    p = v[m]
    if n is None:
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        n = np.zeros_like(v)
        for k in range(3):
            np.add.at(n, t[:, k], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    n = n[m]

    def col(at):
        q, k = at['p'], at['n']
        k = k / np.maximum(np.linalg.norm(k, axis=-1, keepdims=True), 1e-9)
        c = paint(q, k)
        o = occlusion(f, q, k, reach) if f else 1.
        return np.clip(c, 0, 1) * (np.clip(.38 + .62 * o, 0, 1) * (.80 + .20 * k[:, 1]) * shade)[:, None]
    sheet[y:y + h, x:x + w] = bake((w, h), uv, idx, dict(p=p, n=n), col)
    uv = (uv * [w, h] + [x, y]) / SHEET
    p = p * .01
    if more:
        idx = np.concatenate([idx, more[3] + len(p)])
        p, n, uv = (np.concatenate([a, b]) for a, b in zip((p, n, uv), more))
    glb.add(name, p, n, uv, idx, mat)
    total += len(idx)
    print('%-12s %4d triangles  %s .. %s cm' % (name, len(idx), (p.min(0) * 100).round(1), (p.max(0) * 100).round(1)))


def bent(p, pts, r):
    """a stick through these points, thick as r says at each"""
    d = 1e9
    for a, b, ra, rb in zip(pts[:-1], pts[1:], r[:-1], r[1:]):
        d = smin(d, cone(p, a, b, ra, rb), .25) if np.ndim(d) else cone(p, a, b, ra, rb)
    return d


# ------------------------------------------------------------ two stakes, side by side. x along the fish, y up (they lean with the fish), z away from the fire
bark, peeled, burnt = S('bark_dark-smooth', .8, 1.15), S('wood_grey-raw', .9, 1.25, (1.16, .98, .74)), S('ground_burned', .3, .55)
A = [(-7.0, -12, .5), (-6.8, 6, .1), (-6.4, 17, -.1), (-6.4, 23.5, 0), (-6.4, 27.6, 0)]
B = [(6.2, -12, -.3), (6.8, 8, .2), (6.3, 17, .1), (6.4, 23.5, 0), (6.4, 27.6, 0)]
R = [1.35, 1.22, .98, .72, .10]


def stakes(p):
    return np.minimum(bent(p, A, R), bent(p, B, [r * .94 for r in R]))


def paint_stakes(p, n):
    y = p[:, 1] + 1.8 * np.sin(np.arctan2(p[:, 2], np.abs(p[:, 0]) - 6.5) * 2 + p[:, 0]) + 2 * (soft(p, .25) - .5)
    a = np.arctan2(p[:, 2], np.abs(p[:, 0]) - 6.5)
    u = np.stack([a / 6.28 * .5, p[:, 1] / 22], 1)
    c = mix(bark.at(u[:, 0], u[:, 1]), peeled.at(u[:, 0] * .8 + .3, u[:, 1] * .8), step(14., 14.6, y))
    c = mix(c, c * [.50, .44, .40], step(1., .2, np.abs(y - 14.2)) * .7)                                  # the edge where the bark was cut
    near_fire = step(.3, -.8, n[:, 2]) * step(25, 6, p[:, 1]) * step(.35, .62, fine(p, .8) + .10)
    c = mix(c, burnt.on(p, n, 14), near_fire * .85)
    return mix(c, c * .55, step(4, -1, p[:, 1]))                                                          # earth


v, t = mesh(stakes, (-11, -13, -2.5), (11, 29, 2.5), .32, 220)
finish('Stakes', v, t, (384, 256, 128, 256), paint_stakes, stakes, 2., 1.05)

# ------------------------------------------------------------ the basket: oval, a thick rim, two ears of rope on its short sides
W, D, H = 26., 20., 25.
weave, reed = S('wicker_basket', .75, .95, (1.02, .93, .78), crop=(.345, .70, .60, .955)), S('reed_thatch', .5, 1.35, (1.2, 1., .72), crop=(0, 0, .3, .3))


def oval(p, grow=0.):
    y = np.clip(p[..., 1] / H, 0, 1)
    k = .80 + .26 * y - .06 * y * y
    q = np.stack([p[..., 0] / (W * k + grow), p[..., 2] / (D * k + grow)], -1)
    return (np.linalg.norm(q, axis=-1) - 1) * (D * k + grow) * .92


def basket(p):
    out = smax(oval(p), np.abs(p[..., 1] - H / 2) - H / 2, .8)
    inn = smax(oval(p, -1.6), -(p[..., 1] - 1.6), .5)
    d = smax(out, -inn, .5)
    rim = np.hypot(oval(p, -.7), p[..., 1] - H) - 1.35                                                 # the plaited edge
    d = smin(d, rim, .4)
    for s in (-1, 1):
        ear = np.hypot(np.hypot(p[..., 2] / 1.0, (p[..., 1] - H + .5) / .95) - 5.0, p[..., 0] - s * (W + .2)) - .75
        d = smin(d, np.maximum(ear, H - 1. - p[..., 1]), .5)
    return d


def paint_basket(p, n):
    a = np.arctan2(p[:, 2] / D, p[:, 0] / W)
    c = weave.at(a / 6.283 * 7, p[:, 1] / 21)
    edge = step(H - 1.6, H - .9, p[:, 1])
    plait = .62 + .38 * np.abs(np.sin(a * 21 + p[:, 1] * 1.6))
    c = mix(c, reed.at(a / 6.283 * 5, p[:, 1] / 9) * plait[:, None], edge)
    wet = step(17.5, 15.0, p[:, 1] + 1.6 * (soft(p, .3) - .5))
    c = mix(c, c * [.52, .50, .44], wet)
    green = step(18, 14, p[:, 1]) * step(.50, .66, soft(p, .22))
    return mix(c, c * [.55, .75, .42], green * .8)


# ------------------------------------------------------------ leaves over its rim: long and broad, hanging half in, half out
leaf = S('leaves_ivy', 1.0, .80, (.95, 1.0, .72), crop=(.09, .15, .22, .28))
P, N, U, T = [], [], [], []
g = np.random.default_rng(5)
for i, a in enumerate(np.array([14, 47, 78, 118, 152, 205, 241, 276, 322]) * np.pi / 180):
    L, wide = 21 + 6 * g.random(), 5.2 + 2.2 * g.random()
    out = np.array([np.cos(a) / W, 0, np.sin(a) / D])
    out /= np.linalg.norm(out)
    at = np.array([np.cos(a) * W * .99, H + 1.6, np.sin(a) * D * .99])
    side = np.cross(out, [0, 1, 0]) * 1.
    turn_ = g.uniform(-.35, .35)
    rows = []
    m = 6
    for k in range(m):
        s = k / (m - 1)
        x = (s - .42) * L
        y = -.030 * x * x * (1.25 if x > 0 else .7) - .02 * abs(x)
        c = at + out * x * np.cos(y * .02) * (.62 + .3 * np.exp(-abs(x) / 6)) + side * np.sin(turn_) * x + np.array([0, y, 0])
        w_ = wide * np.sin(np.pi * np.clip(s * .93 + .05, 0, 1)) ** .75
        rows += [c - side * w_ + [0, -.7, 0], c + [0, .5, 0], c + side * w_ + [0, -.7, 0]]
    k0 = len(P)
    P += rows
    for k in range(m - 1):
        for j in range(2):
            q = [k0 + k * 3 + j, k0 + k * 3 + j + 1, k0 + k * 3 + j + 4, k0 + k * 3 + j + 3]
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    U += [((i % 5 + .08 + .42 * j) / 5, (i // 5 + .04 + .92 * k / (m - 1)) / 2) for k in range(m) for j in range(3)]
P, U, T = np.array(P), np.array(U), np.array(T)
fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
N = np.zeros_like(P)
for k in range(3):
    np.add.at(N, T[:, k], fn)
N /= np.linalg.norm(N, axis=1, keepdims=True)
if N[:, 1].mean() < 0:
    T, N = T[:, ::-1], -N
k0 = len(P)
w, h = 160, 96
yy, xx = (np.mgrid[:h, :w] + .5) / [[[h]], [[w]]]
cx, cy = (xx * 5) % 1, (yy * 2) % 1
rib = np.abs(cx - .50)
veins = np.abs(((cy * 5.5 + np.abs(cx - .5) * 2.6) % 1) - .5)
c = leaf.at(xx * 2.2, yy * 1.6) * (.72 + .4 * soft(np.stack([xx * 20, yy * 12, xx * 0], -1), 1.))[..., None]
c = mix(c, c * [1.35, 1.32, 1.15], step(.045, .01, rib))
c = mix(c, c * .72, step(.09, .03, veins) * .7)
c = mix(c, c * [1.15, .85, .45], step(.40, .47, rib) * .5)
sheet[416:512, 208:368] = c
uv = (U * [w, h] + [208, 416]) / SHEET
leaves = np.concatenate([P, P]) * .01, np.concatenate([N, -N]), np.concatenate([uv, uv]), np.concatenate([T, T[:, ::-1] + k0])
v, t = mesh(basket, (-29, -1, -23), (29, H + 7, 23), .62, 620)
finish('Basket', v, t, (0, 0, 256, 256), paint_basket, basket, 5., 1., leaves)

# ------------------------------------------------------------ the herb brush: twigs of green tied to a stick. Along -z the herbs, +z the hand
twig, herb, string = S('bark_dark-smooth', .8, 1.2), S('leaves_ivy', 1.05, .74, (.96, 1., .66), crop=(.09, .15, .22, .28)), S('cloth_burlap-dense', .7, .9, (1., .92, .75), crop=(0, 0, .25, .25))


def bunch(p):
    d = bent(p, [(0, 0, 11.5), (.25, .12, 4), (0, 0, -4)], [1.05, .92, .95])
    d = smin(d, cone(p, (0, 0, -1.2), (0, 0, .6), 1.35, 1.35), .15)
    tuft = ellipsoid(p, (0, 0, -8.2), (3.5, 2.5, 6.4))
    lumps = .95 * np.sin(p[..., 0] * 1.9 + 1.4 * np.sin(p[..., 2] * .9)) * np.sin(p[..., 1] * 2.1 + .6) * np.sin(p[..., 2] * 1.35 + p[..., 0] * .5)
    return smin(d, (tuft + lumps) * .62, .5)


def paint_bunch(p, n):
    c = twig.at(np.arctan2(p[:, 1], p[:, 0]) / 6.28, p[:, 2] / 14)
    green = step(-1.4, -2.6, p[:, 2] + .8 * (fine(p, .7) - .5))
    k = herb.on(p, n, 9) * (.55 + .85 * fine(p, 1.05))[:, None]
    k = mix(k, k * [1.25, 1.12, .62], step(.55, .75, soft(p, .5)) * .6)
    c = mix(c, k, green)
    tie = step(-1.55, -1.35, p[:, 2]) * step(.95, .75, p[:, 2])
    return mix(c, string.at(p[:, 0] / 5, p[:, 2] / 2.2) * (.70 + .30 * np.abs(np.sin(p[:, 2] * 5.4)))[:, None], tie)


v, t = mesh(bunch, (-5, -4, -16), (5, 4, 13), .34, 420)
finish('Brush', v, t, (0, 256, 208, 256), paint_bunch, bunch, 2., 1.05)

# ------------------------------------------------------------ the tamarind bowl, already half full
clay = S('clay_fired-pot', .75, .82, (1.02, .95, .86), crop=(.02, .70, .98, .98))


def bowl(p):
    r = np.hypot(p[..., 0], p[..., 2])
    y = p[..., 1]
    wall = 4.3 + 2.9 * np.sqrt(np.clip(y / 5.2, 0, 1))
    d = smax((r - wall) * .85, np.abs(y - 2.6) - 2.6, .7)
    d = smin(d, np.hypot(r - 7.0, y - 5.1) - .62, .4)
    inn = smax((r - (wall - 1.0)) * .85, 3.55 - y, .15)
    return smax(d, -inn, .25)


def paint_bowl(p, n):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    c = clay.at(a / 6.283 * 2, p[:, 1] / 9 + r / 14)
    c = mix(c, c * [.62, .55, .50], step(5.0, 5.5, p[:, 1]))                                        # a dark glazed lip
    sauce = step(.5, .8, n[:, 1]) * step(6.1, 5.9, r) * step(5., 4.4, p[:, 1])
    dark = np.array([.215, .090, .040]) * (.80 + .45 * soft(p, .55))[:, None]
    dark = mix(dark, np.array([.46, .24, .12]), step(.70, .78, fine(p, .9)) * .5)                   # light sits on it in spots
    return mix(c, dark, sauce)


v, t = mesh(bowl, (-8.4, -.6, -8.4), (8.4, 6.4, 8.4), .34, 300)
finish('Tamarind', v, t, (208, 256, 176, 160), paint_bowl, bowl, 2.4, 1.05)

# ------------------------------------------------------------ the big tray, cut out of one board, worn pale where the knife went
board = S('wood_oiled-worn-table', .80, 1.35, (1.05, .98, .84))


def tray(p):
    q = p / [1., 1., 1.]
    oval_ = lambda a, b: ((np.abs(q[..., 0]) / a) ** 2.6 + (np.abs(q[..., 2]) / b) ** 2.6) ** (1 / 2.6)
    e = (oval_(29., 21.) - 1) * 19
    d = smax(e, np.abs(p[..., 1] - 1.7) - 1.7, 1.0)
    d = smax(d, -smax((oval_(26.6, 18.6) - 1) * 17, 1.5 - p[..., 1], .5), .4)
    for s in (-1, 1):                                                                              # a grip at both ends
        d = smin(d, box(p, (s * 30.2, 1.9, 0), (2.6, 1.0, 5.2), .9), 1.2)
    return d


def paint_tray(p, n):
    c = board.at(p[:, 2] / 44 + .5, p[:, 0] / 66 + .5)
    worn = step(.35, .75, soft(p, .11)) * step(.6, .9, n[:, 1])
    c = mix(c, c * [1.28, 1.22, 1.14], worn * .8)
    cut = np.abs(((p[:, 0] * .92 + p[:, 2] * .38 + 1.5 * soft(p, .2)) / 3.3) % 1 - .5)
    c = mix(c, c * .66, step(.035, .012, cut) * step(.45, .62, soft(p, .19)) * step(.7, .9, n[:, 1]) * step(2.6, 1.9, p[:, 1]))
    return mix(c, c * .62, step(2.0, 3.1, p[:, 1]) * step(.55, .75, fine(p, .35)) * .7)


v, t = mesh(tray, (-34, -.7, -22), (34, 4.6, 22), .55, 460)
finish('Tray', v, t, (256, 0, 256, 256), paint_tray, tray, 3., 1.05)

picture(os.path.join(OUT, 'gear.png'), sheet)
glb.save(os.path.join(OUT, 'gear.glb'))
print('all together', total)
