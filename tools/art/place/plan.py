"""The whole land from above as a picture with names, drawn from layout.json. The road is on the right, as in the first sketch.
    python3 tools/art/place/plan.py OUT.png FONT.ttf BOLD.ttf
"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import layout as at

S, K = 17, 2                                    # dots per metre, and drawn so many times larger first
X1, X0, Z0, Z1 = 41., -60., -42., 38.           # top, bottom, left, right
W, H = int((Z1 - Z0) * S * K), int((X1 - X0) * S * K)
px = lambda x, z: ((z - Z0) * S * K, (X1 - x) * S * K)
line = lambda q: [px(*p[:2]) for p in q]
im = Image.new('RGB', (W, H), '#1c2a2c')
d = ImageDraw.Draw(im)
r = random.Random(4)


def dot(x, z, rad, fill, edge=None):
    a, b = px(x, z)
    q = rad * S * K
    d.ellipse([a - q, b - q, a + q, b + q], fill=fill, outline=edge, width=2 * K)


def way(q, wide, fill):
    q = line(q)
    w = wide * S * K
    d.line(q, fill=fill, width=int(w), joint='curve')
    for a, b in q:
        d.ellipse([a - w / 2, b - w / 2, a + w / 2, b + w / 2], fill=fill)


# the forest nobody gets to, the rock round the land, the land
for i in range(2600):
    x, z = r.uniform(X0, X1), r.uniform(Z0, Z1)
    if at.bounds([[x, z]])[0] > 2.5:
        dot(x, z, r.uniform(.7, 1.5), r.choice(['#22353a', '#203135', '#263a3c']))
b = line(at.BOUNDS)
d.line(b + b[:2], fill='#5d6a66', width=int(3.4 * S * K), joint='curve')
for i in range(900):
    p = at.BOUNDS[r.randrange(len(at.BOUNDS))]
    x, z = p[0] + r.uniform(-1.8, 1.8), p[1] + r.uniform(-1.8, 1.8)
    dot(x, z, r.uniform(.25, .7), r.choice(['#6f7d78', '#55625f', '#7d8a83']))
d.polygon(b, fill='#4a5a3f')
for i in range(5000):
    x, z = r.uniform(X0, X1), r.uniform(Z0, Z1)
    if at.bounds([[x, z]])[0] < -.3:
        dot(x, z, r.uniform(.1, .5), r.choice(['#4f6043', '#46563c', '#54633f']))
d.polygon(line(at.CLEARING), fill='#7c6a4c')
for c, half in at.TRAILS.values():
    way(c, half * 1.6, '#85734f')
way(at.TRACK, 1.7, '#7c6a4c')
way([p for p in at.ROAD if at.bounds([p])[0] < 1.5], at.HALF * 2, '#a9aa9c')
for i in range(2600):
    p = at.ROAD[r.randrange(len(at.ROAD))]
    x, z = p[0] + r.uniform(-1.3, 1.3), p[1] + r.uniform(-1.3, 1.3)
    if at.bounds([[x, z]])[0] < 1.5:
        dot(x, z, r.uniform(.12, .3), r.choice(['#8f9186', '#bcbcae', '#9a9c90']))
way(at.STREAM, 1.2, '#5f9aa3')
p = at.POOL
d.ellipse([*px(p[0] + p[2], p[1] - p[3]), *px(p[0] - p[2], p[1] + p[3])], fill='#5f9aa3')
d.polygon(line(at.POND), fill='#3f7f8c')
d.polygon(line([(p - at.POND.mean(0)) * .82 + at.POND.mean(0) for p in at.POND]), fill='#2f6875')
x, z, q = at.L['pond'].get('islet', at.L.get('islet'))
dot(x, z, q * .75, '#5c6b45')
way(at.JETTY, at.L['jetty']['width'], '#a07a4c')
for t in at.L['windfall']:
    way([t['from'], t['to']], t['thick'] * 1.1, '#9a7446')
for t in at.TREES:
    if at.bounds([t['at']])[0] < 1.2:
        big = 1.9 if t['kind'] in ('Oak', 'Walnut') else 1.15 * t['size']
        dot(*t['at'], big, '#a0622f' if t['kind'] == 'Oak' else '#6d7f35' if t['kind'] == 'Walnut' else r.choice(['#2f4a35', '#35523a', '#6a4a2c', '#2b4331']), '#1d2c24')
        dot(*t['at'], .3, '#1d2c24')
# the camp
d.rectangle([*px(2.3, -1.32), *px(-2.3, 1.32)], fill='#c9a24e', outline='#3a2a16', width=3 * K)
for i in range(-4, 5):
    d.line([px(i * .5, -1.3), px(i * .5, 1.3)], fill='#a9853c', width=K)
for i in range(2):
    a, e, q = at.log_ends(i)
    way([[a[0], a[2]], [e[0], e[2]]], .5, '#5e4226')
dot(at.FIRE[0], at.FIRE[2], .9, '#e8a13a')
dot(at.FIRE[0], at.FIRE[2], .5, '#fbe08a')
for g in at.L['gates']:
    x, z = g['near']
    p = at.ROAD[np.argmin(np.hypot(*(at.ROAD - [x, z]).T))]
    k = np.argmin(np.hypot(*(at.ROAD - p).T))
    t = at.ROAD[min(k + 3, len(at.ROAD) - 1)] - at.ROAD[max(k - 3, 0)]
    n = np.array([-t[1], t[0]]) / np.hypot(*t) * 2.3
    way([p - n, p + n], .7, '#c98a4a')
im = im.resize((W // K, H // K), Image.LANCZOS)

# names
d = ImageDraw.Draw(im)
f = lambda size, bold=False: ImageFont.truetype(sys.argv[3 if bold else 2], size)


def name(x, z, text, size=23, bold=False, fill='#fff4d8', small=None):
    a, b = px(x, z)
    a, b = a / K, b / K
    d.text((a, b), text, font=f(size, bold), fill=fill, anchor='mm', stroke_width=4, stroke_fill='#141d1c')
    if small:
        d.text((a, b + size * .98), small, font=f(18), fill='#e9d9ab', anchor='mm', stroke_width=3, stroke_fill='#141d1c')


def spot(x, z, fill):
    a, b = px(x, z)
    a, b = a / K, b / K
    d.ellipse([a - 8, b - 8, a + 8, b + 8], fill=fill, outline='#141d1c', width=3)


HERB, SHROOM, WOOD, NUT = '#9fd06a', '#e9b27c', '#c98a4a', '#d9c25a'
for x, z, c, text, small, dx, dz in [
    (24.6, -5.4, WOOD, 'Fallen trees', 'firewood, 7 s', 0, 0), (-9.6, -17.6, SHROOM, 'Mushroom hollow', '5 s', 0, 0), (18., -21.4, HERB, 'Thyme', '7 s', 0, 0),
    (11.4, -13.6, HERB, 'Wild garlic', '4 s', 0, 0), (-14.6, -8.4, HERB, 'Mint', '4 s', 0, 0), (-27., 9., HERB, 'Mint', '8 s', 0, 0), (21.6, 7.4, NUT, 'Walnut tree', '6 s', 0, 0),
    (-47.6, 14.6, SHROOM, 'Truffles', '14 s', 0, 0), (7.6, -9.6, SHROOM, 'Mushrooms', '3 s', 0, 0), (-22., -20.4, SHROOM, 'Mushrooms', '7 s', 0, 0),
    (28.2, 10.6, HERB, 'Sumac', '8 s', 0, 0), (-19.4, 11., NUT, 'Hazelnuts', '6 s', 0, 0), (-6.2, 6.4, WOOD, 'Wood pile', None, 0, 1.5)]:
    spot(x, z, c)
    name(x + dx - 1.5, z + dz, text, small=small and small.replace(' s', ' sec'))
name(-31, -4.5, 'Fishing pond', 34, True, small='34 x 24 m')
name(-23.6, -2.8, 'Jetty', 25, small='5 sec from the cart')
name(3.6, 0, 'Cart', 28, True)
name(1.8, 4.2, 'Fire', 22)
name(-.2, -8.1, 'Pool', 22)
name(1.5, 12.6, 'Road', 26, True)
name(15.4, -34.2, 'Waterfall', 25)
name(at.L['gates'][1]['near'][0] + 3.6, at.L['gates'][1]['near'][1] - 1, 'Closed gate', 25, True)
name(at.L['gates'][0]['near'][0] - 4.0, at.L['gates'][0]['near'][1], 'Closed gate', 25, True)
name(37.4, -4, 'Rock wall', 25, fill='#cfd6cc')
name(-8, -35.6, 'Rock wall', 25, fill='#cfd6cc')
name(-8, 26, 'Steep bank', 25, fill='#cfd6cc')
name(-56.6, -4.5, 'Deep water and rocks', 25, fill='#cfd6cc')
a, b = im.width - 30 - 10 * S, im.height - 34
d.line([a, b, a + 10 * S, b], fill='#fff4d8', width=4)
d.text((a + 5 * S, b - 16), '10 m', font=f(20), fill='#fff4d8', anchor='mm')
d.text((30, im.height - 34), 'sec = running time from the cart', font=f(20), fill='#fff4d8', anchor='lm')
im.save(sys.argv[1])
print(im.size)
