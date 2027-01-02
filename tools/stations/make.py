"""Paints the bodies of the side stations and writes them for the game:
   python tools/stations/make.py TILES_DIR            TILES_DIR: the cart's photo tiles, see tools/cart/photo/make_tiles.py
   python tools/stations/make.py TILES_DIR kitchen    the bodies of the big kitchen (kitchen.py) into kitchen.glb and kitchen.png instead
   python tools/stations/make.py TILES_DIR stall      the butcher's stall (meat_stall.py) into game/meats/art/stall.glb and stall.png
   python tools/stations/make.py TILES_DIR far        the far trader's stall (far_stall.py) into game/east/art/stall.glb and stall.png
   python tools/stations/make.py TILES_DIR bench      the bakers' long bench and its step (bakers_bench.py) into game/pizza/art/bench.glb and bench.png
Writes game/stations/stations.glb (one shape per station), stations.png (one picture for all of them) and ground.png (what lies on
the ground round them). Shapes: shapes.py. The paint is the cart's own and photo scans; what depends on the place (flour, soot, mud,
moss, stains) is put on afterwards, dot by dot, by where each dot lies on the station."""
import math
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'table'), os.path.join(HERE, '..', 'cart')]
import bpy
import numpy as np
from PIL import Image
from scipy import ndimage

import bake
import scene as S
import bakers_bench
import far_stall
import kitchen
import meat_stall
import shapes
import shop

OUT = os.path.join(HERE, '..', '..', 'game', 'stations')
NEW = any(w in sys.argv for w in ('kitchen', 'stall', 'far', 'bench'))            # another picture, for what came later
SET = meat_stall if 'stall' in sys.argv else far_stall if 'far' in sys.argv else bakers_bench if 'bench' in sys.argv else kitchen if NEW else shapes
FILE, FIRST, RES = ('stall', 8, 768) if SET is meat_stall else ('stall', 11, 768) if SET is far_stall else ('bench', 9, 1152) if SET is bakers_bench else ('kitchen', 5, 1280) if NEW else ('stations', 0, 1664)      # FIRST: `who` goes on counting where the first picture ends
if SET is meat_stall:
    OUT = os.path.join(HERE, '..', '..', 'game', 'meats', 'art')
if SET is far_stall:
    OUT = os.path.join(HERE, '..', '..', 'game', 'east', 'art')
if SET is bakers_bench:
    OUT = os.path.join(HERE, '..', '..', 'game', 'pizza', 'art')
TMP = os.environ.get('STATIONS_TMP') or tempfile.mkdtemp()
_scans = {}


def scan(name):
    if name not in _scans:
        _scans[name] = np.asarray(Image.open(os.path.join(shop.SCANS, name, 'colour.jpg')).convert('RGB').resize((512, 512), Image.LANCZOS), float) / 255
    return _scans[name]


def lay(name, u, v, size):
    """a photo scan laid by the metre, one colour per dot"""
    p = scan(name)
    n = len(p)
    return p[(np.floor(-v / size * n).astype(int)) % n, (np.floor(u / size * n).astype(int)) % n]


def grey(c):
    return c @ np.array([.3, .59, .11])


def noise(u, v, size, seed=0):
    """soft blots, -1 to 1, repeating every 8 sizes"""
    r = np.random.default_rng(seed)
    g = r.uniform(-1, 1, (64, 64))
    x, y = u / size, v / size
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, k = x - i, y - j
    f, k = f * f * (3 - 2 * f), k * k * (3 - 2 * k)
    at = lambda a, b: g[(j + b) % 64, (i + a) % 64]
    return (at(0, 0) * (1 - f) + at(1, 0) * f) * (1 - k) + (at(0, 1) * (1 - f) + at(1, 1) * f) * k


def blots(u, v, size, seed=0):
    return .55 * noise(u, v, size, seed) + .30 * noise(u, v, size * .45, seed + 1) + .15 * noise(u, v, size * .2, seed + 2)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (np.asarray(b, float) - a) * np.asarray(t)[..., None]


def hexed(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255


# ------------------------------------------------------------ the top of the stump

def stump_top(file, wide=2.34, deep=1.14, dots=420):
    """Rings that follow the outline, an uneven number of cracks that never meet, the ring the mortar wore, and what fell beside it."""
    w, h = int(wide * dots), int(deep * dots)
    x = (np.arange(w) + .5) / dots - wide / 2
    z = -((np.arange(h) + .5) / dots - deep / 2)              # row 0 of the picture is the far side; z grows towards the cook
    X, Y = np.meshgrid(x, -z)                                 # Y as Blender has it, = -z of the table, from high to low
    Y = -np.meshgrid(x, z)[1] * -1
    Y = np.meshgrid(x, (deep / 2 - (np.arange(h) + .5) / dots))[1]
    pith = np.array([.17, .05])
    dx, dy = X - pith[0], Y - pith[1]
    a, r = np.arctan2(dy, dx), np.hypot(dx, dy)
    # how far the edge is in each direction
    n = 720
    edge = np.zeros(n)
    for i in range(n):
        t = 2 * math.pi * i / n - math.pi
        lo, hi = 0., 1.5
        for _ in range(22):
            m = (lo + hi) / 2
            q = np.array([pith[0] + math.cos(t) * m, pith[1] + math.sin(t) * m])
            g = np.maximum(np.abs(q) - np.array([shapes.SW - .20, shapes.SD - .20]), 0)
            lo, hi = (m, hi) if np.hypot(*g) < .22 else (lo, m)
        edge[i] = lo
    edge = ndimage.gaussian_filter1d(edge, 22, mode='wrap')   # rings grow rounder than the outline
    e = np.interp(a, np.linspace(-math.pi, math.pi, n, endpoint=False), edge, period=2 * math.pi)
    rho = np.clip(r / e, 0, 1.1)
    # the photo of a real cut, stretched into this outline
    im = np.asarray(Image.open(os.path.join(shop.SCANS, 'wood_end-grain', 'colour.jpg')).convert('RGB'), float) / 255
    s = im.shape[0]
    cx, cy, R = .492 * s, .425 * s, .375 * s
    px = np.clip(cx + np.cos(a) * rho * R, 0, s - 1).astype(int)
    py = np.clip(cy - np.sin(a) * rho * R, 0, s - 1).astype(int)
    c = im[py, px]
    g = grey(c)
    g = g / ndimage.gaussian_filter(g, 40)
    c = hexed('7A6040') * (np.clip(1 + (g - 1) * 1.15, .55, 1.3))[..., None] ** 1.3
    ring = rho * e * 1.0                                      # a few broad years, soft, so food still stands out
    c *= (1 + .09 * np.sin(rho * 46 + 1.2 * np.sin(rho * 9)) * ss(.05, .2, rho))[..., None]
    c = mix(c, hexed('4A3620'), .45 * ss(.80, .99, rho))
    c = mix(c, hexed('5B4630'), .40 * ss(.0, .5, blots(X, Y, .30, 3)))
    # five cracks, from the outside in, none meets another
    for ang, frm, bend, wide_ in ((22, .46, .05, 5.5), (88, .62, -.04, 4.0), (151, .38, .06, 6.0), (227, .55, -.05, 4.5), (301, .66, .04, 4.0)):
        t = math.radians(ang)
        d = (a - t + math.pi) % (2 * math.pi) - math.pi
        off = d * r - bend * np.sin(rho * 5) * r * .5 - .006 * noise(rho, rho * 0, .06, ang)
        half = .0012 * wide_ * ss(frm, 1., rho) ** .7 * (rho > frm)
        c = mix(c, hexed('1A110A'), .92 * ss(half + .0022, half - .0002, np.abs(off)) * (rho > frm) * (np.abs(d) < 1))
        c = mix(c, hexed('94794F'), .35 * ss(.0035, .0, np.abs(off - half - .004)) * (rho > frm + .04) * (np.abs(d) < 1))
    # many strokes of a chopper, all the same way
    for k in range(46):
        q = np.random.default_rng(900 + k)
        ox, oy, l = q.uniform(.02, .60), q.uniform(-.27, .22), q.uniform(.02, .055)
        t = .62 + q.uniform(-.16, .16)
        u, v = (X - ox) * math.cos(t) + (Y - oy) * math.sin(t), -(X - ox) * math.sin(t) + (Y - oy) * math.cos(t)
        c = mix(c, hexed('33241A'), .50 * (np.abs(v) < .0021) * (np.abs(u) < l))
    # where the mortar always stands: worn hollow and pale, old spice in the rim
    mx, my = .02, -.16
    d, t = np.hypot(X - mx, Y - my), np.arctan2(Y - my, X - mx)
    d = d + .004 * np.sin(t * 3 + 1) + .003 * np.sin(t * 7)
    c = mix(c, hexed('A48A62') * (.80 + .30 * g[..., None]), .62 * ss(.118, .100, d))
    lit = np.cos(t - 2.3)
    c = mix(c, hexed('2E1F13'), .60 * np.exp(-((d - .108) / .008) ** 2) * (.62 + .38 * lit))
    c = mix(c, hexed('B79B6E'), .45 * np.exp(-((d - .124) / .006) ** 2) * (.5 - .5 * lit))
    c = mix(c, hexed('8A5A22'), .50 * ss(.02, .34, blots(X, Y, .045, 8)) * np.exp(-((d - .098) / .016) ** 2))
    # turmeric and beetroot, wiped, never quite gone
    for ox, oy, rx, ry, t, col, k in ((.235, -.19, .080, .028, -.5, '9A6E20', .42), (.30, -.09, .024, .018, 0, '9A6E20', .50), (-.175, -.215, .062, .034, .4, '5C2029', .40), (-.265, -.155, .020, .016, 0, '5C2029', .50), (-.30, -.235, .011, .010, 0, '5C2029', .55),
                                   (.46, .10, .085, .050, -.9, '3B2A1A', .45), (-.50, .12, .070, .055, 0, '3B2A1A', .40)):
        u, v = (X - ox) * math.cos(t) + (Y - oy) * math.sin(t), -(X - ox) * math.sin(t) + (Y - oy) * math.cos(t)
        q = np.hypot(u / rx, v / ry) + .75 * blots(X, Y, .035, int(100 * abs(ox)))
        c = mix(c, hexed(col) * (.75 + .35 * g[..., None]), k * ss(1.15, .45, q))
    Image.fromarray((np.clip(c, 0, 1) * 255).round().astype('uint8')).save(file)
    return wide, deep


def flat_mat(name, file, wide, deep):
    """a picture laid flat on the station from above"""
    m = bpy.data.materials.new('paint_' + name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    N, L = t.nodes.new, t.links.new
    im = N('ShaderNodeTexImage'); im.image = bpy.data.images.load(file); im.extension = 'EXTEND'
    co, mp = N('ShaderNodeTexCoord'), N('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (1 / wide, -1 / deep, 1)      # painted with z growing towards the cook, like the shape: shapes.turn_round
    mp.inputs['Location'].default_value = (.5, .5, 0)
    L(co.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], im.inputs[0])
    em = N('ShaderNodeEmission'); em.name = 'Emit'
    out = N('ShaderNodeOutputMaterial')
    L(im.outputs[0], em.inputs[0]); L(em.outputs[0], out.inputs[0])
    tg = N('ShaderNodeTexImage'); tg.name = 'Target'
    t.nodes.active = tg
    return m


def lerp_(q, t):
    i = int(t)
    return q[i] + (q[(i + 1) % len(q)] - q[i]) * (t - i)


def unseen(p):
    """Takes away the faces nobody can ever see: under the ground, inside, behind something. Costs neither paint nor drawing then."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V = np.vstack(p.V)
    tree = BVHTree.FromPolygons([Vector(v) for v in V], p.F)
    r = np.random.default_rng(1)
    rays = r.normal(size=(150, 3))
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    keep = []
    for i, f in enumerate(p.F):
        q = V[f]
        n = np.zeros(3)
        for k in range(len(q)):
            n += np.cross(q[k], q[(k + 1) % len(q)])
        l = np.linalg.norm(n)
        if l < 1e-10 or q[:, 2].max() < -.015:
            continue
        n /= l
        mid = q.mean(0)
        seen = p.M[i] in ('horn', 'iron')
        spots = [mid + (lerp_(q, t) - mid) * k for k in (.97, .8, .5, 0) for t in np.linspace(0, len(q), 3 * len(q), endpoint=False)]
        for at in spots[:-3 * len(q) + 1]:
            if seen:
                break
            if at[2] < 0:
                continue
            for d in rays:
                c = float(d @ n)
                d = d if c > 0 else -d
                if abs(c) < .04:
                    continue
                far = 9. if d[2] >= 0 else min(9., at[2] / -d[2])
                if far < .5 and n[2] < -.6:                   # an underside that only looks at the ground close by
                    continue
                if tree.ray_cast(Vector(at + n * .0012), Vector(d), far)[0] is None:
                    seen = True
                    break
        if seen:
            keep.append(i)
    for k in ('F', 'UV', 'M', 'A', 'S'):
        setattr(p, k, [getattr(p, k)[i] for i in keep])


def inside_out(p):
    """Looks at it from everywhere: where one sees the back of a face there is a hole in the game"""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V = np.vstack(p.V)
    tree = BVHTree.FromPolygons([Vector(v) for v in V], p.F)
    r = np.random.default_rng(3)
    lo, hi = V.min(0), V.max(0)
    bad, all_ = {}, 0
    for _ in range(60000):
        d = r.normal(size=3)
        d /= np.linalg.norm(d)
        d[2] = min(d[2], .25)                                # nobody looks from under the ground
        to = lo + (hi - lo) * r.random(3)
        hit = tree.ray_cast(Vector(to - d * 5), Vector(d), 12)
        if hit[0] is None or hit[0].z < 0 or (to - d * 5)[2] < .1:
            continue
        all_ += 1
        if hit[1].dot(Vector(d)) > .02:
            k = p.M[hit[2]] + ' x %.1f h %.1f z %.1f' % (hit[0].x, hit[0].z, -hit[0].y)
            bad[k] = bad.get(k, 0) + 1
    n = sum(bad.values())
    print('  %s: %.2f %% of all looks go through a hole' % (p.name, 100 * n / all_), sorted(bad.items(), key=lambda q: -q[1])[:6])


# ------------------------------------------------------------ where every dot lies

def tell(obs, what):
    """Bakes a fact instead of a colour: 'at' the place, 'to' where the face looks, 'is' which paint. One float picture, zero alpha where there is nothing"""
    sc = bpy.context.scene
    img = bpy.data.images.new('tell_' + what, RES, RES, alpha=True, float_buffer=True)
    img.colorspace_settings.name = 'Non-Color'
    img.generated_color = (0, 0, 0, 0)
    out = []
    for i, o in enumerate(obs):
        d = o.copy()
        d.data = o.data.copy()
        sc.collection.objects.link(d)
        kinds = [m.name.replace('paint_', '').split('.')[0] for m in d.data.materials]
        for k, kind in enumerate(kinds):
            m = bpy.data.materials.new('tell')
            m.use_nodes = True
            t = m.node_tree
            t.nodes.clear()
            e, u, g = t.nodes.new('ShaderNodeEmission'), t.nodes.new('ShaderNodeOutputMaterial'), t.nodes.new('ShaderNodeNewGeometry')
            t.links.new(e.outputs[0], u.inputs[0])
            if what == 'is':
                e.inputs[0].default_value = ((i + 1 + FIRST) / 16, (KINDS.index(kind) + 1) / 64, 0, 1)
            else:
                v = t.nodes.new('ShaderNodeVectorMath')
                v.operation = 'MULTIPLY_ADD'
                v.inputs[1].default_value, v.inputs[2].default_value = ((.2,) * 3, (.5,) * 3) if what == 'at' else ((.5,) * 3, (.5,) * 3)
                t.links.new(g.outputs['Position' if what == 'at' else 'True Normal'], v.inputs[0])
                t.links.new(v.outputs[0], e.inputs[0])
            tg = t.nodes.new('ShaderNodeTexImage')
            tg.image = img
            t.nodes.active = tg
            d.data.materials[k] = m
        out.append(d)
    keep = [(o, o.hide_render) for o in sc.objects]
    for o in sc.objects:
        o.hide_render = True
    sc.cycles.samples = 1
    sc.render.bake.margin = 6
    sc.render.bake.use_clear = False
    for d in out:
        bpy.ops.object.select_all(action='DESELECT')
        d.hide_render = False
        d.select_set(True)
        bpy.context.view_layer.objects.active = d
        d.data.uv_layers.active = d.data.uv_layers['Atlas']
        bpy.ops.object.bake(type='EMIT')
        d.hide_render = True
    for o, h in keep:
        o.hide_render = h
    for d in out:
        bpy.data.objects.remove(d, do_unlink=True)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(RES, RES, 4)[::-1]
    return a


KINDS = ['bark', 'bark_thin', 'rind', 'stump_top', 'splinter', 'fungus', 'clay', 'clay_dark', 'pot_clay', 'linen', 'stone', 'straw', 'oak', 'pale', 'dark', 'ochre', 'iron', 'horn', 'rope', 'thatch', 'rod', 'coil', 'masonry', 'soot']


def weather(c, X, H, Z, N, who, kind):
    """What the place does to the paint. X, H, Z: metres on the station; N: where the face looks (x, up, z)"""
    turned = np.isin(who, (1, 3))                             # stump and hearth: in here z grows towards the cook, see shapes.turn_round
    Z, N = np.where(turned, -Z, Z), np.where(turned[..., None], N * np.array([1, 1, -1]), N)
    is_ = lambda *k: np.isin(kind, [KINDS.index(q) for q in k])
    U = np.where(np.abs(N[..., 0]) > .6, Z, X)                # along the wall
    V = np.where(np.abs(N[..., 1]) > .7, Z, H)
    b1, b2, b3 = blots(U + 3 * who, V, .22, 11), blots(U, V + 5 * who, .07, 21), noise(U, V, .016, 31)
    mud = lay('ground_mud-dark', U, V, .9)
    mud = hexed('3A2C1F') * (.55 + 1.5 * grey(mud))[..., None]
    flour = np.clip(lay('food_flour-close', U, V, .7) * np.array([.92, .91, .88]), 0, 1)
    station = lambda n: who == n
    out = c.copy()
    # everything that stands on the ground is dirty at its feet, in a ragged line
    foot = (H + .10 * b1 + .05 * b2 + .02 * b3)
    k = ss(.17, .03, foot)
    low = np.where(is_('stone', 'masonry'), .25, np.where(is_('clay', 'clay_dark'), .85, .75)) * k
    out = mix(out, mud, low)
    out *= (1 - .35 * ss(.10, -.02, H))[..., None]
    # --- the stump
    a = station(1)
    moss = lay('moss_ground', U, V, .6)
    moss = (grey(moss)[..., None] + (moss - grey(moss)[..., None]) * .55) * np.array([.50, .52, .34])
    m = ss(.10, .34, b1 + .5 * b2 + .22 * N[..., 1] + .25 * np.clip(-N[..., 2], 0, 1) + .20 * ss(.45, .0, H) - .20)
    out = np.where((a & is_('bark') & (H < .86))[..., None], mix(out, moss, .78 * m), out)
    m = a & is_('splinter')
    out = np.where((m & (N[..., 2] < -.45))[..., None], out * hexed('5A4634') * 1.7, out)
    out = np.where(m[..., None], out * (1 - .45 * ss(.97, .87, H + .05 * b2))[..., None], out)
    m = is_('fungus')
    rim = ss(-.02, .02, .010 + (np.modf(H * 100)[0] * 0))      # flat colour, bands by how far it stands out
    face = np.clip(N[..., 1], -1, 1)
    f = np.where(face[..., None] < -.2, hexed('9A8462'), mix(np.broadcast_to(hexed('6B3F22'), c.shape), hexed('A87A45'), .5 + .5 * np.sin(np.hypot(X - .72, Z) * 150)))
    out = np.where(m[..., None], f * (.72 + .5 * grey(lay('food_bread-crust', U, V, .4)))[..., None], out)
    # --- the trough: flour everywhere, most of it where it is scooped
    long = station(10)                                        # the bakers' long bench: the same, drawn out (see bakers_bench.py)
    a = station(2) | long
    far, deep_, b_ = np.where(long, bakers_bench.W, shapes.W), np.where(long, bakers_bench.D, shapes.D), np.where(long, bakers_bench.BIN, 0)
    wood = is_('oak', 'pale', 'dark')
    near = ss(-.55, .72, X - b_)                                    # thicker towards the open flour
    on = a & wood & (N[..., 1] > .6) & (H > .8)
    # the board is dark from years of dough and oil, so that whatever is worked on it stands out. Where hands and pin go it is wiped bare,
    # but for thin streaks; flour stays at the rims, in the joints and beside the open flour
    out = np.where(on[..., None], np.clip(grey(out)[..., None] * .35 + out * .65, 0, 1) * np.array([.84, .68, .525]) * (1 + .12 * b1 - .06 * b2)[..., None], out)
    turn = .5 + .35 * np.sin(X * 3.1 + 1)                      # a hand went over it, in bows
    A, B = X * np.cos(turn) + Z * np.sin(turn), Z * np.cos(turn) - X * np.sin(turn)
    wipe = .6 * noise(A * .10, B, .013, 41) + .4 * noise(A * .22, B, .006, 42)
    dots = np.random.default_rng(43).uniform(-1, 1, X.shape)   # and its rim is single grains
    rims = np.maximum(ss(deep_ - .09, deep_, np.abs(Z)), ss(far - .12, far, np.abs(X)))
    joint = np.maximum(ss(.020, .004, np.abs(Z + np.where(long, .084, .098))), ss(.020, .004, np.abs(Z - np.where(long, .106, .107))))
    thick = 1.05 * ss(.36, .74, X - b_ + .10 * b1) + .50 * rims + .28 * joint + .62 * wipe + .34 * b1 + .22 * b2 + .24 * dots - .40
    k = np.floor(np.clip(ss(-.05, .95, thick), 0, 1) * 5 + .5) / 5
    out = np.where(on[..., None], mix(out, flour, .74 * k), out)
    inside = a & wood & (X > .70 + b_) & (X < 1.05 + b_) & (H > .58) & (np.abs(Z) < .31) & ((N[..., 1] > .15) | (np.abs(N[..., 0]) > .8))
    k = ss(.90, .66, H + .05 * b1 + .03 * b2)
    out = np.where(inside[..., None], mix(out, flour * (.80 + .2 * ss(.55, .8, H))[..., None], np.clip(.35 + .65 * k, 0, 1)), out)
    side = a & wood & (N[..., 1] < .5) & ~inside & (H > .45)
    run = 1.0 * noise(U, V * .14, .024, 51) + .40 * b2 + .25 * b3
    word = ss(.10, .0, np.maximum(np.abs(X - .10) - .31, np.abs(H - .72) - .075)) * (Z < 0)      # DOUGH is burnt in there, see labels
    k = ss(.05, .5, run + .55 * near - .55 + .9 * ss(.60, .84, H) - .45 - .8 * word)
    out = np.where(side[..., None], mix(out, flour, .42 * k), out)
    m = a & (N[..., 1] > .5) & (H < .8) & ~inside
    out = np.where(m[..., None], mix(out, flour, .5 * ss(.0, .4, b1 + near - .5)), out)
    # what always stands in one place has worn a dark ring there: one sees where it belongs when it is gone
    def rings(where, spots):
        k = np.zeros(X.shape)
        for x, z, r in spots:
            d = np.hypot(X - x, Z - z)
            k = np.maximum(k, np.maximum(.85 * ss(.0085, .0035, np.abs(d - r)), .30 * ss(r, r - .012, d)) * (.80 + .35 * b2 + .25 * b3))
        return np.where(where[..., None], mix(out, hexed('1B110A'), np.clip(k, 0, 1)), out)
    out = rings(on & long, bakers_bench.ON_BENCH)
    m = long & is_('linen')                                   # sacks and cloth: unbleached, and white with flour on top
    out = np.where(m[..., None], mix(np.clip(grey(out)[..., None] * np.array([1.06, .88, .62]), 0, 1), flour, .45 * ss(.3, .9, N[..., 1] + .4 * b2)), out)
    # the step behind it: oil and sauce have darkened it, and crumbs of flour lie in its joint
    a = station(11)
    flat = a & is_('pale') & (N[..., 1] > .6)
    out = np.where(flat[..., None], np.clip(grey(out)[..., None] * .30 + out * .70, 0, 1) * np.array([.86, .69, .53]) * (1 + .12 * b1 - .08 * b2)[..., None], out)
    for x, z, r, col, k in ((-.40, .135, .165, '5A130A', .55), (-.27, .05, .05, '5A130A', .6), (-.60, .06, .07, '8A6A34', .35), (.10, .15, .10, '3A2A12', .35), (.52, .15, .11, '3A2A12', .30), (.30, .05, .05, '6B4A14', .35)):
        q = np.hypot(X - x, Z - bakers_bench.D - z) / r + .8 * blots(X, Z, .045, 91)
        out = np.where(flat[..., None], mix(out, hexed(col) * (.7 + .6 * grey(out))[..., None], k * ss(1.25, .6, q)), out)
    out = rings(flat, [(x, bakers_bench.D + .1475, r) for x, r in bakers_bench.ON_STEP])
    k = ss(.012, .004, np.abs(Z - bakers_bench.D - .148)) * ss(.0, .5, b2 + .3 * b3)
    out = np.where(flat[..., None], mix(out, flour, .35 * k), out)
    # --- the hearth: smoke on the side of the stove, wet hands and splashes in front
    a = station(3)
    w, h = shapes.HW, shapes.HD
    d = np.hypot(X - shapes.STOVE[0], Z - shapes.STOVE[1])
    clay = is_('clay', 'clay_dark')
    soot = ss(.50, .24, d + .10 * b1) * ss(.10, .55, H + .15 * b2) * (1 - .35 * ss(.27, .40, d))
    out = np.where((a & clay)[..., None], mix(out, hexed('17110D') * (.8 + .5 * grey(out))[..., None], .86 * soot), out)
    k = ss(.62, .86, H + .06 * b1) * ss(.0, .4, b2 + .3 * b1) * (Z > h - .16) * (np.abs(X) < w + .02)
    out = np.where((a & clay)[..., None], mix(out, out * .55, .55 * k), out)          # what ran over the edge
    k = ss(.12, .03, np.hypot(X + .05, Z + h + .07) + .02 * b1) * (H > .99)
    out = np.where((a & clay)[..., None], mix(out, hexed('1A130E'), .55 * k), out)
    deep = a & (np.abs(X) < w - .08) & (H > .05) & (H < .58) & (Z < h + .04) & (Z > h - .47)      # in the niches
    out = np.where(deep[..., None], out * (.30 + .70 * ss(h - .30, h + .04, Z))[..., None], out)
    behind = a & (np.abs(X - shapes.BEHIND) < .33) & (H > .06) & (H < .56) & (Z > -h - .125) & (Z < -h + .33)
    out = np.where(behind[..., None], out * (.32 + .68 * ss(-h + .20, -h - .11, Z))[..., None], out)
    m = is_('coil')                                           # sewn in rounds from straw, a dark stitch between them
    r, t = .06 + H, 6 * X                                     # a basket is rounds on top of each other
    for x, y, q in shapes.TRAYS:                              # a tray is rounds in each other
        k = m & (Z < -h) & (np.abs(X - x) < .26 * q)
        r = np.where(k, np.hypot(X - x, (H - y) * 1.015) / q, r)
        t = np.where(k, np.arctan2(H - y, X - x), t)
    q = np.modf(r / .0225 + t / (2 * math.pi) + 3)[0]
    f = mix(np.broadcast_to(hexed('6E5128'), c.shape), hexed('A98546'), ss(.0, .35, q) * ss(1., .65, q)) * (.80 + .20 * np.sign(np.sin(t * 27 + np.floor(r / .0225 + t / (2 * math.pi)) * 1.7)))[..., None]
    f = np.where(((r > .118) & (r < .142))[..., None], f * hexed('A04A34') * 1.9, f)      # one round dyed red
    out = np.where(m[..., None], f * (.75 + .5 * grey(lay('reed_thatch', U, V, .3)))[..., None], out)
    m = a & is_('linen')                                      # unbleached, and the cloths in the basket have a red edge and show how they are rolled up
    out = np.where(m[..., None], np.clip(grey(out)[..., None] * hexed('CDB68E') * 1.9, 0, 1), out)
    for x, y, q in shapes.CLOTHS:
        r = np.hypot(X - shapes.NICHES[1] - x, H - .085 - y)
        k = m & (np.abs(X - shapes.NICHES[1]) < .18) & (r < q + .003)
        t = np.modf((r + .0022 * np.arctan2(H - .085 - y, X - shapes.NICHES[1] - x)) / .0138 + 3)[0]
        out = np.where((k & (N[..., 2] > .8))[..., None], out * (1 - .55 * ss(.30, .0, np.minimum(t, 1 - t)))[..., None], out)
        out = np.where((k & (N[..., 2] < .8) & (np.abs(Z - h + (.098 if y < .13 else .072)) < .010))[..., None], out * hexed('B4543A') * 1.35, out)
    m = a & is_('pale')
    out = np.where(m[..., None], mix(out, hexed('3A291A'), .40 * ss(.1, .5, b1 + .4 * b2)), out)
    # --- the wagon: the dust of the road, and the shelves worn pale in front where crates slide
    a = station(4)
    k = ss(.62, .30, H + .12 * b1 + .06 * b2) * (H > .10)
    out = np.where((a & ~is_('thatch', 'horn'))[..., None], mix(out, hexed('4A3A2A') * (.6 + 1.2 * grey(mud))[..., None], .45 * k), out)
    # --- the knives' trunk: cuts from many years, darker where wet things lay
    a = station(6) & is_('pale') & (N[..., 1] > .8)
    k = np.maximum(ss(.92, .99, noise(X * .16 + Z, Z * .25 - X * .1, .007, 71)), ss(.93, .99, noise(X * .3 - Z * .8, Z * .2 + X * .12, .008, 72)))
    out = np.where(a[..., None], mix(out * np.array([.86, .78, .68]) * (1 + .14 * b1)[..., None], hexed('24170D'), .55 * k + .30 * ss(.15, .6, b1 + .5 * b2)), out)
    # --- the stoves: soot over each mouth and on the slabs where the coals stand, joints between the slabs
    a = station(7)
    k = np.zeros(X.shape)
    for x, h in ((-.60, .50), (.02, .56), (.64, .52)):
        k = np.maximum(k, ss(.34, .05, np.abs(X - x) + .25 * np.abs(H - h - .12) + .05 * b1) * ss(.40, .55, H) * (Z < -.2))
    top = a & is_('stone') & (N[..., 1] > .8)
    for x, z in ((-.56, -.09), (-.13, .04), (.56, -.12)):
        k = np.where(top, np.maximum(k, .8 * ss(.27, .10, np.hypot(X - x, Z - z) + .06 * b1)), k)
    out = np.where((a & is_('stone', 'masonry'))[..., None], mix(out, hexed('17110D') * (.8 + .6 * grey(out))[..., None], .72 * k), out)
    for x in (-.66, -.27, .19, .66):
        out = np.where(top[..., None], mix(out, hexed('120C08'), .85 * ss(.0085, .0025, np.abs(X - x + .004 * b1))), out)
    a = a & is_('masonry') & (N[..., 2] > .3)                # the side nobody works at is green
    moss = lay('moss_ground', U, V, .6)
    moss = (grey(moss)[..., None] + (moss - grey(moss)[..., None]) * .55) * np.array([.50, .52, .34])
    a |= station(8) & is_('bark', 'stone')
    out = np.where(a[..., None], mix(out, moss, .75 * ss(.0, .40, b1 + .5 * b2 + .25 * ss(.5, .0, H) - .10)), out)
    # the water trough: wet round its mouth
    a = station(8) & is_('oak', 'dark')
    out = np.where(a[..., None], out * (.52 + .2 * ss(-.2, .5, b1))[..., None], out)
    # the butcher's stall: wet stone, darker in front where the crates are pulled out, and the boards under it have drunk for years
    a = station(9)
    slab = a & is_('stone')
    wet = ss(-.25, .45, b1 + .5 * b2)
    out = np.where(slab[..., None], out * np.array([.80, .84, .86]) * (.98 - .34 * wet)[..., None], out)
    run = noise(U, V * .12, .030, 81) + .5 * b2
    k = ss(.05, .6, run + ss(.60, .86, H) - .55) * (N[..., 1] < .5)
    out = np.where((a & is_('ochre', 'dark'))[..., None], mix(out, out * np.array([.50, .42, .38]), .70 * k), out)
    # the far trader's stall: canes that were green once and are yellow now, smooth, browner at their feet; mats woven in a small herringbone
    a = station(12)
    cane = a & is_('rod')
    g_ = grey(out) / .16
    f = mix(np.broadcast_to(hexed('7C6230'), c.shape), hexed('AE8F50'), ss(-.35, .45, b1 + .6 * b2)) * np.clip(.62 + .38 * g_, .55, 1.25)[..., None]
    f = mix(f, hexed('7F8244'), .35 * ss(.05, .5, noise(U + 2, V, .30, 131)))
    out = np.where(cane[..., None], mix(f, mud, .8 * ss(.17, .03, foot)), out)
    mat_ = a & is_('straw')
    row = np.floor(Z / .011) + np.floor(H / .011) * np.where(np.abs(N[..., 1]) > .6, 0, 1)
    over = np.sign(np.sin((X + np.where(np.abs(N[..., 0]) > .6, Z, 0)) / .011 * math.pi + row * math.pi * .5))
    f = hexed('8A6D3C') * (.90 + .10 * over + .10 * b2)[..., None] * (1 + .10 * b3)[..., None]
    rolled = a & is_('straw') & (H < .34)
    f = np.where(rolled[..., None], f * .86, f)
    edge = mat_ & (N[..., 1] > .6) & (np.abs(X) > .872)
    f = np.where(edge[..., None], hexed('3A2C20') * (1 + .2 * b3)[..., None], f)
    out = np.where(mat_[..., None], f, out)
    # the joints between the boards one works on
    for n, joints in ((2, (-.098, .107)), (3, tuple(np.cumsum([-shapes.HD + .068, .198, .181, .205, .180]))), (4, (-.242, -.006, .230, .493)), (6, (-.125, .137)), (10, (-.084, .106)), (11, (.458,))):
        flat = station(n) & is_('pale', 'oak') & (N[..., 1] > .8) & (H > .85)
        for z in joints:
            out = np.where(flat[..., None], mix(out, hexed('150D08'), .85 * ss(.0085, .0025, np.abs(Z - z + .0015 * b1))), out)
    # lantern panes: bright low in the middle, brown towards the iron
    glass = is_('horn')
    mid = np.zeros(H.shape)
    for n in range(1, 13):
        at = glass & station(n)
        if at.any():
            lo, hi = np.percentile(H[at], 2), np.percentile(H[at], 98)
            mid = np.where(at, (H - lo) / (hi - lo), mid)
    f = np.exp(-((mid - .36) / .30) ** 2)
    steps = np.floor(np.clip(f + .10 * b3, 0, 1) * 5 + .5) / 5
    pane = mix(np.broadcast_to(hexed('8A3F10'), c.shape), hexed('FFB95A'), steps)
    out = np.where(glass[..., None], pane, out)
    return np.clip(out, 0, 1), glass


def main(tiles):
    os.makedirs(OUT, exist_ok=True)
    S.reset()
    parts = [f() for f in SET.ALL]
    for p in parts:
        n = p.tris()
        unseen(p)
        print(p.name, n, '->', p.tris())
        inside_out(p)
    if '--shapes' in sys.argv:
        return
    top = os.path.join(TMP, 'stump_top.png')
    wide, deep = stump_top(top)
    sm = shop.scan_mat
    own = {
        'bark': sm('bark', 'bark_dark-rough', .85, (1.10, .96, .80), .55, .6, relief=.7),
        'bark_thin': sm('bark_thin', 'bark_dark-rough', .42, (.92, .78, .62), .45, .5),
        'rind': sm('rind', 'bark_dark-rough', .5, (.80, .62, .44), .6, .4),
        'stump_top': flat_mat('stump_top', top, wide, deep),
        'splinter': sm('splinter', 'wood_beam-rough', .30, (1.05, .80, .52), .5, .5, relief=.8),
        'fungus': sm('fungus', 'food_bread-crust', .3, (1, 1, 1), 1., .5),
        'clay': sm('clay', 'mortar_plaster-broken', 1.15, (.86, .78, .68), .55, .7, relief=.9),
        'clay_dark': sm('clay_dark', 'mortar_plaster-broken', 1.15, (.34, .29, .25), .5, .85),
        'pot_clay': sm('pot_clay', 'mortar_plaster-broken', .8, (.62, .36, .24), .5, .6),
        'linen': sm('linen', 'cloth_linen', .25, (.62, .56, .46), .8, .6),
        'stone': sm('stone', 'stone_blocks-worn', .5, (.95, .90, .82), .6, .4),
        'coil': sm('coil', 'reed_thatch', .3, (1, .8, .5), .5, .5),
        'straw': sm('straw', 'reed_thatch', .22, (1.15, .88, .50), .2, .5),
    }
    own['masonry'] = sm('masonry', 'stone_wall-field', 1.1, (.92, .86, .78), .6, .6, relief=.9)
    own['soot'] = sm('soot', 'stone_wall-field', 1.1, (.20, .17, .15), .5, .9)
    names = {m for p in parts for m in p.M}
    mats = bake.paint_mats([n for n in names if n not in own], tiles=tiles)
    real = bake.mode

    def mode(ms, what, img):
        real({k: v for k, v in ms.items() if k not in own}, what, img)
        for k in own:
            t = own[k].node_tree
            t.nodes['Target'].image = img
            t.nodes.active = t.nodes['Target']
    bake.mode = mode
    mats.update({k: own[k] for k in names if k in own})
    obs = list(S.place(bpy.context.scene, parts, [], mats).values())
    pic = bake.bake_group(FILE, obs, mats, RES, TMP, True, ('color',), (16,))['color']
    at, to, is_ = (tell(obs, w) for w in ('at', 'to', 'is'))
    np.savez_compressed(os.path.join(TMP, 'facts.npz'), at=at[..., :3], to=to[..., :3], is_=is_[..., :2], seen=is_[..., 3])
    for o in obs:
        me = o.data
        me.materials.clear()
        me.uv_layers.remove(me.uv_layers['Grain'])
        me.attributes.remove(me.attributes['aux'])
        me.uv_layers['Atlas'].active_render = True
        print('%-8s %5d triangles' % (o.name, sum(len(p.vertices) - 2 for p in me.polygons)))
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.hide_render = False
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, FILE + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=False, export_tangents=False, export_animations=False, export_materials='NONE')
    finish()


def finish():
    """the last coat, from what was baked: can be run again alone (argument `coat`, with STATIONS_TMP set)"""
    f = np.load(os.path.join(TMP, 'facts.npz'))
    c = np.asarray(Image.open(os.path.join(TMP, FILE + '_color.png')).convert('RGB'), float) / 255
    at, to = (f['at'] - .5) / .2, f['to'] * 2 - 1
    who = np.round(f['is_'][..., 0] * 16).astype(int)
    kind = np.round(f['is_'][..., 1] * 64).astype(int) - 1
    N = np.stack([to[..., 0], to[..., 2], -to[..., 1]], -1)
    out, glass = weather(c, at[..., 0], at[..., 2], -at[..., 1], N, who, kind)
    out = np.where((who == 0)[..., None], .12, out)
    rgba = np.dstack([out, np.where(glass, 0., 1.)])          # see-through means: this burns
    Image.fromarray((rgba * 255).round().astype('uint8')).save(os.path.join(OUT, FILE + '.png'))


# ------------------------------------------------------------ what lies on the ground round them

def ground():
    """one picture of 3.2 x 2.0 m for each station, two beside each other, and one of 4.0 x 2.0 m for the long hearth below them: its shade, and what
    the work spills. 80 dots to the metre like the earth. Stations.CELLS says where each one is"""
    h, dots = 160, 80
    sheet = np.zeros((h * 4, 512, 4))

    class Bit:
        def __init__(self, n, w=256):
            self.n, self.w = n, w
            self.X, self.Z = np.meshgrid((np.arange(w) + .5) / dots - w / dots / 2, (np.arange(h) + .5) / dots - 1.0)
            self.soft = ss(.0, .16, np.minimum(w / dots / 2 - np.abs(self.X), 1.0 - np.abs(self.Z)))      # nothing may be cut off at the border of the picture
            self.c, self.a = np.broadcast_to(hexed('120C08'), (h, w, 3)).copy(), np.zeros((h, w))

        def shade(self, d, deep, wide):
            self.a = np.maximum(self.a, deep * np.clip(1 - d / wide, 0, 1) ** 1.6)

        def over(self, col, k):
            k = np.clip(k, 0, 1) * self.soft
            a = k + self.a * (1 - k)
            self.c = (np.asarray(col) * k[..., None] + self.c * (self.a * (1 - k))[..., None]) / np.maximum(a, 1e-6)[..., None]
            self.a = a

        def box(self, x0, x1, z0, z1):
            return np.hypot(np.maximum(np.maximum(x0 - self.X, self.X - x1), 0), np.maximum(np.maximum(z0 - self.Z, self.Z - z1), 0))

        def crumbs(self, n, spot, col, size, seed, k=.95):
            """chips, straws, coals: little strokes, `spot(rng)` says where"""
            r = np.random.default_rng(seed)
            for _ in range(n):
                x, z = spot(r)
                t, l, b = r.uniform(0, math.pi), size[0] * r.uniform(.5, 1.3), size[1] * r.uniform(.7, 1.2)
                u, v = (self.X - x) * math.cos(t) + (self.Z - z) * math.sin(t), -(self.X - x) * math.sin(t) + (self.Z - z) * math.cos(t)
                q = col[r.integers(len(col))]
                self.over(np.broadcast_to(hexed(q) * r.uniform(.75, 1.1), (h, self.w, 3)), k * ((np.abs(u) < l) & (np.abs(v) < b)))

        def done(self, turned=False):                         # turned: painted with z growing towards the cook, see shapes.turn_round
            i, j = self.n // 2, self.n % 2
            sheet[i * h:(i + 1) * h, j * 256:j * 256 + self.w] = np.dstack([self.c, self.a * self.soft])[::-1 if turned else 1]

    def hearth(b, half, stove, step, chips):
        """ash and coals before the fire hole"""
        X, Z = b.X, b.Z
        n1, n2 = blots(X, Z, .22, 61), blots(X, Z, .07, 62)
        ring = np.abs(np.hypot(X - stove[0], Z - stove[1]) - .33) - .10
        b.shade(np.minimum(b.box(-half[0] - .02, half[0] + .02, -half[1] - .08, half[1] + .02), np.minimum(ring, np.hypot(X - step[0], Z - step[1]) - .28)) + .04 * n1, .72, .30)
        ash = np.exp(-(((X - stove[0] - .02) / .22) ** 2 + ((Z - stove[1] - .44) / .20) ** 2)) + .45 * n1 + .25 * n2
        b.over(np.broadcast_to(hexed('5E574E'), (h, b.w, 3)) * (.6 + 1.2 * grey(lay('ground_mud-dark', X, Z, .9)))[..., None], .75 * ss(.35, .8, ash))
        b.crumbs(20, lambda r: (r.normal(stove[0] + .04, .15), r.normal(stove[1] + .44, .10)), ['0E0A08', '17110D', '241A14'], (.016, .011), 7)
        b.crumbs(16, lambda r: (r.normal(chips, .22), r.normal(half[1] + .22, .07)), ['6E5230', '4E3A26'], (.024, .007), 8)
        b.done(True)

    b = Bit(0)                                                # the stump: chips and bark
    X, Z, box = b.X, b.Z, b.box
    n1, n2 = blots(X, Z, .22, 61), blots(X, Z, .07, 62)
    b.shade(box(-.99, 1.03, -.43, .41) + .05 * n1, .74, .34)
    b.crumbs(34, lambda r: (r.normal(.15, .70), r.choice([-.71, .69]) + r.normal(0, .10)), ['8A6A40', '6E5230', '9A7A4C'], (.022, .009), 5)
    b.done(True)
    b = Bit(1)                                                # the trough: flour, most of it under the open end and where the cook stands
    b.shade(box(-.62, .98, -.20, .20) + .06 * n1, .62, .42)
    for x, z in ((-.62, -.31), (-.65, .31), (.93, -.30), (.90, .31)):
        b.shade(np.hypot(X - x, Z - z), .80, .13)
    fl = np.clip(lay('food_flour-close', X, Z, .7) * np.array([.74, .71, .66]), 0, 1)
    k = 1.15 * np.exp(-(((X - .80) / .42) ** 2 + ((Z + .40) / .26) ** 2)) + .62 * np.exp(-(((X - .05) / .60) ** 2 + ((Z + .52) / .17) ** 2)) + .75 * np.exp(-(((X - 1.12) / .16) ** 2 + ((Z - .05) / .30) ** 2))
    n3 = np.random.default_rng(77).uniform(-1, 1, X.shape)      # dust is single dots at its edge
    k = np.floor(np.clip(ss(.28, 1.25, k + .62 * n1 + .40 * n2 + .30 * n3), 0, 1) * 5 + .5) / 5
    b.over(fl, .66 * k)
    b.done()
    hearth(Bit(2), (.72, .36), (-1.16, -.06), (1.02, .03), -.36)      # under the stone hearth with the pans. It was the clay one's too, as long as that was short
    hearth(Bit(6, 320), (shapes.HW, shapes.HD), shapes.STOVE, shapes.STEP, shapes.NICHES[0])
    b = Bit(3)                                                # the wagon: the ruts it came in by, straw from its roof
    b.shade(box(-.66, .66, -.28, .56) + .05 * n1, .60, .46)
    for z in (-.435, .73):
        d = np.abs(Z - z - .012 * np.sin(X * 5) - .02 * n1)
        run = ss(-1.5, -.9, X) * (X < -.20)
        b.over(np.broadcast_to(hexed('17100A'), (h, b.w, 3)), .62 * ss(.050, .022, d) * run)
        b.shade(np.hypot((X + .33) / 1.6, Z - z), .85, .16)
    for z in (-.31, .59):
        b.shade(np.hypot(X - .675, Z - z), .80, .12)
    b.crumbs(46, lambda r: (r.uniform(-1.1, 1.1), r.choice([-.66, .88]) + r.normal(0, .10)), ['8E6C36', 'A07C42', '6A4E28'], (.034, .0065), 9)
    b.done()
    b = Bit(4)
    b.shade(np.hypot(X, Z), .75, .22)
    b.done()
    Image.fromarray((np.clip(sheet, 0, 1) * 255).round().astype('uint8')).save(os.path.join(OUT, 'ground.png'))


if __name__ == '__main__':
    if sys.argv[1] == 'coat':
        finish()
        if not NEW:
            ground()
    else:
        main(sys.argv[1])
        if not NEW:
            ground()
