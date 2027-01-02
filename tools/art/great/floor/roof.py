"""What hangs over the floor, as pictures: the gaps in the roof of leaves, a bough's leaves for the crowns, and the folds of running water.

    python3 roof.py             # some seconds, writes game/assets/great/floor/{gaps,bough,waves}.png
"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import tiles as T


def gaps():
    """12 x 12 m. Every small hole between leaves draws a round picture of the sun, 15 to 20 cm wide at this height, soft at its rim.
    Holes come in flocks, where two crowns meet; between them it is closed"""
    S = 1024
    r = np.random.default_rng(4)
    flock = nd.gaussian_filter(r.standard_normal((S, S)), 62, mode="wrap"); flock /= flock.std()
    a = np.zeros((S, S), np.float32)
    px = S / 12
    n = 0
    while n < 620:
        y, x = r.integers(S, size=2)
        if r.random() > 1 / (1 + np.exp(-(flock[y, x] - 1.0) * 5)):
            continue
        n += 1
        w = r.uniform(.07, .13) * px * (1 if r.random() < .8 else 1.9)
        k = int(w * 2.2) + 2
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1]
        d = np.hypot(xx, yy) / w
        at = np.ix_((yy[:, 0] + y) % S, (xx[0] + x) % S)
        a[at] += np.clip(1.35 - d, 0, 1) * r.uniform(.6, 1.0)
    a = np.clip(a, 0, 1)
    soft = nd.gaussian_filter(r.standard_normal((S, S)), 20, mode="wrap"); soft = soft / soft.std() * .22 + .5
    im = np.stack([a, soft.clip(0, 1), (flock * .2 + .5).clip(0, 1)], -1)
    T.save("gaps", im)


def bough():
    """four boughs' ends seen from above, 2 x 2, each with its leaves left and right of every twig"""
    L = [(c, m) for c, m in T.cut("scans/leaves_beech")]
    S = 512
    im = np.zeros((2 * S, 2 * S, 4), np.float32)
    for k in range(4):
        r = np.random.default_rng(k)
        o = np.zeros((S, S, 4), np.float32)
        for t in range(19):
            s = .05 + .92 * t / 18
            e = -1 if t % 2 else 1
            y, x = S * (.99 - .93 * s), S / 2 + 12 * np.sin(s * 5 + k)
            l = S * .46 * np.sin(np.clip(.25 + s * .72, 0, 1) * np.pi) ** .7 * r.uniform(.75, 1.05)
            a = np.deg2rad(r.uniform(38, 62)) * e
            for j in range(int(l / 11) + 1):
                u = j * 11 + 5
                g = -1 if j % 2 else 1
                leaf(o, L[r.integers(len(L))], x + np.sin(a) * u, y - np.cos(a) * u, np.rad2deg(-a) - g * 48, r.uniform(21, 32), r)
        im[k // 2 * S:k // 2 * S + S, k % 2 * S:k % 2 * S + S] = o
    T.bleed(im)
    T.save("bough", im[..., :3], im[..., 3])


def leaf(o, l, x, y, turn, px, r):
    c, m = T.turned((l[0], l[1], 0), turn, px)
    g = (c @ T.GREY)[..., None]
    c = np.array([.23, .30, .085]) * (g / max(.05, (g * m[..., None]).sum() / m.sum())) ** 1.4 * r.uniform(.7, 1.15)
    h, w = m.shape
    a = np.deg2rad(turn)
    y0, x0 = int(y - h / 2 - np.cos(a) * px * .45), int(x - w / 2 - np.sin(a) * px * .45)
    if y0 < 2 or x0 < 2 or y0 + h > o.shape[0] - 2 or x0 + w > o.shape[1] - 2:
        return
    s = np.s_[y0:y0 + h, x0:x0 + w]
    k = (m > .5)[..., None]
    o[s] = np.where(k, np.dstack([c, m]), o[s] * [.9, .9, .9, 1])


def waves():
    S = 256
    f = np.fft.fftfreq(S)[:, None] * S, np.fft.fftfreq(S)[None] * S
    d = np.hypot(*f)
    amp = np.where((d > 2) & (d < 40), np.maximum(d, 1) ** -1.35, 0)
    h = np.fft.ifft2(np.fft.fft2(np.random.default_rng(1).standard_normal((S, S))) * amp).real
    h /= h.std()
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)), (np.roll(h, -1, 0) - np.roll(h, 1, 0))
    T.save("waves", np.stack([gx / gx.std() * .16 + .5, gy / gy.std() * .16 + .5, h * .16 + .5], -1).clip(0, 1))


if __name__ == "__main__":
    gaps(); bough(); waves()
