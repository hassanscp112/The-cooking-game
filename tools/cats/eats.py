"""How a cat eats from its dish on the ground (game/catdish): one more clip, "eat", in each of the three bodies. The grown ones stand before it, the front
half let down and the neck stretched over the rim; a kitten puts its forepaws on the slice of wood, or it wouldn't see over it.
    python3 eats.py game/assets/cat            (numpy and scipy, a few seconds; run it again after camp.py or kitten.py)
It begins with how the body stands in "idle" and looks for the turns of spine, neck and legs that bring the face to the food while every paw stays
where it is. The bodies look to -Z, metres before the game makes them larger (SIZE). It prints how far from the middle of the dish each one has to stand:
those numbers are `eats` in cat/kitten.gd."""
import json
import struct
import sys

import numpy as np
from scipy.optimize import least_squares

SIZE = 1.18
WOOD, WIDE = .076, .345          # the slice of wood: how high, how wide
FPS, SECS = 15, 2.4
#          from the dish's middle to its face; how high that is; it looks down so much, degrees; its forepaws: how high, and how much further ahead
HOW = {'cat': dict(face=(.185, .170), down=52, paws=(0., .0), stand=.515),
       'peg': dict(face=(.195, .172), down=52, paws=(0., .0), stand=.500),
       'kitten': dict(face=(.205, .186), down=44, paws=(WOOD, .026), stand=.385)}
FACE = {'cat': (.2596, .2750), 'peg': (.2340, .2799), 'kitten': (.1163, .1338)}       # ahead and high, as in Kitten.BREEDS
CT = {5126: ('f4', 4), 5123: ('u2', 2), 5121: ('u1', 1), 5125: ('u4', 4)}
N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])


def inv(q):
    return np.array([-q[0], -q[1], -q[2], q[3]])


def about(axis, a):
    return np.r_[np.array(axis, float) * np.sin(a / 2), np.cos(a / 2)]


def half(q):
    q = q if q[3] >= 0 else -q
    h = q + np.array([0, 0, 0, 1.])
    return h / np.linalg.norm(h)


class Body:
    def __init__(s, path):
        b = open(path, 'rb').read()
        n = struct.unpack('<I', b[12:16])[0]
        s.j, s.bin = json.loads(b[20:20 + n]), bytearray(b[20 + n + 8:])
        s.nodes = s.j['nodes']
        s.parent = {c: i for i, x in enumerate(s.nodes) for c in x.get('children', [])}
        s.names = {x['name']: i for i, x in enumerate(s.nodes)}
        s.joints = s.j['skins'][0]['joints']
        s.order = []
        for i in s.joints:                               # parents first
            s._add(i)
        s.rest = {i: (np.array(s.nodes[i].get('translation', [0, 0, 0]), float), np.array(s.nodes[i].get('rotation', [0, 0, 0, 1]), float)) for i in s.order}

    def _add(s, i):
        if i in s.order or i not in s.joints:
            return
        if i in s.parent:
            s._add(s.parent[i])
        s.order.append(i)

    def read(s, k):
        a = s.j['accessors'][k]
        v = s.j['bufferViews'][a['bufferView']]
        t, z = CT[a['componentType']]
        n = N[a['type']]
        return np.frombuffer(bytes(s.bin), '<' + t, a['count'] * n, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], n).astype(float)

    def clip(s, name):
        return next(a for a in s.j['animations'] if a['name'] == name)

    def first(s, name):
        """the turns and places of all joints at the start of a clip"""
        q, t = {i: s.rest[i][1].copy() for i in s.order}, {i: s.rest[i][0].copy() for i in s.order}
        a = s.clip(name)
        for c in a['channels']:
            i, p = c['target']['node'], c['target']['path']
            if i in q and p in ('rotation', 'translation'):
                (q if p == 'rotation' else t)[i] = s.read(a['samplers'][c['sampler']]['output'])[0]
        return q, t

    def drawn(s, q, t):
        """where every joint is, and how it is turned"""
        R, P = {}, {}
        for i in s.order:
            p = s.parent.get(i)
            if p in R:
                R[i], P[i] = mul(R[p], q[i]), P[p] + mat(R[p]) @ t[i]
            else:
                R[i], P[i] = q[i], t[i].copy()
        return R, P

    def put(s, data, kind, n):
        while len(s.bin) % 4:
            s.bin.append(0)
        s.j['bufferViews'].append(dict(buffer=0, byteOffset=len(s.bin), byteLength=data.nbytes))
        s.bin += data.astype('<f4').tobytes()
        a = dict(bufferView=len(s.j['bufferViews']) - 1, componentType=5126, count=len(data), type=kind)
        if kind == 'SCALAR':
            a.update(min=[float(data.min())], max=[float(data.max())])
        s.j['accessors'].append(a)
        return len(s.j['accessors']) - 1

    def save(s, path):
        while len(s.bin) % 4:
            s.bin.append(0)
        s.j['buffers'][0]['byteLength'] = len(s.bin)
        t = json.dumps(s.j, separators=(',', ':')).encode()
        t += b' ' * (-len(t) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(t) + 8 + len(s.bin)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(s.bin), 0x004E4942) + bytes(s.bin))


def forget(b):
    """the clip from the last time goes, with all that was written for it: it lies at the end of the file"""
    old = [a for a in b.j['animations'] if a['name'] == 'eat']
    if not old:
        return
    b.j['animations'].remove(old[0])
    k = old[0]['extras']['from']
    at = b.j['bufferViews'][k[0]]['byteOffset']
    b.j['bufferViews'], b.j['accessors'], b.bin = b.j['bufferViews'][:k[0]], b.j['accessors'][:k[1]], b.bin[:at]


def eats(name, path):
    b, how = Body(path), HOW[name]
    forget(b)
    n = b.names
    q0, t0 = b.first('idle')
    R0, P0 = b.drawn(q0, t0)
    trunk = [x for x in ('pelvis', 'spine_1', 'spine_2', 'spine_3', 'neck', 'neck_2', 'head') if x in n]
    fore = [x for x in ('scapula', 'upperarm', 'forearm', 'paw') if x + '_l' in n]
    hind = ['thigh', 'shin', 'hock']
    joints = trunk + fore + hind                         # both sides do the same
    stiff = dict(pelvis=.5, spine_1=.5, spine_2=.5, spine_3=.5, neck=.12, neck_2=.14, head=.10, scapula=.6, upperarm=.10, forearm=.10, paw=.16, thigh=.16, shin=.16, hock=.2)
    fa = np.array(FACE[name])
    h = n['head']
    face_in = mat(inv(rest_turn(b, h))) @ (np.array([0, fa[1], -fa[0]]) - rest_place(b, h))      # seen from the head's joint
    ahead_in = mat(inv(rest_turn(b, h))) @ np.array([0, 0, -1.])
    goal = np.array([how['face'][1] / SIZE, -(how['stand'] - how['face'][0]) / SIZE])
    down = np.radians(how['down'])
    halves = [x for x in n if '_half_' in x]

    def pose(v, nod=0., chew=0., sway=None, breath=0.):
        """v: pelvis up, pelvis back, then a turn about the cross axis for each of `joints`, + lets the front go down"""
        q, t = {k: x.copy() for k, x in q0.items()}, {k: x.copy() for k, x in t0.items()}
        turns = dict(zip(joints, v[2:]))
        turns['neck'] = turns['neck'] + nod * .5
        turns['head'] = turns['head'] + nod * .5 + chew
        turns['spine_2'] = turns['spine_2'] + breath
        R = {}
        root = b.parent[n['pelvis']]
        for i in b.order:
            x = b.nodes[i]['name']
            stem = x[:-2] if x[-2:] in ('_l', '_r') else x
            p = b.parent.get(i)
            up = R.get(p, np.array([0, 0, 0, 1.]))
            g = mul(up, q0[i])
            if stem in turns:
                g = mul(about([1, 0, 0], -turns[stem]), g)
            if stem in ('toes', 'toes_h') or x[:6] == 'toes_h':      # every paw stands flat as it was
                g = R0[i]
            if x.startswith('tail_'):
                k = int(x[5:])
                if k == 1:                                # it goes on hanging as it did, whatever the back does
                    g = R0[i]
                if sway is not None:
                    g = mul(about([0, 1, 0], sway[k - 1]), g)
            R[i] = g
            q[i] = mul(inv(up), g)
        q[n['pelvis']] = mul(inv(R[root]), R[n['pelvis']])
        t[n['pelvis']] = t0[n['pelvis']] + mat(inv(R[root])) @ np.array([0, v[0], v[1]])
        for x in halves:                                  # half a knee turns half as far
            i, m = n[x], n[x.replace('_half', '')]
            q[i] = mul(b.rest[i][1], half(mul(inv(b.rest[m][1]), q[m])))
        return q, t

    def off(v):
        q, t = pose(v)
        R, P = b.drawn(q, t)
        e = []
        f = P[h] + mat(R[h]) @ face_in
        e += list((f[1:] - goal) * 60)
        a = mat(R[h]) @ ahead_in
        e.append((np.arctan2(-a[1], -a[2]) - down) * 2.0)
        for x, lift, on in (('toes_l', how['paws'][0] / SIZE, how['paws'][1]), ('toes_hl', 0., 0.)):
            i = n[x]
            e += list((P[i] - P0[i] - np.array([0, lift, -on]))[1:] * 200)
        e += [v[0] * 3, v[1] * 3]
        e += [stiff[x] * a_ for x, a_ in zip(joints, v[2:])]
        return e

    s = least_squares(off, np.zeros(2 + len(joints)), x_scale=.1)
    q, t = pose(s.x)
    R, P = b.drawn(q, t)
    f = P[h] + mat(R[h]) @ face_in
    print('%-7s stands %.3f from the middle, its face %.3f from it and %.3f high; paws off by %.1f mm; pelvis %s' % (
        name, how['stand'], how['stand'] + f[2] * SIZE, f[1] * SIZE, 1000 * np.linalg.norm(P[n['toes_l']] - P0[n['toes_l']] - np.array([0, how['paws'][0] / SIZE, -how['paws'][1]])), np.round(s.x[:2], 3)),
        {x: int(round(np.degrees(a))) for x, a in zip(joints, s.x[2:])})
    frames = int(SECS * FPS) + 1
    keys = []
    for k in range(frames):
        u = k / (frames - 1)
        busy = np.clip(min(u / .06, (.70 - u) / .08), 0, 1) if u < .70 else 0.
        up = np.sin(np.pi * np.clip((u - .70) / .30, 0, 1)) ** 2
        nod = np.radians(-1.8 + 4.2 * np.cos(2 * np.pi * u * 8.4)) * busy - np.radians(13) * up         # down to it six times, then it lifts its head a little
        chew = np.radians(5.) * up * np.sin(2 * np.pi * (u - .70) / .30 * 3)
        sway = np.radians(5.) * np.array([np.sin(2 * np.pi * u - .55 * i) * (i + 1) / 4 for i in range(7)])
        keys.append(pose(s.x, nod, chew, sway, np.radians(.9) * np.sin(2 * np.pi * u)))
    start = [len(b.j['bufferViews']), len(b.j['accessors'])]
    times = b.put(np.linspace(0, SECS, frames)[:, None], 'SCALAR', 1)
    clip = dict(name='eat', channels=[], samplers=[], extras={'from': start})
    was = b.clip('idle')
    ends = b.put(np.array([[0.], [SECS]]), 'SCALAR', 1)
    for c in was['channels']:
        i, p = c['target']['node'], c['target']['path']
        if i in q0 and p == 'rotation':
            x = np.array([k[0][i] for k in keys])
            for a in range(1, len(x)):
                if x[a] @ x[a - 1] < 0:
                    x[a] = -x[a]
            w = dict(input=times, output=b.put(x, 'VEC4', 4), interpolation='LINEAR')
        elif i == n['pelvis'] and p == 'translation':
            w = dict(input=times, output=b.put(np.array([k[1][i] for k in keys]), 'VEC3', 3), interpolation='LINEAR')
        else:                                             # what never changes is as in the other clips
            x = b.read(was['samplers'][c['sampler']]['output'])[0]
            w = dict(input=ends, output=b.put(np.array([x, x]), 'VEC4' if len(x) == 4 else 'VEC3', len(x)), interpolation='STEP')
        clip['channels'].append(dict(sampler=len(clip['samplers']), target=dict(node=i, path=p)))
        clip['samplers'].append(w)
    b.j['animations'].append(clip)
    b.save(path)


def rest_turn(b, i):
    g = b.rest[i][1]
    while b.parent.get(i) in b.rest:
        i = b.parent[i]
        g = mul(b.rest[i][1], g)
    return g


def rest_place(b, i):
    return b.drawn({k: x[1] for k, x in b.rest.items()}, {k: x[0] for k, x in b.rest.items()})[1][i]


if __name__ == '__main__':
    for body in HOW:
        eats(body, '%s/%s.glb' % (sys.argv[1].rstrip('/'), body))
