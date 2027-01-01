"""Grey pictures of made ground: from above, from the air, and from a walker's eyes."""
import numpy as np
from numba import njit, prange
from PIL import Image
from scipy import ndimage

SUN = np.array([-.55, .45, -.70]) / np.linalg.norm([-.55, .45, -.70])            # towards the sun: x east, y up, z south. From the north-west, as on maps


@njit(cache=True)
def _at(z, x, y):
    n, m = z.shape; x = min(max(x, 0.), m - 1.001); y = min(max(y, 0.), n - 1.001); j, i = int(x), int(y); u, v = x - j, y - i
    return (z[i, j] * (1 - u) + z[i, j + 1] * u) * (1 - v) + (z[i + 1, j] * (1 - u) + z[i + 1, j + 1] * u) * v


@njit(cache=True, parallel=True)
def _shadow(z, dx, s, far):
    """1 in the sun, 0 in shade, soft at the rim"""
    n, m = z.shape; out = np.ones((n, m), np.float32); h = np.hypot(s[0], s[2]); a, b, c = s[0] / h, s[2] / h, s[1] / h; top = z.max()
    for i in prange(n):
        for j in range(m):
            t = 1.5; best = 1.
            while t < far / dx:
                y = z[i, j] + .02 + t * dx * c
                if y > top: break
                x_, y_ = j + a * t, i + b * t
                if x_ < 0 or y_ < 0 or x_ > m - 1 or y_ > n - 1: break
                g = (y - _at(z, x_, y_)) / (t * dx) * 25 + .5
                if g < best: best = g
                if best <= 0: break
                t *= 1.06; t += .4
            out[i, j] = max(best, 0.)
    return out


@njit(cache=True, parallel=True)
def _view(z, col, dx, eye, fwd, right, upv, fov, w, h, far, fog, sky):
    n, m = z.shape; out = np.empty((h, w, 3), np.float32); k = np.tan(fov / 2)
    for r in prange(h):
        for c in range(w):
            a, b = (2 * (c + .5) / w - 1) * k, (1 - 2 * (r + .5) / h) * k * h / w; d = fwd + a * right + b * upv; d /= np.sqrt((d * d).sum()); t = .3; last = 0.; hit = False
            while t < far:
                x, y, q = eye[0] + d[0] * t, eye[1] + d[1] * t, eye[2] + d[2] * t
                if x < 0 or q < 0 or x > (m - 1) * dx or q > (n - 1) * dx: break
                g = y - _at(z, x / dx, q / dx)
                if g < 0:
                    lo, hi = last, t
                    for _ in range(12):
                        mid = (lo + hi) / 2
                        if eye[1] + d[1] * mid < _at(z, (eye[0] + d[0] * mid) / dx, (eye[2] + d[2] * mid) / dx): hi = mid
                        else: lo = mid
                    t = hi; hit = True; break
                last = t; t += max(.35 * g, .12 + .0025 * t)
            s = sky[0] + (sky[1] - sky[0]) * max(d[1], 0.) ** .5
            if hit:
                f = 1 - np.exp(-(t / fog) ** 1.3); x, q = (eye[0] + d[0] * t) / dx, (eye[2] + d[2] * t) / dx
                for e in range(3): out[r, c, e] = _at(col[e], x, q) * (1 - f) + sky[0][e] * f
            else: out[r, c] = s
    return out


def colours(f, grey=.62):
    """grey ground in the sun, standing and running water a little blue, bare rock a little darker. f: what ground.finish gives"""
    z = f['z']; dx = f['dx']; wet = np.isfinite(f['water']) & (f['water'] > z); top = np.where(wet, f['water'], z); gz, gx = np.gradient(top, dx); n = 1 / np.sqrt(gx * gx + gz * gz + 1); sun = np.clip((-gx * SUN[0] - gz * SUN[2] + SUN[1]) * n, 0, 1) * _shadow(top.astype('f8'), dx, SUN, 400.)
    hollow = np.clip(1 - .35 * np.clip((ndimage.gaussian_filter(top, 6 / dx) - top) / 1.5, -.3, 1), .6, 1.1); light = (.34 + .9 * sun) * hollow; c = np.stack([light * grey] * 3); c *= 1 - .22 * f['bare']
    deep = np.clip((top - z) / 1.2, 0, 1); w = np.stack([.30 - .1 * deep, .40 - .1 * deep, .50 - .08 * deep]) * (.55 + .5 * sun); return np.where(wet, w, c).astype('f8'), top.astype('f8')


def picture(c): return Image.fromarray((np.clip(c, 0, 1) ** (1 / 1.25) * 255).astype('u1'))


def above(f, box=None):
    """straight from above, a pixel for every point"""
    c, _ = colours(f); return picture(np.moveaxis(c, 0, -1))


def view(f, eye, to, fov=60, size=(1600, 900), far=4000., fog=5000., up_=1.7, over=1, ready=None):
    """eye, to: (x, z) in metres of the game; the eye stands up_ metres over the ground (or water)"""
    c, top = ready or colours(f); dx = f['dx']; X0, Z0 = f['X'][0], f['Z'][0]; h = lambda p: _at(top, (p[0] - X0) / dx, (p[1] - Z0) / dx); e = np.array([eye[0] - X0, h(eye) + up_, eye[1] - Z0]); t = np.array([to[0] - X0, h(to) if len(to) < 3 else to[2], to[1] - Z0]); d = t - e; d /= np.linalg.norm(d)
    r = np.cross(d, [0, 1., 0]); r /= np.linalg.norm(r); u = np.cross(r, d); w, hh = size; o = _view(top, c, dx, e, d, r, u, np.radians(fov), w * over, hh * over, far, fog, np.array([[.80, .83, .86], [.50, .62, .76]])); im = picture(o); return im if over == 1 else im.resize(size, Image.LANCZOS)
