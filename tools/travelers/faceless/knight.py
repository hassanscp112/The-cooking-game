"""The knight of the snail: so slow that a live one sits on his head. The helmet is a cooking pot with a slit sawn into it; the eyes sit deep
in the slit, the mouth is lit breathing holes. No upright bar, no keel, no long tabard: nothing on him may form a cross (Hassan's rule).
    python3 tools/travelers/faceless/knight.py game/assets/travelers/        -> knight.glb, knight.png"""
from dress import *  # noqa

CLOTH, CREAM, BRASS_ = hexc('#414731'), hexc('#a3906e'), hexc('#76592f')
POT = hexc('#55524d')

SNAIL = """
.......###.............
.....#######...........
...####....###......#..
..###...##...##..#..#..
..##..######..#..#..#..
.###.###..###.##.#..#..
.##..##....###.#.####..
.##..##.###.##.#.#####.
.##..##..##.##.#.#####.
.###.######.##.#.####..
.###..####..##.#.###...
..###......##.#.####...
..##################...
...#################...
...################....
.#################.....
#################......
"""


# ------------------------------------------------------------ the helm
ROWS = np.array([  # height, half width, front, back, edge in front. A pot upside down: its rim, its neck, its belly, its round bottom
    (121.8, 19.6, 19.6, 19.4, 0), (124.6, 19.2, 19.2, 19.0, 0), (127.2, 17.6, 17.8, 17.6, 0), (133.0, 18.2, 18.4, 18.2, 0), (141.6, 19.2, 19.2, 19.0, 0), (149.6, 19.4, 19.2, 19.2, 0),
    (157.5, 18.4, 18.0, 18.2, 0), (164.5, 15.4, 15.0, 15.4, 0), (169.4, 10.4, 10.0, 10.4, 0), (171.4, 5., 5., 5., 0), (171.8, .02, .02, .02, 0)])
SLIT = 4                                              # the ring the slit is sawn into
COLS = rad([-180, -156, -132, -108, -84, -62, -42, -21, 0, 21, 42, 62, 84, 108, 132, 156, 180])


def skin(a, y, off=0.):
    """a spot on the helm: angle and height"""
    r = [np.interp(y, ROWS[:, 0], ROWS[:, i]) for i in range(1, 5)]
    x, z = around(a, r[0] + off, r[1] + off, r[2] + off, 2.05, r[3])
    return np.stack(np.broadcast_arrays(x, y, z), -1)


def angle_at(x, y):
    a = np.linspace(-1.2, 1.2, 241)
    return np.interp(x, skin(a, np.full(241, float(y)))[:, 0], a)


def helm():
    P = np.array([skin(COLS, np.full(len(COLS), y)) for y in ROWS[:, 0]])
    P[6:8, 11:13] += (P[6:8, 11:13] * [1, 0, 1]) * -.09                                         # somebody hit it there once
    keep = np.ones((len(ROWS) - 1, len(COLS) - 1), bool)
    keep[SLIT, 5:11] = False                                                                    # one wide slit, nothing upright in it
    U, V = lengths(P)

    def paint(a):
        y = a['p'][:, 1]
        c = iron(a['u'], a['v'], a['p'], a['n'], POT, .45, 1., 122)
        c = over(c, hexc('#1d1a17'), step(158, 171, y + 7 * (noise(a['p'], .16) - .5)) * .55)     # black from many fires
        return np.where((np.abs(y - 126.2) < .6)[:, None], c * .6, c)
    return shell(P, weights(P[..., 0].size, helm=1.), paint, lambda q: q - V3(0, 146, 0), keep, deep=2.4, inner=.06, rim=.62, lit=.9, crease=40)


def strip(a0, a1, y0, y1, na, ny, off, paint):
    """a flat bar riveted on, following the helm"""
    A, Y = np.meshgrid(np.linspace(a0, a1, na), np.linspace(y1, y0, ny))
    P = np.array([skin(A[i], Y[i], off) for i in range(ny)])
    U, V = lengths(P)
    return cloth(P, U, V, weights(P[..., 0].size, helm=1.), paint, lambda q: q - V3(0, 148, 0), thick=off + .3, inside=0., crease=30)


def ears():
    """the two handles of the pot"""
    out = []
    for k in (-1, 1):
        t = np.linspace(rad(-80), rad(80), 7)
        P = np.stack([k * (17.6 + np.cos(t) * 5.4), 136.5 + np.sin(t) * 5.6, np.full(7, 1.0)], 1)
        out.append(cord(P, 1.35, 6, dict(helm=1.), lambda a: iron(a['u'], a['v'], a['p'], a['n'], POT * 1.1, .5, 4.), up=(0, 0, 1)))
    return out


def brow():
    """one band over the slit, bent down at its ends like a tired eyebrow"""
    A = np.linspace(rad(-76), rad(76), 11)
    drop = 1.6 * (np.abs(A) / rad(76)) ** 2.5
    P = np.array([skin(A, y - drop, 1.2) for y in (153.6, 149.7)])
    U, V = lengths(P)

    def paint(a):
        c = BRASS_ * (1 + (photo('iron', a['u'], a['v'], 40) - 1) * 1.2) * squares(a['u'], a['v'], 2.6, .10)
        return over(c, hexc('#3f3a22'), step(.5, .8, noise.fbm(a['p'] + 5, .14, 3)) * .5)
    return cloth(P, U, V, weights(P[..., 0].size, helm=1.), paint, lambda q: q - V3(0, 148, 0), thick=1.6, inside=0., crease=30)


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
    P = np.array([skin(COLS, np.full(len(COLS), y), -2.6) for y in (119., 131.5, 141.6, 149.6, 157.5, 164.0)] + [np.tile([[0., 167.5, 0]], (len(COLS), 1))])
    Q, t = grid(P, True, lambda q: q - V3(0, 146, 0))
    return Part(Q, t, np.zeros((len(Q), 2)), weights(len(Q), head=1.), None, shade=0.)


def snail():
    """sits on the flat top and looks where he looks, a little to the side"""
    O = V3(1.0, 170.9, .5)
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
def jerkin():
    """a short padded jerkin with a jagged hem; under it hangs his mail"""
    R = [(127, 12, 10), (122.5, 20, 13), (112, 23, 16), (101, 22.4, 16), (91.5, 20.4, 14.8), (86, 21.8, 16), (77, 24.2, 18.2), (68, 25.8, 19.6), (59, 26.6, 20.4), (50, 27.4, 21.2)]

    def paint(a):
        p = a['p']
        c = worn(woven(a['u'], a['v'], CLOTH, 'felt'), a, p, 0)
        k = (a['u'] / 5.2) % 1
        c = c * (1.10 - .30 * np.abs(k - .5) ** 2 * 4)[:, None]                                  # padded in upright rolls, without a seam between them
        on = picture_of(SNAIL, -p[:, 0], p[:, 1] - 105.0, 1.12) & (p[:, 2] < 0)
        c = np.where(on[:, None], woven(a['u'], a['v'], CREAM, 'linen', 40, .8) * (1 + .2 * a['fold'])[:, None], c)
        edge = 66.5 + 5.0 * np.abs(((a['u'] / 9.6) % 1) - .5) * 2                                  # jagged
        c = np.where((np.abs(p[:, 1] - edge - .6) < .6)[:, None], c * 1.35, c)
        return np.where((p[:, 1] < edge)[:, None], mail(a['u'], a['v'], p, a['n']) * np.where(p[:, 1] > edge - 1.6, .55, 1.)[:, None], c)
    return gown(R, paint, (0, .1, .2, .3, .1, .6, .9, 1.1, 1.3, 1.4), hem=.8)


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
    return leg_of(paint, r=(7.6, 8.2, 8.4, 8.2, 7.2), wrinkle=0., high=.60)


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
    finish('knight', [helm(), *ears(), brow(), holes(), dark(), snail(), collar(), jerkin(), girdle(), *two],
           dict(legs=1.06, trunk=1.05, wide=1.05, deep=1.0, arms=1.05, thick=1.06, shins=1.04, hands=1.08, feet=1.04), face())
