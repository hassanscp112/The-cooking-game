"""Builds the cart, paints it and saves it.
   python build_cart.py OUT_DIR [--res 2048] [--only Body,Kit] [--fast]"""
import argparse
import os
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import scene as S
import config
import base
import kit
import bake

GROUPS = {
    'Body': lambda n: n.startswith(('Body_', 'Panel_', 'Undercarriage', 'Drawer', 'Guard_', 'Push_')),
    'Counter': lambda n: n.startswith(('Counter_', 'Post_', 'Catch_')),
    'Roof': lambda n: n.startswith(('Roof_', 'Canopy_', 'Finial_')),
    'Wheels': lambda n: n.startswith('Wheel_'),
    'Stove': lambda n: n.startswith(('Stove', 'Cauldron', 'Copper', 'Ladle')),
}


def group_of(n):
    for k, f in GROUPS.items():
        if f(n):
            return k
    return 'Kit'


def build():
    sc = S.reset()
    parts, wheels, bays = base.build(True)
    kp, slots = kit.build(bays)
    return sc, parts, wheels, kp, slots


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('out')
    ap.add_argument('--res', type=int, default=2048)
    ap.add_argument('--only', default='')
    ap.add_argument('--passes', default='color,orm,normal')
    ap.add_argument('--threads', type=int, default=0)
    ap.add_argument('--reuse', default='', help='groups whose pictures are already painted')
    ap.add_argument('--big', default='', help='groups painted at double size')
    ap.add_argument('--photo', default='', help='folder with the tiles of photo/make_tiles.py: paints from photo scans instead of drawn noise')
    ap.add_argument('--cart', default='wide', help='wide, thin or an older one, see config.py')
    ap.add_argument('--roof', default='', help='straw, wood or cloth; otherwise what config.py says')
    a = ap.parse_args()
    config.use(a.cart)
    if a.roof:
        base.C['roof'] = a.roof
    os.makedirs(a.out, exist_ok=True)
    sc, parts, wheels, kp, slots = build()
    names = {m for p in parts + kp for m in p.M} | {m for w in wheels for m in w[0].M}
    mats = bake.paint_mats(names, tiles=a.photo)
    obs = S.place(sc, parts, wheels, mats)
    kobs = S.place(sc, kp, [], mats)
    if a.threads:
        sc.render.threads_mode, sc.render.threads = 'FIXED', a.threads
    for g in list(GROUPS) + ['Kit']:
        if a.only and g not in a.only.split(','):
            continue
        print('group', g, flush=True)
        o = [x for n, x in {**obs, **kobs}.items() if group_of(n) == g]
        if not o:
            continue
        res = a.res * (2 if g in a.big.split(',') else 1)
        alone = g in ('Stove', 'Kit', 'Wheels')
        for k in kobs.values():
            k.hide_render = not alone
        for n, k in obs.items():            # turning wheels leave no fixed shadow
            k.hide_render = not alone and n.startswith('Wheel_')
        if g in a.reuse.split(','):
            bake.unwrap(o, res)
        else:
            bake.bake_group(g, o, mats, res, a.out, alone, a.passes.split(','))
        for x in o:
            x.hide_render = False
            bake.dress(x, g, a.out)
        bpy.data.libraries.write(os.path.join(a.out, f'stage_{g}.blend'), set(o), path_remap='ABSOLUTE', compress=True)
    import json
    json.dump({n: list(map(float, p)) for n, p in slots.items()}, open(os.path.join(a.out, 'slots.json'), 'w'), indent=1)
