"""What fills the land between the houses, harvest time: apple trees and field trees with round crowns, hedges, wheat in stooks, haycocks, flagstones before the shops, a
trough, handcarts, baskets, tools left where somebody works. Where it all stands: layout.json. How a tree is made: growing.py."""
import numpy as np

import plan as at
import growing
from craft import basket, crate, ladder, pumpkin, sack, turned
from kit import Shape, step, tube, unit
from shapes import ONE, beam, beam_box, post
from things import high, up3

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))


# ------------------------------------------------------------ trees, hedges, haycocks: made in growing.py, set down here
def set_down(p, crowns, kind, x, z, size=1., turn=0., stuff='bark', tall=1., sink=.0, lie=False):
    """crowns: a list that gets the leaves in the world's frame, they are pieces of their own. lie: it follows the ground under it"""
    d = growing.shape(kind)
    c, s = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    y0 = float(at.height([[x, z]], feet=False)[0]) - sink

    def go(v):
        v = v * [size, size * tall, size] @ R.T
        up = at.height(v[:, [0, 2]] + [x, z], feet=False) - sink if lie else y0
        return np.stack([v[:, 0] + x, v[:, 1] + up, v[:, 2] + z], 1)
    v = go(d['v'])
    col = np.stack([d['c'][:, 0], d['c'][:, 1], 0 * d['c'][:, 0], 0 * d['c'][:, 0]], 1)
    t = d['t'].reshape(-1)
    if 'uv' in d:
        uv = (d['uv'] * [1, size])[t]
        q = uv.reshape(-1, 3, 2)                                   # where the bark closes round the trunk
        wide = q[:, :, 0].max(1, keepdims=True) - q[:, :, 0] > .5 * np.ptp(d['uv'][:, 0])
        q[:, :, 0] += wide * np.ptp(d['uv'][:, 0])
    else:                                                          # laid on from the side each face looks to
        w = v[t].reshape(-1, 3, 3)
        a = np.abs(np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]))[:, None]
        uv = (np.where(a[..., 1:2] > np.maximum(a[..., :1], a[..., 2:3]), w[..., [0, 2]], np.where(a[..., :1] > a[..., 2:3], w[..., [2, 1]], w[..., [0, 1]])) / 2.).reshape(-1, 2)
    p[stuff].v.append(v[t]), p[stuff].u.append(uv), p[stuff].c.append(col[t])
    lv, _, luv, lc, lt = d['leaves']
    crowns.append((go(lv), luv, np.stack([lc[:, 0], lc[:, 1], 0 * lc[:, 0], 0 * lc[:, 0]], 1), lt))


def round_trees(p, crowns):
    g = np.random.default_rng(4)
    for kind, x, z, size, *turn in at.L['round_trees']:
        turn = np.radians(turn[0]) if turn else g.random() * 6.28
        set_down(p, crowns, kind, x, z, size, turn, sink=.05)
        r = dict(green_oak=.72, willow=.42).get(kind, .22 if kind.startswith('apple') else .42)
        p.stops.append([up3(x, 0, z), r * size, None])


def along(line, gap):
    c = at.curve(np.array(line, float), .1)
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    s = np.arange(gap / 2, L[-1], gap)
    pt = lambda x: np.stack([np.interp(x, L, c[:, 0]), np.interp(x, L, c[:, 1])], 1)
    e = unit(pt(s + .3) - pt(s - .3))
    return pt(s), np.arctan2(-e[:, 1], e[:, 0])


def hedges(p, crowns):
    g, bars = np.random.default_rng(8), []
    for line in at.L['hedges']:
        q, a = along(line, 2.85)
        for i in range(len(q)):
            if g.random() < .06 and 0 < i < len(q) - 1:            # a gap where sheep get through
                continue
            size = g.uniform(.88, 1.12)
            set_down(p, crowns, 'hedge%d' % g.choice(3, p=[.4, .25, .35]), *q[i], size, a[i] + (np.pi if g.random() < .5 else 0), 'moss:leaf', g.uniform(.85, 1.2), .08, True)
            e = np.array([np.cos(a[i]), -np.sin(a[i])]) * 1.15
            u, w = q[i] - e, q[i] + e
            bars.append([up3(u[0], high(*u) + .6, u[1]), up3(w[0], high(*w) + .6, w[1]), .55])
    return bars


# ------------------------------------------------------------ the harvest
def sheaf(p, crowns, foot, head, r, seed):
    """a bundle of wheat, tied a hand below its ears: bushy at both ends, slim where the band is"""
    g = np.random.default_rng(seed)
    foot, head = np.asarray(foot, float), np.asarray(head, float)
    d = head - foot
    long = np.linalg.norm(d)
    d = d / long
    side = unit(np.cross(d, [g.normal(), .1, g.normal()]))
    path = [foot + d * long * f for f in (0, .22, .50, .60, .72, .82)]
    rib = lambda k: k * r * (1 + .16 * g.normal(size=8))
    tube(p['reed'], path, np.array([rib(k) for k in (1.12, .98, .74, .70, .92, 1.16)]), 8, 1., lambda q, t, k: np.tile(ONE, (len(q), 1)) * np.stack([.40 + .50 * np.clip(t * 1.3, 0, 1), 0 * t, 0 * t, 0 * t], 1), .10, seed, start=side, close=True)
    b = foot + d * long * .585
    tube(p['straw'], [b - d * .035, b + d * .035], np.array([[r * .80] * 8] * 2), 8, 1., plain, .02, seed, start=side, close=False)
    out = unit(d * [1, 0, 1] + 1e-6)
    e = np.array([-out[2], 0, out[0]])
    x0, y0, x1, y1 = growing.BOX['ears'][0]
    v, u, c, t = [], [], [], []
    for i in range(3):                                             # the ears stand in rows behind each other, all the same way: never through each other
        m = foot + d * long * .62 + out * (i - 1) * r * .62
        w, h = r * g.uniform(2.1, 2.5), long * g.uniform(.46, .54)
        up = unit(d + out * (i - 1) * .22)
        v.append(np.stack([m - e * w, m + e * w, m + e * w + up * h, m - e * w + up * h]))
        u.append(np.array([[x0, y1], [x1, y1], [x1, y0], [x0, y0]]))
        c.append(np.array([[.62, 0, 0, 0]] * 2 + [[1., .35, 0, 0]] * 2))
        t.append(np.array([[0, 1, 2], [0, 2, 3]]) + 4 * i)
    crowns.append((np.concatenate(v), np.concatenate(u), np.concatenate(c), np.concatenate(t)))


def stook(p, crowns, x, z, turn, seed, pairs=3):
    """sheaves that lean together in pairs, a little row, so that the wind dries them"""
    g = np.random.default_rng(seed)
    c, s = np.cos(turn), np.sin(turn)
    P = lambda a, b: np.array([x + a * c + b * s, z - a * s + b * c])
    for i in range(pairs):
        a = (i - (pairs - 1) / 2) * .46
        for k in (-1, 1):
            f, h = P(a + g.normal(0, .04), k * .40), P(a * .86 + g.normal(0, .03), k * .10)
            sheaf(p, crowns, up3(f[0], high(*f) - .04, f[1]), up3(h[0], high(*h) + 1.12 + .08 * g.normal(), h[1]), .165, seed * 10 + 2 * i + (k > 0))
    e = P(-.4, 0), P(.4, 0)
    p.stops.append([up3(e[0][0], high(*e[0]) + .4, e[0][1]), up3(e[1][0], high(*e[1]) + .4, e[1][1]), .34])


def harvest(p, crowns):
    g = np.random.default_rng(21)
    for i, (x, z, turn) in enumerate(at.L['stooks']):
        stook(p, crowns, x, z, np.radians(turn) + g.normal(0, .12), 40 + i, 3 if i % 4 else 2)
    for i, (x, z, size) in enumerate(at.L['haycocks']):
        set_down(p, crowns, 'cock%d' % (i % 2), x, z, size, g.random() * 6.28, 'hay', g.uniform(.88, 1.02), .06, True)
        p.stops.append([up3(x, 0, z), .78 * size, high(x, z) + 1.3 * size])


def reeds(crowns):
    """clumps of reeds with brown heads where the brook runs slowly. Each clump is cards side by side, all turned the same way"""
    g = np.random.default_rng(33)
    s = np.arange(6., at.brook.s[-1] - 40, .8)
    n = at.N1.fbm(np.stack([s * .11, 0 * s + 3.3, 0 * s], 1), 1., 2)
    x0, y0, x1, y1 = growing.BOX['reeds'][0]
    for a in s[n > .53]:
        for side in (-1, 1):
            if g.random() < .30:
                continue
            q = at.brook.point(np.array([a + g.normal(0, .25)]), np.array([side * (at.L['brook']['half'] + g.uniform(-.25, .55))]))[0]
            u, b = at.on_bridge(np.array([q]))
            if abs(b[0]) < 5.2 or np.min(np.hypot(*(np.array([f[:2] for f in at.FORD]) - q).T)) < 2.6 or np.hypot(*(q - at.L['dip']['at'])) < 2.4 or np.hypot(*(q - at.HOUSES['butcher']['at'])) < 10.5:
                continue
            y, h, w = float(at.height([q], feet=False)[0]) - .10, g.uniform(1.0, 1.75), g.uniform(.42, .62)
            t = .5 + g.normal(0, .25)
            e = np.array([np.cos(t), 0, np.sin(t)]) * w
            m = up3(q[0], max(y, at.WET - .35), q[1])
            up = np.array([g.normal(0, .08), 1, g.normal(0, .08)]) * h
            c = np.array([[.55, 0, 0, 0]] * 2 + [[1., 1., 0, 0]] * 2)
            crowns.append((np.stack([m - e, m + e, m + e + up, m - e + up]), np.array([[x0, y1], [x1, y1], [x1, y0], [x0, y0]]), c, np.array([[0, 1, 2], [0, 2, 3]])))


# ------------------------------------------------------------ flagstones
def flags():
    """broad worn stones before the shops and round the oven: whole at the door, with grass between them further out, single ones at last"""
    import paving
    out = []
    for i, f in enumerate(at.L['flags']):
        m, half, turn = np.array(f['at']), np.array(f['half']), np.radians(f['turn'])
        d = np.array([np.cos(turn), -np.sin(turn)])
        class Mine:
            road, HALF, N1, N2, N3, lift = at.Line(m + d * np.linspace(-half[0] - 3, half[0] + 3, 9)[:, None], 4), half[1], at.N1, at.N2, at.N3, staticmethod(at.lift)
        paving.at = Mine
        s, g = Shape(), np.random.default_rng(300 + i)
        door = np.array(f['door'])
        for k, (q, mid) in enumerate(paving.cells(-half[0], half[0], .66, 310 + i)):
            w = paving.world(q)
            c = w.mean(0)
            edge = max(abs(mid[0]) / half[0], abs(mid[1]) / half[1])
            far = np.hypot(*(c - door)) / np.hypot(*half)
            lost = at.N2.fbm(np.array([[c[0] * .5, 7.3, c[1] * .5]]), 1., 2)[0] - .5
            if edge + .9 * lost > 1.0 or g.random() < .02 + .60 * step(.62, 1.25, .5 * edge + .55 * far + 1.1 * lost):
                continue
            if np.abs(at.road.at([c])[1][0]) < at.HALF + .22 or np.abs(at.lane.at([c])[1][0]) < .5 or at.solid(np.array([c]))[0] < .30:
                continue
            w = c + (w - c) * (1 - np.minimum(.045 / np.maximum(np.linalg.norm(w - c, axis=1), .1), .4))[:, None]
            y = at.height(w, feet=False)
            top = np.stack([w[:, 0], y.mean() + (y - y.mean()) * .8 + .022 + g.normal() * .007, w[:, 1]], 1)
            green = step(.5, 1., edge) * (g.random() < .7)
            paving.slab(s, top, top - [0, .09, 0], .04, 5000 + 1000 * i + k, .66 + .30 * g.random(), .35 * (g.random() < .10), .45 * green, np.zeros(len(q)))
        out.append(s)
    return out


# ------------------------------------------------------------ what people work with
def handcart(p, x, z, turn, load=None, seed=0):
    """two wheels, a box of boards, two shafts that rest on the ground"""
    g = np.random.default_rng(seed)
    y = high(x, z)
    c, s = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    tip = -.10                                                     # it lies on its shafts
    T = np.array([[np.cos(tip), -np.sin(tip), 0], [np.sin(tip), np.cos(tip), 0], [0, 0, 1]])
    P = lambda *q: up3(x, y + .42, z) + R @ (T @ np.array(q, float))
    ax = lambda v: R @ (T @ np.array(v, float))
    for k in (-1, 1):                                              # wheels: a rim, a hub and seven spokes (never four)
        m = up3(x, y + .42, z) + R @ np.array([0, 0, k * .56])
        a = np.arange(15) * 2 * np.pi / 14
        rim = np.stack([m + R @ np.array([np.cos(b) * .39, np.sin(b) * .39, 0]) for b in a])
        tube(p['wood'], rim, np.full(15, .042), 5, 2., plain, .0, seed)
        turned_hub = [m + R @ np.array([0, 0, q]) for q in (-.07, .07)]
        tube(p['beam'], turned_hub, [.075, .065], 7, 2., plain, close=True)
        for b in np.arange(7) * 2 * np.pi / 7 + g.random():
            beam(p['pale'], m, m + R @ np.array([np.cos(b) * .37, np.sin(b) * .37, 0]), .035, .03)
    beam(p['beam'], P(0, 0, -.50), P(0, 0, .50), .06)
    for i in range(4):                                             # floor
        beam_box(p['wood'], P(-.02, .13, -.33 + .22 * i), ax([1, 0, 0]), ax([0, 1, 0]), ax([0, 0, 1]), [1.34, .035, .205], ONE * [.8 + .2 * g.random(), 1, 1, 1])
    for k in (-1, 1):
        for j in (0, 1):
            beam_box(p['wood'], P(-.02 + .02 * g.normal(), .24 + .165 * j, k * .45), ax([1, 0, 0]), ax([0, 1, 0]), ax([0, 0, 1]), [1.36, .15, .032], ONE * [.78 + .22 * g.random(), 1, 1, 1])
        for q in (-.55, .52):
            beam(p['beam'], P(q, .08, k * .475), P(q, .50, k * .485), .05)
        beam(p['beam'], P(-.68, .09, k * .36), P(1.62, .02, k * .33), .065, .055)
    for q in (-.68, .64):
        beam_box(p['wood'], P(q, .30, 0), ax([1, 0, 0]), ax([0, 1, 0]), ax([0, 0, 1]), [.032, .27, .88])
    if load == 'pumpkin':
        for a, b, r in ((-.44, -.20, .20), (-.40, .22, .17), (.02, -.08, .23), (.02, .29, .14), (.40, .18, .18), (.36, -.24, .16)):
            pumpkin(p, P(a, .15, b), r, seed + int(50 * a), g.normal(0, .3))
    elif load == 'baskets':                                        # empty ones on their way back to the field: nothing near a shop may look like food one can't take
        for k, (a, b, r, up) in enumerate(((-.38, -.16, .21, 0), (-.38, -.15, .20, .08), (.04, .20, .22, 0), (.40, -.14, .18, 0))):
            basket(p, P(a, .15 + up, b), r, .22, None, seed + 7 * k)
    elif load == 'sacks':
        for a, b in ((-.40, -.18), (-.36, .24), (.06, .02), (.42, -.12)):
            sack(p, P(a, .14, b), .20, .46 + .06 * g.random(), seed + int(20 * a))
    elif load == 'hay':
        turned(p['hay'], P(0, .14, 0), [(.40, 0), (.55, .22), (.50, .48), (.30, .64)], 9, seed, True, .10, seed)
    e = P(-.55, .2, 0), P(.55, .2, 0)
    p.stops.append([e[0], e[1], .46])


def trough(p, x, z, turn):
    """hewn from one long stone, water to the brim, moss at its foot: horses and sheep drink here"""
    y = high(x, z)
    d, e = np.array([np.cos(turn), 0, -np.sin(turn)]), np.array([np.sin(turn), 0, np.cos(turn)])
    m = up3(x, y, z)
    for k in (-1, 1):
        beam_box(p['stone'], m + e * k * .33 + [0, .24, 0], d, [0, 1, 0], e, [1.9, .56, .13])
        beam_box(p['stone'], m + d * k * .89 + [0, .24, 0], d, [0, 1, 0], e, [.14, .56, .60])
    beam_box(p['stone'], m + [0, .05, 0], d, [0, 1, 0], e, [1.7, .10, .56])
    from things import runs
    runs(m - d * .82 + [0, .44, 0], m + d * .82 + [0, .44, 0], .54, .45, .0)
    p.stops.append([m - d * .62 + [0, .3, 0], m + d * .62 + [0, .3, 0], .38])


def round_bench(p, x, z, r, seed=0):
    """a bench round a trunk: nine boards on short posts, one is new"""
    g = np.random.default_rng(seed)
    a = np.arange(9) * 2 * np.pi / 9 + .3
    y = high(x, z)
    for i, b in enumerate(a):
        if i == 6:                                                 # here one gets to the trunk
            continue
        d, e = np.array([np.cos(b), 0, np.sin(b)]), np.array([-np.sin(b), 0, np.cos(b)])
        w = 2 * r * np.tan(np.pi / 9)
        beam_box(p['pale' if i == 2 else 'wood'], up3(x, y + .44, z) + d * r, e, [0, 1, 0], d, [w * .97, .055, .36], ONE * [.8 + .2 * g.random(), 1, 1, 1])
        q = up3(x, y, z) + d * r + e * w * .34
        post(p['bark'], q - [0, .2, 0], q + [0, .42, 0], .055, i, 6)
        if i in (0, 3, 5, 8):
            p.stops.append([up3(x, y + .30, z) + d * r - e * w * .3, up3(x, y + .30, z) + d * r + e * w * .3, .17])


def tool(p, foot, head, kind, seed=0):
    """a rake, a fork or a scythe that leans somewhere: foot on the ground, head up"""
    foot, head = np.asarray(foot, float), np.asarray(head, float)
    d = unit(head - foot)
    e = unit(np.cross(d, [0, 1, 0]) + 1e-6)
    f = np.cross(d, e)
    tube(p['pale'], [foot, (foot + head) / 2 + e * .02, head], [.017, .019, .017], 5, 2., plain, .0, seed)
    if kind == 'rake':                                             # its head lies down on the ground: seen from afar only a comb
        beam(p['pale'], foot - e * .30 + f * .02, foot + e * .30 + f * .02, .04, .035)
        for q in np.linspace(-.27, .27, 8):
            beam(p['pale'], foot + e * q, foot + e * q - f * .09 + d * -.02, .014)
    elif kind == 'fork':
        for q in (-.075, 0, .075):
            tube(p['iron'], [head - d * .06, head + e * q + d * .06, head + e * q * 1.05 + d * .32 + f * .05], [.011, .009, .005], 4, 2., plain)
    else:
        a = [head - d * .02, head + e * .30 - d * .02 + f * .03, head + e * .58 - d * .12 + f * .05]
        for u, w in zip(a[:-1], a[1:]):
            beam(p['iron'], u, w, .055, .010)
        for q in (.42, .72):
            beam(p['pale'], foot + (head - foot) * q, foot + (head - foot) * q + f * .14, .024)


def works(p):
    """work left lying: it tells what people do here"""
    L = at.L
    O = next(t for t in L['round_trees'] if t[0] == 'green_oak')
    round_bench(p, O[1], O[2], 1.42, 5)
    x, z, turn = L['green_trough']
    trough(p, x, z, np.radians(turn))
    for i, (x, z, turn, load) in enumerate(L['handcarts']):
        handcart(p, x, z, np.radians(turn), load, 60 + i)
    # apples are being picked: a ladder in one tree, baskets under it, a crate that is full
    A = [t for t in L['round_trees'] if t[0].startswith('apple')]
    x, z = A[L['picking']][1:3]
    a, b = np.array([x + 1.55, z + .7]), np.array([x + .45, z + .22])
    ladder(p, up3(a[0], high(*a), a[1]), up3(b[0], high(*b) + 2.5, b[1]), .38, 8)
    for i, (dx, dz, r) in enumerate(((1.7, -.35, .25), (2.15, .15, .22), (1.1, 1.75, .27))):
        q = (x + dx, z + dz)
        basket(p, up3(q[0], high(*q), q[1]), r, .22, 'apple' if i != 1 else None, 70 + i, 11, .05)
    q = (x + 2.5, z - .75)
    crate(p, up3(q[0], high(*q), q[1]), (.70, .30, .46), .5, 'apple', 14, .05, 75)
    p.stops.append([up3(q[0], 0, q[1]), .36, high(*q) + .3])
    g = np.random.default_rng(50)
    for _, x, z, size, *_ in A:                                    # windfalls
        for i in range(5):
            a, r = g.random() * 6.28, g.uniform(.5, 2.1) * size
            q = (x + np.cos(a) * r, z + np.sin(a) * r)
            if at.solid(np.array([q]))[0] > .2:
                turned(p['plaster:red' if g.random() < .7 else 'plaster:onion'], up3(q[0], high(*q) - .01, q[1]), [(.020, 0), (.044, .035), (.036, .072), (.008, .078)], 6, g.random())
    for x, z, dx, dz, tall, kind in L['tools']:
        tool(p, up3(x, high(x, z) + .02, z), up3(x + dx, high(x + dx, z + dz) + tall, z + dz), kind, int(x))
