"""Vine leaves, two of them side by side, out of the photo scan leaves_ivy (CC0, ambientCG LeafSet017), whose leaves have the same five
lobes and veins:   python tools/dolma/leaves.py game/dolma/leaf.png     The stalk is at the bottom, red-green-blue and the outline in alpha.
They come out of salt water: olive, not grass green."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

SCAN = '/mnt/project-files/cc0/scans/leaves_ivy/'
N = 256
im = np.asarray(Image.open(SCAN + 'colour.jpg').convert('RGB'), float) / 255
al = np.asarray(Image.open(SCAN + 'opacity.jpg').convert('L'), float) / 255
nm = np.asarray(Image.open(SCAN + 'normal_gl.jpg').convert('RGB').resize(im.shape[1::-1]), float) / 127.5 - 1
al = np.asarray(Image.fromarray((al * 255).astype('uint8')).resize(im.shape[1::-1]), float) / 255
k = im.shape[0] / 1000
out = np.zeros((N, N * 2, 4))
for n, (x, y, w, h) in enumerate([(45, 8, 340, 322), (60, 365, 348, 318)]):
    box = [int(q * k) for q in (x, y, x + w, y + h)]
    side = max(w, h)
    c = im[box[1]:box[3], box[0]:box[2]]
    a = al[box[1]:box[3], box[0]:box[2]]
    lab, m = ndimage.label(a > .5)
    big = 1 + np.argmax(ndimage.sum(a > .5, lab, range(1, m + 1)))
    a = ndimage.binary_erosion(lab == big, iterations=2).astype(float)      # without its pale rim
    c = np.stack([ndimage.distance_transform_edt(a < .5, return_indices=True)[1][q] for q in (0, 1)], 0)
    c = im[box[1]:box[3], box[0]:box[2]][c[0], c[1]]          # colour goes on a little outside the outline
    l = c.mean(2, keepdims=True)
    vein = np.clip((l - ndimage.gaussian_filter(l, (6 * k, 6 * k, 0))) * 5, 0, 1)
    t = np.clip((l - .18) / .5, 0, 1)
    olive = np.array([.20, .215, .055]) * (1 - t) + np.array([.50, .47, .17]) * t
    c = olive * .85 + c * np.array([.95, .80, .45]) * .15
    c = c * (1 - .55 * vein) + np.array([.62, .56, .29]) * .55 * vein
    light = np.clip(.55 + .5 * (nm[box[1]:box[3], box[0]:box[2]] @ (np.array([-.4, .5, .77]))), .6, 1.15)[..., None]
    c = c * light
    pic = np.concatenate([c, a[..., None]], 2)
    s = N - 8
    p = Image.fromarray((np.clip(pic, 0, 1) * 255).astype('uint8'), 'RGBA').resize((int(s * w / side), int(s * h / side)), Image.LANCZOS)
    q = np.asarray(p, float) / 255
    X, Y = n * N + (N - q.shape[1]) // 2, N - 4 - q.shape[0]
    out[:, n * N:(n + 1) * N, :3] = np.median(q[..., :3][q[..., 3] > .5], 0)
    out[Y:Y + q.shape[0], X:X + q.shape[1]] = q
Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8'), 'RGBA').save(sys.argv[1])
