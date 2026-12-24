"""The witch: too tall for the roof, so all anybody ever sees is two long hands.   python witch.py OUT_DIR [--quick]
Hand space: the middle of the palm is zero, fingers point to -Z, the back of the hand is +Y, the right thumb is at -X.
Each hand is as long as your arm, and every finger has one joint too many."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa

OUT = sys.argv[1]
WRIST, HEM, ELBOW, SHOULDER = 13., 50., 148., 280.
SIZE = .0135                                                       # one modelled centimetre in metres: she is a big woman
B = Bones()
B.add('Arm', None, V3(0, 0, SHOULDER), V3(0, 0, ELBOW))          # hangs from somewhere above the lamp light
B.add('Forearm', 'Arm', V3(0, 0, ELBOW), V3(0, 0, WRIST))
B.add('Hand', 'Forearm', V3(0, 0, WRIST), V3(0, 0, 0))

# ---- fingers: knuckle, how far it fans out, lengths of the bones, thickness at each joint
FAN = {
    'Index': dict(at=V3(-6.3, .9, -9.4), fan=-7., len=[14.6, 11.8, 9.0, 6.6]),
    'Middle': dict(at=V3(-2.1, 1.5, -10.6), fan=-2., len=[16.4, 13.4, 10.0, 7.0]),
    'Ring': dict(at=V3(2.2, 1.2, -10.0), fan=4., len=[15.0, 12.2, 9.2, 6.6]),
    'Pinky': dict(at=V3(6.1, .3, -8.0), fan=11., len=[11.8, 9.4, 7.2, 5.4]),
}
REST = [5., 7., 7., 5.]
R_J = [2.35, 1.85, 1.66, 1.46, 1.02]                               # at the joints
R_M = [1.42, 1.28, 1.16, 1.02]                                     # thin in between: more bone than flesh
J, UP = {}, {}
for nm, f in FAN.items():
    y = np.radians(f['fan'])
    side = V3(np.cos(y), 0, np.sin(y))
    pts, a = [f['at']], 0.
    for L, c in zip(f['len'], REST):
        a += np.radians(c)
        pts.append(pts[-1] + V3(np.sin(y) * np.cos(a), -np.sin(a), -np.cos(y) * np.cos(a)) * L)
    J[nm] = pts
    UP[nm] = np.cross(unit(pts[1] - pts[0]), side) * -1.
    if UP[nm][1] < 0:
        UP[nm] = -UP[nm]
d = unit(V3(-.74, -.24, -.60))
bend = unit(V3(.75, -.45, -.35) - d * (V3(.75, -.45, -.35) @ d))
pts, a = [V3(-4.6, -1.0, 5.6)], 0.
for L, c in zip([12.6, 11.4, 8.2], [0., 9., 9.]):
    a += np.radians(c)
    pts.append(pts[-1] + (d * np.cos(a) + bend * np.sin(a)) * L)
J['Thumb'], UP['Thumb'] = pts, -bend
RJ = {n: R_J for n in FAN} | {'Thumb': [2.9, 2.1, 1.75, 1.15], 'Pinky': [x * .86 for x in R_J]}
RM = {n: R_M for n in FAN} | {'Thumb': [1.95, 1.4, 1.25], 'Pinky': [x * .88 for x in R_M]}
ORDER = ['Thumb', 'Index', 'Middle', 'Ring', 'Pinky']
seg = []
for nm in ORDER:
    for k in range(len(J[nm]) - 1):
        i = B.add(f'{nm}{k + 1}', 'Hand' if k == 0 else f'{nm}{k}', J[nm][k], J[nm][k + 1], UP[nm])
        seg.append((i, nm, k))
SL = [B.add('Sleeve1', 'Forearm', V3(0, 0, 106), V3(0, 0, 80)), B.add('Sleeve2', 'Sleeve1', V3(0, 0, 80), V3(0, 0, HEM))]


# ------------------------------------------------------------ the hand
def nail_mesh(nm):
    """long horn nails, curved both ways like a spoon, each a little different"""
    a, b = J[nm][-2], J[nm][-1]
    u, up = unit(b - a), UP[nm]
    up = unit(up - u * (up @ u))
    s = np.cross(u, up)
    r = RJ[nm][-1]
    k = ORDER.index(nm)
    L = r * [5.6, 6.6, 5.2, 6.9, 6.0][k]                          # the middle one broke off once
    n, m = 7, 7
    V = []
    for i in range(n):
        t = i / (n - 1)
        g = t * [.9, .8, .6, .95, 1.1][k]                         # how far it has bent down by here
        c = b - u * r * 1.5 + up * r * .50 + (u * np.sin(g) / max(g, .01) * t if g > .01 else u * t) * L - up * (1 - np.cos(g)) / max(g, .01) * t * L
        d, o = u * np.cos(g) - up * np.sin(g), up * np.cos(g) + u * np.sin(g)
        w = r * (1.02 - .12 * t - .62 * t ** 3) * (.7 if k == 2 and i == n - 1 else 1)
        for q in range(m):
            x = q / (m - 1) * 2 - 1
            V.append(c + s * x * w + o * r * (.50 * (1 - x * x) * (1 - .45 * t) + .10))
        for q in range(m):
            x = 1 - q / (m - 1) * 2
            V.append(c + s * x * w * .97 + o * r * (.50 * (1 - x * x) * (1 - .45 * t) - .16 * (1 - x * x) - .06))
    F, M = [], 2 * m
    for i in range(n - 1):
        for q in range(M):
            A, B_, C_, D = i * M + q, i * M + (q + 1) % M, (i + 1) * M + (q + 1) % M, (i + 1) * M + q
            F += [[A, B_, C_], [A, C_, D]]
    e = (n - 1) * M
    for q in range(1, M - 1):
        F.append([e, e + q, e + q + 1])
    return np.array(V), np.array(F)


def finger(p, nm):
    P, rj, rm = J[nm], RJ[nm], RM[nm]
    d = None
    for k in range(len(P) - 1):
        m = P[k] * .5 + P[k + 1] * .5
        s = np.minimum(cone(p, P[k], m, rj[k] * .86, rm[k]), cone(p, m, P[k + 1], rm[k], rj[k + 1] * .86))
        d = s if d is None else smin(d, s, .3)
    for k in range(1, len(P) - 1):                                 # knobbly joints, flat below and high on top
        d = smin(d, ellipsoid(p, P[k] + UP[nm] * rj[k] * .22, (rj[k] * 1.04, rj[k] * 1.0, rj[k] * 1.12)), .7)
    tip = P[-1] * .8 + P[-2] * .2 - UP[nm] * rj[-1] * .35          # the soft pad
    return smin(d, sphere(p, tip, rj[-1] * 1.12), .5)


def palm(p):
    t = np.clip((p[..., 2] + 10) / 20, 0, 1)
    q = p.copy()
    q[..., 0] = (q[..., 0] + .2) / (1.03 - .34 * t ** 1.4)
    q[..., 1] = q[..., 1] - 1.1 * (1 - (q[..., 0] / 7.6) ** 2) * (1 - .5 * t)
    d = box(q, (0, 0, .2), (7.3, 1.95, 9.6), 1.8) * .9
    d = smin(d, cone(p, (4.3, -1.3, -3.5), (3.6, -1.2, 7.5), 1.7, 2.0), 1.6)      # outer edge
    d = smin(d, cone(p, J['Thumb'][0], J['Thumb'][0] * .4 + J['Thumb'][1] * .6, 3.1, 2.3), 2.)
    d = smax(d, -ellipsoid(p, (.4, -4.4, -1.0), (3.4, 2.4, 5.6)), 1.4)             # hollow palm
    for nm in FAN:                                                  # tendons fan out from the wrist to the knuckles
        k = J[nm][0]
        d = smin(d, cone(p, V3(k[0] * .30, 2.0, 9.5), k + V3(0, .75, 1.5), .75, .95), .55)
        d = smin(d, sphere(p, k + V3(0, .55, .1), 2.0), .9)
    for a, b in (('Index', 'Middle'), ('Middle', 'Ring'), ('Ring', 'Pinky')):      # and sink in between
        m = (J[a][0] + J[b][0]) / 2
        d = smax(d, -cone(p, m + V3(0, 3.0, 1.0), V3(m[0] * .5, 3.5, 6.5), 1.35, .9), .9)
    return d


def forearm(p):
    d = cone(p, (0, 0, 9), (0, .2, 30), 3.35, 3.7)
    d = smin(d, cone(p, (0, .2, 30), (0, 0, 74), 3.7, 5.2), 2.)
    d = smin(d, sphere(p, (3.0, 1.5, 14.5), 1.75), 1.2)              # the bone at the wrist
    d = smin(d, cone(p, (-1.4, -2.9, 10), (-1.6, -3.6, 34), .8, .5), .8)
    d = smin(d, cone(p, (.6, -3.0, 10), (.8, -3.7, 34), .7, .5), .8)
    return smax(d, -cone(p, (.9, 5.0, 17), (.9, 6.6, 60), 1.3, 1.6), 1.6)


def skin(p):
    d = smin(palm(p), forearm(p), 3.)
    r = d
    for i, nm in enumerate(ORDER):
        r = np.minimum(r, smin(finger(p, nm), d, 1.5 if i else 2.4))
    return smax(r, p[..., 2] - 66, .5)


def skin_weights(v):
    n = len(B.names)
    d = np.full((len(v), n), 99.)
    d[:, B['Forearm']] = cone(v, (0, 0, 80), (0, 0, WRIST + 3.4), 3.6, 3.6)
    d[:, B['Hand']] = np.minimum(box(v, (0, .4, .6), (5.6, 1.2, 7.8), .8), cone(v, (0, 0, 8), (0, 0, 10), 3., 3.)) - .8
    for i, nm, k in seg:
        a, b = J[nm][k], J[nm][k + 1]
        if k == len(J[nm]) - 2:
            b = b + unit(b - a) * RJ[nm][-1] * 6
        r = RM[nm][k]
        u = unit(b - a)
        d[:, i] = cone(v, a, b, r, r) + np.maximum(0, -((v - a) @ u)) * .55
    m = d.min(1, keepdims=True)
    return four(np.exp(-((d - m) / .75) ** 2))


N1, N2, N3 = Noise(5), Noise(23), Noise(41)
C = {k: hexc(v) for k, v in dict(pale='#a39c86', grey='#77735f', green='#5b6148', bruise='#6a4a4c', soot='#1b1715', deep='#2b211d', vein='#4d5560',
                                  horn='#2c2520', hornlight='#7d6c50', wool='#231d1c', wool2='#38302b', madder='#43201a', thread='#a58a57', linen='#8a7f68', linen2='#5d5442',
                                  cap='#3d2a1f', spot='#8f8468', gill='#a08d6c', string='#7d2a1f', iron='#3a3b3d').items()}


def cracks(p, s, w=.10):
    """thin wandering lines, as in old skin"""
    a = np.abs(N2.fbm(p, s, 3) - .5)
    return step(w * .5, w * .12, a)


def paint_skin(at):
    p, n, ao = at['p'], at['n'], at['ao']
    z = p[..., 2]
    blot = grey('blotch', p, n, 26.)
    c = mix(C['grey'], C['pale'], step(.40, .56, blot))
    c = mix(c, C['green'], step(.60, .48, grey('blotch', p + 11, n, 61.)) * .5)
    c = surface('blotch', p, n, 26., c, .8)
    c = surface('leather_old', p, n, 17., c, .7)
    c = surface('skin', p, n, 13., c, .75)
    dark = cracks(p * [1, 1, .45], .34) * .5
    soot = np.zeros(len(p))
    bruise = np.zeros(len(p))
    for nm in ORDER:
        P, rj, up = J[nm], RJ[nm], UP[nm]
        last = len(P) - 1
        near = np.min([cone(p, P[k], P[k + 1], RM[nm][k], RM[nm][k]) for k in range(last)], 0)
        L = 0
        al = np.zeros(len(p))
        for k in range(last):
            u = unit(P[k + 1] - P[k])
            ln = np.linalg.norm(P[k + 1] - P[k])
            q = p - P[k]
            s = q @ u
            mine = cone(p, P[k], P[k + 1], RM[nm][k], RM[nm][k]) <= near + .02
            al = np.where(mine, L + s, al)
            L += ln
            dj = np.linalg.norm(q, axis=-1)
            top = step(-.1, .5, n @ up)
            bruise = np.maximum(bruise, step(rj[k] * 2.0, rj[k] * .6, dj) * (.35 + .65 * top))
            if k:                                                   # folds of skin over every joint
                for o in (-1.15, -.55, .05, .7, 1.3):
                    wav = s - o * rj[k] * .75 + .16 * np.sin((q @ np.cross(u, up)) * 2.2 + o * 3)
                    dark = np.maximum(dark, step(.30, .10, np.abs(wav)) * step(rj[k] * 1.9, rj[k] * 1.0, dj) * (.45 + .45 * top))
        on = near < 1.3
        soot = np.maximum(soot, on * step(L * .52, L * .95, al + 9 * (blot - .5)))
    # veins on the back, drawn by hand: three that fork
    back = step(.35, .8, n[..., 1]) * step(26, 14, np.abs(z - 8))
    for x0, x1, x2, f in ((-3.4, -1.2, -1.6, 0.), (.3, .8, 1.8, 1.7), (3.7, 1.9, 2.6, 3.1)):
        t = np.clip((z + 7) / 34, 0, 1)
        x = (1 - t) ** 2 * x0 + 2 * t * (1 - t) * x1 + t ** 2 * x2 + .45 * np.sin(z * .55 + f)
        c = mix(c, C['vein'], back * step(.62, .22, np.abs(p[..., 0] - x)) * .55)
    c = mix(c, C['bruise'], bruise * .5)
    c = mix(c, C['deep'], np.clip(dark, 0, 1) * .8)
    c = mix(c, surface('leather', p, n, 9., C['soot'], 1.), soot * .70)
    c = c * (.30 + .70 * ao)[:, None]
    return mix(c, C['soot'], step(48, 62, z) * .8)


def inner(u, v):
    """the shirt under the coat: tight, laced, gone to threads at the wrist"""
    a = u * 2 * np.pi
    z = 33 + v * 39
    tear = (2.6 * np.sin(a * 5 + .6) + 1.9 * np.sin(a * 11) + 1.4 * np.sin(a * 17 + 2)) * step(.16, 0, v)
    fold = .32 * np.sin(z * .62 + 1.5 * np.sin(a)) + .28 * np.sin(z * 1.05 - 2 * np.cos(a * 2))
    r = 4.75 + .034 * (z - 33) + .15 + fold + 1.1 * step(.12, 0, v) * (1 + .35 * np.sin(a * 6))
    return np.stack([np.cos(a) * r, np.sin(a) * r * .95, z + tear], -1)


def outer(u, v):
    """the coat sleeve: wide at the hand, torn, and it goes up and up"""
    a = u * 2 * np.pi
    z = HEM + (SHOULDER + 60 - HEM) * (v ** 1.35)
    t = np.clip((z - HEM) / (134 - HEM), 0, 1)
    hang = 1 - t
    r = 11.0 + 13.5 * hang ** 1.5 + 4.5 * step(170, 280, z)
    deep = 1.0 + 2.6 * hang
    fold = deep * (.55 * np.sin(a * 5 + z * .018) + .42 * np.sin(a * 8 - z * .03 + 1.1) + .3 * np.sin(a * 13 + .5))
    fold = fold + 1.1 * np.sin(z * .16 + 1.6 * np.cos(a)) * step(.25, .8, t)
    drop = 7.0 * hang ** 2 * (-np.sin(a))                          # more cloth on the side that hangs down
    rag = (6.5 * np.maximum(0, np.sin(a * 4 + .4)) ** 3 + 4.0 * np.maximum(0, np.sin(a * 7 + 2.2)) ** 2 + 2.2 * np.sin(a * 15)) * step(.05, 0, v)
    y = np.sin(a) * (r + fold) - drop * .0
    return np.stack([np.cos(a) * (r + fold), y, z - rag - drop], -1)


def weave(at, a, b, lines=1.):
    """drawn threads: over and under"""
    x, y = a * lines, b * lines
    k = (np.floor(x) + np.floor(y)) % 2
    fx, fy = np.abs(x % 1 - .5) * 2, np.abs(y % 1 - .5) * 2
    return .82 + .18 * np.where(k > 0, 1 - fx ** 2, 1 - fy ** 2)


def paint_inner(at):
    p, n = at['p'], at['n']
    a, z = at['u'] * 2 * np.pi, at['v'] * 39
    b = grey('leather_old', p, n, 40.)
    c = mix(C['linen2'], C['linen'], step(.38, .6, b))
    c = surface('linen', p, n, 15., c, 1.2)
    c = mix(c, C['deep'], step(.22, 0, at['v']) * .6 + step(.52, .42, grey('blotch', p, n, 33.)) * .4)
    lace = np.minimum(np.abs((a - np.pi / 2) * 6 - (np.abs((z / 5) % 2 - 1) * 2 - 1) * 1.6), np.abs((a - np.pi / 2) * 6 + (np.abs((z / 5) % 2 - 1) * 2 - 1) * 1.6))
    c = mix(c, C['soot'], step(.55, .3, lace) * step(.06, .1, at['v']))
    c = c * (1 - .85 * at['inn'])[:, None]
    return mix(c, C['soot'], step(.40, .75, at['v']) * .85)


def paint_outer(at):
    p, n = at['p'], at['n']
    a, z = at['u'] * 2 * np.pi, p[..., 2]
    b = grey('leather_old', p, n, 90.)
    c = mix(C['wool'], C['wool2'], step(.38, .62, b))
    c = surface('wool', p, n, 30., c, 1.5)
    v = at['v']
    e = v / .052
    band = step(.95, 1.05, e) * step(2.35, 2.25, e)                 # a woven border, once red
    zig = np.abs((a * 11 / np.pi) % 1 - .5) * 2
    c = mix(c, surface('wool', p, n, 24., C['madder'], 1.), band * .9)
    c = mix(c, C['thread'] * .8, band * step(.22, .10, np.abs((e - 1.1) / 1.1 - zig * .85 - .05)) * step(.40, .48, grey('wool', p, n, 21.)))
    c = mix(c, C['thread'] * .55, step(.10, .04, np.minimum(np.abs(e - 1.0), np.abs(e - 2.3))) * step(.36, .5, b))
    mud = step(1.3, 0, e + 1.2 * (b - .5) * 3)
    c = mix(c, hexc('#4a3c2a'), mud * .55)
    patch = step(.55, .45, np.maximum(np.abs(a - 1.1) * 2.6, np.abs(z - 92) / 9.5))
    c = mix(c, surface('linen', p, n, 13., C['linen2'], 1.3) * .75, patch)
    ed = np.maximum(np.abs(a - 1.1) * 2.6, np.abs(z - 92) / 9.5)
    c = mix(c, C['thread'] * .7, step(.10, .05, np.abs(ed - .5)) * (np.sin(a * 60 + z * 2.2) > 0))
    fold = np.clip(n[..., 0] * np.cos(a) + n[..., 1] * np.sin(a), 0, 1)
    c = c * (.45 + .55 * fold ** 2)[:, None]
    return c * (1 - .9 * at['inn'])[:, None]


# ------------------------------------------------------------ things to find up close
def mushroom(at, axis, h, r, seed):
    g = np.random.default_rng(seed)
    axis = unit(axis)
    side = unit(np.cross(axis, g.normal(size=3)))
    t = np.linspace(0, 1, 5)[:, None]
    path = np.asarray(at) + axis * t * h + side * (t ** 2) * h * .28
    stem = tube(path, [r * .34, r * .24, r * .21, r * .22, r * .2], 6, up=side)
    top = path[-1]
    ax = unit(path[-1] - path[-2] + axis * .4)
    cap = turned([(.0, r * .10), (r * .55, -r * .04), (r * 1.0, -r * .22), (r * 1.06, -r * .06), (r * .86, r * .34), (r * .5, r * .60), (0, r * .70)][::1], 9, top, ax,
                 wob=lambda a, i: 1 + .07 * np.sin(a * 3 + seed) * (i in (2, 3)))
    return [(*stem, 0), (*cap, 1)]


def small_right():
    out = []
    for at, ax, h, r, s in (((1.8, 3.1, 23.0), (.25, 1, -.25), 5.4, 3.3, 3), ((-1.9, 3.2, 26.5), (-.55, 1, .1), 3.8, 2.3, 8), ((3.4, 1.9, 27.0), (.9, .7, .2), 3.0, 1.8, 5),
                            ((.6, 3.3, 18.6), (.1, 1, -.7), 2.4, 1.35, 9), ((-3.2, 2.0, 20.5), (-.9, .6, -.3), 2.2, 1.2, 12)):
        out += mushroom(at, ax, h, r, s)
    return out


def ring_round(nm, k, t, r, thick, m=12, flat=1.):
    a, b = J[nm][k], J[nm][k + 1]
    u, up = unit(b - a), UP[nm]
    s = np.cross(u, up)
    c = a * (1 - t) + b * t
    ang = np.linspace(0, 2 * np.pi, m, endpoint=False)
    P = np.stack([c + (s * np.cos(x) + up * np.sin(x)) * r for x in ang])
    V, F = [], []
    for i in range(m):
        o = unit(P[i] - c)
        for w, h in ((0, 1), (flat, 0), (0, -.6), (-flat, 0)):
            V.append(P[i] + (u * w + o * h) * thick)
        for q in range(4):
            j = (i + 1) % m
            A, B_, C_, D = i * 4 + q, i * 4 + (q + 1) % 4, j * 4 + (q + 1) % 4, j * 4 + q
            F += [[A, B_, C_], [A, C_, D]]
    return np.array(V), np.array(F)[:, ::-1]


def small_left():
    """a red string tied round one finger: she is trying not to forget something"""
    out = []
    a, b, up = J['Index'][1], J['Index'][2], UP['Index']
    u = unit(b - a)
    s = np.cross(u, up)
    c = a * .55 + b * .45
    for o in (-.45, .15, .7):
        v, f = ring_round('Index', 1, .45, RM['Index'][1] * 1.12, .34, 10)
        out.append((v + u * o, f, 2))
    k = c + up * 1.75
    for sg in (-1, 1):                                             # the bow
        t = np.linspace(0, 1, 9)
        loop = np.stack([k + s * sg * (3.0 * np.sin(x * np.pi) ** .8) * (1 if x < .5 else 1) + up * (1.5 * np.sin(x * 2 * np.pi)) + u * .4 * np.sin(x * np.pi) for x in t])
        out.append((*tube(loop, .30, 5, up=u), 2))
        t = np.linspace(0, 1, 6)
        end = np.stack([k + s * sg * (1.0 + 2.6 * x) * x ** .5 * 1.1 - up * (3.6 * x ** 1.6) + u * (1.2 * x + .3 * np.sin(x * 7)) for x in t])
        out.append((*tube(end, [.3, .3, .3, .28, .26, .34], 5, up=u), 2))
    out.append((*turned([(0, -.7), (.62, -.3), (.62, .3), (0, .7)], 6, k, s), 2))
    return out


def rings_right():
    """a plain iron ring, far too small once, grown into the finger"""
    return [(*ring_round('Ring', 0, .52, RM['Ring'][0] * 1.20, .62, 12, 1.25), 3)]


def paint_nails(at):
    p, n = at['p'], at['n']
    c = np.zeros((len(p), 3))
    i = np.round(at['id']).astype(int)
    for k, nm in enumerate(ORDER):
        u = unit(J[nm][-1] - J[nm][-2])
        s = np.cross(u, UP[nm])
        q = p - J[nm][-1]
        along, across = q @ u / (RJ[nm][-1] * 5), q @ s / RJ[nm][-1]
        grain = grey('horn', np.stack([across * 2.2, along * 7. + k * 9, across * 0], -1), np.array([[0., 0., 1.]]), 14.)
        x = mix(C['horn'], C['hornlight'], step(.42, .60, grain) * .6 + step(.45, 1., along) * .4)
        x = mix(x, C['soot'], step(.12, -.1, along) * .9 + step(.25, 0, n @ UP[nm]) * .5)
        c = np.where((i == k)[:, None], x, c)
    return c


def paint_small(at):
    p, n, i = at['p'], at['n'], np.round(at['id'])
    b = grey('blotch', p, n, 9.)
    c = np.zeros((len(p), 3))
    stem = mix(C['gill'], C['linen2'], step(.4, .6, b))
    cap = mix(C['cap'] * .7, C['cap'] * 1.25, step(.35, .65, b))
    cap = mix(cap, C['deep'], step(.5, .4, grey('leather_old', p, n, 8.)) * .6)
    cap = surface('leather', p, n, 11., cap, 1.1)
    cap = mix(cap, C['gill'] * .7, step(-.15, -.45, n[..., 1]))
    string = C['string'] * (.65 + .6 * step(.35, .65, grey('wool', p, n, 5.)))[:, None]
    iron = mix(C['iron'] * .7, hexc('#6b4a33'), step(.5, .7, b) * .7)
    for k, x in enumerate((stem, cap, string, iron)):
        c = np.where((i == k)[:, None], x, c)
    return c


# ------------------------------------------------------------ put together
hand = solid(skin, (-34, -16, -66), (22, 9, 67), .55, 2700, 512, 4.5, 3, .9)
hand.w = skin_weights(hand.v)
nails = lumps([(*nail_mesh(nm), k) for k, nm in enumerate(ORDER)], 128)
last = np.array([B[f'{nm}{len(J[nm]) - 1}'] for nm in ORDER])[np.round(nails.attrs['id']).astype(int)]
nails.w = (np.stack([last, last * 0, last * 0, last * 0], 1), np.tile([1., 0, 0, 0], (len(last), 1)))
inn = sheet(inner, 16, 9, closed=True, thick=.35)
one_bone(inn, B['Forearm'])
out = sheet(outer, 30, 17, closed=True, thick=.6)
z = out.v[:, 2]
w = np.zeros((len(z), len(B.names)))
e = step(ELBOW - 26, ELBOW + 26, z)
a, b = step(110, 90, z), step(84, 62, z)
w[:, B['Arm']] = e
w[:, B['Forearm']] = (1 - e) * (1 - a)
w[:, SL[0]] = a * (1 - b)
w[:, SL[1]] = b
out.w = four(w)
paper = Paper(1024, 512)
paper.lay(hand, 0, 0, 512, 512, paint_skin)
paper.lay(out, 512, 0, 512, 256, paint_outer)
paper.lay(inn, 512, 256, 256, 256, paint_inner)
paper.lay(nails, 896, 384, 128, 128, paint_nails)
smalls = {}
for i, (side, parts) in enumerate((('right', small_right()), ('left', small_left()), ('ring', rings_right()))):
    s = lumps(parts, 128)
    if side == 'right':
        one_bone(s, B['Forearm'])
    elif side == 'left':
        one_bone(s, B['Index2'])
    else:
        one_bone(s, B['Ring1'])
    paper.lay(s, 768 + 128 * (i % 2), 256 + 128 * (i // 2), 128, 128, paint_small)
    smalls[side] = s
paper.save(os.path.join(OUT, 'witch.png'))
X = V3(-1, 1, 1)
total = 0
for side, own in (('right', ['right', 'ring']), ('left', ['left'])):
    g = Figure()
    mat = g.material('Witch')
    m = side == 'left'
    sk = g.rig(B, m, SIZE)
    v, n, uv, t, k, w = join([hand, nails, inn, out] + [smalls[o] for o in own])
    g.add('Witch', (v * X if m else v) * SIZE, n * X if m else n, uv, t[:, ::-1] if m else t, mat, sk, k, w)
    g.save(os.path.join(OUT, f'witch_{side}.glb'))
    total += len(t)
    print(side, 'hand', len(t), 'triangles', len(v), 'points', len(B.names), 'bones')
json.dump(dict(fingers={nm: dict(len=[round(float(np.linalg.norm(J[nm][k + 1] - J[nm][k])) * SIZE, 4) for k in range(len(J[nm]) - 1)], tip=round(RJ[nm][-1] * SIZE * 1.1, 4),
                                 nail=round(RJ[nm][-1] * SIZE * 4.1, 4)) for nm in ORDER}, wrist=WRIST * SIZE, forearm=(ELBOW - WRIST) * SIZE, arm=(SHOULDER - ELBOW) * SIZE),
          open(os.path.join(OUT, 'witch.json'), 'w'), separators=(',', ':'))
