"""Compares the pictures of two runs of game/tests/same.tscn: python3 tools/art/place/same.py BEFORE AFTER [OUT]
Says how many dots of each picture changed clearly, and lays the worst ones side by side into OUT."""
import sys, os
import numpy as np
from PIL import Image

a, b = sys.argv[1:3]
rows = []
for f in sorted(os.listdir(a)):
    if not f.endswith('.png') or not os.path.exists(os.path.join(b, f)):
        continue
    x, y = (np.asarray(Image.open(os.path.join(d, f)).convert('RGB')).astype(int) for d in (a, b))
    d = np.abs(x - y).max(2)
    rows.append((100 * (d > 24).mean(), 100 * (d > 0).mean(), f, d))
rows.sort(key=lambda r: -r[0])
for r in rows:
    print('%-24s %6.2f %% clearly different, %6.2f %% at all' % (r[2], r[0], r[1]))
if len(sys.argv) > 3:
    n = min(len(rows), 6)
    s = Image.new('RGB', (3 * 640, n * 360))
    for i, r in enumerate(rows[:n]):
        for k, im in enumerate([Image.open(os.path.join(a, r[2])), Image.open(os.path.join(b, r[2])), Image.fromarray(np.clip(r[3] * 3, 0, 255).astype('uint8'))]):
            s.paste(im.convert('RGB').resize((640, 360)), (k * 640, i * 360))
    s.save(sys.argv[3])
