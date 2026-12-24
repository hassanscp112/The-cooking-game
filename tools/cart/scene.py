"""Puts the parts into a Blender scene and takes pictures."""
import math
import sys
import os
import bpy
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

FLAT = dict(oak=(.30, .17, .08), dark=(.13, .075, .04), pale=(.52, .36, .19), ochre=(.60, .36, .08), red=(.36, .05, .035), iron=(.07, .075, .085),
            rod=(.16, .09, .04), thatch=(.42, .31, .13), shake=(.10, .055, .025), canvas=(.10, .20, .24), valance=(.36, .04, .035), red_cloth=(.36, .04, .035), rope=(.45, .33, .18), brass=(.55, .36, .10), leather=(.18, .08, .035))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return bpy.context.scene


def flat_mats(names, clay=None):
    out = {}
    for n in names:
        m = bpy.data.materials.new(n)
        m.use_nodes = True
        b = m.node_tree.nodes['Principled BSDF']
        c = clay or FLAT.get(n, (.4, .4, .4))
        b.inputs['Base Color'].default_value = (*c, 1)
        b.inputs['Roughness'].default_value = .85
        m.diffuse_color = (*c, 1)
        out[n] = m
    return out


def place(scene, parts, wheels, mats, coll=None):
    coll = coll or scene.collection
    obs = {}
    for p in parts:
        ob = p.build(mats)
        coll.objects.link(ob)
        obs[p.name] = ob
    cache = {}
    for (w, nm, loc, rz, spin) in wheels:
        if w.name not in cache:
            cache[w.name] = w.build(mats).data
            cache[w.name].name = w.name
        ob = bpy.data.objects.new(nm, cache[w.name])
        ob['group'] = 'Base'
        ob.location = loc
        ob.rotation_euler = (0, 0, rz)
        coll.objects.link(ob)
        obs[nm] = ob
    return obs


def light(scene, warm=True, floor=(.22, .20, .18), sky=(.55, .62, .72), strength=.55):
    w = bpy.data.worlds.new('W')
    scene.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (*sky, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = strength
    def area(loc, target, size, power, col):
        l = bpy.data.lights.new('L', 'AREA')
        l.size, l.energy, l.color = size, power, col
        o = bpy.data.objects.new('L', l)
        o.location = loc
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        scene.collection.objects.link(o)
    area((-4.5, -6, 6.5), (0, 0, 1), 2.2, 900, (1, .90, .76))
    area((6, -3.5, 3), (0, 0, 1.2), 4, 160, (.70, .82, 1))
    area((2, 7, 5), (0, 0, 1.5), 3, 350, (1, .86, .70))
    me = bpy.data.meshes.new('Floor')
    s = 40
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    o = bpy.data.objects.new('Floor', me)
    m = bpy.data.materials.new('Floor')
    m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*floor, 1)
    m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
    me.materials.append(m)
    scene.collection.objects.link(o)


def shoot(scene, path, eye, look, lens=50, res=(1280, 960), samples=24):
    cam = scene.camera
    if not cam:
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
        scene.collection.objects.link(cam)
        scene.camera = cam
    cam.data.lens = lens
    cam.data.clip_start = .02
    cam.location = eye
    cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler()
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 5
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
