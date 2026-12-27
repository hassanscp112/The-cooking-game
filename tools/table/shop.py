"""The cart's own workshop (tools/cart: boards, turned pieces, paint from photo scans) for small sets of new things.
A set is a list of cartlib Parts, already as light as the game needs them. They share one picture.
   shop.make(parts, 'game/rice/art/rice', res, TILES)      writes rice.glb and rice.png"""
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'cart'))
import bpy
import numpy as np
from PIL import Image

import bake
import scene as S

SCANS = '/mnt/project-files/cc0/scans/'


def scan_mat(name, scan, size=.35, tint=(1, 1, 1), sat=1., dirt=.55, edge=.0, relief=.6, middle=(0, 0), crop=None):
    """Paint straight from a photo scan that the cart doesn't have (burlap, straw ...), laid on from the nearest side, darker in the corners.
    middle: which place of the picture (0..1) comes to lie on the thing's own middle. crop: only this part of it (left, top, right, bottom, 0..1),
    its edges made to fit each other"""
    m = bpy.data.materials.new('paint_' + name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    N, L = t.nodes.new, t.links.new
    def read(f):
        im = Image.open(f).convert('RGB')
        if crop:
            im = im.crop([int(c * im.size[i % 2]) for i, c in enumerate(crop)]).resize((512, 512), Image.LANCZOS)
            two = Image.new('RGB', (1024, 1024))
            for i, q in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT), im.transpose(Image.FLIP_TOP_BOTTOM), im.transpose(Image.ROTATE_180))):
                two.paste(q, (512 * (i % 2), 512 * (i // 2)))
            return two
        return im.resize((1024, 1024), Image.LANCZOS)
    pic = np.asarray(read(os.path.join(SCANS, scan, 'colour.jpg')), float) / 255
    nm = os.path.join(SCANS, scan, 'normal_gl.jpg')
    if os.path.exists(nm):
        n = np.asarray(read(nm), float) / 127.5 - 1
        l = np.array([-.45, .55, .7]) / np.linalg.norm([-.45, .55, .7])
        d = (n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6) * l).sum(2, keepdims=True)
        pic = pic * (1 - relief + relief * np.clip(.4 + .85 * d, .3, 1.3))
    g = pic.mean(2, keepdims=True)
    pic = np.clip((g + (pic - g) * sat) * np.asarray(tint), 0, 1)
    f = os.path.join(tempfile.mkdtemp(), name + '.png')
    Image.fromarray((pic * 255).astype('uint8')).save(f)
    im = N('ShaderNodeTexImage'); im.image = bpy.data.images.load(f); im.projection = 'BOX'; im.projection_blend = .15
    co, mp = N('ShaderNodeTexCoord'), N('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (1 / size,) * 3
    mp.inputs['Location'].default_value = (middle[0], middle[1], 0)
    L(co.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], im.inputs[0])
    ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = .06
    pw = N('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 1.4
    L(ao.outputs['AO'], pw.inputs[0])
    mx = N('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1
    ra = N('ShaderNodeMapRange'); ra.inputs['To Min'].default_value = 1 - dirt
    L(pw.outputs[0], ra.inputs[0]); L(im.outputs[0], mx.inputs[6]); L(ra.outputs[0], mx.inputs[7])
    em = N('ShaderNodeEmission'); em.name = 'Emit'
    out = N('ShaderNodeOutputMaterial')
    L(mx.outputs[2], em.inputs[0]); L(em.outputs[0], out.inputs[0])
    tg = N('ShaderNodeTexImage'); tg.name = 'Target'
    t.nodes.active = tg
    return m


def make(parts, out, res, tiles, own=None, spread=True, light=1.):
    """own: name -> material of scan_mat, for paints the cart doesn't know"""
    own = own or {}
    out = os.path.abspath(out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sc = bpy.context.scene
    names = {m for p in parts for m in p.M}
    mats = bake.paint_mats([n for n in names if n not in own], tiles=tiles)
    real_mode = bake.mode

    def mode(ms, what, img):
        real_mode({k: v for k, v in ms.items() if k not in own}, what, img)
        for k in own:
            t = own[k].node_tree
            t.nodes['Target'].image = img
            t.nodes.active = t.nodes['Target']
    bake.mode = mode
    mats.update({k: own[k] for k in names if k in own})
    obs = S.place(sc, parts, [], mats)
    tmp = tempfile.mkdtemp()
    name = os.path.basename(out)
    pics = bake.bake_group(name, list(obs.values()), mats, res, tmp, spread, ('color',), (24,))
    a = np.asarray(Image.open(pics['color']).convert('RGB'), float) / 255
    Image.fromarray((np.clip(a * light, 0, 1) * 255).round().astype('uint8')).save(out + '.png')
    for o in obs.values():
        me = o.data
        me.materials.clear()
        for k in ('Grain',):
            me.uv_layers.remove(me.uv_layers[k])
        me.attributes.remove(me.attributes['aux'])
        me.uv_layers['Atlas'].active_render = True
        print('%-16s %5d triangles' % (o.name, sum(len(p.vertices) - 2 for p in me.polygons)))
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs.values():
        o.location = (0, 0, 0)
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out + '.glb', export_format='GLB', use_selection=True, export_yup=True, export_apply=False, export_tangents=False, export_animations=False, export_materials='NONE')
    return obs
