"""Everything of metal for all houses: pots, kettles, pans, ladles, knives, a smith's and a carpenter's tools, nails, and barrels with their hoops.
Maker: "Rebuild the village cooking gear shop". Look at them:  python tools/shops/gallery.py metal OUT_DIR

b      the room (a Bag). Sizes are metres. seed: every seed gives a thing of its own: another dent, another patina, another handle. Never the same seed side by side.
Vessels stand:       pot(b, at, r, h, seed, turn)   at is the middle of the foot.
Pans, lids and tools hang, lie or lean. `how` says which:
    how=hang(at, n, spin)      at: the nail, n: where the wall looks, spin: a little crooked (radians). It hangs clear of the wall by itself
    how=lie(at, turn, over)    on a table or a floor. at: its middle, turn: where its business end points, over=True: on its other side
    how=lean(foot, head, n)    its business end up at `head`, its grip down at `foot`, its front looks along n
    how=stuck(foot, head, n)   the same the other way round: business end down at `foot` (in a jar, in a pot, in embers)
Metals: 'copper', 'iron', 'steel' (bright), 'rust'. Soot and wear come by themselves."""
import math

import numpy as np

from hand import TAU, UP, Bag, Noise, place, step, unit, v3

BRIGHT = 'slab'                                                 # the palest grey there is: ground edges, tin inside of copper
METAL = dict(copper='copper', iron='iron', steel=BRIGHT, rust='rust', tin=BRIGHT)
X, Y, Z = np.eye(3)
_NO = Noise(41)


# ------------------------------------------------------------ how a thing is put somewhere
def frame(at, right, up, front, eye=(0, 0, 0)):
    """the matrix that brings a thing's own x, y, z onto these three and its place `eye` to `at`"""
    m = np.eye(4)
    m[:3, :3] = np.stack([right, up, front], 1)
    m[:3, 3] = np.asarray(at, float) - m[:3, :3] @ np.asarray(eye, float)
    return m


def hang(at, n=(0, 0, 1), spin=0.):
    return ('hang', np.asarray(at, float), unit(n), spin)


def lie(at, turn=0., over=False):
    return ('lie', np.asarray(at, float), turn, over)


def lean(foot, head, n=(0, 0, 1)):
    return ('lean', np.asarray(foot, float), np.asarray(head, float), unit(n))


def stuck(foot, head, n=(0, 0, 1)):
    return ('stuck', np.asarray(foot, float), np.asarray(head, float), unit(n))


def _put(b, q, how):
    """a tool's own frame: its eye (where the nail goes) is zero, it goes down along -y, its front is +z"""
    p = np.concatenate([x.reshape(-1, 3) for x in q.p])
    lo, hi = p.min(0), p.max(0)
    kind = how[0]
    if kind == 'hang':
        _, at, n, spin = how
        s = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + s * math.sin(spin))
        m = frame(at + n * max(.004, -lo[2] + .003), np.cross(up, n), up, n)
    elif kind == 'lie':
        _, at, turn, over = how
        d = v3(math.cos(turn), 0, -math.sin(turn))              # where its business end points
        f = -UP if over else UP
        m = frame(at + UP * (hi[2] if over else -lo[2]), np.cross(-d, f), -d, f, (0, (lo[1] + hi[1]) / 2, 0))
    else:
        _, foot, head, n = how
        up = unit(foot - head if kind == 'lean' else head - foot)
        n = unit(n - up * (n @ up))
        end = v3(0, lo[1], 0)
        m = frame(head if kind == 'lean' else foot, np.cross(up, n), up, n, end)
    b.take(q, m)
    return m


def _new(seed):
    q = Bag(int(seed) * 7919 + 13)
    return q, q.r


# ------------------------------------------------------------ how things are made
def loft(q, path, wide, high, tile, side, n=12, square=2., cap=True, along=None):
    """a body along `path`: at each place an oval so wide (along `side`) and so high. square: 2 an oval, 4 and more a bar with soft edges. along: all its cuts lie square to this"""
    path = np.asarray(path, float)
    m = len(path)
    wide, high = (np.broadcast_to(np.asarray(x, float), (m,)) for x in (wide, high))
    sq = np.broadcast_to(np.asarray(square, float), (m,))
    d = unit(np.gradient(path, axis=0)) if m > 2 else np.repeat(unit(path[1:] - path[:1]), 2, 0)
    if along is not None:
        d = np.repeat(unit(np.asarray(along, float))[None], m, 0)
    a = np.linspace(0, TAU, n + 1) + (math.pi / n)
    P = []
    s = np.asarray(side, float)
    for k in range(m):
        x = unit(s - (s @ d[k]) * d[k])
        y = np.cross(d[k], x)
        c, e = np.cos(a), np.sin(a)
        cx, cy = np.sign(c) * np.abs(c) ** (2 / sq[k]), np.sign(e) * np.abs(e) ** (2 / sq[k])
        P.append(path[k] + cx[:, None] * x * wide[k] + cy[:, None] * y * high[k])
    P = np.array(P)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[m // 2], axis=0), axis=1))])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    off = q.r.random(2) * 2
    g = q.group()
    q.grid(P, np.stack(np.meshgrid(around, L), -1) + off, tile, g)
    if cap:
        e = 'end' if tile in ('wood', 'warm', 'grey', 'dark') else tile
        for k, turn in ((0, True), (m - 1, False)):
            o = P[k][:n]
            i = np.array([(0, j, j + 1) for j in range(1, n - 1)])
            i = i[:, ::-1] if turn else i
            q.tris(o[i], (np.stack([a[:n] * .01, np.sin(a[:n]) * .01], -1) + off)[i], e)
    return P


def bead(r, h, k, fold=1.):
    """the rim of a vessel: its edge rolled over a wire of radius k. Goes up outside and down inside"""
    a = np.radians(np.linspace(-75, 205, 7))
    return [(r + k * .55 * fold + k * math.cos(x), h - k + k * math.sin(x)) for x in a]


def beaten(seed, much=.006):
    """dents of the hammer, and never quite round"""
    a, c = _NO.g[seed % 32, 3, 5] * 3, _NO.g[5, seed % 32, 9] * 3
    return lambda A, H: 1 + much * (np.sin(A * 2 + a) * .5 + np.sin(A * 7 + H * 60 + c) * .35 + np.sin(A * 5 - H * 90 + a) * .3)


def vessel(q, prof, t, k, n, tile, inner, seed, much=.006, bottom=None):
    """prof: the outside, from the foot to the edge. t: how thick the metal is, k: the bead of its rim. Its inside is a wall of its own, tinned"""
    prof = np.asarray(prof, float)
    r, h = prof[-1]
    rim = bead(r, h, k)
    sh = beaten(seed, much)
    out = [(.001, .0015), (prof[0][0] * .93, .0012)] + [tuple(x) for x in prof[:-1]] + rim
    q.lathe(out, n, (0, 0, 0), tile, 0, 0., shape=sh)
    ins = [(rim[-1][0], rim[-1][1])]
    for x, y in prof[-2::-1]:
        ins.append((max(x - t, .004), max(y, .004)))
    y0 = bottom if bottom is not None else ins[-1][1] + t + .0025
    ins = [(x, max(y, y0)) for x, y in ins]
    ins += [(ins[-1][0] * .55, y0 - .0005), (.001, y0)]
    q.lathe(ins, n, (0, 0, 0), inner, 0, 0., shape=sh)
    return lambda y: float(np.interp(y, prof[:, 1], prof[:, 0]))


def rivet(q, at, n, r=.006, tile='copper'):
    q.lathe([(r * 1.05, -.001), (r, r * .30), (r * .72, r * .62), (.001, r * .78)], 7, at, tile, 0, axis=n)


def plate(q, R, y, ang, wide, high, tile, studs=2, thick=.003, stud='copper'):
    """a leaf of metal that lies on a round wall (R(y): how far out the wall is there) and is riveted to it. ang: where round it, in lathe's own angle"""
    rows, cols = np.linspace(-1, 1, 7), np.linspace(-1, 1, 6)
    P = []
    r0 = R(y)
    for v in rows:
        w = wide * max(.0, 1 - abs(v) ** 3.2) ** .5 + wide * .06
        l = []
        for u in cols:
            yy = y + v * high
            edge = max(abs(u), abs(v)) > .99
            a = ang + u * w / r0
            r = R(yy) + (-.001 if edge else thick)
            l.append((math.cos(a) * r, yy, -math.sin(a) * r))
        P.append(l)
    q.grid(np.array(P), np.stack(np.meshgrid(cols * wide, rows * high), -1) + q.r.random(2), tile, q.group())
    for k in range(studs):
        v = (k + .5) / studs * 2 - 1
        yy = y + v * high * .92
        o = v3(math.cos(ang), 0, -math.sin(ang))
        rivet(q, o * (R(yy) + thick * .8) + UP * yy, o, .0052 + wide * .06, stud)


def _round(ang):
    o = v3(math.cos(ang), 0, -math.sin(ang))
    return o, np.cross(UP, o)


def grown(q, pts, rad, tile, n=9, foot=1.55, flat=1., up=None, head=None):
    """a handle: a bent bar that spreads where it meets the wall, as if it grew out of it"""
    p = q.bend(pts, 4)
    t = np.linspace(0, 1, len(p))
    r = np.interp(t, np.linspace(0, 1, len(np.atleast_1d(rad))) if np.ndim(rad) else [0, 1], rad if np.ndim(rad) else [rad, rad])
    e = np.exp(-(t / .10) ** 2) + (np.exp(-((1 - t) / .10) ** 2) if head is None else 0)
    q.tube(p, r * (1 + (foot - 1) * e), n, tile, flat=flat, up=up, caps=True)
    return p


def loop_ear(q, R, y, ang, wide, out, rad, tile, rise=.0, studs=1):
    """an ear one takes a pot by: lies flat, both its ends on leaves of metal riveted to the wall"""
    o, s = _round(ang)
    r = R(y)
    dz = wide / 2
    a = dz / r
    p = []
    for k, (u, f) in enumerate(((-1, -.004), (-1.06, out * .45), (-.78, out * .92), (0, out), (.78, out * .92), (1.06, out * .45), (1, -.004))):
        oo, _ = _round(ang + u * a)
        p.append(oo * (r + f) * (1 if abs(u) > .99 else 1) + UP * (y + rise * (f / out)))
    grown(q, p, [rad, rad * 1.02, rad * 1.18, rad * 1.02, rad], tile)
    for u in (-1, 1):
        plate(q, R, y - .002, ang + u * a, rad * 2.1, rad * 2.9, tile, 0)
        for v in (-1, 1) if studs else ():
            oo, _ = _round(ang + u * a)
            yy = y - .002 + v * rad * 2.15
            rivet(q, oo * (R(yy) + .001) + UP * yy, oo, rad * .62)


def lug(q, R, y, ang, r, tile):
    """a small standing eye on a leaf of metal, for a bail to turn in. Returns its middle"""
    o, s = _round(ang)
    plate(q, R, y - r * 1.3, ang, r * 1.5, r * 1.9, tile, 2, stud='iron' if tile == 'copper' else 'copper')
    c = o * (R(y) + r * .45) + UP * (y + r * .55)
    a = np.linspace(0, TAU, 13)[:-1]
    q.ring(c + np.outer(np.cos(a), s) * r + np.outer(np.sin(a), UP) * r, r * .36, 7, tile)
    return c


def bail(q, a, c, high, rad, tile='iron', grip=None, fall=0.):
    """the bow a kettle hangs by, from eye to eye, its ends hooked into them. fall: how far it has dropped to one side, radians. grip: a turned wooden sleeve"""
    a, c = np.asarray(a, float), np.asarray(c, float)
    m, h = (a + c) / 2, (c - a) / 2
    s = np.linalg.norm(h)
    x = h / s
    y = UP * math.cos(fall) + np.cross(x, UP) * math.sin(fall)
    out = rad * 2.4
    p = [a + x * out - y * rad * 1.5, a - x * rad * .2 - y * rad * 2.4, a - x * out - y * rad * .8, a - x * out * .9 + y * high * .18]
    t = np.linspace(math.pi * .86, math.pi * .14, 9)
    p += [m + x * math.cos(u) * s * 1.06 + y * high * (.12 + .88 * math.sin(u)) for u in t]
    p += [c + x * out * .9 + y * high * .18, c + x * out - y * rad * .8, c + x * rad * .2 - y * rad * 2.4, c - x * out - y * rad * 1.5]
    p = q.bend(p, 3)
    q.tube(p, rad, 8, tile)
    if grip:
        g = s * .52
        top = m + y * high
        z = np.linspace(-1, 1, 9)
        w = rad * np.array([1.5, 2.2, 2.5, 2.7, 2.8, 2.7, 2.5, 2.2, 1.5])
        q.tube(np.array([top + x * g * u - y * high * .10 * abs(u) ** 2.2 for u in z]), w, 10, grip)
    return m + y * high


def pipe(q, pts, rad, tile, n=12, wall_=.0025, deep=.03):
    """a spout: open at its end, with a lip"""
    p = q.bend(pts, 5)
    r = np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(rad)), rad)
    r[-1] *= 1.10
    P = q.tube(p, r, n, tile, caps=False)
    d = unit(p[-1] - p[-2])
    e, c = P[-1], p[-1]
    inn = c + (e - c) * (1 - wall_ / r[-1] * 1.3) + d * wall_ * .3
    dn = c - d * deep + (e - c) * .62
    u = np.linspace(0, .1, n + 1)
    G = np.array([e, inn, dn])
    q.grid(G[:2], np.stack(np.meshgrid(u, [0, .01]), -1), tile, q.group())
    q.grid(G[1:], np.stack(np.meshgrid(u, [0, .04]), -1), 'coal', q.group())
    i = np.array([(0, k, k + 1) for k in range(1, n - 1)])
    q.tris(dn[:n][i], np.zeros((n - 2, 3, 2)) + .3, 'coal')


def eye(q, at, r, rad, tile, front=Z, open_=0.):
    """the ring at the end of a grip, a nail goes through it"""
    f = unit(front)
    x = unit(np.cross(f, UP if abs(f[1]) < .8 else X))
    y = np.cross(f, x)
    a = np.linspace(0, TAU, 13)[:-1]
    q.ring(np.asarray(at, float) + np.outer(np.cos(a), x) * r + np.outer(np.sin(a), y) * r, rad, 7, tile)


def soot(q, high, much=.9, rough=.35, tile='coal'):
    """black from the fire, up to so high"""
    q.soil(lambda p, f, t: (much * step(high * 1.25, high * .25, p[:, 1] + high * rough * _NO(p, .05)) * (t != _n(BRIGHT)), None), tile)


def aged(q, seed, tile, much=.55, of=None):
    """spots where a second metal shows: rust on iron, dark skin on copper"""
    o = v3(seed * 1.7, seed * .9, seed * 2.3)
    q.soil(lambda p, f, t: (None, much * step(.10, .75, _NO(p + o, .09) + .5 * _NO(p + o, .03)) * ((t == _n(of)) if of else True)), None, tile)


def _n(tile):
    from tiles import NAMES
    return NAMES.index(tile)


def knob(q, y, s, tile, at=(0, 0, 0), wood=False):
    if wood:
        q.lathe([(s * .55, 0), (s * .50, s * .3), (s * .95, s * .7), (s * 1.05, s * 1.1), (s * .85, s * 1.55), (s * .35, s * 1.75), (.001, s * 1.78)], 12, v3(*at) + UP * y, 'warm', 0)
    else:
        q.lathe([(s * 1.1, -.001), (s * .9, s * .12), (s * .42, s * .25), (s * .38, s * .60), (s * .80, s * .85), (s * .98, s * 1.2), (s * .85, s * 1.55), (s * .45, s * 1.75), (.001, s * 1.8)], 12, v3(*at) + UP * y, tile, 0)


def cover(q, r, tile, high, y=0., n=22, seed=0, seat=.006, kn=None, wood=False):
    """a lid that sits: its edge lies on the rim, a collar goes down inside"""
    p = [(r - .012, y - .012), (r - .012, y - .001), (r + seat - .001, y - .001), (r + seat, y + .002), (r + seat - .002, y + .0045), (r * .90, y + .008), (r * .84, y + .010 + high * .10), (r * .62, y + high * .55), (r * .36, y + high * .86), (r * .16, y + high), (.001, y + high * 1.01)]
    q.lathe(p, n, (0, 0, 0), tile, 0, 0., shape=beaten(seed + 5, .003))
    knob(q, y + high * .99, kn or r * .13 + .004, tile, wood=wood)


# ------------------------------------------------------------ vessels
def pot(b, at, r=.15, h=.20, seed=0, turn=0., metal='copper', lid=True, inner='tin', ears=True):
    """a straight stew pot, heavy, with a rolled rim and two riveted ears. lid: True sits, 'ajar' pushed aside, False none (one sees its tinned inside)"""
    q, g = _new(seed)
    T = METAL[metal]
    f = g.uniform(.0, 1.)
    p = [(r * .93, .003), (r * .985, h * .045), (r * (1.0 + .02 * f), h * .25), (r * (1.0 + .035 * f), h * .55), (r * (1. + .01 * f), h * .85), (r, h)]
    k = .0045 + r * .012
    R = vessel(q, p, .004, k, 24 if r > .10 else 20, T, METAL[inner] if metal == 'copper' else 'iron', seed)
    if ears:
        for a in (0, math.pi):
            loop_ear(q, R, h * .76, a, r * .62, .024 + r * .13, .0052 + r * .013, 'iron' if (seed % 3 == 0 or metal == 'iron') else 'copper', .008)
    if lid:
        c = Bag(seed + 3)
        cover(c, r + k * .6, T, r * g.uniform(.16, .30), 0, 24 if r > .10 else 20, seed)
        c = [c, None]
        m = np.eye(4)
        m[1, 3] = h + .0005
        if lid == 'ajar':
            m = frame((r * .30, h + .013, r * .05), unit(v3(1, .10, 0)), unit(v3(-.10, 1, 0)), Z)
        q.take(c[0], m)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .5, T)
    soot(q, h * .30)
    b.take(q, place(at, turn))


def stewpan(b, at, r=.10, h=.09, seed=0, turn=0., metal='copper', lid=False):
    """a small deep pan with a long iron grip that points along +x"""
    q, g = _new(seed)
    T = METAL[metal]
    p = [(r * .90, .003), (r * .97, h * .08), (r, h * .4), (r * 1.01, h * .8), (r * 1.02, h)]
    R = vessel(q, p, .0035, .003 + r * .014, 22, T, METAL['tin'] if metal == 'copper' else 'iron', seed)
    _grip(q, R, h * .70, r * 1.75, r * .10 + .003, 'iron', .10)
    if lid:
        c = Bag(seed + 3)
        cover(c, r * 1.03, T, r * .22, 0, 22, seed)
        q.take(c, frame((0, h, 0), X, Y, Z))
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .5, T)
    soot(q, h * .5)
    b.take(q, place(at, turn))


def _grip(q, R, y, long, w, tile, rise=.12, tip=True):
    """a forged grip along +x: a leaf with three rivets on the wall, a flat neck, wider towards the hand, an eye at its end. Returns the eye"""
    r = R(y)
    plate(q, R, y, 0., w * 1.9, w * 1.35, tile, 0, .004)
    for u, v in ((-.95, .1), (.95, .1), (0, -.75)):
        a = u * w * 1.05 / r
        o = v3(math.cos(a), 0, -math.sin(a))
        yy = y + v * w
        rivet(q, o * (R(yy) + .003) + UP * yy, o, .0045 + w * .10)
    t = np.array([0, .06, .16, .40, .72, .93, 1.])
    x = r + t * long
    yy = y + rise * long * t ** .8
    p = q.bend(np.stack([x, yy, 0 * x], 1), 3)
    tt = np.linspace(0, 1, len(p))
    loft(q, p, np.interp(tt, t, np.array([1.3, .80, .56, .62, .92, .86, .5]) * w), np.interp(tt, t, np.array([.70, .45, .34, .30, .30, .28, .24]) * w), tile, Z, 10, 3.)
    e = p[-1] + unit(p[-1] - p[-2]) * w * .72
    f = unit(np.cross(Z, p[-1] - p[-2]))
    if tip:
        eye(q, e, w * .74, w * .27, tile, f)
    return e


def pan(b, how, r=.15, seed=0, metal='copper', deep=.27, long=1.45, front='inside'):
    """a frying pan. lie: it stands on its bottom, grip along `turn`. hang: by its eye; front='bottom' shows its black underside"""
    q, g = _new(seed)
    T = METAL[metal]
    h = r * deep
    p = [(r * .76, .002), (r * .82, h * .10), (r * .90, h * .45), (r * .97, h * .85), (r, h)]
    R = vessel(q, p, .003, .0025 + r * .010, 26 if r > .12 else 22, T, METAL['tin'] if metal == 'copper' and seed % 4 else ('iron' if metal != 'copper' else 'copper'), seed, .004)
    e = _grip(q, R, h * .55, r * long, r * .075 + .006, 'iron', .13)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .55, T)
    if metal == 'copper':
        soot(q, h * .40, .8)
    if how[0] == 'hang':
        _, at, n, spin = how
        s = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + s * math.sin(spin))
        f = n if front == 'inside' else -n
        clear = .004 if front == 'inside' else h + .008
        back = e[1] if front == 'inside' else 0.
        m = frame(at + n * clear, up, f, np.cross(up, f), (e[0], 0 if front == 'inside' else 0, 0))
        nailhead(b, at, n, back * .0 + (clear + (e[1] if front == 'inside' else -e[1])) + .012)
        b.take(q, m)
    else:
        b.take(q, place(how[1], how[2]))


def nailhead(b, at, n, out=.03, r=.0045):
    """an iron nail in the wall that stands out so far, its head beaten flat. A bag that is `bare` gets none: what is in it hangs from something else"""
    if getattr(b, 'bare', False):
        return
    n = unit(n)
    at = np.asarray(at, float)
    b.lathe([(r * .8, -.01), (r * .75, out), (r * 1.9, out + .0005), (r * 1.7, out + .004), (.001, out + .006)], 6, at, 'iron', .08, axis=n)


def hook(b, at, n, size=.05):
    """a wrought hook in the wall: goes out, down and up again"""
    n = unit(n)
    at = np.asarray(at, float)
    p = b.bend([at - n * .01, at + n * size * .35, at + n * size * .62 - UP * size * .25, at + n * size * .85 - UP * size * .30, at + n * size * 1.05 - UP * size * .05, at + n * size * 1.04 + UP * size * .18], 3)
    b.tube(p, np.linspace(size * .11, size * .05, len(p)), 7, 'iron')
    b.lathe([(size * .30, 0), (size * .27, size * .05), (.001, size * .07)], 9, at, 'iron', .06, axis=n)
    return at + n * size * .78 - UP * size * .20


def lid(b, how, r=.15, seed=0, metal='copper'):
    """a lid by itself. hang: by a ring in its knob, its top looks into the room. lie: at is the middle of what it lies on. lean: at an angle against something, foot its lower edge, head its upper"""
    q, g = _new(seed)
    T = METAL[metal]
    h = r * g.uniform(.16, .30)
    cover(q, r, T, h, .012, 24, seed)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .5, T)
    if how[0] == 'hang':
        _, at, n, spin = how
        t = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + t * math.sin(spin))
        q.tube([(r * .80, .012 + h * .30, 0), (r * .95, .017, 0), (r + .010, .015, 0)], [.0045, .0035, .003], 7, T, flat=.6)
        rivet(q, (r * .82, .014 + h * .30, 0), (.35, 1, 0), .005)
        eye(q, (r + .018, .015, 0), .010, .0030, T, UP)
        b.take(q, frame(at + n * .004, up, n, np.cross(up, n), (r + .020, 0, 0)))
        nailhead(b, at, n, .030)
    elif how[0] == 'lie':
        b.take(q, place(how[1], how[2]))
    else:
        _, foot, head, n = how
        up = unit(head - foot)
        n = unit(n - up * (n @ up))
        b.take(q, frame(foot + up * (r + .006), up, n, np.cross(up, n)))


def cauldron(b, at, r=.20, seed=0, turn=0., metal='iron', legs=True, hangs=None, fall=1.1):
    """round-bellied, on three feet, with a bail. hangs: a place high up; then it hangs from there on its bow, and `at` is only used for x and z of nothing. Returns where its inside begins (height above at)"""
    q, g = _new(seed)
    T = METAL[metal]
    y = r * .30 if legs else 0.
    p = np.array([(.30, .0), (.60, .055), (.84, .20), (.97, .45), (1.0, .72), (.93, 1.0), (.83, 1.17), (.80, 1.25), (.86, 1.33), (.92, 1.37)]) * r
    R0 = vessel(q, p, .008, .004 + r * .018, 26, T, 'iron' if metal == 'iron' else METAL['tin'], seed, .005, bottom=r * .05)
    q2, _ = _new(seed + 1)
    q2.take(q, frame((0, y, 0), X, Y, Z))
    q = q2
    R = lambda v: R0(v - y)
    if metal == 'iron':                                        # where the two halves of the mould met
        for z in (.62, 1.06):
            q.lathe([(R(y + r * z) - .002, y + r * z - .005), (R(y + r * z) + .003, y + r * z), (R(y + r * z) - .002, y + r * z + .005)], 26, (0, 0, 0), T, 0, 0.)
    if legs:
        for k in range(3):
            a = .5 + TAU * k / 3
            o, _ = _round(a)
            pts = q.bend([o * r * .60 + UP * (y + r * .16), o * r * .74 + UP * (y - r * .02), o * r * .80 + UP * r * .16, o * r * .86 + UP * r * .03], 4)
            loft(q, np.concatenate([pts, [o * r * .87]]), np.concatenate([np.linspace(r * .15, r * .055, len(pts) - 2), [r * .06, r * .085, r * .09]]), np.concatenate([np.linspace(r * .13, r * .05, len(pts) - 2), [r * .055, r * .075, r * .08]]), T, UP, 9, 2.4)
    rr = .010 + r * .05
    a, c = lug(q, R, y + r * 1.12, 0., rr, 'iron'), lug(q, R, y + r * 1.12, math.pi, rr, 'iron')
    top = bail(q, a, c, r * 1.05, .004 + r * .016, 'iron', None, 0. if hangs is not None else fall)
    aged(q, seed, 'rust' if metal == 'iron' else 'dark', .5, T)
    soot(q, y + r * .6, .75)
    b.take(q, place(at if hangs is None else np.asarray(hangs, float) - UP * top[1], turn))
    return y + r * 1.35


def kettle(b, at, r=.13, seed=0, turn=0., metal='copper', fall=None, hangs=None):
    """broad and low, a spout along +x, its bow with a wooden sleeve. fall: how far the bow has dropped (None: some stand, some have fallen)"""
    q, g = _new(seed)
    T = METAL[metal]
    squat = g.uniform(.88, 1.12)
    p = np.array([(.80, .012), (.93, .05), (1.02, .22), (1.03, .42), (.96, .66), (.80, .88), (.60, 1.02), (.48, 1.08), (.45, 1.12)]) * [r, r * squat]
    R = vessel(q, p, .003, .002 + r * .012, 26, T, 'coal', seed, .006)
    h = p[-1][1]
    cover(q, r * .45, T, r * .13, h + .001, 20, seed, .006, r * .10 + .003, wood=seed % 2 == 0)
    q.lathe([(p[0][0] + .001, .004), (p[0][0] + .004, .006), (p[0][0] + .004, .014), (p[1][0], .020)], 26, (0, 0, 0), T, 0, 0.)
    y0 = r * .34 * squat
    pipe(q, [(R(y0) - r * .16, y0, 0), (R(y0) + r * .12, y0 + r * .06, 0), (R(y0) + r * .34, y0 + r * .30, 0), (R(y0) + r * .44, y0 + r * .62, 0), (R(y0) + r * .66, y0 + r * .84, 0)], np.array([.30, .235, .165, .125, .105]) * r, T)
    q.lathe([(r * .27, 0), (r * .285, r * .03), (r * .26, r * .07)], 14, (R(y0) - r * .02, y0 + r * .005, 0), T, 0, axis=(1, .25, 0))
    a, c = lug(q, R, r * .88 * squat, math.pi / 2, .006 + r * .035, T), lug(q, R, r * .88 * squat, -math.pi / 2, .006 + r * .035, T)
    fall = (0. if seed % 3 else 1.25) if fall is None and hangs is None else (0. if hangs is not None else fall)
    top = bail(q, a, c, r * .98, .0035 + r * .015, 'iron', 'warm' if seed % 2 == 0 else 'dark', -fall)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .5, T)
    soot(q, r * .40)
    b.take(q, place(at if hangs is None else np.asarray(hangs, float) - UP * top[1], turn))


def dallah(b, at, r=.07, seed=0, turn=0., metal='copper'):
    """a coffee pot with a waist, a beak along +x and a tall pointed lid"""
    q, g = _new(seed)
    T = METAL[metal]
    p = np.array([(.96, .02), (1.02, .10), (1.05, .35), (.98, .70), (.78, 1.08), (.56, 1.42), (.47, 1.68), (.52, 1.92), (.64, 2.14), (.70, 2.22)]) * r
    R = vessel(q, p, .0025, .0022, 24, T, 'coal', seed, .004)
    for y in (.72, 1.60):
        q.lathe([(R(r * y) - .001, r * (y - .07)), (R(r * y) + .0035, r * (y - .04)), (R(r * y) + .0035, r * (y + .04)), (R(r * y) - .001, r * (y + .07))], 24, (0, 0, 0), T, 0, 0.)
    h = r * 2.22
    c = [(.66, .0), (.76, .02), (.75, .06), (.60, .14), (.50, .34), (.30, .62), (.13, .80), (.11, .88), (.19, .95), (.20, 1.03), (.09, 1.12), (.07, 1.22), (.001, 1.36)]
    q.lathe([(x * r, h + .002 + y * r) for x, y in c], 20, (0, 0, 0), T, 0, 0.)
    # the beak: open above, like a gutter that narrows
    s = np.linspace(0, 1, 8)
    P, w = [], np.interp(s, [0, .3, .7, 1], [.34, .27, .16, .05]) * r
    mid = q.bend(np.array([(.40, 1.70, 0), (.80, 2.02, 0), (1.32, 2.34, 0), (1.80, 2.30, 0)]) * r, 3)
    mid = np.stack([np.interp(s, np.linspace(0, 1, len(mid)), mid[:, k]) for k in range(3)], 1)
    a = np.linspace(math.pi * 1.02, TAU * .99, 9)
    for k in range(8):
        d = unit(mid[min(k + 1, 7)] - mid[max(k - 1, 0)])
        n = np.cross(Z, d)
        P.append(mid[k] + np.outer(np.cos(a), Z) * w[k] + np.outer(np.sin(a), n) * w[k] * 1.25)
    P = np.array(P)
    U = np.stack(np.meshgrid(a * r * .3, s * r * 1.6), -1)
    q.grid(P, U, T, q.group()), q.grid(P + [0, .0008, 0], U, 'coal', q.group(), flip=True)
    grown(q, [(-R(r * 2.0) + .002, r * 2.0, 0), (-r * 1.02, r * 2.08, 0), (-r * 1.52, r * 1.86, 0), (-r * 1.56, r * 1.30, 0), (-r * 1.32, r * .82, 0), (-R(r * .62) + .002, r * .60, 0)], [r * .075, r * .085, r * .12, r * .12, r * .085, r * .075], T, 9, 1.7)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .45, T)
    soot(q, r * .35, .7)
    b.take(q, place(at, turn))


def ewer(b, at, r=.10, seed=0, turn=0., metal='copper'):
    """a tall can for water or milk: lip along +x, one large grip"""
    q, g = _new(seed)
    T = METAL[metal]
    p = np.array([(.86, .02), (.98, .08), (1.03, .40), (.97, .95), (.78, 1.42), (.60, 1.72), (.60, 1.90), (.72, 2.12)]) * r
    R = vessel(q, p, .003, .003, 24, T, METAL['tin'], seed)
    grown(q, [(-R(r * 1.95) + .002, r * 1.95, 0), (-r * 1.15, r * 2.06, 0), (-r * 1.50, r * 1.70, 0), (-r * 1.45, r * 1.15, 0), (-R(r * .75) + .003, r * .75, 0)], [r * .06, r * .08, r * .10, r * .08, r * .06], T, 9, 1.8)
    for y in (.75, 1.95):
        plate(q, R, r * y, math.pi, r * .15, r * .13, T, 2)
    for y in (.16, 1.62):
        q.lathe([(R(r * y) - .001, r * y - .007), (R(r * y) + .004, r * y - .004), (R(r * y) + .004, r * y + .004), (R(r * y) - .001, r * y + .007)], 24, (0, 0, 0), T, 0, 0.)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .45, T)
    b.take(q, place(at, turn))


def basin(b, how, r=.20, seed=0, metal='copper', holes=False):
    """a wide bowl for whipping, washing or, with holes, for draining. hang: by one of its two rings, its inside looks into the room"""
    q, g = _new(seed)
    T = METAL[metal]
    h = r * .52
    p = np.array([(.34, .01), (.52, .05), (.74, .16), (.90, .31), (.975, .44), (1.0, .52)]) * r
    R = vessel(q, p, .003, .003 + r * .010, 28, T, METAL['tin'] if metal == 'copper' and not holes else T, seed)
    if holes:
        for ring_, many in ((.40, 8), (.60, 12), (.78, 16)):
            for k in range(many):
                a = TAU * (k + .5 * (many // 4 % 2)) / many
                o, _ = _round(a)
                y = float(np.interp(ring_ * r, p[:, 0], p[:, 1]))
                n = unit(o * 1.0 - UP * (1.6 - ring_ * 1.5))
                for s, d in ((1, .0012), (-1, .0050)):
                    q.lathe([(.0042, 0), (.001, .0003)], 6, o * ring_ * r + UP * y + n * d * s, 'coal', 0, axis=n * s)
    for a in (0, math.pi):
        o, s = _round(a)
        plate(q, R, h * .84, a, .017, .012, T, 2)
        c = o * (R(h * .84) + .010) + UP * h * .80
        eye(q, c - UP * .022, .024, .0035, 'iron', unit(o + UP * .3))
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .5, T)
    if how[0] == 'hang':
        _, at, n, spin = how
        s = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + s * math.sin(spin))
        b.take(q, frame(at + n * .004, up, n, np.cross(up, n), (r * 1.10, 0, 0)))
        nailhead(b, at, n, h * .75)
    else:
        b.take(q, place(how[1], how[2]))


def sieve(b, how, r=.17, seed=0, deep=.075):
    """a hoop of bent wood, its ends sewn over each other, a second thinner one that holds the woven bottom. hang: its open side looks into the room"""
    q, g = _new(seed)
    t = .006
    q.lathe([(r - t, .004), (r, 0), (r + .001, deep), (r - t * .5, deep + .001), (r - t, deep), (r - t, .010)], 30, (0, 0, 0), 'warm', 0, 0.)
    q.lathe([(r + .001, -.002), (r + t, -.001), (r + t, .022), (r + .001, .023)], 30, (0, 0, 0), 'wood', 0, 1.)
    for y, up in ((.006, True), (.004, False)):
        q.lathe([(.001, y), (r - .003, y)] if not up else [(r - .003, y), (.001, y)], 30, (0, 0, 0), 'linen', 0, 0.)
    a = g.uniform(0, TAU)
    for k in range(5):                                          # the seam
        o, s = _round(a + .018 / r * (k % 2))
        q.tube([o * (r + .0015) + UP * (deep * (.36 + .13 * k)), o * (r + .0035) + UP * deep * (.40 + .13 * k) + s * .006, o * (r + .0015) + UP * deep * (.44 + .13 * k) + s * .010], .0022, 5, 'leather')
    if how[0] == 'hang':
        _, at, n, spin = how
        s = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + s * math.sin(spin))
        b.take(q, frame(at + n * .004, up, n, np.cross(up, n), (r - t - .001, 0, 0)))
        nailhead(b, at, n, deep * .7)
    else:
        b.take(q, place(how[1], how[2]))


def mould(b, how, r=.09, seed=0, metal='copper'):
    """a copper mould for cakes: a crown of flutes, turned upside down it shows them. hang: its crown looks into the room"""
    q, g = _new(seed)
    T = METAL[metal]
    many = (8, 10, 12, 9)[seed % 4]
    tall = g.uniform(.65, 1.0)
    turn = .10 if seed % 2 else .0
    f = lambda A, H: 1 + .10 * np.cos(many * (A + turn * H / r * 6)) * step(.04 * r, .3 * r, H) * step(1.02, .72, H / (r * tall))
    p = np.array([(1.08, .0), (1.10, .02), (1.02, .04), (1.0, .12), (.96, .55), (.86, .80), (.66, .97), (.46, 1.0), (.30, .92), (.22, .70), (.001, .66)]) * [r, r * tall]
    q.lathe(p, many * 4, (0, 0, 0), T, 0, 0., shape=f)
    q.lathe([(1.08 * r, .0), (.97 * r, .010), (.9 * r, r * tall * .5), (.001, r * tall * .6)], many * 2, (0, 0, 0), METAL['tin'], 0, 0., inside=True)
    eye(q, (r * 1.18, .006, 0), .011, .0028, T, UP)
    aged(q, seed, 'dark', .5, T)
    if how[0] == 'hang':
        _, at, n, spin = how
        s = unit(np.cross(UP, n))
        up = unit(UP * math.cos(spin) + s * math.sin(spin))
        b.take(q, frame(at + n * .004, up, n, np.cross(up, n), (r * 1.18, 0, 0)))
        nailhead(b, at, n, .016)
    else:
        b.take(q, place(how[1], how[2]))


# ------------------------------------------------------------ tools with a stem
def _stem(q, long, w, tile='iron', twist=False, end='hook'):
    """a forged stem from the eye down: round at the top, flat in the hand, square below"""
    t = np.linspace(0, 1, 9)
    p = np.stack([0 * t, -.016 - t * long, .004 * np.sin(t * math.pi)], 1)
    loft(q, p, np.array([.8, 1.0, 1.35, 1.45, 1.2, .85, .75, .75, .95]) * w, np.array([.75, .7, .55, .5, .55, .65, .7, .7, .7]) * w, tile, X, 9, np.array([2, 2.4, 3, 3, 3, 3.4, 4, 4, 3]))
    eye(q, (0, -.006, 0), .0105, w * .62, tile)
    return p[-1]


def ladle(b, how, r=.05, long=.36, seed=0, metal='copper'):
    """deep bowl on a flat stem with an eye"""
    q, g = _new(seed)
    T = METAL[metal]
    e = _stem(q, long, .0052 + r * .02)
    neck = q.bend([e, e + v3(0, -.018, .000), e + v3(0, -.030, .006), e + v3(0, -.034 - r * .25, .012)], 3)
    loft(q, neck, np.linspace(.0055, .0125, len(neck)), np.linspace(.0045, .0020, len(neck)), 'iron', X, 9, 2.6)
    ax = unit(v3(0, .34, 1))                                   # its mouth looks forward and a little up
    c = e + v3(0, -.030 - r * .92, .004)
    p = np.array([(.30, .02), (.58, .13), (.80, .30), (.94, .52), (1.0, .78)]) * r
    s = Bag(seed + 9)
    vessel(s, p, .0025, .0016, 20, T, METAL['tin'] if metal == 'copper' and seed % 2 else T, seed, .004)
    y = ax
    x = unit(np.cross(y, Z)) if abs(y @ Z) < .99 else X
    x = X
    q.take(s, frame(c, x, y, np.cross(x, y), (0, r * .30, 0)))
    for u in (-1, 1):
        rivet(q, neck[-2] + v3(u * .0045, 0, .002), Z, .0028)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .4, T)
    _put(b, q, how)


def skimmer(b, how, r=.06, long=.38, seed=0, metal='copper'):
    """a shallow round blade full of holes, for lifting things out of the fat"""
    q, g = _new(seed)
    T = METAL[metal]
    e = _stem(q, long, .0065)
    c = e + v3(0, -.020 - r * .92, .004)
    neck = q.bend([e, e + v3(0, -.014, .002), c + v3(0, r * .80, .003), c + v3(0, r * .55, .005)], 3)
    loft(q, neck, np.linspace(.006, .013, len(neck)), np.linspace(.0045, .0018, len(neck)), 'iron', X, 9, 2.6)
    ax = Z
    q.lathe([(.001, -.0015), (r * .5, -.0005), (r * .9, .005), (r, .009), (r * 1.01, .0105), (r * .985, .0115), (r * .88, .0072), (r * .5, .0017), (.001, .0007)], 22, c, T, 0, 0., axis=ax)
    for ring_, many in ((.0, 1), (.30, 6), (.56, 11), (.78, 16)):
        for k in range(many):
            a = TAU * k / many + ring_ * 5
            if ring_ > .4 and math.sin(a) > .80:
                continue
            z = float(np.interp(ring_, [0, .5, .88, 1], [.0007, .0017, .0072, .0115]))
            o = c + v3(math.cos(a) * ring_ * r, math.sin(a) * ring_ * r, z)
            q.lathe([(.0032, .0010), (.001, .0011)], 6, o, 'coal', 0, axis=ax)
            q.lathe([(.0032, .0010), (.001, .0011)], 6, o - ax * .0022, 'coal', 0, axis=-ax)
    for u in (-1, 1):
        rivet(q, neck[-2] + v3(u * .0050, 0, .002), Z, .0028)
    aged(q, seed, 'dark' if metal == 'copper' else 'rust', .4, T)
    _put(b, q, how)


def turner(b, how, r=.05, long=.34, seed=0, metal='iron'):
    """a flat blade for turning flat bread and fish, thin at its end"""
    q, g = _new(seed)
    T = METAL[metal]
    e = _stem(q, long, .0065)
    neck = q.bend([e, e + v3(0, -.02, .002), e + v3(0, -.045, .010), e + v3(0, -.065, .012)], 3)
    loft(q, neck, np.linspace(.006, .012, len(neck)), np.linspace(.005, .0022, len(neck)), 'iron', X, 9, 2.6)
    L = r * 2.3
    ys = np.array([0, .10, .5, .93, 1.]) * L
    w = np.array([.42, .66, .82, .96, .90]) * r
    t = np.array([.0020, .0020, .0016, .0010, .0005])
    o = e + v3(0, -.052, .010)
    p = np.stack([0 * ys, o[1] - ys, o[2] + 0 * ys], 1)
    loft(q, p, w, t, T, X, 14, 7.)
    aged(q, seed, 'rust', .45, T)
    _put(b, q, how)


def fork(b, how, r=.03, long=.42, seed=0, prongs=2):
    """for meat: two long prongs"""
    q, g = _new(seed)
    e = _stem(q, long, .0068)
    q.lathe([(.001, -.010), (.0085, -.006), (.0105, 0), (.0085, .006), (.001, .010)], 10, e - UP * .004, 'iron', 0)
    for s in (-1, 1):
        p = q.bend([e - UP * .006, e + v3(s * r * .28, -.014, .001), e + v3(s * r * .46, -.036, .003), e + v3(s * r * .46, -.075, .006), e + v3(s * r * .42, -.125, .004)], 4)
        q.tube(p, np.interp(np.linspace(0, 1, len(p)), [0, .3, .8, 1], [.0048, .0042, .0032, .0008]), 8, 'iron')
    aged(q, seed, 'rust', .4)
    _put(b, q, how)


def skewer(b, how, long=.55, seed=0):
    """flat, pointed, its end a twisted ring"""
    q, g = _new(seed)
    t = np.array([0, .04, .5, .94, 1.])
    p = np.stack([0 * t, -.018 - t * long, 0 * t], 1)
    loft(q, p, [.0025, .0045, .0045, .0038, .0006], [.0020, .0014, .0014, .0012, .0005], 'iron', X, 8, 3.)
    a = np.linspace(-1.2, TAU - .6, 13)
    q.tube(np.stack([np.cos(a - math.pi / 2) * .012, np.sin(a - math.pi / 2) * .012 - .005, a * .0004], 1), .0021, 6, 'iron')
    aged(q, seed, 'rust', .4)
    _put(b, q, how)


# ------------------------------------------------------------ blades
def blade(q, y, spine, edge, thick, tile='iron', ground=.28, z=0.):
    """a blade down along -y. y: how far down, spine and edge: x of its back and of its edge there. Thick at the back, nothing at the edge, which is ground bright"""
    y, spine, edge = (np.asarray(v, float) for v in (y, spine, edge))
    thick = np.broadcast_to(np.asarray(thick, float), y.shape)
    line = edge + (spine - edge) * ground
    f = lambda x, d: np.stack([x, -y, z + d], 1)
    t2 = thick * .5
    g1, g2, g3, g4 = q.group(), q.group(), q.group(), q.group()
    off = q.r.random(2) * 2
    def side(xa, da, xb, db, tl, g, flip):
        P = np.stack([f(xa, da), f(xb, db)], 0).transpose(1, 0, 2)
        U = np.stack([np.stack([xa, y], 1), np.stack([xb, y], 1)], 1) + off
        q.grid(P, U, tl, g, flip=flip)
    side(spine, t2, line, t2 * .62, tile, g1, True), side(spine, -t2, line, -t2 * .62, tile, g2, False)
    side(line, t2 * .62, edge, 0 * t2 + .0002, BRIGHT, g3, True), side(line, -t2 * .62, edge, 0 * t2 - .0002, BRIGHT, g4, False)
    side(spine, t2, spine, -t2, tile, 0, False)
    for k, fl in ((0, True), (-1, False)):                     # its two ends
        P = np.array([f(spine, t2)[k], f(line, t2 * .62)[k], f(edge, 0 * t2)[k], f(line, -t2 * .62)[k], f(spine, -t2)[k]])
        i = np.array([(0, j, j + 1) for j in range(1, 4)])
        q.tris(P[i if fl else i[:, ::-1]], P[i][..., :2], tile)


def haft(q, y0, long, wide, thick, seed, tile='warm', side=X, swell=1.15, pins=3, ferrule=True, end='round'):
    """a wooden grip from y0 up along +y, oval, shaped for a palm, with pins through it"""
    t = np.array([0, .03, .12, .32, .55, .78, .92, .985, 1.])
    w = np.array([.72, .86, .88, 1.02, .96, 1.0, swell, swell * .92, swell * .62]) * wide
    h = np.array([.78, .90, .92, 1.04, 1.0, .98, 1.06, .95, .6]) * thick
    p = np.stack([np.sin(t * 2.6) * wide * .10, y0 + t * long, 0 * t], 1)
    loft(q, p, w, h, tile, side, 12, 2.5)
    for k in range(pins):
        y = y0 + long * (.20 + .26 * k)
        hh = float(np.interp((y - y0) / long, t, h))
        for s in (-1, 1):
            q.lathe([(.0034, -.001), (.0032, .0006), (.001, .0010)], 8, (math.sin((y - y0) / long * 2.6) * wide * .10, y, s * hh), 'copper', 0, axis=(0, 0, s))
    if ferrule:
        loft(q, [(0, y0 - .003, 0), (0, y0 - .001, 0), (0, y0 + .012, 0), (0, y0 + .014, 0)], np.array([.84, .94, .96, .86]) * wide, np.array([.88, 1.02, 1.04, .9]) * thick, 'copper' if seed % 2 else 'iron', side, 12, 2.5)


KNIVES = dict(
    kitchen=(.215, .115, [(0, .000, .036), (.25, .000, .037), (.55, .001, .034), (.80, .004, .026), (.94, .009, .018), (1., .0125, .0135)], .0036),
    slicer=(.26, .115, [(0, .002, .026), (.4, .002, .026), (.8, .003, .024), (.95, .006, .018), (1., .011, .012)], .0030),
    boning=(.145, .108, [(0, .003, .023), (.2, .005, .019), (.6, .007, .018), (.9, .009, .014), (1., .0110, .0115)], .0034),
    paring=(.085, .092, [(0, .003, .020), (.5, .004, .019), (.85, .008, .014), (1., .0105, .0110)], .0026),
    bread=(.27, .12, [(0, .000, .030), (.5, .000, .030), (.92, .001, .029), (.98, .004, .026), (1., .010, .020)], .0028),
    cleaver=(.185, .115, [(0, -.004, .076), (.03, -.006, .084), (.5, -.007, .088), (.97, -.008, .090), (1., -.005, .086)], .0062),
)


def knife(b, how, kind='kitchen', seed=0, size=1.):
    """kind: kitchen, slicer, boning, paring, bread, cleaver. It hangs by the hole or the loop at the end of its grip"""
    q, g = _new(seed)
    long, grip, line, t = KNIVES[kind]
    wood = ('warm', 'dark', 'wood')[seed % 3]
    y = np.array([l[0] for l in line]) * long
    k = np.array([1 - .55 * (l[0] > .9) for l in line])
    ys = np.sort(np.unique(np.concatenate([y, np.linspace(0, long, 8)])))
    it = lambda c: np.interp(ys, y, [l[c] for l in line])
    top = -.020 - grip
    m = Bag(seed + 1)
    blade(m, ys + .012, it(1) - .013, it(2) - .013, np.interp(ys, y, k) * t, 'iron', .30 if kind != 'cleaver' else .20)
    loft(m, [(-.001, -.013, 0), (0, -.010, 0), (0, .002, 0), (0, .006, 0)], np.array([.0095, .0125, .0125, .0115]), np.array([.0030, .0060, .0070, .0072]), 'iron', X, 12, 3.2)
    haft(m, .004, grip, .0135 if kind != 'paring' else .0110, .0088, seed, wood, pins=3 if kind != 'paring' else 2, ferrule=False)
    q.take(m, frame((0, -.012 - grip, 0), X, Y, Z))
    if seed % 2:
        eye(q, (0, .000, 0), .008, .0018, 'iron')
        q.tube([(0, -.018, 0), (0, -.007, 0)], [.003, .0022], 6, 'iron')
    else:                                                      # a loop of leather through its end
        q.tube(q.bend([(.002, -.016, .005), (.007, -.006, .004), (.005, .005, 0), (-.004, .006, 0), (-.007, -.006, -.003), (-.002, -.016, -.005)], 3), .0018, 5, 'leather')
    aged(q, seed, 'rust', .35, 'iron')
    if size != 1.:
        for i in range(len(q.p)):
            q.p[i] = q.p[i] * size
    _put(b, q, how)


# ------------------------------------------------------------ the smith's and the carpenter's
def _shaft(q, y0, y1, w, t, tile='warm', knob_=True):
    """the long wooden stem of a hammer: slim behind the head, thick in the hand. From y0 (the head) to y1 (its end)"""
    u = np.linspace(0, 1, 9)
    p = np.stack([.002 * np.sin(u * 5), y0 + (y1 - y0) * u, 0 * u], 1)
    loft(q, p, np.array([.95, .80, .72, .78, .92, 1.0, 1.02, 1.12, .75]) * w, np.array([.95, .85, .80, .85, .95, 1.0, 1.0, 1.08, .7]) * t, tile, X, 12, 2.4)


def hammer(b, how, kind='smith', long=.36, head=.05, seed=0):
    """kind: smith (square face, a wedge behind), round (two round faces, for beating copper), ball, sledge, mallet (all wood), claw. It hangs head up, or lies"""
    q, g = _new(seed)
    s = head
    wood = ('warm', 'wood', 'dark')[seed % 3]
    T = 'iron'
    # own frame here: head at zero, stem goes down -y, face towards +x
    if kind == 'mallet':
        x = np.array([-1.25, -1.20, -.9, 0, .9, 1.20, 1.25]) * s
        loft(q, np.stack([x, 0 * x, 0 * x], 1), np.array([.86, .95, 1.0, 1.0, 1.0, .95, .86]) * s * .80, np.array([.86, .95, 1.0, 1.0, 1.0, .95, .86]) * s * .80, wood, Y, 16, 2.)
        for x in (-.85, .85):
            q.lathe([(s * .80, -.006), (s * .825, -.005), (s * .825, .005), (s * .80, .006)], 16, (x * s, 0, 0), T, 0, axis=X)
    else:
        w = s * .42
        if kind == 'round':
            x = np.array([-1.35, -1.31, -1.10, -.98, -.35, -.25, .25, .35, .98, 1.10, 1.31, 1.35])
            r = np.array([.80, .98, 1.0, .62, .60, .95, .95, .60, .62, 1.0, .98, .80])
            sq = np.array([2, 2, 2, 2, 2.6, 3.4, 3.4, 2.6, 2, 2, 2, 2])
            loft(q, np.stack([x * s, 0 * x, 0 * x], 1), r * w * 1.05, r * w * 1.05, T, Y, 16, sq)
        elif kind == 'ball':
            x = np.array([-1.25, -1.21, -1.08, -.90, -.72, -.55, -.32, .32, .55, .95, 1.05, 1.09])
            r = np.array([.12, .45, .72, .78, .66, .42, .90, .90, .62, .92, .95, .80])
            loft(q, np.stack([x * s, 0 * x, 0 * x], 1), r * w, r * w, T, Y, 14, np.where(np.abs(x) < .4, 3.2, 2.))
        elif kind == 'claw':
            x = np.array([-.35, .30, .52, .80, 1.0, 1.05])
            loft(q, np.stack([x * s, 0 * x, 0 * x], 1), np.array([.8, .85, .62, .85, .90, .78]) * w, np.array([.8, .85, .62, .85, .90, .78]) * w, T, Y, 12, 3.)
            for k in (-1, 1):
                p = q.bend(np.array([(-.30, .05, k * .12), (-.75, .02, k * .20), (-1.10, -.18, k * .26), (-1.35, -.48, k * .30)]) * s, 3)
                loft(q, p, np.linspace(w * .50, w * .12, len(p)), np.linspace(w * .36, w * .24, len(p)), T, Y, 9, 3.)
        else:
            big = 1.25 if kind == 'sledge' else 1.
            x = np.array([-1.30, -1.24, -.70, -.36, .36, .62, 1.12, 1.20])
            up = np.array([.12, .20, .66, 1.0, 1.0, .90, .96, .82]) if kind != 'sledge' else np.array([.80, .95, .98, 1.0, 1.0, .98, .95, .80])
            ac = np.array([.90, .96, .90, .94, .94, .90, .96, .82])
            loft(q, np.stack([x * s, 0 * x, 0 * x], 1), up * w * big, ac * w * big, T, Y, 14, np.array([5, 5, 4, 4, 4, 4, 4, 4.]))
        for z in (1, ):                                        # the end of the stem shows in the eye, with its wedge
            q.lathe([(w * .55, 0), (w * .50, .0025), (.001, .003)], 10, (0, w * (1.25 if kind == 'sledge' else .96), 0), 'end', 0, axis=Y, squash=(1., .7))
    _shaft(q, s * .10, -long, .0125 + s * .06, .0095 + s * .045, wood)
    aged(q, seed, 'rust', .35, 'iron')
    if kind == 'sledge' or kind == 'smith' or kind == 'round':
        q.soil(lambda p, f, t: (.9 * (np.abs(f[:, 0]) > .8) * (p[:, 0] > s * .9) * (t == _n('iron')), None), BRIGHT)      # the face is bright from work
    if how[0] == 'hang':                                       # lies with its head on two nails
        _, at, n, spin = how
        for k in (-1, 1):
            nailhead(b, np.asarray(at, float) + np.cross(UP, n) * k * s * .34 - UP * (s * .46 + .003), n, s * .9)
        q2 = Bag(1)
        q2.take(q, frame((0, 0, 0), X, Y, Z))
        _put(b, q2, how)
    elif how[0] == 'lie':
        q2 = Bag(1)
        q2.take(q, frame((0, -long, 0), -X, -Y, Z))             # its head is its business end
        _put(b, q2, how)
    else:
        q2 = Bag(1)
        q2.take(q, frame((0, -long, 0), -X, -Y, Z))
        _put(b, q2, how)


def tongs(b, how, long=.55, seed=0, jaw='flat', open_=.0):
    """a smith's: two bars that turn on one rivet. jaw: flat, round (for bars), small ones are pliers. Hangs with its jaws down over a nail between its legs"""
    q, g = _new(seed)
    piv = v3(0, -long * .76, 0)
    w = .0055 + long * .006
    for s in (-1, 1):
        z = s * w * .55
        spread = .022 + open_ * .5
        p = q.bend([(s * spread * .72, .0, z * .4), (s * spread, -long * .22, z * .5), (s * spread * .85, -long * .48, z * .8), (s * w * .9, -long * .70, z), piv + v3(0, 0, z), (-s * w * 1.2, -long * .81, z * .8), (-s * (w * 1.9 + open_ * .4), -long * .87, z * .3), (-s * (w * .95 + open_ * .5), -long * .93, 0), (-s * (w * .72 + open_ * .5), -long, 0)], 3)
        t = np.linspace(0, 1, len(p))
        loft(q, p, np.interp(t, [0, .08, .45, .52, .62, .85, 1], [w * .62, w * .72, w * .95, w * 1.6, w * .9, w * .75, w * .62]), np.interp(t, [0, .08, .45, .52, .62, .85, 1], [w * .60, w * .68, w * .75, w * .52, w * .7, w * .95, w * .85]), 'iron', X, 10, 2.8)
    q.lathe([(w * 1.55, -w * 1.15), (w * 1.6, -w * .9), (w * 1.6, w * .9), (w * 1.5, w * 1.2), (w * .9, w * 1.35), (w * .75, w * 1.8), (.001, w * 1.95)], 14, piv, 'iron', 0, axis=Z)
    aged(q, seed, 'rust', .5)
    if how[0] == 'hang':
        nailhead(b, how[1] + UP * .001 - UP * .0, how[2], .028, .006)
        q2 = Bag(1)
        q2.take(q, frame((0, long * .10, 0), X, Y, Z))
        eye_ = .0
        # a small tie across the legs keeps it on its nail
        q2.ring([(-.021, .004, 0), (0, .006, .008), (.021, .004, 0), (0, .002, -.008)], .0024, 5, 'iron')
        _put(b, q2, how)
    else:
        _put(b, q, how)


def pliers(b, how, long=.22, seed=0):
    tongs(b, how, long, seed, open_=.006)


def file(b, how, long=.26, seed=0, kind='flat'):
    """kind: flat, half (round on one side), round, triangle. A turned wooden grip with a ferrule"""
    q, g = _new(seed)
    grip = .105
    q.lathe([(.001, 0), (.0085, -.002), (.0125, -.012), (.0135, -.026), (.0115, -.045), (.0105, -.062), (.0125, -.078), (.0110, -.090)][::-1], 14, (0, 0, 0), ('warm', 'dark', 'wood')[seed % 3], 0)
    q.lathe([(.0088, -.105), (.0095, -.104), (.0098, -.089), (.0088, -.088)], 14, (0, 0, 0), 'copper' if seed % 2 else 'iron', 0)
    y = np.array([-.100, -.125, -.140, -.140 - long * .55, -.140 - long * .92, -.140 - long])
    w, t, sq = dict(flat=(.0125, .0028, 6.), half=(.0115, .0034, 3.), round=(.0052, .0052, 2.), triangle=(.0068, .0060, 2.4))[kind]
    loft(q, np.stack([0 * y, y, 0 * y], 1), np.array([.35, .42, 1., 1., .82, .66]) * w, np.array([.8, .8, 1., 1., .85, .7]) * t, 'iron', X, 12, np.array([2, 2, sq, sq, sq, sq]))
    q.soil(lambda p, f, x: (.75 * (np.sin(p[:, 1] * 420 + p[:, 0] * 160) > .1) * (p[:, 1] < -.142) * (p[:, 1] > -.12 - long), None), BRIGHT)
    _put(b, q, how)


def chisel(b, how, long=.16, wide=.012, seed=0, wood=True):
    """wood: a carpenter's with a grip, else a smith's cold one with a beaten head"""
    q, g = _new(seed)
    if wood:
        q.lathe([(.0095, -.112), (.0110, -.105), (.0125, -.060), (.0140, -.028), (.0135, -.008), (.0110, -.001), (.001, 0)], 14, (0, 0, 0), ('dark', 'warm', 'wood')[seed % 3], 0)
        q.lathe([(.0138, -.014), (.0148, -.013), (.0148, -.005), (.0136, -.004)], 14, (0, 0, 0), 'iron', 0)
        q.lathe([(.0098, -.122), (.0105, -.120), (.0112, -.108), (.0104, -.106)], 14, (0, 0, 0), 'iron', 0)
        y0 = -.118
    else:
        q.lathe([(.0085, -.014), (.0105, -.006), (.0100, -.001), (.001, 0)], 10, (0, 0, 0), 'iron', .05)
        y0 = -.008
    y = np.array([y0, y0 - .018, y0 - .03, y0 - long * .8, y0 - long])
    loft(q, np.stack([0 * y, y, [0, 0, 0, 0, .0012]], 1), [.0055, .0055, wide if wood else .0075, wide if wood else .009, wide if wood else .0125], [.0050, .0045, .0026 if wood else .0075, .0024 if wood else .0050, .0004], 'iron', X, 12, [2, 3, 6, 6, 6])
    q.soil(lambda p, f, x: (1. * (p[:, 1] < y0 - long * .8), None), BRIGHT)
    _put(b, q, how)


def saw(b, how, long=.42, seed=0):
    """a carpenter's hand saw: a wide blade with teeth, a grip one reaches through"""
    q, g = _new(seed)
    n = int(long / .013)
    ys = np.linspace(0, long, 2 * n + 1)
    back = np.interp(ys, [0, long], [-.050, -.012])
    edge = np.full(len(ys), .052) + np.where(np.arange(len(ys)) % 2 == 0, .0, -.0065)
    P1 = np.stack([back, -.10 - ys, 0 * ys + .0009], 1), np.stack([edge * 0 + .040, -.10 - ys, 0 * ys + .0009], 1), np.stack([edge, -.10 - ys, 0 * ys + .0003], 1)
    for s in (1, -1):
        a = [p * [1, 1, s] for p in P1]
        U = np.stack([np.stack([p[:, 0], ys], 1) for p in P1], 1)
        q.grid(np.stack(a[:2], 1), U[:, :2] + .3, 'iron', q.group(), flip=s > 0)
        q.grid(np.stack(a[1:], 1), U[:, 1:] + .3, BRIGHT, q.group(), flip=s > 0)
    q.grid(np.stack([P1[0], P1[0] * [1, 1, -1]], 1), np.stack([np.stack([ys * 0, ys], 1), np.stack([ys * 0 + .002, ys], 1)], 1), 'iron')
    # the grip: a bow of wood, the blade sits in its slot
    o = q.bend([(-.050, -.125, 0), (-.052, -.085, 0), (-.046, -.045, 0), (-.022, -.020, 0), (.014, -.020, 0), (.040, -.048, 0), (.048, -.085, 0), (.050, -.118, 0)], 3)
    t = np.linspace(0, 1, len(o))
    loft(q, o, np.interp(t, [0, .1, .5, .9, 1], [.007, .0105, .0115, .0105, .007]), np.interp(t, [0, .1, .35, .5, .7, .9, 1], [.008, .017, .015, .013, .015, .017, .008]), 'warm', Z, 12, 2.6)
    loft(q, [(-.054, -.104, 0), (-.048, -.105, 0), (.045, -.108, 0), (.052, -.107, 0)], [.012, .0165, .0165, .012], [.007, .0100, .0100, .007], 'warm', Y, 12, 3.)
    for x in (-.030, .002, .034):
        for s in (-1, 1):
            rivet(q, (x, -.106, s * .0098), (0, 0, s), .0045)
    aged(q, seed, 'rust', .55, 'iron')
    _put(b, q, how)


def hatchet(b, how, long=.40, seed=0, size=1.):
    """a small axe: a wedge with a beard, ground bright, on a stem that bends to the hand"""
    q, g = _new(seed)
    x = np.array([-.030, -.027, .018, .045, .078, .092])
    up = np.array([.020, .022, .021, .027, .042, .050]) * size
    dn = np.array([.020, .022, .021, .030, .056, .066]) * size
    t = np.array([.012, .0135, .0135, .0080, .0030, .0003]) * size
    P = []
    for k in range(6):
        c = (up[k] - dn[k]) / 2
        P.append((x[k] * size, c, 0))
    loft(q, P, (up + dn) / 2, t, 'iron', Y, 14, [4, 4, 4, 5, 7, 7])
    q.soil(lambda p, f, tt: (step(.066 * size, .074 * size, p[:, 0] + .003 * np.sin(p[:, 1] * 200)), None), BRIGHT)
    u = np.linspace(0, 1, 10)
    p = np.stack([-.004 + .016 * np.sin(u * 4.4) * u, .024 * size - (long + .024) * u, 0 * u], 1)
    loft(q, p, np.array([.95, 1., .95, .92, .95, 1., 1.02, 1.08, 1.30, .95]) * .0155 * size, np.array([.95, 1., .95, .92, .95, 1., 1., 1.02, 1.12, .8]) * .0098 * size, ('warm', 'wood')[seed % 2], X, 12, 2.4)
    aged(q, seed, 'rust', .45, 'iron')
    if how[0] == 'hang':
        for k in (-1, 1):
            nailhead(b, how[1] + np.cross(UP, how[2]) * (k * .024 * size + .002) - UP * (.026 * size), how[2], .035)
        _put(b, q, how)
    else:
        q2 = Bag(1)
        q2.take(q, frame((0, -long, 0), -X, -Y, Z))
        _put(b, q2, how)


def shears(b, how, long=.30, seed=0):
    """sheep's and tailor's: two blades on one spring bow"""
    q, g = _new(seed)
    r = long * .085
    a = np.linspace(-.35, math.pi + .35, 11)
    bow = np.stack([np.cos(a) * r, -r - .004 + np.sin(a) * r, 0 * a], 1)
    p = np.concatenate([[(r * .55, -long * .46, .002), (r * .80, -long * .30, .001)], bow, [(-r * .80, -long * .30, -.001), (-r * .55, -long * .46, -.002)]])
    p = q.bend(p, 2)
    loft(q, p, .0022, np.interp(np.linspace(0, 1, len(p)), [0, .2, .5, .8, 1], [.0060, .0050, .0085, .0050, .0060]), 'iron', X, 8, 3.)
    for s in (-1, 1):
        m = Bag(seed + 2 + s)
        L = long * .56
        y = np.array([0, .10, .5, .9, 1.]) * L
        blade(m, y, np.array([.006, .012, .012, .006, .0005]) + .001, np.array([-.004, -.006, -.006, -.004, -.001]), .0030, 'iron', .35)
        q.take(m, frame((s * r * .45, -long * .44, s * .0018), v3(s, 0, 0), Y, v3(0, 0, s)) if s > 0 else frame((s * r * .45, -long * .44, s * .0018), v3(-1, 0, 0), Y, v3(0, 0, -1)))
    aged(q, seed, 'rust', .4, 'iron')
    _put(b, q, how)


def poker(b, how, long=.75, seed=0):
    """an iron for the fire: a twisted stem, a ring at the top, its end bent"""
    q, g = _new(seed)
    p = q.bend([(0, -.03, 0), (0, -long * .5, .002), (0, -long * .93, 0), (.012, -long * .985, 0), (.035, -long, 0)], 5)
    loft(q, p, np.interp(np.linspace(0, 1, len(p)), [0, .9, 1], [.0072, .0066, .0030]), np.interp(np.linspace(0, 1, len(p)), [0, .9, 1], [.0072, .0066, .0030]), 'iron', X, 8, 3.4)
    eye(q, (0, -.012, 0), .020, .0055, 'iron')
    q.lathe([(.008, -.044), (.0115, -.040), (.0115, -.034), (.008, -.030)], 10, (0, 0, 0), 'iron', 0)
    aged(q, seed, 'rust', .5)
    _put(b, q, how)


def shovel(b, how, long=.62, seed=0):
    """for embers and ash: a hollow iron pan on a long stem"""
    q, g = _new(seed)
    p = q.bend([(0, -.03, 0), (0, -long * .4, .001), (0, -long * .72, 0)], 4)
    loft(q, p, .0068, .0068, 'iron', X, 8, 3.)
    eye(q, (0, -.012, 0), .018, .0050, 'iron')
    y = np.linspace(0, 1, 7)
    w = np.interp(y, [0, .12, .4, 1], [.018, .052, .062, .068])
    P = []
    for k in range(7):
        x = np.array([-1.0, -.96, -.80, -.3, .3, .80, .96, 1.0]) * w[k]
        z = np.array([.020, .012, .001, 0, 0, .001, .012, .020]) * np.interp(y[k], [0, .2, .8, 1], [.6, 1, .8, .25]) + .003 * (y[k] < .1)
        P.append(np.stack([x, 0 * x - long * .70 - y[k] * .155, z], 1))
    P = np.array(P)
    U = np.stack(np.meshgrid(np.linspace(0, .15, 8), y * .16), -1)
    g_ = q.group()
    q.grid(P, U, 'iron', g_, flip=True), q.grid(P - [0, 0, .0022], U, 'iron', g_ + 0, flip=False)
    q.ring(np.concatenate([P[:, 0], P[-1, 1:], P[::-1, -1][1:], P[0, ::-1][1:-1]]) - [0, 0, .001], .0022, 5, 'iron')
    aged(q, seed, 'rust', .6)
    _put(b, q, how)


def peg_nails(b, at, seed=0, many=14, spread=.05, long=.055):
    """hand-made nails, poured out on a table"""
    g = np.random.default_rng(seed + 77)
    at = np.asarray(at, float)
    for k in range(many):
        a, d = g.uniform(0, TAU), v3(0, 0, 0)
        o = at + v3(g.normal() * spread * .5, .0032 + .0042 * (k % 3), g.normal() * spread * .5)
        d = v3(math.cos(a), g.uniform(-.05, .05), math.sin(a))
        L = long * g.uniform(.75, 1.15)
        s = Bag(int(g.integers(1e6)))
        loft(s, np.array([o - d * L / 2, o + d * L * .3, o + d * L / 2]), [.0024, .0020, .0004], [.0024, .0020, .0004], 'iron', np.cross(d, UP), 6, 3.4)
        s.lathe([(.0022, .002), (.0060, .001), (.0055, -.0015), (.001, -.0032)][::-1], 7, o - d * L / 2, 'iron', .12, axis=d)
        b.take(s)


def anvil(b, at, turn=0., size=1., seed=0):
    """a real one: feet, waist, a table with a step and a horn along +x, a hole for tools"""
    q, g = _new(seed)
    s = size
    box = lambda ys, xs0, xs1, zs, sq: loft(q, [((a + c) / 2 * s, y * s, 0) for y, a, c in zip(ys, xs0, xs1)], [(c - a) / 2 * s for a, c in zip(xs0, xs1)], [z * s for z in zs], 'iron', X, 16, sq, along=Y)
    box([0, .012, .040, .070, .115, .150, .172], [-.150, -.152, -.146, -.095, -.082, -.120, -.160], [.140, .142, .136, .090, .078, .105, .120], [.096, .098, .092, .060, .046, .056, .060], [6, 6, 6, 4, 4, 5, 7])
    loft(q, [(-.185 * s, .203 * s, 0), (-.182 * s, .203 * s, 0), (.118 * s, .203 * s, 0), (.121 * s, .203 * s, 0)], np.array([.030, .033, .033, .030]) * s, np.array([.058, .061, .061, .058]) * s, 'iron', Y, 16, 9.)
    h = q.bend(np.array([(.10, .190, 0), (.16, .191, 0), (.22, .197, 0), (.28, .208, 0), (.325, .220, 0)]) * s, 3)
    loft(q, h, np.linspace(1, .06, len(h)) ** .75 * .036 * s, np.linspace(1, .06, len(h)) ** .75 * .050 * s, 'iron', Y, 16, 2.)
    q.slab(np.array([(-.160, -.012), (-.136, -.012), (-.136, .012), (-.160, .012)]) * s, .230 * s, .2368 * s, 'coal')
    aged(q, seed, 'rust', .5, 'iron')
    q.soil(lambda p, f, t: (.95 * (f[:, 1] > .85) * (p[:, 1] > .22 * s) * (t == _n('iron')) * step(.062 * s, .045 * s, np.abs(p[:, 2]) + .012 * _NO(p, .03)), None), BRIGHT)
    b.take(q, place(at, turn))


def trivet(b, at, r=.12, high=.09, seed=0, turn=0.):
    """an iron ring on three feet, a pot stands on it over embers"""
    q, g = _new(seed)
    a = np.linspace(0, TAU, 21)[:-1]
    q.ring(np.stack([np.cos(a) * r, 0 * a + high, np.sin(a) * r], 1), .0060, 8, 'iron')
    for k in range(3):
        o, _ = _round(TAU * k / 3 + .4)
        p = q.bend([o * r * .60 + UP * (high + .001), o * r * .98 + UP * (high - .001), o * r * 1.10 + UP * high * .55, o * r * 1.12 + UP * .008, o * r * 1.22 + UP * .004], 3)
        q.tube(p, np.linspace(.0052, .0062, len(p)), 8, 'iron')
    aged(q, seed, 'rust', .6)
    b.take(q, place(at, turn))


# ------------------------------------------------------------ barrels
def barrel(b, at, r=.25, h=.62, seed=0, turn=0., open_=False, full=None, wood='wood', staves=None, belly=1.13, hoops=None, metal='iron'):
    """made of staves that one sees one by one, with iron hoops riveted together. open_: without its upper head; full: a tile it is filled with ('flour', 'coal', 'mud' ...), up to a hand below the edge"""
    q, g = _new(seed)
    n = staves or max(12, int(round(r * TAU / .085)))
    t = .016 + r * .02
    y = np.array([0, .02, .20, .40, .60, .80, .98, 1.])
    f = lambda v: 1 + (belly - 1) * (1 - (2 * v - 1) ** 2)
    an = np.cumsum(g.uniform(.8, 1.2, n))
    an = np.concatenate([[0], an / an[-1]]) * TAU
    for k in range(n):
        a0, a1 = an[k] + .0012 / r, an[k + 1] - .0012 / r
        am = (a0 + a1) / 2
        out = g.uniform(-.0015, .0025)
        off = g.random(2) * 2
        tl = wood if g.random() < .72 else ('warm' if wood == 'wood' else 'wood')
        P = []
        for v in y:
            R0 = r * f(v) + out - (.004 if v in (0, 1) else 0)
            yy = v * h + (g.uniform(-.003, .003) if v in (0., 1.) else 0)
            c = lambda a, rr: (math.cos(a) * rr, yy, -math.sin(a) * rr)
            P.append([c(a0, R0 - t), c(a0, R0 - .003), c(a0 + .05 * (a1 - a0), R0), c(am, R0 + .0015), c(a1 - .05 * (a1 - a0), R0), c(a1, R0 - .003), c(a1, R0 - t)])
        P = np.array(P)
        w = r * (a1 - a0)
        q.grid(P, np.stack(np.meshgrid(np.array([0, .02, .03, .03 + w / 2, .03 + w, .04 + w, .06 + w]), y * h), -1) + off, tl, 0)
        q.grid(np.array([[P[-1][0], P[-1][6]], [P[-1][2], P[-1][4]]])[::-1], np.array([[(0, 0), (w, 0)], [(0, t), (w, t)]]) + off, 'end', 0)
        lo = .0 if open_ else .86                              # its inside, as deep as one looks
        ys = [v for v in y if v >= lo] or [1.]
        I = np.array([[(math.cos(a) * (r * f(v) - t), v * h, -math.sin(a) * (r * f(v) - t)) for a in (a0 - .0012 / r, a1 + .0012 / r)] for v in ys])
        if len(I) > 1:
            q.grid(I, np.stack(np.meshgrid([0, w], np.array(ys) * h), -1) + off, 'dark', 0, flip=True)
    def head(yy, up, tile_):
        """boards cut to a round"""
        R_ = r * f(yy / h) - t + .004
        m = max(3, int(R_ * 2 / .11))
        c = np.linspace(-R_, R_, m + 1)
        for i in range(m):
            x0, x1 = c[i] + .0012, c[i + 1] - .0012
            xs = np.linspace(x0, x1, 5)
            z = np.sqrt(np.maximum(R_ ** 2 - xs ** 2, 1e-6))
            P = np.array([[(x, yy + g.uniform(-.0005, .0005), -zz) for x, zz in zip(xs, z)], [(x, yy, zz) for x, zz in zip(xs, z)]])
            P[..., 1] = yy + g.uniform(-.0015, .0015)
            q.grid(P[::-1] if up else P, (np.stack([P[..., 0], P[..., 2]], -1) + g.random(2) * 2)[::-1] if up else np.stack([P[..., 0], P[..., 2]], -1), tile_, 0)
        q.lathe([(R_ + .001, yy - .004 if up else yy + .004), (R_ - .003, yy - .002 if up else yy + .002), (.001, yy - .002 if up else yy + .002)], 14, (0, 0, 0), 'dark', 0) if up else None
    if not open_:
        head(h - .030, True, wood)
    elif full:
        q.heap((0, h - .10, 0), r * f(.85) - t, r * f(.85) - t, .035 + r * .06, full, seed, 20, 6, .012)
    else:
        head(.03, True, 'dark')
    for v in hoops or ((.05, .20, .80, .95) if h > .35 else (.10, .88)):
        s = 1 if v > .5 else -1
        w = .016 + r * .012
        R1, R2 = r * f(np.clip(v - w / h * .5, 0, 1)) + .0075, r * f(np.clip(v + w / h * .5, 0, 1)) + .0075
        y0, y1 = v * h - w / 2, v * h + w / 2
        T0 = turn_ = g.uniform(0, TAU)
        q.lathe([(R1 - .010, y0), (R1 - .0004, y0 + .0004), (R1 + .0006, y0 + .002), (R2 + .0006, y1 - .002), (R2 - .0004, y1 - .0004), (R2 - .010, y1)], 32, (0, 0, 0), metal, 0, T0)
        ang = g.uniform(-.3, .3)
        P = []                                                  # where its two ends lie over each other
        for yy, RR in ((y0 + .001, R1), (y1 - .001, R2)):
            P.append([(math.cos(a) * (RR + e), yy, -math.sin(a) * (RR + e)) for a, e in zip(np.linspace(ang - .035 / r, ang + .035 / r, 5), (.000, .0028, .0030, .0028, .000))])
        q.grid(np.array(P), np.stack(np.meshgrid(np.linspace(0, .07, 5), [0, w]), -1), metal, q.group())
        for u in (-1, 1):
            a = ang + u * .016 / r
            o = v3(math.cos(a), 0, -math.sin(a))
            rivet(q, o * ((R1 + R2) / 2 + .0028) + UP * v * h, o, .0050, metal)
    aged(q, seed, 'rust', .6, metal)
    q.soil(lambda p, f_, x: (.75 * step(.10, .0, p[:, 1] + .03 * _NO(p, .08)) * (x != _n(metal)), None), 'mud')
    b.take(q, place(at, turn))
    return h


def keg(b, at, r=.12, long=.34, seed=0, turn=0., wood='warm'):
    """a small barrel lying on its side in two hewn blocks"""
    q, g = _new(seed)
    s = Bag(seed + 1)
    barrel(s, (0, 0, 0), r, long, seed, 0., wood=wood)
    q.take(s, frame((-long / 2, r * 1.13 + .035, 0), -Y, X, Z))
    for x in (-long * .28, long * .28):
        q.plank((x, .022, -r * 1.0), (x, .022, r * 1.0), .05, .044, UP, 'wood', 1, .006)
        for k in (-1, 1):
            q.plank((x, .05, k * r * .92), (x, .095, k * r * 1.06), .05, .040, X, 'wood', 1, .006)
    b.take(q, place(at, turn))


# ------------------------------------------------------------ to look at: python tools/shops/gallery.py metal OUT_DIR [NAME ...]
def _jar(b, at):
    b.jar(at, .07, .16, 'clay', 20)
    return at + UP * .12


F = v3(0, 0, 1)
SHOW = [
    ('pot', 'stand', lambda b, at: pot(b, at, .13, .17, 1, .3)),
    ('pot ajar', 'stand', lambda b, at: pot(b, at, .12, .15, 2, .6, 'copper', 'ajar')),
    ('pot open', 'stand', lambda b, at: pot(b, at, .14, .13, 3, 1.2, 'copper', False)),
    ('pot iron', 'stand', lambda b, at: pot(b, at, .13, .19, 4, .3, 'iron', True)),
    ('stewpan', 'stand', lambda b, at: stewpan(b, at, .09, .08, 1, -.5)),
    ('pan lying', 'stand', lambda b, at: pan(b, lie(at - v3(.12, 0, 0), .3), .14, 1)),
    ('pan hung', 'hang', lambda b, at: pan(b, hang(at, F, .04), .14, 2)),
    ('pan iron', 'hang', lambda b, at: pan(b, hang(at, F, -.04), .13, 3, 'iron')),
    ('pan bottom', 'hang', lambda b, at: pan(b, hang(at, F, .03), .13, 5, front='bottom')),
    ('lid hung', 'hang', lambda b, at: lid(b, hang(at, F), .12, 1)),
    ('lid leans', 'stand', lambda b, at: lid(b, lean(at + v3(0, .0, -.18), at + v3(0, .22, -.34), F), .12, 2)),
    ('cauldron', 'stand', lambda b, at: cauldron(b, at, .15, 1, .5)),
    ('cauldron copper', 'stand', lambda b, at: cauldron(b, at, .14, 2, .2, 'copper')),
    ('kettle', 'stand', lambda b, at: kettle(b, at, .11, 2, .5)),
    ('kettle iron', 'stand', lambda b, at: kettle(b, at, .11, 3, -.4, 'iron')),
    ('dallah', 'stand', lambda b, at: dallah(b, at, .06, 1, .4)),
    ('ewer', 'stand', lambda b, at: ewer(b, at, .08, 1, .4)),
    ('basin', 'stand', lambda b, at: basin(b, lie(at, .4), .17, 1)),
    ('basin holes', 'hang', lambda b, at: basin(b, hang(at, F), .14, 2, 'copper', True)),
    ('mould', 'stand', lambda b, at: mould(b, lie(at), .09, 1)),
    ('mould hung', 'hang', lambda b, at: mould(b, hang(at, F), .08, 2)),
    ('sieve', 'hang', lambda b, at: sieve(b, hang(at, F), .15, 1)),
    ('ladle', 'hang', lambda b, at: ladle(b, hang(at, F, .03), .05, .34, 1)),
    ('ladle lies', 'stand', lambda b, at: ladle(b, lie(at, .3), .045, .30, 2)),
    ('skimmer', 'hang', lambda b, at: skimmer(b, hang(at, F), .06, .34, 1)),
    ('turner', 'hang', lambda b, at: turner(b, hang(at, F), .05, .30, 1)),
    ('fork', 'hang', lambda b, at: fork(b, hang(at, F), .03, .34, 1)),
    ('skewers', 'stand', lambda b, at: [skewer(b, lie(at + v3(0, 0, .02 * k), .1 + .05 * k), .5, k) for k in range(4)]),
    ('knife', 'stand', lambda b, at: knife(b, lie(at, .3), 'kitchen', 1)),
    ('slicer', 'hang', lambda b, at: knife(b, hang(at, F), 'slicer', 2)),
    ('boning', 'stand', lambda b, at: knife(b, lie(at, .3), 'boning', 3)),
    ('paring', 'stand', lambda b, at: knife(b, lie(at, .3), 'paring', 4)),
    ('cleaver', 'hang', lambda b, at: knife(b, hang(at, F), 'cleaver', 5)),
    ('hammer', 'stand', lambda b, at: hammer(b, lie(at, .3), 'smith', .30, .05, 1)),
    ('hammer round', 'hang', lambda b, at: hammer(b, hang(at, F), 'round', .30, .045, 2)),
    ('hammer ball', 'hang', lambda b, at: hammer(b, hang(at, F), 'ball', .30, .05, 3)),
    ('sledge', 'stand', lambda b, at: hammer(b, lie(at, .3), 'sledge', .5, .07, 4)),
    ('mallet', 'stand', lambda b, at: hammer(b, lie(at, .3), 'mallet', .28, .06, 5)),
    ('claw', 'stand', lambda b, at: hammer(b, lie(at, .3), 'claw', .28, .045, 6)),
    ('tongs', 'hang', lambda b, at: tongs(b, hang(at, F), .5, 1)),
    ('pliers', 'stand', lambda b, at: pliers(b, lie(at, .3), .22, 2)),
    ('files', 'stand', lambda b, at: [file(b, lie(at + v3(0, 0, .06 * (k - 1.5)), .2 + .06 * k), .22, k, q) for k, q in enumerate(('flat', 'half', 'round', 'triangle'))]),
    ('chisels', 'stand', lambda b, at: [chisel(b, lie(at + v3(0, 0, .05 * (k - 1.5)), .2), .13, .006 + .005 * k, k, k < 3) for k in range(4)]),
    ('saw', 'hang', lambda b, at: saw(b, hang(at, F), .38, 1)),
    ('hatchet', 'stand', lambda b, at: hatchet(b, lie(at, .3), .34, 1)),
    ('shears', 'stand', lambda b, at: shears(b, lie(at, .3), .28, 1)),
    ('poker', 'hang', lambda b, at: poker(b, hang(at, F), .6, 1)),
    ('shovel', 'hang', lambda b, at: shovel(b, hang(at, F), .5, 1)),
    ('nails', 'stand', lambda b, at: peg_nails(b, at, 1)),
    ('hooks', 'hang', lambda b, at: [hook(b, at + v3(.08 * k, 0, 0), F, .04 + .015 * k) for k in range(3)]),
    ('anvil', 'stand', lambda b, at: anvil(b, at, .4)),
    ('trivet', 'stand', lambda b, at: trivet(b, at)),
    ('barrel', 'stand', lambda b, at: barrel(b, at, .19, .46, 1)),
    ('barrel open', 'stand', lambda b, at: barrel(b, at, .19, .36, 2, open_=True, full='flour')),
    ('keg', 'stand', lambda b, at: keg(b, at, .10, .30, 1, .3)),
]
