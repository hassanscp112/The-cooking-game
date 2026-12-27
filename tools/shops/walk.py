"""can everybody walk there? Floods the floor of each shop from its door for a cook of this radius and says how near they come to all that is sold"""
import json, sys
import numpy as np
from make import OUT
R, STEP = .30, .05
for n in sys.argv[1:] or ['grocery', 'butcher', 'gear']:
    j = json.load(open(OUT + '/%s.json' % n))
    w, d = j['inside'][0] / 2, j['inside'][1] / 2
    X, Z = np.meshgrid(np.arange(-w + R, w - R + .01, STEP), np.arange(-d + R, d + .5, STEP), indexing='ij')
    free = np.ones(X.shape, bool)
    door = j['marks']['door'][0]
    free &= (Z < d - R) | (np.abs(X - door[0]) < .45)
    for s in j['solid']:
        if s[1][1] - (s[2][1] if s[0] == 'box' else s[3]) > 1.9:
            continue
        x, z = X - s[1][0], Z - s[1][2]
        if s[0] == 'box':
            c, q = np.cos(s[3]), np.sin(s[3])
            x, z = c * x - q * z, q * x + c * z
            free &= np.hypot(np.maximum(np.abs(x) - s[2][0], 0), np.maximum(np.abs(z) - s[2][2], 0)) > R
        else:
            free &= np.hypot(x, z) > s[2] + R
    seen = np.zeros_like(free)
    i = np.unravel_index(np.argmin(np.hypot(X - door[0], Z - (d - .1)) + 99 * ~free), free.shape)
    go = [i]
    seen[i] = True
    while go:
        a, b = go.pop()
        for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
            if 0 <= q[0] < free.shape[0] and 0 <= q[1] < free.shape[1] and free[q] and not seen[q]:
                seen[q] = True
                go.append(q)
    print(n, 'floor one can walk on: %.1f m2 of %.1f' % (seen.sum() * STEP ** 2, 4 * w * d))
    for k, (p, _) in sorted(j['marks'].items()):
        if k.startswith(('ware_', 'tag_', 'tray', 'purse', 'keeper')):
            a = np.hypot(X - p[0], Z - p[2])[seen].min()
            if a > .85:
                print('   %-18s %.2f m away' % (k, a))
    for k, (p, _) in sorted(j['marks'].items()):                  # and does a hand get at it, or is it inside something solid?
        for s in j['solid'] if k.startswith(('ware_', 'tray', 'bowl', 'purse', 'tag_')) else []:
            x, z = p[0] - s[1][0], p[2] - s[1][2]
            if s[0] == 'box':
                c, q = np.cos(s[3]), np.sin(s[3])
                x, z = c * x - q * z, q * x + c * z
            half = s[2][1] if s[0] == 'box' else s[3]
            if (abs(x) < s[2][0] and abs(z) < s[2][2] if s[0] == 'box' else np.hypot(x, z) < s[2]) and s[1][1] - half - .3 < p[1] < s[1][1] + half - .005:
                print('   %-18s lies %.3f m deep in something solid' % (k, s[1][1] + half - p[1]))
