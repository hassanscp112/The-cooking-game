"""The wheel for cutting a pizza: a forged disc with a bright edge that turns between two arms of iron, and a turned wooden handle.
   python3 tools/art/pizza_wheel.py SCANS_DIR game/pizza
wheel.glb, wheel.png. Metres. Zero is the middle of the disc, which stands upright (its axle along X); the handle is at +Z."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan                                        # noqa: E402
from sdfkit import Glb, Noise, picture, mix                    # noqa: E402
from solids import V, Part, ends, rods                         # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = 128                                              # the picture: disc at the top left, iron at the top right, wood below it
R, FLAT, HUB = .046, .0385, .012                     # the disc, where its edge begins to be ground, and the plate its axle goes through
SIDES = 24
WHITE = (1, 1, 1, 1)
N = Noise(8)


def disc():
    p = Part()
    a = np.arange(SIDES + 1) * 2 * math.pi / SIDES
    for side in (1, -1):
        rings = [(.0003, .0011), (FLAT, .0011), (R, .0001)]
        P = np.array([[(side * x, r * math.cos(t), r * math.sin(t)) for t in a] for r, x in rings])
        U = np.array([[(.25 + .245 * r / R * math.cos(t), .25 + .245 * r / R * math.sin(t)) for t in a] for r, x in rings])
        p.grid(P[:2], U[:2], np.ones((2, SIDES + 1, 4)), soft=False, flip=side < 0)
        p.grid(P[1:], U[1:], np.ones((2, SIDES + 1, 4)), soft=False, flip=side < 0)
    return p


def strip(p, path, wide, thick):
    """a flat bar of iron along a path in the x-z plane; wide goes up and down"""
    P = []
    for i, q in enumerate(path):
        d = V(*path[min(i + 1, len(path) - 1)]) - V(*path[max(i - 1, 0)])
        out = np.cross(V(0, 1, 0), d / np.linalg.norm(d))
        w = wide[i] / 2
        P.append([V(*q) + V(0, y * w, 0) + out * x * thick / 2 for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1), (1, 1))])
    P = np.array(P)
    U = np.array([[(.53 + .44 * i / (len(path) - 1), .02 + .05 * k) for k in range(5)] for i in range(len(path))])
    p.grid(P, U, np.ones(P.shape[:2] + (4,)), soft=False)
    for k, j in ((0, 1), (-1, -2)):
        d = V(*path[k]) - V(*path[j])
        ends_iron(p, P[k], d / np.linalg.norm(d))


def ends_iron(p, ring, out):
    q = Part()
    ends(q, ring, out, WHITE)
    q.u = [np.asarray(u) * .10 + (.60, .30) for u in q.u]
    p.join(q)


def grip():
    p = Part()
    for s in (1, -1):                                # the two arms, flattened round where the axle goes through
        strip(p, [(s * .0044, 0, -.0085), (s * .0044, 0, .004), (s * .0044, 0, .040), (s * .0034, 0, .054), (s * .0026, 0, .066)], [.010, .015, .010, .0105, .011], .0024)
        a = np.arange(7) * 2 * math.pi / 6           # the head of the axle
        for r0, x0, r1, x1 in ((.0062, .0056, .0054, .0082),):
            P = np.array([[(s * x, r * math.cos(t), r * math.sin(t)) for t in a] for r, x in ((r0, x0), (r1, x1))])
            U = np.array([[(.60 + .05 * i, .36 + .02 * k) for k in range(7)] for i in range(2)])
            p.grid(P, U, np.ones((2, 7, 4)), soft=False, flip=s > 0)
            ends_iron(p, P[1], V(s, 0, 0))
    up = V(0, 1, 0)
    for path, rad, sides, box in (([(0, 0, .060), (0, 0, .076)], [.0062, .0066], 8, (.53, .22, .30, .10)),
                                  ([(0, 0, .073), (0, 0, .082)], [.0118, .0112], 10, (.53, .22, .44, .06)),
                                  ([(0, 0, z) for z in (.080, .092, .112, .138, .160, .170, .180, .187)], [.0108, .0128, .0154, .0158, .0126, .0132, .0156, .0100], 10, (.52, .52, .46, .46))):
        P, _ = rods(path, lambda i, _a, rad=rad: rad[i], sides, 1., start=up)
        n, m = P.shape[:2]
        z = np.array([q[2] for q in path])
        U = np.stack(np.broadcast_arrays((box[0] + box[2] * np.arange(m) / (m - 1))[None], (box[1] + box[3] * (z - z[0]) / (z[-1] - z[0]))[:, None]), -1)
        p.grid(P, U, np.ones((n, m, 4)), soft=True)
        for k, d in ((0, -1), (-1, 1)):
            q = Part()
            ends(q, P[k], V(0, 0, d), WHITE)
            q.u = [np.asarray(u) * (.08 if sides == 10 and len(path) > 2 else .05) + ((.56, .90) if len(path) > 2 else (.60, .30)) for u in q.u]
            p.join(q)
    return p


def paint():
    img = np.zeros((S, S, 3))
    h = S // 2
    iron = Scan(os.path.join(SCANS, 'iron_worn-dark'), .35, 1.35, (1., .97, .93), 256)
    wood = Scan(os.path.join(SCANS, 'wood_oiled-worn-table'), 1., 1., (1, 1, 1), 256)
    y, x = (np.mgrid[:h, :h] + .5) / h * 2 - 1
    r, a = np.hypot(x, y) / .98 * R, np.arctan2(y, x)
    ring = N(np.stack([r * 1500, 0 * r, 0 * r], -1), 1.) - .5                       # turned on a stone: fine rings, and glints that stand still
    steel = iron.at(x * .3, y * .3)
    steel = steel @ V(.3, .59, .11)
    steel = V(.42, .41, .39) * (.72 + .55 * np.clip(steel / max(steel.mean(), .01) - .5, 0, 1))[..., None] * (1 + .30 * ring)[..., None]
    glint = np.clip(np.cos(a * 2 - .9), 0, 1)[..., None] ** 3
    steel = steel * (.86 + .42 * glint)
    edge = ((r > FLAT) & (r < R * .985))[..., None]
    steel = np.where(edge, V(.66, .64, .60) * (1 + .22 * ring)[..., None] * (.9 + .25 * glint), steel)
    line = np.exp(-((r - FLAT) / .0007) ** 2)[..., None]
    steel = steel * (1 - .45 * line)
    hub = np.clip((HUB - r) / .0015, 0, 1)
    steel = mix(steel, steel * .55, hub)
    red = np.clip((N.fbm(np.stack([x, y, 0 * x], -1) * 9, .8, 3) - .56) * 6, 0, 1) * (1 - edge[..., 0])
    steel = mix(steel, steel * V(.72, .50, .36), red * .12)                          # only a breath of it: it touches food
    img[:h, :h] = steel
    y, x = (np.mgrid[:h, :h] + .5) / h
    dark = iron.at(x * .5, y * .5 + .2)
    img[:h, h:] = dark * .62 * (.9 + .5 * np.clip(1 - np.abs(y % .2 - .04) / .03, 0, 1))[..., None] + .012
    c = wood.at(y * .30 + .15, x * .16 + .3)
    g = c @ V(.3, .59, .11)
    g = np.clip((g - g.mean()) / g.std() * .17 + .5, 0, 1)[..., None]
    c = V(.170, .078, .032) + (V(.47, .255, .115) - V(.170, .078, .032)) * g
    hold = np.exp(-((y - .47) / .20) ** 2)[..., None]                                # dark and smooth where the palm lies
    c = c * (1 - .28 * hold)
    for at in (.16, .76):                                                            # two rings, turned into it
        c = c * (1 - .5 * np.exp(-((y - at) / .018) ** 2)[..., None])
    img[h:, h:] = c
    img[h:, :h] = img[h:, h:]
    picture(os.path.join(OUT, 'wheel.png'), img)


if __name__ == '__main__':
    glb = Glb()
    m = glb.material('wheel')
    n = disc().put(glb, 'Disc', m) + grip().put(glb, 'Wheel', m)
    glb.save(os.path.join(OUT, 'wheel.glb'))
    paint()
    print('triangles', n)
