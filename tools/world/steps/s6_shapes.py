"""Helper of s6_rivers: no island, headland, bay, lake or salt flat of ours may look like a cross (firm rule of the game). Looks for four separate arms about a quarter turn apart (crosses.py, from the soil thread;
it finds ten harmless shapes for every bad one, which does no harm here) and for small ones with arms of two or three cells (no_cross.py), and fills the gap between two arms: with low new land, with water or with
salt, whatever the shape is made of. What was a cross becomes a fan. Adding never cuts a river, a bay or a lake in two. All on the cells of 5 km, arms from 2 to 26 cells."""
import numpy as np
from concurrent.futures import ThreadPoolExecutor
import crosses, no_cross

ARMS = (4, 6, 9, 13, 18, 26)
LEAST = .5                                                 # from this score on a shape is mended (1 is a perfect cross)
NEAR = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]


def places(masks, least=LEAST, k=4):
    """{name: [(row, column, arm)]} for some maps of yes and no. Looks at the map itself and at the same one in cells `k` times as wide, as the whole world is shown."""
    def look(m):
        h, w = m.shape; out = [(r, c, s) for _, r, c, s in crosses.find(m, ARMS, False, least, bridge=False)]
        big = m.reshape(h // k, k, w // k, k).mean((1, 3)) >= .5; return out + [((r + .5) * k - .5, (c + .5) * k - .5, s * k) for r, c, s in wide(big, least)]
    with ThreadPoolExecutor(2) as pool: return dict(zip(masks, pool.map(look, masks.values())))


def wide(m, least=LEAST):
    """The same for a map in wide cells: [(row, column, arm)]"""
    return [(r, c, s) for _, r, c, s in crosses.find(m, (2.3, 3, 4.2, 6, 8.5), False, least, bridge=False)]


def coast_line(much):
    """The sea in wide cells (yes or no) out of its share in them, without crosses of land or of water, big or small"""
    import s6_flow as flow
    seas = much >= .5
    for i in range(2):
        land = ~seas; mend(land, wide(land), much + .05, lambda y, x: land.__setitem__((y, x), True)); flow.no_plus(land, -much, lambda c, mid: None); blocks(land, much + .05, lambda y, x: land.__setitem__((y, x), True))
        seas = ~land; mend(seas, wide(seas), 1.05 - much, lambda y, x: seas.__setitem__((y, x), True)); flow.no_plus(seas, much, lambda c, mid: None); blocks(seas, 1.05 - much, lambda y, x: seas.__setitem__((y, x), True))
    land = ~seas; flow.no_plus(land, -much, lambda c, mid: None); return ~land


def blocks(mask, cost, fill):
    """Small shapes: four short arms on a block of one, two or three cells. The cheapest corner is filled, and the one across from it, which leaves a slanting patch."""
    h, w = mask.shape; n = 0
    for again in range(4):
        f = no_cross.find(mask)
        if not f: break
        for r, c, k in f:
            long = lambda a, b, da, db: next((t for t in range(1, k + 1) if not (0 <= a + t * da < h and mask[a + t * da, (b + t * db) % w])), k + 1) - 1; best = []
            for a in (-1, 1):
                for b in (-1, 1):
                    r1, c1 = (r if a < 0 else r + k - 1), (c if b < 0 else c + k - 1); t = max(1, min(long(r1, c1, a, 0), long(r1, c1, 0, b))); q = [(r1 + a * i, (c1 + b * j) % w) for i in range(1, t + 1) for j in range(1, t + 1) if 0 < r1 + a * i < h - 1]; q = [x for x in q if not mask[x]]
                    if q: v = sum(float(cost[x]) for x in q) / len(q) ** .5; best.append((v, a, b, q)) if max(cost[x] for x in q) < 1e8 else None
            if not best: continue
            v, a, b, q = min(best); q = q + [x for o in best if (o[1], o[2]) == (-a, -b) for x in o[3]]; fill(np.array([x[0] for x in q]), np.array([x[1] for x in q])); n += 1
    return n


def gaps(m, r, c, s):
    """The sectors between the arms of a shape with its middle at r, c: [(first direction, how many of 72)]. Looks along several rings and takes the one that shows most arms."""
    return max((ring_gaps(m, r, c, s, far) for far in ((.8, .92, .68, 1.05) if s > 3 else (.95,))), key=lambda g: (min(len(g), 4), -len(g)))


def ring_gaps(m, r, c, s, far):
    h, w = m.shape; t = np.arange(72) * 2 * np.pi / 72; at = lambda far: m[np.clip(np.rint(r - far * s * np.sin(t)).astype(int), 0, h - 1), np.rint(c + far * s * np.cos(t)).astype(int) % w]
    on = at(far); up = np.nonzero(~on & np.roll(on, 1))[0]; out = []
    for a in up:
        n = 0
        while n < 72 and not on[(a + n) % 72]: n += 1
        out.append((a, n))
    return out


def sector(shape, r, c, s, gap, far):
    h, w = shape; k = int(np.ceil(far * s * 1.15)) + 1; y, x = np.mgrid[int(round(r)) - k:int(round(r)) + k + 1, int(round(c)) - k:int(round(c)) + k + 1]; d = np.hypot(y - r, x - c); t = (np.degrees(np.arctan2(r - y, x - c)) / 5) % 72
    turn = (t - gap[0] + 1) % 72; luck = (r * .37 + c * .73) % 6.28; edge = far * s * (1 + .13 * np.sin(t / 72 * 6.283 * 5 + luck) + .08 * np.sin(t / 72 * 6.283 * 11 + 2 * luck)) + .3      # an uneven edge
    on = (turn <= gap[1] + 1) & (d <= edge) & (y > 0) & (y < h - 1); return y[on], x[on] % w


def mend(mask, spots, cost, fill, tell=None):
    """Goes through all spots. cost: what it costs to fill a cell (m), fill(rows, columns, middle) does it. Looks again after every change, up to three times."""
    h, w = mask.shape; n = 0
    for r, c, s in spots:
        for again in range(3):
            g = [x for x in gaps(mask, r, c, s) if (4 if s > 3 else 2) <= x[1] <= 40]         # narrower ones part nothing that reads as two arms
            if not g: break
            k = int(3 * s) + 4; r0 = max(int(r) - k, 0); near = mask[r0:int(r) + k + 1][:, np.arange(int(c) - k, int(c) + k + 1) % w]
            if again and not any(np.hypot(y + r0 - r, x + int(c) - k - c) < 1.5 * s for _, y, x, _ in crosses.find(near, [a for a in ((2.3, 3) if s < 3.5 else ()) + ARMS if .6 * s <= a <= 1.5 * s] or [4], False, LEAST, bridge=False)): break
            best = None
            for x in g:
                y_, x_ = sector(mask.shape, r, c, s, x, .85 if s > 3 else 1.2); off = ~mask[y_, x_]
                if off.sum() >= (2 if s > 5 else 1):
                    v = cost[y_[off], x_[off]]; v = float(v.mean()) * np.sqrt(len(v)) if v.max() < 1e8 else 1e9
                    if best is None or v < best[0]: best = (v, y_[off], x_[off])
            if best is None or best[0] >= 1e9: break
            i = np.hypot(best[1] - r, (best[2] - c + w / 2) % w - w / 2); o = np.argsort(i, kind='stable'); fill(best[1][o], best[2][o]); n += 1
    return n + blocks(mask, cost, fill)


def ways_out(y, x, is_end, w):
    """For new cells: which neighbour each one drains to, so that all reach a cell of is_end, and how many steps that takes (0: never)."""
    new = {(int(a), int(b)): 0 for a, b in zip(y, x)}; to = {}; row = []
    for a, b in new:
        for i, j in NEAR:
            q = (a + i, (b + j) % w)
            if q not in new and is_end(q): to[a, b] = q; new[a, b] = 1; row.append((a, b)); break
    for a, b in row:
        for i, j in NEAR:
            q = (a + i, (b + j) % w)
            if q in new and new[q] == 0: new[q] = new[a, b] + 1; to[q] = (a, b); row.append(q)
    return new, to
