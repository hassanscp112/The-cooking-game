"""The hat seller wears the whole stock at once, and every scarf nobody bought.
    python3 tools/travelers/faceless/hatter.py game/assets/travelers/        -> hatter.glb, hatter.png"""
from dress import *  # noqa

new_bone('tip', 'head', (0, 172, 0))                 # what sways is the pile above the first hat

COAT = hexc('#483a38')
HATS = [  # colour, height of its brim, sideways, back, leaning sideways, half width of the brim, of the head, height of the crown, kind
    (hexc('#57432f'), 158.5, 0., 0., -.04, 28.5, 16.6, 13.0, 'broad'),
    (hexc('#3f4333'), 169.0, -1.2, .6, -.10, 20.0, 14.6, 17.0, 'tall'),
    (hexc('#5c3029'), 184.0, 1.6, 1.0, .12, 17.0, 13.2, 9.0, 'soft'),
    (hexc('#7d6a42'), 192.0, .2, 1.2, .05, 19.0, 11.4, 9.5, 'straw'),
    (hexc('#4a4a50'), 200.0, -1.0, 1.0, -.16, 12.4, 9.6, 22.0, 'pointed')]


def hat_out(P, n):
    """the first strip looks down, the others up and out"""
    mid = P.reshape(-1, 3)

    def out(q):
        o = (q - mid.mean(0)) * [1, 0, 1] / 20 + V3(0, 1, 0)
        o[:P.shape[1]] = (0, -3, 0)
        return o
    return out


def hat(i):
    col, y0, dx, dz, lean, brim, r, high, kind = HATS[i]
    m = 14
    a = np.linspace(-np.pi, np.pi, m + 1)
    pr = {'broad': [(brim, -1.6), (brim - .4, -.4), (r + 1.0, .6), (r, 2.2), (r * .97, high * .62), (r * .80, high * .94), (r * .45, high * .90), (.02, high * .80)],
          'tall': [(brim, 1.2), (brim - .5, 1.6), (r + .8, .4), (r, 2.0), (r * .90, high * .55), (r * .92, high * .93), (r * .80, high), (.02, high * .98)],
          'soft': [(r * .92, -.4), (r, .8), (r * .98, 2.0), (brim, 4.2), (brim * .98, 6.6), (brim * .60, high), (.02, high * 1.02)],
          'straw': [(brim, .2), (brim - .3, 1.0), (r + .6, .7), (r, 1.6), (r * .98, high * .9), (r * .86, high), (.02, high)],
          'pointed': [(brim, 2.6), (brim - .3, 3.2), (r, .2), (r * .92, 4.0), (r * .62, high * .42), (r * .36, high * .74), (r * .15, high * .95), (.02, high)]}[kind]
    pr = [(r * .9, pr[0][1] + .2)] + pr                             # its underside: one looks up at it
    rows = []
    for k, (rr, y) in enumerate(pr):
        x, z = around(a, rr, rr * 1.04, rr * 1.04, 2.)
        w_ = {'broad': 2.0, 'tall': .7, 'soft': .8, 'straw': .3, 'pointed': .6}[kind] * (rr > r * 1.05)
        yy = y + w_ * np.sin(2 * a + i * 1.3) + (.5 * w_ * np.sin(3 * a + i))
        if kind == 'broad' and rr > r * 1.05:                                                     # the front is turned up, or one would never see him smile
            yy = yy + 9.5 * (rr / brim) ** 2 * np.clip(np.cos(a), 0, 1) ** 1.5
        if kind == 'pointed':                                                                    # its end hangs over
            q = max(0., y / high - .45) / .55
            x = x + 9.0 * q ** 1.8
            yy = yy - 5.0 * q ** 3
        if kind == 'broad' and k == 7:
            yy = yy - 2.0 * np.cos(a) ** 2
        if kind == 'soft':
            x = x + 2.4 * (y / high) ** 2
        rows.append(np.stack([x, yy, z], 1))
    P = np.array(rows)
    c, s = np.cos(lean), np.sin(lean)
    P = np.stack([P[..., 0] * c - P[..., 1] * s + dx, P[..., 0] * s + P[..., 1] * c + y0, P[..., 2] + dz], -1)
    U, V = lengths(P)
    H = np.array([[y for _, y in pr]]).T * np.ones((1, m + 1))
    Rr = np.array([[q for q, _ in pr]]).T * np.ones((1, m + 1))

    def paint(a_):
        if kind == 'straw':
            c_ = straw(a_['u'], a_['v'] * 1.5, col)
            c_ = c_ * (1 + .22 * np.sin(a_['v'] * 2.4))[:, None]
            band = hexc('#4a2a26')
        else:
            c_ = felt(a_['u'], a_['v'], col, .8)
            band = [hexc('#2f2620'), hexc('#6a5a3a'), None, None, hexc('#5c3029')][i]
        c_ = c_ * (.86 + .22 * np.clip(a_['r'] / brim, 0, 1))[:, None]
        old = noise.fbm(a_['p'] + i * 11, .10, 3)
        c_ = c_ * (1 + .55 * (old - .5))[:, None]
        if band is not None:
            on = (a_['h'] > 1.7) & (a_['h'] < 4.6) & (a_['r'] < r * 1.01)
            c_ = np.where(on[:, None], band * photo('wool', a_['u'], a_['v'], 30), c_)
        rim = a_['r'] > brim - 1.3
        if kind in ('broad', 'tall'):
            c_ = np.where((rim & ((a_['u'] / 2.4) % 1 < .5))[:, None], c_ * 1.35, c_)
        return c_
    lo = weights(P[..., 0].size, **({'head': 1.} if i == 0 else {'tip': 1.}))
    return cloth(P, U, V, lo, paint, hat_out(P, len(pr)), closed=True, double=False, shade=np.array([[.12]] + [[1.]] * (len(pr) - 1)), at=dict(h=H, r=Rr), crease=46)


def tag():
    """the price"""
    O = V3(17.5, 171.5, -8.5)
    thread = cord([O + (0, .5, 0), O + (.6, -3.6, -.6)], .3, 3, dict(tip=1.), lambda a: np.broadcast_to(hexc('#8c7d60'), a['p'].shape))
    x, y = unit(V3(.62, .10, .78)), V3(0, 1, 0)
    C = O + V3(.6, -6.6, -.6)
    P = np.array([[C + x * i * 2.5 + y * j * 3.2 for i in (-1, 1)] for j in (1, -1)])
    U, V = lengths(P)

    def paint(a):
        c = hexc('#9a8c6a') * photo('flour', a['u'], a['v'], 20)
        ink = (np.abs(a['v'] - 3.2) < .45) & (np.abs(a['u'] - 2.5) < 1.6) | (np.abs(a['u'] - 2.5) < .45) & (np.abs(a['v'] - 3.4) < 2.0)
        return np.where(ink[:, None], hexc('#3a2a20'), c)
    n = unit(np.cross(y, x))
    n = n if n[2] < 0 else -n
    return [thread, cloth(P, U, V, weights(4, tip=1.), paint, lambda q: np.broadcast_to(n, q.shape), thick=.3, inside=1.)]


# ------------------------------------------------------------ the scarves
SCARF = [hexc('#474a37'), hexc('#6b5335'), hexc('#542f29'), hexc('#504c48')]


def knit(col, stripe, k):
    def paint(a):
        c = np.asarray(col, float) * photo('wool', a['v'], a['u'], 34)
        v_ = np.floor(a['v'] / 5.6)
        c = np.where((v_ % 3 == k % 3)[:, None], np.asarray(stripe, float) * photo('wool', a['v'], a['u'], 34), c)
        x, y = a['u'] / 1.9, a['v'] / 1.5
        return c * np.where((np.abs(x % 1 - .5) * .9 + y) % 1 < .30, .72, 1.05)[:, None]
    return paint


def rolls():
    t = np.linspace(0, 2 * np.pi, 17)[:-1]                                # begins behind
    back = np.cos(t)
    out = []
    for i, (y, r, k, up, wob) in enumerate(((122.5, 22.0, 4.3, .6, .3), (128.6, 18.4, 4.4, 1.0, 1.4), (134.4, 16.6, 4.2, 3.2, 2.2), (143.6, 16.2, 4.4, 9.6, 3.0))):
        yy = y + up * back + .8 * np.sin(2 * t + wob)
        rr = r * (1 + .03 * np.sin(3 * t + wob))
        x, z = around(t + np.pi, rr, rr * .98, rr * .98, 2.)
        kk = k * (1 + .10 * np.sin(4 * t + wob * 2)) * (1 - (.16 if i == 3 else 0) * np.clip(-back, 0, 1))
        w = dict(chest=1.) if i == 0 else dict(chest=.6, neck=.4) if i == 1 else dict(neck=.5, head=.5) if i == 2 else dict(head=1.)
        q = cord(np.stack([x, yy, z + .5], 1), kk, 6, w, knit(SCARF[i], SCARF[(i + 1) % 4] * [.9, 1.05, 1.1][i % 3], i), closed=True)
        q.fit = weights(len(q.v), **(dict(chest=1.) if i < 2 else dict(head=1.)))
        out.append(q)
    return out


def curtain():
    """behind the last roll up to the brim, so nothing looks in from the back"""
    a = np.linspace(rad(62), rad(298), 13)
    P = np.array([np.stack([*[f(a) for f in (lambda q: np.sin(q) * r,)], np.full(13, y), -np.cos(a) * r + .5], 1) for y, r in ((160.5, 15.6), (151, 16.0), (141, 16.4))])
    U, V = lengths(P)
    return cloth(P, U, V, weights(39, head=1.), knit(SCARF[3], SCARF[0], 3), lambda q: q * [1, 0, 1], thick=.9, inside=.05)


def ends():
    """what hangs down in front and behind"""
    out = []
    for col, st, k, pts, wide in ((SCARF[0], SCARF[1], 0, [(-9, 122, -18.8), (-10, 112, -20.2), (-10.6, 98, -20.8), (-11.6, 82, -22.6), (-12, 70, -24.4)], 5.0),
                                  (SCARF[2], SCARF[3], 1, [(3, 127, -21.0), (3.6, 116, -21.4), (4.0, 103, -21.4), (4.6, 92, -21.6)], 4.8),
                                  (SCARF[1], SCARF[2], 2, [(8, 121, 19.6), (8.6, 108, 20.8), (9.4, 92, 21.8), (10, 74, 24)], 5.0)):
        p = np.array(pts, float)
        d = np.gradient(p, axis=0)
        P = np.array([[p[i] + V3(s * wide * (1 + .06 * i), 0, 0) + V3(0, 0, .7 * abs(s) * np.sign(-p[i, 2]) * -1) for i in range(len(p))] for s in (-1, 0, 1)]).transpose(1, 0, 2)
        U, V = lengths(P)
        y = P[..., 1].ravel()
        chest = step(94, 110, y)
        leg = step(88, 70, y)
        side = 'thigh_R' if p[-1, 0] > 0 else 'thigh_L'
        back = p[0, 2] > 0
        w = weights(y.size, chest=chest, spine=(1 - chest) * (1 - leg), **{('tail' if back else side): leg})
        n = V3(0, 0, 1 if back else -1)

        def paint(a, f=knit(col, st, k), L=V.max()):
            c = f(a)
            fringe = a['v'] > L - 3.2
            return np.where((fringe & ((a['u'] / 1.6) % 1 < .45))[:, None], c * .25, c)
        q = cloth(P, U, V, w, paint, lambda q, n=n: np.broadcast_to(n, q.shape), thick=1.0, inside=.3)
        out.append(q)
    return out


def coat():
    R = [(127, 13, 11), (122, 20.5, 13.6), (112, 24.0, 17.4), (101, 26.0, 20.0), (91, 27.0, 21.2), (82, 28.0, 22.0), (72, 29.4, 23.0), (60, 31.2, 24.4), (48, 33.0, 26.0), (36, 34.6, 27.2), (26, 35.6, 28)]

    def paint(a):
        c = woven(a['u'], a['v'], COAT, 'felt')
        c = worn(c, a, a['p'], .7, 42)
        p = a['p']
        line = (np.abs(p[:, 0] - 1.5) < .5) & (p[:, 2] < 0)
        c = np.where(line[:, None], c * .45, c)
        for k, y in enumerate((112, 100, 88, 76)):
            c = np.where(((np.hypot(p[:, 0] + 1.6, p[:, 1] - y) < 1.5) & (p[:, 2] < 0))[:, None], [hexc('#8a6a36'), hexc('#8c8066'), hexc('#8a6a36'), hexc('#6a3a2c')][k], c)
        for x, y, col in ((15, 66, '#5a4c34'), (-18, 54, '#4a4a3c')):
            on = (np.abs(p[:, 0] - x) < 5.6) & (np.abs(p[:, 1] - y) < 6) & (p[:, 2] < 0)
            c = np.where(on[:, None], woven(a['u'] * 1.1, a['v'], hexc(col), 'burlap'), c)
            e = on & ((np.abs(np.abs(p[:, 0] - x) - 5.0) < .5) | (np.abs(np.abs(p[:, 1] - y) - 5.4) < .5)) & (((p[:, 0] + p[:, 1]) / 2.4) % 1 < .5)
            c = np.where(e[:, None], hexc('#95845f'), c)
        return c
    return gown(R, paint, (0, .1, .2, .3, .5, .9, 1.3, 1.7, 2.0, 2.3, 2.5), seed=2.1, hem=1.6, belly=1.5)


def sleeve():
    def paint(a):
        c = worn(woven(a['u'], a['v'], COAT * 1.05, 'felt'), a, a['p'], 0)
        x = hand_space(a['p'])[0]
        return np.where((x > -11.0)[:, None], woven(a['u'], a['v'], hexc('#6a5a3a'), 'burlap'), c)
    return sleeve_of(paint, r=(6.6, 8.6, 8.8, 8.4, 8.4, 8.8, 8.6, 8.4), wrinkle=.5, end=.86)


def hand():
    def paint(a):
        x, y, z = hand_space(a['p'])
        c = SCARF[0] * photo('wool', x, y, 30)
        c = np.where(((x > 1) & (x < 4)) [:, None], SCARF[1] * photo('wool', x, y, 30), c)
        return np.where((((x + (np.floor(y / 1.3) % 2) * .9) / 1.8) % 1 < .3)[:, None], c * .74, c)
    return mitten(paint, fat=1.02)


if __name__ == '__main__':
    from soldier import nothing
    legs = leg_of(lambda a: worn(woven(a['u'], a['v'], hexc('#5a4a34'), 'burlap'), a, a['p'], .5, 30), high=1.12)
    two = [x for q in (sleeve(), hand(), legs, boot_of(leather_boot(hexc('#43352b')))) for x in (q, mirrored(q))]
    finish('hatter', [*[hat(i) for i in range(5)], *tag(), nothing(), curtain(), *rolls(), *ends(), coat(), *two],
           dict(legs=.90, trunk=.94, wide=1.06, deep=1.06, arms=.94, thick=1.05, head=1.0), flat_face(-16.4, 149.0, 19.5, bend=5.0))
