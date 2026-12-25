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
glaze = Scan(os.path.join(SCANS, 'glaze_worn-pot'), .55, .95, (1.02, .97, .90), 256)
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
    uv = np.stack([np.broadcast_to(a / (2 * np.pi) * .496 + (.002 if left else .502), v.shape[:2]), np.repeat(run[:, None] * .98 + .01, sides + 1, 1)], -1)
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
    """one half of the picture: round it to the right, along its line from the bottom outside to the bottom inside downwards"""
    v = (np.arange(W) + .5) / W
    r, y = np.interp(v, run, prof[:, 0]), np.interp(v, run, prof[:, 1])
    top = np.argmax(prof[:, 1])
    inside = v > run[top]
    u = (np.arange(W // 2) + .5) / (W // 2)
    U, V_ = np.meshgrid(u, np.cumsum(np.hypot(np.gradient(r), np.gradient(y))) / .22)
    c = scan.at(U * 2, V_) if warm else scan.at(V_, U * 3)
    shade = np.where(inside, .42 + .58 * np.clip(y / prof[top, 1], 0, 1) ** 1.3, .62 + .38 * np.clip(y / prof[top, 1] * 1.6, 0, 1))
    edge = np.exp(-((y - prof[top, 1]) / .006) ** 2)
    c = c * shade[:, None, None] * (1 + .25 * edge[:, None, None])
    if warm:                                                  # brown glaze that has run down over raw clay
        run_ = .040 + .018 * np.sin(u * 2 * np.pi * 3 + 1) + .012 * np.sin(u * 2 * np.pi * 8)
        raw = (~inside)[:, None] & (y[:, None] < run_[None])
        g = (c @ [.3, .59, .11])[..., None]
        c = np.where(raw[..., None], g * [1.35, .92, .62], g * [.95, .52, .27] * 1.1)
    img[:, x0:x0 + W // 2] = c


glb = Glb()
mat = glb.material('pots')
img = np.zeros((W, W, 3))
paint(*turned(CROCK, 22, True, 'Crock', glb, mat), glaze, True, img, 0)
paint(*turned(TUB, 22, False, 'Tub', glb, mat), wood, False, img, W // 2)
glb.save(os.path.join(OUT, 'pizza.glb'))
picture(os.path.join(OUT, 'pots.png'), img)
