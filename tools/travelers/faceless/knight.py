"""The knight of the snail: so slow that his crest is alive. A bucket helm; the eyes sit deep in the slit, the mouth is lit breathing holes.
    python3 tools/travelers/faceless/knight.py game/assets/travelers/        -> knight.glb, knight.png"""
from dress import *  # noqa

RED, CREAM, BRASS_ = hexc('#582d27'), hexc('#a3906e'), hexc('#76592f')

SNAIL = """
................##..##
................##..##
.................#..#.
.....######......#..#.
...##########....####.
..####....####..######
.####......####.######
.###..####..###.######
.###.##..##.###.#####.
.###.##..#..###.#####.
.###..##...####.#####.
.####.....####.#####..
..###########.######..
...#########.######...
.##################...
####################..
######################
"""


# ------------------------------------------------------------ the helm
ROWS = np.array([  # height, half width, front, back, edge in front
    (123.5, 17.6, 18.2, 17.6, 2.2), (131.5, 18.2, 18.3, 17.8, 2.4), (141.6, 18.5, 18.2, 18.0, 2.3), (149.6, 18.4, 17.8, 18.0, 2.0),
    (158.5, 18.0, 17.0, 17.6, 1.6), (168.5, 17.0, 15.6, 16.6, 1.0), (171.6, 15.2, 13.8, 14.8, .6), (173.0, 8., 7.5, 8., 0), (173.4, .02, .02, .02, 0)])
COLS = rad([-180, -150, -122, -96, -76, -58, -32, -6, 6, 32, 58, 76, 96, 122, 150, 180])


def skin(a, y, off=0.):
    """a spot on the helm: angle and height"""
    r = [np.interp(y, ROWS[:, 0], ROWS[:, i]) for i in range(1, 5)]
    x, z = around(a, r[0] + off, r[1] + off, r[2] + off, 2.5, r[3])
    return np.stack(np.broadcast_arrays(x, y, z), -1)


def angle_at(x, y):
    a = np.linspace(-1.2, 1.2, 241)
    return np.interp(x, skin(a, np.full(241, float(y)))[:, 0], a)


def helm():
    P = np.array([skin(COLS, np.full(len(COLS), y)) for y in ROWS[:, 0]])
    P[0, :, 1] -= 3.2 * np.clip(np.cos(COLS), 0, 1) ** 2                                       # comes down over the chin
    P[4:7, 10:12] += (P[4:7, 10:12] * [1, 0, 1]) * -.10                                         # somebody hit it there once
    P[5:7, 11, 1] -= 1.6
    keep = np.ones((len(ROWS) - 1, len(COLS) - 1), bool)
    keep[2, [5, 6, 8, 9]] = False                                                              # the slit, left and right of the nose
    U, V = lengths(P)

    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], IRON, .5, 1., 126)
        return np.where((np.abs(a['p'][:, 1] - 125) < .5)[:, None], c * .6, c)
    return shell(P, weights(P[..., 0].size, helm=1.), paint, lambda q: q - V3(0, 148, 0), keep, deep=2.4, inner=.06, rim=.62, lit=.9, crease=32)


def strip(a0, a1, y0, y1, na, ny, off, paint):
    """a flat bar riveted on, following the helm"""
    A, Y = np.meshgrid(np.linspace(a0, a1, na), np.linspace(y1, y0, ny))
    P = np.array([skin(A[i], Y[i], off) for i in range(ny)])
    U, V = lengths(P)
    return cloth(P, U, V, weights(P[..., 0].size, helm=1.), paint, lambda q: q - V3(0, 148, 0), thick=off + .3, inside=0., crease=30)


def bars():
    def paint(a, across='u'):
        c = BRASS_ * (1 + (photo('iron', a['u'], a['v'], 40) - 1) * 1.2) * squares(a['u'], a['v'], 2.6, .10)
        s, w_ = (a['v'], a['u']) if across == 'v' else (a['u'], a['v'])
        x, y = s % 6.5 - 3.25, w_ - (w_.max() + w_.min()) / 2
        c = np.where((np.hypot(x - .55, y - .55) < 1.0)[:, None], c * .5, c)                         # the shade of a rivet, then the rivet
        c = np.where((np.hypot(x, y) < .95)[:, None], c * 1.55, c)
        g = noise.fbm(a['p'] + 5, .14, 3)
        return over(c, hexc('#3f3a22'), step(.5, .8, g) * .5)
    down = lambda a: paint(a, 'v')
    return [strip(rad(-64), rad(64), 149.9, 153.6, 9, 2, .9, paint), strip(rad(-64), rad(64), 137.9, 141.4, 9, 2, .9, paint),
            strip(rad(-7.5), rad(7.5), 153.4, 170.5, 3, 4, .9, down), strip(rad(-5.5), rad(5.5), 141.2, 150.2, 3, 2, .9, down)]


CELL = .92
HOLES = [(c, r) for r in range(4) for c in range(7)]
MOUTH_Y = 135.2                                       # the uppermost row


def hole(c, r, off):
    x, y = (3 - c) * 3 * CELL, MOUTH_Y - r * 2.75
    a = angle_at(x, y)
    p = skin(a, y, off)
    e = .02
    n = np.cross(skin(a + e, y) - skin(a - e, y), skin(a, y + .3) - skin(a, y - .3))
    return p, unit(n if n[2] < 0 else -n)


def holes():
    h = [hole(c, r, .14) for c, r in HOLES if not (r == 3 and c in (0, 6))]
    return spots([p for p, _ in h], [n for _, n in h], 1.12, dict(helm=1.))


def face():
    """two pieces: the eyes just behind the slit, the mouth lying on the holes. Picture: 22 cells wide, eyes in rows 1..8, holes in 10..20"""
    xs = np.linspace(11, -11, 13)
    eyes = np.array([[skin(angle_at(x * 1.24, 146), y, -1.5) for x in xs] for y in (149.9, 141.3)])
    u = np.broadcast_to(np.linspace(0, 22, 13) / 22, (2, 13))
    v = np.array([[.3], [8.3]]) / 22 * np.ones((1, 13))
    ys = [MOUTH_Y + 2.75 / 2, MOUTH_Y - 1.4 * 2.75, MOUTH_Y - 3.5 * 2.75]
    mouth = np.array([[skin(angle_at(x * CELL, y), y, .30) for x in xs] for y in ys])
    vm = np.array([[9.5], [9.5 + 1.9 * 3], [21.5]]) / 22 * np.ones((1, 13))
    return [(eyes, np.stack([u, v], -1)), (mouth, np.stack([np.broadcast_to(u[:1], (3, 13)), vm], -1))]


def dark():
    """the same helm once more, black, just inside"""
    P = np.array([skin(COLS, np.full(len(COLS), y), -2.6) for y in (120., 131.5, 141.6, 149.6, 158.5, 168.5)] + [np.tile([[0., 169.5, 0]], (len(COLS), 1))])
    Q, t = grid(P, True, lambda q: q - V3(0, 146, 0))
    return Part(Q, t, np.zeros((len(Q), 2)), weights(len(Q), head=1.), None, shade=0.)


def snail():
    """sits on the flat top and looks where he looks, a little to the side"""
    O = V3(1.5, 173.2, .5)
    c, s = np.cos(rad(24)), np.sin(rad(24))
    X, Z = V3(c, 0, s), V3(-s, 0, c)                       # its own right, its own back

    def own(p):
        q = p - O
        return np.stack([q @ X, q[..., 1], q @ Z], -1)

    def foot(q):
        d = cone(q * [1, 1.5, 1], (0, 1.4, -8.5), (0, .6, 10.5), 3.1, 1.2)
        d = smin(d, cone(q, (0, 1.8, -7.0), (0, 6.6, -11.2), 2.5, 2.2), 1.6)
        for k in (-1, 1):
            d = smin(d, np.minimum(cone(q, (k * .9, 7.6, -11.4), (k * 2.3, 13.0, -13.0), .75, .62), sphere(q, (k * 2.35, 13.4, -13.1), 1.15)), .3)
        return np.maximum(d, -q[..., 1] - .5)

    def house(q):
        a = ellipsoid(q, (0, 8.4, 1.6), (4.6, 7.4, 7.6))
        b = ellipsoid(q, (0, 8.0, 2.0), (5.8, 3.6, 3.8))
        lip = ellipsoid(q, (0, 3.4, -3.0), (3.9, 3.4, 4.0))
        return smin(smin(a, b, 1.2), lip, 1.5)
    f = lambda p: np.minimum(foot(own(p)), house(own(p)))

    def paint(a):
        q = own(a['p'])
        u, v = flat(a['p'], a['n'])
        is_house = house(q) < foot(q)
        dz, dy = q[:, 2] - 2.0, q[:, 1] - 8.0
        r, t = np.hypot(dz, dy), np.arctan2(dy, dz)
        turn = (r / 3.0 - t / (2 * np.pi)) % 1
        sh = hexc('#8d6a3e') * (1 + (photo('horn', u, v, 24) - 1)) * squares(u, v, 1.6, .10)
        sh = np.where((turn < .30)[:, None], sh * [.50, .44, .42], sh)
        sh = np.where((np.abs(turn - .62) < .09)[:, None], sh * 1.3, sh)
        fo = hexc('#8c7f66') * (1 + (photo('leather', u, v, 16) - 1) * .8)
        return skinny(np.where(is_house[:, None], sh, fo), a['p'], a['n'])
    return solid_part(f, O + (-16, -1.5, -18), O + (16, 18, 16), .42, 330, 112, lambda v: weights(len(v), helm=1.), paint, crease=44)


# ------------------------------------------------------------ the rest of him
def surcoat():
    R = [(127, 12, 10), (122.5, 20, 13), (112, 23, 16), (101, 22.4, 16), (91.5, 20, 14.6), (86, 21.6, 16), (77, 24, 18), (66, 25.6, 19.6), (54.5, 27, 21), (45, 28.2, 22), (37, 29.4, 23)]

    def paint(a):
        c = woven(a['u'], a['v'], RED, 'felt')
        c = worn(c, a, a['p'], .7, 40)
        p = a['p']
        on = picture_of(SNAIL, -p[:, 0], p[:, 1] - 105.0, 1.12) & (p[:, 2] < 0)
        c = np.where(on[:, None], woven(a['u'], a['v'], CREAM, 'linen', 40, .8) * (1 + .2 * a['fold'])[:, None], c)
        d = p[:, 1] - 41.5
        return np.where((np.abs(d) < .8)[:, None], c * 1.35, c)
    return gown(R, paint, (0, .1, .2, .3, .1, .6, 1.0, 1.4, 1.7, 2.0, 2.2), hem=2.4)


def collar():
    """mail that hangs from the helm onto the shoulders"""
    t = np.linspace(0, 2 * np.pi, 21)
    rows = []
    for y, rx, rz in ((134, 13.5, 12.5), (128.5, 17.5, 15.0), (122.5, 24.0, 17.0), (117.5, 28.0, 18.6)):
        x, z = around(t + np.pi, rx, rz, rz, 2.1)
        rows.append(np.stack([x, y - (1.4 * np.cos(t * 10) if y < 118 else 0) + 0 * t, z + .5], 1))
    P = np.array(rows)
    U, V = lengths(P)
    x, y = np.abs(P[..., 0]).ravel(), P[..., 1].ravel()
    arm = step(14, 27, x) * step(127, 118, y) * .55
    r = P[..., 0].ravel() > 0
    w = weights(x.size, chest=(1 - arm) * .75, neck=(1 - arm) * .25, collar_R=arm * r, collar_L=arm * ~r)
    return by_trunk(cloth(P, U, V, w, lambda a: mail(a['u'], a['v'], a['p'], a['n']), lambda q: q * [1, 0, 1] + V3(0, 14, 0), closed=True, thick=.9))


def pauldron():
    """one round plate on each shoulder"""
    O = ARM + V3(1.5, -1.0, 0)
    ax = unit(V3(.62, .78, 0))
    X, Z = unit(np.cross(ax, (0, 0, 1))), V3(0, 0, 1)
    t = np.linspace(0, 2 * np.pi, 13)
    rows = [O + ax * h + (np.cos(t)[:, None] * X * 1.12 + np.sin(t)[:, None] * Z) * r for h, r in ((10.2, .02), (9.4, 5.2), (6.4, 9.2), (1.6, 11.4), (-1.6, 12.0))]
    P = np.array(rows)
    U, V = lengths(P)

    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], IRON, .55, 3.)
        h = (a['p'] - O) @ ax
        return np.where((np.abs(h - .6) < .5)[:, None], c * .55, np.where((h < 0)[:, None], c * 1.12, c))
    return cloth(P, U, V, weights(P[..., 0].size, arm_R=.72, collar_R=.28), paint, lambda q: q - O + ax * 3, closed=True, thick=1.0, inside=.15)


def mail_sleeve():
    return sleeve_of(lambda a: mail(a['u'], a['v'], a['p'], a['n']), r=(6.4, 7.8, 7.8, 7.5, 7.5, 7.4, 6.2, 4.6), wrinkle=.2, end=.92, cuff=False)


def plate(seed, low=None, base=IRON):
    def paint(a):
        u, v = flat(a['p'], a['n'])
        return iron(u, v, a['p'], a['n'], base, .5, seed, low)
    return paint


def gauntlet_hand():
    def paint(a):
        x, y, z = hand_space(a['p'])
        c = plate(5.)(a)
        for k in (10.4, 14.4, 18.0):
            c = np.where(((np.abs(x - k) < .5) & (z < 1.2))[:, None], c * .5, c)
        inside = z > 1.6
        return np.where(inside[:, None], hexc('#4a3424') * photo('leather', x, y, 24), c)
    return mitten(paint, fat=1.08)


def gauntlet_cuff():
    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], IRON, .4, 6.)
        x = hand_space(a['p'])[0]
        return np.where((np.abs(x + 13.6) < .55)[:, None], BRASS_ * 1.1, c)
    return bell(paint)


def greave():
    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], IRON, .5, 8., 18)
        y = a['p'][:, 1]
        c = np.where((np.abs(y - 37.5) < .5)[:, None], c * .5, c)
        back = a['p'][:, 2] > 3.5
        strap = back & ((np.abs(y - 31) < 1.4) | (np.abs(y - 21) < 1.4))
        return np.where(strap[:, None], BELT * 1.2, np.where((a['p'][:, 1] > 45)[:, None], mail(a['u'], a['v'], a['p'], a['n']), c))
    return leg_of(paint, r=(7.0, 7.6, 8.4, 8.2, 7.2), wrinkle=0., high=1.08)


def sabaton():
    def paint(a):
        p = a['p']
        c = plate(9., 8)(a)
        for z in (-1.5, -6.0, -10.5, -14.8):
            c = np.where(((np.abs(p[:, 2] - z - .12 * (p[:, 1] - 6)) < .5) & (p[:, 1] > 3.2) & (p[:, 1] < 16))[:, None], c * .5, c)
        return np.where((p[:, 1] < 3.3)[:, None], SOLE, c)
    return boot_of(paint)


def girdle():
    def paint(a):
        return leather(BELT * 1.2)(a)
    return belt_of(paint, 91, 20.6, 15.2)


if __name__ == '__main__':
    new_bone('helm', 'head', (0, 150, 0))                       # goes up a hand's width when he drinks; the dark under it stays
    gh, gc, sl, gr, sa, pa = gauntlet_hand(), gauntlet_cuff(), mail_sleeve(), greave(), sabaton(), pauldron()
    two = [x for q in (gh, gc, sl, gr, sa, pa) for x in (q, mirrored(q))]
    finish('knight', [helm(), *bars(), holes(), dark(), snail(), collar(), surcoat(), girdle(), *two],
           dict(legs=1.06, trunk=1.05, wide=1.05, deep=1.0, arms=1.05, thick=1.06, shins=1.04, hands=1.08, feet=1.04), face())
