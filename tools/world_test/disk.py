"""How much room a world 300 km round takes on the disk: disk.py [EARTH_FOLDER] [World.pck]
   1. What the finished border squares of the test map really take (packed, and zipped for the download).
   2. What the plain ground of the whole world takes in several finenesses: heights with detail made by the same rule everywhere, whole numbers, each told as its
      difference from what its neighbours promise, then zstd. Tried on random pieces of land, counted up over all of it."""
import sys, os, struct, numpy as np, zstandard
from scipy.ndimage import map_coordinates
E = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/world-system/worlds/earth/real'
H = np.load(E + '/height.npy').astype('f4') / 8; L = np.load(E + '/land.npy') > 0                      # heights 1 : 8, as the plan has it
ROUND, CELL = 300000., 300000. / 2048; AREA = ROUND * ROUND / 2 / 1e6; LAND = L.mean() * AREA           # a flat map: every cell as big as the next
print(f'whole map {AREA:,.0f} km2, land {LAND:,.0f} km2 ({L.mean() * 100:.0f} %)')
rng = np.random.default_rng(3)

def rough(x, z, long, oct_, seed):
    """soft noise, the same for the same place"""
    o, a = np.zeros(x.shape, 'f4'), 1.
    for k in range(oct_):
        r = np.random.default_rng(seed + k).random((64, 64)).astype('f4'); o += a * (map_coordinates(r, [(z / long) % 64, (x / long) % 64], order=1, mode='grid-wrap') - .5); long /= 2; a *= .5
    return o

def piece(j, i, step, n):
    x, z = i * CELL + np.arange(n) * step, j * CELL + np.arange(n) * step; X, Z = np.meshgrid(x, z)
    h = map_coordinates(H, [Z / CELL, X / CELL], order=3, mode='grid-wrap'); a = H[max(j - 3, 0):j + 4, max(i - 3, 0):i + 4]
    return h + rough(X, Z, 300., int(np.log2(300 / step)), 7) * (1.5 + .35 * (a.max() - a.min()))

def small(h, unit):
    q = np.round(h / unit).astype('i4'); d = q.copy(); d[1:, 1:] = q[1:, 1:] - q[1:, :-1] - q[:-1, 1:] + q[:-1, :-1]; d[0, 1:] = np.diff(q[0]); d[1:, 0] = np.diff(q[:, 0])
    d = np.clip(d, -32768, 32767).astype('i2'); z = ((d << 1) ^ (d >> 15)).astype('u2'); return len(zstandard.ZstdCompressor(level=19).compress((z & 255).astype('u1').tobytes() + (z >> 8).astype('u1').tobytes()))

js, is_ = np.nonzero(L[20:-20, 20:-20]); pick = rng.choice(len(js), 24)
for step, unit in ((32, .25), (16, .25), (8, .1), (4, .1), (2, .05), (1, .05)):
    n = 256; b = np.mean([small(piece(js[k] + 20, is_[k] + 20, step, n), unit) for k in pick]); km2 = (n * step / 1000) ** 2
    print(f'heights every {step:2d} m, to {unit * 100:.0f} cm: {b / km2 / 1e3:8.1f} KB a km2, all land {b / km2 * LAND / 1e9:7.2f} GB (not packed {2 / step / step * 1e6 * LAND / 1e9:6.1f} GB)')
for name in ('biome', 'rock', 'soil'):
    p = f'{E}/{name}.npy'
    if os.path.exists(p): print(name, 'for the whole world, as the system makes it:', round(len(zstandard.ZstdCompressor(level=19).compress(np.load(p).tobytes())) / 1e3), 'KB')
if len(sys.argv) > 2:
    f = open(sys.argv[2], 'rb'); f.seek(4); fmt, = struct.unpack('<I', f.read(4)); f.seek(20); flags, base = struct.unpack('<IQ', f.read(12))
    if fmt >= 3: f.seek(struct.unpack('<Q', f.read(8))[0])
    else: f.read(64)
    n, = struct.unpack('<I', f.read(4)); by = {}
    for _ in range(n):
        l, = struct.unpack('<I', f.read(4)); name = f.read(l).rstrip(b'\0').decode().replace('res://', ''); _, s = struct.unpack('<QQ', f.read(16)); f.read(20); k = name.split('/')[-1]; by[k] = by.get(k, 0) + s if 'heights' in k or 'places' in k else by.get(k, 0) + s
    whole = os.path.getsize(sys.argv[2]); print(f'86 finished border squares: {whole / 86 / 1e6:.2f} MB each on the disk = {whole / 86 / 1e6 / .262144:.1f} MB a km2; all land of the world like that: {whole / 86 / .262144 * LAND / 1e12:.2f} TB')
    top = {}
    for k, s in by.items(): kk = k.split('.')[0]; top[kk] = top.get(kk, 0) + s
    for k, s in sorted(top.items(), key=lambda t: -t[1])[:9]: print(f'   {k}: {s / 86 / 1e6:.2f} MB a square')
