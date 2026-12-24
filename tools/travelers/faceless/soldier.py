"""The old foot soldier is still walking home from a war that ended long ago. There is an arrow in his hat; nobody has told him.
    python3 tools/travelers/faceless/soldier.py game/assets/travelers/        -> soldier.glb, soldier.png"""
from dress import *  # noqa

COAT, SEAM, HOSE = hexc('#4d4f4a'), hexc('#8a7c60'), hexc('#574536')
SHIELD_RED, SHIELD_PALE = hexc('#57302a'), hexc('#8b7c60')

HAT_Y = 159.0
TILT = rad(-17)                                   # pushed back a little, so one sees under the brim


def hat():
    """a kettle hat: a bowl with a ridge, a broad brim that slopes down"""
    ring_ = [(HAT_Y - 4.2, 28.0, -1.2), (HAT_Y - 3.4, 28.4, 0), (HAT_Y + .6, 19.0, 0), (HAT_Y + 2.6, 17.4, 0), (HAT_Y + 8.5, 16.8, 0), (HAT_Y + 14, 13.6, 0), (HAT_Y + 17.4, 7.6, 0), (HAT_Y + 18.4, .02, 0)]
    a = rad(np.linspace(-180, 180, 19))
    rows = []
    for y, r, _ in ring_:
        x, z = around(a, r, r * (1.02 if r > 20 else 1.08), r * 1.08, 2.05)
        ridge = 1.6 * np.exp(-(x / 2.2) ** 2) if HAT_Y + 3 < y else 0
        rows.append(np.stack([x, y + ridge + (.9 * np.sin(2 * a + 1.0) if r > 20 else 0) + 0 * x, z], 1))
    P = np.array(rows)
    P[:2, 13:15] += [0, 2.2, 0]                                                                       # the brim got bent there
    c, s = np.cos(TILT), np.sin(TILT)
    q = P - [0, HAT_Y, 0]
    P = np.stack([q[..., 0], HAT_Y + q[..., 1] * c - q[..., 2] * s * -1, q[..., 1] * s * -1 + q[..., 2] * c], -1)
    U, V = lengths(P)

    def paint(a_):
        c_ = iron(a_['u'], a_['v'], a_['p'], a_['n'], hexc('#5f5d57'), .62, 12.)
        r = np.hypot(a_['p'][:, 0], a_['p'][:, 2])
        k = np.arctan2(a_['p'][:, 0], a_['p'][:, 2]) / (2 * np.pi) * 16
        x, y = (k % 1 - .5) * 2 * np.pi * r / 16, r - 20.4
        c_ = np.where((np.hypot(x - .5, y + .5) < 1.05)[:, None], c_ * .5, c_)
        c_ = np.where((np.hypot(x, y) < .95)[:, None], c_ * 1.6, c_)
        return np.where((np.abs(r - 26.6) < .5)[:, None], c_ * .6, c_)
    return cloth(P, U, V, weights(P[..., 0].size, head=1.), paint, lambda q: q - V3(0, HAT_Y - 9, 0), closed=True, thick=1.0, inside=.10, crease=34)


def arrow():
    """in at the right, out at the left"""
    A, Z = V3(24.0, HAT_Y + 18.5, 7.5), V3(-22.5, HAT_Y + 8.0, -5.5)
    d = unit(Z - A)

    def shaft(a):
        return skinny(wood(a['v'], a['u'], hexc('#7a5f3c'), 30), a['p'], a['n'])
    parts = [cord([A, A + d * 24, Z], .72, 5, dict(head=1.), shaft)]
    side = unit(np.cross(d, (0, 1, 0)))
    up = np.cross(side, d)
    tip = cord([Z - d * .5, Z + d * 1.0, Z + d * 7.0], [1.0, 2.1, .05], 4, dict(head=1.), lambda a: iron(a['u'], a['v'], a['p'], a['n'], IRON * 1.1, .4, 3.), squash=.45)
    parts.append(tip)
    for k in range(3):
        n = np.cos(k * 2.094 + .4) * side + np.sin(k * 2.094 + .4) * up
        o = A + d * 1.5
        P = np.array([[o + n * .5, o + d * 4.5 + n * .5, o + d * 9.5 + n * .5], [o - d * 1.6 + n * 3.5, o + d * 3.4 + n * 3.3, o + d * 9.4 + n * .7]])
        U, V = lengths(P)

        def vane(a, k=k):
            c = [hexc('#8a8069'), hexc('#57302a'), hexc('#8a8069')][k] * photo('hair', a['v'], a['u'], 16)
            return np.where((((a['u'] + a['v'] * .8) / 2.1) % 1 < .22)[:, None], c * .7, c)
        cr = unit(np.cross(d, n))
        parts.append(cloth(P, U, V, weights(6, head=1.), vane, lambda q, cr=cr: np.broadcast_to(cr, q.shape), thick=.25, inside=1.))
    return parts


def nothing():
    """the dark between hat and collar"""
    return black([(0, -20), (12.6, -17), (15.2, -8), (15.6, 2), (14.4, 9), (12, 12), (0, 13)], at=(0, 148, .5), m=14, scale=(1, 1, 1))


def collar():
    """mail hangs from the hat round the back of the head and lies out on the shoulders; open only before the face"""
    t = np.linspace(0, 2 * np.pi, 25)                                    # begins behind
    f = np.abs(np.abs(t - np.pi))                                         # 0 in front
    open_ = step(rad(74), rad(40), f)
    rows = []
    for k, (y, rx, rz) in enumerate(((158.5, 15.6, 15.8), (149, 16.2, 16.4), (139.0, 16.8, 16.8), (128.5, 17.6, 15.8), (122.0, 24.0, 17.4), (115.5, 29.5, 19.4))):
        y = np.full(25, float(y))
        if k < 3:
            y = y * (1 - open_) + open_ * (135.4, 133.4, 131.2)[k]
        x, z = around(t + np.pi, rx, rz, rz, 2.1)
        rows.append(np.stack([x, y - (1.4 * np.cos(t * 12) if k == 5 else 0), z + .5], 1))
    P = np.array(rows)
    U, V = lengths(P)
    x, y = np.abs(P[..., 0]).ravel(), P[..., 1].ravel()
    arm = step(14, 27, x) * step(127, 116, y) * .6
    r = P[..., 0].ravel() > 0
    hd = step(124, 137, y)
    w = weights(x.size, chest=(1 - arm) * (1 - hd), neck=hd * (1 - hd), head=hd * hd, collar_R=arm * r, collar_L=arm * ~r)
    q = cloth(P, U, V, w, lambda a: mail(a['u'], a['v'], a['p'], a['n']), lambda q: q * [1, 0, 1] + V3(0, 14, 0), closed=True, thick=1.1, inside=.10)
    q.fit = weights(len(q.v), chest=np.tile(1 - hd, 2), head=np.tile(hd, 2))
    return q


# ------------------------------------------------------------ the quilted coat
def quilt(u, v, p, base, wide, seed=0.):
    """channels stuffed with rags: light on the belly of each, a dark stitched line between"""
    k = u / wide
    x = np.abs(k % 1 - .5) * 2
    i = np.floor(k)
    c = woven(u, v, base, 'linen', 40, .8, check=.07)
    c = c * (1 + .10 * (rand(i, seed) * 2 - 1))[:, None] * (1.12 - .42 * x ** 3)[:, None]
    line = x > .86
    c = np.where(line[:, None], c * .66, c)
    c = np.where((line & ((v / 1.9) % 1 < .5))[:, None], np.asarray(base) * 1.12, c)
    out = (noise.fbm(p + 40 + seed, .16, 3) > .70) & (x < .7)                                       # rags look out where it is torn
    return np.where(out[:, None], hexc('#8c8062') * photo('flour', u, v, 20), c)


def coat():
    R = [(128, 13, 11), (122.5, 20.5, 13.2), (112, 23, 15.6), (101, 22.6, 15.6), (91.5, 20.6, 14.6), (86, 22.4, 16.2), (77, 24.4, 18), (66, 26, 19.6), (56, 27.4, 20.8), (47.5, 28.2, 21.6)]
    n = 24

    def paint(a):
        w_ = a['u'].max() / n
        c = quilt(a['u'], a['v'], a['p'], COAT, w_)
        p = a['p']
        c = worn(c, dict(fold=0), p, .4, 62)
        front = (np.abs(p[:, 0]) < .55) & (p[:, 2] < 0)
        c = np.where(front[:, None], c * .4, c)
        for y in (117, 108, 99, 83.5, 74.5):
            c = np.where(((np.hypot(p[:, 0] - 2.1, p[:, 1] - y) < 1.25) & (p[:, 2] < 0))[:, None], hexc('#7a6137'), c)
        d = p[:, 1] - 50.5
        return np.where((np.abs(d) < .6)[:, None], c * .55, c)
    return gown(R, paint, (.3, .5, .6, .6, .5, .8, 1.0, 1.1, 1.2, 1.3), m=n, seed=0, hem=.6, inside=.7)


def sleeve():
    def paint(a):
        c = quilt(a['v'], a['u'], a['p'], COAT, 5.4, 3.)
        x = hand_space(a['p'])[0]
        return np.where((x > -8.4)[:, None], woven(a['u'], a['v'], SEAM * .8, 'linen', 40, .8), c)
    return sleeve_of(paint, r=(6.4, 8.2, 8.0, 8.3, 7.9, 8.2, 7.6, 6.8), wrinkle=.3, end=.84)


def hand():
    """gloves without the fingers' ends would need fingers: plain knitted mittens it is"""
    def paint(a):
        x, y, z = hand_space(a['p'])
        c = hexc('#5b4636') * photo('wool', x, y, 30)
        c = np.where((((x + (np.floor(y / 1.3) % 2) * .9) / 1.8) % 1 < .3)[:, None], c * .74, c)
        return np.where(((x > 14.5) & (x < 16.4))[:, None], c * [1.35, 1.2, 1.0], c)
    return mitten(paint, fat=.98)


def hose():
    def paint(a):
        c = woven(a['u'], a['v'], HOSE, 'burlap')
        y = a['p'][:, 1]
        wrap = y < 36                                                       # strips of cloth wound round the shins
        k = (a['v'] + a['u'] * .22) / 5.2
        w_ = woven(a['u'], a['v'], hexc('#6f6249'), 'linen', 40, .8, check=.06) * np.where((k % 1 < .16)[:, None], .5, 1.05)
        return worn(np.where(wrap[:, None], w_, c), a, a['p'], .5, 28)
    return leg_of(paint, r=(7.6, 8.2, 8.0, 7.6, 7.0), wrinkle=.35, high=.60)


def shield():
    """round, on his back, painted in two colours; most of it is gone"""
    O, ax = V3(0, 104, 21.5), unit(V3(0, .10, 1))
    X, Y = V3(1, 0, 0), np.cross(ax, V3(1, 0, 0))
    t = np.linspace(0, 2 * np.pi, 21)
    rows = [O + ax * h + (np.cos(t)[:, None] * X + np.sin(t)[:, None] * Y) * r for h, r in ((6.4, .02), (5.9, 3.0), (5.0, 5.6), (2.8, 5.9), (2.1, 16), (.3, 24.8), (-1.2, 25.6), (-1.4, 24.0))]
    P = np.array(rows)
    U, V = lengths(P)

    def paint(a):
        q = a['p'] - O
        x, y = q @ X, q @ Y
        r = np.hypot(x, y)
        plank = np.floor((x + 40) / 6.6)
        w_ = wood(y, x, hexc('#5f4a33'), 40) * (1 + .12 * (rand(plank, 3.) * 2 - 1))[:, None]
        side = (x * .82 + y * .57 > 0)
        col = np.where(side[:, None], SHIELD_RED, SHIELD_PALE) * photo('blotch', x, y, 46) ** .6
        left = noise.fbm(a['p'] + 60, .10, 3) + .10 * (rand(np.floor(x / .65), np.floor(y / .65)) - .5) < .56
        c = np.where(left[:, None], col, w_)
        c = np.where((np.abs((x + 40) % 6.6 - 3.3) > 3.0)[:, None], c * .5, c)
        cut = (np.abs(x * .5 + y * .87 - 9) < .5) & (np.abs(x * .87 - y * .5 + 3) < 9)              # a sword was here
        c = np.where(cut[:, None], w_ * 1.5, c)
        m = (r < 6.3) | (r > 22.6)
        c = np.where(m[:, None], iron(x, y, a['p'], a['n'], hexc('#5f5d57'), .6, 20.), c)
        return np.where((np.abs(r - 22.4) < .5)[:, None], c * .5, c)
    out = lambda q: np.broadcast_to(ax, q.shape)
    front = cloth(P, U, V, weights(P[..., 0].size, chest=1.), paint, lambda q: (q - O) + ax * 12, closed=True, thick=1.0, inside=.4)
    back = black([(0, 0), (24.5, 0), (24.5, -.4), (0, -.4)], dict(chest=1.), (0, 0, 0), 14)
    c, s = ax[2], ax[1]
    v = back.v
    back.v = O - ax * 1.0 + v[:, :1] * X + v[:, 2:3] * Y + v[:, 1:2] * ax
    f = np.cross(back.v[back.t[:, 1]] - back.v[back.t[:, 0]], back.v[back.t[:, 2]] - back.v[back.t[:, 0]])
    if f[np.abs(f @ ax).argmax()] @ ax > 0:
        pass
    back.shade[:] = .22
    return [front, back]


def straps():
    """what holds the shield: one belt across the chest"""
    path = [(18.5, 124.5, 3), (15.5, 125.2, -8), (8, 118, -15.6), (-3, 107.5, -17.6), (-13, 97, -15.8), (-20.5, 90, -7), (-21, 88, 4)]

    def paint(a):
        return leather(BELT * 1.25)(a)
    return cord(path, 1.0, 4, lambda q: weights(len(q), chest=step(92, 108, q[:, 1]), spine=1 - step(92, 108, q[:, 1])), paint, squash=2.6, up=(0, .2, -1))


def girdle():
    return belt_of(leather(BELT * 1.2), 90.5, 21.4, 15.6)


def pouch():
    O = where['bag'] + V3(1.5, -9.0, -3.0)
    f = lambda p: np.minimum(smin(ellipsoid(p, O + (0, -1, 0), (6.4, 7.0, 4.6)), cone(p, O + (0, 4, 0), O + (0, 7, 0), 3.0, 2.2), 2.), ellipsoid(p, O + (0, 8.6, 0), (3.6, 1.7, 2.8)))

    def paint(a):
        u, v = flat(a['p'], a['n'])
        c = hexc('#6d5238') * photo('leather', u, v, 26) * squares(u, v, 2.4, .1)
        return np.where((np.abs(a['p'][:, 1] - O[1] - 6.7) < .7)[:, None], hexc('#8a7345'), c)
    return solid_part(f, O - (9, 10, 7), O + (9, 12, 7), .5, 110, 56, lambda v: weights(len(v), bag=1.), paint)


if __name__ == '__main__':
    two = [x for q in (sleeve(), hand(), hose(), boot_of(leather_boot(hexc('#523b2b')))) for x in (q, mirrored(q))]
    finish('soldier', [hat(), *arrow(), nothing(), collar(), coat(), girdle(), straps(), *shield(), pouch(), *two],
           dict(legs=1.05, trunk=1.0, wide=.95, deep=.95, arms=1.05, thick=.95, shins=.94), flat_face(-16.2, 147.0, 19.5, bend=5.0))
