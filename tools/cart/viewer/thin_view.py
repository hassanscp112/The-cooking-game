"""The thin cart with its four lanterns in one file for the viewer.   python thin_view.py CART_PHONE.glb KIT_PHONE.glb OUT.glb"""
import sys

import bpy

cart, kit, out = sys.argv[1:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=cart)
slots = {o.name: o.matrix_world.translation.copy() for o in bpy.data.objects if o.name.startswith('Slot_')}
have = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=kit)
for o in set(bpy.data.objects) - have:
    if o.name.startswith('Lantern_'):
        o.parent = None
        o.location = slots['Slot_' + o.name.split('.')[0]]
    else:
        bpy.data.objects.remove(o)
for o in list(bpy.data.objects):
    if o.type != 'MESH':
        for c in o.children:
            c.parent = None
        bpy.data.objects.remove(o)
print(sorted(o.name for o in bpy.data.objects))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True)
