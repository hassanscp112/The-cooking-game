"""A boiled egg without its shell: game/noodles/boiled_egg.glb, its sheet, and its line for `shapes` in game/noodles/part.gd.
What is inside a cut one is painted by game/noodles/boiled_egg.gdshader; the disc on the sheet is only for one that is chopped fine.
    python tools/art/noodle_egg.py SCANS_DIR game/noodles"""
from foodkit import *  # noqa
import foodkit

L3 = lambda q: q[..., None]
K, L, R = 14, .0545, .0200
ts = np.array([0, .010, .045, .11, .20, .32, .45, .58, .70, .80, .885, .95, .988, 1])
fs = np.sqrt(np.clip(1 - (2 * ts - 1) ** 2, 0, 1)) * (1 + .11 * (1 - 2 * ts))      # one end blunter than the other
fs /= fs.max()
a = turn(K)
b = Body([([0, 0, (t - .5) * L], [1, 0, 0], [0, 1, 0], R * f * (1 + wob(a, (2, .006, 1 + t), (3, .006, t * 4)))) for t, f in zip(ts, fs)], K)
spine = [np.array([0, 0, max(R * np.interp(t, ts, fs), .002)]) for t in np.linspace(0, 1, 16)]
T, A = around()
g = lum(read(folder('mortar_plaster-broken'), None, 512))
g = ndimage.gaussian_filter(g - ndimage.gaussian_filter(g, 30), 2.0)
g = g / g.std()
soft = ndimage.map_coordinates(g, [T * 300 % 511, 100 + 150 * np.sin(A)], order=1, mode='nearest')
skin = mix(hexc('#d9cfb9'), hexc('#efe7d4'), L3(step(-1.8, 1.4, soft)))
skin = mix(skin, hexc('#cbbd9f'), L3(step(.10, .0, T) * .5 + step(.93, 1.0, T) * .4))
X, Y, s, w = raster()
k = mix(hexc('#e9e0cb'), hexc('#f3ecda'), L3(step(.55, .95, s)))
k = mix(k, hexc('#d98a1e'), L3(step(.70, .66, s + .02 * np.sin(3 * w))))
k = mix(k, hexc('#c8620c'), L3(step(.45, .20, s)))
write('Boiled_Egg', b, size(skin, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, spine))
glb.save(os.path.join(OUT, 'boiled_egg.glb'))
print('\n'.join(foodkit.notes))
