"""The sixteen pieces of a land's ground as one file, a number a metre.    python3 ground.py GROUND_FOLDER LAND.npz      (world-system/ground/land-world8-246_1209)"""
import json, os, sys
import numpy as np
folder = sys.argv[1]; box = json.load(open(folder + "/land.json"))["box"]; n = int(box[2] - box[0]); T = {}
for d in sorted(os.listdir(folder)):
    if os.path.isdir(f"{folder}/{d}"):
        j = json.load(open(f"{folder}/{d}/ground.json")); z = np.load(f"{folder}/{d}/ground.npz"); m = int(j["margin"]); b = j["box"]
        x0, z0, w, h = int(b[0] - box[0]), int(b[1] - box[1]), int(b[2] - b[0]), int(b[3] - b[1])
        for k in ("z", "water", "flow", "damp"):
            T.setdefault(k, np.zeros((n, n), "f4"))[z0:z0 + h, x0:x0 + w] = z[k][m:m + h, m:m + w]
np.savez(sys.argv[2], box=np.array(box, "f8"), **T)
