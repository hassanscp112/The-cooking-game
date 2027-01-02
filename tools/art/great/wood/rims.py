"""Where the foot of every standing tree is widest: in 16 directions [how far out, how high]. Below it the wood draws in again, so where the ground falls away
under it one sees its underside hang in the air. land.py saves it (part 23), and the maker sinks a tree until all of it is in the ground."""
import importlib.util, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); AT = HERE + "/../../../../game/assets/great/trees/"; sys.path.insert(0, HERE + "/../floor")
WAYS = 16


def wood(path):
    import json, struct
    T = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}; b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); raw = b[28 + n:]
    p = next(m for m in j["meshes"] if m["name"] == "wood_0")["primitives"][0]; a = j["accessors"][p["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
    return np.frombuffer(raw, T[a["componentType"]], a["count"] * 3, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3).astype(float)


def rim(name):
    """[16, 2]: out, high. In the tree's own metres; direction 0 is +x, 4 is +z"""
    v = wood(AT + name + ".glb"); v = v[(v[:, 1] < .05) & (v[:, 1] > -.9)]; way = np.round(np.arctan2(v[:, 2], v[:, 0]) / (2 * np.pi) * WAYS).astype(int) % WAYS; o = np.zeros((WAYS, 2))
    for k in range(WAYS):
        q = v[way == k]
        if len(q):
            i = (np.hypot(q[:, 0], q[:, 2]) + q[:, 1] * .15).argmax(); o[k] = np.hypot(q[i, 0], q[i, 2]), q[i, 1]
    return o


if __name__ == "__main__":
    from kinds import NAMES
    for n in NAMES:
        r = rim(n); print("%-18s out %.2f to %.2f, high %.2f to %.2f" % (n, r[:, 0].min(), r[:, 0].max(), r[:, 1].min(), r[:, 1].max()))
