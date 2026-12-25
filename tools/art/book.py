"""The cooks' notebook: the open pages and the leather it is bound in.   python3 tools/art/book.py SCANS_DIR
assets/ui/book_pages.png    both pages side by side, one dot of it is one dot of the small picture; under them the edges of many pages
assets/ui/book_leather.png  worn dark leather, tiles
notebook/hung.png           everything of the closed book that hangs on the cart: its front with a bowl pressed into it, leather, the edges of
                            the pages, wood, cord, red wool; the places are in notebook/hung_book.gd
The paper and the leather are real scans (CC0): paper_creased, leather_worn-dark. No lines are ruled across it: they would meet into crosses."""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans

SCANS = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'game', 'assets', 'ui')
R = np.random.RandomState(8)
W, H, EDGE = 332, 236, 12
save = lambda a, n: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, n))


def soft(n, w=W, h=H):
    a = R.rand(max(2, h // n), max(2, w // n)) * 255
    return np.asarray(Image.fromarray(a.astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255 - .5


c = scans.grade(scans.read(os.path.join(SCANS, 'paper_creased')), .25, 1.)
g = np.asarray(Image.fromarray((c.mean(-1) * 255).astype(np.uint8)).resize((W, W), Image.LANCZOS), float)[:H] / 255
g = (g - g.mean()) * 1.3 + 1.
y, x = np.mgrid[:H, :W].astype(float)
page = np.array([.83, .73, .54]) * g[..., None]
page *= 1 + .07 * soft(60)[..., None] + .04 * soft(18)[..., None]
half = W / 2
out = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y))                        # brown where thumbs were
page *= (1 - .30 * np.exp(-out / 7.) - .10 * np.exp(-out / 30.))[..., None] * np.array([1., .985, .95])
gut = np.abs(x + .5 - half)
page *= (1 - .52 * np.exp(-gut / 7.) - .12 * np.exp(-gut / 26.))[..., None]                 # down into the middle
for side in (0, 1):                                                                         # thumbs, at the lower outer corners
    for k in range(3):
        cx, cy = (10 + 9 * k if side == 0 else W - 11 - 9 * k), H - 34 - 13 * k + R.randint(-5, 5)
        d = np.hypot((x - cx) / 8.5, (y - cy) / 11.)
        page *= (1 - .09 * np.clip(1.4 - d, 0, 1) * (1 + 2. * soft(5)))[..., None]
for cx, cy, r, col in [(256, 200, 13, (.87, .64, .40)), (274, 208, 4, (.87, .64, .40)), (50, 208, 7, (.82, .56, .42)), (30, 24, 5, (.86, .70, .48)), (203, 222, 3, (.82, .56, .42))]:
    t = np.arctan2(y - cy, x - cx)
    d = np.hypot(x - cx, (y - cy) * 1.12) + r * (.13 * np.sin(2 * t + r) + .09 * np.sin(3 * t + 2 * r) + .05 * np.sin(7 * t)) + 5 * soft(9) * r / 10   # soup: a stain dries darkest at its rim
    a = np.clip((r - d) / 2., 0, 1) * (.26 + .3 * soft(14)) + (.40 + .7 * soft(16)) * np.exp(-((d - r + .8) / 1.1) ** 2)
    a = np.clip(a, 0, 1)
    page = page * (1 - a[..., None]) + page * np.array(col) * a[..., None]
page += R.normal(0, .012, (H, W, 1))
rows = np.zeros((EDGE, W, 3))                                                               # the edges of all the pages beneath, lying on each other
tone = .52 + .30 * R.rand(W)
rows[:] = (np.array([.80, .68, .48])[None] * tone[:, None])[None]
save(np.vstack([page, rows]), 'book_pages.png')

L = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'leather_worn-dark'), (0, 0, .5, .5)), .95, 1.35, (1.10, .93, .80)), 128)
save(L, 'book_leather.png')

# ---------------------------------------------------------------- the closed one, 128 x 96

big = np.zeros((96, 128, 3))
front = np.asarray(Image.fromarray((L * 255).astype(np.uint8)).resize((96, 96), Image.LANCZOS), float)[:80, :56] / 255
y, x = np.mgrid[:80, :56].astype(float) + .5
edge = np.minimum(np.minimum(x, 56 - x), np.minimum(y, 80 - y))
front *= (1 + .25 * np.exp(-((edge - 1) / 1.2) ** 2) - .45 * np.exp(-((edge - 5) / .8) ** 2))[..., None]        # worn edges, a line pressed in along them
deep = np.zeros((80, 56))
bx, by = x - 28, y - 42
bowl = np.where(by > 0, np.hypot(bx / 15., by / 13.), 9)
deep = np.maximum(deep, (bowl < 1) * 1.)
deep = np.maximum(deep, (np.abs(bx) < 6) * (np.abs(by - 14) < 1.6))
deep = np.maximum(deep, (np.abs(bx) < 17) * (np.abs(by + 1) < 1.3))
for k in (-7, 0, 7):                                                                        # steam, three lines side by side
    deep = np.maximum(deep, (np.abs(bx - k - 1.8 * np.sin(by * .55)) < 1.) * (by < -5) * (by > -19 - (k == 0) * 3))
gy, gx = np.gradient(deep)
front *= (1 - .52 * deep + .5 * (gx * .5 - gy * .8))[..., None]
big[:80, :56] = front
big[:64, 56:92] = np.asarray(Image.fromarray((L * 255).astype(np.uint8)).resize((96, 96), Image.LANCZOS), float)[:64, 40:76] / 255 * .92
big[:32, 92:124] = (np.array([.80, .68, .48])[None] * (.50 + .34 * R.rand(32))[:, None])[None].repeat(32, 0)     # lines run down
wood = np.asarray(Image.open(os.path.join(OUT, '..', 'scans', 'wood.png')).convert('RGB').resize((64, 64), Image.LANCZOS), float) / 255
big[32:64, 92:124] = wood[:32, :32]
rope = np.array([.60, .47, .30])[None, None] * (.70 + .35 * ((np.mgrid[:16, :32][0] + np.mgrid[:16, :32][1]) % 4 < 2))[..., None]
big[64:80, 92:124] = rope
big[64:80, 56:92] = np.array([.50, .13, .10]) * (1 + .5 * (R.rand(16, 36, 1) - .5))
Image.fromarray((np.clip(big, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, '..', '..', 'notebook', 'hung.png'))
print('leather, middle', L.mean((0, 1)).round(2), 'page', page.mean((0, 1)).round(2))
