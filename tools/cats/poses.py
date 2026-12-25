"""Part of camp.py, which runs it: the clips the grown cats bring stay, only how they lie down is new. A cat that sleeps lies in a ring, its nose under its tail.
A pose is a turn for every bone, seen from the standing cat: first the trunk along its line, then the legs from the hip or the shoulder, then the tail."""
W3 = {b.name: b.matrix_local.to_3x3() for b in bones}                   # standing
AT = {b.name: b.head_local.copy() for b in bones}
UP = {b.name: b.parent.name if b.parent else None for b in bones}
IN_ORDER = [b.name for b in bones]
TRUNK = [('pelvis', 0.), ('spine_1', .30), ('spine_2', .62), ('neck', .84), ('head', 1.)] if BODY == 'cat' else \
        [('pelvis', 0.), ('spine_1', .20), ('spine_2', .40), ('spine_3', .62), ('neck', .78), ('neck_2', .88), ('head', 1.)]
TAIL = [n for n in IN_ORDER if n.startswith('tail_')]
FORE = [('upperarm', 'forearm', 'paw', 'toes'), ('thigh', 'shin', 'hock', 'toes_h')]

names = [g.name for g in body.vertex_groups]
weights = np.zeros((len(me.vertices), len(IN_ORDER)))
for v in me.vertices:
    for x in v.groups:
        weights[v.index, IN_ORDER.index(names[x.group])] += x.weight
weights /= np.maximum(weights.sum(1, keepdims=True), 1e-9)
skin = np.c_[np.array([v.co for v in me.vertices]), np.ones(len(me.vertices))]
UNDER = weights[:, [IN_ORDER.index(n) for n in IN_ORDER if not n.startswith(('tail', 'ear', 'head'))]].sum(1) > .5
BELLY = weights[:, [IN_ORDER.index(n) for n in IN_ORDER if n.startswith('spine')]].sum(1) > .6
NO_TAIL = weights[:, [IN_ORDER.index(n) for n in IN_ORDER if n.startswith('tail')]].sum(1) < .5
TRUNKS = weights[:, [IN_ORDER.index(n) for n, _ in TRUNK[:-1]]].sum(1) > .6


def along(line, t):
    """line: [(t, yaw, pitch, roll) in degrees]; + yaw to its left, + pitch its front up, + roll its paws to its left"""
    for a, b in zip(line, line[1:]):
        if t <= b[0]:
            k = (t - a[0]) / (b[0] - a[0])
            return [x + (y - x) * k for x, y in zip(a[1:], b[1:])]
    return list(line[-1][1:])


def turned(yaw, pitch, roll):
    return Matrix.Rotation(math.radians(yaw), 3, 'Z') @ Matrix.Rotation(math.radians(pitch), 3, 'X') @ Matrix.Rotation(math.radians(roll), 3, 'Y')


def pose(trunk, legs, tail, off=(0, 0, 0)):
    """legs: {'upperarm': direction in the trunk's own axes, sideways means outwards}, tail: [(t, yaw, pitch, 0)]. Gives the turn of each bone and where the pelvis is"""
    R = {n: turned(*along(trunk, t)) for n, t in TRUNK}
    R.update({n: turned(*along(tail, i / (len(TAIL) - 1))) for i, n in enumerate(TAIL)})
    for n in IN_ORDER:
        if n in R:
            continue
        stem, side = n.rsplit('_', 1) if '_' in n else (n, '')
        if n.startswith('toes_h'):
            stem, side = 'toes_h', n[-1]
        hold = R[UP[n]] if UP[n] else Matrix.Identity(3)
        d = legs.get(stem + '_' + side, legs.get(stem))
        if d is None or 'half' in n:
            R[n] = hold
            continue
        top = n                                          # the trunk's bone this leg hangs on
        while UP[top] and top not in dict(TRUNK):
            top = UP[top]
        d = V((d[0] * (1 if side == 'r' else -1), d[1], d[2])).normalized()
        R[n] = R[top] @ (W3[n].col[1].normalized().rotation_difference(d).to_matrix())
    return R, V(off)


def basis(P):
    """what the clip says for each bone"""
    R, off = P
    out = {}
    for n in IN_ORDER:
        p = UP[n]
        a = (W3[p].inverted() @ W3[n]) if p else W3[n]
        b = ((R[p] @ W3[p]).inverted() @ (R[n] @ W3[n])) if p else R[n] @ W3[n]
        out[n] = (a.inverted() @ b).to_quaternion()
    for n in IN_ORDER:                                   # half a knee turns half as far
        if '_half_' in n:
            out[n] = Quaternion().slerp(out[n.replace('_half', '')], .5)
    return out, W3['pelvis'].inverted() @ off


def drawn(q, loc):
    """the skin's points in that pose"""
    M = {}
    for n in IN_ORDER:
        p = UP[n]
        rel = bones[p].matrix_local.inverted() @ bones[n].matrix_local if p else bones[n].matrix_local
        m = (M[p] if p else Matrix()) @ rel
        if n == 'pelvis':
            m = m @ Matrix.Translation(loc)
        M[n] = m @ q[n].to_matrix().to_4x4()
    D = np.array([M[n] @ bones[n].matrix_local.inverted() for n in IN_ORDER])
    return np.einsum('vb,bij,vj->vi', weights, D[:, :3], skin)


def on_floor(P, how=.0010, what=UNDER):
    """the same pose, let down or lifted until its lowest hair touches the floor"""
    q, loc = basis(P)
    low = drawn(q, loc)[what, 2].min()
    return P[0], P[1] + V((0, 0, how - low))


def in_the_middle(P):
    """the same pose with the middle of its body, without the tail, over its own place: there the game thinks it is, and lays its shade"""
    d = drawn(*basis(P))[NO_TAIL]
    return P[0], P[1] - V((*((d.min(0) + d.max(0)) / 2)[:2], 0))


def lay_tail(P, yaws, thick=.013):
    """the tail goes down to the floor and lies there. yaws: which way each part of it points away from the rump, + to its left"""
    R, off = P
    q, loc = basis(P)
    m = Matrix()
    way_up, k = [], UP[TAIL[0]]
    while k:
        way_up.insert(0, k)
        k = UP[k]
    for n in way_up:
        p = UP[n]
        m = m @ (bones[p].matrix_local.inverted() @ bones[n].matrix_local if p else bones[n].matrix_local)
        if n == 'pelvis':
            m = m @ Matrix.Translation(loc)
        m = m @ q[n].to_matrix().to_4x4()
    at = m @ (bones[UP[TAIL[0]]].matrix_local.inverted() @ AT[TAIL[0]])
    for i, n in enumerate(TAIL):
        long = bones[n].length
        yaw = math.radians(along(yaws, i / (len(TAIL) - 1))[0])
        dz = max(-.72 * long, min(.5 * long, thick * (1.25 - .6 * i / len(TAIL)) - at.z))
        flat = math.sqrt(long ** 2 - dz ** 2)
        d = V((-math.sin(yaw) * flat, math.cos(yaw) * flat, dz))
        R[n] = W3[n].col[1].normalized().rotation_difference(d.normalized()).to_matrix()
        at = at + d
    return R, off


def read(clip, frame):
    """what a clip that is there already says"""
    rig.animation_data.action = bpy.data.actions[clip]
    if bpy.data.actions[clip].slots:
        rig.animation_data.action_slot = bpy.data.actions[clip].slots[0]
    scene.frame_set(frame)
    out = {n: rig.pose.bones[n].matrix_basis.to_quaternion() for n in IN_ORDER}, rig.pose.bones['pelvis'].location.copy()
    rig.animation_data.action = None
    return out


def write(clip, frames):
    if clip in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[clip])
    act = bpy.data.actions.new(clip)
    act.use_fake_user = True
    rig.animation_data.action = act
    last = {}
    for i, (q, loc) in enumerate(frames):
        for n in IN_ORDER:
            b, r = rig.pose.bones[n], q[n].copy()
            b.rotation_mode = 'QUATERNION'
            if n in last and last[n].dot(r) < 0:
                r.negate()
            last[n] = r
            b.rotation_quaternion = r
            b.location = loc if n == 'pelvis' else (0, 0, 0)
            b.keyframe_insert('rotation_quaternion', frame=i + 1)
        rig.pose.bones['pelvis'].keyframe_insert('location', frame=i + 1)
    rig.animation_data.action = None
    for b in rig.pose.bones:
        b.matrix_basis.identity()


def between(A, B, k):
    return {n: A[0][n].slerp(B[0][n] if A[0][n].dot(B[0][n]) >= 0 else -B[0][n], k) for n in IN_ORDER}, A[1].lerp(B[1], k)


def way(A, B, n, late=(), what=UNDER, deep=.0008):
    """n frames from one pose to another; bones in `late` come a little after the others. Nothing sinks into the floor on the way"""
    out = []
    for i in range(n):
        t = i / (n - 1)
        q, loc = between(A, B, smooth(t / .85))
        slow = between(A, B, smooth((t - .15) / .85))[0]
        for b in IN_ORDER:
            if b.startswith(tuple(late)):
                q[b] = slow[b]
        low = drawn(q, loc)[what, 2].min()
        out.append((q, loc + W3['pelvis'].inverted() @ V((0, 0, max(0., deep - low)))))
    return out


for a in list(bpy.data.actions):
    if a.name in LEAVE:
        bpy.data.actions.remove(a)
    elif a.name in CLIPS:
        a.name = CLIPS[a.name]

s = 1. if BODY == 'cat' else -1.                         # the one lies curled to its left, the other to its right
TUCK = {'upperarm': (.05, -.86, -.50), 'forearm': (.0, .97, -.24), 'paw': (.0, .90, -.40), 'toes': (0, .7, -.7),
        'thigh': (.30, .93, -.18), 'shin': (.0, -.98, -.18), 'hock': (.0, .99, -.10), 'toes_h': (0, 1, -.1)}


def ring_pose(breath):
    b = 1.6 * breath
    trunk = [(0., -84 * s, 6, 46 * s), (.30, -40 * s, 3 + b, 46 * s), (.62, 18 * s, -5 - b, 42 * s), (.84, 84 * s, -20, 24 * s), (1., 138 * s, -14, 8 * s)]
    return pose(trunk, TUCK, [(0., 0, 0, 0), (1., 0, 0, 0)], (.075 * s, -.03, 0))


def loaf_pose(breath):
    trunk = [(0., 0, 15, 0), (.30, 0, 9, 0), (.62, 0, 2 + breath, 0), (.84, 0, 14, 0), (1., 0, -3, 0)]
    legs = {'upperarm': (.12, -.80, -.55), 'forearm': (-.10, .98, -.02), 'paw': (-.35, .85, -.30), 'toes': (-.6, -.3, -.6),
            'thigh': (.42, .92, -.12), 'shin': (.0, -.98, -.22), 'hock': (.0, .99, -.10), 'toes_h': (0, 1, -.05)}
    return pose(trunk, legs, [(0., 0, 0, 0), (1., 0, 0, 0)], (0, 0, -.08))


RING = [(0., 82 * s), (.25, 48 * s), (.5, 8 * s), (.75, -32 * s), (1., -66 * s)]
SIDE = [(0., 186), (.25, 228), (.5, 280), (.75, 326), (1., 352)]
calm = lay_tail(in_the_middle(on_floor(ring_pose(0), -.010, TRUNKS)), RING)              # it lies on its flank and its belly; what is under it of its legs nobody sees
write('sleep', [basis(lay_tail((ring_pose(math.sin(2 * math.pi * i / 105))[0], calm[1]), RING)) for i in range(106)])
if BODY == 'cat':
    low = lay_tail(on_floor(loaf_pose(0), -.003, BELLY), SIDE)               # it lies on its belly, and nobody sees what is under it of its rump and paws
    write('loaf', [basis(lay_tail((loaf_pose(math.sin(2 * math.pi * i / 105))[0], low[1]), SIDE)) for i in range(106)])
    stand, lie = read('idle', 1), basis(low)
    write('lie_down', way(stand, lie, 32, ('neck', 'head', 'tail'), BELLY, -.003))
    write('get_up', way(lie, stand, 28, ('tail',), BELLY, -.003))
    for clip, from_, to in (('sit', 1, 1), ('sit_down', 0, 1), ('stand_up', 1, 0)):              # it sat down 14 cm behind its place, in whatever stood there
        a, b = (int(x) for x in bpy.data.actions[clip].frame_range)
        write(clip, [(q, loc + W3['pelvis'].inverted() @ V((0, .12 * (from_ + (to - from_) * smooth(((i - a) / (b - a) - .15) / .7)), 0))) for i, (q, loc) in ((i, read(clip, i)) for i in range(a, b + 1))])
else:                                                    # that one lay on its paws, with air under its belly
    deep = drawn(*read('loaf', 1))[BELLY, 2].min() + .003
    print('loaf goes down by %.0f mm' % (1000 * deep))
    for clip, from_, to in (('loaf', 1, 1), ('lie_down', 0, 1), ('get_up', 1, 0)):
        a, b = (int(x) for x in bpy.data.actions[clip].frame_range)
        write(clip, [(q, loc + W3['pelvis'].inverted() @ V((0, 0, -deep * (from_ + (to - from_) * smooth((i - a) / (b - a)))))) for i, (q, loc) in ((i, read(clip, i)) for i in range(a, b + 1))])
    lie = read('loaf', 1)
write('curl_up', way(lie, basis(calm), 44, ('neck', 'head', 'tail'), BELLY, -.011))
write('wake', way(basis(calm), lie, 40, ('tail',), BELLY, -.011))

# ------------------------------------------------------------ where its face would sink into the floor, the head lies higher
hb = rig.pose.bones['head']
pts = np.array([bones['head'].matrix_local.inverted() @ p for p in points])
for act in bpy.data.actions:
    rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    hb.location = (0, 0, 0)
    lift, was = {}, {}
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        scene.frame_set(f)
        w = np.array(hb.matrix)
        lift[f] = max(0., .0005 - (pts @ w[2, :3] + w[2, 3]).min())
        was[f] = hb.matrix.copy()
    if max(lift.values()) <= 0:
        continue
    print(act.name, 'head lifted up to %.1f mm' % (1000 * max(lift.values())))
    for f, dz in lift.items():
        scene.frame_set(f)
        want = was[f].copy()
        want.translation.z += dz
        hb.matrix = want
        hb.keyframe_insert('location', frame=f)
rig.animation_data.action = None
for b in rig.pose.bones:
    b.matrix_basis.identity()
print('clips', ', '.join('%s %.2f' % (a.name, (a.frame_range[1] - a.frame_range[0]) / FPS) for a in bpy.data.actions))
