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
def _view(z, col, wet, org, line, dx, eye, fwd, right, upv, fov, w, h, far, fog, sky):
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
                X, Q = eye[0] + d[0] * t + org[0], eye[2] + d[2] * t + org[1]; g = 1.; px = 2 * k / w * t / max(abs(d[1]), .15) * 1.1           # lines every 10 m and, near by, every 2 m, so that one sees how big things are
                if line > 0 and _at(wet, x, q) < .5:
                    for a_ in (X, Q):
                        v = abs(a_ / 10 - np.round(a_ / 10)) * 10; u = max(.04, px * .5); g -= line * max(0., 1 - v / u) * min(1., .05 / u * 2.5 + .15)
                        if t < 90: v = abs(a_ / 2 - np.round(a_ / 2)) * 2; u = max(.02, px * .5); g -= line * .45 * max(0., 1 - v / u) * min(1., .03 / u * 2) * (1 - t / 90)
                for e in range(3): out[r, c, e] = _at(col[e], x, q) * (1 - f) * max(g, .3) + sky[0][e] * f
            else: out[r, c] = s
    return out


def colours(f, grey=.62):
    """grey ground in the sun, standing and running water a little blue, bare rock a little darker. f: what ground.finish gives"""
    z = f['z']; dx = f['dx']; wet = np.isfinite(f['water']) & (f['water'] > z); top = np.where(wet, f['water'], z); gz, gx = np.gradient(top, dx); n = 1 / np.sqrt(gx * gx + gz * gz + 1); sun = np.clip((-gx * SUN[0] - gz * SUN[2] + SUN[1]) * n, 0, 1) * _shadow(top.astype('f8'), dx, SUN, 400.)
    hollow = np.clip(1 - .35 * np.clip((ndimage.gaussian_filter(top, 6 / dx) - top) / 1.5, -.3, 1), .6, 1.1); light = (.42 + .85 * sun) * hollow * (.85 + .15 * n); c = np.stack([light * grey] * 3); c *= 1 - .22 * f['bare']
    deep = np.clip((top - z) / 1.2, 0, 1); w = np.stack([.30 - .1 * deep, .40 - .1 * deep, .50 - .08 * deep]) * (.55 + .5 * sun); return np.where(wet, w, c).astype('f8'), top.astype('f8')


def picture(c): return Image.fromarray((np.clip(c, 0, 1) ** (1 / 1.25) * 255).astype('u1'))


def above(f, box=None):
    """straight from above, a pixel for every point"""
    c, _ = colours(f); return picture(np.moveaxis(c, 0, -1))


def view(f, eye, to, fov=60, size=(1600, 900), far=4000., fog=5000., up_=1.7, over=1, ready=None, line=.5):
    """eye, to: (x, z) in metres of the game; the eye stands up_ metres over the ground (or water)"""
    c, top = ready or colours(f); dx = f['dx']; wet = (top > f['z'] + .01) * 1.; X0, Z0 = f['X'][0], f['Z'][0]; h = lambda p: _at(top, (p[0] - X0) / dx, (p[1] - Z0) / dx); e = np.array([eye[0] - X0, h(eye) + up_, eye[1] - Z0]); t = np.array([to[0] - X0, h(to) if len(to) < 3 else to[2], to[1] - Z0]); d = t - e; d /= np.linalg.norm(d)
    r = np.cross(d, [0, 1., 0]); r /= np.linalg.norm(r); u = np.cross(r, d); w, hh = size; o = _view(top, c, wet, np.array([X0, Z0]), line, dx, e, d, r, u, np.radians(fov), w * over, hh * over, far, fog, np.array([[.80, .83, .86], [.50, .62, .76]])); im = picture(o); return im if over == 1 else im.resize(size, Image.LANCZOS)


def inside(f, box):
    """the tables without their margin"""
    k = int(round((box[0] - f['X'][0]) / f['dx'])); return {n: (v[k:-k, k:-k] if getattr(v, 'ndim', 0) == 2 and v.shape[0] == len(f['Z']) else v[k:-k] if n in 'XZ' else v) for n, v in f.items()}


def best_places(f, box, many=3):
    """where to stand: on dry ground, water a little way ahead, high ground behind it. Gives (eye, look at)"""
    z = f['z']; dx = f['dx']; k = int(round((box[0] - f['X'][0]) / dx)); q = int(8 / dx); h = z[k:-k:q, k:-k:q]; wet = (np.isfinite(f['water']) & (f['flow'] > 3))[k:-k:q, k:-k:q]; any_ = ndimage.maximum_filter(np.isfinite(f['water']) * 1., int(7 / dx))[k:-k:q, k:-k:q] > 0; n = len(h); X, Z = f['X'][k:-k:q], f['Z'][k:-k:q]; score = np.full(h.shape + (16,), -9.); i, j = np.mgrid[0:n, 0:n]
    for a in range(16):
        dz, dx_ = np.sin(a * np.pi / 8), np.cos(a * np.pi / 8); near, sky, block = np.zeros(h.shape), np.full(h.shape, -.1), np.full(h.shape, -1.)
        for r in (2, 3, 4, 6, 8, 12, 17, 24, 33, 45):
            I, J = (i + dz * r).round().astype(int), (j + dx_ * r).round().astype(int); ok = (I >= 0) & (J >= 0) & (I < n) & (J < n); I, J = np.clip(I, 0, n - 1), np.clip(J, 0, n - 1); e = np.where(ok, (h[I, J] - h - 1.7) / (r * 8), -.2)
            if r < 9: near += (wet[I, J] & ok & (e > block - .02) & (e > -.35)) * (.5 if r < 7 else .3); block = np.maximum(block, e)
            else: sky = np.maximum(sky, np.where(e > block, e, -.1))
        score[..., a] = 1.3 * np.minimum(near, 1.2) + 1.5 * np.minimum(sky, .35) - 3 * np.maximum(block - .06, 0) - 9. * any_
    out = []
    for _ in range(many): I, J, a = np.unravel_index(score.argmax(), score.shape); out.append(((X[J], Z[I]), (X[J] + 200 * np.cos(a * np.pi / 8), Z[I] + 200 * np.sin(a * np.pi / 8)), h[I, J])); score[max(I - 40, 0):I + 41, max(J - 40, 0):J + 41] = -9
    return out


def sheet(s, f, far, box, to):
    """map.png straight from above, air.png from the south-west corner, walk_1.png ... from a walker's eyes"""
    r = colours(f); k = int(round((box[0] - f['X'][0]) / f['dx'])); picture(np.moveaxis(r[0][:, k:-k, k:-k], 0, -1)).save(f'{to}/map.png'); w = box[2] - box[0]
    told = getattr(s, 'told', s.h); n = k and r[0].shape[1] - 2 * k; i, j = (((np.arange(n) * f['dx'] + b - o) / s.cell).astype(int) for b, o in ((box[1], s.z0), (box[0], s.x0))); wet = s.sea | s.lake; top = np.where(wet, s.level, told); gz, gx = np.gradient(top, s.cell); light = .42 + .85 * np.clip((-gx * SUN[0] - gz * SUN[2] + SUN[1]) / np.sqrt(gx * gx + gz * gz + 1), 0, 1); c = np.stack([light * .62] * 3); q = np.clip(np.log10(np.maximum(getattr(s, 'water', s.area * 0), 1e-3)) / 2.5, 0, 1) * ~wet; c = c * (1 - q) + np.array([.1, .2, .4])[:, None, None] * q; c = np.where(wet, np.array([.2, .3, .42])[:, None, None], c)
    both = np.ones((3, n, 2 * n + 16)); both[:, :, :n] = c[:, i][:, :, j]; both[:, :, n + 16:] = r[0][:, k:-k, k:-k][:, :n, :n]; picture(np.moveaxis(both, 0, -1)).save(f'{to}/told_and_made.png')        # left what the world says, right the ground
    if 'kind' in f: from ground_top import bare; q = np.s_[k:-k, k:-k]; bare({n: f[n][q] for n in ('z', 'water', 'damp', 'kind')}, (r[0][(slice(None),) + q], None)).save(f'{to}/soil.png')
    view(f, (box[0] + .12 * w, box[3] - .02 * w), (box[0] + .55 * w, box[1] + .45 * w), up_=.13 * w, ready=r, over=2, line=0).save(f'{to}/air.png')
    for i, (e, t, h) in enumerate(best_places(f, box)): view(f, e, (*t, h + 9.), ready=r, over=2, fov=70).save(f'{to}/walk_{i + 1}.png')
