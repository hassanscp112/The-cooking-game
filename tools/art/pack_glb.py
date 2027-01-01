"""Puts the corners of a finished .glb on whole 2048ths of a metre, like sdfkit.Glb(2048) does when it writes one. One can't see it, and the finished game gets smaller.
    python3 pack_glb.py FILE.glb ...      in place"""
import json
import struct
import sys

import numpy as np

FINE = dict(POSITION=2048, NORMAL=128, TEXCOORD_0=2048)

for path in sys.argv[1:]:
    f = bytearray(open(path, 'rb').read())
    n = struct.unpack('<I', f[12:16])[0]
    j = json.loads(bytes(f[20:20 + n]))
    done = set()
    for m in j['meshes']:
        for p in m['primitives']:
            for k, i in p['attributes'].items():
                a = j['accessors'][i]
                if k not in FINE or i in done or a['componentType'] != 5126:
                    continue
                done.add(i)
                v = j['bufferViews'][a['bufferView']]
                assert 'byteStride' not in v
                x = np.frombuffer(f, np.float32, a['count'] * (2 if a['type'] == 'VEC2' else 3), 28 + n + v.get('byteOffset', 0) + a.get('byteOffset', 0))
                x[:] = np.round(x * FINE[k]) / FINE[k] + 0.0
                if 'min' in a:
                    a['min'], a['max'] = x.reshape(-1, 3).min(0).tolist(), x.reshape(-1, 3).max(0).tolist()
    head = json.dumps(j, separators=(',', ':')).encode()
    head += b' ' * (-len(head) % 4)
    rest = bytes(f[20 + n:])
    out = b'glTF' + struct.pack('<III', 2, 20 + len(head) + len(rest), len(head)) + b'JSON' + head + rest
    open(path, 'wb').write(out)
    print(path, len(done), 'lists of corners')
