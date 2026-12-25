"""What belongs to grilling fish: the iron rings beside the fire, the reed basket in the pool with leaves over its rim, the herb brush, the tamarind bowl
and the big tray. Centimetres in here, metres in the game.   python tools/art/make_seafood.py SCANS_DIR OUT_DIR
Everything shares one picture, gear.png (768 x 512)."""
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import Glb, Noise, bake, box, cone, ellipsoid, mesh, mix, normals_of, occlusion, picture, smax, smin, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
SHEET = np.array([768, 512])
sheet = np.zeros((SHEET[1], SHEET[0], 3))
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


# ------------------------------------------------------------ the iron ring that holds an open carp upright beside the fire. x across, y up its pole, z away from the fire
# All its bars run the same way, up and down: nothing crosses anything
old_iron, rust = S('iron_worn-dark', .55, 1.0), S('iron_rust-heavy', .55, 1.0)
UP = 41.                                                                                               # the middle of the ring over the ground


def tubes(lines):
    """[places, radii, sides, closed] -> one mesh"""
    V, T = [], []
    for pts, rad, sides, closed in lines:
        pts = np.array(pts, float)
        n, k0 = len(pts), sum(len(v) for v in V)
        rad = np.broadcast_to(rad, n)
        way = np.roll(pts, -1, 0) - np.roll(pts, 1, 0) if closed else np.gradient(pts, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        a = np.cross(way, [0, 0, 1.])
        a /= np.linalg.norm(a, axis=1, keepdims=True)
        b = np.cross(way, a)
        w = np.arange(sides) / sides * 2 * np.pi + .4
        V.append((pts[:, None] + rad[:, None, None] * (np.cos(w)[None, :, None] * a[:, None] + np.sin(w)[None, :, None] * b[:, None])).reshape(-1, 3))
        for i in range(n if closed else n - 1):
            for j in range(sides):
                q = [k0 + i * sides + j, k0 + i * sides + (j + 1) % sides, k0 + (i + 1) % n * sides + (j + 1) % sides, k0 + (i + 1) % n * sides + j]
                T += [(q[0], q[2], q[1]), (q[0], q[3], q[2])]
        if not closed:
            for i, turned in ((0, 1), (n - 1, -1)):
                c = [k0 + i * sides + j for j in range(sides)][::turned]
                T += [(c[0], c[j], c[j + 1]) for j in range(1, sides - 1)]
    return np.concatenate(V), np.array(T)


hoop = [(17.8 * np.cos(a) * (1 + .012 * np.sin(3 * a)), UP + 19.6 * np.sin(a), 1.2) for a in np.linspace(0, 2 * np.pi, 22, endpoint=False)]
bow = lambda s: [(s * 6.0, UP + 18.4, 1.0), (s * 6.8, UP + 16.8, -3.4), (s * 7.5, UP + 11, -6.6), (s * 7.7, UP - 1, -7.0), (s * 7.2, UP - 11, -5.2), (s * 6.1, UP - 16.8, -2.6), (s * 5.4, UP - 18.7, 1.0)]
v, t = tubes([(hoop, .72, 5, True), (bow(1), .46, 4, False), (bow(-1), .46, 4, False), ([(0, -13, 1.2), (.15, 2, 1.2), (-.1, 12, 1.2), (0, UP - 19.8, 1.2)], [.95, 1.0, 1.0, 1.05], 6, False)])


def paint_ring(p, n):
    c = old_iron.on(p, n, 16) * (.42 + .5 * fine(p, 1.1))[:, None]
    c = mix(c, rust.on(p, n, 14), step(.52, .74, soft(p, .28)) * .75)
    c = mix(c, c * .40, step(UP + 6, UP - 22, p[:, 1]) * step(1.8, -1., p[:, 2]) * .8)                  # soot, most of it low down on the side of the fire
    c = mix(c, c * [1.7, 1.55, 1.35], step(.75, .9, fine(p, 2.2)) * .5)                                # and worn bright where it is touched
    return mix(c, c * .5, step(4, -1, p[:, 1]))


finish('Ring', v, t, (384, 256, 128, 256), paint_ring, None, 2., 1.1)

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

# ------------------------------------------------------------ the bowl for a sauce
clay = S('clay_fired-pot', .75, .82, (1.02, .95, .86), crop=(.02, .70, .98, .98))


def bowl(p):
    r = np.hypot(p[..., 0], p[..., 2])
    y = p[..., 1]
    wall = 4.3 + 2.9 * np.sqrt(np.clip(y / 5.2, 0, 1))
    d = smax((r - wall) * .85, np.abs(y - 2.6) - 2.6, .7)
    d = smin(d, np.hypot(r - 7.0, y - 5.1) - .62, .4)
    inn = smax((r - (wall - 1.0)) * .85, 1.0 - y, .4)
    return smax(d, -inn, .25)


def paint_bowl(p, n):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    c = clay.at(a / 6.283 * 2, p[:, 1] / 9 + r / 14)
    c = mix(c, c * [.62, .55, .50], step(5.0, 5.5, p[:, 1]))                                        # a dark glazed lip
    return mix(c, c * .74, step(6.2, 5.6, r) * step(5.0, 4.0, p[:, 1]) * step(-.2, .3, n[:, 1]) * .6)


v, t = mesh(bowl, (-8.4, -.6, -8.4), (8.4, 6.4, 8.4), .34, 300)
finish('Bowl', v, t, (208, 256, 176, 160), paint_bowl, bowl, 2.4, 1.05)

# ------------------------------------------------------------ a clay pot with two ears for the cooked sauce
def pot(p):
    r = np.hypot(p[..., 0], p[..., 2])
    y = p[..., 1]
    wall = np.interp(y, [0, 1.2, 3.6, 6.6, 8.6, 9.4], [6.6, 7.9, 9.3, 9.2, 8.3, 8.5])
    d = smax((r - wall) * .9, np.abs(y - 4.7) - 4.7, .7)
    d = smin(d, np.hypot(r - 8.5, y - 9.2) - .62, .4)
    for s in (-1, 1):
        d = smin(d, bent(p, [(s * 8.4, 7.9, -2.3), (s * 10.9, 7.6, -1.5), (s * 10.9, 7.6, 1.5), (s * 8.4, 7.9, 2.3)], [.85, .72, .72, .85]), .5)
    inn = smax((r - (wall - 1.05)) * .9, 1.1 - y, .5)
    return smax(d, -inn, .25)


def paint_pot(p, n):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    c = clay.at(a / 6.283 * 2 + .3, p[:, 1] / 13 + r / 20) * [1.06, .98, .92]
    c = mix(c, c * [.36, .31, .30], step(3.6, .2, p[:, 1] + 2.2 * (soft(p, .2) - .5)))                      # black from the coals
    glaze_ = step(6.4, 7.0, p[:, 1] + .9 * np.sin(a * 5.) * .5 + 1.1 * (soft(p, .35) - .5))
    c = mix(c, c * [.70, .52, .40], glaze_ * .8)
    return mix(c, c * .6, step(7.6, 6.8, r) * step(8.6, 6., p[:, 1]) * .5)


v, t = mesh(pot, (-12.4, -.6, -9.8), (12.4, 10.6, 9.8), .42, 380)
finish('Sauce_Pot', v, t, (512, 384, 128, 128), paint_pot, pot, 3., 1.05)

# ------------------------------------------------------------ a wooden spoon with a wide flat bowl, -z the bowl, +z the hand
spoon_wood = S('wood_oiled-worn-table', .95, 1.1, (1.10, .98, .80))


def spoon(p):
    q = p - np.array([0, 0, -9.5])
    d = ellipsoid(q, (0, 0, 0), (3.3, 1.15, 4.5))
    d = smax(d, q[..., 1] - .30, .2)
    d = smax(d, -ellipsoid(q, (0, 1.0, 0), (2.9, 1.45, 4.0)), .25)
    return smin(d, bent(p, [(0, -.35, -5.6), (0, .7, -1.), (0, 1.7, 14.)], [.72, .62, .82]), .7)


def paint_spoon(p, n):
    c = spoon_wood.at(p[:, 0] / 12 + .5, p[:, 2] / 34 + .5)
    return mix(c, c * [.62, .44, .36], step(-4.6, -7.5, p[:, 2] + 1.6 * (soft(p, .5) - .5)) * .75)          # years of sauce


v, t = mesh(spoon, (-4.4, -2.4, -15), (4.4, 3.4, 16), .34, 260)
finish('Sauce_Spoon', v, t, (640, 384, 128, 96), paint_spoon, spoon, 1.6, 1.05)


# ------------------------------------------------------------ pulp.png: what a thick sauce is made of. Tiles. r how light, g pale slivers of onion, b green flecks, a how high it stands
def pulp():
    m = 128
    q = np.random.default_rng(21)
    Y, X = np.mgrid[:m, :m].astype(float)

    def wrapped(cy, cx):
        return (Y - cy + m / 2) % m - m / 2, (X - cx + m / 2) % m - m / 2

    def cloud(s):
        z = ndimage.gaussian_filter(q.normal(size=(m, m)), s, mode='wrap')
        return z / z.std()
    base = np.clip(.42 + .13 * cloud(2.2) + .13 * cloud(6.) + .05 * cloud(.9), 0, 1)
    high = np.clip(.42 + .20 * cloud(3.4) + .10 * cloud(1.5), 0, 1)
    onion, green = np.zeros((m, m)), np.zeros((m, m))
    for i in range(30):                                                                            # bent slivers
        dy, dx = wrapped(q.uniform(0, m), q.uniform(0, m))
        a, l, w = q.uniform(0, np.pi), q.uniform(6, 13), q.uniform(1.9, 3.2)
        u, v_ = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        v_ = v_ - .040 * u * u * q.choice([-1, 1])
        onion = np.maximum(onion, np.clip(1.35 - np.hypot(u / l, v_ / w), 0, 1))
    for i in range(20):                                                                            # lumps of tomato
        dy, dx = wrapped(q.uniform(0, m), q.uniform(0, m))
        k = np.clip(1 - np.hypot(dx, dy * q.uniform(.7, 1.2)) / q.uniform(6, 11), 0, 1) ** .6
        high = np.clip(high + .38 * k, 0, 1)
        base = np.clip(base + .20 * k, 0, 1)
    for i in range(26):
        dy, dx = wrapped(q.uniform(0, m), q.uniform(0, m))
        a = q.uniform(0, np.pi)
        u, v_ = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        green = np.maximum(green, np.clip(1.4 - np.hypot(u / q.uniform(2.2, 4.5), v_ / q.uniform(1.2, 2.0)), 0, 1))
    onion = np.clip(onion * 1.6, 0, 1)
    high = np.clip(high + .30 * onion + .12 * green, 0, 1)
    return np.stack([base, onion, np.clip(green * 1.5, 0, 1), high], -1)


from PIL import Image  # noqa: E402
Image.fromarray((pulp() * 255).round().astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'pulp.png'))

# ------------------------------------------------------------ a flake of cooked fish on somebody's bread. Its colour comes from the fish
def flake(p):
    d = (np.linalg.norm((p - [0, .75, 0]) / [1.9, .85, 1.5], axis=-1) - 1) * .85
    return d + .10 * np.sin(p[..., 0] * 2.6 + p[..., 2] * 1.2) + .06 * np.sin(p[..., 2] * 3.4 + 1)


def paint_flake(p, n):
    line = np.abs(((p[:, 0] * .8 + p[:, 2] * .35 + .2 * soft(p, .5)) / .55) % 1 - .5)
    c = np.ones((len(p), 3)) * [.93, .90, .84] * (.78 + .34 * soft(p, .9)[:, None])
    return mix(c, c * [.70, .60, .48], step(.18, .05, line) * .75)


v, t = mesh(flake, (-2.6, -.6, -2.2), (2.6, 2.2, 2.2), .10, 92)
finish('Flake', v, t, (640, 480, 32, 32), paint_flake, flake, .6, 1.1)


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

# ------------------------------------------------------------ the low table everybody eats at: a slab with its bark still on, on two pieces of the same trunk
plank, rind, endgrain = S('wood_beam-hewn', .78, 1.2, (1.04, .98, .88)), S('bark_dark-rough', .85, 1.15), S('wood_end-grain-cracked', .8, 1.1)


def eating():
    """by hand, so that its edges stay sharp: [corners], [triangles]"""
    V, T = [], []

    def face(*rows):                                                                               # rows of points, joined to one bent surface
        k0, w = len(V), len(rows[0])
        for r in rows:
            V.extend(r)
        for i in range(len(rows) - 1):
            for j in range(w - 1):
                q = k0 + i * w + j
                T.extend([(q, q + 1, q + w + 1), (q, q + w + 1, q + w)])

    def lid(ring, y):
        k0 = len(V)
        V.extend([(x, y, z) for x, z in ring] + [(np.mean([x for x, _ in ring]), y, np.mean([z for _, z in ring]))])
        n = len(ring)
        T.extend([(k0 + j, k0 + n, k0 + (j + 1) % n) if y > 57 else (k0 + j, k0 + (j + 1) % n, k0 + n) for j in range(n)])
    xs = np.array([-55.4, -40, -22, -6, 11, 27, 42, 55.2])
    far = [(x, 25.6 + .9 * np.sin(x * .13 + .6) + .6 * np.sin(x * .31 + 2.)) for x in xs]
    near = [(x, -25.2 - .9 * np.sin(x * .11 + 3.) - .6 * np.sin(x * .27)) for x in xs]
    grow = lambda e, g: [(x, z + np.sign(z) * g) for x, z in e]
    lid([*near, *far[::-1]], 62.)
    lid([*grow(near, .4), *grow(far, .4)[::-1]], 56.)
    for e in (far[::-1], near):
        face([(x, 62., z) for x, z in e], [(x, 59.4, z) for x, z in grow(e, 1.9)], [(x, 56., z) for x, z in grow(e, .4)])
    for x, e0, e1 in ((-55.4, far[0], near[0]), (55.2, near[-1], far[-1])):
        face([(x, 62., e0[1]), (x, 62., e1[1])], [(x, 56., e0[1] + .4 * np.sign(e0[1])), (x, 56., e1[1] + .4 * np.sign(e1[1]))])
    for s in (-1, 1):
        ring = lambda y, r: [(s * 35 + np.cos(a) * r * (1 + .07 * np.sin(a * 3 + s)), y, s * -1.5 + np.sin(a) * r * 1.3) for a in np.linspace(0, -2 * np.pi, 10)]
        face(ring(56.2, 8.7), ring(8, 9.3), ring(-8, 11.))
    return np.array(V, float), np.array(T, int)


def paint_eating(p, n):
    top = step(.8, .9, n[:, 1]) * (p[:, 1] > 60)
    c = rind.at(p[:, 0] / 46 + .1, p[:, 1] / 40 + np.abs(p[:, 2]) / 60)
    end = (np.abs(n[:, 0]) > .95) * (p[:, 1] > 55.5) * (np.abs(p[:, 0]) > 54.8)
    c = mix(c, endgrain.at(p[:, 2] / 60 + .5, p[:, 1] / 12), end * 1.)
    w = plank.at(p[:, 2] / 40 + .3, p[:, 0] / 112 + .5)
    ring = np.abs(np.hypot(p[:, 0] - 46, p[:, 2] - 14) - 3.9)                                           # a wet cup once stood here
    w = mix(w, w * .60, step(.8, .3, ring) * step(.35, .6, soft(p, .3)) * .8)
    w = mix(w, w * [.66, .56, .46], step(.55, .8, soft(p, .10)) * .7)                                   # and fat went into the wood
    w = mix(w, w * .62, step(24.2, 25.6, np.abs(p[:, 2])) * .8)
    c = mix(c, w, top)
    leg = 1. * (p[:, 1] < 56.3) * (n[:, 1] > -.9)
    a = np.arctan2(p[:, 2], np.abs(p[:, 0]) - 35)
    c = mix(c, rind.at(a / 6.283 * 1.4, p[:, 1] / 42), leg * (np.abs(p[:, 2]) < 17))
    c = mix(c, c * [.62, .72, .42], leg * step(26, 6, p[:, 1]) * step(.42, .65, soft(p, .16)) * .8)     # moss low down
    c = mix(c, c * .55, step(-.7, -.9, n[:, 1]))
    return mix(c, c * .5, step(5, -2, p[:, 1]) + .45 * step(44, 56, p[:, 1]) * (p[:, 1] < 55.9))


v, t = eating()
finish('Eating_Table', v, t, (512, 0, 256, 256), paint_eating, None, 7., 1.05)

# ------------------------------------------------------------ a shrimp without its head: straight here, -z the thick end, tail at +z; shrimp.gdshader curls it
SHELL = S('clay_tiles', .9, .7)
L = 8.6


def shrimp(p):
    s = np.clip((p[..., 2] + L / 2) / L, 0, 1)
    k = np.clip(1.25 - 1.05 * s ** 1.25, .16, 1.2) * np.clip(.80 + s * 3., 0, 1)
    rings = .09 * np.abs(np.sin(np.pi * np.clip(s, 0, .82) * 6 / .82)) ** .5
    d = np.hypot(p[..., 0] / .80, (p[..., 1] - .12 * np.sin(np.pi * s)) / 1.05) - k - rings
    d = smax(d * .8, np.abs(p[..., 2]) - L / 2, .35)
    for a, l in ((-.62, 1.9), (0., 1.6), (.62, 1.9)):                                                  # three broad blades of a tail
        c = np.array([np.sin(a) * l * .62, 0, L / 2 + .15 + np.cos(a) * l * .55])
        q = p - c
        q = np.stack([q[..., 0] * np.cos(a) - q[..., 2] * np.sin(a), q[..., 1], q[..., 0] * np.sin(a) + q[..., 2] * np.cos(a)], -1)
        d = smin(d, ellipsoid(q, (0, 0, 0), (.56, .20, 1.25)), .12)
    return d


def shrimp_ring(p):
    s = np.clip((p[:, 2] + L / 2) / L, 0, 1)
    return s, np.abs(np.sin(np.pi * np.clip(s, 0, .82) * 6 / .82))


def raw_shrimp(p, n):
    s, k = shrimp_ring(p)
    c = np.array([.47, .47, .44]) * (.72 + .5 * soft(p, 1.1))[:, None]
    c = mix(c, [.30, .33, .33], step(.35, .05, k) * .75)
    c = mix(c, [.60, .47, .38], step(.52, .72, fine(p, 1.7)) * .45)
    vein = step(.28, .10, np.abs(p[:, 0])) * step(.2, .6, n[:, 1])
    c = mix(c, [.20, .20, .19], vein * .6 * step(.9, .7, s))
    c = mix(c, [.78, .70, .64], step(.02, .0, s))                                                      # the cut end
    return mix(c, np.array([.42, .30, .26]) * (.7 + .5 * fine(p, 2.))[:, None], step(.99, 1.02, (p[:, 2] + L / 2) / L))


def done_shrimp(p, n):
    s, k = shrimp_ring(p)
    c = np.array([.90, .70, .58]) * (.80 + .32 * soft(p, 1.1))[:, None]
    band = step(.75, .28, k + .5 * (fine(p, 1.4) - .5))
    c = mix(c, np.array([.86, .33, .14]) * (.75 + .4 * fine(p, 1.8))[:, None], band * (.45 + .5 * step(-.6, .4, n[:, 1])))
    c = mix(c, [.93, .84, .74], step(.1, -.5, n[:, 1]) * .55)
    c = mix(c, [.94, .87, .78], step(.02, .0, s))
    return mix(c, np.array([.80, .24, .09]) * (.7 + .5 * fine(p, 2.))[:, None], step(.97, 1.02, (p[:, 2] + L / 2) / L))


v, t = mesh(shrimp, (-2.6, -2, -5), (2.6, 2, 8), .16, 230)
keep = sheet.copy()
finish('Shrimp', v, t, (512, 256, 128, 128), done_shrimp, shrimp, .8, 1.1)
done_one = sheet[256:384, 512:640].copy()
last, g_ = total, glb
glb = type('', (), dict(add=lambda *a: None))()
finish('(the same, raw)', v, t, (512, 256, 128, 128), raw_shrimp, shrimp, .8, 1.1)
sheet[256:384, 640:768] = sheet[256:384, 512:640]
sheet[256:384, 512:640] = done_one
glb, total = g_, last

picture(os.path.join(OUT, 'gear.png'), sheet)
glb.save(os.path.join(OUT, 'gear.glb'))
print('all together', total)
