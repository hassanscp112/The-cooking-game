"""The knight's squire wears his master's old armour. All of it is too big, one shoulder plate is lost, and the visor does not stay up.
    python3 tools/travelers/faceless/squire.py game/assets/travelers/        -> squire.glb, squire.png"""
from dress import *  # noqa
from knight import SNAIL, CREAM, RED

PIVOT = V3(0, 153.5, -1.0)
new_bone('visor', 'head', PIVOT)                    # a turn round X, up is positive; it is drawn open
OPEN = rad(74)

MUSTARD, HOSE = hexc('#61513a'), hexc('#4a3b35')

# ------------------------------------------------------------ the helmet
ROWS = np.array([(121.5, 18.6, 19.2, 19.0), (128, 18.4, 18.6, 18.6), (134.5, 18.8, 18.4, 18.8), (143, 19.2, 18.4, 19.0), (151, 19.0, 18.0, 18.8), (157.5, 18.0, 17.0, 18.2), (164.5, 14.6, 13.8, 15.4), (170.5, 8.6, 8.0, 10.0), (174.5, .02, .02, .02)])
COLS = rad([-180, -152, -126, -102, -80, -60, -44, -24, 0, 24, 44, 60, 80, 102, 126, 152, 180])


def skin(a, y, off=0.):
    r = [np.interp(y, ROWS[:, 0], ROWS[:, i]) for i in range(1, 4)]
    x, z = around(a, r[0] + off, r[1] + off, r[2] + off, 2.1)
    return np.stack(np.broadcast_arrays(x, y, z + np.clip(np.asarray(y) - 157, 0, 99) * .20), -1)


def bowl():
    """a pointed bowl with a square window for the face"""
    P = np.array([skin(COLS, np.full(len(COLS), y)) for y in ROWS[:, 0]])
    P[5, 6:11, 1] += [0, 1.6, 2.2, 1.6, 0]
    keep = np.ones((len(ROWS) - 1, len(COLS) - 1), bool)
    keep[2:5, 6:10] = False
    U, V = lengths(P)

    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], hexc('#66645e'), .5, 21., 124)
        p = a['p']
        ang = np.abs(np.arctan2(p[:, 0], -p[:, 2]))
        frame = (ang < rad(50)) & (np.abs(p[:, 1] - 146.5) < 14.5) & (ang > 0)
        k = (np.arctan2(p[:, 0], -p[:, 2]) * 19 / 5.2) % 1
        dots = (np.abs(p[:, 1] - 126) < .8) & (np.abs(k - .5) < .17)
        c = np.where(frame[:, None], c * 1.10, c)
        return np.where(dots[:, None], hexc('#8a6a36'), c)
    return shell(P, weights(P[..., 0].size, head=1.), paint, lambda q: q - V3(0, 146, 0), keep, deep=2.6, inner=.06, rim=.55, lit=.8, crease=34)


def visor():
    """a snout with slits and holes. Drawn shut, then turned up"""
    A = rad([-84, -62, -40, -18, 0, 18, 40, 62, 84])
    out = np.array([0, .8, 3.0, 8.5, 12.5, 8.5, 3.0, .8, 0])
    rows = []
    for y, f, o in ((158.6, .12, 1.7), (153.6, .22, 1.9), (149.0, .55, 2.0), (143.6, 1.0, 2.0), (138.0, .70, 1.9), (133.6, .30, 1.7)):
        p = skin(A, np.full(len(A), min(y, 156.)), o)
        p[:, 1] = y - 1.6 * f * (out / 12.5)
        p[:, 2] -= out * f
        rows.append(p)
    P = np.array(rows)
    P[:, [0, -1], 1] = PIVOT[1] + (P[:, [0, -1], 1] - PIVOT[1]) * .45
    c, s = np.cos(OPEN), np.sin(OPEN)
    U, V = lengths(P)
    Q = P - PIVOT
    P2 = np.stack([Q[..., 0], Q[..., 1] * c - Q[..., 2] * s, Q[..., 1] * s + Q[..., 2] * c], -1) + PIVOT

    def paint(a):
        q = a['p'] - PIVOT
        y, z = q[:, 1] * c + q[:, 2] * s + PIVOT[1], -q[:, 1] * s + q[:, 2] * c + PIVOT[2]
        x = a['p'][:, 0]
        k = iron(a['u'], a['v'], a['p'], a['n'], hexc('#706d66'), .55, 23.)
        slit = (np.abs(y - 151.2) < 1.0) & (np.abs(x) > 2.0) & (np.abs(x) < 13.5)
        hx, hy = (x + 40) % 3.1 - 1.55, (y + 1.2) % 3.0 - 1.5
        hole = (np.hypot(hx, hy) < .85) & (np.abs(x) < 8.5) & (np.abs(x) > 1.2) & (y < 145.5) & (y > 137.0)
        k = np.where((slit | hole)[:, None], [.004, .004, .004], k)
        return np.where((np.abs(x) < .5)[:, None], k * 1.35, k)
    mid = np.stack([np.zeros(P2.shape[:2]), np.zeros(P2.shape[:2]), np.zeros(P2.shape[:2])], -1)
    return cloth(P2, U, V, weights(P2[..., 0].size, visor=1.), paint, lambda q: q - V3(0, 148, 6), thick=.9, inside=.14, crease=40)


def bolts():
    out = []
    for s in (-1, 1):
        O = V3(s * 20.6, PIVOT[1], PIVOT[2])
        out.append(cord([O - (s * 1.4, 0, 0), O + (s * .9, 0, 0), O + (s * 1.5, 0, 0)], [2.7, 2.6, 1.4], 7, dict(head=1.), lambda a: iron(a['u'], a['v'], a['p'], a['n'], hexc('#8a6a36'), .3, 3.)))
    return out


def dark():
    a = np.linspace(-np.pi, np.pi, 15)
    P = np.array([skin(a, np.full(15, y), -3.0) for y in (118.5, 134.5, 143, 151, 157.5, 163)] + [np.tile([[0., 167., 2.]], (15, 1))])
    Q, t = grid(P, True, lambda q: q - V3(0, 144, 0))
    return Part(Q, t, np.zeros((len(Q), 2)), weights(len(Q), head=1.), None, shade=0.)


def plume():
    """a feather that broke in the middle and was never mended"""
    A, K, Z = V3(0, 172.5, 4.5), V3(.8, 188, 9.5), V3(12.5, 183.5, 17.5)
    quill = cord([A, (A + K) / 2 + (0, .8, -.8), K, (K + Z) / 2 + (0, .6, 0), Z], [.85, .75, .65, .55, .3], 4, dict(tip=1.), lambda a: np.broadcast_to(hexc('#8c7d60'), a['p'].shape))
    out = [quill]
    new = []
    for a, b, w0, w1, face in ((A * .45 + K * .55, K + (0, .5, 0), 2.2, 4.6, (1, 0, 0)), (A * .72 + K * .28, A * .5 + K * .5, .8, 2.0, (1, 0, 0)), (K, Z + (1.6, -.7, .9), 4.6, 1.6, (0, 1, .2))):
        d = unit(b - a)
        side = unit(np.cross(d, np.cross(np.asarray(face, float), d)))
        side = unit(np.cross(d, side)) if face == (0, 1, .2) else side
        t = np.linspace(0, 1, 4)
        bow = np.array([.75, 1.05, 1.0, .7])
        r = (w0 + (w1 - w0) * t) * bow
        P = np.array([[a + (b - a) * t[i] + side * s * r[i] - d * abs(s) * 1.6 for i in range(4)] for s in (-1, 0, 1)])
        U, V = lengths(P)

        def vane(q):
            c = RED * 1.05 * photo('hair', q['v'], q['u'], 14)
            return np.where((((q['u'] - np.abs(q['v'] - q['v'].max() / 2) * .8) / 1.7) % 1 < .25)[:, None], c * .62, c)
        n = unit(np.cross(d, side))
        new.append(cloth(P, U, V, weights(12, tip=1.), vane, lambda q, n=n: np.broadcast_to(n, q.shape), thick=.3, inside=1.))
    return out + new


# ------------------------------------------------------------ the rest: too big
def breastplate():
    R = [(126.5, 15.5, 13.0), (123.0, 22.5, 16.0), (114, 27.0, 20.4), (103, 27.6, 21.6), (93.5, 25.2, 19.4), (89.0, 25.0, 19.0), (84.0, 28.6, 22.4), (79.5, 31.2, 24.8)]
    m = 20
    t = np.linspace(0, 2 * np.pi, m + 1)
    rows = []
    for j, (y, rx, rz) in enumerate(R):
        x, z = around(t + np.pi, rx, rz, rz, 2.15)
        front = np.clip(-np.cos(t), 0, 1)
        rows.append(np.stack([x, np.full(m + 1, float(y)) - (3.2 * front ** 2 if j == 0 else 0), z - 3.0 * front ** 3 * (1 if 1 < j < 5 else .3) + .4], 1))
    P = np.array(rows)
    U, V = lengths(P)

    def paint(a):
        p = a['p']
        c = iron(a['u'], a['v'], p, a['n'], hexc('#66645e'), .5, 27., 84)
        for y in (87.0, 82.0):
            c = np.where((np.abs(p[:, 1] - y) < .5)[:, None], c * .5, c)
        on = picture_of(SNAIL, -p[:, 0], p[:, 1] - 107.0, 1.25) & (p[:, 2] < 0)
        left = noise.fbm(p + 12, .16, 3) < .72
        c = np.where((on & left)[:, None], hexc('#5a2b24') * squares(a['u'], a['v'], 2.4, .1), c)
        side = np.abs(np.abs(np.arctan2(p[:, 0], -p[:, 2])) - rad(90))
        buckle = (side < .16) & (np.abs(p[:, 1] - 101) < 1.4)
        c = np.where((side < .03)[:, None], c * .45, c)
        return np.where(buckle[:, None], BELT * 1.3, c)
    w = weights(P[..., 0].size, chest=step(88, 100, P[..., 1].ravel()), spine=1 - step(88, 100, P[..., 1].ravel()))
    return by_trunk(cloth(P, U, V, w, paint, lambda q: q * [1, 0, 1], closed=True, thick=1.1, inside=.12, crease=36))


def scarf():
    """so the helmet does not rattle"""
    t = np.linspace(0, 2 * np.pi, 17)[:-1]
    out = []
    for y, r, k, dip in ((124.5, 16.6, 4.4, 1.5), (130.8, 14.8, 4.2, 1.0)):
        x, z = around(t + np.pi, r, r * .96, r * .96, 2.)
        P = np.stack([x, y + dip * np.cos(t), z + .5], 1)

        def paint(a):
            c = woven(a['v'], a['u'], RED * 1.05, 'wool')
            return c * (1 + .22 * np.sin(a['v'] / 2.1 + a['u'] / 3.))[:, None]
        q = cord(P, k * (1 + .08 * np.sin(t * 5)), 7, dict(chest=.6, neck=.4), paint, closed=True)
        out.append(by_trunk(q))
    return out


def quilted(base, wide=5.2, across=False, seed=0.):
    """padding, sewn in lozenges"""
    def paint(a):
        c = woven(a['u'], a['v'], base, 'linen', 40, .8)
        d1, d2 = (a['u'] + a['v']) / 7.2, (a['u'] - a['v']) / 7.2
        e = np.minimum(np.abs(d1 % 1 - .5), np.abs(d2 % 1 - .5))
        c = c * (.86 + .34 * np.clip(e * 3.0, 0, .7))[:, None]
        c = np.where((e < .055)[:, None], c * .70, c)
        return worn(c, a, a['p'], .5, 52)
    return paint


def skirt():
    R = [(120, 17, 12), (104, 20.6, 14.6), (92, 20.4, 14.8), (84, 23, 17), (74, 27, 20.6), (62, 30.4, 23.4), (50, 33.0, 25.8), (42, 34.0, 26.8)]
    return gown(R, quilted(MUSTARD), (0, 0, .2, .5, .9, 1.3, 1.6, 1.7), seed=.7, hem=1.2)


def sleeve():
    return sleeve_of(quilted(MUSTARD), r=(6.4, 8.8, 9.2, 8.8, 8.8, 8.4, 5.6, 4.0), wrinkle=.4, end=.82, cuff=False)


def shoulder():
    """only the right one is left, and it has slid down his arm"""
    O = ARM + V3(3.2, -6.5, 0)
    ax = unit(V3(.80, .60, 0))
    X, Z = unit(np.cross(ax, (0, 0, 1))), V3(0, 0, 1)
    t = np.linspace(0, 2 * np.pi, 13)
    rows = [O + ax * h + (np.cos(t)[:, None] * X * 1.15 + np.sin(t)[:, None] * Z) * r for h, r in ((11.4, .02), (10.4, 6.0), (7.0, 10.8), (1.6, 13.2), (-1.8, 14.0))]
    P = np.array(rows)
    U, V = lengths(P)

    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], hexc('#66645e'), .6, 33.)
        h = (a['p'] - O) @ ax
        return np.where((np.abs(h - .4) < .5)[:, None], c * .55, c)
    return cloth(P, U, V, weights(P[..., 0].size, arm_R=1.), paint, lambda q: q - O + ax * 3, closed=True, thick=1.0, inside=.15)


def glove():
    def paint(a):
        x, y, z = hand_space(a['p'])
        u, v = flat(a['p'], a['n'])
        c = iron(u, v, a['p'], a['n'], hexc('#66645e'), .5, 35.)
        for k in (10.4, 14.4, 18.0):
            c = np.where(((np.abs(x - k) < .5) & (z < 1.2))[:, None], c * .5, c)
        return np.where((z > 1.6)[:, None], hexc('#4a3424') * photo('leather', x, y, 24), c)
    return mitten(paint, fat=1.1)


def cuff():
    def paint(a):
        c = iron(a['u'], a['v'], a['p'], a['n'], hexc('#66645e'), .45, 37.)
        return np.where((np.abs(hand_space(a['p'])[0] + 15.0) < .55)[:, None], hexc('#7a5c30'), c)
    return bell(paint, 5.8, 13.0, 18.5)


def hose():
    def paint(a):
        c = woven(a['u'], a['v'], HOSE, 'wool')
        c = np.where((np.abs(a['p'][:, 1] - 44) < 3.4)[:, None] & (np.abs(a['p'][:, 0] - 11.5) < 4.0)[:, None] & (a['p'][:, 2] < 0)[:, None], woven(a['u'], a['v'], hexc('#6e5a40'), 'burlap'), c)
        return worn(c, a, a['p'], .5, 30)
    return leg_of(paint, r=(6.2, 6.8, 6.8, 6.4, 6.0), wrinkle=.5, high=.85)


if __name__ == "__main__":
    two = [x for q in (sleeve(), glove(), cuff(), hose(), boot_of(leather_boot(hexc('#4a3527')))) for x in (q, mirrored(q))]
    finish('squire', [bowl(), visor(), *bolts(), dark(), *plume(), breastplate(), *scarf(), skirt(), shoulder(), *two],
           dict(legs=.76, trunk=.86, wide=.90, deep=.92, arms=.84, thick=.98, shins=.92, hands=1.12, feet=1.02, head=1.0), flat_face(-17.0, 146.2, 19.5, bend=3.0))
