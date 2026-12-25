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
    v = np.ascontiguousarray(v, np.float32)
    a = np.ascontiguousarray(np.concatenate([c, u], 1), np.float32)
    t = np.ascontiguousarray(t, np.uint32).reshape(-1)
    much = np.array([LIGHT] * c.shape[1] + [PHOTO] * 2, np.float32)
    keep = np.zeros(len(v), np.uint8) if hold is None else np.ascontiguousarray(hold, np.uint8)
    out = np.empty_like(t)
    at = lambda x: x.ctypes.data
    n = _go(at(out), at(t), len(t), at(v), len(v), 12, at(a), a.shape[1] * 4, at(much), len(much), at(keep), 3, off, mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_PRUNE if crumbs else 0), None)
    return out[:n].reshape(-1, 3)


def used(t, *corners):
    """only the corners these triangles still need: (triangles, corner lists ...)"""
    k, back = np.unique(t, return_inverse=True)
    return back.reshape(-1, 3), *(None if x is None else x[k] for x in corners)
