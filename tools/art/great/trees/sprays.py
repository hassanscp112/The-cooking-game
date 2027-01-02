"""Leaves of the beech: flat sprays, a thin crooked twig with side twigs and real leaves (a scan) left and right in turn, seen from above."""
import numpy as np
from PIL import Image
from scipy.ndimage import label, gaussian_filter, find_objects

SCANS = '/mnt/project-files/cc0/scans/leaves_beech/'
MANY, SIZE, BIG = 4, 384, 3


def box(i):
    x, y = (i % 2) * .5, (i // 2) * .5
    e = .5 / (SIZE * 2)
    return x + e, y + e, x + .5 - e, y + .5 - e


def _leaves():
    c = np.asarray(Image.open(SCANS + 'colour.jpg').convert('RGB'), float) / 255
    o = np.asarray(Image.open(SCANS + 'opacity.jpg').convert('L').resize(c.shape[1::-1]), float) / 255
    n, _ = label(o > .5)
    out = []
    for s in find_objects(n):
        if (s[0].stop - s[0].start) < .15 * c.shape[0]:
            continue
        a = np.dstack([c[s], o[s]])
        y = s[0].start / c.shape[0]
        if y < .55:                                            # the lowest row is eaten by something
            out.append(a)
    return out


def beech(path):
    cut = _leaves()
    sheet = Image.new('RGBA', (SIZE * 2, SIZE * 2), (0, 0, 0, 0))
    for k in range(MANY):
        g = np.random.default_rng(40 + k)
        n = SIZE * BIG
        im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
        todo = []

        def twig(p, a, long, thick, deep):
            """todo: what is drawn, the lowest first"""
            many = max(3, int(long / (.036 if deep else .052)))
            bend = g.normal(0, .25)
            pts = [np.array(p)]
            for i in range(many):
                a2 = a + bend * i / many + (.16 if i % 2 else -.16)
                q = pts[-1] + np.array([np.cos(a2), -np.sin(a2)]) * long / many
                t = (i + 1) / many
                todo.append((0 if deep else .5, 'line', pts[-1], q, thick * (1 - .7 * t)))
                pts.append(q)
                side = 1 if i % 2 else -1
                if deep == 0 and i < many - 2 and i > 1:
                    twig(q, a2 + side * g.uniform(.78, 1.08), long * (.56 - .42 * abs(t - .36)) * g.uniform(.85, 1.08), thick * .5, 1)
                else:
                    todo.append((g.random(), 'leaf', q, a2 + side * g.uniform(.65, 1.0), g.uniform(.100, .136) * (1 - .22 * t)))
            todo.append((g.random(), 'leaf', pts[-1], a2 + g.normal(0, .2), g.uniform(.105, .13)))
        twig((.5, 1.0), np.pi / 2 + g.normal(0, .06), .82, .013, 0)
        todo.sort(key=lambda x: x[0])
        for z, what, p, q, w in todo:
            p = np.asarray(p) * n
            if what == 'line':
                from PIL import ImageDraw
                q = np.asarray(q) * n
                ImageDraw.Draw(im).line([tuple(p), tuple(q)], fill=(92, 74, 54, 255), width=max(3, int(w * n)))
                continue
            a = cut[g.integers(len(cut))].copy()
            l = a[..., :3] @ [.3, .59, .11]
            l = l / l[a[..., 3] > .5].mean()
            l = 1 + (l - 1) * 1.5                              # the ribs must be seen in small dots too
            tone = np.array([.300, .395, .120]) * g.uniform(.80, 1.20) * (.72 + .40 * z)
            tone = tone + (np.array([.42, .42, .13]) - tone) * (g.random() ** 4 * .7)
            a[..., :3] = np.clip(l[..., None] * tone, 0, 1)
            leaf = Image.fromarray((a * 255).astype('u1'), 'RGBA')
            s = w * n
            leaf = leaf.resize((max(2, int(s * leaf.width / leaf.height * g.uniform(.72, 1.))), int(s)), Image.LANCZOS)      # some are seen a little from the side
            pad = Image.new('RGBA', (int(s * 2.3),) * 2, (0, 0, 0, 0))
            pad.paste(leaf, ((pad.width - leaf.width) // 2, pad.height // 2 - leaf.height))      # the stalk in the middle
            pad = pad.rotate(np.degrees(q) - 90, Image.BICUBIC)
            at = (int(p[0] - pad.width / 2), int(p[1] - pad.height / 2))
            under = np.asarray(pad)[..., 3]
            shade = Image.fromarray(np.dstack([np.zeros(under.shape + (3,), 'u1'), (gaussian_filter(under.astype(float), n * .004) * .40).astype('u1')]), 'RGBA')
            old = im.getchannel('A')
            im.alpha_composite(shade, (max(0, at[0] + n // 160), max(0, at[1] + n // 110))) if min(at) > -n // 200 else None
            im.putalpha(old)                                   # its shade only falls on what is there
            layer = Image.new('RGBA', im.size, (0, 0, 0, 0))
            layer.paste(pad, at)
            im.alpha_composite(layer)
        im = im.resize((SIZE, SIZE), Image.LANCZOS)
        sheet.paste(im, ((k % 2) * SIZE, (k // 2) * SIZE))
    a = np.asarray(sheet, float) / 255                         # the leaves' colour goes on under what is not there, or pale rims come
    w = a[..., 3:]
    c = a[..., :3] * w
    for s in (2, 6, 20):
        f = np.dstack([gaussian_filter(c[..., i], s) for i in range(3)]) / np.maximum(gaussian_filter(w[..., 0], s), 1e-4)[..., None]
        t = np.clip(gaussian_filter(w[..., 0], s) * 40, 0, 1)[..., None] * (w < .95)
        a[..., :3] = np.where(w > .95, a[..., :3], a[..., :3] * (1 - t) + f * t) if s == 2 else np.where((gaussian_filter(w[..., 0], s / 3) < .02)[..., None], f, a[..., :3])
    print('leaves cover', round(float((w > .4).mean()), 2), 'of a spray')
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1'), 'RGBA').save(path)
