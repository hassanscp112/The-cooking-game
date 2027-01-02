"""The sky's own picture, 512 x 512, without a seam: r heaps, g their small bulges, b veils drawn out by the wind, a where much and where little is gathered.
Each is spread evenly from 0 to 1: of `r > 1 - c` just the share c is true, so a cloud cover of c covers c of the sky. air.gd reads the same picture to know when the sun goes."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import map_coordinates
N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/great/air/")
rng = np.random.default_rng(11)
Y, X = np.mgrid[0:N, 0:N] / N


def worley(k, seed):                                        # how near the nearest of k x k strewn points is, over the seam too
    r = np.random.default_rng(seed); p = (np.mgrid[0:k, 0:k].reshape(2, -1).T + r.random((k * k, 2))) / k
    d = np.full((N, N), 9.0)
    for y, x in p:
        dy = np.abs(Y - y); dx = np.abs(X - x)
        d = np.minimum(d, np.hypot(np.minimum(dy, 1 - dy), np.minimum(dx, 1 - dx)))
    return 1 - np.clip(d * k / 1.1, 0, 1)


def soft(power, low, seed, along=(1, 1)):                    # noise by its waves: how much each size counts, the largest wave left in
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N) * N
    q = np.hypot(f[:, None] * along[0], f[None] * along[1]); q[0, 0] = 1
    s = np.where(q < low, 0, q ** -power); s[0, 0] = 0
    a = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * s).real
    return a / a.std()


def even(a):                                                  # each value becomes its rank
    return (np.argsort(np.argsort(a.ravel(), kind="stable"), kind="stable") / (N * N - 1)).reshape(N, N)


def bent(a, by, seed):
    u, v = soft(2.4, 2, seed), soft(2.4, 2, seed + 1)
    return map_coordinates(a, [(Y * N + u * by) % N, (X * N + v * by) % N], order=1, mode="grid-wrap")


bulge = .50 * worley(7, 1) + .27 * worley(15, 2) + .15 * worley(31, 3) + .08 * worley(63, 4)
r = even(bent(bulge, 9, 20) + .085 * soft(1.9, 2, 5))
g = even(.6 * worley(24, 6) + .4 * worley(50, 7))
b = even(bent(soft(1.75, 2, 8, (3.2, 1)), 16, 30))
a = even(soft(2.3, 1, 9))
Image.fromarray((np.stack([r, g, b, a], -1) * 255).round().astype(np.uint8)).save(OUT + "sky.png", optimize=True)
