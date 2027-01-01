"""What the people of the village have made and put round their houses: doors, shutters, firewood, barrels, baskets, bunches under the eaves. In the frame of the house, +z towards
whoever stands before it. Nothing in here may draw a cross: no bar over a post, no string tied both ways, no handle through a hoop."""
import numpy as np

import plants
from kit import stone, tube, unit
from shapes import ONE, PLAIN, beam, beam_box, post, quad, slab

up3 = lambda x, y, z: np.array([x, y, z], float)
plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
shade = lambda f: ONE * [f, 1, 1, 1]


def small(f):
    """something one doesn't see from far away"""
    import functools
    @functools.wraps(f)
    def g(*a, **k):
        if not PLAIN[0]:
            return f(*a, **k)
    return g


def stands(f):
    """something that stands on whatever is under it: the ground, a step, a crate. The builder sets it down there (settle.py), so nobody has to know how high the ground is outside"""
    import functools
    @functools.wraps(f)
    def g(p, *a, **k):
        had, n = {q: len(s.v) for q, s in p.of.items()}, len(p.stops)
        r = f(p, *a, **k)
        new = {q: (had.get(q, 0), len(s.v)) for q, s in p.of.items() if len(s.v) > had.get(q, 0)}
        p.stood = [e for e in p.stood if not any(q in new and e[0][q][0] >= new[q][0] for q in e[0])]      # what it is made of doesn't stand by itself
        if new:
            p.stood.append([new, n, len(p.stops)])
        return r
    return g


def round_(r, sides):
    """how many sides something as wide as that needs, so that nobody can count them from half a metre: a cup 10, a bucket 14, a barrel 20"""
    return max(sides, min(20, int(8 + 38 * r)))


def turned(s, m, rings, sides=9, turn=0., close=True, rough=0., seed=0, lean=(0., 0.)):
    """a round thing that stands: rings = [(radius, height)] from its foot up"""
    g = np.random.default_rng(seed)
    sides = round_(max(q for q, _ in rings), sides) if sides > 4 else sides
    r, y = np.array([[max(q, .004), h] for q, h in rings]).T                # its wall may go up outside and down again inside: a pot is open
    n, a = len(r), turn + 2 * np.pi * np.arange(sides + 1) / sides
    q = r[:, None] * (1 + rough * (g.random((n, sides)) * 2 - 1))
    q = np.concatenate([q, q[:, :1]], 1)
    P = np.stack([m[0] + (lean[0] * (y - y[0]))[:, None] + q * np.cos(a), np.repeat((m[1] + y)[:, None], sides + 1, 1), m[2] + (lean[1] * (y - y[0]))[:, None] - q * np.sin(a)], 2)
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(r), np.diff(y)))])
    around = max(1, round(2 * np.pi * r.mean())) / 2
    uv = np.stack(np.broadcast_arrays(np.arange(sides + 1) / sides * around, -along[:, None] / 2), -1)
    i, k = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing='ij')
    q, w = (i * (sides + 1) + k).ravel(), sides + 1
    deep = np.where(np.arange(n) > np.argmax(y), np.clip(1 - (y.max() - y) * 2.2, .35, 1), 1.)      # darker down in it
    s.mesh(P.reshape(-1, 3), np.concatenate([np.stack([q, q + 1, q + w + 1], 1), np.stack([q, q + w + 1, q + w], 1)]), uv.reshape(-1, 2), np.repeat(np.stack([deep, 0 * y, 0 * y, 0 * y], 1), w, 0))
    if close:
        lid(s, np.array([m[0] + lean[0] * (y[-1] - y[0]), m[1], m[2] + lean[1] * (y[-1] - y[0])]), r[-1], y[-1], sides, turn)


def lid(s, m, r, y, sides=9, turn=0., f=1.):
    """a round face that looks up"""
    sides = round_(r, sides)
    a = turn + 2 * np.pi * np.arange(sides + 1) / sides
    e = np.stack([m[0] + r * np.cos(a), np.full(sides + 1, m[1] + y), m[2] + r * np.sin(a)], 1)
    for i in range(sides):
        s.tris([[m + up3(0, y, 0), e[i + 1], e[i]]], [[[.5, .5], [.5 + r / 2 * np.cos(a[i + 1]), .5 + r / 2 * np.sin(a[i + 1])], [.5 + r / 2 * np.cos(a[i]), .5 + r / 2 * np.sin(a[i])]]], [np.tile(shade(f), (3, 1))])


# ------------------------------------------------------------ doors and windows
def door(p, x, w, h, z, wood='wood', y=0., arch=.22, hole=.0, hinge=-1, frame='beam', out=.10, step_=True):
    """a door of planks, a hand deep in the wall, round at the top. Two iron straps on it, a ring to pull, and round it a frame that was hewn, not sawn"""
    g = np.random.default_rng(int(abs(x) * 100 + w * 1000))
    n = max(4, int(round(w / .20)))
    e = np.linspace(-w / 2, w / 2, n + 1) + np.concatenate([[0], g.normal(size=n - 1) * .014, [0]])
    top = lambda t: h - arch * (np.abs(t) / (w / 2)) ** 2
    quad(p['wood'], [[x - w / 2, y, z - .03], [x + w / 2, y, z - .03], [x + w / 2, y + h + .05, z - .03], [x - w / 2, y + h + .05, z - .03]], [[0, 0], [.4, 0], [.4, -.9], [0, -.9]], shade(.10), up3(0, 0, 1))
    for i in range(n):
        a, b, o = x + e[i] + .010, x + e[i + 1] - .010, .012 * (g.random() - .3)
        q = [[a, y + .03, z + o], [b, y + .03, z + o], [b, y + top(e[i + 1]) - .01, z + o], [a, y + top(e[i]) - .01, z + o]]
        u = .125 * int(g.integers(8)) + .02
        quad(p[wood], q, [[u, 0], [u + .085, 0], [u + .085, -h / 2], [u, -h / 2]], shade(.80 + .20 * g.random()))
    f = z + .02
    for yy in (y + .34, y + h - arch - .30):                         # the straps: broad at the hinge, thin where they end
        a, b = x + hinge * (w / 2 - .02), x + hinge * (w / 2 - w * .60)
        quad(p['iron'], [[a, yy - .045, f], [b, yy - .012, f], [b, yy + .012, f], [a, yy + .045, f]], [[0, 0], [.3, 0], [.3, .05], [0, .05]], ONE, up3(0, 0, 1))
        turned_disc(p['iron'], up3(b, yy, f + .005), .042)
    ring(p['iron'], up3(x - hinge * w * .34, y + h * .46, f + .035), .065, .011)
    turned_disc(p['iron'], up3(x - hinge * w * .34, y + h * .46 + .065, f + .01), .034)
    if hole:
        turned_disc(p['glow:room'], up3(x, y + h - arch - .10, f + .004), hole, 8)
        ring(p['iron'], up3(x, y + h - arch - .10, f + .012), hole, .014, 8)
    if frame:
        d = z + .18 + out / 2                                         # the wall's face, and so far before it
        for sg in (-1, 1):
            beam_box(p[frame], up3(x + sg * (w / 2 + .055), y + (h - arch) / 2 + .02, d), [0, 1, 0], [sg, 0, 0], [0, 0, 1], [h - arch + .06, .15, .16 + out], shade(.9))
        k = 5
        t = np.linspace(-w / 2 - .12, w / 2 + .12, k + 1)
        ys = y + h + .06 - arch * (np.abs(t) / (w / 2 + .1)) ** 2
        for i in range(k):                                           # the lintel is bent as its tree was
            beam(p[frame], up3(t[i], ys[i], d) + [x, 0, 0], up3(t[i + 1], ys[i + 1], d) + [x, 0, 0], .16 + out, .15, shade(.95))
    if step_:
        slab(p['stone'], up3(x + .04, y - .05, z + .18 + .34), [w + .34, .15, .66], .03 * g.normal())


def leaf(p, w, h, stuff='wood', side=1, arch=.0, seed=0, thick=.055, ringed=True, room=False):
    """a door that swings: the game hangs it into its hinge and turns it (game/village/doors.gd). Its own frame: zero at the foot of the hinge, it lies along +x (side 1) or -x
    (side -1), closed, +z to the street. Planks on both faces, two straps, a ring on each side. arch: how much lower its top is at the hinge than at the other edge (two leaves
    together make a round top); a single leaf stays straight"""
    g = np.random.default_rng(seed + int(w * 100))
    n = max(3, int(round(w / .19)))
    e = np.linspace(0, w, n + 1) + np.concatenate([[0], g.normal(size=n - 1) * .012, [0]])
    top = lambda t: h - arch * (1 - t / w) ** 2
    for i in range(n):
        a, b = e[i] + .004, e[i + 1] - .004
        c, u, o = shade(.80 + .20 * g.random()), .125 * int(g.integers(8)) + .02, .007 * g.random()
        P = lambda x, y, z: up3(side * x, y, z)
        for z, to in ((thick / 2 + o, 1.), (-thick / 2 - o, -1.)):
            quad(p[stuff], [P(a, .02, z), P(b, .02, z), P(b, top(b), z), P(a, top(a), z)], [[u, 0], [u + .085, 0], [u + .085, -h / 2], [u, -h / 2]], c, up3(0, 0, to))
        z = thick / 2 + o
        quad(p[stuff], [P(a, top(a), -z), P(b, top(b), -z), P(b, top(b), z), P(a, top(a), z)], [[0, 0], [.1, 0], [.1, .03], [0, .03]], c, up3(0, 1, 0))
        for x, to in ((a, -1.), (b, 1.)):
            quad(p[stuff], [P(x, .02, -z), P(x, .02, z), P(x, top(x), z), P(x, top(x), -z)], [[0, 0], [.03, 0], [.03, -h / 2], [0, -h / 2]], shade(.55), up3(side * to, 0, 0))
    for z, to in ((thick / 2 + .012, 1.), (-thick / 2 - .012, -1.)):
        for y in (h * .17, h * .80 - arch * .5):                  # the straps: broad at the hinge, thin where they end
            quad(p['iron'], [up3(0, y - .05, z), up3(side * w * .62, y - .014, z), up3(side * w * .62, y + .014, z), up3(0, y + .05, z)], [[0, 0], [.3, 0], [.3, .05], [0, .05]], ONE, up3(0, 0, to))
            turned_disc(p['iron'], up3(side * w * .62, y, z + .004 * to), .045, 7, (0, 0, to))
        if ringed:
            ring(p['iron'], up3(side * (w - .13), h * .45, z + .02 * to), .062, .011, 7, (0, 0, to))
            turned_disc(p['iron'], up3(side * (w - .13), h * .45 + .062, z + .004 * to), .032, 7, (0, 0, to))


def frame(p, x0, x1, h, z, thick, stuff='beam', wide=.17, arch=.0, out=.05, sill=True):
    """what a door hangs in: two posts and a bent lintel that fill the wall's whole thickness, so that there is no gap between door and wall. x0, x1: the opening, z: the wall's outer
    face. The posts end under the lintel: a post that ran on over it would be a cross"""
    d, m = thick + 2 * out, z - thick / 2
    for x, sg in ((x0, -1), (x1, 1)):
        beam_box(p[stuff], up3(x + sg * (wide / 2 - .03), (h - arch) / 2, m), [0, 1, 0], [1, 0, 0], [0, 0, 1], [h - arch + .02, wide, d], shade(.9))
    k = 6 if arch else 1
    t = np.linspace(-1, 1, k + 1) * ((x1 - x0) / 2 + wide - .03)
    ys = h + wide / 2 - .02 - arch * (np.abs(t) / t[-1]) ** 2
    c = (x0 + x1) / 2
    for i in range(k):
        beam_box(p[stuff], up3(c + (t[i] + t[i + 1]) / 2, (ys[i] + ys[i + 1]) / 2, m), [t[i + 1] - t[i], ys[i + 1] - ys[i], 0], [ys[i] - ys[i + 1], t[i + 1] - t[i], 0], [0, 0, 1],
                 [np.hypot(t[i + 1] - t[i], ys[i + 1] - ys[i]) + .01, wide, d + .02], shade(.95))
    if sill:
        slab(p['stone'], up3(c, -.03, m), [x1 - x0 + .10, .08, d + .12])


@small
def turned_disc(s, m, r, sides=7, n=(0, 0, 1)):
    a = 2 * np.pi * np.arange(sides + 1) / sides
    n = unit(np.array(n, float))
    u = unit(np.cross([0, 1, 0], n) if abs(n[1]) < .9 else np.array([1., 0, 0]))
    v = np.cross(n, u)
    e = m + (u * np.cos(a)[:, None] + v * np.sin(a)[:, None]) * r
    for i in range(sides):
        s.tris([[m, e[i], e[i + 1]]], [[[.5, .5], [.5 + r / 2 * np.cos(a[i]), .5 + r / 2 * np.sin(a[i])], [.5 + r / 2 * np.cos(a[i + 1]), .5 + r / 2 * np.sin(a[i + 1])]]], [np.tile(ONE, (3, 1))])


@small
def ring(s, m, r, thick, sides=7, n=(0, 0, 1), c=1.):
    a = 2 * np.pi * np.arange(sides + 1) / sides + .3
    n = unit(np.array(n, float))
    u = unit(np.cross([0, 1, 0], n) if abs(n[1]) < .9 else np.array([1., 0, 0]))
    v = np.cross(n, u)
    e = m + (u * np.cos(a)[:, None] + v * np.sin(a)[:, None]) * r
    tube(s, e, np.full(sides + 1, thick), 4, 2., lambda q, t, k: np.tile(shade(c), (len(q), 1)), start=n)


GLASS = ('round', 'brick', 'scale', 'tall', 'comb', 'plain')   # how its small panes lie in the lead: seams end at each other and never cross. plain: one pane without lead


def glass(p, m, along, w, h, kind='round', green=.3, lit=1., seed=0, sash=.045, wood='beam', shape=None, behind=False):
    """glass in lead that one looks through from both sides, in a thin sash. m: its middle, along: which way is right for somebody outside, w and h with the sash. The game paints it
    (game/village/glass.gdshader), and behind it is whatever is there: the room, its lamps, a curtain. So the hole in the wall stays open, inside too: no pane, no board behind it.
    shape: corners (n, 2) in metres from the middle, once round, if it isn't a rectangle; then there is no sash. lit: how much lamplight it catches in the evening.
    behind: there is no room to look into (an attic), so rooms_far.home builds a small one that is always there"""
    m, a = np.asarray(m, float), unit(np.asarray(along, float))
    out = np.cross(a, [0, 1., 0])
    q = np.array([[-w / 2, -h / 2], [w / 2, -h / 2], [w / 2, h / 2], [-w / 2, h / 2]]) if shape is None else np.asarray(shape, float)
    c = np.tile(np.array([GLASS.index(kind) / 8, (seed * .37 + .11) % 1, green, lit]), (3, 1))
    at_ = lambda t: m + a * t[0] + up3(0, t[1], 0)
    p.panes.append([m, out, float(np.ptp(q[:, 0])), float(np.ptp(q[:, 1])), behind])
    for i in range(1, len(q) - 1):
        t = q[[0, i, i + 1]]
        v = np.array([at_(e) for e in t])
        if np.cross(v[1] - v[0], v[2] - v[0]) @ out < 0:              # outside is its front
            v, t = v[::-1], t[::-1]
        p['%glass'].tris([v], [t], [c])
    if shape is None and sash:
        for k in (-1, 1):
            beam_box(p[wood], m + a * k * (w / 2 - sash / 2), [0, 1, 0], a, out, [h, sash, .045], shade(.80))
            beam_box(p[wood], m + up3(0, k * (h / 2 - sash / 2), 0), a, [0, 1, 0], out, [w - 2 * sash, sash, .043], shade(.85))


def window(p, x, y, w, h, z, frame='beam', shut=('green', 1.9, 1.75), box=None, seed=0, sill=True, panes='round', green=.3, behind=False):
    """a window of glass in lead (panes: one of GLASS), in a hewn frame. shut: what its two shutters are made of and how far each stands open (0 closed, 3.1 flat on the wall). box: what grows on its sill"""
    g = np.random.default_rng(seed)
    p.lamps.append((up3(x, y, z + .5), .45))
    glass(p, up3(x, y, z), [1, 0, 0], w, h, panes, green, 1., seed, behind=behind)
    d = z + .15                                                       # the wall's face
    for sg in (-1, 1):
        beam_box(p[frame], up3(x + sg * (w / 2 + .03), y, d + .02), [0, 1, 0], [sg, 0, 0], [0, 0, 1], [h + .02, .10, .14], shade(.9))
    beam_box(p[frame], up3(x, y + h / 2 + .055, d + .03), [1, 0, 0], [0, 1, 0], [0, 0, 1], [w + .26, .13, .17])
    if sill:
        slab(p['pale'], up3(x, y - h / 2 - .04, d + .09), [w + .30, .07, .32], 0., ONE, tip=.02 * g.normal())
    if shut:
        for sg, open_ in ((-1, shut[1]), (1, shut[2])):
            if open_ is None:
                continue
            a = up3(x + sg * (w / 2 + .09), y, d + .06)
            dr = up3(-sg * np.cos(open_), 0, np.sin(open_))
            n = np.cross(dr, [0, 1, 0])
            k = 2 if w < .8 else 3
            W = (w / 2 + .03) / k
            for i in range(k):                                        # boards side by side
                hh = h + .03 * (g.random() - .5)
                beam_box(p[shut[0]], a + dr * (i + .5) * W + n * .008 * (-1) ** i, [0, 1, 0], dr, n, [hh, W - .012, .035], shade(.82 + .18 * g.random()))
    if box:
        m = up3(x, y - h / 2, d + .17)
        slab(p['wood'], m + [0, .07, .03], [w + .08, .17, .20], 0., shade(.9))
        for k, b in enumerate(box):
            plants.clump(p['@'], b[0], m + [(k + .5) / len(box) * w - w / 2, .13, .03], b[1], b[2], .35 * (-1) ** k, 2, seed + k, .55)


# ------------------------------------------------------------ things
def staves(s, m, r_, h, n, seed=0, lean=(0., 0.), thick=.020, open_=True, stuff=None):
    """boards on end side by side, each with its own colour and its own length, bent like the belly of a barrel. r_, h: radius at each height"""
    g = np.random.default_rng(seed)
    r_, h = np.asarray(r_, float), np.asarray(h, float)
    f = 2 * np.pi / n
    k = len(h)
    mid = lambda y: m + up3(lean[0] * y, y, lean[1] * y)
    M = np.array([mid(y) for y in h])
    for i in range(n):
        a0, a1 = f * i, f * (i + 1)
        am = (a0 + a1) / 2
        o = lambda a: np.array([np.cos(a), 0, -np.sin(a)])
        top = g.normal() * .004
        y = h + np.where(np.arange(k) == k - 1, top, 0)
        P = np.array([[M[q] + o(a) * r_[q] * w + [0, y[q] - h[q], 0] for a, w in ((a0, .985), (a0 + .16 * f, 1.004), (a1 - .16 * f, 1.004), (a1, .985))] for q in range(k)])
        c = shade(.74 + .30 * g.random())
        u0 = g.random()
        U = np.array([[(u0 + x * r_.max() * f / 2, -h[q] / 2) for x in (0, .16, .84, 1)] for q in range(k)])
        t = np.concatenate([[[4 * q + e, 4 * q + e + 1, 4 * q + e + 5], [4 * q + e, 4 * q + e + 5, 4 * q + e + 4]] for q in range(k - 1) for e in range(3)])
        s.mesh(P.reshape(-1, 3), t, U.reshape(-1, 2), np.tile(np.array([c * [w, 1, 1, 1] for w in (.42, 1, 1, .42)]), (k, 1)))      # dark where two boards meet
        if open_:                                                    # its upper end and its inner side
            q = k - 1
            ri = r_[q] - thick
            inn = [M[q] + o(a) * ri + [0, top, 0] for a in (a0, a1)]
            low = [M[q - 1] + o(a) * (r_[q - 1] - thick) for a in (a0, a1)]
            quad(s, [P[q][0], P[q][3], inn[1], inn[0]], [(0, 0), (.05, 0), (.05, .01), (0, .01)], c * [1.15, 1, 1, 1], np.array([0, 1., 0]))
            quad(s, [inn[0], inn[1], low[1], low[0]], [(u0, 0), (u0 + .05, 0), (u0 + .05, .1), (u0, .1)], c * [.62, 1, 1, 1], -o(am))


def hoop(s, m, r, y, wide=.034, thick=.006, lean=(0., 0.), n=18, slope=0., seed=0):
    """an iron band round something, with the two nails where its ends lie over each other"""
    m = m + up3(lean[0] * y, 0, lean[1] * y)
    turned(s, m, [(r - .004, y - wide / 2), (r + thick, y - wide / 2 + .001), (r + thick + slope * wide, y + wide / 2 - .001), (r - .004, y + wide / 2)], n, 0., False)


@small
@stands
def barrel(p, m, r=.30, h=.78, full='water', seed=0, open_=True, lean=(0, 0)):
    m = np.asarray(m, float)
    y = np.array([0, .22, .5, .78, 1.]) * h
    q = r * np.array([.84, .965, 1., .965, .85])
    n = max(11, int(r * 46))
    staves(p['wood'], m, q, y, n, seed, lean, open_=open_)
    for k, wide in ((.055, .040), (.26, .034), (.74, .034), (.945, .040)):
        hoop(p['iron'], m, np.interp(k * h, y, q), k * h, wide, .006, lean, seed=seed)
    if full == 'water':
        lid(p['iron:blue'], m + up3(lean[0] * h * .88, 0, lean[1] * h * .88), r * .90, h * .86, 14, seed)
    elif full:
        lid(p[full], m + up3(lean[0] * h, 0, lean[1] * h), r * .84, h - .035, 14, seed, .66)
    if m[1] < .4:
        p.stops.append([m, r + .04, None])                         # it stands under an eave: whoever climbed on it would have their head in the straw


@small
@stands
def bucket(p, m, r=.15, h=.26, seed=0, handle=True, stuff='wood', water=True):
    m = np.asarray(m, float)
    if stuff == 'wood':
        staves(p[stuff], m, [r * .78, r * .89, r], [0, h * .5, h], max(9, int(r * 72)), seed, thick=.014)
    else:
        turned(p[stuff], m, [(r * .78, 0), (r, h), (r * .92, h), (r * .80, h * .4)], 12, seed, False)
    for k in (.20, .74):
        hoop(p['iron'], m, r * (.78 + .22 * k), h * k, .020, .004, n=14, slope=.22 * r / h)
    if water:
        lid(p['iron:blue'], m, r * .88, h * .74, 12, seed)
    if handle:                                                       # it has fallen to one side
        a = np.linspace(0, np.pi, 9)
        c, s_ = np.cos(seed), np.sin(seed)
        e = np.stack([np.cos(a) * r * 1.03, h - .015 + 0 * a, np.sin(a) * r * 1.08], 1)
        e = np.stack([e[:, 0] * c - e[:, 2] * s_, e[:, 1] + .018 * np.sin(a), e[:, 0] * s_ + e[:, 2] * c], 1)
        tube(p['iron'], m + e, np.full(9, .0065), 4, 2., plain)
        for k in (0, -1):                                            # the ears it hangs in
            o = e[k] * [1, 0, 1] / np.linalg.norm(e[k] * [1, 0, 1])
            beam_box(p['iron'], m + e[k] - [0, .012, 0] - o * .004, [0, 1, 0], [-o[2], 0, o[0]], o, [.06, .034, .008])


@small
@stands
def basket(p, m, r=.26, h=.22, fill=None, seed=0, many=9, size=.085):
    """willow: a belly, a plaited rim that is thicker than the wall, and two ears to carry it"""
    m = np.asarray(m, float)
    g = np.random.default_rng(seed)
    turned(p['wicker'], m, [(r * .66, 0), (r * .80, h * .18), (r * .93, h * .52), (r * 1.0, h * .96), (r * .94, h * .97), (r * .86, h * .5)], 14, seed, False, .012, seed)
    n = 26
    a = 2 * np.pi * np.arange(n + 1) / n
    for ph in (0., np.pi):                                           # the rim: two strands round each other
        w = np.arange(n + 1) * 2 * np.pi * 7 / n + ph
        e = np.stack([np.cos(a) * (r * .985 + .010 * np.cos(w)), h + .010 * np.sin(w), -np.sin(a) * (r * .985 + .010 * np.cos(w))], 1)
        tube(p['wicker'], m + e, np.full(n + 1, .0125), 4, 2., lambda q, t, k, f=.92 + .16 * g.random(): np.tile(shade(f), (len(q), 1)))
    b0 = seed * 1.3
    for sd in (0, np.pi):
        t = np.linspace(-1, 1, 7)
        e = np.stack([np.cos(b0 + sd + t * .30) * r * (1.0 + .10 * (1 - t ** 2)), h + .068 * (1 - t ** 4) - .01, -np.sin(b0 + sd + t * .30) * r * (1.0 + .10 * (1 - t ** 2))], 1)
        tube(p['wicker'], m + e, np.full(7, .0105), 5, 2., plain)
    lid(p['wicker'], m, r * .88, h * .55, 14, seed, .4)
    if fill:
        heap(p, m + [0, h * .66, 0], r * .74, fill, many, size, seed)


# what grows, once round its own middle: [(radius, height)] for a size of 1, then how flat, stuff, ribs
GROWN = {'onion': ([(.14, .0), (.62, .10), (.97, .42), (.95, .72), (.60, 1.05), (.20, 1.24), (.09, 1.62)], 'plaster:onion', 0), 'apple': ([(.30, .04), (.74, .10), (1., .55), (.94, .98), (.60, 1.32), (.22, 1.30), (.06, 1.16)], 'plaster:red', 0),
         'turnip': ([(.02, -.35), (.16, .05), (.72, .30), (1., .72), (.88, 1.12), (.40, 1.34), (.16, 1.36)], 'plaster:mauve', 0), 'garlic': ([(.20, .0), (.78, .12), (.96, .45), (.70, .85), (.26, 1.20), (.10, 1.62)], 'plaster:cream', .10)}


def grown(p, m, s, kind, seed=0, lie=.5):
    """one onion, apple, turnip or head of garlic: round, a little crooked, leaning as it fell"""
    g = np.random.default_rng(seed)
    prof, stuff, ribs = GROWN[kind]
    n = 9 if s < .06 else 11
    a, q = g.random() * 6.283, g.normal() * lie
    up = unit(up3(np.sin(q) * np.cos(a), np.cos(q), np.sin(q) * np.sin(a)))
    path = [np.asarray(m, float) + up * s * (y - .6) for _, y in prof]
    k = 1 - ribs * (np.arange(n) % 2) + .05 * (g.random(n) - .5)
    tone_ = .80 + .34 * g.random()
    tube(p[stuff], path, np.array([r * s * k for r, _ in prof]), n, 2., lambda q, t, k: shade(tone_) * np.stack([.60 + .42 * np.clip(t * 1.5, 0, 1), 0 * t + 1, 0 * t + 1, 0 * t + 1], 1), .03, seed, close=True)
    if kind in ('apple', 'turnip'):                                  # its stalk
        e = path[-1] - up * s * .1
        tube(p['bark' if kind == 'apple' else 'moss'], [e, e + up * s * .42 + up3(.10, 0, .06) * s], [s * .07, s * .055], 3, 2., plain)


def loaf(p, m, s, seed=0, turn=None):
    """bread as the oven gives it: long or round, floured, with the cuts that opened"""
    g = np.random.default_rng(seed)
    t = g.random() * 3.14 if turn is None else turn
    d = up3(np.cos(t), 0, np.sin(t))
    long = 1.5 + .5 * g.random()
    k = np.linspace(-1, 1, 8)
    wide = np.sqrt(np.clip(1 - np.abs(k) ** 2.6, .03, 1))
    path = [np.asarray(m, float) + d * x * s * long + up3(0, .10 * s * (1 - x * x), 0) for x in k]
    flat = 1 - .28 * np.abs(np.sin(2 * np.pi * np.arange(9) / 9))
    tube(p['plaster:onion'], path, np.array([w * s * .92 * flat for w in wide]), 9, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)) * np.stack([.50 + .55 * np.clip((q[:, 1] - m[1]) / s, 0, 1), 0 * t + 1, 0 * t + 1, 0 * t + 1], 1), .02, seed, start=[0, 1, 0], close=True)
    for x in (-.5, 0., .5):
        e = np.asarray(m, float) + d * x * s * long + up3(0, s * .97, 0)
        c = unit(d * .5 + up3(-d[2], 0, d[0]))
        tube(p['plaster:cream'], [e - c * s * .42 - [0, .10 * s, 0], e, e + c * s * .42 - [0, .10 * s, 0]], [s * .02, s * .09, s * .02], 4, 2., plain)


@small
@stands
def heap(p, m, r, fill, many=9, size=.085, seed=0, long=None):
    """vegetables, each one a piece of its own. r: how far they lie from the middle, or half the length and half the width of a crate"""
    g = np.random.default_rng(seed + 9)
    rx, rz = (r, r) if np.ndim(r) == 0 else r
    for k in range(many):
        a, q = 2.4 * k + g.random(), np.sqrt((k + .5) / many)
        up = size * (.55 + 1.0 * (1 - q)) + size * .3 * g.random()
        x, z = (np.cos(a) * q * rx, np.sin(a) * q * rz) if np.ndim(r) == 0 else (g.uniform(-1, 1) * (rx - size), g.uniform(-1, 1) * (rz - size))
        at_ = np.asarray(m) + [x, up - size * .6, z]
        s = size * (.85 + .3 * g.random())
        n = seed * 10 + k
        if fill == 'cabbage':
            plants.cabbage(p, at_, size, n)
        elif fill == 'pumpkin':
            pumpkin(p, at_ - [0, s * .55, 0], s, n, g.normal() * .25)
        elif fill == 'bread':
            loaf(p, at_ - [0, s * .2, 0], s * .8, n)
        elif fill in GROWN:
            grown(p, at_, s, fill, n)
        else:                                                        # potatoes, short logs
            kind = {'potato': 'sack:onion', 'log': 'bark'}[fill]
            stone(p[kind], at_, np.array([s * 2, s * 1.4, s * 1.5]), n, .5, None, .0, 26 if fill == 'potato' else 14)


def pumpkin(p, m, r, seed=0, tip=0.):
    """ribs with deep furrows, the hollow above and below, and the stalk with its five edges, dry and bent. Small ones have fewer corners"""
    g = np.random.default_rng(seed)
    m = np.asarray(m, float)
    ribs = 8 if r < .13 else 10
    per = 2 if r < .13 else 4
    n = ribs * per
    a = np.arange(n) / per
    rib = (1 - (.13 if per > 2 else .10) * (1 - np.abs(np.sin(np.pi * a))) ** 1.4) * np.repeat(1 + .05 * g.normal(size=ribs), per)
    pts = [(.20, .10), (.52, .01), (.86, .14), (1., .44), (.95, .72), (.74, .94), (.42, 1.03), (.16, .93)] if r >= .13 else [(.30, .04), (.84, .16), (1., .48), (.80, .88), (.40, 1.02), (.14, .93)]
    deep = np.array([.35, .7, 1, 1, 1, 1, .9, .5, .3, .3])[:len(pts)]
    high = 1.22 + .22 * g.random()
    path = [m + up3(tip * (y - .4) * r, y * r * high, tip * .4 * y * r) for _, y in pts]
    table = np.array([[q * r * (1 - (1 - k) * e) for k in rib] for (q, _), e in zip(pts, deep)])
    f = np.append(np.clip((rib / rib.max() - .84) / .16, 0, 1), np.clip((rib[0] / rib.max() - .84) / .16, 0, 1))      # dark in the furrows
    f = np.tile(f, len(pts))
    tube(p['plaster:pumpkin'], path, table, n, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)) * np.stack([(.55 + .47 * np.clip(t * 1.5, 0, 1)) * (.68 + .36 * f), 0 * t, 0 * t, 0 * t], 1), .006, seed, start=[1, 0, 0], close=True)
    e = path[-1] - [0, .05 * r, 0]
    b = g.random() * 6.283
    o = up3(np.cos(b), 0, np.sin(b))
    star = np.array([1.25, .8] * 5)
    tube(p['bark'], [e, e + up3(0, .12, 0) * r, e + (up3(0, .30, 0) + o * .07) * r, e + (up3(0, .42, 0) + o * .22) * r], np.array([w * r * star for w in (.17, .095, .075, .095)]), 10, 2., lambda q, t, k: shade(1.1) * np.tile(ONE, (len(q), 1)), .04, seed, close=True)


@small
@stands
def pot(p, m, r=.15, h=.24, what=None, seed=0, stuff='clay', broken=False):
    m = np.asarray(m, float)
    turned(p[stuff], m, [(r * .60, 0), (r * .74, h * .22), (r * .92, h * .60), (r * .98, h * .84), (r * 1.08, h * .86), (r * 1.12, h * .93), (r * 1.08, h), (r * .95, h), (r * .88, h * .8)], 12, seed, False, .008 if not broken else .10, seed)
    lid(p['earth'], m, r * .90, h * .86, 9, seed, .7)
    if what:
        plants.clump(p['@'], what[0], m + [0, h * .84, 0], what[1], what[2], seed * .7, 2, seed, .5)


@small
@stands
def crate(p, m, size=(.70, .30, .46), turn=0., fill=None, many=9, big=.085, seed=0, tip=0.):
    """boards nailed together, open above. tip: leans back, so that one sees what is in it"""
    g = np.random.default_rng(seed)
    w, h, d = size
    c, s_ = np.cos(turn), np.sin(turn)
    ct, st = np.cos(tip), np.sin(tip)
    R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]]) @ np.array([[1, 0, 0], [0, ct, -st], [0, st, ct]])
    P = lambda x, y, z: np.asarray(m, float) + R @ np.array([x, y, z], float)
    for zz in (-d / 2, d / 2):                                       # two boards, one above the other, on each long side
        for k in range(2):
            beam_box(p['pale'], P(.01 * g.normal(), h * (k + .5) / 2, zz), R[:, 0], R[:, 1], R[:, 2], [w, h / 2 - .02, .022], shade(.78 + .2 * g.random()))
    for xx in (-w / 2 + .012, w / 2 - .012):
        beam_box(p['pale'], P(xx, h * .5, 0), R[:, 2], R[:, 1], R[:, 0], [d - .02, h - .03, .024], shade(.74))
    beam_box(p['pale'], P(0, .03, 0), R[:, 0], R[:, 1], R[:, 2], [w - .03, .02, d - .03], shade(.5))
    if fill:
        q = type(p)()
        heap(q, [0, h * .72, 0], (w / 2 - .02, d / 2 - .02), fill, many, big, seed)
        M = np.eye(4)
        M[:3, :3], M[:3, 3] = R, np.asarray(m, float)
        q.into(p, M)


def firewood(p, m, long=1.8, high=1.0, deep=.42, turn=0., seed=0, neat=True, face=1):
    """split logs against a wall, their ends to the front: a stack as its owner stacks. m: the middle of its lower edge at the wall"""
    g = np.random.default_rng(seed)
    c, s_ = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    P = lambda q: np.asarray(m, float) + np.asarray(q, float) @ R.T
    d = .165
    rows = int(high / (d * .88))
    for r in range(rows):
        n = int(long / d) - (r % 2)
        for k in range(n):
            x = -long / 2 + (k + .5 + .5 * (r % 2)) * long / int(long / d)
            y = (r + .5) * d * .88
            if not neat and (abs(x) / (long / 2)) ** 2 + (r / rows) ** 1.4 > .80 + .3 * g.random():
                continue
            sides = 6 if neat else int(g.integers(3, 6))
            a = g.random() * 6.28 + 2 * np.pi * np.arange(sides) / sides
            q = d * (.47 if neat else .52) * (1 + (0 if neat else .22) * g.normal(size=sides))
            f = deep + (.03 if neat else .14) * (g.random() - .5)
            e = np.stack([x + np.cos(a) * q, y + np.sin(a) * q, np.full(sides, f)], 1)
            b = e - [0, 0, .13]
            mid = np.array([x, y, f])
            uv = lambda v: [.27 + (v[0] - x) * 1.4, .27 + (v[1] - y) * 1.4]
            f0 = .72 + .28 * g.random()
            for i in range(sides):
                j = (i + 1) % sides
                p['end'].tris([[P(mid), P(e[i]), P(e[j])]], [[[.27, .27], uv(e[i]), uv(e[j])]], [np.tile(shade(f0), (3, 1))])
                if np.sin(a[i] + np.pi / sides) > -.6:
                    quad(p['bark'], [P(e[i]), P(b[i]), P(b[j]), P(e[j])], [[0, 0], [0, .06], [.05, .06], [.05, 0]], shade(.85), R @ (e[i] + e[j] - 2 * mid))
    slab(p['bark'], P([0, high * .44, deep * .42]), [long - .10, high * .86, deep * .84 - .10], turn, shade(.35))
    p.stops.append([P([-long / 2 + .15, .3, deep / 2]), P([long / 2 - .15, .3, deep / 2]), deep / 2 + .06])


@small
def bunch(p, m, kind, long=.42, seed=0):
    """something that hangs from a nail or a rafter to dry: m is the nail"""
    g = np.random.default_rng(seed)
    m = np.asarray(m, float)
    if kind == 'herb':
        a = g.random() * 3
        for k in range(2):
            d = np.array([np.cos(a + 1.5 * k), 0, np.sin(a + 1.5 * k)])
            plants.card(p['@'], plants.BUNCH, m - [0, long, 0] + np.array([-d[2], 0, d[0]]) * .02 * (-1) ** k, d * long * .27, [0, long, 0], .95, .8, .5)
        return
    if kind == 'candle':                                             # dipped in pairs over a stick
        for k in range(4):
            x = m + [(k - 1.5) * .085, 0, 0]
            for zz in (-.022, .022):
                turned(p['plaster:snow'], x + [0, -long * .85, zz], [(.004, 0), (.017, .02), (.014, long * .6), (.003, long * .85)], 4, 0, False)
        return
    post(p['cloth:brown'], m, m - [0, long, 0], .008, seed, 3)
    n = int(long / (.062 if kind != 'chilli' else .030))
    for k in range(n):
        y = .05 + (long - .05) * (k + .5) / n
        a = 2.4 * k + seed
        o = np.array([np.cos(a), 0, np.sin(a)])
        if kind == 'chilli':
            b = m - [0, y, 0] + o * .012
            tube(p['plaster:red'], [b, b + o * .055 - [0, .03, 0], b + o * .07 - [0, .13, 0]], [.018, .021, .005], 4, 2., plain)
        else:
            s = .056 * (1.15 - .3 * y / long)
            stone(p['clay:onion' if kind == 'onion' else 'plaster:mauve'], m - [0, y + .03, 0] + o * .046, np.array([2, 2.1, 2]) * s, seed * 20 + k, .5, None, 0., 7)


@small
def broom(p, foot, top, seed=0):
    """twigs bound to a stick, leaning"""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    d = unit(top - foot)
    post(p['pale'], foot + d * .30, top, .017, seed, 5)
    tube(p['reed'], [foot, foot + d * .20, foot + d * .40, foot + d * .46], [.12, .10, .045, .02], 7, 2., plain, .18, seed, start=[1, 0, 0])
    tube(p['cloth:red'], [foot + d * .37, foot + d * .41], [.052, .050], 7, 2., plain, 0., seed, start=[1, 0, 0])


@small
def ladder(p, a, b, wide=.40, rungs=8, gone=(), seed=3):
    """leans from a to b. Its rungs end between the poles, so nothing stands out beyond them. gone: rungs that broke"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    s_ = unit(np.cross(d, [0, 1, 0])) if abs(unit(d)[1]) < .98 else up3(1, 0, 0)
    for k in (-1, 1):
        post(p['pale'], a + s_ * wide / 2 * k, b + s_ * wide * .44 * k, .030, seed + k, 5)
    for i in range(rungs):
        t = (i + .7) / rungs
        m = a + d * t
        if i in gone:
            post(p['pale'], m - s_ * wide / 2, m - s_ * wide * .12 - [0, .05, 0], .017, i, 4)
            continue
        post(p['pale'], m - s_ * wide * .46, m + s_ * wide * .46, .018, seed + i, 4)


@small
@stands
def sack(p, m, r=.22, h=.50, seed=0, dye='', stuff='sack'):
    """full and tied: it sags on the ground, the neck is gathered in folds under a string, and the ears stand up"""
    m = np.asarray(m, float)
    g = np.random.default_rng(seed)
    n = 18
    lean = np.array([.12 * np.sin(seed), .1])
    prof = [(.72, 0), (1.03, .05), (1.10, .16), (1.05, .36), (.90, .58), (.62, .74), (.30, .82), (.23, .855), (.33, .90), (.46, .97)]
    a = np.arange(n) * 2 * np.pi / n
    lump = 1 + .05 * np.sin(2 * a + seed) + .035 * np.sin(3 * a + 2.1 * seed)
    fold = np.array([1., .80] * (n // 2)) * (1 + .10 * g.normal(size=n))
    k = np.interp([y for _, y in prof], [.45, .80], [0, 1])
    table = np.array([[q * r * (lump[i] * (1 - w) + fold[i] * w) for i in range(n)] for (q, _), w in zip(prof, k)])
    path = [m + up3(lean[0] * y * h, y * h, lean[1] * y * h) for _, y in prof]
    f = np.append(fold, fold[0]) / fold.max()
    dark = np.concatenate([(1 - w) + w * (.62 + .42 * f) for w in k])
    tube(p[stuff + dye], path, table, n, 2., lambda q, t, _: np.tile(ONE, (len(q), 1)) * np.stack([dark * (.54 + .28 * np.clip(t * 3, 0, 1)), 0 * t + 1, 0 * t + 1, 0 * t + 1], 1), .015, seed, start=[1, 0, 0])
    lid(p[stuff + dye], path[-1] - [0, .05 * h, 0], r * .34, 0, 9, seed, .35)
    e = path[-3]
    ring(p['reed'], e, r * .25, .010, 9, (lean[0], 1., lean[1]))
    ring(p['reed'], e + [0, .016, 0], r * .25, .009, 9, (lean[0], 1., lean[1]))


@small
@stands
def bench(p, a, b, high=.42, wide=.34, stuff='wood', under=False):
    """a thick board on two blocks"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = -np.arctan2(b[2] - a[2], b[0] - a[0])
    m, L = (a + b) / 2, np.hypot(b[0] - a[0], b[2] - a[2])
    slab(p[stuff], m + [0, high - .04, 0], [L, .08, wide], t)
    for k in (-1, 1):
        slab(p['field'], m + (b - a) * .36 * k + [0, high / 2 - .12, 0], [.26, high + .14, wide * .82], t, shade(.9))
    if under:                                                        # something hangs over it, so nobody climbs on it
        p.stops.extend([a + (b - a) * k, wide / 2 + .06, None] for k in np.linspace(.12, .88, max(2, int(np.linalg.norm(b - a) / .32))))
    else:
        p.stops.append([a + (b - a) * .10 + [0, high - .2, 0], b - (b - a) * .10 + [0, high - .2, 0], wide / 2 + .04])


@small
def cloth(p, m, side, wide, high, dye='', seed=0, folds=3, stuff='cloth', out=(0, 0, 1)):
    """hangs from its upper edge: m its middle, side: which way it is wide. Both faces"""
    g = np.random.default_rng(seed)
    side, out = unit(np.array(side, float)), np.array(out, float)
    n = folds * 2 + 1
    x = np.linspace(-.5, .5, n)
    P = []
    for k, y in enumerate((0., .5, 1.)):
        P.append([np.asarray(m) + side * wide * t * (1 - .06 * y) - [0, high * y * (1 - .05 * g.random()), 0] + out * .045 * (-1) ** i * (.3 + y) for i, t in enumerate(x)])
    P = np.array(P)
    from shapes import sheet
    c = np.tile(np.array([.8, .92, 1.])[:, None, None] * [1, 0, 0, 0], (1, n, 1))
    s = p[stuff + (':' + dye if dye else '')]
    sheet(s, P, out, c=c), sheet(s, P - out * .004, -out, c=c)


def fleece(p, m, side, wide, high, seed=0, out=(0, 0, 1)):
    """a sheep's coat over a pole: four corners where its legs were, nothing about it is straight"""
    from shapes import sheet
    g = np.random.default_rng(seed)
    side, out = unit(np.array(side, float)), np.array(out, float)
    x = np.linspace(-1, 1, 7)
    down = np.array([1.08, .84, .74, .80, .70, .86, 1.02])
    P = np.array([[np.asarray(m) + side * wide / 2 * t * f - [0, high * y * (1 if y < .9 else d), 0] + out * (.02 + .06 * y + .035 * g.normal()) for t, d in zip(x, down)] for y, f in ((0., .80), (.25, .98), (.55, .88), (.80, .94), (1., 1.12))])
    c = np.tile(np.array([.56, .72, .66, .74, .62])[:, None, None] * [1, 0, 0, 0], (1, 7, 1)) * (.86 + .2 * g.random((5, 7, 1)))
    sheet(p['fleece'], P, out, c=c), sheet(p['fleece'], P - out * .012, -out, c=c * .7)


def bracket(p, wall, reach=.85, drop=.0, stuff='iron'):
    """a bent iron arm out of a wall, its end curls up. Returns where something hangs"""
    wall = np.asarray(wall, float)
    pts = [wall, wall + [0, .10, reach * .35], wall + [0, .12, reach * .75], wall + [0, .03, reach], wall + [0, .02, reach + .09], wall + [0, .10, reach + .10]]
    tube(p[stuff], pts, [.026, .024, .021, .018, .015, .008], 5, 2., plain)
    turned_disc(p[stuff], wall + [0, 0, .012], .07)
    return wall + [0, .03 - .015, reach]


@small
def rope(p, a, b, sag=.1, r=.011, stuff='cloth:brown', n=7):
    t = np.linspace(0, 1, n)[:, None]
    a, b = np.asarray(a, float), np.asarray(b, float)
    tube(p[stuff], a + (b - a) * t - np.array([0, sag, 0]) * np.sin(np.pi * t), np.full(n, r), 3, 2., plain)


def tall(p, places, seed=0, high=1.7, kinds=(0, 1, 2)):
    """tall stalks full of flowers that stand against a wall"""
    g = np.random.default_rng(seed)
    for k, q in enumerate(places):
        _stalk(p, q, g, high, kinds[(k + seed) % len(kinds)])


@stands
def _stalk(p, q, g, high, kind):
    x, y, z = q
    h = high * (.8 + .4 * g.random())
    a = g.normal() * .5
    d = np.array([np.cos(a), 0, np.sin(a)])
    for j in range(2):                                              # two cards like an open book, no matter from where one looks
        e = np.array([np.cos(a + 1.2 * (2 * j - 1)), 0, np.sin(a + 1.2 * (2 * j - 1))])
        plants.card(p['@'], plants.HOLLY[kind], up3(x, y - .05, z) + d * .02 * (2 * j - 1), e * h * .115, [[0, 0, 0], [.02, h * .5, .02], [.05 * g.normal(), h, .06]], .45, 1.)


def climber_on(p, what, m, side, out, wide, high, seed=0):
    """something green on a flat wall. m: the middle of its upper edge, side: which way it is wide"""
    m, side = np.asarray(m, float), np.asarray(side, float)
    plants.climber(p['@'], what, lambda t, y: m + side * wide / 2 * t - [0, y, 0], out, wide, high, seed)
