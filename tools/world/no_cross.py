"""Nothing on our maps may look like a plus or a cross. Two tools for any map, also with arms two and three cells wide (flow.no_plus knows arms of one cell only).
    from no_cross import find, cure
    find(mask)                       [(row, column)] of every place where arms meet: a block of 1, 2 or 3 cells on a side, all four sides of it on, all four corners off
    cure(codes, land, worth=None)    a map of codes (rock, kind, biome, soil, volcano) or a mask: at every such place one corner gets the same code, so a round or lopsided patch is left. Changes codes, gives how many.
                                     land: where codes may be written. worth: the corner with the greatest worth is taken, else the one most like its surroundings. skip: codes that don't count (0)"""
import numpy as np


def _meet(m, w):
    """top left cell of every block of w x w where four arms meet"""
    h, W = m.shape; p = np.zeros((h + w + 2, W + w + 2), bool); p[1:h + 1, 1:W + 1] = m; p[1:h + 1, 0] = m[:, -1]; p[1:h + 1, W + 1:] = m[:, :w + 1]; at = lambda r, c: p[1 + r:h + 1 + r if h + 1 + r <= len(p) else None, 1 + c:W + 1 + c]
    ok = np.zeros((h, W), bool); n = h - w; a = np.ones((n, W), bool); cut = lambda r, c: p[1 + r:1 + r + n, 1 + c:1 + c + W]
    for i in range(w):
        for j in range(w): a &= cut(i, j)
        a &= cut(-1, i) & cut(w, i) & cut(i, -1) & cut(i, w)
    a &= ~(cut(-1, -1) | cut(-1, w) | cut(w, -1) | cut(w, w)); ok[:n] = a; return ok


def find(m, wide=(1, 2, 3)): return [(int(r), int(c), w) for w in wide for r, c in zip(*np.nonzero(_meet(np.asarray(m, bool), w)))]


def cure(codes, land, worth=None, skip=(0,), wide=(1, 2, 3), rounds=6):
    h, W = codes.shape; done = 0
    for k in np.unique(codes):
        if k in skip: continue
        for _ in range(rounds):
            f = find(codes == k, wide)
            if not f: break
            for r, c, w in f:
                q = [(r + a, (c + b) % W) for a in (-1, w) for b in (-1, w) if 0 <= r + a < h and land[r + a, (c + b) % W]]
                if not q: continue
                like = (lambda t: worth[t]) if worth is not None else (lambda t: sum(int(codes[min(max(t[0] + a, 0), h - 1), (t[1] + b) % W] == k) for a in (-1, 0, 1) for b in (-1, 0, 1)))
                t = max(q, key=like); codes[t] = k; done += 1
    return done
