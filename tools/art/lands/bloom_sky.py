"""The sky of the flower hills: fair-weather clouds made of balls, flat below, all at one height. After heaps() of the farm meadow (tools/art/lands/meadow.py on its branch), with smaller
heaps in rows, as they stand over hills in spring. One seed is one sky: look at all of it after changing the seed, for faces (two dark hollows in a light one) and for heads on a neck."""
import numba
import numpy as np
from scipy import ndimage

from landkit import step


@numba.njit(parallel=True, cache=True, fastmath=True)
def _heaps(w, h, balls, first, box, wob):
    """what one sees in every direction of heaps that are made of balls and flat below: to the right, up, how deep it lies, how much, which heap"""
    out = np.zeros((h, w, 5), np.float32)
    for i in numba.prange(h):
        up0 = (1 - (i + .5) / h) * np.pi / 2
        for j in range(w):
            az0 = (j + .5) / w * 2 * np.pi
            for c in range(len(box)):                          # the nearest one first
                far, mid, wide, lo, hi, base, tall = box[c]
                da = (az0 - mid + 3 * np.pi) % (2 * np.pi) - np.pi
                if abs(da) > wide or up0 < lo or up0 > hi:
                    continue
                k = wob[(i * 3 + c * 97) % wob.shape[0], (j * 3 + c * 211) % wob.shape[1]]
                m = wob[(i + c * 31) % wob.shape[0], (j + c * 57) % wob.shape[1]]
                size = tall / far
                az = az0 + (k[0] * .03 + m[0] * .05) * size / max(np.cos(up0), .3)
                up = up0 + (k[1] * .02 + m[1] * .025) * size
                dx, dy, dz = np.cos(az) * np.cos(up), np.sin(up), np.sin(az) * np.cos(up)
                best, at = 1e9, -1
                under = base / max(dy, 1e-4)                   # where the look comes through the flat underside
                flat = False
                for b in range(first[c], first[c + 1]):
                    x, y, z, r = balls[b, 0], balls[b, 1], balls[b, 2], balls[b, 3]
                    t = x * dx + y * dy + z * dz
                    q = r * r - (x * x + y * y + z * z - t * t)
                    if q <= 0:
                        continue
                    q = np.sqrt(q)
                    if t - q > under:
                        if t - q < best:
                            best, at, flat = t - q, b, False
                    elif t + q > under and under < best:
                        best, at, flat = under, b, True
                if at < 0:
                    continue
                px, py, pz = dx * best, dy * best, dz * best
                if flat:
                    nx, ny, nz, deep = 0., -1., 0., 1.
                else:
                    nx, ny, nz = 0., 0., 0.
                    for (l, g) in ((0, .55), (4, .65), (8, .45)):      # its own small ball, the bigger one it sits on, the whole heap
                        ox, oy, oz = px - balls[at, l], py - balls[at, l + 1], pz - balls[at, l + 2]
                        s = g / (np.sqrt(ox * ox + oy * oy + oz * oz) + 1e-6)
                        nx, ny, nz = nx + ox * s, ny + oy * s, nz + oz * s
                    deep = min(max(1.05 - (py - base) / tall * 1.5, 0.), 1.)
                s = 1 / (np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6)
                nx, ny, nz = nx * s, ny * s, nz * s
                out[i, j, 0] = -np.sin(az) * nx + np.cos(az) * nz
                out[i, j, 1] = -np.cos(az) * np.sin(up) * nx + np.cos(up) * ny - np.sin(az) * np.sin(up) * nz
                out[i, j, 2] = deep
                out[i, j, 3] = 1.
                out[i, j, 4] = c + 1
                break
    return out


def heaps(seed=7, base=900., wide=2048, many=170, near=2900., out=21000.):
    """the fair-weather clouds of a summer noon: broad heaps like cauliflowers, all of them flat below at the same height, with much blue between them.
    Never a single ball on a neck (a head), never two dark hollows in a light one (a face), never a smooth cone (a hood)"""
    g = np.random.default_rng(seed)
    who = []
    for i in range(9000):
        big = i < 900                                          # the big near ones first, else the far rows leave them no room
        if big and len(who) == 7:
            continue
        r, a = np.sqrt(g.uniform(near ** 2, (8500 if big else out) ** 2)), g.uniform(0, 2 * np.pi)
        size = g.uniform(1100, 1750) if big else g.uniform(700, 1750) * (1 if g.random() < .7 else .45)
        x, z = r * np.cos(a), r * np.sin(a)
        if len(who) == many or size > r * .46 or any(np.hypot(x - q[0], z - q[1]) < 1.12 * (size + q[2]) for q in who):
            continue
        # no heap stands straight over another one: a broad one on a stalk is a mushroom of smoke, a small one on top of others a head. Only the low rows far off may overlap at their ends
        def clear(q):
            r1 = np.hypot(q[0], q[1])
            apart = np.abs((a - np.arctan2(q[1], q[0]) + 3 * np.pi) % (2 * np.pi) - np.pi) / (size / r + q[2] / r1)
            return apart > (.98 if min(r, r1) < 9500 else .62 if min(r, r1) < 16000 else .3)
        if all(clear(q) for q in who):
            who.append((x, z, size))
    if seed == 33:                                             # one near heap showed its dark underside like an open mouth
        who = [q for q in who if np.hypot(q[0], q[1]) > 8500 or abs(np.arctan2(q[1], q[0]) % (2 * np.pi) - 2.14) > .15]
    who.sort(key=lambda q: np.hypot(q[0], q[1]) - q[2])
    balls, first, box = [], [0], []
    for x, z, size in who:
        turn, slim = g.uniform(0, np.pi), g.uniform(.5, .8)
        tall = size * g.uniform(.40, .66)
        mine = []
        for k in range(24):
            rho, a = .84 * np.sqrt((k + .5) / 24), k * 2.4 + g.uniform(-.4, .4)
            r = size * g.uniform(.19, .32) * (1 - .38 * rho)
            u, v = size * rho * np.cos(a), size * rho * slim * np.sin(a)
            c = np.array([x + u * np.cos(turn) - v * np.sin(turn), base + r * .2 + tall * .75 * (1 - rho ** 2) * g.uniform(.25, 1.), z + u * np.sin(turn) + v * np.cos(turn)])
            whole = (x, base + tall * .2, z)
            mine.append((*c, r, *c, r, *whole))
            for _ in range(11):
                o = g.normal(size=3)
                o[1] = abs(o[1]) * .9
                o /= np.linalg.norm(o)
                mine.append((*(c + o * r * .80), r * g.uniform(.28, .46), *c, r, *whole))
        balls += mine
        first.append(len(balls))
        m = np.array(mine)
        far = np.hypot(x, z)
        top = (m[:, 1] + m[:, 3]).max()
        box.append((far, np.arctan2(z, x) % (2 * np.pi), 1.35 * size / max(far - size, 300), np.arctan2(base, far + 1.4 * size) - .02, np.arctan2(top, max(far - 1.3 * size, 200)) + .05, base, top - base))
    n = 512
    wob = np.stack([_round(n, i, g) for i in range(2)], -1)
    p = _heaps(wide * 2, wide // 2, np.array(balls), np.array(first), np.array(box), wob).astype(float)
    a = p[..., 3:4]
    q = np.concatenate([p[..., :3] * a, a], -1)
    q = (q[::2, ::2] + q[1::2, ::2] + q[::2, 1::2] + q[1::2, 1::2]) / 4
    soft = ndimage.gaussian_filter(q, (1.1, 1.1, 0), mode=('nearest', 'wrap', 'nearest'))
    n = soft[..., :3] / np.maximum(soft[..., 3:], 1e-3)
    n[..., :2] += g.normal(0, .05, n.shape[:2] + (2,))         # its steps of light end in dots and not in lines like on a map
    a = np.floor(np.clip((soft[..., 3] - .22) / .5, 0, 1) * 4 + .5) / 4
    n[..., 2] *= step(.0, 1., ndimage.gaussian_filter(a, 5, mode=('nearest', 'wrap'))) * .9         # thin at its rim, there the sun comes through
    out_ = np.dstack([np.clip(n[..., :2] * .5 + .5, 0, 1), np.clip(n[..., 2], 0, 1), a])
    return (out_ * 255 + .5).astype(np.uint8)


def _round(n, i, g):
    """noise that goes on over its edges, about -1 to 1"""
    out = np.zeros((n, n))
    for s, k in ((26, 1.), (11, .6), (5, .35)):
        q = ndimage.gaussian_filter(g.normal(size=(n, n)), s, mode='wrap')
        out += k * q / q.std()
    return out / 1.6
