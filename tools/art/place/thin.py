"""The same shape with fewer triangles, for when one sees it from further away. The game draws 360 lines: a metre is 230 dots high three steps away
and 12 dots high at the far trees, so most corners of a far thing are smaller than a dot.  pip install meshoptimizer==0.2.30a0"""
import ctypes as C

import meshoptimizer as mo
import numpy as np
from meshoptimizer.simplifier import lib

_go = lib.meshopt_simplifyWithAttributes                      # called by hand: the wrapper of this version forgets to say that the error is a float
_go.restype = C.c_size_t
_go.argtypes = [C.c_void_p, C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t, C.c_size_t, C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t, C.c_float, C.c_uint, C.c_void_p]
LIGHT, PHOTO = .10, .15                                       # a corner colour that is wrong by 1 counts like 10 cm, a photo tile that has slipped by its whole width like 15 cm


def thinner(v, u, c, t, off, hold=None, crumbs=False):
    """v, u, c: corners with their place on the photo and their colour, t: triangles, off: how many metres anything may be off.
    hold: corners that stay where they are. crumbs: pieces smaller than that may go altogether. Returns fewer triangles between the same corners"""
    t = np.asarray(t).reshape(-1, 3)
    if not len(t):
        return t
    if hold is None:                             # each thing by itself, measured from its own middle. All at once the numbers of a whole room swallow a millimetre: then nothing may go any more, and a board kept 400 triangles instead of 40
        of = pieces(v, t)
        order = np.argsort(of, kind='stable')
        cut = np.flatnonzero(np.diff(of[order])) + 1
        if len(cut):
            return np.concatenate([_one(v, u, c, t[i], off, None, crumbs) for i in np.split(order, cut)])
    return _one(v, u, c, t, off, hold, crumbs)


def _one(v, u, c, t, off, hold=None, crumbs=False):
    k, t = np.unique(t, return_inverse=True)
    t = np.ascontiguousarray(t.reshape(-1), np.uint32)
    v = np.asarray(v, float)[k]
    v = np.ascontiguousarray(v - v.mean(0), np.float32)
    a = np.ascontiguousarray(np.concatenate([np.asarray(c)[k], np.asarray(u)[k]], 1), np.float32)
    much = np.array([LIGHT] * (a.shape[1] - 2) + [PHOTO] * 2, np.float32)
    keep = np.zeros(len(v), np.uint8) if hold is None else np.ascontiguousarray(np.asarray(hold)[k], np.uint8)
    out = np.empty_like(t)
    at = lambda x: x.ctypes.data
    n = _go(at(out), at(t), len(t), at(v), len(v), 12, at(a), a.shape[1] * 4, at(much), len(much), at(keep), 3, off, mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_PRUNE if crumbs else 0), None)
    return k[out[:n]].reshape(-1, 3)


FAIR = .012                                                    # of its own length a thing may be off: a jug of 25 cm by 3 mm. So whatever is round keeps twelve sides, and what lies in a bowl still reaches its rim


THICK, MOST = .035, .0025                                      # and of its own thickness, but never more than 2.5 mm: a chair's leg is long, 1.2 % of that would leave it four sides


def pieces(v, t):
    """which thing each triangle belongs to. Things hang together where their corners lie in the same place"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, at = np.unique(np.round(np.asarray(v, float) * 2000).astype(np.int64), axis=0, return_inverse=True)
    q = at.reshape(-1)[np.asarray(t)]
    e = np.concatenate([q[:, :2], q[:, 1:]])
    n = q.max() + 1
    return connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][q[:, 0]]


def lengths(v, t, of=None):
    """how long the thing is that each triangle belongs to"""
    of = pieces(v, t) if of is None else of
    lo, hi = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9)
    for k in range(3):
        np.minimum.at(lo, of, v[t[:, k]]), np.maximum.at(hi, of, v[t[:, k]])
    return np.linalg.norm(hi - lo, axis=1)[of]


def thickness(v, t, of=None):
    """how thick the thing is that each triangle belongs to, from its volume and its skin: a leg of 4 cm has 4 cm however long it is. What is no closed body (a wall, a leaf): 9"""
    of = pieces(v, t) if of is None else of
    p = np.asarray(v, float)[t]
    lo = np.full((of.max() + 1, 3), 1e9)
    np.minimum.at(lo, of, p.min(1))
    p = p - lo[of][:, None]
    much = np.abs(np.bincount(of, np.einsum('ij,ij->i', p[:, 0], np.cross(p[:, 1], p[:, 2])) / 6))
    skin = np.bincount(of, np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2)
    d = 4 * much / np.maximum(skin, 1e-9)
    return np.where(d > .001, d, 9.)[of]


def fairly(v, u, c, t, off, fair=FAIR, least=.0007, most=9., thick=True):
    """like thinner, but no thing may be off by more than its share of its own length and of its own thickness, however much `off` allows. For everything somebody can come close to:
    with one number for all, a wall that may be 4 cm off turns the jug before it into a box. Light and photo may be as wrong as `off` lets them, on small things too.
    most: nothing may be off by more, whatever it is. thick=False: its thickness does not count. For what is beaten from sheet: a pot's wall is 3 mm, the pot is not"""
    t = np.asarray(t).reshape(-1, 3)
    if not len(t):
        return t
    of, k = pieces(v, t), fair / FAIR
    d = thickness(v, t, of) if thick else np.full(len(t), 9.)
    may = np.minimum(lengths(v, t, of) * fair, np.where(d < 9, np.minimum(d * THICK * k, MOST * k), 9.))
    may = np.clip(may, least, min(off, most))
    step = np.minimum(np.ceil(np.log(may / least) / np.log(1.35) - 1e-6), 99)
    out = []
    for k in np.unique(step):
        i = step == k
        o = float(min(may[i].max(), off))
        out.append(np.asarray(thinner(v, u * (o / off), c * (o / off), t[i], o)).reshape(-1, 3))
    return np.concatenate(out)


ROUND = .06                                                    # a pumpkin, a pot, a barrel on a weak phone: with more off it becomes a flat box


def weakly(v, u, c, t, off, fair):
    """for a weak phone, from close by. Nails, pegs and crumbs are not there at all, long and flat things may be off by `fair` of their size, what is as thick as it is long only by ROUND"""
    t = np.asarray(t).reshape(-1, 3)
    of = pieces(v, t)
    lo, hi, p = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9), np.asarray(v, float)[t]
    np.minimum.at(lo, of, p.min(1)), np.maximum.at(hi, of, p.max(1))
    e = np.sort(hi - lo, 1)
    round_ = ((e[:, 0] > .5 * e[:, 2]) & (e[:, 2] < 1.4) & (np.bincount(of) >= 24))[of]
    there = lengths(v, t, of) >= .15
    return np.concatenate([np.asarray(fairly(v, u, c, t[there & k], off, q)).reshape(-1, 3) for k, q in ((~round_, fair), (round_, min(ROUND, fair)))])


def used(t, *corners):
    """only the corners these triangles still need: (triangles, corner lists ...)"""
    k, back = np.unique(t, return_inverse=True)
    return back.reshape(-1, 3), *(None if x is None else x[k] for x in corners)
