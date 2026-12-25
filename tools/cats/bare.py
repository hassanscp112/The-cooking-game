"""The kitten of the camp with its own furry head: only the screen is gone, and something of this world is where its face was.
    python3 bare.py SCANS OUT_DIR IDEA [--blend FILE]        (Python with bpy 5.2, numpy, pillow; about 15 seconds)
    SCANS: the folder with the CC0 photo scans; OUT_DIR gets kitten.glb and kitten.png
    IDEA: hollow  its own fur rolls inward, and inside it is dark like in the travelers' hoods
          patch   no hollow and no thing: a soot black patch in its coat, as calico cats have them
          slate   a small round slate, as the one on the counter; its face is chalk
          black   Hassan's choice: as flat and round as the slate, but nothing except black, as in the travelers' hoods
          copper  a little sooty copper dish
Body, bones and clips stay as they were approved: 1_tiny_kitten in the project files, cats/from-scrapshift/ (not in this public repository).
Metres; in here +Y is forward and +Z up."""
import math
import os
import sys

import bpy                       # before bmesh, which comes with it
import bmesh
import numpy as np
from mathutils import Vector as V
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'art'))
from scans import Scan  # noqa: E402

SCANS, OUT, IDEA = sys.argv[1:4]
SRC = os.environ.get('CATS', '/mnt/project-files/cats/from-scrapshift') + '/1_tiny_kitten'
S = 256                          # one half of the picture, dots. Left the fur, right the face from in front
FUR_KEEPS = .50                  # so much of the fur's triangles stay
MID = .1338                      # how high the middle of its face is
WIDE = .042                      # half as much as the right half of the picture shows


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(q, size, seed):
    """soft lumps in space"""
    q = q / size + seed * 17.3
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            h = np.sin((i[..., 0] + dx) * 127.1 + (i[..., 1] + dy) * 311.7 + seed) * 43758.5453
            h -= np.floor(h)
            out = out + h * (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1])
    return out


# ------------------------------------------------------------ the fur, without the screen
bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, 'source/kitten.blend'))
body, rig = bpy.data.objects['Body'], bpy.data.objects['KittenRig']
me = body.data
bm = bmesh.new()
bm.from_mesh(me)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index], context='FACES')
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(me)
bm.free()
bpy.context.view_layer.objects.active = body
for o in bpy.context.scene.objects:
    o.select_set(o == body)
m = body.modifiers.new('fewer', 'DECIMATE')
m.ratio = FUR_KEEPS
m.use_collapse_triangulate = True
rim = body.vertex_groups.new(name='rim')                 # the edge the screen left stays as fine as it is
count = {}
for p in me.polygons:
    for e in p.edge_keys:
        count[e] = count.get(e, 0) + 1
rim.add([v for e, c in count.items() if c == 1 for v in e if me.vertices[v].co.y > .10], 1., 'REPLACE')
m.vertex_group, m.invert_vertex_group = 'rim', True
while body.modifiers[0] != m:
    bpy.ops.object.modifier_move_up(modifier=m.name)
bpy.ops.object.modifier_apply(modifier=m.name)
body.vertex_groups.remove(body.vertex_groups['rim'])
for u in me.uv_layers[0].data:
    u.uv = (u.uv.x * .5, u.uv.y)
print(IDEA, 'fur', len(me.polygons))

# ------------------------------------------------------------ the face grows out of the edge that the screen left. Seen from in front, that is also its picture
bm = bmesh.new()
bm.from_mesh(me)
uvs, bones = bm.loops.layers.uv.active, bm.verts.layers.deform.active
col = bm.loops.layers.float_color.new('Col')
for f in bm.faces:
    for l in f.loops:
        l[col] = (1., 0., 0., 1.)
edge = [v for v in bm.verts if v.is_boundary and v.co.y > .10]
turn_of = lambda v: math.atan2(v.co.z - MID, v.co.x)
edge.sort(key=turn_of)
N = len(edge)
coat = []                                                # the colour of the fur all along that edge
old = Image.open(os.path.join(SRC, 'kitten_fur.png')).convert('RGB').resize((S, S), Image.BOX)
dots = np.asarray(old, float) / 255
for v in edge:
    c = []
    for l in v.link_loops:                               # a little inside its triangles: beside them the sheet is empty
        mid = sum((k[uvs].uv for k in l.face.loops), l[uvs].uv * 0) / 3
        for k in (.25, .4, .55):
            u = l[uvs].uv.lerp(mid, k)
            c.append(dots[min(S - 1, int((1 - u.y) * S)), min(S - 1, int(u.x * 2 * S))])
    coat.append((turn_of(v), np.median(c, 0)))
new = set()                                              # its vertices


def front(p):
    return .75 + (p.x / WIDE) * .245, .5 + (p.z - MID) / WIDE * .49


def ring(r, y, own=1., zig=0.):
    """as many vertices as the edge has, `r` wide and `y` far forward; own: 0 follows the edge, 1 is round; zig: every second one further in"""
    out = []
    for k, e in enumerate(edge):
        t, re = turn_of(e), math.hypot(e.co.x, e.co.z - MID)
        q = (r * own + (re + r - .0316) * (1 - own)) - (zig if k % 2 else 0.) * (.7 + .6 * abs(math.sin(k * 2.4)))
        v = bm.verts.new((math.cos(t) * q, y * own + (e.co.y + y - .1100) * (1 - own), MID + math.sin(t) * q))
        v[bones][body.vertex_groups['head'].index] = 1.
        new.add(v)
        out.append(v)
    return out


def skin(rows, shades, glows):
    """between one ring and the next; a last row of one vertex closes it"""
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        for k in range(N):
            q = [a[k], a[(k + 1) % N], b[(k + 1) % len(b)], b[k % len(b)]]
            f = bm.faces.new(list(dict.fromkeys(q)))
            f.smooth = True
            for l in f.loops:
                j = i if l.vert in a else i + 1
                l[uvs].uv = front(l.vert.co)
                l[col] = (shades[j], 0., glows[j], 1.)


def tip(y):
    v = bm.verts.new((0, y, MID))
    v[bones][body.vertex_groups['head'].index] = 1.
    new.add(v)
    return [v]


if IDEA == 'hollow':
    skin([edge, ring(.0312, .1134, .4), ring(.0298, .1160, .8), ring(.0278, .1174), ring(.0258, .1174, 1., .0010), ring(.0243, .1158, 1., .0018), ring(.0232, .1090), ring(.0195, .1000), tip(.0965)],
         [1., 1., 1., 1., .95, .5, .05, 0., 0.], [0, 0, 0, .15, .3, .3, 0, 0, 0])
elif IDEA == 'patch':
    skin([edge, ring(.0311, .1134, .4), ring(.0296, .1172, .8), ring(.0262, .1210), ring(.0200, .1244), ring(.0100, .1265), tip(.1272)], [1.] * 7, [0.] * 7)
elif IDEA == 'slate':
    skin([edge, ring(.0314, .1128, .4), ring(.0300, .1140, .8), ring(.0285, .1130)], [1., 1., .8, .4], [0.] * 4)
    skin([ring(.0290, .1120), ring(.0296, .1165, 1., .0004), ring(.0288, .1178, 1., .0003), ring(.0150, .1178), tip(.1178)], [.4, 1., 1., 1., 1.], [0, 0, .2, .1, .1])
elif IDEA == 'black':
    skin([edge, ring(.0314, .1130, .4), ring(.0306, .1158, .8), ring(.0296, .1170), ring(.0288, .1166), ring(.0282, .1158), ring(.0150, .1158), tip(.1158)],
         [1., 1., 1., 1., .5, 0., 0., 0.], [0.] * 8)
elif IDEA == 'copper':
    skin([edge, ring(.0314, .1128, .4), ring(.0300, .1140, .8), ring(.0285, .1130)], [1., 1., .8, .4], [0.] * 4)
    skin([ring(.0285, .1110), ring(.0306, .1150), ring(.0326, .1180), ring(.0324, .1194), ring(.0308, .1194), ring(.0290, .1172), ring(.0262, .1110), ring(.0205, .1072), tip(.1060)],
         [.4, .8, 1., 1., 1., .85, .45, .25, .2], [0, 0, 0, .3, .8, .9, .7, 0, 0])
else:
    sys.exit('no such idea')
faces = [f for f in bm.faces if any(v in new for v in f.verts)]
bmesh.ops.triangulate(bm, faces=faces)
for f in bm.faces:                                       # everything in here looks forward or outward
    if any(v in new for v in f.verts):
        c = f.calc_center_median()
        back = c.y < .1125 and IDEA in ('hollow', 'copper') and math.hypot(c.x, c.z - MID) < .0275
        want = V((c.x, 0, c.z - MID)) * (-1. if back else 1.) + V((0, .02, 0))
        if f.normal.length and f.normal.dot(want) < 0:
            f.normal_flip()
P = [v.co.copy() for v in new]
print('face', sum(1 for f in bm.faces if any(v in new for v in f.verts)), 'edge', N)
bm.to_mesh(me)
bm.free()

# ------------------------------------------------------------ paint
sheet = np.zeros((S, S * 2, 3))
sheet[:, :S] = np.asarray(old, float) / 255
SS = 2
yy, xx = np.mgrid[0:S * SS, 0:S * SS]
x = ((xx + .5) / (S * SS) - .5) / .49 * WIDE
z = -((yy + .5) / (S * SS) - .5) / .49 * WIDE
q = np.stack([x, z], -1)
far, turn = np.hypot(x / 1.02, z / .98), np.arctan2(z, x)
grey = lambda c: c @ [.3, .59, .11]
strands = noise(np.stack([turn * 9, far / .006], -1), 1., 5) * .5 + noise(np.stack([turn * 22, far / .010], -1), 1., 6) * .5
# the fur beside it goes on without a seam: every direction has the colour of the edge there
paint_t = np.array([t for t, _ in coat])
paint_c = np.array([c for _, c in coat])
jit = turn + (noise(q, .0045, 9) - .5) * .5 * smooth(.0312, .0270, far)
jit = (jit + math.pi) % (2 * math.pi) - math.pi
fur_c = np.stack([np.interp(jit, paint_t, paint_c[:, i], period=2 * math.pi) for i in range(3)], -1)
fur_c = fur_c * (1 + (.34 * strands - .17) * smooth(.0318, .0290, far))[..., None]
black = np.array([.040, .034, .032])
if IDEA == 'hollow':
    lip = .0264 + .0044 * (strands - .5) + .0030 * (noise(np.stack([np.cos(turn), np.sin(turn)], -1), .45, 3) - .5)
    on = smooth(.0008, -.0008, far - lip)
    c = fur_c * (.78 + .22 * smooth(.0262, .0298, far))[..., None] * (1 - on)[..., None] + black * .3 * on[..., None]
elif IDEA == 'patch':
    rag = .0262 + .0052 * (strands - .5) + .0050 * (noise(np.stack([np.cos(turn), np.sin(turn)], -1), .45, 3) - .5)
    rag = rag - .0036 * np.exp(-((turn + 1.45) / .42) ** 2) - .0035 * np.exp(-((turn - 1.75) / .22) ** 2)          # a light chin, and a little flame on the forehead
    on = smooth(.0010, -.0010, far - rag)
    c = fur_c * (1 - on)[..., None] + (np.array([.078, .060, .052]) * (.55 + .9 * strands)[..., None]) * on[..., None]
elif IDEA == 'slate':
    sc = Scan(os.path.join(SCANS, 'stone_dark'), .3, 1.)
    s_ = grey(sc.at(x / .05, z / .05))
    s_ = s_ / s_.mean()
    c = np.array([.150, .170, .190]) * (.62 + .38 * s_)[..., None]
    wiped = smooth(.40, .85, noise(q @ np.array([[.9, -.5], [.5, .9]]) * [1, 2.6], .016, 2)) * smooth(.030, .022, far)          # chalk that was wiped away
    c = c + (np.array([.62, .62, .58]) * (wiped * (.5 + .5 * noise(q, .0012, 8)) * .30)[..., None])
    chip = smooth(.0268, .0290, far + .0016 * (noise(q, .0035, 7) - .5))
    c = c * (1 + .8 * chip * (.5 + .8 * noise(q, .003, 4)))[..., None]
    on = smooth(.0293, .0297, far)
    c = c * (1 - on)[..., None] + fur_c * on[..., None]
elif IDEA == 'black':
    on = smooth(.0006, -.0006, far - .0289 - .0012 * (strands - .5))
    c = fur_c * (1 - on)[..., None]
elif IDEA == 'copper':
    sc = Scan(os.path.join(SCANS, 'copper_pot-beaten'), 1., 1.)
    s_ = grey(sc.at(turn / (2 * math.pi) * 4, far / .05))
    s_ = s_ / s_.mean()
    c = np.array([.86, .44, .23]) * (.55 + .45 * s_)[..., None] * (.85 + .3 * noise(q, .006, 2))[..., None]
    soot = smooth(.0290, .0256, far + .0030 * (noise(q, .005, 3) - .5))
    c = c * (1 - soot)[..., None] + black * .4 * soot[..., None]
c = np.clip(c, 0, 1)
sheet[:, S:] = c.reshape(S, SS, S, SS, 3).mean((1, 3))
Image.fromarray((sheet * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'kitten.png'))

# ------------------------------------------------------------ one material
me.color_attributes.active_color = me.color_attributes['Col']
me.materials.clear()
me.materials.append(bpy.data.materials.new('Kitten'))
for p in me.polygons:
    p.material_index = 0
body.name = body.data.name = 'Kitten'
bpy.data.actions.remove(bpy.data.actions['rig_test'])

# ------------------------------------------------------------ where its face would sink into the floor, the head lies higher
head, scene = rig.pose.bones['head'], bpy.context.scene
rest = rig.data.bones['head'].matrix_local
pts = np.array([rest.inverted() @ p for p in P])
rig.animation_data_create()
for act in bpy.data.actions:
    rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    head.location = (0, 0, 0)
    lift, was = {}, {}
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        scene.frame_set(f)
        w = np.array(head.matrix)
        lift[f] = max(0., -.0015 - (pts @ w[2, :3] + w[2, 3]).min())
        was[f] = head.matrix.copy()                      # all of them before the first key, or every lift would add to the one before
    if max(lift.values()) <= 0:
        continue
    print(act.name, 'head lifted up to %.1f mm' % (1000 * max(lift.values())))
    for f, dz in lift.items():
        scene.frame_set(f)
        want = was[f].copy()
        want.translation.z += dz
        head.matrix = want
        head.keyframe_insert('location', frame=f)
rig.animation_data.action = None
head.location = (0, 0, 0)
print('all', len(body.data.polygons), 'triangles')
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True)
rig.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'kitten.glb'), export_format='GLB', use_selection=True, export_apply=False,
                          export_yup=True, export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
                          export_force_sampling=True, export_frame_step=1, export_anim_slide_to_zero=True, export_reset_pose_bones=True,
                          export_optimize_animation_size=True, export_def_bones=False, export_materials='EXPORT', export_image_format='NONE',
                          export_vertex_color='ACTIVE', export_all_vertex_colors=False)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index('--blend') + 1])
