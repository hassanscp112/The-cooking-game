"""What hangs on the butcher's rail: legs and racks of lamb. The sheep's own pieces (game/animals) are pale with thin streaks, as fresh lamb is, but on a
hook and from three steps away they read as bacon. So these are made for being seen from afar: dark red, one thin edge of fat, bones one can count.
They hang down from (0, 0, 0), a rack from a third of its width, their front is +z. One picture for all of it (`page`), painted from the lamb and the bone the game already has."""
import math
import os

import numpy as np
from PIL import Image

from hand import Bag, UP, v3

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'game')
SIZE = 256
# where on the picture (dots): left, top, width, height
SKIN, RACK, FACE, BONE, FAT = (0, 0, 160, 176), (162, 0, 94, 176), (0, 178, 76, 76), (78, 178, 88, 76), (168, 178, 88, 76)
TILE = 'food0'


def crop(file, box, size):
    im = Image.open(os.path.join(GAME, file)).convert('RGB').crop(box).resize(size, Image.LANCZOS)
    return np.asarray(im, float) / 255


def wavy(n, seed, rough=1.):
    """a line that wanders between about -1 and 1"""
    r = np.random.default_rng(seed)
    t = np.linspace(0, 1, n)
    return sum(math.exp(-.35 * k / rough) * np.sin(math.tau * (k * t + r.random())) for k in (1, 2, 3, 5, 8, 13)) / 2.2


def page():
    out = np.zeros((SIZE, SIZE, 3))

    def lay(at, c):
        out[at[1]:at[1] + at[3], at[0]:at[0] + at[2]] = c
    red = lambda w, h, far=160: crop('kebab/lamb.png', (74, 2, 74 + far, 126), (w, h))
    fat = lambda w, h: crop('kebab/lamb.png', (2, 2, 50, 60), (w, h)) * (1.0, .93, .78)
    # the leg's skin, once round it: the middle is its front, a quarter from the left its right edge
    x, y, w, h = SKIN
    c = red(w, h)
    u, v = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)
    seam = .40 + .15 * v + .02 * wavy(h, 3)[:, None]                                # where two muscles meet
    c = c * (1 - .50 * np.exp(-((u - seam) / .012) ** 2) * (v < .8))[..., None]
    wide = .050 * np.clip((.66 - v) / .5, 0, 1) ** .6 + .012 * wavy(h, 5, 2)[:, None] * (v < .62)
    edge = np.clip((wide - np.abs(u - .25)) * w, 0, 1)[..., None]
    c = c * (1 - edge) + fat(w, h) * edge
    lay(SKIN, c)
    # the rack: red, with its fat along the backbone (left)
    x, y, w, h = RACK
    c = red(w, h, 140) * .82
    u, v = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)
    edge = np.clip((.115 + .035 * wavy(h, 8, 2)[:, None] - u) * w, 0, 1)[..., None]
    lay(RACK, c * (1 - edge) + fat(w, h) * edge)
    lay(FACE, crop('kebab/lamb.png', (22, 150, 98, 226), FACE[2:]))
    lay(BONE, crop('cutting/art/bone.png', (0, 0, 180, 92), BONE[2:]) * (1.0, .97, .90))
    lay(FAT, fat(*FAT[2:]))
    return np.clip(out, 0, 1)


def at(box, u, v):
    """a place in a box of the picture, 0 to 1 -> metres on the tile (2 m)"""
    x, y, w, h = box
    return np.stack([x + 1.5 + np.asarray(u, float) * (w - 3), y + 1.5 + np.asarray(v, float) * (h - 3)], -1) * 2. / SIZE


def bone(b, path, rad, n=6, flat=1.):
    """a tube with the bone's paint"""
    q = Bag(int(b.r.integers(1e6)))
    q.tube(path, rad, n, 'iron', flat=flat, wob=.05)
    p, u = np.concatenate(q.p), np.concatenate(q.u)
    u = (u - u.min((0, 1))) / np.maximum(np.ptp(u, axis=(0, 1)), 1e-6)
    b.tris(p, at(BONE, u[..., 0], u[..., 1]), TILE, b.group())


def leg(seed=1, long=.40, side=1):
    """thick end up, cut flat; the bone comes out of the thin end"""
    b = Bag(seed)
    n = 12
    v = np.array([0, .05, .16, .30, .44, .57, .69, .80, .89, .95, 1.])
    half = np.array([.066, .080, .097, .104, .096, .079, .058, .044, .036, .029, .015])
    mid = side * (.022 * np.sin(2.7 * v) - .060 * v ** 3)
    a = np.linspace(-.25, .75, n + 1) * math.tau
    lump = 1 + .035 * np.sin(a * 3 + 1)[None] * np.sin(v * 7)[:, None]
    X = mid[:, None] + side * half[:, None] * np.cos(a) * lump
    Z = half[:, None] * (.60 + .10 * v[:, None]) * np.sin(a) * lump
    Y = -v[:, None] * long + .16 * side * (X - mid[:, None]) * np.clip(1 - v[:, None] / .3, 0, 1)      # the cut at the top is a slanting one
    P = np.stack([X, Y, Z], -1)
    U = at(SKIN, np.linspace(0, 1, n + 1)[None].repeat(len(v), 0), v[:, None].repeat(n + 1, 1))
    b.grid(P, U, TILE, b.group(), flip=side < 0)
    c = P[0, :n]
    m = c.mean(0) - UP * .004
    uv = lambda q: at(FACE, .5 + .46 * (q[..., 0] - mid[0]) / half[0], .5 + .46 * q[..., 2] / (half[0] * .6))
    f = np.array([[m, c[k], c[(k + 1) % n]] if side < 0 else [m, c[(k + 1) % n], c[k]] for k in range(n)])
    b.tris(f, uv(f), TILE, b.group())
    e = v3(mid[-1], -long, 0)
    d = v3(-side * .26, -.96, 0)
    bone(b, [e - d * .03, e + d * .035, e + d * .062, e + d * .074, e + d * .088, e + d * .096], [.0125, .0110, .0125, .0185, .0190, .0100], 7, 1.25)
    return b


def rack(seed=2, ribs=7, wide=.32, high=.34, side=1):
    """half a chest seen from within: the bones stand out of the meat like fingers. The backbone's side hangs straight, the ribs run down from it"""
    b = Bag(seed)
    r = b.r
    rows = 2 * ribs + 1
    k = np.linspace(0, 1, rows)
    odd = np.arange(rows) % 2                                   # 1: here is a rib
    s = np.array([0, .07, .22, .42, .60, 1.])[None].repeat(rows, 0)
    end = np.where(odd, .74, .655) + r.uniform(-.012, .012, rows)
    s[:, 5] = end
    s[:, 4] = end * .82
    arch = lambda q: .20 * wide * (2 * q - .9) ** 2
    drop = lambda q: -.40 * wide * q ** 1.15
    y = -k * (high - .02)
    X = side * (s - .34) * wide
    Z = arch(s) + .006 * odd[:, None] - .003
    Y = y[:, None] + drop(s)
    front = np.stack([X, Y, Z], -1)
    thick = np.interp(s, [0, .07, .3, .75], [.030, .046, .030, .013])
    back = front - np.stack([0 * X, 0 * X, thick], -1)
    U = at(RACK, s / .78, k[:, None].repeat(6, 1))
    turn = side > 0
    b.grid(front, U, TILE, b.group(), flip=turn), b.grid(back, U, TILE, b.group(), flip=not turn)
    for A, B, ua, box, f in ((front[:, 0], back[:, 0], k, FAT, not turn), (front[:, 5], back[:, 5], k, RACK, turn), (front[0], back[0], s[0], RACK, turn), (front[-1], back[-1], s[-1], RACK, not turn)):
        w = at(box, ua * .5 + .4, 0 * ua + .30), at(box, ua * .5 + .4, 0 * ua + .42)
        b.grid(np.stack([B, A]), np.stack(w), TILE, b.group(), flip=f)
    for i in range(1, rows, 2):
        q = np.array([.10, .30, .52, .74, .90 + r.uniform(-.01, .02), 1.0 + r.uniform(-.02, .02)])
        path = np.stack([side * (q - .34) * wide, y[i] + drop(q), arch(q) + np.array([.000, .0045, .0055, .003, .001, .002])], -1)
        bone(b, path[[0, 1, 2, 3, 5]], [.0060, .0090, .0098, .0096, .0088], 5)
    return b


if __name__ == '__main__':
    import sys
    Image.fromarray((page() * 255 + .5).astype('uint8')).resize((768, 768), Image.NEAREST).save(sys.argv[1])
    for q in (leg(), rack()):
        print(sum(len(p) for p in q.p), 'triangles', np.ptp(np.concatenate(q.p).reshape(-1, 3), axis=0).round(3))
