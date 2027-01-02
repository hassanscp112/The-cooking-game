#!/usr/bin/env python3
"""The raw tables of pack.py as pictures without loss, a third as big; Godot reads them by itself and fast.   squeeze.py DATA_DIR OUT_DIR"""
import json, os, shutil, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
D, O = sys.argv[1:3]; os.makedirs(O, exist_ok=True); w = json.load(open(f'{D}/land.json'))['world']
S = dict(near=(6657, 6657, 2), wet=(3328, 3328, 2), steep=(3328, 3328, 2), roof=(1664, 1664, 4), far=(2401, 2401, 4), world=(w['rows'], w['cols'], 4), **{f'trees{i}': (1664 >> i, 1664 >> i, 4) for i in range(4)})
def one(k):
    a = np.fromfile(f'{D}/{k}.bin', 'u1').reshape(S[k]); Image.fromarray(a, 'LA' if S[k][2] == 2 else 'RGBA').save(f'{O}/{k}.dat', 'PNG', compress_level=6); b = np.asarray(Image.open(f'{O}/{k}.dat')); assert (a == b).all(); return k, round(os.path.getsize(f'{O}/{k}.dat') / 1e6, 1)
with ThreadPoolExecutor(4) as p: print(dict(p.map(one, S)))
for f in ('tree0.bin', 'tree1.bin', 'tree2.bin', 'sheet.png', 'land.json'): shutil.copy(f'{D}/{f}', f'{O}/{f.replace(".png", ".dat")}')
