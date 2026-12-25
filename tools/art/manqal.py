"""The manqal that stands on the ground: a long trough of hammered iron on six forged legs, a shelf between them for the charcoal, a board at the
cook's right for bread and sumac, a clay lamp at the hot end.   python tools/art/manqal.py SCANS game/kebab
Centimetres. Zero is the trough's own zero as in kebab/manqal.gd: under the middle of the coals, LEGS over the ground. -Z is the cook's side, +X the
hot end, at the cook's left. The same numbers stand at the top of kebab/manqal.gd."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_lamp import lamp, paint_lamp  # noqa: E402
from scans import Scan  # noqa: E402
from sdfkit import *  # noqa: E402,F403

SCANS, OUT = sys.argv[1:3]
scan = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
N1, N2 = Noise(41), Noise(9)
S, H = 768, 832                                        # the lamp has the strip under the rest
sheet = np.ones((H, S, 3)) * .2
glb = Glb()
mat = glb.material('Manqal')

LEGS = 72.5                                            # so high it stands
TX, TZ, TOP, LOW = 77., 22.8, 20., 4.2                 # the trough: half length, half width, its edge, its floor
SLOTS = [(i - 7.5) * 9. for i in range(16)]            # irons lie here
BOARD = (-121., -78.4, 19.4)                           # from, to, how high its top is
DEEP = 24.0                                            # and half how deep
STRAPS = (-72, -36, 0, 36, 72)                         # iron bands round the trough
SHELF = -48.                                           # the shelf's top
POST = np.array([81.0, 0, 21.5])                       # at the hot end, or it would stand between the counter and the travelers
LAMP, LAMP_TURN = np.array([93.5, 81., 21.5]), 212              # its spout looks to the cooks and to the coals
IRON, WOOD, BOARDS, CLOTH, SACK, COAL, COPPER = range(7)
Q = [[], [], [], [], []]                               # places, normals, what it is made of, own number, triangles
rng = np.random.default_rng(5)


def quad(a, b, c, d, out, kind, tone=.5):
    """four corners in order; `out`: roughly where it looks"""
    a, b, c, d = (np.asarray(x, float) for x in (a, b, c, d))
    n = np.cross(c - a, d - b)
    n = n / max(np.linalg.norm(n), 1e-9)
    n = n if n @ np.asarray(out, float) >= 0 else -n
    k = len(Q[0])
    Q[0] += [a, b, c, d]
    Q[1] += [n] * 4
    Q[2] += [kind] * 4
    Q[3] += [tone] * 4
    Q[4] += [(k, k + 1, k + 2), (k, k + 2, k + 3)]


def slab(lo, hi, kind, bevel=0., tone=None, skip=()):
    """a board or a bar; `bevel` takes off its upper edges. skip: sides nobody sees, as '-x' or '+y'"""
    lo, hi = np.array(lo, float), np.array(hi, float)
    tone = rng.random() if tone is None else tone
    b = bevel
    x0, y0, z0, x1, y1, z1 = *lo, *hi
    top = [(x0 + b, y1, z0 + b), (x1 - b, y1, z0 + b), (x1 - b, y1, z1 - b), (x0 + b, y1, z1 - b)]
    mid = [(x0, y1 - b, z0), (x1, y1 - b, z0), (x1, y1 - b, z1), (x0, y1 - b, z1)]
    low = [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)]
    out = [(0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0)]
    names = ['-z', '+x', '+z', '-x']
    quad(*top, (0, 1, 0), kind, tone)
    if '-y' not in skip:
        quad(*low, (0, -1, 0), kind, tone)
    for i in range(4):
        j = (i + 1) % 4
        if b:
            quad(mid[i], mid[j], top[j], top[i], np.array(out[i]) + (0, 1, 0), kind, tone)
        if names[i] not in skip:
            quad(low[i], low[j], mid[j], mid[i], out[i], kind, tone)


def sweep(line, wide, thick, across, kind=IRON, tone=.5, ends=(True, True)):
    """a flat bar bent along a line; `across`: the way its width goes"""
    line = np.array(line, float)
    w = np.broadcast_to(wide, len(line))
    x = np.array(across, float)
    rings = []
    for i, q in enumerate(line):
        d = line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        y = np.cross(d, x)
        y /= np.linalg.norm(y)
        rings.append([q + x * w[i] / 2 * s + y * thick / 2 * t for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for i in range(len(line) - 1):
        a, b = rings[i], rings[i + 1]
        mid = (sum(a) + sum(b)) / 8
        for e in range(4):
            f = (e + 1) % 4
            quad(a[e], a[f], b[f], b[e], (a[e] + a[f] + b[f] + b[e]) / 4 - mid, kind, tone)
    for i, on in ((0, ends[0]), (-1, ends[1])):
        if on:
            quad(*rings[i], line[i] - line[1 if i == 0 else -2], kind, tone)


def rod(line, r, k=5, kind=IRON, tone=.5):
    line = np.array(line, float)
    ring = []
    for i, q in enumerate(line):
        d = line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        x = np.array([1., 0, 0]) if abs(d[0]) < .8 else np.array([0, 0, 1.])
        x = x - d * (x @ d)
        x /= np.linalg.norm(x)
        y = np.cross(d, x)
        ring.append([(q + (x * math.cos(a) + y * math.sin(a)) * r, x * math.cos(a) + y * math.sin(a)) for a in np.arange(k) / k * 2 * math.pi])
    base = len(Q[0])
    for g in ring:
        for v, n in g:
            Q[0].append(v), Q[1].append(n), Q[2].append(kind), Q[3].append(tone)
    for i in range(len(line) - 1):
        for j in range(k):
            a, b, c, d = base + i * k + j, base + i * k + (j + 1) % k, base + (i + 1) * k + j, base + (i + 1) * k + (j + 1) % k
            Q[4] += [(a, b, c), (b, d, c)]


# ------------------------------------------------------------ the trough
def outer(y):
    """how far out the long sides and the ends stand at this height: it is narrower below"""
    t = 1 - (y - LOW) / (TOP - LOW)
    return TZ - 2.4 * t, TX - 1.8 * t


def long_side(s):
    """one long side, s = -1 yours, with a notch for every iron: shallow on your side, deep on the far one"""
    half, deep = (1.75, 1.35) if s < 0 else (1.65, 1.9)
    marks = [(-TX, TOP)]
    for c in SLOTS:
        marks += [(c - half, TOP), (c - half + .35, TOP - deep), (c + half - .35, TOP - deep), (c + half, TOP)]
    marks.append((TX, TOP))
    wall, lip, lap = .8, .75, 3.0                        # how thick; the bar along its edge stands out, and so far down it goes
    for (xa, ya), (xb, yb) in zip(marks[:-1], marks[1:]):
        def at(x, y, off):
            z, e = outer(y)
            k = e / TX
            return (x * k if off <= 0 and abs(x) > TX - .1 else x, y, s * (z + off))
        for a, b in ((xa, xb),):
            quad(at(a, LOW, 0), at(b, LOW, 0), at(b, TOP - lap, 0), at(a, TOP - lap, 0), (0, 0, s), IRON, .5)                # outside
            quad(at(a, TOP - lap, 0), at(b, TOP - lap, 0), at(b, TOP - lap, lip), at(a, TOP - lap, lip), (0, -1, 0), IRON, .2)
            quad(at(a, TOP - lap, lip), at(b, TOP - lap, lip), at(b, yb, lip), at(a, ya, lip), (0, 0, s), IRON, .2)          # the bar
            quad(at(a, ya, lip), at(b, yb, lip), at(b, yb, -wall), at(a, ya, -wall), (0, 1, 0), IRON, .9)                     # its edge, rubbed bright
            quad(at(a, LOW + .5, -wall), at(b, LOW + .5, -wall), at(b, yb, -wall), at(a, ya, -wall), (0, 0, -s), IRON, .1)   # inside


for s in (-1, 1):
    long_side(s)
    lz, lx = outer(LOW)                                   # the ends
    e = s * TX
    quad((s * lx, LOW, -lz), (s * lx, LOW, lz), (e, TOP + .7, TZ + .75), (e, TOP + .7, -TZ - .75), (s, 0, 0), IRON, .5)
    quad((s * (lx - .8), LOW + .5, -lz + .8), (s * (lx - .8), LOW + .5, lz - .8), (e - s * .8, TOP + .7, TZ - .8), (e - s * .8, TOP + .7, -TZ + .8), (-s, 0, 0), IRON, .1)
    quad((e, TOP + .7, -TZ - .75), (e, TOP + .7, TZ + .75), (e - s * .9, TOP + .7, TZ + .75), (e - s * .9, TOP + .7, -TZ - .75), (0, 1, 0), IRON, .9)
quad((-TX + 2, LOW + .5, -TZ + 2.4), (TX - 2, LOW + .5, -TZ + 2.4), (TX - 2, LOW + .5, TZ - 2.4), (-TX + 2, LOW + .5, TZ - 2.4), (0, 1, 0), IRON, .1)


# ------------------------------------------------------------ bands that run down into legs, with a foot rolled up at the ground
def leg(x, s, top=TOP - 3.2, z=None):
    z0, z1 = outer(top)[0] + .55 if z is None else z, outer(LOW)[0] + .55 if z is None else z
    line = [(x, top, s * z0), (x, LOW, s * z1), (x, -8, s * (z1 + .1)), (x, SHELF - 4, s * (z1 + .8)), (x, -LEGS + 9, s * (z1 + 2.4))]
    r, m = 2.6, np.array([x, -LEGS + 2.6 + .9, s * (z1 + 6.6)])                                # the foot: out, down and round
    for a in np.linspace(-2.5, 1.5, 6):
        line.append((x, m[1] + r * math.sin(a), m[2] + s * r * math.cos(a)))
    sweep(line, [5.4, 5.4, 5.4, 5.0, 4.8, 4.6, 4.5, 4.3, 4.1, 3.8, 3.4], 2.3, (1, 0, 0), tone=.4)


for s in (-1, 1):
    for x in (-72, 72):
        leg(x, s)
    leg(-117.5, s, BOARD[2] - 4.6, 21.0)
    for x in STRAPS[1:-1]:                               # bands without a leg
        sweep([(x, TOP - 3.0, s * (outer(TOP - 3.0)[0] + .45)), (x, LOW - .4, s * (outer(LOW)[0] + .45))], 3.2, .9, (1, 0, 0), tone=.4, ends=(False, True))
    for a, b in ((-117.5, -72), (-72, 72)):               # bars from leg to leg carry the shelf
        slab((a, SHELF - 5.6, s * 21.4 - .9), (b, SHELF - 2.4, s * 21.4 + .9), IRON, 0, .4, ('-x', '+x'))
    slab((BOARD[0] + 1.5, BOARD[2] - 7.6, s * 21.0 - .8), (-TX, BOARD[2] - 4.4, s * 21.0 + .8), IRON, 0, .4, ('+x',))        # and the board
for x in (-117.5, -72, 0, 72):
    slab((x - 1.6, SHELF - 4.4, -20.5), (x + 1.6, SHELF - 2.4, 20.5), IRON, 0, .3, ('-z', '+z'))
for k, z in enumerate((-15.0, 0., 15.0)):                 # the shelf: three long boards
    y = SHELF + (.25, -.1, .1)[k]
    slab((-120.5 + (0, 1.5, .4)[k], y - 2.4, z - 6.9), (75.5 - (1.2, 0, 2.0)[k], y, z + 6.9), WOOD, .5, None, ('-y',))
x0, x1, top = BOARD                                       # the board at your right: three thick planks, worn round
wide = (x1 - x0 - .8) / 3
for k in range(3):
    a = x0 + k * (wide + .4)
    slab((a, top - 4.4 + .1 * (k == 1), -DEEP + (.5, 0, .7)[k]), (a + wide, top - (0, .12, .05)[k], DEEP - (0, .6, .2)[k]), BOARDS, .7)
# a handle at the hot end
for z in (-7, 7):
    sweep([(TX - .6, 13.6, z), (TX + 4.6, 13.6, z)], 2.0, 1.2, (0, 0, 1), ends=(False, False))
rod([(TX + 4.6, 13.6, -10), (TX + 4.6, 13.6, 10)], 1.05, 6, WOOD, .7)
# a rail under the board's front, with a cloth for greasy hands
rod([(-117.5, 10.5, -26.4), (-81, 10.5, -26.4)], .55, 5)
for x in (-117.5, -81):
    sweep([(x, 10.5, -21.5), (x, 10.5, -26.9)], 1.6, .9, (1, 0, 0), ends=(False, True))
V = []
for side in (0, 1):                                       # it hangs over the rail, longer in front
    rows = [(10.5 + .9, 0.), (4., 1.), (-4., 1.6), (-12.5 if side == 0 else -5.5, 1.9)]
    for i in range(3):
        for j in range(4):
            def at(r, c):
                x = -110 + c * 4.1 + .5 * math.sin(r * 2 + c)
                fold = .75 * math.sin(c * 2.2 + side) * (r / 3)
                return (x, rows[r][0] + .5 * math.sin(c * 1.7) * (r == 3), -26.4 + (-1 if side == 0 else 1) * ((.0 if r == 0 else .8) + .1 * rows[r][1]) + fold * (1 if side == 0 else .5))
            quad(at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), (0, 0, -1 if side == 0 else 1), CLOTH, side)
# the lamp's iron: up at the far corner and away from the smoke
CROOK = [POST + [0, SHELF - 2, 0], POST + [0, 40, 0], POST + [0, 86, 0]] + [POST + [6.25 - 6.25 * math.cos(w), 86 + 6.6 * math.sin(w), 0] for w in np.linspace(.5, math.pi + .25, 6)]
rod(CROOK, .75, 6)
for y, x in ((SHELF - 4., 71.), (TOP - 5., 74.)):          # held by the leg and by the trough
    slab((x, y - 1.3, POST[2] - 1.2), (POST[0] + 1.3, y + 1.3, POST[2] + 1.2), IRON, 0, .3, ('-x',))
HOOK = POST + [0, 64., 0]
rod([HOOK, HOOK + [0, -.6, -2.4], HOOK + [0, .8, -3.4]], .4, 5)


# a sack of charcoal at the far end of the shelf, its mouth rolled down
def sack():
    c = np.array([-97., SHELF, 2.])
    rows = [(0, 11.5, 0), (4, 14.2, 0), (12, 14.6, 0), (20, 13.2, 0), (25, 12.0, 0), (27.5, 12.9, 0), (26.2, 13.8, 0), (23.0, 13.6, 0)]
    k = 11
    P = np.zeros((len(rows), k, 3))
    for i, (y, r, _) in enumerate(rows):
        for j in range(k):
            a = j / k * 2 * math.pi
            m = 1 + .07 * math.sin(a * 2 + 1 + y * .05) + .05 * math.sin(a * 3 + y * .11) + .025 * math.sin(a * 7 + y * .3)
            P[i, j] = c + (math.cos(a) * r * m * 1.12, y + .9 * math.sin(a * 2 + .5) * (y / 25), math.sin(a) * r * m * .98)
    for i in range(len(rows) - 1):
        for j in range(k):
            q = [P[i, j], P[i, (j + 1) % k], P[i + 1, (j + 1) % k], P[i + 1, j]]
            m = sum(q) / 4 - c
            quad(*q, (m[0], 0 if i < 4 else 8, m[2]), SACK, .5)
    # the charcoal in it
    lift = np.array([0, -2.4, 0])
    mid = c + (0, 27.0, 0)
    ring = [P[4, j] * [1, 1, 1] + lift * .4 + (c - P[4, j]) * [.10, 0, .10] for j in range(k)]
    inner = [mid + ((P[4, j] - c) * [.52, 0, .52]) + (0, .9 * math.sin(j * 2.3), 0) for j in range(k)]
    for j in range(k):
        quad(ring[j], ring[(j + 1) % k], inner[(j + 1) % k], inner[j], (0, 1, 0), COAL, (j * .37) % 1)
    for j in range(1, k - 1, 2):
        quad(inner[0], inner[j], inner[j + 1], inner[min(j + 2, k - 1)], (0, 1, 0), COAL, (j * .61) % 1)


sack()


# ------------------------------------------------------------ what throws shade on what
def every(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    t = np.clip((y - LOW) / (TOP - LOW), 0, 1)
    hz, hx = TZ - 2.4 * (1 - t), TX - 1.8 * (1 - t)
    side = np.maximum(np.abs(x) - hx, np.abs(z) - hz)
    d = np.minimum(np.maximum(np.abs(side + .4) - .4, np.maximum(LOW - y, y - TOP)), np.maximum(side, np.abs(y - LOW - .25) - .25))
    for lo, hi in (((x0, top - 4.4, -DEEP), (x1, top, DEEP)), ((-120, SHELF - 2.4, -22), (75, SHELF, 22)), ((-111, SHELF, -11), (-83, SHELF + 24, 15))):
        lo, hi = np.array(lo), np.array(hi)
        d = np.minimum(d, box(p, (lo + hi) / 2, (hi - lo) / 2, 0.))
    return np.minimum(d, y + LEGS)                        # the ground


iron, rust = scan('iron_worn-dark', .5, .46, (1.0, .96, .92)), scan('iron_rust-smooth', .7, .55)
ashy, plank, table = scan('ash_fire-pit', .4, .8), scan('wood_planks-dark-worn', .85, .95), scan('wood_oiled-worn-table', .85, 1.22)
burlap, coal, linen = scan('cloth_burlap-dense', .8, .80), scan('ash_fire-pit', .3, .42), scan('cloth_linen', .5, 1.0)
clay, lampiron = scan('clay_fired-pot', .9, .85), scan('iron_worn-dark', .5, .62, (1.0, .96, .92))
dark = scan('wood_oiled-dark', .95, 1.5)


def paint(at):
    p, n, ao, kind, tone = at['p'], at['n'], at['ao'], np.round(at['kind']).astype(int), at['tone']
    x, y, z = p.T
    flat = np.abs(n[:, 1]) > .7
    wide = np.abs(n[:, 0]) > np.abs(n[:, 2])
    u, v = np.where(wide & ~flat, z, x), np.where(flat, z, y)
    # iron: hammered, rusty below, bright where irons rub, sooty inside
    c = iron.at(u / 26, v / 26)
    c = c * (1.0 + 1.10 * step(.25, .75, N1.fbm(p, .42, 2)))[:, None]
    low = step(4, -60, y)
    c = mix(c, rust.at(u / 30, v / 30) * 1.45, step(.47, .72, N2.fbm(p, .16, 4) + .16 * step(9, 4, y) + .10 * low) * .75)
    inside = (tone < .15) & (np.abs(x) < TX)
    c = np.where(inside[:, None], mix(c * .5, ashy.at(u / 20, v / 20) * .30, .6), c)
    edge = tone > .8
    c = np.where(edge[:, None], c * 1.5 + .10, c)
    near = np.min([np.abs(x - q) for q in SLOTS], 0)
    burnt = step(3.1, 1.4, near) * step(TOP - 5, TOP - .5, y) * (np.abs(x) < TX - 2) * (np.abs(z) > 18)
    c = c * (1 - .42 * burnt)[:, None]
    for lean, much in ((.35, .5), (-.5, .35)):                # fat that ran down from the notches and burnt on
        run = step(.62, .74, N2.fbm(np.stack([x * 1.0, y * .06 + lean, z * 0], -1), .55, 2)) * step(3, 14, y) * (np.abs(z) > 19) * (np.abs(x) < TX)
        c = c * (1 - much * run)[:, None]
    # a strip of copper all along both long sides, with a row of hammered dots
    out = (np.abs(x) < TX - .3) & (np.abs(z) > 20) & (np.abs(n[:, 2]) > .7) & (tone > .45) & (tone < .55) & (y > LOW)
    strip = out & (np.abs(y - 13.4) < 1.55)
    cu = np.tile(hexc('#8a4a24'), (len(c), 1)) * (.65 + .8 * N1.fbm(p, .55, 3))[:, None]
    cu = mix(cu, np.tile(hexc('#56684e'), (len(c), 1)), step(.60, .74, N2.fbm(p + 3, .4, 3)) * .6)
    dots = np.hypot((x + 1.5) % 3. - 1.5, y - 13.4)
    cu = cu * (1 + .55 * step(.75, .35, dots) - .45 * step(.5, .9, dots) * step(1.25, .9, dots))[:, None]
    cu = cu * (1 - .5 * step(1.15, 1.5, np.abs(y - 13.4)))[:, None]
    c = np.where(strip[:, None], cu, c)
    rivet = np.zeros(len(p))                                   # rivets in the bands
    for q in STRAPS:
        for h in (7., 14.):
            rivet = np.maximum(rivet, step(1.05, .75, np.hypot(x - q, y - h)) * (np.abs(z) > 19))
    c = mix(c, c * 1.7 + .05, rivet * (tone < .45) * (tone > .35))
    # wood of the shelf, black with charcoal, and mud on the feet
    w = plank.at(u / 60 + tone * .7, v / 34 + tone * .3)
    w = w * (.62 + .55 * tone)[:, None] * (.72 + .5 * N1.fbm(p, .10, 3))[:, None]
    w = mix(w, w * .28, step(.38, .66, N2.fbm(p, .09, 4) + .25 * step(20, 60, x) + .2 * step(-70, -90, x)) * flat * .85)
    grip = (x > TX) & (y > 5)
    w = np.where(grip[:, None], dark.at(np.arctan2(y - 13.6, x) / 3, z / 14), w)
    c = np.where((kind == WOOD)[:, None], w, c)
    # the board: pale and rubbed, flour in it, a ring where the sumac stands, cuts that run one way
    b = table.at(z / 46 + tone * .8, x / 40 + tone * .37)
    b = b * (.74 + .34 * tone)[:, None] * (.78 + .42 * N1.fbm(p * [1, 1, .3], .16, 4))[:, None]
    up = n[:, 1] > .7
    b = mix(b, b * .55, step(.56, .74, N2.fbm(p, .13, 4)) * .55 * up)
    b = mix(b, np.tile(hexc('#b9ab90'), (len(b), 1)), step(.50, .78, N1.fbm(p + 31, .10, 4)) * .30 * up)
    cuts = np.zeros(len(p))
    for k in range(26):
        a, cx, cz, l = rng.normal(.35, .16), rng.uniform(-116, -84), rng.uniform(-18, 10), rng.uniform(3, 8)
        s, t = (x - cx) * math.cos(a) + (z - cz) * math.sin(a), -(x - cx) * math.sin(a) + (z - cz) * math.cos(a)
        cuts = np.maximum(cuts, step(.30, .08, np.abs(t)) * step(l, l * .7, np.abs(s)))
    b = mix(b, b * .55, cuts * up * .7)
    r = np.hypot(x + 112., z + 13.5)
    b = mix(b, b * hexc('#8a3a30') * 1.2, np.exp(-((r - 4.6) / .8) ** 2) * up * .75 + step(8, 3, r + 5 * N2.fbm(p, .6, 2)) * up * .35)
    b = b * (1 - .45 * step(DEEP - 1.6, DEEP, np.abs(z)) * up)[:, None]
    c = np.where((kind == BOARDS)[:, None], b, c)
    # a washed-out blue cloth with a few pale stripes
    cl = linen.at(x / 16, y / 16)
    cl = cl / np.maximum(cl.mean(0), .01) * hexc('#33506a')
    row = np.min([np.abs(y - q) for q in (-9.6, -7.6, -1.0, 6.0)], 0)
    cl = mix(cl, np.tile(hexc('#b7ab92'), (len(cl), 1)), step(.75, .45, row) * .85)
    cl = mix(cl, cl * [.75, .55, .45], step(.55, .72, N1.fbm(p, .22, 3)) * .6)
    c = np.where((kind == CLOTH)[:, None], cl, c)
    a = np.arctan2(z - 2, x + 97)
    sk = burlap.at(a * 14 / 17, y / 17)
    sk = sk / np.maximum(sk.mean(0), .01) * hexc('#87683c')
    thread = np.where((np.floor(a * 14 / .8) + np.floor(y / .8)) % 2 > 0, 1.16, .84)      # coarse cloth
    sk = sk * (thread * (.62 + .7 * N1.fbm(p * [1.6, .5, 1.6], .16, 3)))[:, None]
    seam = step(.9, .5, np.abs((x + 97) - .8 * np.sin(y * .3))) * (z < 2)
    sk = sk * (1 - .4 * seam)[:, None]
    sk = mix(sk, sk * .22, step(SHELF + 12, SHELF + 27, y + 9 * (N2.fbm(p, .2, 3) - .5)) * .8)
    c = np.where((kind == SACK)[:, None], sk, c)
    lump = coal.at(x / 9 + tone, z / 9 + tone * .3) * (.45 + 1.1 * tone)[:, None]
    c = np.where((kind == COAL)[:, None], lump, c)
    c = mix(c, c * hexc('#8a7358') * 1.1, step(-LEGS + 14, -LEGS + 2, y) * .75)
    return c * (.30 + .70 * np.clip(ao, 0, 1))[:, None]


def solid(parts, at, size, paint, f, reach):
    v, n, extra, t = parts
    q = v[t]
    flip = np.einsum('ij,ij->i', np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), n[t].sum(1)) < 0
    t = np.where(flip[:, None], t[:, ::-1], t)
    ao = occlusion(f, v, n, reach)
    m, t, uv = unwrap(v, t, 2, size)
    d = dict(p=v[m], n=n[m], ao=ao[m], **{k: x[m] for k, x in extra.items()})
    sheet[at[1]:at[1] + size, at[0]:at[0] + size] = bake((size, size), uv, t, d, paint)[..., :3]
    print(len(t), 'triangles', v.min(0).round(1), v.max(0).round(1), 'uv', uv.max(0).round(2))
    return v[m], n[m], (uv * size + at) / [S, H], t


V, N, K, T, F = (np.array(q, float) for q in Q)
wave = .35 * np.sin(V[:, 0] * .075 + 1) * step(4, 18, V[:, 1]) * (np.abs(V[:, 0]) < TX + .1)       # sheet iron bent by hand is never quite straight
V[:, 2] += wave * (np.abs(V[:, 2]) > 18)
a = solid((V, N, dict(kind=K, tone=T), F.astype(int)), (0, 0), S, paint, every, 9.)
oil = lamp(LAMP, LAMP_TURN)
v, t = mesh(oil, LAMP - [9, 4, 9], LAMP + [9, 11, 9], .18, 380)
b = solid((v, normals_of(oil, v, .06), {}, t), (0, S), 64, paint_lamp(LAMP, clay, lampiron, LAMP_TURN), oil, 1.5)
under = (a[0][a[3]][:, :, 1] < LOW - .3).any(1)            # legs, shelf and sack are a mesh of their own: the light of the coals doesn't go through the floor
for name, t in (('Manqal', a[3][~under]), ('Manqal_Under', a[3][under])):
    used, t = np.unique(t, return_inverse=True)
    parts = [(a[0][used], a[1][used], a[2][used], t.reshape(-1, 3))] + ([(*b[:3], b[3] + len(used))] if name == 'Manqal' else [])
    v, n, uv, t = (np.concatenate([q[i] for q in parts]) for i in range(4))
    glb.add(name, v * .01, n, uv, t, mat)
    print(name, len(t))

# ------------------------------------------------------------ the air holes low down in both long sides: one sees the coals glow through them.
# UV2 is the patch of coals behind each, as in kebab/coals.gd
V, N, U, W, T = [], [], [], [], []
for s in (-1, 1):
    for x in np.arange(-72 + 6, 72, 6.):
        if min(abs(x - q) for q in STRAPS) < 2:
            continue
        k, y, r = len(V), 8.6, 1.25
        for a_ in np.arange(6) / 6 * 2 * math.pi + .3:
            yy = y + r * math.sin(a_)
            V.append((x + r * math.cos(a_), yy, s * (outer(yy)[0] + .12)))
            N.append((0, 0, s)), U.append((.5 + .5 * math.cos(a_), .5 + .5 * math.sin(a_))), W.append((x / (TX - 2.2) * .5 + .5, .5 + .38 * s))
        T += [(k, k + j, k + j + 1)[::s] for j in range(1, 5)]
V = np.array(V)
V[:, 2] += .35 * np.sin(V[:, 0] * .075 + 1) * step(4, 18, V[:, 1])
glb.add('Manqal_Holes', V * .01, np.array(N, float), np.array(U), np.array(T), mat, uv2=np.array(W))
print('holes', len(T))
glb.save(os.path.join(OUT, 'manqal.glb'))
picture(os.path.join(OUT, 'manqal.png'), sheet)
