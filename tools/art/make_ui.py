"""Paper, planks and the few signs on the screen.   python make_ui.py OUT_DIR"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa

OUT = sys.argv[1]
N1, N2 = Noise(6), Noise(9)
INK = hexc('#2a1712')


def field(w, h):
    Y, X = np.meshgrid(np.arange(h) + .5, np.arange(w) + .5, indexing='ij')
    return X, Y, np.stack([X / 9., Y / 9., X * 0 + 2], -1)


def card(name, w, h, base, light, dark, grain, rough):
    X, Y, P = field(w, h)
    d = np.minimum(np.minimum(X, w - X), np.minimum(Y, h - Y))
    d = d - 1.2 - rough * N2.fbm(P, 1.3, 3)
    f = N1.fbm(P * grain, 1.0, 4)
    c = mix(hexc(base), hexc(light), step(.42, .68, f))
    c = mix(c, hexc(dark), step(.42, .28, f) * .6)
    c = mix(c, hexc(dark), step(5., .5, d) * .75)
    c = np.where((d < 1.1)[..., None], INK, c)
    a = (d > 0).astype(float)
    picture(os.path.join(OUT, name + '.png'), np.concatenate([c, a[..., None]], -1))


card('paper', 64, 64, '#d9bf8c', '#ecd9ad', '#9a7444', [1, 1, 1], 2.2)
for n, b, l, k in (('plank', '#8a5a30', '#a8743f', '#573319'), ('plank_on', '#a9762f', '#cf9a45', '#6d4319'), ('plank_dark', '#4a3120', '#5f4229', '#2c1a12')):
    card(n, 48, 32, b, l, k, [.25, 2.2, 1], .8)


# small signs for the touch buttons, drawn big and shrunk to 40 pixels
def sign(name, draw):
    im = Image.new('L', (320, 320), 0)
    draw(ImageDraw.Draw(im))
    m = np.asarray(im.resize((40, 40), Image.BOX)) / 255. > .5
    ring = np.zeros_like(m)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            ring |= np.roll(np.roll(m, dx, 1), dy, 0)
    img = np.zeros((40, 40, 4))
    img[ring] = [*INK, 1]
    img[m] = [*hexc('#f3e2b8'), 1]
    picture(os.path.join(OUT, name + '.png'), img)


def hand(d, x, y, s, flip, finger=11.5):
    X = lambda v: x + (v if flip else -v) * s
    def cap(a, b, w):
        d.line([X(a[0]), y + a[1] * s, X(b[0]), y + b[1] * s], fill=255, width=int(w * s))
        for q in (a, b):
            r = w * s / 2
            d.ellipse([X(q[0]) - r, y + q[1] * s - r, X(q[0]) + r, y + q[1] * s + r], fill=255)
    cap((0, 22), (0, 40), 52)
    for i, (px, ln) in enumerate(((-21, 34), (-7, 44), (7, 42), (21, 30))):
        cap((px, 10), (px * 1.12, 10 - ln), finger)
    cap((-24, 40), (-44, 14), 14)


def swap(d):                                               # two hands well apart, or together they look like a face
    hand(d, 76, 200, 1.3, False, 8.2)
    hand(d, 244, 200, 1.3, True, 8.2)
    d.polygon([(70, 62), (112, 26), (112, 50), (208, 50), (208, 26), (250, 62), (208, 98), (208, 74), (112, 74), (112, 98)], fill=255)


def stand(d):
    d.ellipse([128, 24, 192, 88], fill=255)
    d.rounded_rectangle([118, 98, 202, 200], 26, fill=255)
    d.rounded_rectangle([124, 180, 154, 296], 12, fill=255)
    d.rounded_rectangle([166, 180, 196, 296], 12, fill=255)


def menu(d):
    for y in (90, 150, 210):
        d.rounded_rectangle([60, y, 260, y + 28], 12, fill=255)


sign('swap', swap), sign('stand', stand), sign('menu', menu)

# the icon: the cook's open hand on red cloth
s = 64
X, Y, P = field(s, s)
f = N1.fbm(P, 1.2, 3)
c = mix(hexc('#8c2a1c'), hexc('#b8412a'), step(.4, .65, f))
zig = np.abs(np.abs((X / 8) % 1 - .5) * 8 - 2 + Y - 57) < 1.3
c[zig] = hexc('#f0cf86')
im = Image.new('L', (s * 8, s * 8), 0)
hand(ImageDraw.Draw(im), 262, 232, 4.4, False)
m = np.asarray(im.resize((s, s), Image.BOX)) / 255. > .5
ring = m.copy()
for dx in (-1, 0, 1):
    for dy in (-1, 0, 1):
        ring |= np.roll(np.roll(m, dx, 1), dy, 0)
c[ring] = INK
skin = mix(hexc('#c98a5e'), hexc('#eab988'), step(.4, .6, N2.fbm(P, 1.4, 3)))
c[m] = skin[m]
big = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).resize((512, 512), 0)
big.save(os.path.join(OUT, 'icon.png'))
fg = Image.new('RGBA', (432, 432), (0, 0, 0, 0))       # Android cuts its own shape out of these two
bgm = np.zeros((s, s, 4))
bgm[ring] = [*INK, 1]
bgm[m] = np.concatenate([skin, np.ones((s, s, 1))], -1)[m]
h = Image.fromarray((bgm * 255).astype(np.uint8)).resize((288, 288), 0)
fg.paste(h, (72, 76), h)
fg.save(os.path.join(OUT, 'icon_front.png'))
c2 = mix(hexc('#8c2a1c'), hexc('#b8412a'), step(.4, .65, f))
Image.fromarray((c2 * 255).astype(np.uint8)).resize((432, 432), 0).save(os.path.join(OUT, 'icon_back.png'))
