"""Lets the foods fall into their baskets, crates and bowls (Blender's rigid bodies), so that every heap lies the way such a heap lies.
python piles.py grocery      (or porch: what stands before it) reads the piles of room_grocery.py, writes heaps_grocery.json: [{kind, ware, at: [x, y, z, qx, qy, qz, qw] each}], the topmost one last
Only what has changed is let go again. pip install bpy"""
import hashlib
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import foods
import stock
import porch_grocery
import rooms
from hand import place, unit

NEAR = False                                                   # the room says so: foods with more triangles, as they are drawn there
BIG = 10.                                                      # Bullet likes things the size of boxes better than the size of garlic


def quat(m):
    from scipy.spatial.transform import Rotation
    return Rotation.from_matrix(m).as_quat()


def standing(p, r):
    """bunches of green standing in their tub, heads outward: nothing falls there"""
    v = foods.model(p['kind'], NEAR)[0]
    axis = int(np.ptp(v, axis=0).argmax())
    out = []
    n = p['many']
    for k in range(n):
        a = k * 2.399963 + p.get('turn', 0.) + r.uniform(-.2, .2)
        d = math.sqrt((k + .35) / n)
        lean = .12 + .62 * d
        o = np.array([math.cos(a), 0, math.sin(a)])
        up = unit(np.array([0, 1, 0]) * math.cos(lean) + o * math.sin(lean))
        # the leaves (the end of the bunch away from its zero) go up; their flat side looks outward
        z = up * p.get('head', -1)
        y = unit(o - z * (o @ z))
        m = np.stack([np.cross(y, z), y, z], 1)
        at = np.array(p['at']) + o * d * np.array([p['half'][0], 0, p['half'][1]]) + up * (p['up'] - .02 * d) - m @ (v.max(0) + v.min(0)) / 2
        out.append([*at, *quat(m)])
    return out


def fall(p, tri, r):
    import bpy
    from mathutils import Quaternion
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.gravity = (0, -42, 0)
    sc.frame_start, sc.frame_end = 1, 170
    bpy.ops.rigidbody.world_add()
    w = sc.rigidbody_world
    w.substeps_per_frame, w.solver_iterations = 14, 24
    w.point_cache.frame_end = 170
    col = bpy.data.collections.new('all')
    sc.collection.children.link(col)
    w.collection = col
    at, half = np.array(p['at']), np.array(p['half'])
    mid = tri.mean(1)
    near = (np.abs(tri - at)[..., 0].min(1) < half[0] + .22) & (np.abs(tri - at)[..., 2].min(1) < half[1] + .22) & (tri[..., 1].min(1) < at[1] + .35) & (tri[..., 1].max(1) > at[1] - .35)
    q = tri[near]

    def body(name, v, f, kind, shape):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(x) for x in v], [], [tuple(int(i) for i in x) for x in f])
        o = bpy.data.objects.new(name, me)
        col.objects.link(o)
        bpy.context.view_layer.objects.active = o
        o.rigid_body.type = kind
        o.rigid_body.collision_shape = shape
        o.rigid_body.use_margin, o.rigid_body.collision_margin = True, .012
        o.rigid_body.friction = .75
        return o
    body('room', (q - at).reshape(-1, 3) * BIG, np.arange(len(q) * 3).reshape(-1, 3), 'PASSIVE', 'MESH')
    v, _, f, _ = foods.model(p['kind'], NEAR)
    c = (v.max(0) + v.min(0)) / 2
    size = np.ptp(v, axis=0)
    long = int(size.argmax())
    things = []
    t = p['turn']
    X, Z = np.array([math.cos(t), 0, -math.sin(t)]), np.array([math.sin(t), 0, math.cos(t)])
    step = max(size.mean(), .035)
    for k in range(p['many']):
        if p.get('rows'):                                      # laid out by hand: its thickness apart, so that nothing bursts
            nx, nz = p['rows']
            i, lay, mx = k, 0, nx
            while i >= mx * nz:
                i, lay, mx = i - mx * nz, lay + 1, max(mx - 1, 1)
            e = lambda j, n, full, h: 0. if full < 2 else (j - (n - 1) / 2) * 2 * h / (full - 1)
            pos = X * e(i % mx, mx, nx, half[0]) + Z * e(i // mx, nz, nz, half[1]) + np.array([0, p['up'] + size[1] * (.5 + 1.08 * lay), 0])
            y = t + r.uniform(-.13, .13) + (math.pi if (i % mx + i // mx + lay) % 2 else 0)
            things.append((pos, np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])))
            continue
        a = k * 2.399963
        d = math.sqrt(((k * .618) % 1)) * .92
        pos = (X * half[0] * math.cos(a) * d + Z * half[1] * math.sin(a) * d) + np.array([0, p['up'] + step * (.35 + k * .42), 0])
        if p['lies']:
            if p['lies'] == 'z':
                X, Z = Z, -X
            e = np.eye(3)[long]
            m = np.stack([np.cross([0, 1, 0], X), [0, 1, 0], X], 1) if long == 2 else np.stack([X, [0, 1, 0], np.cross(X, [0, 1, 0])], 1)
            y = r.uniform(-.22, .22) + (math.pi if r.random() < .5 else 0)
            m = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]]) @ m
            if p['lies'] == 'z':
                X, Z = -Z, X
        else:
            h = r.normal(size=4)
            h /= np.linalg.norm(h)
            m = np.array(Quaternion(h).to_matrix())
            if size.min() < size.max() * .5 or p['kind'] == 'pumpkin':                      # flat things start flat
                y = r.uniform(0, math.tau)
                m = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
        things.append((pos, m))
    for k, (pos, m) in enumerate(things):
        o = body('t%d' % k, (v - c) * BIG, f, 'ACTIVE', 'CONVEX_HULL')
        o.rotation_mode = 'QUATERNION'
        g = quat(m)
        o.location, o.rotation_quaternion = tuple(pos * BIG), (g[3], g[0], g[1], g[2])
        o.rigid_body.mass = 1.
        o.rigid_body.linear_damping, o.rigid_body.angular_damping = .12, .45
        things[k] = o
    for n in range(1, 171):
        sc.frame_set(n)
    out = []
    dg = bpy.context.evaluated_depsgraph_get()
    for o in things:
        m = np.array(o.evaluated_get(dg).matrix_world)
        R = m[:3, :3]
        pos = m[:3, 3] / BIG
        flat = np.array([pos @ X, pos @ Z])
        lost = pos[1] < -.12 or np.any(np.abs(flat) > half + p.get('out', .11))
        if not lost:
            out.append([*(pos + at - R @ c), *quat(R)])
    # the one that lies on top comes last
    if out:
        top = [q[1] - .35 * math.hypot(q[0] - at[0], q[2] - at[2]) for q in out]
        out.append(out.pop(int(np.argmax(top))))
    return out


if __name__ == '__main__':
    name = sys.argv[1]
    b = porch_grocery.goods(with_heaps=False) if name == 'porch' else rooms.ALL[name](with_heaps=False)
    NEAR = getattr(b, 'near', False)
    tri = np.concatenate(b.p)
    file = os.path.join(HERE, 'heaps_%s.json' % name)
    old = {h['key']: h for h in json.load(open(file))} if os.path.exists(file) and '--all' not in sys.argv else {}
    out = []
    for i, p in enumerate(b.piles):
        at = np.array(p['at'])
        near = np.abs(tri.mean(1) - at).max(1) < max(p['half']) + .15
        key = hashlib.md5((json.dumps(p, sort_keys=True) + str(np.round(tri[near] - at, 3).sum((0, 1)).round(1).tolist())).encode()).hexdigest()[:12]
        if key in old:
            out.append(old[key])
            continue
        r = np.random.default_rng(int(key[:6], 16))
        q = standing(p, r) if p['lies'] == 'stand' else fall(p, tri, r)
        print('%-10s %d of %d stayed' % (p['kind'], len(q), p['many']), flush=True)
        out.append(dict(key=key, kind=p['kind'], ware=p['ware'], at=[[round(float(x), 4) for x in a] for a in q]))
    if getattr(b, 'stocked', False):                           # the one that is taken first comes last
        for h in out:
            h['at'] = stock.order(h['kind'], h['at'])
            if len(h['at']) > 1:
                h['at'] = h['at'][:len(h['at']) // stock.LOTS.get(h['kind'], 1) * stock.LOTS.get(h['kind'], 1)]
                print('%-10s %d' % (h['ware'] if isinstance(h['ware'], str) else h['kind'], len(h['at'])), end='  ')
    json.dump(out, open(file, 'w'), separators=(',', ':'))
