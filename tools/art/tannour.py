"""The tannour: a clay jar as high as your waist with a fire at its bottom, and what one works with there: the cushion and the hook.
   python3 tools/art/tannour.py SCANS_DIR game/tannour
tannour.glb, clay.png, tools.png. Modelled in centimetres, saved in metres, Y up.
The jar's zero is the ground in its middle, +Z looks to the cook. IN says how wide it is inside, the game knows the same numbers.
The cushion's zero is the middle of its handle, its round face looks to -Y. The hook's zero is the middle of its wooden grip, its end is at -Z.
Vertex colours of the jar: r inside, g shade in the corners.
Nothing here may look like a cross: the cushion is quilted in one spiral, the thumb marks are an odd number, the two pegs look the same way."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan
from sdfkit import Glb, Noise, bake, cone, mesh, normals_of, occlusion, picture, smax, smin, step, unwrap
from solids import V, Part, ends, rods, unit

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
folder = lambda n: os.path.join(SCANS, n)
N1, N2 = Noise(23), Noise(67)
mix = lambda a, b, t: np.asarray(a, float) * (1 - np.asarray(t)[..., None]) + np.asarray(b, float) * np.asarray(t)[..., None]
FLOOR, TOP = 8., 82.                                  # the ash inside, and the rim
IN = (17., 27.5)                                      # how wide it is inside at the floor and at the rim
SIDE = [(0, 33), (6, 35), (16, 36.5), (34, 38), (52, 37), (66, 34.2), (74, 32.6), (78, 33.2), (82, 33.4)]
PEGS = [(-58., 66.), (58., 66.)]                      # degrees from +Z to +X, and how high
MARKS = 29


def peg(k):
    a = math.radians(PEGS[k][0])
    d = V(math.sin(a), 0, math.cos(a))
    return d * 32 + V(0, PEGS[k][1] - 1, 0), d * 44.0 + V(0, PEGS[k][1] + 2.4, 0)


def pegs(p):
    return np.minimum(*[cone(p, *peg(k), 1.25, .95) for k in (0, 1)])


def room(p):
    """below 0 inside the jar"""
    y = p[..., 1]
    r = IN[0] + (IN[1] - IN[0]) * (y - FLOOR) / (TOP - FLOOR)
    d = (np.hypot(p[..., 0], p[..., 2]) - r) * .99
    return smax(d, FLOOR - y, 3.)


def vent(p):
    """the hole at its foot, where the fire draws its breath"""
    q = np.abs(p[..., 0] / 6.2) ** 2.4 + np.abs(np.maximum(p[..., 1] - 8.5, 0) / 9.5) ** 2.2
    return np.maximum(np.maximum((q ** (1 / 2.3) - 1) * 6., 8.5 - p[..., 1]), 8 - p[..., 2])


def body(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(x, z)
    r = np.hypot(x, z)
    side = np.interp(y, [s[0] for s in SIDE], [s[1] for s in SIDE])
    coil = .34 * np.sin(y * 2 * math.pi / 8.6 + .5 * np.sin(a * 2 + 1)) * step(4, 12, y) * step(72, 64, y)       # built up from rolls of clay
    lump = 1.3 * (N1.fbm(p, .07, 3) - .5) * 2 + .45 * (N2(p, .32) - .5)
    d = r - side - coil - lump * step(0, 8, y)
    d = np.maximum(d, np.maximum(-3 - y, y - TOP)) * .93
    b = ((a / (2 * math.pi) * MARKS) % 1 - .5) * 2 * math.pi * 33.5 / MARKS
    thumb = np.sqrt((b / 2.0) ** 2 + ((y - 70.5 - .4 * np.sin(a * 5)) / 1.7) ** 2 + ((r - 35.2) / 1.9) ** 2)
    d = smax(d, -(thumb - 1) * 1.6, .7)
    ring = np.hypot(np.hypot(r - 30.4, 0), (y - 80.6)) - 3.1                                                   # a thick round lip
    d = smin(d, ring, 1.6)
    arch = np.maximum(np.maximum(np.abs(vent(p)) - 2.6, 30 - z), z - 38.5 - .3 * lump)                       # a clay brow over the hole
    return smin(d, arch, 2.)


def jar_(p):
    d = body(p)
    d = smax(d, -(room(p) - .25 * (N2(p, .2) - .5)), 2.4)
    return smax(d, -vent(p), 1.)


def jar(glb, m):
    f = lambda p: np.minimum(jar_(p), pegs(p))
    v, t = mesh(f, (-46, -4, -46), (46, 86, 46), 1.4, 3000)
    n = normals_of(f, v, .3)
    k, t, uv = unwrap(v, t, 2, 512)
    v, n = v[k], n[k]
    inside = lambda p: step(2.2, .8, room(p)) * step(83.5, 80., p[..., 1])
    ao = occlusion(f, v, n, 8.)
    wall = Scan(folder('mortar_wall-smeared'), .95, 1.02, (1.10, .88, .66), 512)
    rough = Scan(folder('mortar_plaster-broken'), .9, 1.0, (1.12, .86, .62), 512)
    pale = Scan(folder('mortar_plaster-broken'), .55, 1.25, (1.06, .96, .82), 512)
    ash = Scan(folder('ash_fire-pit'), .35, .9, (1., .96, .9), 512, (.28, .40, .72, .84))
    wood = Scan(folder('bark_dead-trunk'), .8, .9, (1., .85, .7), 512)

    def paint(at):
        p, q = at['p'], at['n']
        y = p[..., 1]
        i = inside(p)
        c = mix(wall.on(p, q, 80.), rough.on(p, q, 90.), step(.42, .62, N1.fbm(p, .05, 3)))
        c = c * (.86 + .28 * N2.fbm(p, .11, 3))[..., None]
        seam = np.sin(y * 2 * math.pi / 8.6 + .5 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 2 + 1)) * step(6, 14, y) * step(70, 62, y)
        c = c * (1 - .16 * step(-.75, -1., seam))[..., None]                                                     # shade between the rolls
        c = mix(c, c * [.46, .42, .38], step(16, -1, y) * (.55 + .8 * N1(p, .10)).clip(0, 1) * .85)            # splashed from below
        lick = step(20, 0, np.abs(p[..., 0])) * step(6, 16, y) * step(48, 15, y) * step(20, 30, p[..., 2])
        lick = np.clip(lick * (1.25 - 1.0 * N2.fbm(p, .16, 3)) * 1.4, 0, 1) * step(16, 7, np.abs(p[..., 0]) - .15 * (y - 16))
        top = step(66, 82, y + 9 * (N1.fbm(p, .13, 3) - .5)) * .95                                           # and round the mouth
        soot = np.maximum(np.maximum(lick, top), step(2.2, .4, np.abs(vent(p))) * step(26, 32, p[..., 2]) * .9) * (1 - i)
        c = mix(c, c * [.17, .145, .13], soot)
        flour = step(.50, .72, N2.fbm(p + 40, .22, 3)) * step(74, 80, y) * (1 - i) * step(.2, .8, q[..., 1])
        c = mix(c, V(.62, .57, .47), flour * .38)
        c2 = pale.on(p, q, 70.) * (.85 + .3 * N1.fbm(p, .09, 3))[..., None]
        marks = step(.60, .70, N1.fbm(p + 9, .10, 2)) * step(34, 44, y) * step(76, 66, y)                      # where breads were before
        c2 = mix(c2, c2 * [.72, .60, .46], marks * .7)
        c2 = mix(c2, ash.on(p, q, 60.) * 1.4 + .05, step(FLOOR + 5, FLOOR + 1, y) * .8)
        out = mix(c, c2, i)
        w = step(.45, .10, pegs(p)) * step(36, 38, np.hypot(p[..., 0], p[..., 2]))
        out = mix(out, wood.on(p, q, 40.) * .85, w)
        return np.clip(out * (.42 + .58 * at['ao'])[..., None], 0, 1)
    img = bake(512, uv, t, dict(p=v, n=n, ao=ao), paint)
    picture(os.path.join(OUT, 'clay.png'), img)
    C = np.stack([inside(v), .35 + .65 * ao, 0 * ao, np.ones(len(v))], -1)
    glb.add('Jar', v * .01, n, uv, t, m, colours=C)
    print('Jar        %5d triangles' % len(t))
    return len(t)


# ------------------------------------------------------------ the cushion. Its handle is a roll of cloth
R, DEEP, BACK = 13.0, 5.2, -4.4                       # its half width, how far its face bulges out, where its flat back is
W, H, STRIP = 256, 256, 40                            # the picture: the cushion, and under it a strip for the hook


def pad(p):
    r = np.hypot(p[..., 0], p[..., 2])
    y = p[..., 1] - BACK
    a = np.arctan2(p[..., 2], p[..., 0])
    turns = (r / 3.0 - a / (2 * math.pi)) % 1.                                                                  # one spiral of stitches
    q = .20 * np.abs(np.sin(math.pi * turns)) ** .5 * step(R + .5, R - 1.5, r)
    face = -(DEEP * np.sqrt(np.clip(1 - (r / (R + .3)) ** 2.2, 0, 1)) + 1.2)
    d = np.maximum(np.maximum(r - R, y - .55 * np.sqrt(np.clip(1 - (r / R) ** 4, 0, 1))), (face - y) * .80)
    return d - q - .22 * (N1(p, .35) - .5)


def grip_(p):
    bar = cone(p, V(-4.6, 0, 0), V(4.6, 0, 0), 1.35, 1.35)
    legs = np.minimum(cone(p, V(-4.7, -.1, 0), V(-6.6, BACK, 0), 1.35, 1.7), cone(p, V(4.7, -.1, 0), V(6.6, BACK, 0), 1.35, 1.7))
    return smin(bar, legs, 1.) - .10 * np.sin(p[..., 0] * 3.0) * step(5., 4., np.abs(p[..., 0]))


def loop(p):
    """a band of cloth sewn to its edge, it hangs from that"""
    q = p - V(0, BACK - .9, R + 1.5)
    ring = np.hypot(q[..., 0] / 1.0, q[..., 2]) - 1.75
    return np.hypot(ring, q[..., 1] * .75) - .42


def cushion(glb, m):
    f = lambda p: smin(smin(pad(p), grip_(p), .8), loop(p), .5)
    v, t = mesh(f, (-15, -13, -15), (15, 3, 18), .4, 1000)
    n = normals_of(f, v, .12)
    k, t, uv = unwrap(v, t, 2, 256)
    v, n = v[k], n[k]
    ao = occlusion(f, v, n, 3.)
    linen = Scan(folder('cloth_burlap-dense'), .75, 1.12, (1.05, .96, .80), 512)
    band = Scan(folder('cloth_wool-coat'), 1., 1., (1.25, .62, .46), 512)

    def paint(at):
        p, q = at['p'], at['n']
        r = np.hypot(p[..., 0], p[..., 2])
        y = p[..., 1]
        c = linen.on(p, q, 16.)
        c = c / max(c.mean(), .05) * .40 * V(1.12, 1.0, .78)
        a = np.arctan2(p[..., 2], p[..., 0])
        turns = (r / 3.0 - a / (2 * math.pi)) % 1.
        near = np.minimum(turns, 1 - turns) * 3.0
        stitch = step(.42, .18, near) * step(R - .4, R - 1.4, r)
        dash = step(.35, .5, np.abs(((a * r / 1.1) % 1) - .5) + .12)
        c = mix(c, c * .52, stitch)
        c = mix(c, V(.27, .095, .065), stitch * dash * .85)
        rim = step(1.4, .7, np.abs(y - BACK + .5)) * step(R - 1.6, R - .9, r)
        wool = lambda k: (band.on(p, q, k) @ [.3, .59, .11])[..., None]
        red = lambda k: np.clip(wool(k) / max(wool(k).mean(), .02), .4, 1.8) * V(.250, .092, .062)                 # madder, long faded
        c = mix(c, red(14.), rim)
        g = np.maximum(step(-3.4, -2.4, y), step(.4, .1, loop(p)))
        c = mix(c, red(10.) * .95, g)
        c = mix(c, c * .55, g * step(.45, .65, N2.fbm(p, .5, 2)) * .6)
        burnt = step(.54, .74, N1.fbm(p + 5, .16, 3) + .22 * step(R - 5, R, r)) * step(-3.8, -5.4, y)              # singed where it touched the clay
        c = mix(c, c * [.40, .30, .23], burnt * .85)
        dust = step(.40, .62, N2.fbm(p + 30, .24, 3)) * step(-5.2, -6.6, y) * (1 - burnt)
        c = mix(c, V(.76, .70, .58), dust * .55)
        return np.clip(c * (.40 + .60 * at['ao'])[..., None], 0, 1)
    img = bake((W, H - STRIP), uv, t, dict(p=v, n=n, ao=ao), paint)
    glb.add('Cushion', v * .01, n, uv * [1, (H - STRIP) / H], t, m)
    print('Cushion    %5d triangles' % len(t))
    return img, len(t)


# ------------------------------------------------------------ the hook
def hook(glb, m):
    p = Part()
    S0 = (H - STRIP) / H
    strip = lambda along, around: np.stack(np.broadcast_arrays(along, S0 + (1 - S0) * around), -1)
    line = [V(0, 0, 8.0), V(0, 0, 6.8), V(0, 0, 2.5), V(0, 0, -2.5), V(0, 0, -6.6), V(0, 0, -7.6)]
    P, _ = rods(line, lambda i, a: [1.15, 1.42, 1.32, 1.36, 1.40, 1.0][i], 8, 1., start=V(0, 1, 0))
    nn, mm = P.shape[:2]
    al = np.array([(8. - q[2]) / 15.6 for q in line])[:, None] * .30 + .01
    p.grid(P, strip(al, (np.arange(mm) / (mm - 1) * .88 + .06)[None]), np.ones((nn, mm, 4)))
    ends(p, P[0], V(0, 0, 1), (1, 1, 1, 1)), ends(p, P[-1], V(0, 0, -1), (1, 1, 1, 1))
    iron = [V(0, 0, -7.), V(0, 0, -22.), V(0, 0, -38.), V(0, .1, -46.), V(0, .9, -49.2), V(0, 2.6, -50.2), V(0, 4.0, -49.0), V(0, 4.5, -47.2)]
    P, _ = rods(iron, lambda i, a: [.62, .60, .58, .56, .55, .52, .42, .16][i], 6, 1., start=V(0, 1, 0))
    nn, mm = P.shape[:2]
    lens = np.cumsum([0] + [np.linalg.norm(iron[i + 1] - iron[i]) for i in range(len(iron) - 1)])
    p.grid(P, strip((lens / lens[-1])[:, None] * .64 + .34, (np.arange(mm) / (mm - 1) * .88 + .06)[None]), np.ones((nn, mm, 4)))
    ends(p, P[-1], unit(iron[-1] - iron[-2]), (1, 1, 1, 1))
    for i in range(len(p.v)):                                                # the ends get a bit of the same strip
        p.v[i] = p.v[i] * .01
    u = p.u if hasattr(p, 'u') else None
    n = p.put(glb, 'Hook', m)
    print('Hook       %5d triangles' % n)
    y, x = (np.mgrid[:STRIP, :W] + .5) / [[[STRIP]], [[W]]]
    wood = Scan(folder('wood_oiled-worn-table'), 1., 1., (1, 1, 1), 512)
    rust = Scan(folder('iron_worn-dark'), 1., 1., (1, .95, .9), 512)
    a = wood.at(y * .3 + .2, x * .8)
    a = np.clip(a / max(a.mean(), .05) * V(.23, .125, .062), 0, 1)
    b = rust.at(y * .25, x * 1.4)
    b = np.clip(b / max(b.mean(), .05) * V(.155, .145, .14), 0, 1)
    c = np.where((x < .325)[..., None], a * (1 - .35 * step(.03, .0, np.abs(x - .32)))[..., None], b)
    c = mix(c, c * [1.5, .75, .5], step(.86, .97, x) * .7)
    return c, n


if __name__ == '__main__':
    glb = Glb()
    n = jar(glb, glb.material('clay'))
    m = glb.material('tools')
    img, k = cushion(glb, m)
    strip, h = hook(glb, m)
    glb.save(os.path.join(OUT, 'tannour.glb'))
    picture(os.path.join(OUT, 'tools.png'), np.concatenate([img, strip]))
    print('together', n + k + h)
