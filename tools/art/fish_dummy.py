"""A plain fish body for testing the fishing until the real one from tools/art (seafood) is there.   python tools/art/fish_dummy.py SCANS game/fishing/art
Long side along z, back up, tail at +z, middle at zero, no head: the front end is a flat cut."""
import os
import sys

import numpy as np

sys.argv, OUT = [sys.argv[0], sys.argv[1], '/tmp/fish_dummy'], sys.argv[2]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fishing as F  # noqa
from sdfkit import Glb, Noise, hexc, picture, step  # noqa

F.AT.clear()
F.AT.update(skin=(0, 0, 256, 192), fin=(0, 192, 160, 256), cut=(160, 192, 224, 256))
F.sheet = sheet = np.zeros((256, 256, 3))
F.glb = Glb()
F.mat = F.glb.material('Fish')
A = np.arange(14) / 14 * 2 * np.pi


def fish(name, L, W, H):
    o = F.Loft()
    q = np.array([0, .06, .14, .24, .35, .46, .56, .65, .73, .80, .86, .91])
    w = np.interp(q, [0, .1, .3, .5, .7, .85, .91], [.80, .95, 1, .86, .56, .30, .24])
    h = np.interp(q, [0, .1, .25, .4, .6, .75, .85, .91], [.78, .90, 1, .97, .70, .44, .33, .34])
    P = [np.stack([np.sin(A) * W / 2 * a * (1 - .18 * np.cos(A)), np.cos(A) * H / 2 * b + .04 * H * (1 - k), 0 * A - L / 2 + k * L], 1) for k, a, b in zip(q, w, h)]
    o.skin(P + [np.tile(P[-1].mean(0) + [0, 0, .01], (14, 1))], 'skin', vs=np.append(q, .94))
    o.skin([P[0], P[0] * .55 + P[0].mean(0) * .45, np.tile(P[0].mean(0), (14, 1))], 'cut', vs=[0, .45, 1])

    def fin(pts, t=.0032):
        """a thin closed leaf: points in the fish's middle plane or beside it"""
        c = np.asarray(pts, float)
        n = np.cross(c[1] - c[0], c[-1] - c[0])
        n /= np.linalg.norm(n)
        m = c.mean(0)
        o.skin([np.tile(m + n * t, (len(c), 1)), c + n * t * .6, c - n * t * .6, np.tile(m - n * t, (len(c), 1))], 'fin', vs=[0, .92, .93, 0])
    e = L / 2
    fin([[0, .15 * H, .38 * L], [0, .52 * H, .47 * L], [0, .60 * H, e], [0, .30 * H, .485 * L], [0, .03 * H, .455 * L], [0, -.26 * H, .485 * L], [0, -.52 * H, e], [0, -.46 * H, .47 * L], [0, -.10 * H, .38 * L]])
    fin([[0, .40 * H, -.22 * L], [0, .74 * H, -.15 * L], [0, .66 * H, -.02 * L], [0, .58 * H, .14 * L], [0, .36 * H, .20 * L], [0, .40 * H, 0]])
    fin([[0, -.30 * H, .20 * L], [0, -.56 * H, .27 * L], [0, -.46 * H, .33 * L], [0, -.22 * H, .31 * L]])
    for s in (-1, 1):
        fin([[s * .36 * W, -.26 * H, -.38 * L], [s * .82 * W, -.44 * H, -.27 * L], [s * .74 * W, -.52 * H, -.22 * L], [s * .40 * W, -.38 * H, -.30 * L]])
        fin([[s * .18 * W, -.44 * H, -.06 * L], [s * .52 * W, -.66 * H, .03 * L], [s * .40 * W, -.68 * H, .07 * L], [s * .16 * W, -.45 * H, .02 * L]])
    o.write(name)


F.glb.j['nodes'].clear()
fish('Fish_Big', .42, .080, .160)
fish('Fish_Middle', .28, .048, .088)
fish('Fish_Small', .14, .022, .038)
u, v = F.grid('skin')
back = np.cos(u * 2 * np.pi) * .5 + .5
c = F.lerp(hexc('#cdb27a'), hexc('#4a3d20'), step(.35, .9, back)[..., None])
c = F.lerp(hexc('#d8c8a0'), c, step(.02, .30, back)[..., None])
row = v * 34
x = (u * 26 + .5 * (np.floor(row) % 2)) % 1 - .5
y = row % 1
d = np.hypot(x * 1.05, y - .10)
c = c * (.66 + .50 * step(.95, .35, d) * (.75 + .5 * step(.75, .0, y)))[..., None]
c = np.where((np.abs(d - .62) < .10)[..., None], c * .55, c)
g = F.lum(F.pick(F.small(F.grade(F.read(F.folder('leather_wrinkled')), 0, 1.), 256), u, v))
F.put('skin', c * (.55 + .5 * g / g.mean())[..., None])
u, v = F.grid('fin')
F.put('fin', F.lerp(hexc('#6e3f22'), hexc('#9a5a2c'), (.5 + .5 * np.sin(u * 150))[..., None]) * (.7 + .4 * v)[..., None])
u, v = F.grid('cut')
F.put('cut', F.lerp(hexc('#b98a72'), hexc('#e6cdb2'), step(.85, .97, v)[..., None]) * (.85 + .15 * np.sin(v * 40))[..., None])
os.makedirs(OUT, exist_ok=True)
F.glb.save(os.path.join(OUT, 'dummy.glb'))
picture(os.path.join(OUT, 'dummy.png'), sheet)
