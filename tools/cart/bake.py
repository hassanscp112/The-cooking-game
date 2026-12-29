"""Lays every part out on a few shared pictures and paints them."""
import math
import os
import sys
import time
import bpy
import numpy as np
from config import C, HOLES, LIGHT

HERE = os.path.dirname(os.path.abspath(__file__))
KIND = dict(oak=1, pale=2, dark=3, ochre=4, red=5, iron=6, canvas=7, valance=8, red_cloth=9, rope=10, brick=11, mortar=12, pot=13, soot=14,
            clay=15, copper=16, brass=17, straw=18, bread=19, leather=20, steel=21, bark=22, horn=23, ember=24, soup=25, carrot=26, potato=27,
            blue=28, skim=29, leek=30, herb=31, herb_dry=32, garlic=33, stone=34, jug=35, bowl=36, board=37, salt=38, pepper=39, saffron=40, sign=41, water=42, tool=43, thatch=44, shake=45, rod=46)
GLOW = {'horn', 'ember'}


def compile_osl():
    import _cycles
    oso = os.path.join(bpy.app.tempdir or '/tmp', f'paint_{os.getpid()}.oso')
    osl = oso.replace('.oso', '.osl')                      # the tears come from config.py, so that holes and frayed edges agree
    with open(osl, 'w') as f:
        flat = [x for h in HOLES for x in h]
        f.write(open(os.path.join(HERE, 'paint.osl')).read().replace('#define TEARS 0', f'#define TEARS {len(HOLES)}').replace('#define LIGHT 1.0', f'#define LIGHT {float(LIGHT)}').replace('#define CORNER_X 1.50', f"#define CORNER_X {C['corner_x']:.3f}").replace('#define CORNER_Y .60', f"#define CORNER_Y {C['post_y'] - .03:.3f}").replace('#define LOW_Y .30', f"#define LOW_Y {C['body_y'] * .638:.3f}").replace('#define SHELF point(0, 0, -9)', f"#define SHELF point({C['stud_l'] - .1:.3f}, {C['stud_r'] + .1:.3f}, {C['body_z0'] + .118:.3f})" if C['mid_y'] else '#define SHELF point(0, 0, -9)').replace('/*tears*/ 0', ', '.join(f'{x:.4f}' for x in flat)).replace('T[6]', f'T[{len(flat)}]'))
    if not _cycles.osl_compile(osl, oso):
        raise SystemExit('paint.osl did not compile')
    return open(oso).read()


def paint_mats(names, img=None, tiles=''):
    """Bake materials. Sockets are made by hand, so no OSL helper is needed. `tiles`: folder with photo tiles, see photo/."""
    import hashlib
    code = compile_osl()
    out = {}
    for n in names:
        m = bpy.data.materials.new('paint_' + n)
        m.use_nodes = True
        t = m.node_tree
        t.nodes.clear()
        s = t.nodes.new('ShaderNodeScript')
        s.name = 'Paint'
        s.bytecode, s.bytecode_hash = code, hashlib.md5(code.encode()).hexdigest()
        for ty, nm in (('NodeSocketInt', 'kind'), ('NodeSocketVector', 'G'), ('NodeSocketColor', 'Aux'), ('NodeSocketFloat', 'AO'), ('NodeSocketFloat', 'AOs'), ('NodeSocketVector', 'BN'), ('NodeSocketVector', 'PP'),
                       ('NodeSocketFloat', 'ROOFX'), ('NodeSocketFloat', 'ROOFY'), ('NodeSocketFloat', 'RIDGEX'), ('NodeSocketString', 'tiles')):
            s.inputs.new(ty, nm, identifier=nm)
        for ty, nm in (('NodeSocketColor', 'Col'), ('NodeSocketColor', 'ORM'), ('NodeSocketFloat', 'Height')):
            s.outputs.new(ty, nm, identifier=nm)
        s.inputs['kind'].default_value = KIND[n]
        s.inputs['ROOFX'].default_value, s.inputs['ROOFY'].default_value, s.inputs['RIDGEX'].default_value = C['roof_x'], C['roof_y'], C['ridge_x']
        s.inputs['tiles'].default_value = os.path.join(os.path.abspath(tiles), '') if tiles else ''
        uv = t.nodes.new('ShaderNodeUVMap'); uv.uv_map = 'Grain'
        at = t.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'aux'
        ao = t.nodes.new('ShaderNodeAmbientOcclusion'); ao.samples = 3; ao.inputs['Distance'].default_value = .30
        a2 = t.nodes.new('ShaderNodeAmbientOcclusion'); a2.samples = 3; a2.inputs['Distance'].default_value = .022
        bv = t.nodes.new('ShaderNodeBevel'); bv.samples = 3; bv.inputs['Radius'].default_value = .0065
        gm = t.nodes.new('ShaderNodeNewGeometry')          # position as an input, so bumps can follow it
        em = t.nodes.new('ShaderNodeEmission'); em.name = 'Emit'
        o = t.nodes.new('ShaderNodeOutputMaterial')
        bu = t.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value = .55; bu.inputs['Distance'].default_value = .0014
        pr = t.nodes.new('ShaderNodeBsdfDiffuse'); pr.name = 'Diff'
        L = t.links.new
        L(uv.outputs[0], s.inputs['G']); L(at.outputs['Color'], s.inputs['Aux']); L(ao.outputs['AO'], s.inputs['AO']); L(a2.outputs['AO'], s.inputs['AOs']); L(bv.outputs[0], s.inputs['BN']); L(gm.outputs['Position'], s.inputs['PP'])
        L(s.outputs['Col'], em.inputs[0]); L(em.outputs[0], o.inputs[0])
        L(s.outputs['Height'], bu.inputs['Height']); L(bu.outputs[0], pr.inputs['Normal'])
        im = t.nodes.new('ShaderNodeTexImage'); im.name = 'Target'; im.image = img
        t.nodes.active = im
        out[n] = m
    return out


def mode(mats, what, img):
    for m in mats.values():
        t = m.node_tree
        o = [n for n in t.nodes if n.type == 'OUTPUT_MATERIAL'][0]
        if what == 'normal':
            t.links.new(t.nodes['Diff'].outputs[0], o.inputs[0])
        else:
            t.links.new(t.nodes['Paint'].outputs['Col' if what == 'color' else 'ORM'], t.nodes['Emit'].inputs[0])
            t.links.new(t.nodes['Emit'].outputs[0], o.inputs[0])
        t.nodes['Target'].image = img
        t.nodes.active = t.nodes['Target']


def unwrap(obs, res):
    """One shared layout, equal detail everywhere."""
    bpy.ops.object.select_all(action='DESELECT')
    seen = set()
    for ob in obs:
        if ob.data.name in seen:
            continue
        seen.add(ob.data.name)
        uv = ob.data.uv_layers.new(name='Atlas')
        ob.data.uv_layers.active = uv
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0, area_weight=0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(udim_source='CLOSEST_UDIM', rotate=True, rotate_method='AXIS_ALIGNED', scale=True, margin_method='FRACTION', margin=2.4 / res, shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT')


def finished(name, outdir, glow=False):
    """The material the game gets: colour, shine and bumps from the pictures."""
    key = f'Cart_{name}' + ('_Glow' if glow else '')
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    t = m.node_tree
    b = t.nodes['Principled BSDF']
    def tex(p, cs):
        f = os.path.join(outdir, f'{name}_{p}.png')
        if not os.path.exists(f):
            return None
        n = t.nodes.new('ShaderNodeTexImage')
        n.image = bpy.data.images.load(f, check_existing=True)
        n.image.colorspace_settings.name = cs
        return n
    c = tex('color', 'sRGB')
    t.links.new(c.outputs[0], b.inputs['Base Color'])
    o = tex('orm', 'Non-Color')
    if o:
        s = t.nodes.new('ShaderNodeSeparateColor')
        t.links.new(o.outputs[0], s.inputs[0])
        t.links.new(s.outputs[1], b.inputs['Roughness'])
        t.links.new(s.outputs[2], b.inputs['Metallic'])
    else:
        b.inputs['Roughness'].default_value = .8
    n = tex('normal', 'Non-Color')
    if n:
        k = t.nodes.new('ShaderNodeNormalMap')
        k.uv_map = 'Atlas'
        t.links.new(n.outputs[0], k.inputs['Color'])
        t.links.new(k.outputs[0], b.inputs['Normal'])
    if glow:
        t.links.new(c.outputs[0], b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value = 1.8
    return m


def dress(ob, name, outdir):
    """Swap the paint recipes for finished materials and drop the helpers."""
    me = ob.data
    if me.get('dressed'):
        return
    kinds = [m.name.replace('paint_', '') for m in me.materials]
    idx = np.empty(len(me.polygons), dtype=np.int32)
    me.polygons.foreach_get('material_index', idx)
    glow = np.array([k in GLOW for k in kinds])[idx]
    me.materials.clear()
    order = []
    if (~glow).any():
        order.append(False)
    if glow.any():
        order.append(True)
    for g in order:
        me.materials.append(finished(name, outdir, g))
    me.polygons.foreach_set('material_index', np.array([order.index(bool(g)) for g in glow], dtype=np.int32))
    me.uv_layers.remove(me.uv_layers['Grain'])
    me.attributes.remove(me.attributes['aux'])
    me.uv_layers['Atlas'].active_render = True
    me['dressed'] = 1
    me.update()


def density(obs, res):
    a3 = a2 = 0
    seen = set()
    for ob in obs:
        if ob.data.name in seen:
            continue
        seen.add(ob.data.name)
        me = ob.data
        ar = np.empty(len(me.polygons), dtype=np.float32)
        me.polygons.foreach_get('area', ar)
        a3 += ar.sum()
        me.calc_loop_triangles()
        uv = np.empty(len(me.loops) * 2, dtype=np.float32)
        me.uv_layers['Atlas'].data.foreach_get('uv', uv)
        uv = uv.reshape(-1, 2)
        t = np.array([l.loops for l in me.loop_triangles])
        p, q, r = uv[t[:, 0]], uv[t[:, 1]], uv[t[:, 2]]
        a2 += np.abs((q[:, 0] - p[:, 0]) * (r[:, 1] - p[:, 1]) - (q[:, 1] - p[:, 1]) * (r[:, 0] - p[:, 0])).sum() / 2
    return a3, a2, math.sqrt(a2 / a3) * res


def bake_group(name, obs, mats, res, outdir, spread=False, passes=('color', 'orm', 'normal'), samples=(12, 6, 6)):
    """Bakes a joined stand-in, so all parts of a group take one pass."""
    sc = bpy.context.scene
    t0 = time.time()
    unwrap(obs, res)
    print(f'{name}: unwrapped in {time.time() - t0:.0f}s, area %.1f m2, filled %.2f, %.0f px/m' % density(obs, res), flush=True)
    dup, seen = [], set()
    for i, ob in enumerate(obs):
        if ob.data.name in seen:
            continue
        seen.add(ob.data.name)
        d = ob.copy()
        d.data = ob.data.copy()
        sc.collection.objects.link(d)
        dup.append(d)
    hidden = [o for o in sc.objects if o not in dup and (spread or o in obs)]
    for o in hidden:
        o.hide_render = True
    bpy.context.view_layer.update()
    if spread:                 # keep pieces from shading each other: paint them one by one
        groups = [[d] for d in dup]
    else:
        groups = [dup]
    sc.render.engine = 'CYCLES'
    sc.cycles.shading_system = True
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 6
    sc.render.bake.use_clear = False
    imgs = {}
    for p, smp in zip(passes, samples):
        t0 = time.time()
        r = res if p == 'color' else min(res, 2048)
        img = bpy.data.images.new(f'{name}_{p}', r, r, alpha=False, float_buffer=False)
        img.colorspace_settings.name = 'sRGB' if p == 'color' else 'Non-Color'
        img.generated_color = (.5, .5, 1, 1) if p == 'normal' else ((.12, .08, .06, 1) if p == 'color' else (1, .8, 0, 1))
        mode(mats, p, img)
        sc.cycles.samples = smp
        for g in groups:
            bpy.ops.object.select_all(action='DESELECT')
            for o in dup:
                o.hide_render = spread and o not in g
            for d in g:
                d.select_set(True)
            bpy.context.view_layer.objects.active = g[0]
            if len(g) > 1:
                bpy.ops.object.join()
                j = bpy.context.view_layer.objects.active
                dup[:] = [j]
                groups[0][:] = [j]
                g = [j]
                j.select_set(True)
            g[0].data.uv_layers.active = g[0].data.uv_layers['Atlas']
            if p == 'normal':
                bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
            else:
                bpy.ops.object.bake(type='EMIT')
        path = os.path.join(outdir, f'{name}_{p}.png')
        img.filepath_raw = path
        img.file_format = 'PNG'
        img.save()
        imgs[p] = path
        print(f'{name}: {p} painted in {time.time() - t0:.0f}s', flush=True)
    for d in list(dup):
        bpy.data.objects.remove(d, do_unlink=True)
    for o in hidden:
        o.hide_render = False
    return imgs
