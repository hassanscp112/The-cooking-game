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


def turned(s, m, rings, sides=9, turn=0., close=True, rough=0., seed=0, lean=(0., 0.)):
    """a round thing that stands: rings = [(radius, height)] from its foot up"""
    g = np.random.default_rng(seed)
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
@small
@stands
def barrel(p, m, r=.30, h=.78, full='water', seed=0, open_=True, lean=(0, 0)):
    m = np.asarray(m, float)
    y = np.array([0, .18, .5, .82, 1.]) * h
    q = r * np.array([.84, .95, 1., .95, .85])
    turned(p['wood'], m, list(zip(q, y)) + ([(r * .76, h), (r * .74, h * .86)] if open_ else [(r * .80, h - .03)]), 10, seed, False, lean=lean)
    for k in (.14, .80):
        a = np.interp([k - .035, k + .035], y / h, q) + .012
        turned(p['iron'], m, [(a[0] - .01, (k - .036) * h), (a[0], (k - .035) * h), (a[1], (k + .035) * h), (a[1] - .012, (k + .036) * h)], 10, seed, False, lean=lean)
    if full == 'water':
        lid(p['iron:blue'], m, r * .78, h * .90, 10, seed)
    elif full:
        lid(p[full], m, r * .82, h - .03, 10, seed)
    if m[1] < .4:
        p.stops.append([m, r + .04, None])                         # it stands under an eave: whoever climbed on it would have their head in the straw


@small
@stands
def bucket(p, m, r=.15, h=.26, seed=0, handle=True, stuff='wood', water=True):
    m = np.asarray(m, float)
    turned(p[stuff], m, [(r * .78, 0), (r, h), (r * .86, h), (r * .80, h * .5)], 9, seed, False)
    turned(p['iron'], m, [(r * .93 - .01, h * .70), (r * .945 + .010, h * .70), (r * .965 + .010, h * .80), (r * .96 - .01, h * .80)], 9, seed, False)
    if water:
        lid(p['iron:blue'], m, r * .84, h * .72, 9, seed)
    if handle:                                                       # it has fallen to one side
        a = np.linspace(0, np.pi, 7)
        c, s_ = np.cos(seed), np.sin(seed)
        e = np.stack([np.cos(a) * r, h - .01 + 0 * a, np.sin(a) * r * 1.05], 1)
        e = np.stack([e[:, 0] * c - e[:, 2] * s_, e[:, 1] - .02 * np.sin(a), e[:, 0] * s_ + e[:, 2] * c], 1)
        tube(p['iron'], m + e, np.full(7, .009), 3, 2., plain)


@small
@stands
def basket(p, m, r=.26, h=.22, fill=None, seed=0, many=9, size=.085):
    m = np.asarray(m, float)
    turned(p['wicker'], m, [(r * .72, 0), (r * .90, h * .5), (r, h * .95), (r * 1.05, h), (r * .90, h * 1.02), (r * .82, h * .6)], 10, seed, False)
    lid(p['wicker'], m, r * .84, h * .55, 10, seed, .4)
    if fill:
        heap(p, m + [0, h * .62, 0], r * .72, fill, many, size, seed)


@small
@stands
def heap(p, m, r, fill, many=9, size=.085, seed=0, long=None):
    """vegetables, each one a piece of its own. r: how far they lie from the middle, or half the length and half the width of a crate"""
    g = np.random.default_rng(seed + 9)
    kind = {'pumpkin': 'plaster:pumpkin', 'onion': 'plaster:onion', 'apple': 'plaster:red', 'cabbage': 'moss:cabbage', 'turnip': 'plaster:mauve', 'garlic': 'plaster:cream', 'potato': 'sack:onion', 'log': 'bark', 'bread': 'plaster:onion'}[fill]
    rx, rz = (r, r) if np.ndim(r) == 0 else r
    for k in range(many):
        a, q = 2.4 * k + g.random(), np.sqrt((k + .5) / many)
        up = size * (.55 + 1.0 * (1 - q)) + size * .3 * g.random()
        x, z = (np.cos(a) * q * rx, np.sin(a) * q * rz) if np.ndim(r) == 0 else (g.uniform(-1, 1) * (rx - size), g.uniform(-1, 1) * (rz - size))
        at_ = np.asarray(m) + [x, up - size * .6, z]
        if fill == 'cabbage':
            plants.cabbage(p, at_, size, seed * 10 + k)
        else:
            s = size * (.85 + .3 * g.random())
            stone(p[kind], at_, np.array([s * 2, s * (1.7 if fill not in ('potato', 'bread') else 1.3), s * 2 * (1 if fill not in ('potato', 'bread') else .75)]), seed * 10 + k, .5, None, .0, 12)


def pumpkin(p, m, r, seed=0, tip=0.):
    """ribbed, a little flat, with its stalk"""
    g = np.random.default_rng(seed)
    m = np.asarray(m, float)
    n = 12
    rib = 1 - .10 * (np.arange(n) % 2)
    pts = [(.30, .02), (.78, .12), (1., .42), (.92, .78), (.55, 1.0), (.14, .96)]
    path = [m + up3(tip * (y - .4) * r, y * r * 1.35, 0) for _, y in pts]
    tube(p['plaster:pumpkin'], path, np.array([[q * r * k for k in rib] for q, _ in pts]), n, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)) * np.stack([.62 + .38 * np.clip(t * 1.6, 0, 1), 0 * t, 0 * t, 0 * t], 1) + 0, .03, seed, start=[1, 0, 0], close=True)
    a = path[-1] - [0, .03 * r, 0]
    tube(p['bark'], [a, a + up3(.05, .22, .02) * r * 1.5, a + up3(.22, .34, .10) * r * 1.4], [r * .13, r * .09, r * .10], 5, 2., plain, .1, seed, close=True)


@small
@stands
def pot(p, m, r=.15, h=.24, what=None, seed=0, stuff='clay', broken=False):
    m = np.asarray(m, float)
    turned(p[stuff], m, [(r * .62, 0), (r * .92, h * .55), (r * .98, h * .86), (r * 1.10, h * .88), (r * 1.10, h), (r * .92, h), (r * .88, h * .8)], 9, seed, False, .02 if not broken else .10, seed)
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
    m = np.asarray(m, float)
    turned(p[stuff + dye], m, [(r * .80, 0), (r * 1.05, h * .15), (r * 1.0, h * .45), (r * .80, h * .72), (r * .26, h * .86), (r * .36, h * .98), (r * .30, h)], 9, seed, True, .07, seed, (.12 * np.sin(seed), .1))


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
