"""Hay as a tile: stalks cut one by one out of two CC0 photo scans (dry grass and an old reed roof) and thrown over each other, most of them lying flat, as hay settles.
2 x 2 metres, 128 dots a metre, can be laid again and again. It is the 25th tile: run this after tiles.py.
    python hay_tile.py SCANS/grass_withered/colour.jpg SCANS/reed_thatch game/assets/village/tiles.png"""
import os
import sys

import numpy as np
from PIL import Image

SIZE, K = 256, 4


def stalks(img, g, n, long, wide):
    """strips out of a photo, their grain along them"""
    h, w = img.shape[:2]
    for _ in range(n):
        l, b = int(long[0] + (long[1] - long[0]) * g.random()), int(wide[0] + (wide[1] - wide[0]) * g.random())
        x, y = g.integers(0, w - b), g.integers(0, h - l)
        yield img[y:y + l, x:x + b].transpose(1, 0, 2)                    # along x now


def tile(grass, reed, seed=5, many=5200):
    g = np.random.default_rng(seed)
    read = lambda p: np.asarray(Image.open(p).convert('RGB'), float) / 255
    a, r = read(grass), read(os.path.join(reed, 'colour.jpg'))
    a = a[:, : a.shape[1] // 2][:640]                                      # few fallen leaves lie here
    N = SIZE * K
    base = np.asarray(Image.fromarray((a[:512, :512] * 255).astype(np.uint8)).resize((N, N), Image.LANCZOS), float) / 255
    out = base.mean(-1, keepdims=True) * np.array([.62, .50, .30]) * .60   # what lies deeper is darker
    hue = np.array([[1.00, .80, .47], [.93, .77, .45], [.86, .78, .48], [1.05, .88, .58], [.80, .62, .36]])
    r = r / r.mean()
    for i, s in enumerate(stalks(r, g, many, (70, 210), (6, 13))):
        t = i / many                                                       # the last ones lie on top, in the light
        ang = g.normal() * .55 + (np.pi if g.random() < .5 else 0) if g.random() < .8 else g.random() * 6.28
        bend = g.normal() * .0035
        L, B = s.shape[1], s.shape[0]
        x = np.arange(L) - L / 2
        c = hue[g.integers(5)] * (.42 + .50 * t + .16 * g.random())
        x0, y0 = g.random(2) * N
        ca, sa = np.cos(ang), np.sin(ang)
        for k in range(-2, B + 3):
            v = k - B / 2
            yy = v + bend * x * x
            X = np.round(x0 + ca * x - sa * yy).astype(int) % N
            Y = np.round(y0 + sa * x + ca * yy).astype(int) % N
            if k < 0 or k >= B:
                if k >= B:
                    out[Y, X] *= .80                                       # its shadow on those below
                continue
            lit = 1.10 - .38 * k / B
            q = np.clip(s[k].mean(-1, keepdims=True), .55, 1.35) ** .6
            for dx in (0, 1):
                out[Y, (X + dx) % N] = c * q * lit
    out = out.reshape(SIZE, K, SIZE, K, 3).mean((1, 3))
    return np.clip(out, 0, 1)


TINT, FULL = np.array([.46, .485, .435]), .74                  # greener and darker than the straw: this is not a bright game

if __name__ == '__main__':
    p = tile(*sys.argv[1:3])
    g = p.mean(-1, keepdims=True)
    p = np.clip((g + (p - g) * FULL) * TINT, 0, 1)
    old = np.asarray(Image.open(sys.argv[3]).convert('RGB'))[:24 * SIZE]
    Image.fromarray(np.concatenate([old, (p * 255 + .5).astype(np.uint8)])).save(sys.argv[3], optimize=True)
    print('mean', p.mean((0, 1)))
