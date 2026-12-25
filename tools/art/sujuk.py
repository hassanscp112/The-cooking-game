"""Sujuk, the spiced beef sausage for the pizza: a dried stick with both ends cut, coarse inside, in a wrinkled dark skin.
    python tools/art/sujuk.py SCANS_DIR game/pizza"""
from foodkit import *  # noqa

L3 = lambda q: q[..., None]
K, L, R = 16, .160, .0142
a = turn(K)
ts = np.array([0, .0001, .012, .05, .13, .25, .38, .5, .62, .75, .87, .95, .988, .9999, 1])
fs = np.array([0, .93, .985, 1.0, .985, 1.01, .99, 1.005, .985, 1.0, .985, 1.0, .985, .93, 0])
bend = lambda t: .0045 * np.sin(t * np.pi)                                       # hardly bent
rings = [([bend(t), 0, (t - .5) * L], [1, 0, 0], [0, 1, 0], R * f * (1 + wob(a, (2, .030, .4), (3, .016, 1 + t * 5), (5, .012, t * 9), (7, .008, t * 14)))) for t, f in zip(ts, fs)]
b = Body(rings, K)
b.cut_ends()
low = b.v[:, 1].min()
b.v[:, 1] -= low
spine = [np.array([bend(t), -low, R]) for t in np.linspace(0, 1, 16)]

# the skin: dried, wrinkled along, nearly black red with a pale bloom of spice
T, A = around()
c = quilt(read(folder('leather_wrinkled')), (.05, .05, .95, .95), 512, 256, 130, 5)
g = lum(c)
g = g / ndimage.gaussian_filter(g, 30, mode='wrap')
skin = mix(hexc('#3a120c'), hexc('#8a3320'), L3(step(.70, 1.30, g)))
fold = np.sin(9 * A + 2.2 * np.sin(T * 13) + 1.4 * np.sin(3 * A + T * 21))
skin = skin * L3(.84 + .16 * step(-1.0, -.2, fold))
skin = mix(skin, hexc('#a8593a'), L3(step(1.12, 1.42, g) * .45))
r = np.random.default_rng(8)
for _ in range(90):                                                               # grains of pepper under it
    y, x = int(r.uniform(4, 250)), int(r.uniform(0, 510))
    skin[y:y + 2, x:x + 2] = mix(skin[y:y + 2, x:x + 2], hexc('#1c0a07'), .7)

# inside: coarse beef and fat, every speck by itself and none like another, so they never line up
X, Y, s, w = raster()
v = even(lum(read(folder('leather_cracked'))), 10)
n = v.shape[0]
v = ndimage.map_coordinates(v, [(420 + Y * 230) % n, (300 + X * 230) % n], order=1, mode='grid-wrap') / v.std()
k = mix(hexc('#7c2014'), hexc('#b2452c'), L3(step(-1.6, 1.7, ndimage.gaussian_filter(v, 1.2))))
lean = np.zeros_like(s)
spots = []
for big, many in ((.095, 16), (.062, 46), (.038, 110)):
    done = 0
    while done < many:
        q, p = np.sqrt(r.uniform(0, .80)), r.uniform(0, 2 * np.pi)
        x0, y0, m = q * np.cos(p), q * np.sin(p), big * r.uniform(.75, 1.25)
        done += 1 / 6
        if any(np.hypot(x0 - x, y0 - y) < (m + o) * 1.45 for x, y, o in spots):
            continue
        done += 5 / 6
        spots.append((x0, y0, m))
        d = r.uniform(0, np.pi)
        u, z = (X - x0) * np.cos(d) + (Y - y0) * np.sin(d), -(X - x0) * np.sin(d) + (Y - y0) * np.cos(d)
        e = np.arctan2(z, u)
        edge = 1 + .22 * np.sin(2 * e + r.uniform(0, 6)) + .18 * np.sin(3 * e + r.uniform(0, 6)) + .10 * np.sin(5 * e + r.uniform(0, 6))
        e = np.hypot(u, z * r.uniform(1.0, 1.5)) / (m * edge)
        lean = np.maximum(lean, step(1.12, .86, e) * r.uniform(.72, 1))
k = mix(k, mix(hexc('#cf9070'), hexc('#ecc6a4'), L3(step(-1.5, 1.5, v))), L3(lean))
for _ in range(34):                                                               # chili and pepper
    q, p = np.sqrt(r.uniform(0, .85)), r.uniform(0, 2 * np.pi)
    e = np.hypot(X - q * np.cos(p), Y - q * np.sin(p)) / r.uniform(.010, .020)
    k = mix(k, hexc('#c8481a') if r.random() < .6 else hexc('#2a0e08'), L3(step(1.2, .8, e)))
k = mix(k, hexc('#4a160e'), L3(step(.925, .965, s)))
write('Sujuk', b, size(skin, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, spine))
glb.save(os.path.join(OUT, 'sujuk.glb'))
print('\n'.join(notes))
