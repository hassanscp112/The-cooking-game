"""Takes a Godot pack (format 2 or 3, not encrypted) apart: unpack.py PACK OUT [only these beginnings...]"""
import struct, sys, os
p, out, only = sys.argv[1], sys.argv[2], sys.argv[3:]
f = open(p, 'rb'); d = f.read(4); assert d == b'GDPC', d
fmt, a, b, c = struct.unpack('<4I', f.read(16)); flags, base = struct.unpack('<IQ', f.read(12))
print('format', fmt, (a, b, c), 'flags', flags, 'base', base)
if fmt >= 3: f.seek(struct.unpack('<Q', f.read(8))[0])
else: f.read(64)
n, = struct.unpack('<I', f.read(4)); rows = []
for _ in range(n):
    l, = struct.unpack('<I', f.read(4)); name = f.read(l).rstrip(b'\0').decode(); at, size = struct.unpack('<QQ', f.read(16)); f.read(16); fl, = struct.unpack('<I', f.read(4)); rows.append((name, at, size, fl))
print(n, 'files'); by = {}
for name, at, size, fl in rows:
    name = name.replace('res://', '')
    k = name.rsplit('.', 1)[-1]; by.setdefault(k, [0, 0]); by[k][0] += 1; by[k][1] += size
    if out == '-' or only and not name.startswith(tuple(only)): continue
    q = os.path.join(out, name); os.makedirs(os.path.dirname(q) or '.', exist_ok=True); f.seek(base + at if flags & 2 else at); open(q, 'wb').write(f.read(size))
for k, v in sorted(by.items(), key=lambda t: -t[1][1])[:14]: print(k, v[0], round(v[1] / 1e6, 1), 'MB')
