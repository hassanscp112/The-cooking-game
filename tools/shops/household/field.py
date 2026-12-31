"""What belongs to field, stable and barn: rakes, forks, scythes, flails, spades, ropes, harness, wheels, hay and straw. One set for all houses.
    from household import field
    field.rake(b, foot, top, seed=3, face=(0, 0, 1))
b: a Bag (hand.py). A tool with a handle goes from `foot` (the end of its handle) to `top` (where its working end begins); `face` is the way its teeth, tines or blade look.
So whoever wants it to stand with its teeth up gives the floor as foot, and whoever hangs it head down gives the nail as foot. Returned is what turns a place of the tool into the room.
Handles are grown, not turned on a machine: a little bent, thick at the head, worn thin and dark where the hands go. Teeth are pegs, tines are round and pointed.
Look at them alone:  python -m household.alone field OUT.glb   (see show.py)
No crosses: nothing here has a bar across the middle of a shaft, a wheel has an odd number of spokes. Never lean two of them so that they cross each other."""
import math

import numpy as np

from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3

GREY, OILED, FRESH = 'grey', 'warm', 'end'                    # weathered wood, wood that hands have polished, wood just cut


# ------------------------------------------------------------ what they are made with
def keep(b, q):
    """the round parts of q stay round when the room is thinned (make.py, `fine`)"""
    b.round(set(np.unique(np.concatenate(q.s)).tolist()) - {0})


def along(foot, top, face=(0, 0, 1)):
    """the 4 x 4 matrix of something made along +y, its front +z: from foot towards top, front to face"""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    y = unit(top - foot)
    f = np.asarray(face, float)
    z = f - y * (f @ y)
    z = unit(z if np.linalg.norm(z) > 1e-3 else np.cross(y, [1, 0, .01]))
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = np.stack([np.cross(y, z), y, z], 1), foot
    return m


def stick(b, pts, rad, n=12, tile=GREY, seg=6, wob=.03, butt=(True, True), flat=1., up=None):
    """a round thing of wood or iron through these places, both ends rounded, not sawn off. rad: at each of the places"""
    pts = np.asarray(pts, float)
    p = b.bend(pts, seg) if len(pts) > 2 else pts[0] + (pts[1] - pts[0]) * np.linspace(0, 1, 5)[:, None]
    k = np.linspace(0, len(pts) - 1, len(p))
    r = np.interp(k, np.arange(len(pts)), np.broadcast_to(np.asarray(rad, float), (len(pts),)))
    for end in (0, 1):
        if butt[end]:
            a, c = (p[0], p[1]) if end == 0 else (p[-1], p[-2])
            o, q = unit(a - c), (r[0] if end == 0 else r[-1])
            more = [(a + o * q * .45, q * .86), (a + o * q * .72, q * .52)]
            if end == 0:
                p, r = np.concatenate([[m[0] for m in more[::-1]], p]), np.concatenate([[m[1] for m in more[::-1]], r])
            else:
                p, r = np.concatenate([p, [m[0] for m in more]]), np.concatenate([r, [m[1] for m in more]])
    return b.tube(p, r, n, tile, True, True, wob, flat, up=up)


def tine(b, pts, r, n=10, tile='iron', seg=5):
    """a tooth that ends in a point"""
    p = b.bend(np.asarray(pts, float), seg)
    t = np.linspace(0, 1, len(p))
    b.tube(p, r * np.clip((1 - t ** 2.2 * .55) * step(1.02, .86, t) ** .5, .12, 1), n, tile, True, True)


def handle(b, long, r=.017, seed=0, grips=(.30, .62), bow=.012, thick=1.18, n=12, tile=GREY, z=0.):
    """from zero up along +y. grips: how high the two hands hold it, as shares of its length: there it is thinner, dark and smooth"""
    g = np.random.default_rng(seed + 40)
    t = np.linspace(0, 1, 15)
    w = SOFT(np.stack([t * 2.1, 0 * t + seed * 1.7, 0 * t], 1), .9) * bow * 1.4
    pts = np.stack([w * np.sin(t * np.pi), t * long, z + bow * np.sin(t * np.pi) * (g.random() - .3)], 1)
    rr = r * (1 + (thick - 1) * t ** 2)
    near = np.zeros(len(t))
    for k in grips:
        near = np.maximum(near, np.exp(-((t - k) * long / .13) ** 2))
    q = Bag(seed + 1)
    stick(q, pts, rr * (1 - .14 * near), n, tile, 3, .018)
    if grips:
        q.soil(lambda p, f, k: (.92 * np.max([np.exp(-((p[:, 1] - h * long) / .17) ** 4) for h in grips], 0), None), OILED)
    b.take(q)
    return pts


def wedge(b, at, d, size, tile=FRESH):
    d = np.asarray(d, float)
    b.plank(np.asarray(at) - d * size[0] * .5, np.asarray(at) + d * size[0] * .5, size[1], size[2], UP if abs(unit(d)[1]) < .9 else (0, 0, 1), tile, 1, size[2] * .25, taper=.7)


def nail(b, at, out, r=.006, tile='iron', n=8):
    """a forged head, a low dome"""
    b.lathe([(r, 0), (r * .96, r * .35), (r * .55, r * .75), (.0006, r * .85)], n, at, tile, .05, axis=out)


def strap(b, path, wide, up, thick=.0045, tile='leather', seg=5, buckle=None, holes=0, stitched=False):
    """a band of leather through these places, its broad side towards `up` (one direction, or one for each place). buckle: how far along (0 to 1) one sits"""
    path = np.asarray(path, float)
    p = b.bend(path, seg) if len(path) > 2 else path[0] + (path[1] - path[0]) * np.linspace(0, 1, 4)[:, None]
    u = np.broadcast_to(np.asarray(up, float), path.shape)
    k = np.linspace(0, len(path) - 1, len(p))
    u = np.stack([np.interp(k, np.arange(len(path)), u[:, i]) for i in range(3)], 1)
    d = unit(np.gradient(p, axis=0))
    u = unit(u - np.sum(u * d, 1)[:, None] * d)
    s = np.cross(d, u)
    c = thick * .45
    prof = np.array([(-wide / 2, -thick / 2 + c * .6), (-wide / 2 + c, -thick / 2), (wide / 2 - c, -thick / 2), (wide / 2, -thick / 2 + c * .6), (wide / 2, thick / 2 - c * .6), (wide / 2 - c, thick / 2), (-wide / 2 + c, thick / 2), (-wide / 2, thick / 2 - c * .6), (-wide / 2, -thick / 2 + c * .6)])
    P = p[:, None] + s[:, None] * prof[None, :, :1] + u[:, None] * prof[None, :, 1:]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    b.grid(P, np.stack(np.meshgrid(run, L), -1) + b.r.random(2), tile, 0, flip=True)
    for e, turn in ((0, True), (len(p) - 1, False)):
        i = np.array([(0, j, j + 1) for j in range(1, 7)])
        b.tris(P[e][i if turn else i[:, ::-1]], prof[i if turn else i[:, ::-1]], tile)
    if stitched:                                               # a seam near each edge
        for j in range(1, len(p) - 1):
            for sg in (-1, 1):
                m = p[j] + s[j] * sg * (wide / 2 - .006) + u[j] * thick * .5
                b.tube([m - d[j] * .004, m, m + d[j] * .004], [.0008, .0014, .0008], 5, 'flour')
    if buckle is not None:
        j = int(np.clip(buckle * (len(p) - 1), 1, len(p) - 2))
        m = np.eye(4)
        m[:3, :3], m[:3, 3] = np.stack([s[j], d[j], u[j]], 1), p[j]
        q = Bag(3)
        w, h = wide * .5 + .006, wide * .42 + .004
        ring = [(-w, -h), (w, -h), (w * 1.02, 0), (w, h), (-w, h), (-w * 1.02, 0)]
        q.ring([v3(x, y, thick * .5 + .003) for (x, y), (x1, y1) in zip(ring, ring[1:] + ring[:1]) for x, y in ((x * .8 + x1 * .2, y * .8 + y1 * .2), (x * .2 + x1 * .8, y * .2 + y1 * .8))], .0032, 8, 'copper')
        q.tube([v3(0, -h, thick * .5 + .004), v3(0, 0, thick * .5 + .008), v3(0, h * 1.05, thick * .5 + .006)], .0022, 7, 'copper')
        b.take(q, m)
        for i in range(1, holes + 1):
            f = p[min(j + i, len(p) - 1)]
            b.lathe([(.003, 0), (.0006, .0004)], 7, f + u[j] * thick * .52, 'coal', 0, axis=u[j])
    return p


# ------------------------------------------------------------ rope
ROPE = [9, 5.]                                                   # corners round a rope, and rings in one turn of its strands. A place with many ropes, or one seen from afar, may ask for less


def rope(b, pts, r=.011, seed=0, seg=0, ends=(True, True), tile='rope', whipped=True):
    """a laid rope of three strands, twisted: one sees them wind round each other. pts: the places it goes through. seg: how finely the way between two of them is bent"""
    pts = np.asarray(pts, float)
    p = b.bend(pts, seg or 6) if len(pts) > 2 else pts
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    pitch = r * 8.5                                            # one strand comes round once in this length
    n = max(int(L[-1] / (pitch / ROPE[1])), 4)
    s = np.linspace(0, L[-1], n + 1)
    p = np.stack([np.interp(s, L, p[:, k]) for k in range(3)], 1)
    d = unit(np.gradient(p, axis=0))
    a = unit(np.cross(d[0], [1, 0, 0] if abs(d[0][0]) < .8 else [0, 0, 1]))
    m = ROPE[0]
    an = np.linspace(0, TAU, m + 1)
    lobe = np.array(([1.04, .90, .90] * 3 if m == 9 else [1.05, .86] * 3 if m == 6 else [1.] * m) + [1.]) * r             # three strands, two corners each in the groove between them
    lobe[-1] = lobe[0]
    P, U = [], []
    for i in range(n + 1):
        a = unit(a - (a @ d[i]) * d[i])
        c = np.cross(d[i], a)
        w = an + s[i] / pitch * TAU
        P.append(p[i] + (np.cos(w)[:, None] * a + np.sin(w)[:, None] * c) * lobe[:, None])
        U.append(np.stack([an / TAU * .10, 0 * an + s[i]], 1))
    b.grid(np.array(P), np.array(U) + b.r.random(2), tile, b.group())
    g = np.random.default_rng(seed + 9)
    for k, o, on in ((0, -d[0], ends[0]), (n, d[-1], ends[1])):
        if not on:
            continue
        if whipped:                                            # tied round with twine, and beyond that it frays
            y = p[k] - o * r * 2.2
            b.lathe([(r * 1.02, 0), (r * 1.16, r * .25), (r * 1.14, r * .8), (r * 1.18, r * 1.4), (r * 1.02, r * 1.7)], 10, y, 'flour', .02, axis=o)
        x = unit(np.cross(o, [.3, 1, .2]))
        z = np.cross(o, x)
        for j in range(7):
            t = j / 7 * TAU + g.random()
            q = x * math.cos(t) + z * math.sin(t)
            l = r * g.uniform(3., 5.5)
            b.tube([p[k] - o * r * .6 + q * r * .45, p[k] + o * l * .5 + q * r * .7, p[k] + o * l * .95 + q * r * g.uniform(.9, 1.9) - UP * r * .4], [r * .32, r * .26, r * .10], 5, tile)
    return p


def coil(b, at, r=.16, turns=6, thick=.011, seed=0):
    """a rope laid down on the floor in rings, its end lies loose beside it"""
    g = np.random.default_rng(seed)
    at = np.asarray(at, float)
    pts = []
    for k in range(int(turns * 12) + 1):
        a = k / 12 * TAU
        lay = int(k / 12)
        low = lay // 2                                         # two rings side by side, the next two on top of them
        q = r * (1 - .02 * low) - (lay % 2) * thick * 2.15 * (1 - .3 * math.cos(a * .5) ** 2) + .012 * math.sin(a * 2 + lay * 1.3) * (r / .16)
        pts.append(at + v3(math.cos(a) * q, thick * (1.0 + 1.85 * low) + .003 * g.random(), -math.sin(a) * q * .94))
    e, d = pts[-1], unit(pts[-1] - pts[-2])
    pts += [e + d * r * .45 - UP * (e[1] - at[1] - thick) * .5 + v3(.02, 0, .02), v3(e[0], at[1] + thick, e[2]) + d * r * 1.0 + v3(.05, 0, .05), v3(e[0], at[1] + thick, e[2]) + d * r * 1.5 + v3(.13, 0, .03)]
    rope(b, pts, thick, seed, 3)


def hank(b, peg, long=.42, turns=5, thick=.010, seed=0, face=(0, 0, 1)):
    """a rope that hangs over a peg in long rings, its end wound round them. peg: the middle of what it hangs on, face: out of the wall"""
    g = np.random.default_rng(seed)
    q, pts = Bag(seed), []
    n = 14
    for k in range(int(turns * n) + n // 2 + 1):
        a = k / n * TAU
        lay = k / n
        l = long * (1 + .10 * math.sin(int(lay) * 2.4 + seed))
        w = long * .20 * (1 + .12 * math.sin(int(lay) * 1.7))
        y = -l / 2 * (1 - math.cos(a))
        x = math.sin(a) * w * (.42 + .58 * math.sin((1 - math.cos(a)) / 2 * math.pi * .9))
        pts.append(v3(x + .004 * g.normal(), y + thick, (lay - turns / 2) * thick * 1.75))
    rope(q, pts, thick, seed, 2, (False, True))
    y0 = -long * .30                                            # its end goes round all of them, three times
    a = np.linspace(0, 3 * TAU, 34)
    w, d = long * .150, turns * thick * 1.05 + thick
    ring = np.stack([np.cos(a) * w, y0 - a / TAU * thick * 2.1, np.sin(a) * d], 1)
    rope(q, np.concatenate([ring, [ring[-1] + v3(.01, -.05, .03), ring[-1] + v3(.0, -.17, .035)]]), thick, seed + 1, 2, (False, True))
    m = np.eye(4)
    z = unit(np.asarray(face, float))
    m[:3, :3], m[:3, 3] = np.stack([np.cross(UP, z), UP, z], 1), peg
    b.take(q, m)


# ------------------------------------------------------------ tools with a handle
def rake(b, foot, top, seed=0, face=(0, 0, 1), wide=.70, teeth=13):
    """a hay rake. Its head is a bar of ash, each tooth a peg driven through it and pointed; two stays that were bent over steam hold it to the handle"""
    long = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 11)
    handle(q, long + .02, .0155, seed, (.20, .55), .015, 1.12)
    x = np.linspace(-1, 1, 7) * wide / 2
    sag = lambda u: -.018 * (np.asarray(u) / (wide / 2)) ** 2
    rows = []
    c = np.array([(-.5, -.32), (-.32, -.5), (.32, -.5), (.5, -.32), (.5, .32), (.32, .5), (-.32, .5), (-.5, .32), (-.5, -.32)])
    ends = np.concatenate([[x[0] - .010], x, [x[-1] + .010]])
    for i, u in enumerate(ends):
        f = (.72 if i in (0, len(ends) - 1) else 1.) * (1 - .16 * abs(u) / (wide / 2))
        rows.append(np.stack([np.full(9, u), long + sag(u) + c[:, 0] * .040 * f, c[:, 1] * .036 * f], 1))
    P = np.array(rows)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c * .04, axis=0), axis=1))])
    q.grid(P, np.stack(np.meshgrid(run, ends), -1) + q.r.random(2), GREY, 0)
    for e, turn in ((0, True), (len(ends) - 1, False)):
        i = np.array([(0, j, j + 1) for j in range(1, 7)])
        q.tris(P[e][i[:, ::-1] if turn else i], (c * .04)[i[:, ::-1] if turn else i], FRESH)
    for k in range(teeth):
        u = (k - (teeth - 1) / 2) * (wide - .05) / (teeth - 1)
        l = .092 + .010 * q.r.random()
        y, t = long + sag(u), .004 * (q.r.random() - .5)
        stick(q, [v3(u, y, -.024), v3(u, y, .02), v3(u + t, y + .002, l * .72), v3(u + t * 1.5, y + .003, l)], [.0072, .0078, .0066, .0030], 9, FRESH, 3, .03)
    for sg in (-1, 1):
        q.tube(q.bend([v3(sg * .008, long - .40, .006), v3(sg * .030, long - .30, .008), v3(sg * .100, long - .14, .006), v3(sg * .175, long - .012, .0)], 6), [.0055] * 19, 9, GREY)
    rope(q, [v3(math.cos(a) * .0225, long - .385 + a * .0011, math.sin(a) * .0235 + .004) for a in np.linspace(0, 4 * TAU, 44)], .0030, seed, 1, (False, False), whipped=False)
    m = along(foot, top, face)
    b.take(q, m)
    return m


def fork(b, foot, top, seed=0, face=(0, 0, 1), iron=False, tines=3, long=.42):
    """a hay fork. Of wood: a young ash that grew with its branches where one needs them, peeled, bent over steam. Of iron: forged, in a socket with two nails"""
    h = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 21)
    if iron:
        handle(q, h, .0165, seed, (.22, .58), .012, 1.10)
        q.lathe([(.0175, -.13), (.0215, -.125), (.0225, -.03), (.0205, .012), (.012, .030), (.001, .034)], 14, (0, h, 0), 'iron', .012)
        for y in (-.10, -.05):
            nail(q, (0, h + y, .0215), (0, 0, 1))
        tines = 2 if tines == 2 else 3
        for s in ((-1, 1) if tines == 2 else (-1, 0, 1)):
            w = .085
            tine(q, [v3(s * .004, h + .012, 0), v3(s * w * .62, h + .040, -.004), v3(s * w, h + .105, -.012), v3(s * w * 1.02, h + long * .55, -.022), v3(s * w * .96, h + long * .85, .004), v3(s * w * .92, h + long, .034)] if s else
                 [v3(0, h + .01, 0), v3(0, h + .10, -.012), v3(0, h + long * .55, -.022), v3(0, h + long * .85, .004), v3(0, h + long * 1.02, .036)], .0072)
    else:
        handle(q, h, .0165, seed, (.22, .58), .02, 1.28)
        q.lathe([(.0195, -.10), (.0225, -.05), (.027, .0), (.026, .035), (.014, .06)], 12, (0, h, 0), GREY, .03, smooth=True)      # the knot where it forks
        for k, s in enumerate((-1, 1) if tines == 2 else (-1, 0, 1)):
            w = .105 + .012 * q.r.random()
            z = .006 * q.r.normal()
            pts = [v3(s * .010, h - .02, 0), v3(s * w * .45, h + .07, z), v3(s * w * .92, h + .17, -.006), v3(s * w * 1.05, h + long * .68, -.012), v3(s * w * .98, h + long, .035)] if s else \
                [v3(0, h - .02, 0), v3(.004, h + .12, z), v3(-.004, h + long * .62, -.012), v3(.003, h + long * 1.05, .036)]
            p = q.bend(pts, 6)
            t = np.linspace(0, 1, len(p))
            q.tube(p, np.interp(t, [0, .2, .6, .92, 1], [.0165, .0135, .0105, .0062, .0030]), 11, GREY, wob=.03)
        for k in range(3):                                      # bound with a split root, so that it does not tear further
            a = np.linspace(0, TAU, 13)[:-1]
            q.ring(np.stack([np.cos(a) * .0245, 0 * a + h - .055 + k * .011, np.sin(a) * .0245], 1), .0052, 7, 'bark')
    m = along(foot, top, face)
    keep(b, q)
    b.take(q, m)
    return m


def blade(b, pts, wide, back, thick=.0016, tile='iron', edge='slab', bright=.10):
    """a blade: pts along its back, `wide` at each of them (metres, towards `back` turned round), a rib along the back, thin at the edge, and the edge whetted bright"""
    p = b.bend(np.asarray(pts, float), 8)
    t = np.linspace(0, 1, len(p))
    w = np.interp(t, np.linspace(0, 1, len(wide)), wide)
    d = unit(np.gradient(p, axis=0))
    n = unit(np.asarray(back, float))                           # out of the flat of the blade
    s = np.cross(n, d)                                          # from the back to the edge
    rib = np.minimum(w * .22, .0062)
    g = [(-.0, 1.0), (.0, -1.0)]
    rows = lambda x, h: p + s * x[:, None] + n * h[:, None]
    o = 0 * w
    line = [rows(o, rib * .55), rows(o + rib * .5, rib * .62), rows(rib * 1.3, o + thick), rows(w * .55, o + thick), rows(w * (1 - bright) - .002, o + thick * .8), rows(w, o),
            rows(w * (1 - bright) - .002, o - thick * .8), rows(w * .5, o - thick), rows(o + rib * .4, o - rib * .5), rows(o - rib * .2, o)]
    line.append(line[0])
    P = np.stack(line, 1)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    x = np.linalg.norm(np.diff(P, axis=1), axis=2)
    X = np.concatenate([0 * x[:, :1], np.cumsum(x, 1)], 1)
    U = np.stack([X, np.repeat(L[:, None], P.shape[1], 1)], -1)
    for k in range(P.shape[1] - 1):
        b.grid(P[:, k:k + 2], U[:, k:k + 2], edge if k in (4, 5) else tile, 0, flip=True)
    for e, turn in ((0, False), (len(p) - 1, True)):
        i = np.array([(0, j, j + 1) for j in range(1, P.shape[1] - 2)])
        b.tris(P[e][i[:, ::-1] if turn else i], U[e][i[:, ::-1] if turn else i], tile)
    return p


def scythe(b, foot, top, seed=0, face=(0, 0, 1), long=.78):
    """its wood swings like a snake, two grips stand out of it, and a long thin blade lies across its lower end. foot: the upper end of the wood, top: where the blade sits"""
    h = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 31)
    y = np.array([0, .16, .36, .58, .80, .97, 1.0]) * h
    z = np.array([.0, .030, .035, -.012, -.050, -.020, 0.]) * h * .8
    x = np.array([.0, .012, .0, -.014, -.006, .0, 0.])
    pts = np.stack([x, y, z], 1)
    stick(q, pts, [.0165, .0170, .0175, .0180, .0185, .0195, .0195], 13, GREY, 5, .02)
    for f, l in ((.30, .115), (.62, .125)):                     # the grips: turned, each on a loop round the wood
        m = np.array([np.interp(f * h, y, pts[:, k]) for k in range(3)])
        q.lathe([(.0205, -.013), (.0245, -.011), (.0250, .011), (.0205, .013)], 14, m, 'iron', .01, axis=(0, 1, .06))
        o = unit(v3(.25, .10, 1.))
        stick(q, [m + o * .016, m + o * .05, m + o * (l * .72), m + o * l], [.0105, .0125, .0150, .0130], 12, OILED, 4, .02)
    e = v3(0, h, 0)
    q.lathe([(.0205, -.055), (.0240, -.053), (.0240, -.018), (.0205, -.016)], 14, e, 'iron', .01)      # the ring with its wedge
    wedge(q, e + v3(.012, -.036, .021), (0, 1, 0), (.07, .016, .010))
    q.tube(q.bend([e + v3(.021, -.075, .004), e + v3(.024, -.01, .004), e + v3(.030, .012, .006), e + v3(.075, .022, .010)], 5), np.linspace(.0072, .0085, 16), 9, 'iron')
    t = np.linspace(0, 1, 7)
    a = np.stack([.055 + long * t, .030 - .105 * t ** 1.8, .012 + .035 * np.sin(t * np.pi * .9)], 1) + e
    blade(q, a, [.050, .068, .066, .060, .050, .034, .003], (0, .30, 1))
    m = along(foot, top, face)
    keep(b, q)
    b.take(q, m)
    return m


def sickle(b, at, turn=0., seed=0, face=(0, 0, 1), long=.30):
    """a small one for one hand. at: the end of its handle; it stands up from there, turned by `turn` in the plane that looks to `face`"""
    q = Bag(seed + 41)
    q.lathe([(.0105, 0), (.0150, .004), (.0165, .022), (.0125, .055), (.0145, .090), (.0130, .112), (.0095, .118)], 14, (0, 0, 0), OILED, .015)
    q.lathe([(.0100, .108), (.0122, .110), (.0122, .124), (.0085, .127)], 12, (0, 0, 0), 'copper', .01)
    a = np.linspace(-.30, 1.0, 9) * math.pi
    R = long * .5
    c = v3(R * .95, .16 + R * .75, 0)
    pts = np.stack([c[0] - np.cos(a) * R, c[1] + np.sin(a) * R * 1.02, 0 * a], 1)
    pts = np.concatenate([[v3(0, .118, 0)], pts[1:]])
    blade(q, pts[::-1], [.002, .016, .024, .028, .028, .026, .022, .015, .012], (0, 0, 1))
    c_, s = math.cos(turn), math.sin(turn)
    m = along((0, 0, 0), UP, face)
    m[:3, :3] = m[:3, :3] @ np.array([[c_, -s, 0], [s, c_, 0], [0, 0, 1]])
    m[:3, 3] = at
    keep(b, q)
    b.take(q, m)


def flail(b, peg, seed=0, face=(0, 0, 1), long=1.25, beater=.72):
    """two sticks and a piece of eel skin between them: one threshes with the short one. It hangs with its joint over a peg, both ends down side by side"""
    q = Bag(seed + 51)
    g = .030
    a = Bag(seed)
    handle(a, long, .0150, seed, (.12, .55), .012, 1.10)
    q.take(a, along((-g - .012, -long - .055, 0), (-g, -.055, 0)))
    y = beater
    stick(q, [v3(g + .016, -y - .05, .004), v3(g + .012, -y * .6, .0), v3(g + .004, -y * .3, .003), v3(g, -.055, 0)], [.0215, .0235, .0215, .0165], 13, OILED, 5, .03)
    for x, r in ((-g, .0170), (g, .0185)):                       # a cap of leather on each, tied round
        q.lathe([(r * 1.02, -.125), (r * 1.14, -.121), (r * 1.10, -.070), (r * 1.02, -.050), (r * .60, -.036), (.001, -.032)], 13, (x, 0, 0), 'leather', .02)
        for h in (-.112, -.098):
            k = np.linspace(0, TAU, 13)[:-1]
            q.ring(np.stack([x + np.cos(k) * r * 1.12, 0 * k + h, np.sin(k) * r * 1.12], 1), .0022, 6, 'flour')
    k = np.linspace(-.15 * math.pi, 1.15 * math.pi, 12)
    strap(q, np.stack([-np.cos(k) * g * .98, -.030 + np.sin(k) * .048, 0 * k], 1), .017, [v3(-math.cos(t), math.sin(t), 0) for t in k], .005, seg=2)
    m = np.eye(4)
    z = unit(np.asarray(face, float))
    m[:3, :3], m[:3, 3] = np.stack([np.cross(UP, z), UP, z], 1), np.asarray(peg, float)
    b.take(q, m)


def spade(b, foot, top, seed=0, face=(0, 0, 1), shod=True):
    """a wooden spade with an iron shoe round its blade, and a grip like a small T-less crutch: one round knob. top: where the blade begins"""
    h = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 61)
    handle(q, h + .03, .0175, seed, (.05, .55), .008, 1.25)
    q.lathe([(.016, -.028), (.026, -.018), (.030, .0), (.026, .016), (.0175, .030)], 14, (0, 0, 0), OILED, .02)
    w, l = .105, .30
    prof = lambda t: np.interp(t, [0, .10, .25, .8, .93, 1.], [.028, .080, w, w * .97, w * .80, w * .45])
    t = np.linspace(0, 1, 14)
    x = np.linspace(-1, 1, 9)
    for sg in (1, -1):
        P = np.stack([np.stack([x * prof(k), np.full(9, h + k * l), sg * (.013 * (1 - .75 * k) * (1 - .55 * np.abs(x) ** 3)) + .016 * x ** 2 * (1 - k * .3) + .010 * np.sin(k * 3.)], 1) for k in t])
        on = t > .52
        i = int(np.argmax(on))
        q.grid(P[:i + 1], P[:i + 1, :, :2], GREY, 1, flip=sg < 0)
        q.grid(P[i:] + [0, 0, sg * .0025], P[i:, :, :2], 'iron', 2, flip=sg < 0)
        q.grid(np.stack([P[i], P[i] + [0, 0, sg * .0025]]), np.stack([P[i, :, :2]] * 2), 'iron', 0, flip=sg < 0)
        if sg > 0:
            front = P
        else:
            for k in (0, -1):                                     # its narrow sides
                A, B = front[:, k], P[:, k]
                for a, e, tile in ((0, i + 1, GREY), (i, len(t), 'iron')):
                    q.grid(np.stack([A[a:e], B[a:e]], 1), np.stack([A[a:e, :2], A[a:e, :2] + [.02, 0]], 1), tile, 0, flip=k == 0)
            q.grid(np.stack([front[-1], P[-1]], 0), np.stack([front[-1][:, :2], front[-1][:, :2] + [0, .02]]), 'slab', 0)
    m = along(foot, top, face)
    b.take(q, m)
    return m


def hoe(b, foot, top, seed=0, face=(0, 0, 1)):
    """a broad blade of iron on a neck that is bent like a goose's"""
    h = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 71)
    handle(q, h, .0160, seed, (.25, .60), .012, 1.08)
    q.lathe([(.0170, -.11), (.0205, -.106), (.0215, .0), (.016, .012), (.001, .016)], 13, (0, h, 0), 'iron', .015)
    nail(q, (0, h - .06, .0205), (0, 0, 1))
    q.tube(q.bend([v3(0, h, 0), v3(0, h + .055, .010), v3(0, h + .075, .055), v3(0, h + .050, .100)], 5), np.linspace(.0095, .0070, 16), 10, 'iron')
    a = v3(0, h + .055, .100)
    x = np.linspace(-1, 1, 7)
    for sg in (1, -1):
        P = np.stack([np.stack([x * w, np.full(7, a[1]) - k * .13, a[2] + .012 * k + .010 * x ** 2 + sg * th], 1) for k, w, th in ((0, .045, .0032), (.12, .066, .0028), (.55, .078, .0022), (.9, .084, .0016), (1., .085, .0002))])
        q.grid(P[:4], P[:4, :, :2], 'iron', 0, flip=sg > 0), q.grid(P[3:], P[3:, :, :2], 'slab', 0, flip=sg > 0)
        if sg > 0:
            F = P
    for k in (0, -1):
        q.grid(np.stack([F[:, k], P[:, k]], 1), np.stack([F[:, k, :2], F[:, k, :2] + [.01, 0]], 1), 'iron', 0, flip=k == -1)
    q.grid(np.stack([F[0], P[0]]), np.stack([F[0, :, :2], F[0, :, :2] + [0, .01]]), 'iron', 0, flip=False)
    m = along(foot, top, face)
    b.take(q, m)
    return m


def hay_knife(b, at, turn=0., seed=0):
    """cuts hay out of the stack like bread: a heavy blade with a grip on top and one at its side. at: the point of its blade, it stands on it"""
    q = Bag(seed + 81)
    blade(q, [v3(-.055, .0, 0), v3(-.075, .14, 0), v3(-.078, .30, 0), v3(-.070, .46, 0)], [.012, .125, .150, .145], (0, 0, -1), .0022, bright=.09)
    q.tube(q.bend([v3(-.060, .44, 0), v3(-.050, .52, 0), v3(-.046, .60, 0)], 4), np.linspace(.0095, .0080, 9), 10, 'iron')
    stick(q, [v3(-.046, .585, 0), v3(-.046, .63, 0), v3(-.046, .70, 0), v3(-.046, .735, 0)], [.0145, .0170, .0165, .0175], 13, OILED, 4)
    q.tube(q.bend([v3(-.055, .425, 0), v3(-.105, .445, .004), v3(-.135, .455, .008)], 4), .0078, 9, 'iron')
    stick(q, [v3(-.130, .454, .008), v3(-.170, .462, .012), v3(-.245, .468, .020)], [.0135, .0160, .0150], 13, OILED, 4)
    b.take(q, place(at, turn))


def horn(b, at, seed=0, face=(0, 0, 1)):
    """a cow's horn with water and a whetstone in it, to hang on a belt or a nail. at: the nail"""
    q = Bag(seed + 91)
    p = q.bend([v3(.020, -.300, .035), v3(-.006, -.245, .020), v3(-.014, -.170, .006), v3(0, -.085, 0)], 6)
    t = np.linspace(0, 1, len(p))
    q.tube(p, np.interp(t, [0, .06, .5, 1.], [.005, .011, .028, .036]), 16, 'bark', wob=.02)
    q.soil(lambda p_, f, k: (.75 * step(-.28, -.10, p_[:, 1]), None), 'flour')
    q.lathe([(.0355, -.012), (.0385, -.010), (.0385, .008), (.0340, .010), (.0310, .002), (.0310, -.030), (.001, -.032)], 16, (0, -.078, 0), 'leather', .01)
    q.plank(v3(.006, -.12, .002), v3(.014, -.020, .006), .026, .015, (0, 0, 1), 'slab', 2, .004)
    for sg in (-1, 1):
        q.tube(q.bend([v3(sg * .036, -.078, 0), v3(sg * .030, -.040, .004), v3(sg * .006, .004, .002)], 5), .0026, 7, 'leather')
    m = np.eye(4)
    z = unit(np.asarray(face, float))
    m[:3, :3], m[:3, 3] = np.stack([np.cross(UP, z), UP, z], 1), np.asarray(at, float)
    b.take(q, m)


def ladder(b, foot, top, seed=0, wide=.42, rungs=9, face=(0, 0, 1)):
    """two halves of one split pole, their round sides outwards, and rungs through them, thick in the middle and worn there"""
    long = np.linalg.norm(np.asarray(top, float) - foot)
    q = Bag(seed + 101)
    for sg in (-1, 1):
        x = lambda y: sg * (wide / 2 + .018 - .035 * y / long)
        pts = [v3(x(y) + .007 * SOFT(v3(y, seed, sg), .6), y, .004 * SOFT(v3(y, seed + 3, sg), .5)) for y in np.linspace(0, long, 8)]
        p = q.bend(pts, 3)
        q.tube(p, np.linspace(.034, .027, len(p)), 12, GREY, wob=.02, flat=.86, up=(1, 0, 0))
    for k in range(rungs):
        y = long * (k + .65) / (rungs + .15)
        w = wide / 2 + .018 - .035 * y / long + .042
        r = Bag(seed + k)
        stick(r, [v3(-w, y, 0), v3(-w * .55, y - .002, 0), v3(0, y - .004 - .003 * r.r.random(), 0), v3(w * .55, y - .002, 0), v3(w, y, 0)], [.0110, .0150, .0165, .0150, .0110], 11, GREY, 3, .03)
        r.soil(lambda p, f, t: (.85 * np.exp(-(p[:, 0] / (wide * .30)) ** 4) * step(-.2, .5, f[:, 1]), None), OILED)
        q.take(r)
        for sg in (-1, 1):                                      # a small wedge keeps each from turning
            wedge(q, v3(sg * (w - .002), y, 0), (0, 0, 1), (.020, .004, .006))
    m = along(foot, top, face)
    keep(b, q)
    b.take(q, m)
    return m


def peg(b, at, out=(0, 0, 1), long=.13, r=.013, seed=0):
    """a wooden peg in a wall or a post, it points a little up"""
    o = unit(np.asarray(out, float) + UP * .22)
    at = np.asarray(at, float)
    stick(b, [at - o * .02, at + o * long * .5, at + o * long], [r, r * .92, r * 1.10], 11, OILED, 4, .03)
    return at + o * long * .62 + UP * r


# ------------------------------------------------------------ a wheel
def wheel(b, at, r=.55, axis=(1, 0, 0), spokes=11, seed=0, turn=0., axle=True, wide=.062, dish=.035, tyre=True):
    """a cart's wheel as a wheelwright makes it: a turned nave with two iron bands, spokes that are thick where they carry, felloes of bent ash side by side, an iron tyre with nails.
    at: its middle, axis: out of the cart. Always an odd number of spokes, so that no two make one line"""
    spokes += 1 - spokes % 2
    q = Bag(seed + 111)
    # the nave, along +y until everything is turned
    n = .105 * (r / .55) ** .5
    prof = [(n * .60, -.150), (n * .80, -.148), (n * .84, -.10), (n * 1.02, -.055), (n * 1.10, -.020), (n * 1.10, .020), (n * 1.0, .055), (n * .74, .105), (n * .66, .150), (n * .52, .152)]
    prof = [(x, y * (r / .55) ** .5) for x, y in prof]
    k = (r / .55) ** .5
    q.lathe(prof, 22, (0, 0, 0), 'wood', .006)
    for y0, y1, x0, x1 in ((-.142, -.108, .80, .85), (.108, .140, .735, .685), (-.052, -.040, 1.035, 1.06), (.040, .052, 1.05, 1.02)):
        q.lathe([(n * x0 - .003, y0 * k), (n * x0 + .0045, y0 * k + .001), (n * x1 + .0045, y1 * k - .001), (n * x1 - .003, y1 * k)], 22, (0, 0, 0), 'iron', .0)
    q.lathe([(.001, -.150 * k), (n * .60, -.150 * k)], 22, (0, 0, 0), 'end', 0)
    if axle:                                                   # the axle comes through, greased and black, and a pin keeps the wheel on it
        q.lathe([(n * .52, .152 * k), (n * .44, .152 * k)], 20, (0, 0, 0), 'coal', 0)
        q.lathe([(n * .42, .13 * k), (n * .41, .205 * k), (n * .36, .213 * k), (.001, .214 * k)], 16, (0, 0, 0), 'dark', .01)
        stick(q, [v3(-n * .62, .182 * k, 0), v3(0, .182 * k, 0), v3(n * .66, .182 * k, 0)], [.0065, .0065, .0085], 9, 'iron', 3, .0)
    else:
        q.lathe([(n * .52, .152 * k), (n * .40, .150 * k), (n * .36, .05 * k), (.001, .05 * k)], 18, (0, 0, 0), 'coal', 0)
    inner, outer = r - .085 * k, r - .012
    out = lambda t: dish * (t - .2)                               # how far the spokes lean outwards
    for i in range(spokes):
        a = TAU * i / spokes + turn
        d = v3(math.cos(a), 0, math.sin(a))
        s = v3(-math.sin(a), 0, math.cos(a))
        P = []
        an = np.linspace(0, TAU, 11)
        for t, w, h in ((.0, .017, .024), (.10, .019, .026), (.22, .0165, .0225), (.55, .0135, .0165), (.88, .0140, .0160), (.94, .0165, .0190), (1., .0165, .0190)):
            m = d * (n * 1.02 + (inner + .010 - n * 1.02) * t) + UP * out(t)
            sq = np.abs(np.cos(an)) ** .75 * np.sign(np.cos(an)), np.abs(np.sin(an)) ** .75 * np.sign(np.sin(an))
            f = k * (1 + .03 * q.r.normal())
            P.append(m + (s * sq[0][:, None] * w + UP * sq[1][:, None] * h) * f)
        P = np.array(P)
        L = np.linalg.norm(P[:, 0] - P[0, 0], axis=1)
        q.grid(P, np.stack(np.meshgrid(an / TAU * .13, L), -1) + q.r.random(2), GREY if i % 4 else 'wood', q.group(), flip=True)
    many = (spokes + 1) // 2                                     # felloes: two spokes in each, one in the last
    w = wide / 2
    c = .007
    cross = np.array([(inner + c, -w), (outer - .002, -w), (outer, -w + .002), (outer, w - .002), (outer - .002, w), (inner + c, w), (inner, w - c), (inner, -w + c), (inner + c, -w)])
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(cross, axis=0), axis=1))])
    y0 = out(1.)
    cuts = [TAU * (2 * i - .5) / spokes + turn for i in range(many)] + [TAU * (spokes - .5) / spokes + turn]
    for i in range(many):
        a0, a1 = cuts[i] + .0022 / r, cuts[i + 1] - .0022 / r
        a = np.linspace(a0, a1, max(int((a1 - a0) * 7), 3) + 1)
        P = np.stack([np.stack([np.cos(t) * cross[:, 0], y0 + cross[:, 1] * (1 + .02 * math.sin(i * 2.1)), np.sin(t) * cross[:, 0]], 1) for t in a])
        q.grid(P, np.stack(np.meshgrid(run, a * r), -1) + q.r.random(2), 'wood', 0)
        for e, turn_ in ((0, True), (len(a) - 1, False)):
            j = np.array([(0, h, h + 1) for h in range(1, 7)])
            q.tris(P[e][j[:, ::-1] if turn_ else j], cross[j[:, ::-1] if turn_ else j], 'end')
    if tyre:
        a = np.linspace(0, TAU, 45)
        cross = np.array([(outer + .0005, -w - .001), (r - .0015, -w - .002), (r, -w + .002), (r + .001, 0), (r, w - .002), (r - .0015, w + .002), (outer + .0005, w + .001)])
        P = np.stack([np.stack([np.cos(t) * cross[:, 0], y0 + cross[:, 1], np.sin(t) * cross[:, 0]], 1) for t in a])
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(cross, axis=0), axis=1))])
        q.grid(P, np.stack(np.meshgrid(run, a * r), -1), 'iron', 0)
        for i in range(many * 2):
            t = (cuts[i // 2] + (cuts[i // 2 + 1] - cuts[i // 2]) * (.14 if i % 2 == 0 else .86))
            nail(q, v3(math.cos(t) * r, y0 + .010 * (-1) ** i, math.sin(t) * r), v3(math.cos(t), 0, math.sin(t)), .0062, 'rust')
    y = unit(np.asarray(axis, float))
    x = unit(np.cross(y, UP)) if abs(y[1]) < .95 else v3(1, 0, 0)
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = np.stack([x, y, np.cross(x, y)], 1), np.asarray(at, float)
    keep(b, q)
    b.take(q, m)
    return m


# ------------------------------------------------------------ harness
def collar(b, at, seed=0, face=(0, 0, 1), high=.56, wide=.40, dye='wool'):
    """a draught horse's collar: a ring of leather stuffed with straw, thin above and fat below, lined with cloth; round it lie the hames, two bent woods with a knob and a ring for the
    trace. at: what its upper inner side hangs on"""
    q = Bag(seed + 121)
    n = 30
    a = np.linspace(0, TAU, n + 1)[:-1]
    f = (1 - np.cos(a)) / 2                                       # 0 above, 1 below
    x = np.sin(a) * wide / 2 * (.60 + .52 * np.sin(np.clip(f, 0, 1) * math.pi * .62) ** 1.2)
    y = -high * f
    p = np.stack([x, y, .035 * np.cos(a * 2) * (1 - f) + .02 * f], 1)
    thick = np.interp(f, [0, .25, .7, 1], [.034, .046, .070, .074])
    m = 16
    an = np.linspace(0, TAU, m + 1)
    d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    z = v3(0, 0, 1)
    rows, inn = [], []
    for i in list(range(n)) + [0]:
        o = unit(np.cross(d[i], z))
        o = o if o @ (p[i] - v3(0, -high * .52, 0)) > 0 else -o
        groove = 1 - .30 * np.exp(-((np.cos(an) - .72) / .20) ** 2) * (np.sin(an) > 0)      # where the hames lie
        fold = 1 + .018 * np.sin(i * 2.6 + an * 2)
        c = np.stack([np.cos(an) * thick[i] * 1.05, np.sin(an) * thick[i] * .92], 1) * (groove * fold)[:, None]
        rows.append(p[i] + o * c[:, :1] + z * c[:, 1:])
    P = np.array(rows)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.concatenate([p, p[:1]]), axis=0), axis=1))])
    U = np.stack(np.meshgrid(an / TAU * .36, L), -1)
    g = q.group()
    out = P[:, :, :]
    way = np.sum(np.cross(P[1, 1] - P[0, 0], P[1, 0] - P[0, 1]) * (P[0, 0] - p[0])) > 0
    for j in range(m):
        inside = m * .34 <= j < m * .66
        q.grid(out[:, j:j + 2], U[:, j:j + 2], 'sack' if inside else 'leather', g, flip=not way)
    for j in (int(m * .34) + 1, int(m * .66) + 1):                 # a thick seam where cloth and leather meet
        j = min(j, m)
        c = P[:-1, j] + (P[:-1, j] - p) * .03
        q.ring(c, .0042, 6, 'rope')
    for sg in (-1, 1):                                            # the hames
        t = np.linspace(.03, .90, 9)
        k = [int(round(v * n / 2)) for v in t]
        c = []
        for i in k:
            i = i if sg > 0 else (n - i) % n
            o = unit(np.cross(d[i], z))
            o = o if o @ (p[i] - v3(0, -high * .52, 0)) > 0 else -o
            c.append(p[i] + o * thick[i] * .84 + z * thick[i] * .72)
        c = np.array(c)
        top = [c[0] + v3(sg * .030, .115, .005), c[0] + v3(sg * .012, .055, .006)]
        line = np.concatenate([top, c])
        stick(q, line, np.interp(np.linspace(0, 1, len(line)), [0, .2, .55, 1], [.0095, .0125, .0170, .0110]), 12, 'wood', 4, .02)
        q.lathe([(.006, -.004), (.011, 0), (.0165, .010), (.0175, .020), (.012, .032), (.001, .036)], 14, top[0], 'copper', .01, axis=v3(sg * .15, 1, 0))
        for i, rr in ((5, .026), (8, .018)):                        # a staple with a ring in it
            e = c[i] + z * .017
            an_ = np.linspace(0, TAU, 15)[:-1]
            q.lathe([(.012, -.006), (.013, .0), (.009, .006), (.001, .008)], 12, e, 'iron', .0, axis=z)
            q.ring(np.stack([e[0] + np.cos(an_) * rr, e[1] - rr * .9 + np.sin(an_) * rr, 0 * an_ + e[2] + .006 + .004 * np.cos(an_)], 1), .0036, 8, 'iron')
    e = P[0].mean(0)
    strap(q, [v3(-.050, -.005, .052), v3(-.02, .030, .054), v3(.02, .030, .054), v3(.050, -.005, .052)], .022, (0, .5, 1), .004, buckle=.5)
    # a tuft of dyed wool at the bottom, against the evil weather
    for k in range(14):
        t = k / 14 * TAU
        s = v3(math.cos(t) * .012, -high - .070, .050 + math.sin(t) * .012)
        q.tube([s, s + v3(math.cos(t) * .008, -.03, math.sin(t) * .008), s + v3(math.cos(t) * .015 + .004 * q.r.normal(), -.085 - .012 * q.r.random(), math.sin(t) * .015)], [.0050, .0055, .0015], 6, dye)
    q.lathe([(.010, -.010), (.0165, -.004), (.0165, .004), (.008, .012)], 12, (0, -high - .070, .050), dye, .03)
    m4 = np.eye(4)
    zz = unit(np.asarray(face, float))
    m4[:3, :3], m4[:3, 3] = np.stack([np.cross(UP, zz), UP, zz], 1), np.asarray(at, float) - UP * .034
    keep(b, q)
    b.take(q, m4)


def bridle(b, at, seed=0, face=(0, 0, 1), reins=.55):
    """straps for a horse's head on a peg: brow band, cheek straps with buckles, the bit with its two rings, and long reins that hang in a loop. at: the peg"""
    q = Bag(seed + 131)
    g = np.random.default_rng(seed)
    z = v3(0, 0, 1)
    ring = {}
    for sg in (-1, 1):
        c = v3(sg * .085, -.46, .010 + .012 * sg)
        ring[sg] = c
        a = np.linspace(0, TAU, 19)[:-1]
        q.ring(np.stack([c[0] + np.cos(a) * .034, c[1] + np.sin(a) * .034, 0 * a + c[2]], 1), .0045, 9, 'iron')
        strap(q, [v3(sg * .004, .008, .0), v3(sg * .030, -.045, .006), v3(sg * .066, -.17, .010), v3(sg * .078, -.30, .010), c + v3(-sg * .002, .036, 0)], .020, [v3(sg * .3, .95, .1), v3(sg * .8, .5, .3), v3(sg * .4, 0, 1), z, z], .004, seg=5, buckle=.66, holes=3)
        strap(q, [v3(sg * .046, -.115, .011), v3(sg * .050, -.20, .020), v3(sg * .030, -.30, .030), v3(0, -.33, .034)], .013, z, .0035, seg=4)      # what goes under the throat
    strap(q, [v3(-.047, -.115, .012), v3(-.02, -.135, .026), v3(.02, -.135, .026), v3(.047, -.115, .012)], .024, z, .004, stitched=True)      # over the brow
    for x in (-.047, .047):
        q.lathe([(.017, 0), (.016, .004), (.009, .007), (.001, .008)], 16, (x, -.115, .016), 'copper', .0, axis=z)
    strap(q, [v3(-.076, -.36, .013), v3(-.03, -.385, .030), v3(.03, -.385, .030), v3(.076, -.36, .013)], .022, z, .004, stitched=True)          # and over the nose
    q.tube(q.bend([ring[-1], v3(-.03, -.468, .012), v3(0, -.462, .015), v3(.03, -.468, .014), ring[1]], 4), [.0048] * 4 + [.0058] * 9 + [.0048] * 4, 9, 'iron')
    l = reins
    strap(q, [ring[-1] + v3(0, -.032, .004), v3(-.110, -.56, .012), v3(-.105, -.46 - l * .8, .010), v3(-.02, -.46 - l * 1.02, .018), v3(.07, -.46 - l * .78, .022), v3(.106, -.58, .024), ring[1] + v3(0, -.032, .004)], .015,
          [v3(-1, 0, .3), v3(-1, 0, .2), v3(-1, -.4, .1), v3(0, -1, .1), v3(1, -.4, .1), v3(1, 0, .2), v3(1, 0, .3)], .0038, seg=7)
    m4 = np.eye(4)
    zz = unit(np.asarray(face, float))
    m4[:3, :3], m4[:3, 3] = np.stack([np.cross(UP, zz), UP, zz], 1), np.asarray(at, float)
    keep(b, q)
    b.take(q, m4)


# ------------------------------------------------------------ hay and straw
def strand(b, p, r, out, tile='straw', shade=None):
    """a flat strip along the points p, r wide to each side, its face to `out`: goes to the loose stalks (Bag.fluff), which the ink leaves alone"""
    q = b.fluff()
    p = np.asarray(p, float)
    r = np.broadcast_to(np.asarray(r, float), (len(p),))
    d = unit(np.gradient(p, axis=0))
    w = unit(np.cross(d, np.asarray(out, float) + 1e-4))
    f = q.r.uniform(.62, 1.12) if shade is None else shade
    u = q.r.random(2) * 2
    x = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    A, B = p - w * r[:, None], p + w * r[:, None]
    for k in range(len(p) - 1):
        c = np.array([A[k], B[k], B[k + 1], A[k], B[k + 1], A[k + 1]])
        v = np.array([(u[0], u[1] + x[k]), (u[0] + .004, u[1] + x[k]), (u[0] + .004, u[1] + x[k + 1]), (u[0], u[1] + x[k]), (u[0] + .004, u[1] + x[k + 1]), (u[0], u[1] + x[k + 1])])
        q.tris(c, v, tile, 0, np.tile([f / 2, 0.], (6, 1)))


def stalk(b, p, o, long, r=.0024, bow=.2, tile='straw', ear=False, out=UP):
    """one loose stalk from p along o, bent a little; ear: with its grain on the end. out: where one looks at it from"""
    o = unit(np.asarray(o, float))
    p = np.asarray(p, float)
    s = unit(np.cross(o, np.asarray(out, float) + v3(.01, .02, .03)))
    q = np.stack([p, p + o * long * .5 + s * bow * long * .25, p + o * long + s * bow * long * .05 - UP * abs(bow) * long * .10])
    strand(b, q, [r, r * .95, r * .45], out, tile)
    if ear:
        d = unit(q[2] - q[1])
        strand(b, [q[2], q[2] + d * .014, q[2] + d * .040, q[2] + d * .062], [r * .6, .0052, .0046, .0008], out, 'end', .9)
        for k in range(4):
            e = q[2] + d * (.018 + .010 * k)
            strand(b, [e, e + unit(d + s * (.35 if k % 2 else -.35)) * .055], [.0009, .0004], out, tile)


def litter(b, at, rx, rz=None, many=520, seed=0, high=0., long=(.08, .26), tile='straw', ears=.05):
    """loose stalks on a floor, thick in the middle and few at the rim. high: a function (x, z of the room) -> floor, or a number"""
    g = np.random.default_rng(seed + 5)
    rz = rz or rx
    at = np.asarray(at, float)
    for k in range(many):
        a, q = g.random() * TAU, g.random() ** .62
        x, z = at[0] + math.cos(a) * rx * q, at[2] + math.sin(a) * rz * q
        t = g.random() * TAU
        n = g.uniform(*long)
        y = max((high(x + math.cos(t) * n * f, z + math.sin(t) * n * f) if callable(high) else high) for f in (0, .5, 1)) + at[1]
        stalk(b, (x, y + .004 + .014 * (1 - q) * g.random(), z), (math.cos(t), .02 + .16 * g.random() ** 3, math.sin(t)), n, g.uniform(.0018, .0034), g.normal() * .35, tile, g.random() < ears)


def hay(b, at, rx, rz=None, high=.35, seed=0, stalks=None, tile='straw', lean=0., dent=None):
    """a heap of loose hay that slopes out into the floor: locks lying over each other, and stalks sticking out of it all over.
    dent: (x, z, how wide, how deep), where somebody has sat or slept"""
    rz = rz or rx
    g = np.random.default_rng(seed + 3)
    no = Noise(300 + seed, 16)
    at = np.asarray(at, float)
    n, m = 40, 16
    A, R = np.meshgrid(np.linspace(0, TAU, n + 1), np.linspace(0, 1, m + 1)[::-1])
    def rag(a):
        c = np.stack([np.cos(a), np.sin(a), 0 * a], -1)
        return 1 + .22 * no(c, .55) + .09 * no(c + 3, .16)
    def top(x, z, r):
        p = np.stack([x, 0 * x, z], -1)
        y = high * np.clip(1 - np.maximum(r, 0) ** 1.5, 0, 1) ** .9 * (1 + .45 * no(p, .26))
        y = y + (.055 * no(p + 7, .10) + .020 * no(p + 3, .045)) * step(1., .75, r) * min(1., high / .25) + lean * x * (1 - r)
        if dent:
            y = y - dent[3] * np.exp(-((x - dent[0]) ** 2 + (z - dent[1]) ** 2) / dent[2] ** 2)
        return np.maximum(y, .004) - .012 * step(.93, 1., r)
    def spot(a, q):
        k = q * float(rag(np.array(a)))
        x, z = math.cos(a) * k * rx, -math.sin(a) * k * rz
        return v3(x, float(top(np.array(x), np.array(z), np.array(min(q, 1.)))), z)
    k = rag(A)
    X, Z = np.cos(A) * R * rx * k, -np.sin(A) * R * rz * k
    P = np.stack([X, top(X, Z, R), Z], -1)
    s = np.concatenate([np.zeros((1, n + 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)])
    b.grid(P + at, np.stack([A / TAU * 3.2, s * 1.3], -1) + b.r.random(2), tile, b.group())
    area = rx * rz
    many = int(720 * area ** .5) if stalks is None else stalks
    for k in range(many):                                        # what lies on it, combed down by its own weight
        a, q = g.random() * TAU, g.random() ** .5 * 1.03
        a2, l = a + g.normal() * .55 / max(q, .3), g.uniform(.10, .26)
        p0, p2 = spot(a, q), spot(a2, min(q + l / max(rx, rz) * g.uniform(-.3, 1.), 1.12))
        a1 = (a + a2) / 2
        p1 = (p0 + p2) / 2
        p1[1] = max(p1[1], float(top(np.array(p1[0]), np.array(p1[2]), np.array(min(math.hypot(p1[0] / rx, p1[2] / rz), 1.)))))
        out = unit(v3(math.cos(a) * .7, .8, -math.sin(a) * .7))
        lift = .004 + .010 * g.random()
        r = g.uniform(.0016, .0034)
        strand(b, np.stack([p0, p1, p2]) + at + out * [[lift * .3], [lift], [lift * 1.5 + .02 * g.random() ** 4]], [r, r, r * .5], out, tile)
        if k % 3 == 0:                                           # and what sticks out
            t = g.random() * TAU
            o = v3(math.cos(t) * .7, .15 + .5 * g.random(), math.sin(t) * .7) + out * .5
            stalk(b, at + p0, o, g.uniform(.06, .19), g.uniform(.0014, .0026), g.normal() * .5, tile, g.random() < .05, unit(v3(math.cos(a), .4, -math.sin(a))))


def sheaf(b, at, high=.95, r=.13, seed=0, lean=(0., 0.), ears=True, tile='straw'):
    """a sheaf of ripe corn on its cut end, bound with a twist of its own straw. lean: how far its top is off, x and z"""
    g = np.random.default_rng(seed + 7)
    q = Bag(seed + 141)
    no = Noise(400 + seed, 16)
    band = .46 * high
    prof = [(r * 1.02, .0), (r * 1.05, .02), (r * .92, band * .55), (r * .70, band * .93), (r * .68, band * 1.02), (r * .86, band * 1.35), (r * .98, high * .74), (r * .72, high * .84), (r * .001, high * .88)]
    q.lathe(prof, 26, (0, 0, 0), tile, .0, shape=lambda A, H: 1 + .055 * np.sin(A * 13 + seed) + .10 * no(np.stack([np.cos(A), H * 2, np.sin(A)], -1), .5))
    for k in range(150):                                         # every one of them comes from below, goes through the band and leans out above
        a, w = g.random() * TAU, .35 + .7 * g.random() ** .6
        c, s = math.cos(a), math.sin(a)
        t = a + g.normal() * .25
        p = q.bend([v3(c * r * w * .72, band * 1.02, s * r * w * .72), v3(c * r * w * 1.08, high * .72, s * r * w * 1.08), v3(math.cos(t) * r * w * 1.5, high * g.uniform(.88, 1.04), math.sin(t) * r * w * 1.5)], 2)
        out = v3(c, .25, s)
        strand(q, p, np.linspace(.0024, .0018, len(p)), out, tile)
        d = unit(p[-1] - p[-2])
        if ears:
            e = p[-1]
            o = unit(d + v3(c, -.9, s) * .35)
            f = g.uniform(.75, 1.1)
            for z in (out, np.cross(o, out)):
                strand(q, [e - d * .004, e + o * .014, e + o * .042, e + o * .068 - UP * .004], [.002, .0062, .0052, .0010], z, 'end' if k % 3 == 0 else tile, f)
            for j in range(4):
                h = unit(o + v3(*g.normal(size=3)) * .22)
                strand(q, [e + o * (.012 * j + .01), e + o * (.012 * j + .01) + h * .075], [.0009, .0004], out, tile)
    for k in range(90):                                          # the skin of it is stalks too
        a = g.random() * TAU
        z = np.array([.01, .45, .93]) * band if k % 2 else np.array([1.06, 1.45, 1.8]) * band
        w = np.interp(z, [x[1] for x in prof], [x[0] for x in prof]) + .006
        t = a + np.linspace(0, g.normal() * .12, 3)
        strand(q, np.stack([np.cos(t) * w, z, np.sin(t) * w], 1), g.uniform(.0016, .0028), v3(math.cos(a), 0, math.sin(a)), tile)
    for k in range(46):                                          # cut ends below
        a = g.random() * TAU
        w = r * (.97 + .12 * g.random())
        q.tube([v3(math.cos(a) * w * .86, band * .5, math.sin(a) * w * .86), v3(math.cos(a) * w * 1.06, .002, math.sin(a) * w * 1.06)], .0028, 5, tile, caps=True)
    a = np.linspace(0, TAU, 17)[:-1]
    for d in (-.012, .012):
        rope(q, np.stack([np.cos(np.append(a, TAU)) * r * .74, band + d + .006 * np.sin(np.append(a, TAU) * 2 + d * 90), np.sin(np.append(a, TAU)) * r * .74], 1), .0085, seed, 2, (False, False), tile, False)
    rope(q, [v3(.02, band, r * .72), v3(.0, band + .012, r * .86), v3(-.03, band - .03, r * .90), v3(-.045, band - .10, r * .93)], .0080, seed, 4, (False, True), tile, False)
    m = np.eye(4)
    m[:3, 1] = v3(lean[0] / high, 1, lean[1] / high)
    m[:3, 3] = at
    b.take(q, m)


def bundle(b, at, size=(.80, .42, .46), turn=0., seed=0, tile='straw', tied=2):
    """hay for the road: pressed into a long bale by hand and tied round with rope. at: the middle of its underside. size: long, high, deep"""
    g = np.random.default_rng(seed + 13)
    q = Bag(seed + 151)
    no = Noise(500 + seed, 16)
    L, H, D = size
    t = np.linspace(-1, 1, 23)
    an = np.linspace(0, TAU, 29)
    where = [0.] if tied == 1 else [-.48, .48] if tied == 2 else [-.6, 0., .6]
    pinch = lambda s: 1 - .11 * np.max([np.exp(-((s - w) / .07) ** 2) for w in where], 0)
    sup = lambda v: np.sign(v) * np.abs(v) ** .55
    def ring(s):
        f = pinch(s) * (1 - np.clip((abs(s) - .84) / .16, 0, 1) ** 2 * .42)
        c = np.stack([np.zeros(29) + s * L / 2, sup(np.sin(an)) * H / 2 * f, sup(np.cos(an)) * D / 2 * f], 1)
        k = 1 + .10 * no(c * 1.0 + 5, .16) + .05 * no(c + 9, .06)
        c[:, 1:] *= k[:, None]
        c[:, 1] = np.maximum(c[:, 1], -H / 2 * .98)
        return c
    P = np.array([ring(s) for s in t]) + v3(0, H / 2, 0)
    x = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[11], axis=0), axis=1))])
    q.grid(P, np.stack(np.meshgrid(x, t * L / 2), -1), tile, q.group(), flip=True)
    for e, turn_ in ((0, True), (22, False)):
        c = P[e].mean(0) + v3(-.02 if e == 0 else .02, 0, 0)
        i = np.arange(28)
        tri = np.stack([np.repeat(c[None], 28, 0), P[e][i], P[e][i + 1]], 1)
        q.tris(tri if turn_ else tri[:, ::-1], (tri if turn_ else tri[:, ::-1])[:, :, 1:], tile)
    for k in range(420):
        i, j = g.integers(1, 21), g.integers(28)
        p = P[i, j]
        o = unit(p - v3(p[0] * .8, H / 2, 0))
        if p[1] < .02:
            continue
        stalk(q, p + o * .003, v3(g.normal(), g.normal() * .5, g.normal()) + o * (.55 if k % 3 == 0 else .12), g.uniform(.05, .16), g.uniform(.0016, .0030), g.normal() * .4, tile, False, o)
    for s in where:
        c = ring(s) + v3(0, H / 2, 0)
        c = c + unit(c - v3(s * L / 2, H / 2, 0)) * .004
        rope(q, c[::2], .0085, seed, 2, (False, False))
        k = v3(s * L / 2, H + .004, .03)
        rope(q, [k + v3(-.022, .0, .0), k + v3(-.005, .018, .008), k + v3(.018, .012, -.004), k + v3(.010, .004, .020), k + v3(-.012, .012, .024), k + v3(.02, .008, .07), k + v3(.03, -.004, .11)], .0085, seed + 2, 5, (False, True))
    b.take(q, place(at, turn))


SHOW = {                                                        # for show.py: one of each, on a floor of 1.6 x 1.6 m, its back to -z
    'rake': lambda b: rake(b, (.25, 0, .1), (-.05, 1.62, -.25), 1),
    'fork_wood': lambda b: fork(b, (.2, 0, .1), (0, 1.35, -.2), 2),
    'fork_iron': lambda b: fork(b, (.2, 0, .1), (0, 1.35, -.2), 3, iron=True),
    'scythe': lambda b: scythe(b, (.15, 1.72, -.2), (-.35, .16, .0), 4, (.0, .2, 1)),
    'sickle': lambda b: (sickle(b, (-.2, .02, 0), .25, 5), horn(b, (.25, .50, 0), 1)),
    'flail': lambda b: flail(b, peg(b, (0, 1.45, -.3)), 6),
    'spade': lambda b: (spade(b, (.25, 1.05, -.2), (.2, .32, 0), 7), hoe(b, (-.3, 0, 0), (-.2, 1.3, -.2), 8)),
    'hay_knife': lambda b: (hay_knife(b, (0, .0, 0), .3), coil(b, (.35, 0, .3), .16, 6)),
    'ropes': lambda b: (hank(b, peg(b, (-.25, 1.0, -.3)), .42, 5, .010, 1), coil(b, (.25, 0, .1), .17, 7, .012, 2), rope(b, [(-.6, .9, -.3), (-.3, .62, -.2), (.1, .55, -.1), (.55, .85, -.3)], .012)),
    'wheel': lambda b: wheel(b, (0, .55, 0), .55, (.25, .10, 1), 11, 3),
    'collar': lambda b: collar(b, peg(b, (0, 1.05, -.12)), 1),
    'bridle': lambda b: bridle(b, peg(b, (0, 1.25, -.1)), 1),
    'ladder': lambda b: ladder(b, (0, 0, .3), (0, 1.75, -.25), 1, rungs=5),
    'hay': lambda b: hay(b, (0, 0, 0), .62, .5, .38, 1),
    'litter': lambda b: litter(b, (0, 0, 0), .6, .5, seed=1),
    'sheaf': lambda b: (sheaf(b, (-.2, 0, 0), .95, .13, 1), sheaf(b, (.25, 0, -.1), .90, .12, 2, (-.14, .05))),
    'bundle': lambda b: bundle(b, (0, 0, 0), turn=.3, seed=1),
}
