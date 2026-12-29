"""Makes the phone cart: light shapes, one shared material for the cart and one
for the kit, painted straight from the finished full cart.
   python phone.py STAGE_DIR OUT_DIR [--res 2048] [--quick]
Writes cart_phone.glb, kit_phone.glb and cart_far.glb (one single piece for
when the cart stands far away)."""
import argparse
import json
import math
import os
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage
import config
import phone_mesh
import glbpics
import scene as S

ap = argparse.ArgumentParser()
ap.add_argument('stage')
ap.add_argument('out')
ap.add_argument('--res', type=int, default=2048)
ap.add_argument('--quick', action='store_true', help='shapes only, no pictures')
ap.add_argument('--cart', default='wide', help='wide, thin or slim, see config.py')
ap.add_argument('--roof', default='', help='the roof the full cart was painted with, if it is not the one in config.py')
a = ap.parse_args()
config.use(a.cart)
if a.roof:
    phone_mesh.C['roof'] = a.roof
a.stage, a.out = os.path.abspath(a.stage), os.path.abspath(a.out)
os.makedirs(a.out, exist_ok=True)
t0 = time.time()
say = lambda *q: print(f'[{time.time() - t0:.0f}s]', *q, flush=True)

# fixed parts of the cart travel as three pieces; everything that comes off stays separate
MERGE = {
    'Cart_Body': ('Body_', 'Panel_', 'Undercarriage', 'Guard_', 'Push_'),
    'Cart_Counter': ('Counter_Frame', 'Post_'),
    'Cart_Roof': ('Roof_', 'Canopy_', 'Finial_'),
    'Wheel_Chocks': ('Wheel_Chock',),
}
if a.cart != 'wide':                    # it travels: roof, posts and shafts can move by themselves
    MERGE = {'Cart_Body': ('Body_', 'Panel_', 'Undercarriage', 'Guard_'), 'Cart_Counter': ('Counter_Frame',), 'Cart_Posts': ('Post_',), 'Cart_Shafts': ('Push_',),
             'Cart_Roof': ('Roof_', 'Canopy_'), 'Cart_Flags': ('Finial_',), 'Wheel_Chocks': MERGE['Wheel_Chocks']}
AT = {'Cart_Flags': (0, 0, phone_mesh.C['ridge_z']), 'Cart_Shafts': (-phone_mesh.C['body_x'], 0, .70), 'Cart_Roof': (0, 0, phone_mesh.C['post_top']), 'Cart_Posts': (0, 0, phone_mesh.C['counter_h'])} if a.cart != 'wide' else {}      # the point each turns or slides from
TWINS = {'Lantern_2': 'Lantern_1', 'Lantern_3': 'Lantern_1', 'Lantern_4': 'Lantern_1'}   # same shape, same paint
# how sharp each piece is painted; faces are weighed again by where they look
SHARP = {'Counter_Top': 1.75, 'Counter_Frame': 1.55, 'Post_': 1.15, 'Panel_': 1.35, 'Canopy_Top': .80, 'Canopy_Valance': .95, 'Canopy_Edge': 1.0, 'Canopy_Rods': .7, 'Roof_Frame': .62, 'Finial': .9,
         'Undercarriage': .45, 'Body_Floor': .6, 'Body_Frame': .8, 'Guard_': 1.0, 'Push_': 1.0, 'Drawer': 1.1, 'Wheel_Chock': .7, 'Wheel_': 1.2,
         'Cauldron_Soup': 2.0, 'Cutting': 1.3, 'Kitchen': 1.4, 'Bread_Loaf': 1.35, 'Soup_Bowl_1': .9, 'Shop_Sign': 1.3, 'Stove_Fire': .7, 'Firewood': .7, 'Water': .75, 'Herb': .9, 'Garlic': .95, 'Lantern': 1.1}


def weight(name, n, mat):
    w = next((v for k, v in SHARP.items() if name.startswith(k)), 1.0)
    if name.startswith(('Counter_Top', 'Counter_Frame')):
        w *= 1 if n[2] > .7 else .62 if n[2] > -.5 else .26
    elif name == 'Stove':
        w *= 1.15 if n[2] > .7 else 1 if mat == 'mortar' else .6
    elif name.startswith('Panel_'):
        out = {'Panel_Front': -n[1], 'Panel_Back': n[1], 'Panel_End_Left': -n[0], 'Panel_End_Right': n[0]}[name]
        w *= 1 if out > .7 else .35
    elif name in ('Body_Frame', 'Body_Floor') and n[2] < -.7:
        w *= .5
    return w


# ------------------------------------------------------------- light shapes
sc = S.reset()
parts, wheels, kp, slots = phone_mesh.build()
json.dump({n: list(map(float, p)) for n, p in slots.items()}, open(os.path.join(a.out, 'slots.json'), 'w'), indent=1)
kinds = {m for p in parts + kp + [w[0] for w in wheels] for m in p.M}
plain = {m: bpy.data.materials.new('kind_' + m) for m in kinds}
low, home = {}, {}
for p in parts + kp:
    if p.name in TWINS:
        continue
    low[p.name] = p.build(plain)
    home[p.name] = Vector(p.pivot)
for w in wheels:
    if w[0].name not in low:
        low[w[0].name] = w[0].build(plain)
        home[w[0].name] = Vector((0, 0, 0))
for o in low.values():
    sc.collection.objects.link(o)
count = lambda obs: sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)
base_names = {p.name for p in parts} | {w[0].name for w in wheels}


def dirs(n):
    i = np.arange(n) + .5
    ph, th = np.arccos(1 - 2 * i / n), math.pi * (1 + 5 ** .5) * i
    return np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], 1)


D = dirs(64)


def cull(obs, solo):
    """Drops faces nobody can ever see: every line of sight from them ends in wood."""
    V, F = [], []
    for o in obs:
        b = len(V)
        V += [v.co + o.location for v in o.data.vertices]
        F += [[b + k for k in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(V, F, epsilon=0)
    rng = np.random.default_rng(1)
    gone = 0
    for o in obs:
        me = o.data
        kill = []
        for p in me.polygons:
            vs = [np.array(me.vertices[k].co + o.location) for k in p.vertices]
            n = np.array(p.normal)
            c = sum(vs) / len(vs)
            pts = [c] + [c + (v - c) * .93 for v in vs] + [c + (v - c) * .5 for v in vs]
            if p.area > .02:
                for _ in range(24):
                    w = rng.dirichlet(np.ones(len(vs)))
                    pts.append(sum(x * y for x, y in zip(w, vs)))
            seen = False
            DD = D[D @ n > .08]
            for q in pts:
                q = Vector(q + n * .0012)
                for d in DD:
                    hit, hn, _, dist = tree.ray_cast(q, Vector(d))
                    if hit is None or (hn.dot(Vector(d)) < 0 and dist > .012):
                        seen = True
                        break
                if seen:
                    break
            if not seen:
                kill.append(p.index)
        if kill:
            import bmesh
            bm = bmesh.new()
            bm.from_mesh(me)
            bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[k] for k in kill], context='FACES')
            bm.to_mesh(me)
            bm.free()
            gone += len(kill)
    return gone


say('light shapes: cart', count(low[n] for n in base_names), 'kit', count(o for n, o in low.items() if n not in base_names))
fixed = [low[n] for n in low if any(n.startswith(v) for k in MERGE if k != 'Wheel_Chocks' for v in MERGE[k]) and n in base_names]
cull(fixed, False)
for n, o in low.items():
    if o not in fixed:
        cull([o], True)
inst = lambda names: sum(count([low[TWINS.get(n, n)]]) for n in names)
W4 = [w[0].name for w in wheels]
say('after removing hidden faces: cart', inst([p.name for p in parts] + W4), 'kit', inst([p.name for p in kp]))


# ------------------------------------------------------------------ layout
def layout(obs, res):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        u = o.data.uv_layers.new(name='Atlas')
        o.data.uv_layers.active = u
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0, area_weight=0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode='OBJECT')
    for o in obs:                         # scale each patch by how closely people look at it
        me = o.data
        uv = np.empty(len(me.loops) * 2, dtype=np.float32)
        me.uv_layers['Atlas'].data.foreach_get('uv', uv)
        uv = uv.reshape(-1, 2)
        par = list(range(len(me.polygons)))
        def root(i):
            while par[i] != i:
                par[i] = par[par[i]]
                i = par[i]
            return i
        at = {}
        for p in me.polygons:
            for l in p.loop_indices:
                k = (me.loops[l].vertex_index, round(float(uv[l][0]), 5), round(float(uv[l][1]), 5))
                if k in at:
                    par[root(p.index)] = root(at[k])
                else:
                    at[k] = p.index
        w = {}
        for p in me.polygons:
            r = root(p.index)
            q = w.setdefault(r, [0, 0])
            q[0] += p.area * weight(o.name, p.normal, me.materials[p.material_index].name[5:])
            q[1] += p.area
        for p in me.polygons:
            s_, ar = w[root(p.index)]
            for l in p.loop_indices:
                uv[l] *= s_ / max(ar, 1e-12)
        me.uv_layers['Atlas'].data.foreach_set('uv', uv.ravel())
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(udim_source='CLOSEST_UDIM', rotate=True, rotate_method='CARDINAL', scale=True, margin_method='FRACTION', margin=2.2 / res, shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT')


SETS = {'Phone_Cart': [o for n, o in low.items() if n in base_names], 'Phone_Kit': [o for n, o in low.items() if n not in base_names]}
SETS = {k: v for k, v in SETS.items() if v}
for k, obs in SETS.items():
    layout(obs, a.res)
    say(k, 'laid out')

# ------------------------------------------------------------- full cart in
full = {}
for b in [os.path.join(a.stage, f'stage_{g}.blend') for g in ('Body', 'Counter', 'Kit', 'Roof', 'Stove', 'Wheels') if a.cart == 'wide' or g not in ('Kit', 'Stove')]:   # by name: a leftover file with an old layout would mix up the paint
    if a.quick and not os.path.exists(b):
        continue
    with bpy.data.libraries.load(b) as (f, t):
        t.objects = list(f.objects)
    for o in t.objects:
        if o and o.type == 'MESH' and not any(m and m.name.startswith('paint_') for m in o.data.materials):
            full[o.name.split('.')[0]] = o
for i in bpy.data.images:
    if i.filepath:
        i.filepath = os.path.join(a.stage, os.path.basename(i.filepath.replace('\\', '/')))
for w in wheels:                          # wheels are painted once, lying at the origin
    if w[1] in full:
        full[w[0].name] = full[w[1]]


def source_mode(what):
    for m in bpy.data.materials:
        if not m.name.startswith('Cart_') or not m.use_nodes:
            continue
        t = m.node_tree
        out = next(n for n in t.nodes if n.type == 'OUTPUT_MATERIAL')
        pr = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED')
        if what == 'normal':
            t.links.new(pr.outputs[0], out.inputs[0])
            continue
        e = t.nodes.get('Pass') or t.nodes.new('ShaderNodeEmission')
        e.name = 'Pass'
        tag = '_color' if what == 'color' else '_orm'
        im = next(n for n in t.nodes if n.type == 'TEX_IMAGE' and tag in n.image.name)
        if what == 'mask':
            for l in list(e.inputs[0].links):
                t.links.remove(l)
            e.inputs[0].default_value = (1, 1, 1, 1)
        else:
            t.links.new(im.outputs[0], e.inputs[0])
        t.links.new(e.outputs[0], out.inputs[0])


def paint(key, obs):
    """Every piece is moved to a spot of its own next to its full twin, then all are painted in one go."""
    res = a.res
    near, got = np.zeros((res, res), bool), {}
    for reach, some in ((.0095, [o for o in obs if o.name.startswith(CLOSE)]), (.0125, [o for o in obs if not o.name.startswith(CLOSE)])):
        if some:
            near |= touch_up(key, some, res, reach, got)
    say(key, 'painted share of the picture %.2f' % near.mean())
    for what, px in got.items():
        r = px.shape[0]
        ok = near if r == res else near.reshape(r, res // r, r, res // r).all((1, 3))
        # anything the full cart did not cover takes the nearest painted spot, which also makes the margins
        ix = ndimage.distance_transform_edt(~ok, return_distances=False, return_indices=True)
        px[..., :3] = px[ix[0], ix[1], :3]
        px[..., 3] = 1
        if what == 'normal':
            v = px[..., :3] * 2 - 1
            v /= np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-6)
            px[..., :3] = v * .5 + .5
        img = bpy.data.images.new(f'{key}_{what}', r, r, alpha=True)
        img.colorspace_settings.name = 'sRGB' if what == 'color' else 'Non-Color'
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = os.path.join(a.out, f'{key}_{what}.png')
        img.file_format = 'PNG'
        img.save()


CLOSE = ('Cauldron', 'Copper', 'Ladle', 'Skillet', 'Skimmer', 'Soup_Bowl', 'Clay_Jug', 'Mortar', 'Pestle', 'Kitchen', 'Bread_Loaf', 'Garlic', 'Herb', 'Lantern', 'Cutting')


def touch_up(key, obs, res, reach, got):
    L, H = [], []
    for i, o in enumerate(obs):
        spot = Vector((i % 8 * 9, i // 8 * 9, 0))
        f = full[o.name]
        h = bpy.data.objects.new('H', f.data.copy())
        l = bpy.data.objects.new('L', o.data.copy())
        for q in (h, l):
            sc.collection.objects.link(q)
            q.location = spot
        L.append(l); H.append(h)
    joined = []
    for grp in (H, L):
        bpy.ops.object.select_all(action='DESELECT')
        for q in grp:
            q.select_set(True)
        bpy.context.view_layer.objects.active = grp[0]
        bpy.ops.object.join()
        joined.append(bpy.context.view_layer.objects.active)
    hi, lo = joined
    lo.data.materials.clear()
    m = bpy.data.materials.new('Target')
    m.use_nodes = True
    tn = m.node_tree.nodes.new('ShaderNodeTexImage')
    m.node_tree.nodes.active = tn
    lo.data.materials.append(m)
    lo.data.polygons.foreach_set('material_index', np.zeros(len(lo.data.polygons), dtype=np.int32))
    lo.data.uv_layers.active = lo.data.uv_layers['Atlas']
    for o in list(sc.objects):
        o.hide_render = o not in (hi, lo)
    sc.render.engine = 'CYCLES'
    sc.cycles.use_denoising = False
    b = sc.render.bake
    b.use_selected_to_active, b.cage_extrusion, b.max_ray_distance, b.margin, b.use_clear = True, reach, reach + .022, 0, True
    bpy.ops.object.select_all(action='DESELECT')
    hi.select_set(True); lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    near = None
    for what, r, spp in (('mask', res, 1), ('color', res, 6), ('orm', res // 2, 4), ('normal', res // 2, 4)):
        img = bpy.data.images.new(f'{key}_{what}', r, r, alpha=True, float_buffer=what == 'mask')
        img.colorspace_settings.name = 'sRGB' if what == 'color' else 'Non-Color'
        img.generated_color = (0, 0, 0, 0)
        tn.image = img
        source_mode(what)
        sc.cycles.samples = spp
        if what == 'normal':
            bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
        else:
            bpy.ops.object.bake(type='EMIT')
        px = np.empty(r * r * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(r, r, 4)
        bpy.data.images.remove(img)
        if what == 'mask':
            near = px[..., 0] > .99
            continue
        ok = near if r == res else near.reshape(r, res // r, r, res // r).any((1, 3))
        if what not in got:
            got[what] = np.zeros_like(px)
        got[what][ok] = px[ok]
        say(key, what, 'painted')
    for q in (hi, lo):
        bpy.data.objects.remove(q, do_unlink=True)
    return near


import bake
if not a.quick:
    for k, obs in SETS.items():
        paint(k, obs)
for o in set(full.values()):
    bpy.data.objects.remove(o)

# ----------------------------------------------------------------- game files
GL = {'kind_' + k for k in bake.GLOW}
for k, obs in SETS.items():
    for o in obs:
        me = o.data
        ids = np.empty(len(me.polygons), dtype=np.int32)
        me.polygons.foreach_get('material_index', ids)
        glow = np.array([m.name in GL for m in me.materials])[ids]
        me.materials.clear()
        order = [g for g in (False, True) if (glow == g).any()]
        for g in order:
            me.materials.append(bake.finished(k, a.out, g) if not a.quick else bpy.data.materials.get(k) or bpy.data.materials.new(k))
        me.polygons.foreach_set('material_index', np.array([order.index(bool(g)) for g in glow], dtype=np.int32))
        me.uv_layers.remove(me.uv_layers['Grain'])
        me.attributes.remove(me.attributes['aux'])
        o.data.update()


def join(name, obs, at):
    """Copies of obs as one piece, pivot at `at`."""
    c = []
    for o, m in obs:
        d = bpy.data.objects.new(name, o.data.copy())
        d.data.transform(Matrix.Translation(-at) @ m)
        sc.collection.objects.link(d)
        c.append(d)
    bpy.ops.object.select_all(action='DESELECT')
    for d in c:
        d.select_set(True)
    bpy.context.view_layer.objects.active = c[0]
    if len(c) > 1:
        bpy.ops.object.join()
    c[0].name = c[0].data.name = name
    c[0].location = at
    return c[0]


def empty(name, at=(0, 0, 0), par=None):
    e = bpy.data.objects.new(name, None)
    e.location = at
    sc.collection.objects.link(e)
    e.parent = par
    return e


root = {'Base': empty('Cart_Base'), 'Kit': empty('Cart_Kit')}
place = {n: Matrix.Translation(home[n]) for n in low}
cart, kit, used = [], [], set()
for k, pre in MERGE.items():
    ns = [n for n in low if n in base_names and n.startswith(pre)]
    used |= set(ns)
    cart.append(join(k, [(low[n], place[n]) for n in ns], Vector(AT.get(k, (0, 0, 0))) if k != 'Wheel_Chocks' else sum((home[n] for n in ns), Vector()) / len(ns)))
for w in wheels:
    o = bpy.data.objects.new(w[1], low[w[0].name].data)
    o.location, o.rotation_euler = w[2], (0, 0, w[3])
    sc.collection.objects.link(o)
    cart.append(o)
    used.add(w[0].name)
for n, o in low.items():
    if n not in used:
        o.location = home[n]
        (cart if n in base_names else kit).append(o)
for p in kp:
    if p.name in TWINS:
        o = bpy.data.objects.new(p.name, low[TWINS[p.name]].data)
        o.location = tuple(p.pivot)
        sc.collection.objects.link(o)
        kit.append(o)
for o in low.values():
    if o.name in used:
        sc.collection.objects.unlink(o)
bpy.context.view_layer.update()

# far away: the whole laid table as a single piece, without what nobody can make out from there
FAR_OFF = {'Counter_Top_Right', 'Kitchen_Knife', 'Pestle', 'Water_Bucket', 'Soup_Bowl_1', 'Soup_Bowl_2', 'Soup_Bowl_3', 'Skimmer', 'Cauldron_Soup'}
far = join('Cart_Far', [(o, o.matrix_world.copy()) for o in cart + kit if o.name not in FAR_OFF], Vector((0, 0, 0)))
bpy.ops.object.select_all(action='DESELECT')
far.select_set(True)
bpy.context.view_layer.objects.active = far
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.separate(type='LOOSE')
bpy.ops.object.mode_set(mode='OBJECT')
bits, sizes = [], []
for o in list(bpy.context.selected_objects):      # small things go, round things lose sides, boards stay as they are
    me = o.data
    co = np.array([v.co for v in me.vertices])
    size = np.linalg.norm(co.max(0) - co.min(0))
    mid = (co.max(0) + co.min(0)) / 2
    under = mid[2] > 2.25 and size < 1.7 and abs(mid[1]) < .9          # rafters inside the roof
    if size < .17 or (under and mid[2] < 2.95):
        bpy.data.objects.remove(o)
        continue
    bpy.context.view_layer.objects.active = o
    use = {}
    for p in o.data.polygons:
        for k in p.edge_keys:
            use[k] = use.get(k, 0) + 1
    shut = sum(v != 2 for v in use.values()) < 3
    if shut or size < 2:                   # cloth stays as it is, so its two sides keep matching
        flat = o.modifiers.new('f', 'DECIMATE')
        flat.decimate_type, flat.angle_limit, flat.delimit = 'DISSOLVE', math.radians(7), {'UV'}
        bpy.ops.object.modifier_apply(modifier='f')
    n = count([o])
    if n > 40 and shut:
        md = o.modifiers.new('d', 'DECIMATE')
        md.ratio = .5 if n > 600 else .45 if size > .5 else .3
        bpy.ops.object.modifier_apply(modifier='d')
    sizes.append((count([o]), n, round(float(size), 2), [round(float(x), 2) for x in mid]))
    bits.append(o)
bpy.ops.object.select_all(action='DESELECT')
for o in bits:
    o.select_set(True)
bpy.context.view_layer.objects.active = bits[0]
bpy.ops.object.join()
far = bits[0]
if a.quick:
    print(sorted(sizes, key=lambda q: -q[0])[:40], len(sizes))
far.name = far.data.name = 'Cart_Far'
slot = [empty(n, p, root['Base']) for n, p in slots.items()]
for o in cart:
    o.parent = root['Base']
for o in kit:
    o.parent = root['Kit']


def export(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_image_format='JPEG', export_jpeg_quality=90, export_image_quality=90,
                              export_yup=True, export_apply=False, export_extras=False, export_tangents=False, export_animations=False, export_materials='EXPORT')
    if not a.quick and not path.endswith('far.glb'):
        glbpics.sharpen_colours(path, {f'{k}_color': os.path.join(a.out, f'{k}_color.png') for k in SETS})
    say(os.path.basename(path), round(os.path.getsize(path) / 1e6, 2), 'MB,', count([o for o in objs if o.type == 'MESH']), 'triangles,', sum(len(o.data.materials) for o in objs if o.type == 'MESH'), 'draws')


export(os.path.join(a.out, 'cart_phone.glb'), cart + slot + [root['Base']])
if kit:
    export(os.path.join(a.out, 'kit_phone.glb'), kit + [root['Kit']])
    export(os.path.join(a.out, 'phone_all.glb'), cart + kit + slot + list(root.values()))
if not a.quick:
    for i in bpy.data.images:              # the far piece gets small pictures
        if i.name.startswith('Phone_') and i.filepath:
            i.scale(512 if '_color' in i.name else 256, 512 if '_color' in i.name else 256)
export(os.path.join(a.out, 'cart_far.glb'), [far])
