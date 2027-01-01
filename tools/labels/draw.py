"""What is cut into the stations and jars: small pictures and letters, all drawn here by hand, stroke by stroke.
A Cut is a black sheet one cuts into: add() takes something away, spare() leaves something standing again.
Everything in a box from -1 to 1, y up. Content rule: nothing here may cross itself square, no faces, no eyes."""
import math
import numpy as np
from PIL import Image, ImageDraw

BIG = 6                                      # so many times finer it is drawn before it is made small


def smooth(pts, closed=True, n=10):
    """a soft line through all these points"""
    p = np.array(pts, float)
    m = len(p)
    out = []
    for i in range(m if closed else m - 1):
        a, b, c, d = (p[(i + k) % m] if closed else p[min(max(i + k, 0), m - 1)] for k in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-1])
    return np.array(out)


def turned(pts, deg, at=(0, 0)):
    r = math.radians(deg)
    p = np.array(pts, float)
    return np.stack([p[:, 0] * math.cos(r) - p[:, 1] * math.sin(r) + at[0], p[:, 0] * math.sin(r) + p[:, 1] * math.cos(r) + at[1]], 1)


def oval(x, y, rx, ry, deg=0, n=40):
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    return turned(np.stack([np.cos(a) * rx, np.sin(a) * ry], 1), deg, (x, y))


class Cut:
    def __init__(self, w, h, px):            # w, h: half the box in units, px: dots for one unit
        self.w, self.h, self.s = w, h, px * BIG
        self.im = Image.new("L", (int(round(2 * w * px)) * BIG, int(round(2 * h * px)) * BIG), 0)
        self.d = ImageDraw.Draw(self.im)
        self.moved = lambda p: p

    def _px(self, pts):
        p = self.moved(np.array(pts, float))
        return [((x + self.w) * self.s, (self.h - y) * self.s) for x, y in p]

    def add(self, pts, ink=255):
        self.d.polygon(self._px(pts), fill=ink)

    def spare(self, pts):
        self.add(pts, 0)

    def line(self, pts, wide, to=None, ink=255, soft=True, round_=True):
        """a stroke: as wide as `wide`, at its end as `to`"""
        p = smooth(pts, False) if soft and len(pts) > 2 else np.array(pts, float)
        if len(p) == 2:
            p = np.linspace(p[0], p[1], 12)
        to = wide if to is None else to
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        nrm = np.stack([-t[:, 1], t[:, 0]], 1)
        w = np.linspace(wide, to, len(p))[:, None] / 2
        self.add(np.concatenate([p + nrm * w, (p - nrm * w)[::-1]]), ink)
        if round_:
            self.add(oval(*p[0], wide / 2, wide / 2), ink)
            self.add(oval(*p[-1], to / 2, to / 2), ink)

    def chisel(self, pts, wide, soft, free=(True, True)):
        """a stroke of a letter: a little wider at its free ends, and cut off straight there"""
        p = smooth(pts, False) if soft or len(pts) > 2 else np.linspace(pts[0], pts[1], 16)
        a, b = p[1] - p[0], p[-1] - p[-2]
        far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]) / wide
        w = 0.92 + np.zeros(len(p))
        if free[0]:
            w += 0.36 * np.exp(-far * 1.6)
            p = np.concatenate([[p[0] - a / np.hypot(*a) * wide * 0.5], p])
            w = np.concatenate([[1.36], w])
        if free[1]:
            w[-len(far):] += 0.36 * np.exp(-(far[-1] - far) * 1.6)
            p = np.concatenate([p, [p[-1] + b / np.hypot(*b) * wide * 0.5]])
            w = np.concatenate([w, [1.36]])
        w = w[:, None] * wide / 2
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        nrm = np.stack([-t[:, 1], t[:, 0]], 1)
        for i in range(len(p) - 1):              # piece by piece, so a round one does not fold over
            self.add([p[i] + nrm[i] * w[i], p[i + 1] + nrm[i + 1] * w[i + 1], p[i + 1] - nrm[i + 1] * w[i + 1], p[i] - nrm[i] * w[i]])
        for i, f in ((0, free[0]), (-1, free[1])):
            if not f:
                self.add(oval(*p[i], wide * 0.46, wide * 0.46))

    def gap(self, pts, wide, to=None):
        self.line(pts, wide, to, 0)


# ---------------------------------------------------------------- pictures
def mortar(c):
    c.line([(0.10, 0.10), (0.62, 0.86)], 0.24, 0.34)
    c.gap([(-0.85, 0.16), (0.85, 0.16)], 0.12)
    c.add([(-0.80, 0.10), (0.80, 0.10), (0.80, -0.10), (0.66, -0.12), (0.54, -0.52), (0.30, -0.70), (0.42, -0.92), (-0.42, -0.92), (-0.30, -0.70), (-0.54, -0.52), (-0.66, -0.12), (-0.80, -0.10)])
    c.gap([(-0.60, -0.17), (0.60, -0.17)], 0.07)


def mince(c):                                # the long curved knife that rocks to and fro, and what it leaves behind
    blade = smooth([(-1.0, 0.46), (-0.72, -0.08), (-0.18, -0.30), (0.30, -0.12), (0.36, 0.04)], False)
    back = smooth([(0.36, 0.40), (-0.10, 0.30), (-0.60, 0.36), (-1.0, 0.46)], False)
    c.add(np.concatenate([blade, back]))
    c.line([(0.50, 0.20), (0.98, 0.34)], 0.26, 0.32)
    for x, y, r in ((-0.86, -0.56, 0.10), (-0.52, -0.68, 0.12), (-0.18, -0.60, 0.10), (0.14, -0.72, 0.12), (0.48, -0.58, 0.10), (0.80, -0.68, 0.11)):
        c.add(oval(x, y, r * 1.25, r, x * 40))


def dough(c):                                # a rolling pin on its way over a piece of dough
    c.add(smooth([(-0.98, -0.40), (-0.72, 0.02), (-0.20, 0.12), (0.40, -0.06), (0.92, -0.10), (0.98, -0.46), (0.62, -0.80), (0.0, -0.88), (-0.66, -0.80)]))
    c.gap(turned([(-1.02, 0), (1.02, 0)], 24, (0.0, 0.16)), 0.80)
    c.line(turned([(-0.60, 0), (0.60, 0)], 24, (0.0, 0.16)), 0.56, round_=False)
    for s in (-1, 1):
        c.line(turned([(s * 0.72, 0), (s * 1.00, 0)], 24, (0.0, 0.16)), 0.24)


def dolma(c):                                # a vine leaf, and before it one that is rolled up round its rice
    leaf = []
    for i in range(0, 361, 4):               # rounder than a maple's: three broad lobes and two low ones, small teeth all along, a notch at the stalk
        a = i - 90
        r = 0.74 + 0.13 * math.cos(math.radians(5 * (a - 90))) + 0.10 * math.sin(math.radians(a)) - 0.62 * math.exp(-(min(i, 360 - i) / 13.0) ** 2)
        r += 0.060 * (1 if (i // 4) % 3 == 0 else -0.35) * (0 if min(i, 360 - i) < 24 else 1)
        leaf.append((math.cos(math.radians(a)) * r * 1.02, math.sin(math.radians(a)) * r * 0.92 + 0.14))
    c.add(leaf)
    for a, r in ((90, 0.72), (24, 0.68), (156, 0.68)):
        c.gap([(0.0, -0.10), (math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r + 0.14)], 0.095, 0.05)
    roll = turned(smooth([(-0.80, 0.0), (-0.72, 0.21), (-0.34, 0.29), (0.34, 0.29), (0.72, 0.21), (0.80, 0.0), (0.72, -0.21), (0.34, -0.29), (-0.34, -0.29), (-0.72, -0.21)]), 8, (0.0, -0.60))
    mid = np.array([0.0, -0.60])
    c.spare(mid + (roll - mid) * np.array([1.12, 1.34]))
    c.add(roll)
    for x in (-0.44, 0.02, 0.48):
        c.gap(turned([(x - 0.12, 0.34), (x + 0.05, 0.0), (x - 0.02, -0.34)], 8, (0.0, -0.60)), 0.07)


def carrot(c):
    c.add(smooth([(-0.95, -0.72), (-0.30, -0.42), (0.22, 0.06), (0.36, 0.36), (0.20, 0.56), (-0.02, 0.50), (-0.40, 0.10), (-0.74, -0.36)]))
    for a, b in (((-0.50, -0.20), (-0.34, -0.32)), ((0.04, 0.02), (-0.14, 0.18)), ((-0.28, -0.44), (-0.40, -0.34)), ((0.30, 0.22), (0.16, 0.32))):
        c.gap([a, b], 0.075)
    for pts, w in (([(0.36, 0.52), (0.52, 0.66), (0.92, 0.62)], 0.19), ([(0.34, 0.60), (0.56, 0.80), (0.78, 0.98)], 0.20), ([(0.26, 0.64), (0.34, 0.82), (0.28, 1.0)], 0.19)):
        c.line(pts, 0.09, w)


def bread(c):                                # flat bread with the dents of the fingers, steaming
    c.add(smooth([(-0.96, -0.40), (-0.80, -0.02), (-0.30, 0.16), (0.36, 0.14), (0.84, -0.06), (0.96, -0.44), (0.66, -0.80), (0.10, -0.94), (-0.52, -0.88), (-0.86, -0.68)]))
    for x, y in ((-0.56, -0.20), (-0.10, -0.12), (0.38, -0.16), (-0.66, -0.50), (-0.20, -0.44), (0.26, -0.46), (0.66, -0.42), (-0.30, -0.72), (0.18, -0.74)):
        c.spare(oval(x, y, 0.115, 0.075, 0))
    for x in (-0.50, 0.0, 0.50):
        c.line([(x, 0.36), (x + 0.11, 0.54), (x - 0.09, 0.74), (x + 0.05, 0.96)], 0.13, 0.08)


def pizza(c):
    c.add(np.concatenate([[(0.02, -0.98)], smooth([(0.74, 0.44), (0.36, 0.56), (0.0, 0.60), (-0.38, 0.56), (-0.74, 0.44)], False)]))
    c.line([(-0.82, 0.62), (-0.42, 0.78), (0.0, 0.83), (0.42, 0.78), (0.82, 0.62)], 0.28)
    c.gap([(-0.86, 0.42), (-0.40, 0.575), (0.0, 0.615), (0.40, 0.575), (0.86, 0.42)], 0.085)
    for a, b, w in (((-0.52, 0.34), (-0.30, 0.20), 0.13), ((-0.14, 0.40), (0.12, 0.30), 0.13), ((0.34, 0.36), (0.50, 0.22), 0.13),       # strips and leaves only:
            ((-0.30, -0.06), (-0.10, -0.16), 0.13), ((0.10, 0.02), (0.32, -0.08), 0.13), ((-0.10, -0.46), (0.10, -0.38), 0.12), ((0.0, -0.74), (0.06, -0.66), 0.09)):       # a round thing in a wedge is an eye
        c.gap([a, b], w)


def shawarma(c):                             # wide above, slim below, the way it hangs before the coals
    c.line([(0, 0.74), (0, 0.96)], 0.13)
    c.add(smooth([(-0.62, 0.62), (-0.56, 0.72), (0.0, 0.76), (0.56, 0.72), (0.62, 0.62), (0.56, 0.20), (0.40, -0.30), (0.30, -0.58), (0.0, -0.64), (-0.30, -0.58), (-0.40, -0.30), (-0.56, 0.20)]))
    for y, w in ((0.50, 0.60), (0.26, 0.56), (0.02, 0.48), (-0.22, 0.40), (-0.44, 0.33)):
        s = 1 if round(y * 100) % 4 else -1
        c.gap([(-w * (1.1 if s > 0 else 0.52), y + 0.03), (-w * 0.3, y - 0.03), (w * 0.3, y + 0.02), (w * (1.1 if s < 0 else 0.52), y - 0.02)], 0.075)
    c.add([(-0.56, -0.76), (0.56, -0.76), (0.46, -0.96), (-0.46, -0.96)])


def pot(c):                                  # a wide pot with two ears, steaming
    c.add(smooth([(-0.74, 0.14), (0.74, 0.14), (0.76, -0.16), (0.62, -0.62), (0.34, -0.86), (0.0, -0.90), (-0.34, -0.86), (-0.62, -0.62), (-0.76, -0.16)]))
    c.line([(-0.86, 0.12), (0.86, 0.12)], 0.17)
    c.gap([(-0.74, -0.03), (0.74, -0.03)], 0.075)
    for s in (-1, 1):
        c.line([(s * 0.76, -0.16), (s * 0.98, -0.12), (s * 0.98, -0.36), (s * 0.70, -0.40)], 0.10)
    for x in (-0.42, 0.0, 0.42):
        c.line([(x, 0.36), (x + 0.11, 0.54), (x - 0.09, 0.74), (x + 0.05, 0.96)], 0.13, 0.08)


def road(c):                                 # a road that winds away to the hills, wide before you and narrow far off
    left = smooth([(-0.98, -0.96), (-0.60, -0.56), (0.06, -0.26), (0.20, -0.04), (-0.10, 0.14), (-0.26, 0.28), (-0.10, 0.42)], False)
    right = smooth([(0.30, -0.96), (0.48, -0.60), (0.74, -0.24), (0.62, 0.02), (0.22, 0.18), (0.00, 0.29), (0.04, 0.42)], False)
    c.add(np.concatenate([left, right[::-1]]))
    for a, b, w in (((-0.28, -0.92), (-0.08, -0.66), 0.12), ((0.14, -0.50), (0.36, -0.30), 0.09), ((0.42, -0.08), (0.24, 0.05), 0.06)):
        c.gap([a, b], w, w * 0.75)
    c.line([(-1.04, 0.40), (-0.72, 0.66), (-0.42, 0.80), (-0.16, 0.56)], 0.11, 0.08)      # two hills, one behind the other
    c.line([(-0.10, 0.62), (0.20, 0.90), (0.52, 0.86), (0.80, 0.58), (1.04, 0.44)], 0.11, 0.08)


def roast(c):                                # meat on a bar with a crank, over three flames
    c.line([(-1.0, 0.44), (0.90, 0.44)], 0.10)
    c.line([(0.90, 0.46), (0.90, 0.14)], 0.10)
    c.line([(0.90, 0.13), (1.02, 0.13)], 0.12)
    c.add(smooth([(-0.66, 0.44), (-0.52, 0.76), (-0.12, 0.86), (0.32, 0.80), (0.60, 0.60), (0.62, 0.32), (0.36, 0.10), (-0.10, 0.04), (-0.52, 0.12)]))
    for x in (-0.30, 0.02, 0.34):
        c.gap([(x - 0.05, 0.92), (x + 0.05, 0.44), (x - 0.03, -0.02)], 0.07)
    for x, h in ((-0.58, 0.80), (0.0, 1.0), (0.56, 0.80)):
        c.add(np.array([(x, -0.96)]) + np.concatenate([smooth([(-0.14, 0.02), (-0.25, 0.22), (-0.20, 0.44), (-0.04, 0.62), (0.02, 0.86)], False), smooth([(0.02, 0.86), (0.14, 0.62), (0.12, 0.44), (0.20, 0.52), (0.27, 0.24), (0.16, 0.02)], False)]) * [1.0, h])


def kebab(c):                                # two long ones on their flat irons, with the marks of the fingers
    for y0, x0 in ((0.36, 0.06), (-0.36, -0.06)):
        at = lambda pts: [(x + x0, y + y0) for x, y in pts]
        c.line(at([(-0.96, 0.0), (0.94, 0.0)]), 0.10, round_=False)
        c.add(at([(-1.08, 0.0), (-0.94, 0.09), (-0.94, -0.09)]))
        c.add(at([(-0.66, 0.17), (0.56, 0.17), (0.56, -0.17), (-0.66, -0.17)]))
        for i in range(5):
            c.add(at(oval(-0.56 + i * 0.255, 0.0, 0.155, 0.25)))
        for i in range(4):
            x = -0.56 + (i + 0.5) * 0.255
            c.gap(at([(x + 0.03, 0.12), (x - 0.03, -0.06)]), 0.05, 0.03)
        c.add(at(oval(0.98, 0.0, 0.12, 0.12)))
        c.spare(at(oval(0.98, 0.0, 0.05, 0.05)))


def fish(c):
    c.add(smooth([(-0.98, 0.0), (-0.60, 0.30), (-0.10, 0.40), (0.36, 0.22), (0.56, 0.05), (0.56, -0.05), (0.36, -0.22), (-0.10, -0.40), (-0.60, -0.30)]))
    c.add(smooth([(0.46, 0.0), (0.72, 0.24), (1.0, 0.42), (0.90, 0.0), (1.0, -0.42), (0.72, -0.24)]))
    c.add(smooth([(-0.34, 0.34), (-0.06, 0.62), (0.28, 0.52), (0.22, 0.26)]))
    c.gap([(-0.54, 0.40), (-0.40, 0.0), (-0.54, -0.40)], 0.09)
    for x in (-0.14, 0.12, 0.36):
        c.gap([(x - 0.02, 0.17), (x + 0.07, 0.0), (x - 0.02, -0.17)], 0.065)


def cat(c):                                  # one that sits with its back to you and waits, its tail laid round it. From behind, so there is no face to draw
    c.add(smooth([(-0.10, 0.34), (0.10, 0.34), (0.30, 0.02), (0.46, -0.44), (0.40, -0.84), (0.0, -0.94), (-0.40, -0.84), (-0.46, -0.44), (-0.30, 0.02)]))
    c.add(smooth([(0.0, 0.76), (0.27, 0.66), (0.32, 0.42), (0.18, 0.22), (-0.18, 0.22), (-0.32, 0.42), (-0.27, 0.66)]))
    for s in (-1, 1):
        c.add([(s * 0.33, 0.44), (s * 0.35, 0.98), (s * 0.04, 0.70)])
    c.gap([(0.40, -0.66), (0.12, -0.74), (-0.24, -0.66)], 0.085)
    c.line([(0.34, -0.84), (0.74, -0.78), (0.90, -0.42), (0.72, -0.10), (0.80, 0.16)], 0.17, 0.10)


def sheep(c):                                # only its shape: no eye, no mouth
    c.add(smooth([(-0.62, 0.34), (-0.36, 0.60), (-0.10, 0.48), (0.14, 0.64), (0.36, 0.48), (0.64, 0.46), (0.68, 0.14), (0.80, -0.10), (0.58, -0.34), (0.28, -0.30), (0.04, -0.42), (-0.22, -0.30), (-0.52, -0.38), (-0.68, -0.12), (-0.56, 0.06)]))
    c.gap(smooth([(-0.98, 0.32), (-0.80, 0.56), (-0.54, 0.44), (-0.52, 0.18), (-0.72, 0.02), (-0.94, 0.08)]), 0.13)
    c.add(smooth([(-0.98, 0.20), (-0.86, 0.48), (-0.62, 0.50), (-0.52, 0.30), (-0.64, 0.10), (-0.84, 0.06)]))
    c.line([(-0.60, 0.50), (-0.42, 0.40)], 0.11, 0.07)
    for x in (-0.44, -0.18, 0.28, 0.54):
        c.line([(x, -0.26), (x + 0.02, -0.86)], 0.14, 0.13, round_=False)


def cleaver(c):
    c.add(turned([(-0.98, 0.42), (0.22, 0.42), (0.22, -0.14), (0.14, -0.36), (-0.40, -0.44), (-0.98, -0.36)], 12, (0.0, 0.0)))
    c.spare(oval(*turned([(-0.80, 0.24)], 12)[0], 0.09, 0.09))
    c.line(turned([(0.40, 0.22), (0.98, 0.22)], 12), 0.24, 0.30)


# -- on jars, jugs and sacks: smaller, so simpler
def drumstick(c):                            # (A slice of steak with its round bone looked at you.)
    c.add(smooth([(-0.94, 0.20), (-0.78, 0.60), (-0.38, 0.74), (0.02, 0.52), (0.26, 0.16), (0.44, -0.12), (0.34, -0.26), (0.02, -0.24), (-0.44, -0.30), (-0.80, -0.12)]))
    c.gap([(-0.74, 0.22), (-0.62, 0.46), (-0.36, 0.56)], 0.10)
    c.line([(0.34, -0.14), (0.72, -0.42)], 0.20, 0.16)
    c.add(smooth([(0.66, -0.44), (0.72, -0.26), (0.90, -0.28), (0.98, -0.46), (0.88, -0.62), (0.70, -0.66)]))


def pan(c):                                  # a pan from the side, its long handle, and what sizzles in it
    c.add([(-0.98, 0.12), (0.30, 0.12), (0.16, -0.26), (-0.84, -0.26)])
    c.line([(0.22, 0.02), (0.62, 0.16), (1.02, 0.24)], 0.17, 0.13)
    c.line([(-0.62, 0.30), (-0.70, 0.52), (-0.56, 0.72)], 0.13, 0.06)
    c.line([(-0.10, 0.30), (-0.20, 0.60), (-0.02, 0.90)], 0.13, 0.06)
    c.line([(-0.86, -0.56), (0.18, -0.56)], 0.13, 0.13)


def drop(c):
    c.add(np.concatenate([[(0.0, 0.98)], smooth([(0.34, 0.34), (0.60, -0.18), (0.50, -0.66), (0.0, -0.92), (-0.50, -0.66), (-0.60, -0.18), (-0.34, 0.34)], False)]))
    c.gap([(-0.34, -0.22), (-0.30, -0.52), (-0.06, -0.68)], 0.14)


def cow(c):                                  # only its shape, like the sheep
    c.add(smooth([(-0.50, 0.40), (0.0, 0.34), (0.60, 0.40), (0.74, 0.22), (0.72, -0.14), (0.40, -0.26), (0.0, -0.22), (-0.42, -0.30), (-0.62, 0.02)]))
    c.add(smooth([(-0.98, 0.20), (-0.86, 0.52), (-0.62, 0.58), (-0.46, 0.36), (-0.62, 0.12), (-0.86, 0.04)]))
    c.line([(-0.64, 0.54), (-0.46, 0.66), (-0.50, 0.88)], 0.13, 0.07)
    c.line([(-0.86, 0.50), (-1.00, 0.66), (-0.94, 0.88)], 0.13, 0.07)
    for x in (-0.44, -0.18, 0.44, 0.66):
        c.line([(x, -0.12), (x, -0.84)], 0.17, 0.15, round_=False)
    c.add(oval(0.18, -0.30, 0.17, 0.15))
    c.line([(0.72, 0.30), (0.90, 0.16), (0.92, -0.22)], 0.08, 0.14)


def tomato(c):
    c.add(smooth([(0.0, 0.42), (0.44, 0.52), (0.84, 0.26), (0.92, -0.20), (0.62, -0.70), (0.0, -0.88), (-0.62, -0.70), (-0.92, -0.20), (-0.84, 0.26), (-0.44, 0.52)]))
    for a in (200, 240, 292, 336):
        r = math.radians(a)
        c.gap([(0.0, 0.42), (math.cos(r) * 0.52, 0.44 + math.sin(r) * 0.40)], 0.22, 0.05)
    c.line([(0.0, 0.46), (0.05, 0.70), (0.22, 0.92)], 0.16)


def lemon(c):
    c.add(turned(smooth([(-1.0, 0.0), (-0.74, 0.18), (-0.40, 0.52), (0.10, 0.60), (0.56, 0.36), (0.74, 0.14), (0.94, 0.0), (0.74, -0.14), (0.56, -0.36), (0.10, -0.60), (-0.40, -0.52), (-0.74, -0.18)]), 24, (0, -0.16)))
    c.gap(turned([(-0.30, 0.34), (0.08, 0.40), (0.40, 0.22)], 24, (0, -0.16)), 0.12)
    c.add(turned(smooth([(0.0, 0.0), (0.26, 0.20), (0.62, 0.12), (0.30, -0.12)]), 160, (0.44, 0.78)))


def seeds(c):                                # sesame, in rows like grain in a hand. (Strewn about it was a paw print, and a spoon that drips a glass on a stem.)
    seed = np.concatenate([[(0.0, 0.34)], smooth([(0.13, 0.08), (0.185, -0.10), (0.11, -0.26), (0.0, -0.29), (-0.11, -0.26), (-0.185, -0.10), (-0.13, 0.08)], False)])
    for y, xs in ((0.66, (-0.48, 0.04, 0.56)), (0.04, (-0.74, -0.22, 0.30, 0.82)), (-0.58, (-0.48, 0.04, 0.56))):
        for x in xs:
            c.add(turned(seed, -28, (x, y)))


def bowl(c):                                 # yogurt, heaped up, with a curl on top. (With a stick in it it was the mortar once more.)
    c.add(smooth([(-0.66, 0.16), (-0.62, 0.38), (-0.36, 0.50), (-0.24, 0.72), (0.02, 0.80), (0.24, 0.96), (0.20, 0.74), (0.36, 0.52), (0.62, 0.38), (0.66, 0.16)]))
    c.gap([(-0.30, 0.42), (0.0, 0.34), (0.34, 0.44)], 0.09)
    c.gap([(-0.95, 0.12), (0.95, 0.12)], 0.12)
    c.add(smooth([(-0.92, 0.00), (-0.80, 0.05), (0.80, 0.05), (0.92, 0.00), (0.74, -0.46), (0.34, -0.74), (-0.34, -0.74), (-0.74, -0.46)]))
    c.add([(-0.34, -0.70), (0.34, -0.70), (0.42, -0.92), (-0.42, -0.92)])


def olives(c):                               # a hanging twig with one olive. Two of them side by side look at you
    c.line([(0.42, 0.98), (0.16, 0.52), (-0.10, 0.02), (-0.44, -0.66)], 0.12, 0.08)
    for x, y, a, l in ((0.24, 0.66, 168, 0.98), (0.10, 0.36, -2, 0.92), (-0.08, 0.02, 190, 0.84), (-0.36, -0.52, -118, 0.40)):
        c.add(turned(smooth([(0.02, 0.0), (0.34 * l, 0.16), (l, 0.0), (0.34 * l, -0.16)]), a, (x, y)))
    c.line([(-0.16, -0.14), (0.20, -0.20)], 0.08)
    c.add(oval(0.38, -0.50, 0.32, 0.42, 14))
    c.gap([(0.22, -0.32), (0.20, -0.56)], 0.11)


def comb(c):                                 # honey: a piece of comb and a drop. (Three cells round a middle, each with a hole in it, looked at you.)
    for x, y in ((-0.62, 0.52), (0.08, 0.52), (-0.27, -0.09), (0.43, -0.09)):
        c.add([(x + math.cos(math.radians(a)) * 0.355, y + math.sin(math.radians(a)) * 0.355) for a in range(30, 390, 60)])
    c.line([(0.43, -0.30), (0.43, -0.58)], 0.10)
    c.add(np.concatenate([[(0.43, -0.42)], smooth([(0.59, -0.72), (0.56, -0.90), (0.43, -0.97), (0.30, -0.90), (0.27, -0.72)], False)]))


def lentils(c):
    for x, y, a in ((-0.50, -0.54, 6), (0.18, -0.62, -8), (0.74, -0.44, 14), (-0.16, -0.06, -6), (0.44, 0.06, 10), (0.10, 0.52, 0)):
        c.add(oval(x, y, 0.32, 0.22, a))


def chickpeas(c):                            # a handful of them. Each has its beak, and no two stand level: without that they were eyes
    for x, y, a, r in ((-0.58, -0.56, 150, 0.27), (0.08, -0.70, 20, 0.25), (0.68, -0.46, 62, 0.27), (-0.24, 0.02, 112, 0.27), (0.40, 0.18, 35, 0.25), (-0.04, 0.66, 75, 0.27)):
        c.add(turned(smooth([(1.42 * r, 0.10 * r), (0.72 * r, 0.66 * r), (-0.10 * r, 0.98 * r), (-0.86 * r, 0.56 * r), (-0.96 * r, -0.30 * r), (-0.30 * r, -0.94 * r), (0.56 * r, -0.80 * r), (0.98 * r, -0.24 * r)]), a, (x, y)))


def pod(c):                                  # an open pea pod
    c.add(turned(smooth([(-1.0, 0.10), (-0.60, 0.40), (0.0, 0.50), (0.60, 0.40), (1.0, 0.06), (0.60, -0.36), (0.0, -0.48), (-0.60, -0.36)]), 24))
    c.spare(turned(smooth([(-0.80, 0.08), (-0.44, 0.28), (0.0, 0.33), (0.46, 0.27), (0.80, 0.06), (0.46, -0.20), (0.0, -0.28), (-0.44, -0.20)]), 24))
    for i, r in ((-0.48, 0.17), (-0.02, 0.21), (0.44, 0.17)):
        c.add(oval(*turned([(i, 0.02)], 24)[0], r, r))


def grains(c):                               # rice: long grains
    for x, y, a in ((-0.56, 0.22, 62), (0.02, 0.42, 84), (0.58, 0.20, 112), (-0.28, -0.46, 70), (0.36, -0.48, 104)):
        c.add(turned(smooth([(-0.44, 0.0), (-0.24, 0.15), (0.16, 0.16), (0.44, 0.03), (0.18, -0.13), (-0.24, -0.13)]), a, (x, y)))


def ear(c):                                  # flour: an ear of wheat
    c.line([(-0.30, -1.0), (-0.12, -0.40), (0.02, 0.30)], 0.11)
    for i in range(4):
        y = -0.36 + i * 0.32
        x = -0.12 + i * 0.045
        c.add(turned(smooth([(0.0, 0.0), (0.18, 0.15), (0.50, 0.10), (0.24, -0.10)]), 52, (x + 0.05, y)))
        c.add(turned(smooth([(0.0, 0.0), (0.18, 0.10), (0.50, -0.10), (0.24, -0.15)]), 124, (x - 0.05, y + 0.04)))
    c.add(turned(smooth([(0.0, 0.0), (0.18, 0.14), (0.52, 0.0), (0.18, -0.14)]), 84, (0.05, 0.50)))


# ---------------------------------------------------------------- letters: 1 high, cut with a few strokes of the knife
LETTERS = {      # width, strokes
    "A": (0.74, [[(0.0, 0), (0.37, 1)], [(0.37, 1), (0.74, 0)], [(0.17, 0.32), (0.57, 0.32)]]),
    "B": (0.60, [[(0.0, 0), (0.0, 1)], [(0.0, 0.96), (0.36, 0.96), (0.50, 0.76), (0.34, 0.54), (0.0, 0.54)], [(0.30, 0.54), (0.58, 0.40), (0.56, 0.12), (0.34, 0.04), (0.0, 0.04)]]),
    "C": (0.62, [[(0.62, 0.80), (0.40, 0.98), (0.10, 0.84), (0.0, 0.5), (0.10, 0.16), (0.40, 0.02), (0.62, 0.20)]]),
    "D": (0.66, [[(0.0, 0), (0.0, 1)], [(0.0, 0.96), (0.32, 0.94), (0.62, 0.74), (0.64, 0.30), (0.34, 0.06), (0.0, 0.04)]]),
    "E": (0.52, [[(0.0, 0), (0.0, 1)], [(0.0, 0.95), (0.52, 0.95)], [(0.0, 0.52), (0.42, 0.52)], [(0.0, 0.05), (0.52, 0.05)]]),
    "F": (0.52, [[(0.0, 0), (0.0, 1)], [(0.0, 0.95), (0.52, 0.95)], [(0.0, 0.50), (0.42, 0.50)]]),
    "G": (0.66, [[(0.62, 0.80), (0.38, 0.98), (0.10, 0.84), (0.0, 0.5), (0.10, 0.16), (0.38, 0.02), (0.64, 0.14)], [(0.64, 0.10), (0.64, 0.44), (0.40, 0.44)]]),
    "H": (0.64, [[(0.0, 0), (0.0, 1)], [(0.64, 0), (0.64, 1)], [(0.0, 0.50), (0.64, 0.50)]]),
    "I": (0.0, [[(0.0, 0), (0.0, 1)]]),
    "K": (0.60, [[(0.0, 0), (0.0, 1)], [(0.56, 1.0), (0.04, 0.44)], [(0.20, 0.58), (0.60, 0.0)]]),
    "L": (0.50, [[(0.0, 0), (0.0, 1)], [(0.0, 0.05), (0.50, 0.05)]]),
    "M": (0.84, [[(0.0, 0), (0.06, 1)], [(0.06, 1), (0.42, 0.28)], [(0.42, 0.28), (0.78, 1)], [(0.78, 1), (0.84, 0)]]),
    "N": (0.66, [[(0.0, 0), (0.0, 1)], [(0.0, 1), (0.66, 0)], [(0.66, 0), (0.66, 1)]]),
    "O": (0.72, [[(0.36, 0.98), (0.08, 0.82), (0.0, 0.5), (0.08, 0.18), (0.36, 0.02), (0.64, 0.18), (0.72, 0.5), (0.64, 0.82), (0.36, 0.98)]]),
    "P": (0.56, [[(0.0, 0), (0.0, 1)], [(0.0, 0.96), (0.38, 0.95), (0.56, 0.72), (0.38, 0.46), (0.0, 0.45)]]),
    "R": (0.60, [[(0.0, 0), (0.0, 1)], [(0.0, 0.96), (0.38, 0.95), (0.56, 0.72), (0.38, 0.48), (0.0, 0.47)], [(0.26, 0.46), (0.60, 0.0)]]),
    "S": (0.54, [[(0.52, 0.82), (0.28, 0.98), (0.04, 0.84), (0.06, 0.62), (0.30, 0.50), (0.50, 0.36), (0.50, 0.14), (0.26, 0.02), (0.0, 0.18)]]),
    "T": (0.66, [[(0.0, 0.95), (0.66, 0.95)], [(0.33, 0.95), (0.33, 0.0)]]),
    "U": (0.64, [[(0.0, 1), (0.0, 0.34), (0.12, 0.08), (0.32, 0.02), (0.52, 0.08), (0.64, 0.34), (0.64, 1)]]),
    "W": (0.96, [[(0.0, 1), (0.22, 0)], [(0.22, 0), (0.48, 0.74)], [(0.48, 0.74), (0.74, 0)], [(0.74, 0), (0.96, 1)]]),
    "Y": (0.68, [[(0.0, 1), (0.34, 0.48)], [(0.68, 1), (0.34, 0.48)], [(0.34, 0.50), (0.34, 0.0)]]),
    "Z": (0.60, [[(0.02, 0.95), (0.58, 0.95)], [(0.58, 0.95), (0.02, 0.05)], [(0.0, 0.05), (0.60, 0.05)]]),
}
AIR = 0.44                                   # between two letters, middle of stroke to middle of stroke


def word_wide(word):
    return sum(LETTERS[l][0] for l in word) + AIR * (len(word) - 1)


def _free(end, stroke, strokes):
    """does this end of a stroke stand alone, or does it run into another one?"""
    if stroke[0] == stroke[-1]:
        return False
    for o in strokes:
        if o is not stroke:
            p = smooth(o, False) if len(o) > 2 else np.linspace(o[0], o[1], 24)
            if np.hypot(*(p - np.array(end)).T).min() < 0.09:
                return False
    return True


def write(c, word, x, y, high, thick=0.21, dice=None):
    """the word with its middle at x, its foot at y"""
    dice = dice or np.random.default_rng(sum(map(ord, word)))
    body = high * (1 - thick)                 # the strokes stand over by half their width
    x -= word_wide(word) * body / 2
    y += high * thick / 2
    for l in word:
        w, strokes = LETTERS[l]
        lift, lean = dice.uniform(-0.035, 0.035), dice.uniform(-0.03, 0.03)
        for s in strokes:
            p = [(x + (a + (b - 0.5) * lean) * body, y + (b + lift) * body) for a, b in s]
            c.chisel(p, high * thick * dice.uniform(0.94, 1.08), len(s) > 3, [_free(e, s, strokes) for e in (s[0], s[-1])])
        x += (w + AIR) * body
