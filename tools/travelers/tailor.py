"""The travelers' tailor: a body of any size, clothes that really fall over it (drape.py), and simple solid things, all of it painted
into one 512 picture. Every hooded figure (hooded/*.py) is made with this.

    from tailor import *
    f = Folk('name', leg=1., trunk=1., broad=1.)          bones and a body to dress
    f.wear(...)                                           garments, from the inside to the outside
    f.put(...)                                            solid things
    f.save('game/assets/travelers/')

Centimetres, Y up, looks to -Z, its right hand on +X. At rest it stands with its arms a little out; no bone is turned."""
import hashlib
import os
import pickle
import sys

import numpy as np
import trimesh
from scipy.interpolate import PchipInterpolator

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy import ndimage
from kit import *  # noqa
import drape as D

SIZE = 512
HOLD = os.path.join('/tmp', 'tailor')                       # falls that were worked out before
os.makedirs(HOLD, exist_ok=True)
noise, noise2 = Noise(3), Noise(11)
now = dict(dots=1.55)                                        # dots of the picture to a centimetre


def lerp(a, b, t):
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def curve(xs, ys, x):
    """through these points without swinging over"""
    return PchipInterpolator(np.asarray(xs, float), np.asarray(ys, float), axis=0)(x)


# ============================================================ the body
class Folk:
    def __init__(self, name, leg=1.15, trunk=1., broad=.88, arm=1.08, foot=.88, fat=.82, skull=.78, head=(0, 0, 0), cloak=None, extra=(), arms_out=.9, size=1.):
        """leg, trunk, arm: how long; broad: shoulders and hips; fat: how thick; skull: size of head and hood; head: moves the head's joint;
        cloak: heights of its three rows. The usual values are a grown figure of 1.82 m, about six heads high.
        size: a child is dressed as large as everybody else, with a child's proportions, and made smaller at the very end"""
        self.size = size
        self.skull = skull
        self.name, self.parts, self.fat, self.broad, self.leg, self.trunk = name, [], fat, broad, leg, trunk
        H = 80. * leg
        Y = lambda y: y * leg if y <= 80 else H + (y - 80) * trunk
        mid = [('hips', '', (0, H, 0)), ('spine', 'hips', (0, Y(91), .8)), ('chest', 'spine', (0, Y(105), 1.2)), ('neck', 'chest', (0, Y(128), .5)),
               ('head', 'neck', V3(0, Y(128) + 8, 0) + head)]
        sh = V3(19.5 * broad, Y(121), 1)
        el = sh + V3(10.5 * arms_out, -23 * (1 + .1 * (1 - arms_out)), 1) * arm
        wr = el + V3(9 * arms_out, -21 * (1 + .1 * (1 - arms_out)), -3) * arm
        d = unit(wr - el)
        side = [('collar_', 'chest', (5 * broad, Y(123), 0)), ('arm_', 'collar_', sh), ('elbow_', 'arm_', el), ('hand_', 'elbow_', wr),
                ('finger_a_', 'hand_', wr + d * 10.2), ('thumb_a_', 'hand_', wr + d * 3.6 + V3(-.4, 0, -4.4)),
                ('thigh_', 'hips', (9.6 * broad, H - 2, 0)), ('knee_', 'thigh_', (10.6 * broad, 43.5 * leg, -1.5)), ('foot_', 'knee_', (11.2 * broad, 9.5 * foot, 3)),
                ('toe_', 'foot_', (11.2 * broad + .5, 3.5 * foot, 3 - 12.5 * foot)), ('hem_', 'thigh_', (10.6 * broad, 43.5 * leg + .5, -4))]
        self.names, self.parents, self.where = [], [], {}
        for n, p, at in mid + [('tail', 'hips', (0, H, 9))]:
            self.bone(n, p, at)
        for s, S in ((1, 'R'), (-1, 'L')):
            for n, p, at in side:
                self.bone(n + S, p + S if p.endswith('_') else p, (at[0] * s, at[1], at[2]))
        self.cloak_y = cloak or (Y(119), Y(88), Y(56))
        self.cloak_x = (-19 * broad, 0, 19 * broad)
        for c, x in enumerate(self.cloak_x):
            for r, y in enumerate(self.cloak_y):
                self.bone('cloak_%d_%d' % (c, r), 'chest' if r == 0 else 'cloak_%d_%d' % (c, r - 1), (x, y, (14, 18.5, 22.5)[r] - .009 * (x / broad) ** 2))
        for n, p, at in extra:
            self.bone(n, p, at)
        self.H, self.K, self.Y, self.foot = H, 43.5 * leg, Y, foot
        self.under = D.Under(self.body, (-72, -4, -52), (72, Y(121) + 70, 60), 1.)
        self.tag = repr((name, leg, trunk, broad, arm, foot, fat, skull, tuple(head), arms_out))

    def bone(self, n, p, at):
        self.parents.append(self.names.index(p) if p else -1)
        self.names.append(n)
        self.where[n] = V3(*at)

    @property
    def B(self):
        return {n: i for i, n in enumerate(self.names)}

    def weights(self, n, **w):
        t = np.zeros((n, len(self.names)))
        b = self.B
        for k, v in w.items():
            t[:, b[k]] += v
        return t

    def body(self, p):
        """nobody ever sees it: only the clothes lie on it"""
        w, b, f, k = self.where, self.broad, self.fat, self.skull
        h, c = w['hips'], w['chest']
        d = ellipsoid(p, h + (0, 3, .5), (17 * b * (.5 + .5 * f), 14, 13 * f))
        d = smin(d, ellipsoid(p, lerp(h, c, .55) + (0, 0, -1.5 * f), (15.5 * b * f, 17, 12.2 * f)), 5)
        d = smin(d, ellipsoid(p, c + (0, 5 * self.trunk, 1), (17.5 * b, 17 * self.trunk, 12.5 * (.4 + .6 * f))), 5)
        d = smin(d, cone(p, w['arm_R'] + (-3, -1, 0), w['arm_L'] + (3, -1, 0), 6.4 * (.4 + .6 * f), 6.4 * (.4 + .6 * f)), 5)
        d = smin(d, cone(p, w['neck'], w['head'], 7. * k, 6.6 * k), 4)
        d = np.minimum(d, ellipsoid(p, w['head'] + V3(0, 13, 1.5) * k, V3(11.5, 16, 13.5) * k))
        g = .35 + .65 * f
        for s in 'RL':
            d = smin(d, cone(p, w['thigh_' + s], w['knee_' + s], 8.4 * g, 5.8 * g), 3)
            d = np.minimum(d, cone(p, w['knee_' + s], w['foot_' + s], 5.8 * g, 4.6 * g))
            d = smin(d, cone(p, w['arm_' + s], w['elbow_' + s], 5.4 * g, 4.4 * g), 2)
            d = np.minimum(d, cone(p, w['elbow_' + s], w['hand_' + s], 4.4 * g, 3.4 * g))
        return d

    # -------------------------------------------------------- how cloth goes along with the bones
    def w_trunk(self, P, mid=1., lap=9.5):
        """tunic, robe: chest, back, then every leg takes its side along; below the knee it hangs. lap: how high the front lies above the
        middle of the thighs when it sits"""
        w = self.where
        x, y, z = P[:, 0] / self.broad, P[:, 1], P[:, 2]
        H, K, s = self.H, self.K, self.trunk
        right = step(-7, 7, x)
        front = step(9, -7, z)
        side = step(10, 24, np.abs(x))
        down = step(H, H - 20 * self.leg, y)
        between = step(9, 0, np.abs(x)) * step(-7, -13, z)
        out = np.clip(front + .95 * side * (1 - front), 0, 1)
        d = np.maximum(H - 2 - y, 0)                         # a thigh turns by 90 degrees: what hangs before it would stand up like a tray
        lies = np.where(z < 0, np.clip((lap + d) / np.maximum(-z + d, 1.), .3, 1.), 1.)
        leg = down * out * lies * (1 - .38 * mid * between)
        hang = step(K + 8.5 * self.leg, K - 3.5 * self.leg, y)
        tail = step(H + 6, H - 10, y) * (1 - out)
        hips = step(H + 23 * s, H + 8 * s, y)
        chest = step(H + 16 * s, H + 30 * s, y)
        return self.weights(len(P), chest=chest, spine=np.clip(1 - chest - hips, 0, 1), hips=np.clip(hips * (1 - leg - tail), 0, 1), tail=tail,
                            thigh_R=leg * right * (1 - hang), thigh_L=leg * (1 - right) * (1 - hang), hem_R=leg * right * hang, hem_L=leg * (1 - right) * hang)

    def w_cape(self, P, reach=.90):
        """over the shoulders: goes up with the arms"""
        A = self.where['arm_R']
        x, y, z = np.abs(P[:, 0]) / self.broad, P[:, 1] - A[1], P[:, 2]
        arm = step(9, 25, x) * reach * step(8, -6, y)
        arm = arm * (1 - .55 * step(-9, -17, z) * step(27, 17, x))
        arm = arm * (1 - .85 * step(3, 12, z) * step(31, 17, x))          # the back stays down when the arms go forward
        right = P[:, 0] > 0
        neck = step(5, 11, y) * .5
        up = step(5, 13, x)
        rest = (1 - arm) * (1 - neck)
        return self.weights(len(P), chest=rest * (1 - up), collar_R=rest * up * right, collar_L=rest * up * ~right, neck=neck * (1 - arm), arm_R=arm * right, arm_L=arm * ~right)

    def w_cloak(self, P, top=.8, under=None):
        """down the back: nine points on strings. under: the height down to which a cape lies on it; so far it stays with the back"""
        x, y = P[:, 0], P[:, 1]
        X, (y0, y1, y2) = self.cloak_x[2], self.cloak_y
        col = [step(.2 * X, -X, x), None, step(-.2 * X, X, x)]
        col[1] = 1 - col[0] - col[2]
        r2 = step(y2 + 10, y2 - 10, y)
        r1 = step(y1 + 10, y1 - 10, y) * (1 - r2)
        r0 = 1 - r1 - r2
        t = step(y0 - 7, y0 + 1, y) * top if under is None else step(under - 9, under + 3, y)
        w = self.weights(len(P), chest=t)
        for c in range(3):
            for r, q in enumerate((r0, r1, r2)):
                w[:, self.B['cloak_%d_%d' % (c, r)]] += col[c] * q * (1 - t)
        return w

    def w_hood(self, P, tip=None, head='head'):
        """the head, and at the bottom the shoulders. tip: 0..1, how much of the hood's end follows late"""
        y, z = P[:, 1] - self.where['neck'][1], P[:, 2]
        low = step(8, -1, y) * step(-12, 0, z)
        t = np.zeros(len(P)) if tip is None else np.asarray(tip)
        w = self.weights(len(P), chest=low * .45, neck=low * .25, **{head: (1 - low * .7) * (1 - t)})
        if tip is not None:
            w += self.weights(len(P), tip=(1 - low * .7) * t)
        return w

    def w_arm(self, P, S='R'):
        A, E, W = (self.where[b + S] for b in ('arm_', 'elbow_', 'hand_'))
        t = ((P - A) @ unit(E - A)) / np.linalg.norm(E - A)
        bend = step(.78, 1.16, t)
        return self.weights(len(P), **{'arm_' + S: 1 - bend, 'elbow_' + S: bend})

    def w_leg(self, P, S='R'):
        K, F = self.where['knee_' + S], self.where['foot_' + S]
        bend = step(K[1] + 6, K[1] - 5, P[:, 1])
        return self.weights(len(P), **{'thigh_' + S: 1 - bend, 'knee_' + S: bend})

    # -------------------------------------------------------- dressing
    def fall(self, key, P, closed, soft=1., **k):
        """lets a net fall over everything that is on already, and remembers it. soft: smooths out wrinkles as small as the net itself"""
        h = hashlib.md5(pickle.dumps((self.tag, key, np.round(P, 4), closed, sorted((a, np.round(np.asarray(b, float), 5).tobytes()) for a, b in k.items()), self._sum(), 7))).hexdigest()
        f = os.path.join(HOLD, h + '.npy')
        if os.path.exists(f):
            return smooth_net(np.load(f), closed, soft)
        X = D.drape(P, self.under, closed, **k)
        np.save(f, X)
        return smooth_net(X, closed, soft)

    def _sum(self):
        return hashlib.md5(self.under.d.tobytes()).hexdigest()

    def wear(self, P, closed, cols, rows, paint, w, thick=.7, lays=True, **k):
        """P: the fallen net. Becomes a garment with few points, and what comes later lies on top of it"""
        q = garment(P, closed, cols, rows, paint, w, **k)
        self.parts.append(q)
        if lays:
            self.under.cloth(P, closed, thick)
        return q

    def put(self, q, lays=None):
        self.parts.append(q)
        if lays is not None:
            self.under.solid(lays)
        return q

    def on(self, p, gap=.6, steps=6):
        """moves points out (or in) until they lie on what is worn so far"""
        p = np.array(p, float)
        for _ in range(steps):
            e = np.eye(3) * 1.2
            g = np.stack([self.under.at(p + k) - self.under.at(p - k) for k in e], -1)
            g /= np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-6)
            p = p + g * (gap - self.under.at(p))[:, None] * .8
        return p

    def mirror(self, q, paint=None):
        """the same on its left. paint: but in other colours"""
        o = Part(q.v * [-1, 1, 1], q.t[:, ::-1], q.uv, None, q.paint, q.at, q.shade, q.glow, q.crease, q.lamp)
        o.w = q.w.copy()
        b = self.B
        for n, i in b.items():
            if n.endswith('_R'):
                k = b[n[:-1] + 'L']
                o.w[:, [i, k]] = o.w[:, [k, i]]
        o.dots = q.dots
        if hasattr(q, 'size'):
            o.size = q.size
        if paint is None:
            o.like = q
        else:
            o.paint = paint
        if q.net is not None:
            o.net = (q.net[0] * [-1, 1, 1], q.net[1] * [-1, 1, 1]) + q.net[2:]
        self.parts.append(o)
        return o

    def both(self, q, paint=None):
        self.parts.append(q)
        return q, self.mirror(q, paint)

    def save(self, folder):
        build(self, folder)


# ============================================================ pieces
class Part:
    def __init__(self, v, t, uv, w, paint, at=None, shade=1., glow=0., crease=38., lamp=0.):
        n = len(v)
        self.v, self.t, self.uv, self.w, self.paint = np.asarray(v, float), np.asarray(t, int), np.asarray(uv, float), w, paint
        self.at = dict(at or {})
        self.shade, self.glow, self.lamp = (np.broadcast_to(np.asarray(x, float), n).copy() for x in (shade, glow, lamp))
        self.crease, self.dots, self.net = crease, 1., None


def smooth_net(P, closed, much=1.):
    """what the few points can't show anyway"""
    m = ['nearest', 'wrap' if closed else 'nearest', 'nearest']
    return ndimage.gaussian_filter(P, (much, much, 0), mode=m)


def garment(P, closed, cols, rows, paint, w, hem='', lip=1.3, shade=None, glow=None, lamp=None, crease=40., dots=1., keep=(), keep_rows=(), look=None, big=1., tight=0., rag=0.):
    """hem: where it is turned in, letters of `top bottom sides`. shade, glow, lamp: functions of (points, s, t) with s, t from 0 to 1 across and down.
    big: folds of the picture stronger. tight: moves the few points out by so much, so that nothing below looks through.
    rag: the lower edge is ragged, long and short in turn, cm"""
    nv, nu = P.shape[:2]
    N, fold = D.feel(P, closed)
    if closed and np.linalg.norm(P[-1] - P[-1].mean(0), axis=1).max() < .5:                # the end of a hood is one point
        m = N[-4].mean(0)
        N[-3:], fold[-3:] = m / max(np.linalg.norm(m), 1e-6), fold[-4].mean()
    mid = P.mean(1, keepdims=True) if closed else P.mean(1, keepdims=True) * [0, 1, 0]
    if ((P - mid) * N).sum() < 0:                            # normals look out
        N, fold = -N, -fold
    S = smooth_net(P, closed, .8)
    c = D.choose(S, cols, closed, keep)
    r = D.choose(np.swapaxes(S[:, c % nu], 0, 1), rows, False, keep_rows)
    L = P[r][:, c % nu] + N[r][:, c % nu] * tight
    Q = np.concatenate([P, P[:, :1]], 1) if closed else P
    du = np.linalg.norm(np.diff(Q, axis=1), axis=-1)
    du = np.maximum(du, .02)
    U = np.concatenate([np.zeros((nv, 1)), np.cumsum(du, 1)], 1)
    U = U - U[:, -1:] / 2 + U[:, -1].max() / 2
    V = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
    u, v = U[r][:, c], np.repeat(V[r][:, None], len(c), 1)
    s, t = np.repeat(c[None].astype(float), len(r), 0), np.repeat(r[:, None].astype(float), len(c), 1)
    n = N[r][:, c % nu]
    if closed and np.linalg.norm(P[-1] - P[-1].mean(0), axis=1).max() < .5:                # stay off the edge of the picture there
        v = v.copy()
        v[-1] = np.maximum(v[-1] - 1., v[-2])
    if rag:
        k = np.arange(len(c)) % (len(c) - 1 if closed else len(c))
        k = rag * ((k % 2) * 1.3 - .55 + .7 * (rand(k, 7.) - .5))
        k[-1] = k[0] if closed else k[-1]
        e = L[-1] - L[-2]
        L[-1] += e / np.maximum(np.linalg.norm(e, axis=-1, keepdims=True), 1e-6) * k[:, None]
        v = v.copy()
        v[-1] += k
    dark = np.ones(L.shape[:2])

    def more(a, extra, axis, end):
        return np.concatenate([a, extra], axis) if end else np.concatenate([extra, a], axis)
    for name, axis, end in (('top', 0, 0), ('bottom', 0, 1), ('left', 1, 0), ('right', 1, 1)):
        if name in hem or (axis == 1 and 'sides' in hem and not closed):
            i, j = (-1, -2) if end else (0, 1)
            e, b, m = L.take([i], axis), L.take([j], axis), n.take([i], axis)
            back = b - e
            back = back / np.maximum(np.linalg.norm(back, axis=-1, keepdims=True), 1e-6)
            L = more(L, e - m * lip + back * lip * .9, axis, end)
            u, v, s, t, dark = (more(q, q.take([i], axis), axis, end) for q in (u, v, s, t, dark))
            n = more(n, m, axis, end)
            dark = np.array(dark)
            if axis == 0:
                dark[-1 if end else 0] = .42
            else:
                dark[:, -1 if end else 0] = .42
    a, b = L.shape[:2]
    i = np.arange(a * b).reshape(a, b)
    A, B, C, E = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    X, M = L.reshape(-1, 3), n.reshape(-1, 3)
    # cut every cell the way that keeps closer to the real cloth
    mid = lambda p, q: (.5 * (s.ravel()[p] + s.ravel()[q]), .5 * (t.ravel()[p] + t.ravel()[q]))
    e1 = np.linalg.norm(net_at(P, closed, *mid(A, C)) - (X[A] + X[C]) / 2, axis=1)
    e2 = np.linalg.norm(net_at(P, closed, *mid(B, E)) - (X[B] + X[E]) / 2, axis=1)
    k = e1 <= e2
    T = np.concatenate([np.stack([A, B, C], 1)[k], np.stack([A, C, E], 1)[k], np.stack([A, B, E], 1)[~k], np.stack([B, C, E], 1)[~k]])
    f = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    ok = np.linalg.norm(f, axis=1) > 1e-5
    T, f = T[ok], f[ok]
    if (f * M[T].mean(1)).sum() < 0:
        T = T[:, ::-1]
    s, t, u, v = s.ravel(), t.ravel(), u.ravel(), v.ravel()
    st = (X, s / (nu if closed else nu - 1), t / (nv - 1))
    val = lambda q, z: np.full(len(X), z) if q is None else np.broadcast_to(np.asarray(q(*st), float), len(X))
    q = Part(X, T, np.stack([u, v], 1), w(X), paint, dict(s=s, t=t), val(shade, 1.) * dark.ravel(), val(glow, 0.), crease, val(lamp, 0.))
    q.dots, q.net = dots, (P, N, np.clip(fold * big, -1.5, 1.5), closed)
    q.long, q.size_cm = V[-1], (U.max(), V[-1])
    return q


def net_at(A, closed, s, t):
    """a value of the fine net between its points"""
    if closed:
        A = np.concatenate([A, A[:, :1]], 1)
    c = [np.clip(t, 0, A.shape[0] - 1), np.clip(s, 0, A.shape[1] - 1)]
    if A.ndim == 2:
        return ndimage.map_coordinates(A, c, order=1)
    return np.stack([ndimage.map_coordinates(A[..., k], c, order=1) for k in range(A.shape[-1])], -1)


# ============================================================ nets to begin with
def around(table, nu, nv, closed=True, turn=0., power=None):
    """a net round the body from a few rings: (y, half width, front, back[, opening in degrees]). Column 0 is in the back (closed) or at
    its right front edge (open), and goes round over its left side... """
    R = np.asarray(table, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(R[:, :4], axis=0), axis=1) + 1e-3)])
    Q = curve(k, R, np.linspace(0, k[-1], nv))
    if closed:
        a = np.arange(nu) / nu * 2 * np.pi + np.radians(turn)
        A = np.repeat(a[None], nv, 0)
        x, z = np.sin(A), np.cos(A)
    else:
        op = np.radians(Q[:, 4:5])
        A = op + (2 * np.pi - 2 * op) * np.linspace(0, 1, nu)[None]
        x, z = np.sin(A), -np.cos(A)
    if power is not None:                                   # squarer than an ellipse
        x, z = (np.sign(q) * np.abs(q) ** power for q in (x, z))
    return np.stack([Q[:, 1:2] * x, np.repeat(Q[:, :1], nu, 1), np.where(z > 0, Q[:, 3:4], Q[:, 2:3]) * z], -1), Q


def pleats(P, deep, n=9, seed=0., closed=True):
    """lays a net in uneven folds that run down, before it falls: cloth finds small wrinkles by itself, but not the large ones.
    deep: cm for every row (or a list of (how far down 0..1, cm))"""
    nv, nu = P.shape[:2]
    d = np.asarray(deep, float)
    d = curve(d[:, 0], d[:, 1], np.linspace(0, 1, nv)) if d.ndim == 2 else np.broadcast_to(d, nv)
    a = np.linspace(0, 2 * np.pi, nu, endpoint=not closed)
    t = np.linspace(0, 1, nv)[:, None]
    f = (np.sin(n * a + 1.9 * np.sin(2 * a + seed) + 1.1 * np.sin(3 * a + 2.1 * seed) + .5 * t + seed)
         + .45 * np.sin((n + 5) * a + 2.3 * np.sin(a + 1.7 * seed) - .8 * t + 3.1 * seed))
    out = P - P.mean(1, keepdims=True)
    out[..., 1] = 0
    out /= np.maximum(np.linalg.norm(out, axis=-1, keepdims=True), 1e-6)
    return P + out * (f * d[:, None])[..., None]


def by_rows(xs, ys, nv):
    """a value per row, given at a few of them (0 the top, 1 the bottom)"""
    return curve(xs, ys, np.linspace(0, 1, nv))[:, None]


def limb(path, rad, nu, nv, flat=1.):
    """a pipe along an arm or a leg"""
    P0 = np.asarray(path, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P0, axis=0), axis=1) + 1e-3)])
    q = np.linspace(0, k[-1], nv)
    C, r = curve(k, P0, q), curve(k, np.asarray(rad, float), q)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    a = np.arange(nu) / nu * 2 * np.pi
    X = np.cross(np.broadcast_to((0, 0, 1.), T.shape), T)
    X /= np.linalg.norm(X, axis=1, keepdims=True)
    Z = np.cross(T, X)
    return C[:, None] + (np.cos(a)[None, :, None] * Z[:, None] * flat + np.sin(a)[None, :, None] * X[:, None]) * r[:, None, None]


# ============================================================ solid things
def solid(f, lo, hi, cell, tris, size, w, paint, crease=38., **k):
    """from a distance function: round, soft things"""
    v, t = mesh(f, lo, hi, cell, tris)
    m, t, uv = unwrap(v, t, 2, size)
    v = v[m]
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (a * normals_of(f, v[t].mean(1))).sum() < 0:
        t = t[:, ::-1]
    q = Part(v, t, uv, w(v), paint, crease=crease, **k)
    q.size = size
    return q


def made(pieces, size, w, paint, crease=30., **k):
    """from single shapes (points, triangles, number): boards, irons, ropes. The painter gets the number as `id` and, if a shape brings
    its own fourth thing, that as `q` (a place in the shape's own space)"""
    V, T, I, Q, o = [], [], [], [], 0
    for x in pieces:
        v, t, i = np.asarray(x[0], float), np.asarray(x[1], int), x[2]
        q = x[3] if len(x) > 3 else v
        if (np.cross(v[t[:, 0]], v[t[:, 1]]) * v[t[:, 2]]).sum() < 0:           # every shape is closed: its outside is known
            t = t[:, ::-1]
        V.append(np.asarray(v, float)), T.append(np.asarray(t, int) + o), I.append(np.full(len(v), float(i))), Q.append(np.asarray(q, float))
        o += len(v)
    v, t, i, q = np.concatenate(V), np.concatenate(T), np.concatenate(I), np.concatenate(Q)
    # every flat side is its own piece of the picture, or the paint of two sides runs together
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    ok = np.linalg.norm(n, axis=1) > 1e-7
    t = t[ok]
    m, t2, uv = unwrap(v, t, 2, size)
    p = Part(v[m], t2, uv, w(v[m]), paint, dict(id=i[m], q=q[m]), crease=crease, **{a: (b(v[m], i[m]) if callable(b) else b) for a, b in k.items()})
    p.size = size
    return p


def board(c, h, bevel=.8, R=None):
    """a box with cut edges: its middle, half its size, and how it is turned (columns are its own directions)"""
    h = np.asarray(h, float)
    b = min(bevel, h.min() * .9)
    P = []
    for s in np.array(np.meshgrid([-1, 1], [-1, 1], [-1, 1], indexing='ij')).reshape(3, -1).T:
        for k in range(3):
            q = h * s - b * s
            q[k] += b * s[k]
            P.append(q)
    P = np.unique(np.round(P, 6), axis=0)
    hull = trimesh.convex.convex_hull(P)
    v, t = np.asarray(hull.vertices), np.asarray(hull.faces)
    own = v.copy()
    if R is not None:
        v = v @ np.asarray(R, float).T
    return v + np.asarray(c, float), t, own


def lump(points, R=None, at=(0, 0, 0)):
    """the skin round a handful of points"""
    h = trimesh.convex.convex_hull(np.asarray(points, float))
    v, t = np.asarray(h.vertices), np.asarray(h.faces)
    own = v.copy()
    if R is not None:
        v = v @ np.asarray(R, float).T
    return v + np.asarray(at, float), t, own


def rings(R):
    """closes a row of rings (rows x points x 3) into a solid"""
    a, m = R.shape[:2]
    V = np.concatenate([R.reshape(-1, 3), R[:1].mean(1), R[-1:].mean(1)])
    T = []
    for i in range(a - 1):
        for k in range(m):
            p, q, r, s = i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k
            if np.linalg.norm(V[p] - V[r]) <= np.linalg.norm(V[q] - V[s]):
                T += [[p, q, r], [p, r, s]]
            else:
                T += [[p, q, s], [q, r, s]]
    for k in range(m):
        T += [[a * m, (k + 1) % m, k], [a * m + 1, (a - 1) * m + k, (a - 1) * m + (k + 1) % m]]
    return V, np.array(T)


def frame(z, up=(0, 1, 0)):
    """directions of a thing whose own Z looks along `z`"""
    z = unit(z)
    x = unit(np.cross(up, z))
    return np.stack([x, np.cross(z, x), z], 1)


def rope(path, r, m=5):
    v, t = tube(path, r, m)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.asarray(path, float), axis=0), axis=1))])
    a = np.arange(m) / m
    own = np.concatenate([np.stack([np.repeat(k, m), np.tile(a, len(k)), np.zeros(len(k) * m)], 1), [[0, 0, 0], [k[-1], 0, 0]]])
    return v, t, own


def spun(prof, m, at=(0, 0, 0), R=None, half=None):
    """turned on a lathe: (radius, height) from the bottom up, round its own Y"""
    v, t = turned(prof, m)
    own = v.copy()
    if R is not None:
        v = v @ np.asarray(R, float).T
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    return v + np.asarray(at, float), t, own


# ============================================================ paint
_small = {}


def photo(name, u, v, cm):
    """how light a scan is there around 1, already made as coarse as our dots; one repeat every `cm`"""
    k = (name, cm, now['dots'])
    if k not in _small:
        n = max(8, int(round(cm * now['dots'])))
        im = Image.open(os.path.join(SCANS, name + '.png')).convert('RGB').resize((n, n), Image.BOX)
        a = np.asarray(im, float) / 255.
        _small[k] = a / a.mean((0, 1))
    a = _small[k]
    n = len(a)
    return a[(np.asarray(v) / cm * n).astype(int) % n, (np.asarray(u) / cm * n).astype(int) % n]


def flat(p, n):
    """two directions to lay a picture on a solid thing"""
    a = np.abs(n)
    k = a.argmax(-1)
    return np.where(k == 0, p[:, 2], p[:, 0]), np.where(k == 1, p[:, 2], p[:, 1])


def rand(i, j, s=0):
    x = np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453
    return x - np.floor(x)


def pick(m, a, b):
    return np.where(np.asarray(m)[:, None], a, b)


def over(c, new, m):
    m = np.asarray(m, float)[:, None]
    return c * (1 - m) + np.asarray(new, float) * m


def woven(u, v, base, scan='wool', cm=46., strength=1.1, check=.09, patch=2.7):
    """homespun: uneven threads in little squares, some browner, some greyer, over the photographed cloth"""
    i, j = np.floor(u / patch + .35 * rand(np.floor(v / patch), 3.)), np.floor(v / patch)
    r, r2 = rand(i, j), rand(i, j, 5.)
    c = np.asarray(base, float) * (1 + (photo(scan, u, v, cm) - 1) * strength)
    c = c * (1 + check * (r * 2 - 1))[:, None]
    return c * (1 + (r2 - .5)[:, None] * np.array([.08, 0., -.10]) * min(1., check / .09))


def worn(c, a, mud=0., high=34., light=.30, dirt=None):
    """light where it folds out and is rubbed, dark where it folds in, muddy at the bottom"""
    f = np.clip(a.get('fold', np.zeros(len(a['p']))), -1.2, 1.2)
    c = c * (1 + light * np.where(f > 0, f, 1.35 * f))[:, None]
    if mud:
        m = step(high, high - 26, a['p'][:, 1] + 9 * (noise(a['p'], .16) - .5)) * mud
        c = over(c, hexc('#3a2a1c') if dirt is None else dirt, m)
    return c


def stitches(along, across, at, gap=2.2, wide=.55):
    return (np.abs(across - at) < wide) & ((along / gap) % 1 < .55)


def leather(p, n, base, scan='leather', cm=30., sq=.10):
    u, v = flat(p, n)
    return np.asarray(base) * photo(scan, u, v, cm) ** .85 * (1 + sq * (rand(np.floor(u / 2.4), np.floor(v / 2.4)) * 2 - 1))[:, None]


def wood(q, base, scan='planks', cm=40., along=1):
    """grain along one of its own directions"""
    i = [0, 1, 2]
    i.remove(along)
    return np.asarray(base) * photo(scan, q[:, i[0]] + q[:, i[1]], q[:, along], cm)


def iron(p, n, base, scan='rust', cm=24.):
    u, v = flat(p, n)
    return np.asarray(base) * photo(scan, u, v, cm) ** .8


def twisted(q, base, turn=2.4):
    """rope: q is along, round"""
    k = (q[:, 0] / turn + q[:, 1]) % 1
    return np.asarray(base) * photo('hair', q[:, 0], q[:, 1] * 6, 16) * np.where(k < .5, .74, 1.08)[:, None]


# ============================================================ putting it together
def split(v, t, crease):
    """soft normals over a gentle bend, a hard edge over a sharp one"""
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    a = np.linalg.norm(f, axis=1, keepdims=True)
    fn = f / np.maximum(a, 1e-9)
    key = np.unique(np.round(v / 1e-3).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    round_ = [[] for _ in range(key.max() + 1)]
    for i, tri in enumerate(t):
        for x in tri:
            round_[key[x]].append(i)
    out, seen, T = [], {}, np.empty_like(t)
    lim = np.cos(np.radians(crease))
    for i, tri in enumerate(t):
        for c, x in enumerate(tri):
            k = np.array(round_[key[x]])
            k = k[fn[k] @ fn[i] > lim]
            n = unit((fn[k] * a[k]).sum(0) + fn[i] * a[i] * .6)
            h = (x, *np.round(n * 24).astype(int))
            if h not in seen:
                seen[h] = len(out)
                out.append((x, n))
            T[i, c] = seen[h]
    return np.array([o[0] for o in out]), np.array([o[1] for o in out]), T


def shelf(parts, dots):
    """every piece its own rectangle in the picture; None if they don't fit"""
    todo = []
    for q in parts:
        if q.paint is None or hasattr(q, 'like'):
            continue
        if hasattr(q, 'size'):
            q.uv0, q.box = q.uv * q.size, (q.size, q.size)
        else:
            q.uv0 = (q.uv - q.uv.min(0)) * dots * q.dots + 1
            q.box = tuple(int(np.ceil(x)) + 1 for x in q.uv0.max(0))
        if q.box[0] > SIZE:
            return False
        todo.append(q)
    top = np.zeros(SIZE, int)
    for q in sorted(todo, key=lambda q: (-q.box[1], -q.box[0])):
        w, h = q.box[0] + 1, q.box[1] + 1
        w = min(w, SIZE)
        best = min((top[x:x + w].max(), x) for x in range(0, SIZE - w + 1, 2))
        if best[0] + h > SIZE + 1:
            return False
        q.at_xy = (best[1], best[0])
        top[best[1]:best[1] + w] = best[0] + h
    return True


class Sky:
    """how much of its surroundings a spot sees, on the finished figure"""
    def __init__(self, V, T, rays=48):
        self.m = trimesh.Trimesh(V, T, process=False)
        d = np.random.default_rng(1).normal(size=(rays, 3))
        self.d = d / np.linalg.norm(d, axis=1, keepdims=True)

    def __call__(self, p, n, far=60.):
        see, tot = np.zeros(len(p)), np.zeros(len(p))
        for k in self.d:
            q = np.where((n @ k)[:, None] < 0, -k, k)
            c = np.abs(n @ k) * (.75 + .25 * q[:, 1])
            hit = self.m.ray.intersects_any(p + n * .8 + q * .2, q)
            see += c * ~hit
            tot += c
        return see / tot


def fine(q):
    """the triangles of a garment as it fell, for shadows"""
    P, N, _, closed = q.net
    if closed:
        P = np.concatenate([P, P[:, :1]], 1)
    a, b = P.shape[:2]
    i = np.arange(a * b).reshape(a, b)
    A, B, C, E = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    return P.reshape(-1, 3), np.concatenate([np.stack([A, B, C], 1), np.stack([A, C, E], 1)])


def build(f, folder):
    parts = f.parts
    dots = 1.6
    while not shelf(parts, dots):
        dots -= .03
        assert dots > .8, 'too much cloth for one picture'
    now['dots'] = dots
    alone = all(getattr(q, 'mesh', None) for q in parts)    # nobody wears any of it: loose things, each for itself, without bones

    def around(these):
        VV, TT, o = [], [], 0
        for q in these:
            v, t = fine(q) if q.net is not None else (q.v, q.t)
            VV.append(v), TT.append(t + o)
            o += len(v)
        return Sky(np.concatenate(VV), np.concatenate(TT))
    if alone:
        skies = {name: around([q for q in parts if q.mesh == name]) for name in {q.mesh for q in parts}}
    else:                                                   # what has a mesh of its own may be taken off in the game: leaves no shadow on what is under it
        body = around([q for q in parts if not getattr(q, 'mesh', None)])
    im = np.zeros((SIZE, SIZE, 3)) + .2
    groups = {}                                             # a part with a name of its own (`mesh`) becomes a mesh of its own
    for q in parts:
        sky = skies[q.mesh] if alone else body
        out, o = groups.setdefault(getattr(q, 'mesh', None) or f.name.capitalize(), ([[] for _ in range(7)], [0]))
        m, n, t = split(q.v, q.t, q.crease)
        src = getattr(q, 'like', q)
        if q.paint is None:
            uv = np.zeros((len(m), 2))
        else:
            x, y = src.at_xy
            uv = (src.uv0[m] + [x, y]) / SIZE
            if src is q:
                w, h = q.box
                s = max(w, h)
                at = dict(p=q.v[m], n=n, u=q.uv[m][:, 0], v=q.uv[m][:, 1], **{k: a[m] for k, a in q.at.items()})

                def paint(a, q=q, sky=sky):
                    nn = a['n'] / np.maximum(np.linalg.norm(a['n'], axis=1, keepdims=True), 1e-9)
                    relief = 1.
                    if q.net is not None:
                        P, N, F, closed = q.net
                        a['p'] = net_at(P, closed, a['s'], a['t'])
                        a['fold'] = net_at(F, closed, a['s'], a['t'])
                        n2 = net_at(N, closed, a['s'], a['t'])
                        n2 /= np.maximum(np.linalg.norm(n2, axis=1, keepdims=True), 1e-9)
                        if (n2 * nn).sum() < 0:
                            n2 = -n2
                        L = np.stack([np.zeros(len(nn)), np.full(len(nn), .8), .6 * np.sign(nn[:, 2])], 1)
                        relief = 1 + .30 * np.clip(((n2 - nn) * L).sum(1), -1, 1)       # what the few triangles can't show
                        nn = n2
                    a['n'] = nn
                    a['ao'] = sky(a['p'], nn)
                    return q.paint(a) * ((.30 + .76 * a['ao'] ** .85) * relief)[:, None]
                im[y:y + h, x:x + w] = bake(s, src.uv0[m] / s, t, at, paint)[:h, :w]
        g = np.zeros((len(m), 4))
        g[:, 0], g[:, 1], g[:, 2], g[:, 3] = q.shade[m], 0, q.glow[m], 1 - q.lamp[m]
        k, w = four(q.w[m])
        for a, b in zip(out, (q.v[m] * .01 * f.size, n, uv, t + o[0], k, w, g)):
            a.append(b)
        o[0] += len(m)
    G = Glb()
    skin = None if alone else G.skeleton(f.names, f.parents, [f.where[b] * .01 * f.size for b in f.names])
    paint = G.material(f.name)
    for name, (out, _) in groups.items():
        v, n, uv, t, k, w, g = [np.concatenate(a) for a in out]
        G.add(name, v, n, uv, t, paint, *(() if alone else (skin, k, w)), colours=g)
    G.save(os.path.join(folder, f.name + '.glb'))
    picture(os.path.join(folder, f.name + '.png'), im)
    if '--parts' in sys.argv:
        for q in parts:
            print('   %5d  %s' % (len(q.t), getattr(q.paint, '__name__', '-')), getattr(q, 'box', ''))
    size = {name: sum(len(x) for x in out[3]) for name, (out, _) in groups.items()}
    high = max(x[:, 1].max() for out, _ in groups.values() for x in out[0])
    print('%s: %s triangles, %d points, %d bones, %.2f dots a cm, %.2f m high' % (f.name, ' + '.join(map(str, size.values())), sum(o[0] for _, o in groups.values()), len(f.names), dots, high))


def peek(folder, name, path, size=(300, 520), angles=(25, 90, 180, 300), zoom=1., high=None, mesh=0):
    """a quick look from a few sides without the game. mesh: which one of the file"""
    import json, struct
    b = open(os.path.join(folder, name + '.glb'), 'rb').read()
    k = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + k])
    raw = b[28 + k:]
    pr = j['meshes'][mesh]['primitives'][0]

    def get(i, ty, c):
        a = j['accessors'][i]
        o = j['bufferViews'][a['bufferView']]['byteOffset']
        return np.frombuffer(raw, ty, a['count'] * c, o).reshape(-1, c)
    A = pr['attributes']
    v, n, uv = get(A['POSITION'], 'f', 3) * 100., get(A['NORMAL'], 'f', 3), get(A['TEXCOORD_0'], 'f', 2)
    g = get(A['COLOR_0'], 'B', 4) / 255.
    t = get(pr['indices'], 'I', 1).reshape(-1, 3).astype(int)
    im = np.asarray(Image.open(os.path.join(folder, name + '.png')).convert('RGB'), float) / 255.
    m = trimesh.Trimesh(v, t, process=False)
    W, H = size
    cm = 225. / H / zoom
    mid = 100. if high is None else high
    sheet = []
    for a in np.radians(angles):
        eye, right = V3(np.sin(a), 0, -np.cos(a)), V3(-np.cos(a), 0, -np.sin(a))
        eye2 = unit(eye + (0, .16, 0))
        up = np.cross(right, -eye2) * -1
        up = up if up[1] > 0 else -up
        X, Y = np.meshgrid((np.arange(W) + .5 - W / 2) * cm, (H / 2 - np.arange(H) - .5) * cm)
        O = (X.ravel()[:, None] * right + Y.ravel()[:, None] * up) + eye2 * 300 + (0, mid, 0)
        loc, ray, tri = m.ray.intersects_location(O, np.repeat(-eye2[None], len(O), 0), multiple_hits=False)
        c = np.full((W * H, 3), .19)
        bc = trimesh.triangles.points_to_barycentric(v[t[tri]], loc)
        q = lambda z: (z[t[tri]] * bc[..., None]).sum(1)
        nn, tt, gg = q(n), q(uv), q(g)
        tx = im[(tt[:, 1] * SIZE).astype(int).clip(0, SIZE - 1), (tt[:, 0] * SIZE).astype(int).clip(0, SIZE - 1)]
        back = (nn @ eye2) < 0
        L = unit(eye * .8 + right * -.7 + V3(0, .9, 0))
        l = .42 + .85 * np.clip(nn @ L, 0, 1)
        l = np.where(back, .16, l)
        c[ray] = np.clip(tx * (gg[:, 0] * l)[:, None] * 1.25 + tx * (1 - gg[:, 3:4]) * [1.3, .8, .35], 0, 1)
        sheet.append(c.reshape(H, W, 3))
    Image.fromarray((np.concatenate(sheet, 1) ** .9 * 255).astype(np.uint8)).save(path)
