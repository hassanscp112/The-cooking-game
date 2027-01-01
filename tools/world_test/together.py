#!/usr/bin/env python3
"""Two copies of the big map ran side by side, each with its own moving zero, and each wrote down every frame where it is on the map and where it sees the friend (words `log`
in roam.gd). How far is what one sees from where the friend really is, and does it jump when a zero moves?   together.py A.csv B.csv"""
import csv
import sys
import numpy as np

ROUND = 300000.0
def short(d): return (d + ROUND / 2) % ROUND - ROUND / 2
def read(f):
    r = [list(map(float, x)) for x in csv.reader(open(f))]
    n = min(len(x) for x in r if len(x) >= 10)
    return np.array([x[:n] for x in r if len(x) >= 10])

a, b = read(sys.argv[1]), read(sys.argv[2])
for name, me, other in ("A sees B", a, b), ("B sees A", b, a):
    t0, t1 = max(me[0, 0], other[0, 0]), min(me[-1, 0], other[-1, 0])
    m = me[(me[:, 0] > t0) & (me[:, 0] < t1)]
    ox = np.unwrap(other[:, 1], period=ROUND)
    tx, tz = np.interp(m[:, 0], other[:, 0], ox), np.interp(m[:, 0], other[:, 0], other[:, 3])
    off = np.hypot(short(m[:, 7] - tx), m[:, 9] - tz)
    speed = np.hypot(np.gradient(ox, other[:, 0]), np.gradient(other[:, 3], other[:, 0]))
    step = np.hypot(short(np.diff(m[:, 7])), np.diff(m[:, 9]))           # how far the friend goes in one of our frames
    dt = np.diff(m[:, 0])
    go = step / np.maximum(dt, 1e-3)
    mine = np.nonzero(np.diff(m[:, 4]))[0]
    his = [int(np.searchsorted(m[:, 0], other[i + 1, 0])) for i in np.nonzero(np.diff(other[:, 4]))[0]]
    his = [i for i in his if 3 < i < len(off) - 8]
    seam = np.nonzero(np.abs(np.diff(m[:, 7])) > ROUND / 2)[0]
    print("%s: %d frames, friend at up to %.1f m/s; apart from the truth: middle %.2f m, 99 of 100 under %.2f m, most %.2f m" % (name, len(m), np.percentile(speed, 99), np.median(off), np.percentile(off, 99), off.max()))
    print("   own zero moved %d times, the friend's %d times, the friend crossed the edge of the map %d times" % (len(mine), len(his), len(seam)))
    steady = np.abs(np.diff(off))
    print("   from one frame to the next the error changes by %.3f m (middle), %.3f m (most, whole ride)" % (np.median(steady), steady.max()))
    for what, at in ("own zero moves", mine), ("friend's zero moves", his), ("friend crosses the edge", seam):
        if len(at):
            near = [steady[max(0, i - 1):i + 7].max() for i in at]
            print("   most within 7 frames of '%s': %s" % (what, ", ".join("%.3f" % x for x in near)))
    print("   own frames: middle %.1f ms, longest %.1f ms; a move took %s us" % (np.median(dt) * 1000, dt.max() * 1000, sorted(set(int(x) for x in m[1:, 5][np.diff(m[:, 4]) != 0]))))
