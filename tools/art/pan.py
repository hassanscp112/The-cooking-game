"""The frying pan and the little bowl of coals it stands on.
   python3 tools/art/pan.py SCANS_DIR game/pan
Metres, Y up. The pan's zero is the middle of its underside, its handle runs along +Z. The fire bowl's zero is on the table.
One picture for all of it (pan.png), about 225 dots a metre like the rest of the gear on the cart.
Vertex colours: r shade, g 1 = the inside of the pan (fat lies there), b 1 = wood."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb, Noise
from tripod import Part, V, ends, rods, smooth, unit      # the same two arguments: SCANS OUT

SCANS, OUT = sys.argv[1:3]
SIZE = 256
DOTS = 225.
N1, N2 = Noise(8), Noise(31)
AROUND = 30

# the inside line: a flat bottom, a wall that bends up like the end of a slide. That bend is what throws the food back when you flick
INSIDE = [(.0, .0055), (.060, .0052), (.098, .0058), (.114, .0085), (.127, .0150), (.138, .0250), (.146, .0360), (.151, .0480)]
OUTSIDE = [(.0, .0), (.098, .0), (.118, .0040), (.132, .0120), (.144, .0240), (.152, .0370), (.157, .0480), (.1565, .0510), (.153, .0515), (.151, .0480)]
BOWL_OUT = [(.0, .012), (.100, .010), (.150, .016), (.184, .036), (.196, .054), (.200, .0565), (.198, .0600), (.191, .0585)]
BOWL_IN = [(.191, .0585), (.176, .036), (.140, .022), (.0, .020)]
TALL = .062                                               # the pan stands this high, on three lugs

# where each piece has its place in the picture: x, y, width, height in dots
INNER, OUTER, BOWL, STRAP, WOOD, LUG = (2, 2, 72, 72), (78, 2, 84, 84), (2, 90, 112, 112), (168, 2, 16, 76), (190, 2, 20, 44), (216, 2, 32, 32)


def spot(box, u, v):
    """0..1 inside a box of the picture"""
    x, y, w, h = box
    return np.stack([(x + .5 + np.clip(u, 0, 1) * (w - 1)) / SIZE, (y + .5 + np.clip(v, 0, 1) * (h - 1)) / SIZE], -1)


def disc(part, line, box, reach, col, flip, wob=.0):
    """a round thing, its picture is spread out flat: as far from the middle as it is along its line"""
    line = np.asarray(line, float)
    an = np.arange(AROUND + 1) * 2 * math.pi / AROUND
    w = 1 + wob * (np.sin(2 * an + .7) + .6 * np.sin(3 * an + 2.))
    w[-1] = w[0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    if line[0, 0] > line[-1, 0]:
        L = L[-1] - L
    P = np.stack([line[:, :1] * np.cos(an) * w, np.repeat(line[:, 1:], AROUND + 1, 1), line[:, :1] * np.sin(an) * w], -1)
    U = spot(box, .5 + L[:, None] / reach * .5 * np.cos(an), .5 + L[:, None] / reach * .5 * np.sin(an))
    part.grid(P, U, col(P), flip=flip)
    return L.max()


def tint(shade, inside=0., wood=0.):
    return lambda P: np.stack([np.broadcast_to(shade, P.shape[:-1]), np.broadcast_to(inside, P.shape[:-1]), np.broadcast_to(wood, P.shape[:-1]), np.ones(P.shape[:-1])], -1)


def bar(part, path, wide, tall, box, sides=8, shade=1., wood=0.):
    """a flat or round rod along +Z: wide and tall are half sizes at each point of the path"""
    path = np.asarray(path, float)
    P, U = rods(path, 1., sides, 1., start=V(1, 0, 0))
    mid = path[:, None]
    d = P - mid
    x = d[..., 0:1]
    rest = d * V(0, 1, 1)
    P = mid + np.concatenate([x * np.asarray(wide)[:, None, None], 0 * x, 0 * x], -1) + rest * np.asarray(tall)[:, None, None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = spot(box, np.broadcast_to(np.abs(np.arange(sides + 1) / sides * 2 - 1), P.shape[:2]), np.broadcast_to((L / L[-1])[:, None], P.shape[:2]))
    n = d / np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-9)
    c = tint(shade, 0, wood)(P)
    c[..., 0] = shade * (.70 + .30 * smooth(-.9, .4, n[..., 1]))
    part.grid(P, U, c)
    return P


def pan():
    p = Part()
    disc(p, OUTSIDE, OUTER, R_OUT, lambda P: tint(np.where(P[..., 1] > .046, 1.0, .55 + .45 * smooth(.0, .040, P[..., 1])))(P), True, .002)
    disc(p, INSIDE, INNER, R_IN, tint(1.0, 1.0), False, .002)
    # the handle: a flat iron strap riveted to the wall, that turns up and ends in a wooden grip, with an eye to hang it on
    path = [V(0, .016, .132), V(0, .026, .150), V(0, .040, .172), V(0, .052, .205), V(0, .0585, .238)]
    P = bar(p, path, [.020, .019, .0135, .0105, .0100], [.0040, .0045, .0050, .0052, .0055], STRAP, shade=.95)
    g0, g1 = V(0, .0580, .234), V(0, .0815, .388)
    d = unit(g1 - g0)
    ts = [0, .03, .20, .55, .85, .97, 1.]
    rs = [.0110, .0133, .0136, .0128, .0140, .0136, .0110]
    P = bar(p, [g0 + (g1 - g0) * t for t in ts], rs, rs, WOOD, wood=1.)
    for k, o in ((0, -d), (-1, d)):
        ends(p, P[k], o, (.7, 0, 1, 1))
    p.u[-1][:] = p.u[-2][:] = spot(WOOD, .5, .03)
    ring = [g1 + d * (.013 - .017 * math.cos(t)) + V(.0115 * math.sin(t), 0, 0) for t in np.linspace(0, 2 * math.pi, 10)[:-1]]
    ring.append(ring[0])
    P, U = rods(ring, .0036, 5, 1., closed=True, start=V(0, 1, 0))
    p.grid(P, spot(STRAP, U[..., 0] % 1, .5 + 0 * U[..., 0]), tint(.9)(P))
    # two rivets in the wall
    for x in (-.0105, .0105):
        c, n = V(x, .0265, .1385), unit(V(0, .55, -1))
        a, b = unit(np.cross(n, V(0, 1, 0))), None
        b = np.cross(n, a)
        rim = [c + (a * math.cos(t) + b * math.sin(t)) * .0062 for t in np.arange(7) * math.pi / 3]
        T = [[c + n * .0036, rim[i + 1], rim[i]] for i in range(6)]
        if np.cross(T[0][1] - T[0][0], T[0][2] - T[0][0]) @ n < 0:
            T = [[t[0], t[2], t[1]] for t in T]
        p.flat(T, np.broadcast_to(spot(STRAP, .5, .1), (6, 3, 2)), np.broadcast_to([1., 0, 0, 1], (6, 3, 4)))
    return p


def bowl():
    p = Part()
    disc(p, BOWL_OUT, BOWL, R_BOWL, lambda P: tint(.45 + .55 * smooth(.005, .055, P[..., 1]))(P), True, .003)
    disc(p, BOWL_IN, BOWL, R_BOWL, tint(.35), True, .003)
    g = np.random.default_rng(4)
    for i in range(3):                                    # three lugs carry the pan, three feet the bowl
        a = 2 * math.pi * i / 3 + math.pi / 2 + .55
        out, side = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
        lug = [out * .186 + V(0, .040, 0), out * .172 + V(0, .055, 0), out * .140 + V(0, .0585, 0), out * .112 + V(0, .0575, 0), out * .104 + V(0, .050, 0)]
        foot = [out * .128 + V(0, .018, 0), out * .150 + V(0, .012, 0), out * .168 + V(0, .004, 0), out * .182 + V(0, .0035, 0)]
        for line, w, h in ((lug, [.011, .010, .009, .0095, .007], [.0032] * 5), (foot, [.013, .012, .012, .014], [.0045, .0045, .0040, .0035])):
            P, U = rods(line, 1., 6, 1., start=side)
            mid = np.asarray(line)[:, None]
            q = P - mid
            s = (q @ side)[..., None] * side
            P = mid + s * np.asarray(w)[:, None, None] + (q - s) * np.asarray(h)[:, None, None]
            p.grid(P, spot(LUG, U[..., 0] % 1, U[..., 1] % 1), tint(.85)(P))
            for k, j in ((0, 1), (-1, -2)):
                ends(p, P[k], unit(line[k] - line[j]), (.7, 0, 0, 1))
                p.u[-1][:] = spot(LUG, .5, .5)
    return p


# ------------------------------------------------------------ the picture
def dents(w, h, size, deep, seed, round_=False):
    """hammer marks: (h, w) of light and shade, one mark every `size` dots"""
    g = np.random.default_rng(seed)
    k = 4
    W, H = w * k, h * k
    pts = []
    for y in np.arange(-size, h + size, size * .86):
        for x in np.arange(-size, w + size, size):
            pts.append((x + g.uniform(-.32, .32) * size, y + g.uniform(-.32, .32) * size, g.uniform(.85, 1.2)))
    y, x = (np.mgrid[:H, :W] + .5) / k
    best = np.full((H, W), 9.)
    for px, py, s in pts:
        best = np.minimum(best, ((x - px) ** 2 + (y - py) ** 2) / (size * s * .62) ** 2)
    z = np.minimum(best, 1.) * deep * size                # each mark is a shallow hollow
    gy, gx = np.gradient(z, 1 / k)
    light = (-gx * -.5 - gy * -.75) / np.sqrt(1 + gx ** 2 + gy ** 2)
    light = light.reshape(h, k, w, k).mean((1, 3))
    return light


def region(img, box, c):
    x, y, w, h = box
    img[y:y + h, x:x + w] = np.clip(c, 0, 1)


def grid(box):
    x, y, w, h = box
    v, u = (np.mgrid[:h, :w] + .5) / np.array([h, w]).reshape(2, 1, 1)
    return u, v


def paint():
    img = np.zeros((SIZE, SIZE, 3)) + [.13, .12, .115]
    iron = scans.Scan(os.path.join(SCANS, 'iron_worn-dark'), .55, 1.0, (1.04, .98, .92))
    rust = scans.Scan(os.path.join(SCANS, 'iron_rust-smooth'), .85, .62, (1.05, .92, .85))
    oak = scans.Scan(os.path.join(SCANS, 'wood_beam-rough'), .85, .80, (1.08, .90, .70))

    def metal(box, bright, contrast, size, deep, seed, reach=None):
        u, v = grid(box)
        x, y = u * box[2] / DOTS, v * box[3] / DOTS
        c = iron.at(x / .42 + seed * .13, y / .42 + seed * .37)
        g = (c @ [.3, .59, .11])[..., None]
        c = c * (1 + contrast * ((g - g.mean()) / (g.std() + 1e-6)) * .18)
        c = c / (g.mean() + 1e-6) * bright
        return c * (1 + dents(box[2], box[3], size, deep, seed)[..., None]), np.hypot(u - .5, v - .5) * 2, (x, y)

    # inside: black and smooth where the food lies, the wall is a little lighter, the rim is rubbed bright
    c, r, (x, y) = metal(INNER, .105, .50, 7.0, .34, 3)
    L = r * R_IN
    c = c * (1 - .28 * smooth(.10, .0, L) * 1. + .42 * smooth(.112, .150, L) + .5 * smooth(R_IN - .010, R_IN - .003, L))[..., None]
    brown = N1(np.stack([x * 1., 0 * x, y], -1), 34.) * smooth(.085, .115, L) * smooth(.158, .135, L)      # where the fat of years has baked on
    c = c * (1 - .55 * brown[..., None]) + np.array([.060, .036, .020]) * .55 * brown[..., None]
    region(img, INNER, c)
    c, r, (x, y) = metal(OUTER, .120, .5, 7.0, .55, 7)
    L = r * R_OUT
    soot = smooth(.135, .10, L) * .5
    c = c * (1 - soot + .55 * smooth(R_OUT - .014, R_OUT - .004, L))[..., None]
    region(img, OUTER, c)
    c, r, (x, y) = metal(BOWL, .135, .5, 7.5, .75, 11)
    u, v = grid(BOWL)
    red = rust.at(u * .8, v * .8)
    n = N2(np.stack([u, 0 * u, v], -1), 11.)
    k = (smooth(.50, .66, n) * .75)[..., None]
    c = c * (1 - k) + red * k * (1 + .6 * dents(BOWL[2], BOWL[3], 7.5, .75, 11)[..., None])
    c = c * (1 + .5 * smooth(R_BOWL - .016, R_BOWL - .006, r * R_BOWL))[..., None]
    region(img, BOWL, c)
    for b, s in ((STRAP, 5), (LUG, 9)):
        c, _, _ = metal(b, .165, .5, 5., .6, s)
        region(img, b, c)
    u, v = grid(WOOD)
    c = oak.at(u * .10 + .3, v * .42)
    g = (c @ [.3, .59, .11])[..., None]
    c = c * (1 + .6 * (g / g.mean() - 1)) * (.92 - .30 * smooth(.12, .0, v) - .35 * smooth(.86, 1., v))[..., None] * .92
    region(img, WOOD, c)
    # the colours run on past the edges of their places
    near = np.zeros((SIZE, SIZE), bool)
    for x, y, w, h in (INNER, OUTER, BOWL, STRAP, WOOD, LUG):
        near[y:y + h, x:x + w] = True
    from scipy import ndimage
    i = ndimage.distance_transform_edt(~near, return_distances=False, return_indices=True)
    return img[i[0], i[1]]


def length(line):
    return float(np.linalg.norm(np.diff(np.asarray(line, float), axis=0), axis=1).sum())


R_IN, R_OUT, R_BOWL = length(INSIDE), length(OUTSIDE), length(BOWL_OUT)

if __name__ == '__main__':
    path = os.path.join(OUT, 'pan.png')
    Image.fromarray((paint() * 255 + .5).astype(np.uint8)).save(path, optimize=True)
    glb = Glb()
    m = glb.material('pan')
    n = pan().put(glb, 'Pan', m) + bowl().put(glb, 'Fire_Bowl', m)
    glb.save(os.path.join(OUT, 'pan.glb'))
    print('together', n)
