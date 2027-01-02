"""The maker (maker/*.cpp) asked from python, for checks. Load(land file) ; .make(x, z, what) gives its parts as tables."""
import ctypes, os, struct, subprocess, sys, time
import numpy as np, zstandard
LIB = os.environ.get("MAKER", os.path.join(os.path.dirname(os.path.abspath(__file__)), "build/plain.so"))
PARTS = "INFO LAYERS MORE HIGH MOSS MOSS_AT CROWDS SUBS ROWS TREES TREE_ROWS O_HIGH O_LAYERS O_SPOT O_RUN O_INFO STEMS W_HIGH W_ROOF".split()
KINDS = [("fern", 4), ("sapling", 7), ("sedge", 3), ("sorrel", 4), ("grass", 4), ("toad", 3), ("twig", 3), ("leaf", 4), ("pebble", 4), ("stone", 7), ("roots", 12), ("log", 2), ("ivy", 3), ("shelf", 2), ("meadow", 3), ("turf", 2), ("hair", 2), ("reed", 2), ("flower", 4)]
NAMES = [f"{k}_{i}" for k, n in KINDS for i in range(n)]
TYPES = dict(INFO="f4", LAYERS="u1", MORE="u1", HIGH="f2", MOSS="i4", MOSS_AT="i4", CROWDS="i4", SUBS="i4", ROWS="f4", TREES="i4", TREE_ROWS="f4", O_HIGH="f4", O_LAYERS="u1", O_SPOT="u1", O_RUN="u1", O_INFO="f4", STEMS="f4", W_HIGH="f4", W_ROOF="u1")


def untold(b, m):
    a = np.frombuffer(b, "u1"); u = a[:len(a) // 2].astype("u2") | a[len(a) // 2:].astype("u2") << 8
    p = ((u >> 1) ^ (-(u & 1).astype("i2")).astype("u2")).astype("u2").reshape(m, m)
    return np.cumsum(np.cumsum(p, 0, dtype="u2"), 1, dtype="u2")


def opened(path):
    """{which: bytes}, the ground put together again"""
    b = open(path, "rb").read(); n = struct.unpack("<i", b[:4])[0]; d = zstandard.ZstdDecompressor(); T = {}; G = []
    for k in range(n):
        w, sq, raw, long, at = struct.unpack("<5i", b[4 + k * 20:24 + k * 20]); p = d.decompress(b[at:at + long], raw) if raw else b""
        if w == 1: G.append(untold(p, 512))
        else: T[w] = p
    m = int(round(len(G) ** .5)); T[1] = np.block([[G[i * m + j] for j in range(m)] for i in range(m)]).tobytes()
    T[2] = untold(T[2], int((len(T[2]) // 2) ** .5)).tobytes()
    return T


class Load:
    def __init__(self, path, lib=LIB):
        self.l = l = ctypes.CDLL(lib); l.wood_land.restype = ctypes.c_void_p; l.wood_make.restype = ctypes.c_void_p
        l.wood_take.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_size_t]; l.wood_make.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_void_p]; l.wood_done.argtypes = [ctypes.c_void_p]
        self.land = l.wood_land(); self.T = opened(path)
        for k in sorted(self.T, key=lambda k: (k != 14, k)): l.wood_take(self.land, k, self.T[k], len(self.T[k]))
        t = time.time(); l.wood_take(self.land, 99, b"", 0); self.finish = time.time() - t

    def raw(self, x, z, what=3):
        n = ctypes.c_size_t(); p = self.l.wood_make(self.land, x, z, what, ctypes.byref(n)); b = ctypes.string_at(p, n.value); self.l.wood_done(p); return b

    def make(self, x, z, what=3):
        b = self.raw(x, z, what); n = struct.unpack("<i", b[:4])[0]; o = {}
        for k in range(n):
            name, at, long = struct.unpack("<3i", b[4 + k * 12:16 + k * 12]); nm = PARTS[name - 1]; o[nm] = np.frombuffer(b[at:at + long], TYPES.get(nm, "f4"))
        for k in ("LAYERS", "MORE"):
            if k in o: o[k] = o[k].reshape(258, 258, 4)
        if "HIGH" in o: o["HIGH"] = o["HIGH"].reshape(258, 258, 2)
        for k, n in (("CROWDS", 12), ("SUBS", 8), ("ROWS", 20), ("TREES", 5), ("TREE_ROWS", 20), ("STEMS", 3)):
            if k in o: o[k] = o[k].reshape(-1, n)
        return o
