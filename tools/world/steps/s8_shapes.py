"""Shapes of lands on the map: wide instead of ribbons and specks, and never a cross seen from above. Used by s8_life and s8_kinds."""
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, maximum_filter1d, distance_transform_edt, label
import no_cross
from world import *

MD = ('nearest', 'wrap')


def grown(m, n=2):
    """m and all that is within n (1, 2 or 3) cells of it, round"""
    m = np.asarray(m, 'u1')
    for i in range(n): m = maximum_filter(m, 3, mode=MD) if i % 2 == 0 and n > 1 else np.maximum(maximum_filter1d(m, 3, 0, mode='nearest'), maximum_filter1d(m, 3, 1, mode='wrap'))
    return m > 0


def parts(m):
    """Numbers the patches of m, round the back of the map too: (numbers, size of each in cells)"""
    part = label(m, np.ones((3, 3)))[0]
    for r in np.where((part[:, 0] > 0) & (part[:, -1] > 0))[0]: part[part == part[r, -1]] = part[r, 0]
    size = np.bincount(part.ravel()); size[0] = 0; return part, size


def inner(m, reach):
    """What is left of m when everything narrower than 2 x reach cells is taken away"""
    p = np.pad(m, ((0, 0), (20, 20)), mode='wrap'); core = distance_transform_edt(p) > reach
    return ((distance_transform_edt(~core) <= reach + .5) & p)[:, 20:-20] if core.any() else np.zeros_like(m)


def round_(m):
    """The wide and the round patches of m, without its ribbons and branches: what is longer than 3.5 times its width is cut where it is narrow"""
    out = inner(m, 6)
    for reach in (2, 3, 4, 5):
        part, size = parts(inner(m, reach)); k = np.where(size > 0)[0]
        if not len(k): break
        r, c = np.where(part > 0); i = part[r, c]; least, most = np.full((2, len(size)), 9999), np.full((2, len(size)), -1)
        for n, x in enumerate((r, c)): np.minimum.at(least[n], i, x); np.maximum.at(most[n], i, x)
        deep = np.zeros(len(size)); np.maximum.at(deep, i, distance_transform_edt(np.pad(part > 0, ((0, 0), (20, 20)), mode='wrap'))[:, 20:-20][r, c]); keep = np.zeros(len(size), bool); keep[k] = np.hypot(*(most - least + 1)[:, k]) < 7 * deep[k]; out |= keep[part]
    return out


def wide(m, ground, reach=3.5, full=.45, least=40, share=.01):
    """Lands that the rock makes, as few wide patches: where the ground around is mostly m, at least `least` cells each, the biggest first, until they fill `share` of all land"""
    near = gaussian_filter(m.astype('f4'), reach, mode=MD) / np.maximum(gaussian_filter(ground.astype('f4'), reach, mode=MD), .05)
    part, size = parts(round_((near > full) & ground)); order = np.argsort(-size); order = order[size[order] >= least]; keep = np.zeros(len(size), bool); left = share * (ground > 0).sum()
    for i in order:
        if size[i] <= left: keep[i] = True; left -= size[i]
    return keep[part]


def plain(m, r, c, R, at):
    """Would anybody see a cross there? Straight arms, full all along, and nothing between them"""
    turn = np.radians(np.angle(np.exp(4j * np.radians(at)).mean()) * 180 / np.pi / 4); y, x = np.mgrid[-R:R + 1, -R:R + 1]; u, v = x * np.cos(turn) - y * np.sin(turn), x * np.sin(turn) + y * np.cos(turn)
    q = m[np.clip(r + y, 0, H - 1), (c + x) % W]; d = np.minimum(abs(u), abs(v)); disc = np.hypot(x, y) <= R; return q[disc & (d <= max(.5, .12 * R))].mean() > .88 and q[disc & (d > .36 * R)].mean() < .15


def crosses(m, radii=(3, 4, 5, 6, 8, 11, 15, 20, 27)):
    """Where m looks like a plus or a cross from above: [(row, column, radius, angles of the four arms)]"""
    out = []; n = 48; a = np.arange(n) * 2 * np.pi / n
    if not m.any() or m.all(): return out
    deep = distance_transform_edt(np.pad(m, ((0, 0), (20, 20)), mode='wrap'))[:, 20:-20]
    for R in radii:
        r, c = np.where(m & (deep <= .5 * R + 1.5))                                        # where the arms meet, the ground between them is near
        hit = lambda q: m[np.clip(np.rint(r[:, None] - q * np.sin(a)).astype(int), 0, H - 1), np.rint(c[:, None] + q * np.cos(a)).astype(int) % W]
        far, mid = hit(R), hit(.65 * R); starts = lambda x: (x & ~np.roll(x, 1, 1)).sum(1)
        good = np.where((starts(far) == 4) & (starts(mid) == 4) & (far.mean(1) < .7) & (mid.mean(1) < .88))[0]
        for i in good:
            s = np.where(far[i] & ~np.roll(far[i], 1))[0]; e = np.where(far[i] & ~np.roll(far[i], -1))[0]; e = np.array([min((x - y) % n for x in e) for y in s]); at = (s + e / 2) * 360 / n; gap = np.diff(np.append(at, at[0] + 360))
            if (abs(gap - 90) < 25).all() and e.max() < n * .2 and plain(m, r[i], c[i], R, at): out.append((int(r[i]), int(c[i]), R, at % 360, e))
    return out


def uncross(a, codes, on):
    """Takes the thinnest arm off every cross that a land of `codes` makes: the land beside it takes its place"""
    n = 0
    for k in codes:
        for turn in range(6):
            found = crosses(a == k)
            if not found: break
            n += 1 if turn == 0 else 0; gone = np.zeros((H, W), bool)
            for r, c, R, at, e in found:
                g = at[int(e.argmin())]; y, x = np.mgrid[-2 * R:2 * R + 1, -2 * R:2 * R + 1]; d = np.hypot(y, x); w = abs((np.degrees(np.arctan2(-y, x)) - g + 180) % 360 - 180); s = (w < 26) & (d > .3 * R) & (d < 2 * R); rr, cc = r + y[s], c + x[s]; ok = (rr >= 0) & (rr < H); gone[rr[ok], cc[ok] % W] = True
            gone &= a == k; p = np.pad(~gone & on & (a != k), ((0, 0), (40, 40)), mode='wrap'); i = distance_transform_edt(~p, return_distances=False, return_indices=True)[:, :, 40:-40]; a[gone] = a[i[0], (i[1] - 40) % W][gone]
    return n


def unplus(a, on, never=(), home=None, rounds=8):
    """Takes away the smallest pluses, with arms of one to three cells, which crosses() is too coarse to see: a corner is filled or an arm is taken off, whatever makes no impossible neighbours and no new plus.
    never: pairs of codes that may not touch. home: another map (the biomes, while a is the kinds); a code only spreads to ground that is alike there, where that can be. Gives how many were changed and how many are left"""
    bad = np.zeros((256, 256), bool); done = 0
    for x, y in never: bad[x, y] = bad[y, x] = True
    def touches(q, k): return sum(int(bad[k, a[(r + y), (c + x) % W]]) for r, c in q for y, x in ((0, 1), (0, -1), (1, 0), (-1, 0)) if 0 <= r + y < H)
    def near(r, c):                                                                        # pluses of any code round this place
        b = a[max(r - 7, 0):r + 8, np.arange(c - 7, c + 8) % W]; b = np.pad(b, 1); return sum(len(no_cross.find(b == k)) for k in np.unique(b) if k)
    for turn in range(rounds):
        todo = [(r, c, w, k) for k in np.unique(a[on]) if k for r, c, w in no_cross.find((a == k) & on)]; left = len(todo)
        for r, c, w, k in todo:
            ways = [([(r + y, (c + x) % W)], int(k)) for y in (-1, w) for x in (-1, w)]
            for arm in ([(r - 1, (c + i) % W) for i in range(w)], [(r + w, (c + i) % W) for i in range(w)], [(r + i, (c - 1) % W) for i in range(w)], [(r + i, (c + w) % W) for i in range(w)]):
                ways += [(arm, int(v)) for v in np.unique([a[min(max(y + i, 0), H - 1), (x + j) % W] for y, x in arm for i in (-1, 0, 1) for j in (-1, 0, 1)]) if v and v != k]
            best = None; was = near(r, c)
            for q, v in ways:
                if not all(0 <= y < H and on[y, x] for y, x in q): continue
                old = [a[t] for t in q]; worse = touches(q, v) - sum(touches([t], o) for t, o in zip(q, old)); alike = sum(int(a[min(max(y + i, 0), H - 1), (x + j) % W] == v) for y, x in q for i in (-1, 0, 1) for j in (-1, 0, 1)) / len(q)
                far = 0 if home is None else sum(not any(a[min(max(y + i, 0), H - 1), (x + j) % W] == v and home[min(max(y + i, 0), H - 1), (x + j) % W] == home[y, x] for i in (-1, 0, 1) for j in (-1, 0, 1)) for y, x in q)
                for t in q: a[t] = v
                mark = (max(worse, 0), near(r, c) - was, far, len(q) - alike)
                for t, o in zip(q, old): a[t] = o
                if mark[0] == 0 and mark[1] < 0 and (best is None or mark < best[0]): best = (mark, q, v)
            if best:
                for t in best[1]: a[t] = best[2]
                done += 1
        if not todo: break
    return done, sum(len(no_cross.find((a == k) & on)) for k in np.unique(a[on]) if k)
