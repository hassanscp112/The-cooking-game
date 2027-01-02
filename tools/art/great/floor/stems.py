"""How far from the middle of its foot the trunk of every tree reaches, [up to 2.5 m, from there to 4.5 m]: STEMS in game/great/floor/trees.gd.
What hangs farther out is bough and may fade before the eyes (`brushes()` in light.gdshaderinc), a trunk never does.

    python3 stems.py        # a minute. Again when the trees' files change"""
import glob, json, os, re, struct
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)) + "/../../../../game/"
THIN = re.search(r"const THIN := \[(.*?)\]", open(HERE + "great/trees/grove.gd").read())[1]
TYPES = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}


def wood(path, name="wood_0"):
    """places and triangles of one shape in a .glb"""
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); raw = b[28 + n:]
    def part(i, wide):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        return np.frombuffer(raw, TYPES[a["componentType"]], a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)
    p = next(m for m in j["meshes"] if m["name"] == name)["primitives"][0]
    return part(p["attributes"]["POSITION"], 3).astype(float), part(p["indices"], 1).reshape(-1, 3)


def reach(v, i, low, high, thick=.16):
    """the farthest place of wood that is thicker than that: from each triangle straight through to the other side"""
    a, b, c = (v[i[:, k]] for k in range(3)); mid = (a + b + c) / 3; n = np.cross(b - a, c - a); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
    near = (mid[:, 1] > low - .5) & (mid[:, 1] < high + .5); e1, e2, a = (b - a)[near], (c - a)[near], a[near]; far = 0.
    for k in np.where((mid[:, 1] > low) & (mid[:, 1] < high))[0]:
        r = np.hypot(mid[k, 0], mid[k, 2])
        if r <= far:
            continue
        d = -n[k]; h = np.cross(d, e2); det = (e1 * h).sum(1); det = np.where(abs(det) < 1e-12, 1e-12, det); w = mid[k] - a; q = np.cross(w, e1)
        s, t, out = (w * h).sum(1) / det, q @ d / det, (e2 * q).sum(1) / det; hit = (s >= 0) & (t >= 0) & (s + t <= 1) & (out > 2e-3)
        if hit.any() and out[hit].min() > thick:
            far = r
    return far


o = []
for f in sorted(glob.glob(HERE + "assets/great/trees/*.glb")):
    name = os.path.basename(f)[:-4]
    if any(w in name for w in ("fallen", "limb", "stump")) or f'"{name}"' in THIN:
        continue
    v, i = wood(f); o.append("%s = [%.2f, %.2f]" % (name, reach(v, i, .6, 2.5) + .06, reach(v, i, 2.5, 4.5) + .06))
print("const STEMS := {" + ", ".join(o) + "}")
