"""What the baker works with at the oven: the long wooden peel, and the door, a slab off the end of a log with a bent branch for a handle.
   python3 tools/art/oven_tools.py SCANS_DIR game/oven
tools.glb, tools.png. Metres, Y up. The peel's zero is where the front hand holds it; its blade lies BLADE further at -Z.
The door's zero is the middle of its handle; the slab stands behind that at -Z and looks into the oven. It fills the mouth of oven.py."""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan
from sdfkit import Glb, Noise, picture
from solids import V, Part, ends, rods, smooth, unit

SCANS, OUT = sys.argv[1:3]
folder = lambda n: os.path.join(SCANS, n)
BLADE = .85
W, H = 256, 256                                      # the picture. Left half: the peel's blade in the upper 116 rows, its handle in the rest. Right half: the door, both
VB, VH = 116 / H, 122 / H                            # its faces one over the other, 100 rows each, and under them its bark and its handle
DOOR = (.205, .248, -.078, -.040)                    # half its width, its height, from here to there it is thick
LOW = -.112                                          # its lower edge under the handle
N = Noise(5)


def peel():
    p = Part()
    rim = [(-.165, .10), (-.175, -.02), (-.160, -.13), (-.110, -.185), (0, -.20), (.110, -.185), (.160, -.13), (.175, -.02), (.165, .10), (.110, .165), (.035, .205), (-.035, .205), (-.110, .165)]
    top = [V(x, .0035 + .006 * smooth(-.20, .05, z), z) for x, z in rim]
    low = [V(x * .985, -.004, z * .985) for x, z in rim]
    uv = lambda q: (.25 + q[0] / .74, (q[2] + .21) / .42 * VB)
    T, U, C = [], [], []
    k = len(rim)
    mt, ml = V(0, .009, 0), V(0, -.004, 0)
    for i in range(k):
        j = (i + 1) % k
        for t, want in (([mt, top[j], top[i]], V(0, 1, 0)), ([ml, low[i], low[j]], V(0, -1, 0)), ([top[i], top[j], low[j]], None), ([top[i], low[j], low[i]], None)):
            t = np.array(t)
            w = want if want is not None else V(t[:, 0].mean(), 0, t[:, 2].mean())
            if np.cross(t[1] - t[0], t[2] - t[0]) @ w < 0:
                t = t[::-1]
            T.append(t - V(0, 0, BLADE)), U.append([uv(q) if want is not None else (.03 + .01 * (q[1] > 0), .60 + .05 * (q[0] > 0)) for q in t]), C.append([[1, 0, 0, 1]] * 3)
    p.flat(T, U, C)
    line = [V(0, .004, .185), V(0, .006, .26), V(0, .010, .60), V(0, .018, 1.00), V(0, .022, 1.24)]
    P, _ = rods(line, lambda i, a: [.017, .0145, .014, .0145, .0165][i], 8, 1., start=V(0, 1, 0))
    n, m = P.shape[:2]
    along = np.array([(q[2] - .185) / 1.055 for q in line])
    uvs = np.stack(np.broadcast_arrays((np.arange(m) / (m - 1) * .48 + .01)[None], (VH + .01 + along * (.985 - VH))[:, None]), -1)
    p.grid(P - V(0, 0, BLADE), uvs, np.ones((n, m, 4)))
    ends(p, P[-1] - V(0, 0, BLADE), unit(line[-1] - line[-2]), (1, 1, 1, 1))
    return p


def door():
    p = Part()
    w, h, back, front = DOOR
    N_ = 22
    rim = []
    for i in range(N_ + 1):                                          # the same arch as the mouth, and a straight lower edge
        a = np.pi * i / N_
        c, s_ = np.cos(a), np.sin(a)
        r = (abs(c / w) ** 2.5 + abs(s_ / h) ** 2.3) ** (-1 / 2.4)
        r *= 1 + .012 * np.sin(i * 2.1) * (0 < i < N_)
        rim.append((c * r, max(s_ * r, 0)))
    k = len(rim)
    face = lambda x, y, below: (.75 + x / .84, (y / .26) * 100 / H * -1 + (100 if not below else 202) / H)
    T, U, C = [], [], []
    mid = (0., .11)
    along = np.cumsum([0] + [np.hypot(rim[i + 1][0] - rim[i][0], rim[i + 1][1] - rim[i][1]) for i in range(k - 1)])
    for i in range(k):
        j = (i + 1) % k
        a, b = rim[i], rim[j]
        for z, below, want in ((front, False, 1.), (back, True, -1.)):
            sh = 1. if z == front else .985
            t = np.array([V(mid[0], mid[1] + LOW, z), V(a[0] * sh, a[1] + LOW, z), V(b[0] * sh, b[1] + LOW, z)])
            u = [face(*mid, below), face(*a, below), face(*b, below)]
            if np.cross(t[1] - t[0], t[2] - t[0])[2] * want < 0:
                t, u = t[::-1], u[::-1]
            T.append(t), U.append(u), C.append([[1, 0, 0, 1]] * 3)
        q = [V(a[0], a[1] + LOW, front), V(b[0], b[1] + LOW, front), V(b[0] * .985, b[1] + LOW, back), V(a[0] * .985, a[1] + LOW, back)]
        s0, s1 = (along[i], along[j]) if j else (.02, .20)
        e = [(.52 + .46 * s0 / along[-1], 205 / H), (.52 + .46 * s1 / along[-1], 205 / H), (.52 + .46 * s1 / along[-1], 224 / H), (.52 + .46 * s0 / along[-1], 224 / H)]
        for x in ((0, 1, 2), (0, 2, 3)):
            t = np.array([q[y] for y in x])
            u = [e[y] for y in x]
            m = V(a[0] + b[0], a[1] + b[1] - (.2 if j else .5), 0)
            if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0:
                t, u = t[::-1], u[::-1]
            T.append(t), U.append(u), C.append([[1, 0, 0, 1]] * 3)
    p.flat(T, U, C)
    line = [V(-.094, -.012, front - .004), V(-.082, -.006, front + .024), V(-.056, .000, -.003), V(0, .002, .001), V(.056, .000, -.002), V(.080, -.004, front + .022), V(.090, -.010, front - .004)]
    P, _ = rods(line, lambda i, a: [.0165, .0150, .0138, .0132, .0138, .0150, .0165][i], 8, 1., start=V(0, 1, 0))
    n, m = P.shape[:2]
    uvs = np.stack(np.broadcast_arrays((np.arange(n) / (n - 1) * .46 + .52)[:, None], (np.arange(m) / (m - 1) * 26 + 228)[None] / H), -1)
    p.grid(P, uvs, np.ones((n, m, 4)))
    return p


def slab():
    """the door's half of the picture"""
    bark, branch = Scan(folder('bark_dark-rough'), .7, .9, (1.05, .96, .84), 256), Scan(folder('wood_oiled-worn-table'), .9, .8, (1, .95, .9), 256)
    cut = Image.open(os.path.join(folder('wood_end-grain'), 'colour.jpg')).convert('L')
    a, b = cut.size
    cut = np.asarray(cut.resize((512, 512)).crop((52, 118, 442, 360)).resize((W // 2, 101), Image.LANCZOS), float) / 255
    cut = cut - np.asarray(Image.fromarray(np.uint8(cut * 255)).filter(ImageFilter.GaussianBlur(9)), float) / 255
    out = np.zeros((H, W // 2, 3))
    y, x = np.mgrid[:101, :W // 2] + .5
    X, Y = (x / (W // 2) - .5) * .42, (1 - y / 100) * .26                  # metres on the slab
    P = np.stack([X, Y, 0 * X], -1) * 100
    r = np.hypot(X + .004, (Y - .152) * 1.05) + .030 * (N.fbm(P, .06, 3) - .5) + .006 * (N(P + 20, .5) - .5)
    ring = .5 + .5 * np.sin(2 * np.pi * (r / .021 + 1.1 * N(np.stack([r * 60, 0 * r, 0 * r], -1), .9)))
    g = np.clip(.52 + cut / cut.std() * .13 + (ring - .5) * .34, 0, 1)[..., None]
    c = (V(.21, .115, .055) + (V(.54, .345, .185) - V(.21, .115, .055)) * g) * (.80 + .40 * N(P + 3, .2)[..., None])
    edge = np.clip(1 - ((np.abs(X / DOOR[0]) ** 2.5 + np.abs(Y / DOOR[1]) ** 2.3) ** (1 / 2.4)), 0, 1)
    warm = np.clip(1 - edge / .16 + (N.fbm(P + 40, .3, 3) - .5) * .9, 0, 1)[..., None]
    out[:101] = c * (1 - .72 * warm)                                          # singed at its edge, where the heat comes round it
    char = np.clip(.18 + edge * 2.2 + (N.fbm(P + 70, .28, 3) - .5) * 1.1, 0, 1)[..., None]
    out[101:202] = c * (1 - .86 * char) + V(.02, .018, .016) * char           # and black inside
    y, x = np.mgrid[:26, :W // 2] + .5
    out[202:228] = bark.at(x / 128 * 1.3, y / 26 * .16) * .8
    y, x = np.mgrid[:28, :W // 2] + .5
    d = branch.at(y / 28 * .12 + .1, x / 128 * .6)
    out[228:256] = d * (1 - .35 * np.exp(-((x / 128 - .5) / .16) ** 2))[..., None]
    return out


def paint():
    wood = Scan(folder('wood_oiled-worn-table'), 1., 1., (1, 1, 1), 512)
    y, x = (np.mgrid[:H, :W // 2] + .5) / [[[H]], [[W // 2]]]
    c = wood.at(y * .55 + .1, x * .22 + .3)                             # its grain runs along the peel
    g = c @ [.3, .59, .11]
    g = np.clip((g - g.mean()) / g.std() * .16 + .5, 0, 1)[..., None]
    blade = (y < (VB + VH) / 2)[..., None]
    pale = V(.25, .140, .065) + (V(.56, .37, .20) - V(.25, .140, .065)) * g
    used = V(.22, .115, .050) + (V(.56, .34, .165) - V(.22, .115, .050)) * g
    img = np.where(blade, pale, used)
    P = np.stack([x, y * 2, 0 * x], -1) * 30
    burn = np.clip((.085 - y / VB * .5 + (N.fbm(P, .55, 3) - .5) * .16) / .07, 0, 1)[..., None] * blade        # the nose is black from the fire
    img = img * (1 - .86 * burn)
    dust = np.clip((N.fbm(P + 50, .35, 4) - .47) * 5, 0, 1)[..., None] * blade * np.clip((y / VB - .16) * 4, 0, 1)[..., None]
    img = img * (1 - .30 * dust) + V(.80, .74, .62) * .30 * dust                              # flour in the grain
    worn = np.exp(-(((y - VH) / (1 - VH) - .62) / .14) ** 2)[..., None] * ~blade            # dark and shiny where hands hold it
    img = img * (1 - .30 * worn)
    img = np.concatenate([img, slab()], 1)
    picture(os.path.join(OUT, 'tools.png'), np.clip(img, 0, 1))


if __name__ == '__main__':
    glb = Glb()
    m = glb.material('tools')
    n = peel().put(glb, 'Peel', m) + door().put(glb, 'Door', m)
    glb.save(os.path.join(OUT, 'tools.glb'))
    paint()
    print('triangles', n)
