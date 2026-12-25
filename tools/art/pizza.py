"""What a pizza is painted with: one picture with four grains and one with four kinds of spots.
   python3 tools/art/pizza.py SCANS_DIR game/pizza
grain.png   r dough, g crust, b tomato pulp, a cheese. Only how light a dot is, from real scans; the colours come out of the shader
spots.png   r wide clouds, g the dark blisters of a crust, b fine clouds, a lace: where thin cheese tears first
Both repeat without a seam."""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import read, small

SCANS, OUT = sys.argv[1:3]
S = 128
rng = np.random.default_rng(5)


def level(a, soft=0.0):
    """evenly spread over 0..1: every share of the dots is as likely"""
    r = np.argsort(np.argsort(a.ravel())).reshape(a.shape) / a.size
    lo, hi = np.percentile(a, [1, 99])
    return np.clip(r * (1 - soft) + soft * np.clip((a - lo) / (hi - lo), 0, 1), 0, 1)


def grain(name, size=S, crop=None, flat=10):
    g = small(read(os.path.join(SCANS, name), crop), size) @ [.3, .59, .11]
    f = np.fft.fft2(g)                                       # without what is wide in it, so that nothing repeats visibly
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(size) * size, np.fft.fftfreq(size) * size))
    return level(np.fft.ifft2(f * (1 - np.exp(-(k / flat) ** 2))).real, .8)


def clouds(lo, hi):
    """noise that repeats, with waves between lo and hi on the picture"""
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(S) * S, np.fft.fftfreq(S) * S))
    w = np.where((k >= lo) & (k <= hi), 1 / np.maximum(k, 1) ** 1.0, 0)
    return np.fft.ifft2(np.fft.fft2(rng.normal(size=(S, S))) * w).real


def blisters():
    """round dark spots of all sizes with a ragged rim"""
    y, x = np.mgrid[0:S, 0:S]
    a = np.zeros((S, S))
    rag = clouds(6, 22)
    rag /= rag.std()
    for _ in range(95):
        c, r = rng.uniform(0, S, 2), 1.8 + 7.5 * rng.random() ** 2.4
        d = np.hypot((x - c[0] + S / 2) % S - S / 2, ((y - c[1] + S / 2) % S - S / 2) * rng.uniform(.8, 1.3))
        a = np.maximum(a, np.clip(1.25 - d / r + .20 * rag, 0, 1) * rng.uniform(.55, 1))
    return a


def save(name, *four):
    a = np.stack(four, -1)
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name))


save('grain.png', grain('food_flour-close'), grain('mortar_plaster-broken'), grain('ground_mud-trodden'), grain('leather_wrinkled'))
save('spots.png', level(clouds(1, 5)), blisters(), level(clouds(4, 20)), level(np.abs(clouds(3, 14)), .5))


# ---------------------------------------------------------------- the crock for the sauce and the wooden tub for the cheese
from scans import Scan                                        # noqa: E402
from sdfkit import Glb, Noise, picture                       # noqa: E402

W = 256
clay = Scan(os.path.join(SCANS, 'mortar_plaster-broken'), .5, .8, (1, 1, 1), 256)
wood = Scan(os.path.join(SCANS, 'wood_oiled-worn-table'), .8, .95, (1.05, .95, .82), 256)
N = Noise(3)
# radius and height, from the middle of the bottom outside, up, over the rim and down inside
CROCK = [(0, 0), (.088, 0), (.098, .010), (.124, .034), (.133, .068), (.129, .094), (.134, .104), (.133, .112), (.124, .113), (.119, .104), (.121, .070), (.112, .034), (.086, .014), (0, .012)]
TUB = [(0, 0), (.080, 0), (.086, .008), (.118, .034), (.137, .066), (.143, .082), (.139, .087), (.131, .082), (.112, .048), (.082, .026), (0, .022)]


def turned(prof, sides, left, name, glb, mat):
    prof = np.array(prof, float)
    run = np.r_[0, np.cumsum(np.hypot(*np.diff(prof, axis=0).T))]
    run = run / run[-1]
    a = np.linspace(0, 2 * np.pi, sides + 1)
    v = np.stack([np.cos(a)[None] * prof[:, :1], np.repeat(prof[:, 1:], sides + 1, 1), np.sin(a)[None] * prof[:, :1]], -1)
    d = np.gradient(prof, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    n = np.stack([np.cos(a)[None] * d[:, 1:], np.repeat(-d[:, :1], sides + 1, 1), np.sin(a)[None] * d[:, 1:]], -1)
    uv = np.stack([np.broadcast_to((a / (2 * np.pi) * 108 + (2 if left else 114)) / W, v.shape[:2]), np.repeat(run[:, None] * .98 + .01, sides + 1, 1)], -1)
    k = sides + 1
    t = []
    for i in range(len(prof) - 1):
        for j in range(sides):
            q = i * k + j
            if i > 0:
                t.append((q, q + k, q + 1))
            if i < len(prof) - 2:
                t.append((q + 1, q + k, q + k + 1))
    t = np.array(t)
    f = v.reshape(-1, 3)
    face = np.cross(f[t[:, 1]] - f[t[:, 0]], f[t[:, 2]] - f[t[:, 0]])
    if (face * n.reshape(-1, 3)[t[:, 0]]).sum() < 0:
        t = t[:, ::-1]
    glb.add(name, f, n.reshape(-1, 3), uv.reshape(-1, 2), t, mat)
    return prof, run


def paint(prof, run, scan, warm, img, x0):
    """one strip of the picture: round it to the right, along its line from the bottom outside to the bottom inside downwards"""
    v = (np.arange(W) + .5) / W
    r, y = np.interp(v, run, prof[:, 0]), np.interp(v, run, prof[:, 1])
    top = np.argmax(prof[:, 1])
    inside = v > run[top]
    u = (np.arange(112) + .5) / (112)
    U, V_ = np.meshgrid(u, np.cumsum(np.hypot(np.gradient(r), np.gradient(y))) / .22)
    c = scan.at(U * 2, V_) if warm else scan.at(V_, U * 3)
    shade = np.where(inside, .42 + .58 * np.clip(y / prof[top, 1], 0, 1) ** 1.3, .62 + .38 * np.clip(y / prof[top, 1] * 1.6, 0, 1))
    edge = np.exp(-((y - prof[top, 1]) / .006) ** 2)
    c = c * shade[:, None, None] * (1 + .25 * edge[:, None, None])
    if warm:                                                  # brown glaze that has run down over raw clay
        g = (c @ [.3, .59, .11])[..., None]
        g = g / g.mean() * shade[:, None, None] ** .5
        run_ = .040 + .014 * np.sin(u * 2 * np.pi * 3 + 1) + .009 * np.sin(u * 2 * np.pi * 7 + 2)
        glazed = np.clip((y[:, None] - run_[None]) / .003, 0, 1) if True else 0
        glazed = np.where(inside[:, None], 1, glazed)[..., None]
        drip = np.exp(-((y[:, None] - run_[None] - .004) / .004) ** 2) * ~inside[:, None]
        raw = g ** 1.2 * [.58, .31, .18]
        smooth = (.6 + .4 * g) * [.36, .165, .062] * (1 - .35 * drip[..., None]) * (1 + .55 * edge[:, None, None])
        c = raw * (1 - glazed) + smooth * glazed
    img[:, x0:x0 + 112] = c


glb = Glb()
mat = glb.material('pots')
img = np.zeros((W, W, 3))
paint(*turned(CROCK, 22, True, 'Crock', glb, mat), clay, True, img, 0)
paint(*turned(TUB, 22, False, 'Tub', glb, mat), wood, False, img, 112)


# an iron hook for one of the cart's lanterns, clamped to the back of the table. Zero: the table's edge, on top; it leans over the table (+z)
def rod(line, r, k=5):
    line, r = np.array(line, float), np.array(r, float)
    d = np.gradient(line, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    side = np.array([1., 0, 0])                               # all of it stays in one plane
    up = np.cross(d, side)
    a = np.arange(k + 1) / k * 2 * np.pi
    n = np.cos(a)[None, :, None] * side + np.sin(a)[None, :, None] * up[:, None]
    v = line[:, None] + n * r[:, None, None]
    run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    uv = np.stack([np.broadcast_to(np.arange(k + 1) / k * 28 + 226, v.shape[:2]) / W, np.repeat(run[:, None] / .75, k + 1, 1)], -1)
    t = [q for i in range(len(line) - 1) for j in range(k) for q in ((i * (k + 1) + j, (i + 1) * (k + 1) + j, i * (k + 1) + j + 1), (i * (k + 1) + j + 1, (i + 1) * (k + 1) + j, (i + 1) * (k + 1) + j + 1))]
    t = np.array(t)
    f, m = v.reshape(-1, 3), n.reshape(-1, 3)
    if (np.cross(f[t[:, 1]] - f[t[:, 0]], f[t[:, 2]] - f[t[:, 0]]) * m[t[:, 0]]).sum() < 0:
        t = t[:, ::-1]
    return f, m, uv.reshape(-1, 2), t


def join(parts):
    n, out = 0, [[], [], [], []]
    for f, m, uv, t in parts:
        for o, x in zip(out, (f, m, uv, t + n)):
            o.append(x)
        n += len(f)
    return [np.concatenate(o) for o in out]


q = np.linspace(0, 1, 9) * np.pi * .93
bow = np.stack([q * 0, .50 + .070 * np.sin(q), -.012 + .070 - .070 * np.cos(q)], -1)
glb.add('Hook', *join([
    rod(np.r_[[(0, -.075, -.012), (0, 0, -.012), (0, .25, -.012), (0, .42, -.012)], bow], np.r_[[.0065] * 4, np.linspace(.0062, .0042, 9)]),
    rod([(0, -.072, .055), (0, -.075, .045), (0, -.075, -.010), (0, -.068, -.014)], [.0058] * 4),
    rod([(0, .0045, .058), (0, .0045, .040), (0, .0045, -.008), (0, 0, -.014)], [.0052] * 4)]), mat)
iron = Scan(os.path.join(SCANS, 'iron_worn-dark'), .7, .95, (1, 1, 1), 256)
X_, Y_ = np.meshgrid(np.arange(32) / 32 * .25, np.arange(W) / W)
g_ = iron.at(X_, Y_) @ [.3, .59, .11]
img[:, 224:] = np.array([.115, .102, .092]) + np.clip(g_ - g_.mean() + .06, 0, 1)[..., None] * [.62, .56, .50]
glb.save(os.path.join(OUT, 'pizza.glb'))
picture(os.path.join(OUT, 'pots.png'), img)


# ---------------------------------------------------------------- a heap of grated cheese, drawn strand over strand (240 mm)
def strewn(size=256, mm=240.0, many=5200, seed=5):
    r = np.random.default_rng(seed)
    out = np.zeros((size, size, 3)) + np.array([.50, .36, .17]) * .55
    y, x = np.mgrid[0:size, 0:size] * mm / size
    grain_ = Scan(os.path.join(SCANS, 'food_cheese-cut'), .9, .6, (1, 1, 1), 256).at(x / 64, y / 64) @ [.3, .59, .11]
    grain_ = grain_ / grain_.mean()
    for i in range(many):
        c, a, l, w, bend = r.uniform(0, mm, 2), r.normal(.6, .5), r.uniform(7, 14), r.uniform(1.5, 2.1), r.uniform(-.030, .030)
        k0 = ((c / mm * size).astype(int)[::-1, None] + np.arange(-20, 21)) % size
        k0 = np.ix_(k0[0], k0[1])
        dx, dy = (x[k0] - c[0] + mm / 2) % mm - mm / 2, (y[k0] - c[1] + mm / 2) % mm - mm / 2
        s, t = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        t = t - bend * s * s
        over = np.maximum(np.abs(s) - l, 0)
        d = np.hypot(over, t) / w
        on = d < 1
        nx, ny = -np.sin(a) * t / w, np.cos(a) * t / w                      # light from the upper left
        lit = .80 + .20 * np.sqrt(np.clip(1 - d * d, 0, 1)) + .16 * (-nx * .6 - ny * .8)
        up = .42 + .58 * (i / many) ** .8                                   # the lowest lie in the dark
        warm = r.uniform(0, 1)
        col = np.array([.93, .80, .52]) * (1 - warm) + np.array([.95, .86, .64]) * warm
        near = (d >= 1) & (d < 1.5)
        part = out[k0]
        part[near] *= .80
        part[on] = (col * (lit * up * (.75 + .25 * grain_[k0]))[..., None])[on]
        out[k0] = part
    out[:8, :8] = [.95, .84, .59]                                           # the real strands are painted with this corner
    return out


picture(os.path.join(OUT, 'strewn.png'), strewn())
