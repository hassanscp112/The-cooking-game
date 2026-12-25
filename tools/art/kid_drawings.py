"""What children draw on their slips when they don't write: food, with a finger, out of soot, beetroot, turmeric and grass.
   python3 tools/art/kid_drawings.py game/evening/art
One row of drawings, 84 by 60 dots each, in the order of Kids.DRAWS. The colour never quite meets the line.
Nothing here may look like a cross: rays and strokes in odd numbers, stripes one way only, nothing is cut in quarters. Animals have no face."""
import math
import os
import sys

import numpy as np
from PIL import Image

OUT = sys.argv[1]
W, H = 84, 60
INK = np.array([.17, .10, .07])
RED, ORANGE, YELLOW, GREEN, BROWN, WHITE = [np.array(c) for c in [(.58, .13, .12), (.76, .36, .08), (.80, .58, .10), (.30, .38, .14), (.42, .26, .13), (.90, .86, .76)]]
Y, X = np.mgrid[:H, :W].astype(float)


class Page:
    def __init__(self, seed):
        self.r = np.random.RandomState(seed)
        self.rgb, self.a = np.zeros((H, W, 3)), np.zeros((H, W))

    def shaky(self, pts, closed=False, amp=.9):
        """the points of a line, joined smoothly and drawn by somebody very small"""
        p = np.array(pts, float)
        if closed:
            p = np.vstack([p, p[:1]])
        way = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        n = max(3, int(way[-1] * 2))
        t = np.linspace(0, way[-1], n)
        q = np.stack([np.interp(t, way, p[:, i]) for i in (0, 1)], 1)
        k = np.hanning(9); k /= k.sum()                                    # no sharp corners: a finger has none
        pad = np.pad(q, ((4, 4), (0, 0)), 'wrap' if closed else 'edge')
        q = np.stack([np.convolve(pad[:, i], k, 'valid') for i in (0, 1)], 1)
        a, b, c = self.r.rand(3) * 6.3
        return q + amp * np.stack([np.sin(t / 5.1 + a) * .6 + np.sin(t / 2.3 + b) * .25, np.sin(t / 4.3 + c) * .6], 1)

    def line(self, pts, closed=False, wide=1.15, c=INK, amp=.9):
        q = self.shaky(pts, closed, amp)
        for i, (x, y) in enumerate(q):
            press = wide * (1 + .22 * math.sin(i / 7. + self.r.rand() * .8))
            on = np.hypot(X - x, Y - y) <= press
            self.rgb[on], self.a[on] = c, 1
        return q

    def fill(self, pts, c, off=(2, 1.5), way=.5, amp=.8):
        """smeared in with one finger, always the same way, and a bit beside where it belongs"""
        q = self.shaky(pts, True, amp) + off
        inside = np.zeros((H, W), bool)
        for i in range(len(q)):
            (x0, y0), (x1, y1) = q[i - 1], q[i]
            hit = ((y0 > Y) != (y1 > Y)) & (X < (x1 - x0) * (Y - y0) / (y1 - y0 + 1e-9) + x0)
            inside ^= hit
        u = X * math.sin(way) + Y * math.cos(way)
        stroke = .5 + .5 * np.sin(u * 1.55 + 1.2 * np.sin(X * .11 + Y * .07))
        inside &= (stroke > .10) | (self.r.rand(H, W) > .55)
        shade = .84 + .26 * stroke + self.r.normal(0, .035, (H, W))
        self.rgb[inside], self.a[inside] = (c * shade[..., None])[inside], 1

    def out(self):
        return np.dstack([np.clip(self.rgb, 0, 1), self.a])


def oval(x, y, a, b, turn=0., n=22):
    t = np.arange(n) * 2 * math.pi / n
    p = np.stack([a * np.cos(t), b * np.sin(t)], 1)
    c, s = math.cos(turn), math.sin(turn)
    return p @ np.array([[c, s], [-s, c]]) + [x, y]


def bowl(p, x, y, w, h, c=None):
    if c is not None:
        p.fill(oval(x, y, w * .86, h * .30), c, (0, 0))
    p.line([(x - w, y), (x - w * .8, y + h * .66), (x - w * .3, y + h), (x + w * .3, y + h), (x + w * .8, y + h * .66), (x + w, y)])
    p.line(oval(x, y, w, h * .34), True)


def hood(p, x, y, w, h):
    q = [(x - w * .8, y + h), (x - w, y + h * .3), (x - w * .85, y - h * .4), (x - w * .3, y - h), (x + w * .4, y - h), (x + w * .9, y - h * .3), (x + w, y + h * .3), (x + w * .8, y + h)]
    p.fill(q, BROWN * 1.15, (1, 1))
    p.line(q, True)
    deep = np.hypot((X - x) / (w * .64), (Y - y - h * .16) / (h * .68)) <= 1 + .05 * np.sin(np.arctan2(Y - y, X - x) * 3)
    p.rgb[deep], p.a[deep] = INK, 1                                        # dark, nobody in there has a face


def carrot(p):
    body = [(20, 44), (33, 20), (44, 16), (50, 22), (47, 32), (31, 43), (13, 52)]
    p.fill(body, ORANGE)
    p.line(body, True)
    for q in [[(48, 19), (58, 8)], [(50, 21), (66, 14)], [(51, 24), (68, 25)]]:
        p.line(q, c=GREEN, wide=1.7)
    for q in [[(36, 21), (40, 26)], [(29, 31), (34, 35)], [(23, 41), (26, 45)]]:
        p.line(q, wide=.8)


def sun(p):
    p.fill(oval(42, 30, 13, 13), YELLOW)
    p.line(oval(42, 30, 13, 13), True)
    for i in range(9):
        t = i * 2 * math.pi / 9 + .25
        k = 26 + 3 * math.sin(i * 2.4)
        p.line([(42 + 18 * math.cos(t), 30 + 18 * math.sin(t)), (42 + k * math.cos(t + .06), 30 + k * math.sin(t + .06))], c=YELLOW * .9, wide=1.5)


def mushroom(p):
    cap = [(14, 32), (19, 17), (36, 7), (54, 9), (67, 20), (71, 33), (42, 36)]
    p.fill(cap, BROWN)
    p.fill([(35, 36), (50, 36), (52, 53), (33, 53)], WHITE, (1, 0))
    p.line(cap, True)
    p.line([(35, 36), (34, 46), (30, 53), (54, 54), (51, 46), (50, 36)])


def bread(p):
    loaf = [(9, 38), (14, 22), (32, 14), (54, 14), (71, 23), (75, 38), (70, 46), (14, 47)]
    p.fill(loaf, ORANGE * .55 + BROWN * .5)
    p.line(loaf, True)
    for x in (26, 41, 56):
        p.line([(x + 4, 20), (x - 3, 32)], wide=1.0)


def egg(p):
    white = [(12, 33), (17, 17), (33, 10), (47, 14), (64, 13), (73, 27), (66, 42), (49, 45), (39, 52), (21, 47)]
    p.fill(white, WHITE, (1, 1))
    p.fill(oval(43, 29, 11, 9.5), YELLOW, (1.5, 1))
    p.line(white, True)
    p.line(oval(43, 29, 11, 9.5), True)


def fish(p):                                                               # no eye and no mouth: where its face would be it is just a fish
    body = [(9, 31), (22, 17), (42, 14), (59, 26), (59, 35), (42, 46), (22, 44)]
    tail = [(59, 28), (76, 16), (73, 31), (77, 46), (59, 34)]
    p.fill(body, GREEN * .5 + BROWN * .5)
    p.fill(tail, GREEN * .5 + BROWN * .5)
    p.line(body, True)
    p.line(tail)
    for x in (30, 39, 48):
        p.line([(x, 23), (x + 3, 30), (x, 37)], wide=.9)


def steam(p):
    bowl(p, 42, 34, 27, 20, ORANGE)
    for x, h in ((29, 20), (42, 24), (55, 19)):
        p.line([(x, 26), (x + 4, 26 - h * .33), (x - 3, 26 - h * .66), (x + 2, 26 - h)], wide=1.0)


def noodles(p):
    bowl(p, 42, 36, 29, 19)
    p.fill(oval(42, 32, 25, 9), YELLOW * .6 + WHITE * .4, (0, 0))
    t = np.linspace(0, 1, 160)
    tangle = np.stack([19 + 44 * t + 7 * np.sin(t * 27), 26 - 6 * np.sin(t * 3.14) + 7 * np.cos(t * 27 + t * 2)], 1)
    away = [(60, 27), (69, 22), (75, 30), (74, 42), (78, 52)]              # one of them wants to leave
    for q in (tangle, away):
        p.r.seed(3); p.line(q, wide=2.3, amp=.4)
        p.r.seed(3); p.line(q, wide=1.15, c=YELLOW * .55 + WHITE * .45, amp=.4)


def bee(p):
    for turn, x in ((-.75, 28), (.1, 49)):
        p.fill(oval(x, 14, 7, 11, turn), WHITE, (0, 0))
        p.line(oval(x, 14, 7, 11, turn), True)
    body = oval(43, 36, 24, 14)
    p.fill(body, YELLOW)
    for x, h in ((33, 11), (43, 13), (53, 11)):                            # stripes, one way
        p.line([(x, 36 - h), (x + 1.5, 36), (x, 36 + h)], wide=2.2, amp=.4)
    p.line(body, True)
    p.line([(13, 34), (7, 33), (4, 28)], wide=.9)
    p.line([(67, 37), (74, 38)], wide=1.0)


def red(p):                                                                # no thing at all, only as red as it gets
    t = np.linspace(0, 1, 120)
    q = np.stack([9 + 64 * t + 5 * np.sin(t * 60), 30 + (17 + 4 * np.sin(t * 5)) * np.sin(t * 60 + .9)], 1)
    p.fill([(12, 22), (28, 13), (52, 12), (70, 20), (72, 38), (54, 47), (28, 47), (13, 40)], RED * 1.12, (0, 0), 1.2)
    p.line(q, c=RED * .82, wide=1.9, amp=.4)


def same(p):                                                               # the big one and me
    hood(p, 24, 17, 14, 15)
    hood(p, 62, 25, 8, 9)
    bowl(p, 24, 40, 17, 15, RED)
    bowl(p, 62, 42, 11, 11, RED)


def round_(p):
    p.fill(oval(42, 30, 29, 23), YELLOW * .8 + ORANGE * .2, (1, 1))
    p.line(oval(42, 30, 32, 26), True)
    p.line(oval(42, 30, 27, 21), True, wide=.8)
    for x, y in ((29, 25), (43, 17), (56, 27), (49, 41), (32, 40)):
        p.fill(oval(x, y, 4.6, 4.2), RED, (0, 0))
        p.line(oval(x, y, 4.6, 4.2), True, wide=.8, amp=.4)


ALL = [carrot, sun, mushroom, bread, egg, fish, steam, noodles, bee, red, same, round_]
sheet = np.zeros((H, W * len(ALL), 4))
for i, draw in enumerate(ALL):
    page = Page(40 + i)
    draw(page)
    sheet[:, i * W:(i + 1) * W] = page.out()
os.makedirs(OUT, exist_ok=True)
Image.fromarray((np.clip(sheet, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'kid_drawings.png'))
print(len(ALL), 'drawings')
