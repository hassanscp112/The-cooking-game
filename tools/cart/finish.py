"""Gathers the painted stages into one tidy .blend and writes the game files.
   python finish.py STAGE_DIR OUT_DIR [--web WEB_DIR]"""
import argparse
import glob
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import scene as S
import glbpics

ap = argparse.ArgumentParser()
ap.add_argument('stage')
ap.add_argument('out')
ap.add_argument('--web', default='')
ap.add_argument('--webres', type=int, default=2048)
a = ap.parse_args()
a.stage, a.out = os.path.abspath(a.stage), os.path.abspath(a.out)
os.makedirs(a.out, exist_ok=True)

SETS = {        # how the kit is sorted, for people who open the file
    'Stove and pots': ('Stove', 'Cauldron', 'Copper', 'Ladle'),
    'Prep': ('Cutting', 'Kitchen', 'Mortar', 'Pestle', 'Spice'),
    'Serving': ('Bread', 'Soup_Bowl', 'Clay_Jug'),
    'Hanging': ('Hanging', 'Skillet', 'Skimmer', 'Garlic', 'Herb', 'Lantern'),
    'Sign': ('Shop_Sign',),
    'Storage': ('Firewood', 'Water_Bucket'),
}
sc = S.reset()
sc.unit_settings.system = 'METRIC'
mats, got = {}, {}
for b in [os.path.join(a.stage, f'stage_{g}.blend') for g in ('Body', 'Counter', 'Kit', 'Roof', 'Stove', 'Wheels')]:   # by name: a leftover file with an old layout would mix up the paint
    with bpy.data.libraries.load(b) as (f, t):
        t.objects = list(f.objects)
    for o in t.objects:
        if o is None or o.type != 'MESH':
            continue
        if any(m and m.name.startswith('paint_') for m in o.data.materials):
            me = o.data
            bpy.data.objects.remove(o)
            if not me.users:
                bpy.data.meshes.remove(me)
            continue
        got[o.name.split('.')[0]] = o
for i in bpy.data.images:
    if i.filepath:
        i.filepath = os.path.join(a.stage, os.path.basename(i.filepath.replace('\\', '/')))
for m in list(bpy.data.materials):          # one copy of each material
    base = m.name.split('.')[0]
    if base != m.name and base in bpy.data.materials:
        m.user_remap(bpy.data.materials[base])
print(len(got), 'parts')

def coll(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in [x.name for x in (parent or sc.collection).children]:
        (parent or sc.collection).children.link(c)
    return c

cb, ck, cs = coll('Cart'), coll('Kit'), coll('Slots')
root = {}
for nm, c in (('Cart_Base', cb), ('Cart_Kit', ck)):
    e = bpy.data.objects.new(nm, None)
    e.empty_display_size = .2
    c.objects.link(e)
    root[nm] = e
for n, o in got.items():
    o.name = n
    o.data.name = o.data.name.split('.')[0] if o.data.users > 1 else n
    if o.get('group') == 'Kit':
        s = next((k for k, v in SETS.items() if n.startswith(v)), 'Other')
        coll(s, ck).objects.link(o)
        o.parent = root['Cart_Kit']
        o['set'] = s
    else:
        cb.objects.link(o)
        o.parent = root['Cart_Base']
slots = json.load(open(os.path.join(a.stage, 'slots.json')))
for n, p in slots.items():
    e = bpy.data.objects.new(n, None)
    e.empty_display_type = 'ARROWS'
    e.empty_display_size = .06
    e.location = p
    cs.objects.link(e)
    e.parent = root['Cart_Base']
# the stove stands in the right bay, so its loose top waits hidden
got['Counter_Top_Right'].hide_set(True)
got['Counter_Top_Right'].hide_render = True
tris = lambda obs: sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)
base = [o for o in got.values() if o.get('group') != 'Kit']
kit = [o for o in got.values() if o.get('group') == 'Kit']
print('triangles: cart', tris(base), 'kit', tris(kit))


def export(path, objs, q=93):
    bpy.ops.object.select_all(action='DESELECT')
    hid = [o for o in objs if o.hide_get()]
    for o in hid:
        o.hide_set(False)
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_image_format='JPEG', export_jpeg_quality=q, export_image_quality=q,
                              export_yup=True, export_apply=False, export_extras=True, export_tangents=False, export_animations=False, export_materials='EXPORT')
    for o in hid:
        o.hide_set(True)
    if not a.web:
        glbpics.sharpen_colours(path, {os.path.basename(f)[:-4]: f for f in glob.glob(os.path.join(a.stage, '*_color.png'))}, q)
    print(os.path.basename(path), round(os.path.getsize(path) / 1e6, 1), 'MB')


empt = [o for o in cs.objects]
if a.web:
    os.makedirs(a.web, exist_ok=True)
    keep = {}
    for i in bpy.data.images:
        if not i.filepath:
            continue
        i.reload()
        lim = a.webres if '_color' in i.name else a.webres // 2
        keep[i.name] = i.filepath
        if i.size[0] > lim:
            i.scale(lim, lim)
    export(os.path.join(a.web, 'cart.glb'), base + kit + empt + list(root.values()), 86)
else:
    export(os.path.join(a.out, 'cart_base.glb'), base + empt + [root['Cart_Base']])
    export(os.path.join(a.out, 'cart_kit.glb'), kit + [root['Cart_Kit']])
    S.light(sc)
    for o in list(sc.collection.objects):
        if o.name.startswith(('L', 'Floor')):
            sc.collection.objects.unlink(o)
            coll('Preview light').objects.link(o)
    tx = os.path.join(a.out, 'textures')
    os.makedirs(tx, exist_ok=True)
    sc.render.image_settings.file_format = 'JPEG'
    sc.render.image_settings.quality = 94
    sc.view_settings.view_transform = 'Standard'
    from PIL import Image
    for i in bpy.data.images:
        if not i.filepath or not i.users:
            continue
        f = os.path.join(tx, os.path.basename(i.filepath).replace('.png', '.jpg'))
        Image.open(i.filepath).convert('RGB').save(f, quality=94, subsampling=0)
        i.filepath = f
    for m in list(bpy.data.materials):
        if not m.users:
            bpy.data.materials.remove(m)
    for i in list(bpy.data.images):
        if not i.users or not i.filepath:
            bpy.data.images.remove(i)
    cam = bpy.data.objects.new('Camera', bpy.data.cameras.new('Camera'))
    coll('Preview light').objects.link(cam)
    from mathutils import Vector
    cam.location = (-3.9, -6.9, 2.2)
    cam.data.lens = 46
    cam.rotation_euler = (Vector((.25, 0, 1.62)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out, 'cart.blend'), compress=True, relative_remap=True)
    print('cart.blend', round(os.path.getsize(os.path.join(a.out, 'cart.blend')) / 1e6, 1), 'MB')
