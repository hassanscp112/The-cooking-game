"""What hangs over the floor, as pictures: the gaps in the roof of leaves, a bough's leaves for the crowns, and the folds of running water.

    python3 roof.py             # some seconds, writes game/assets/great/floor/{gaps,bough,waves}.png
"""
import numpy as np
from PIL import Image, ImageDraw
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
    """four boughs seen from above, 2 x 2, laid out of the grown beech's own sprays (great/trees/beech_leaves.png): a crooked limb, side twigs of uneven length, holes between"""
    L = np.asarray(Image.open(T.OUT + "/../trees/beech_leaves.png").convert("RGBA"))
    n = L.shape[0] // 2
    L = [Image.fromarray(L[a * n:a * n + n, b * n:b * n + n]) for a in (0, 1) for b in (0, 1)]
    S, B = 512, 1024
    im = np.zeros((2 * S, 2 * S, 4), np.float32)
    for k in range(4):
        r = np.random.default_rng(60 + k)
        o = Image.new("RGBA", (B, B), (0, 0, 0, 0))
        pen = ImageDraw.Draw(o)
        bow = r.normal() * .10
        limb = lambda s: np.array([.5 + bow * np.sin(s * 2.6) + .02 * np.sin(s * 9 + k), 1 - .74 * s])
        todo = []
        for a, b in zip(np.linspace(0, .94, 20), np.linspace(.07, 1, 20)):
            pen.line([tuple(limb(a) * B), tuple(limb(b) * B)], fill=(84, 68, 50, 255), width=int(13 - 9 * a))
        e = 1 if k % 2 else -1
        for s in np.cumsum(r.uniform(.10, .21, 7)) + .05:
            if s > .97:
                break
            e = -e if r.random() < .8 else e
            turn = e * r.uniform(38, 72)
            long = r.uniform(.05, .22) * (1.15 - .6 * abs(s - .45))
            q = limb(s) + long * np.array([np.sin(np.radians(turn)), -np.cos(np.radians(turn))])
            pen.line([tuple(limb(s) * B), tuple(q * B)], fill=(84, 68, 50, 255), width=5)
            todo.append((q, turn + r.normal() * 12, r.uniform(.24, .36)))
            if long > .13:
                todo.append(((q + limb(s)) / 2, turn - e * r.uniform(35, 60), r.uniform(.18, .26)))
        todo.append((limb(1.), np.degrees(-bow) + r.normal() * 10, .30))
        for g in r.permutation(len(todo)):
            (x, y), turn, w = todo[g]
            w = int(w * B)
            a = np.asarray(L[r.integers(4)].resize((w, w), Image.LANCZOS), float)
            a = Image.fromarray(np.dstack([(a[..., :3] * r.uniform(.72, 1.1)).clip(0, 255), a[..., 3]]).astype("u1"))
            pad = Image.new("RGBA", (2 * w, 2 * w), (0, 0, 0, 0))
            pad.paste(a, (w // 2, 0))                         # its stalk in the middle, so it turns about that
            pad = pad.rotate(-turn, Image.BICUBIC)
            all_ = Image.new("RGBA", (B, B), (0, 0, 0, 0))
            all_.paste(pad, (int(x * B) - w, int(y * B) - w))
            o.alpha_composite(all_)
        o = np.asarray(o.resize((S, S), Image.LANCZOS), np.float32) / 255
        o = o.copy(); o[:2] = o[:, :2] = o[:, -2:] = 0
        im[k // 2 * S:k // 2 * S + S, k % 2 * S:k % 2 * S + S] = o
    T.bleed(im)
    T.save("bough", im[..., :3], im[..., 3])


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
