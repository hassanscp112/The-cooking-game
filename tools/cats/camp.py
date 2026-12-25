"""The grown cats of the camp: the bodies are Scrapshift's, their heads stay bare, and where the screen was their face is black and round like the kitten's.
    python3 camp.py BODY OUT.glb [--blend FILE]            (Python with bpy 5.2 and numpy; about 40 seconds)
    BODY: cat    the slim one that is all fur (3_quiet_cat)
          peg    the one with the metal foreleg (2_copper). In this world somebody carved it a wooden one
The originals: project files, cats/from-scrapshift/ (not in this public repository). Their furs are painted by coats.py afterwards.
Metres; in here +Y is forward and +Z up."""
import math
import os
import sys

import bpy                       # before bmesh, which comes with it
import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector as V

BODY, OUT = sys.argv[1:3]
CATS = os.environ.get('CATS', '/mnt/project-files/cats/from-scrapshift')
WHAT = {
    # its file, the names in it, how much of the fur's triangles stay, how large its head becomes, its face: how high the middle is, how far in front
    'cat': dict(file='3_quiet_cat/source/copper_v2.blend', body='CopperV2Body', rig='CopperV2Rig', keeps=.33, head=1.16),
    'peg': dict(file='2_copper/source/copper_overhaul.blend', body='Body', rig='CopperRig', keeps=.36, head=1.10),
}[BODY]
CLIPS = {'trot': 'run', 'jump_up': 'pounce'}             # the names the kitten has for them
LEAVE = ('carry_cradle', 'carry_bundle', 'carry_perch', 'carry_scruff', 'rig_test', 'hiss_arch', 'jump_down', 'sleep')
FPS = 30

bpy.ops.wm.open_mainfile(filepath=os.path.join(CATS, WHAT['file']))
scene = bpy.context.scene
scene.render.fps = FPS                                  # one of the two files runs at 24, and its clips would come out slower
body, rig = bpy.data.objects[WHAT['body']], bpy.data.objects[WHAT['rig']]
me = body.data
rig.animation_data_create()
rig.animation_data.action = None
for b in rig.pose.bones:
    b.matrix_basis.identity()


def only(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def smooth(t):
    t = max(0., min(1., t))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------ the fur alone, with fewer triangles
def loops(bm):
    """the edges of the holes, each one a ring of vertices in its order"""
    out, seen = [], set()
    for v in bm.verts:
        if not v.is_boundary or v in seen:
            continue
        ring, k = [], v
        while k is not None:
            seen.add(k)
            ring.append(k)
            k = next((e.other_vert(k) for e in k.link_edges if e.is_boundary and e.other_vert(k) not in seen), None)
        out.append(ring)
    return out


bm = bmesh.new()
bm.from_mesh(me)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index], context='FACES')
bmesh.ops.triangulate(bm, faces=bm.faces)
holes = loops(bm)
front = max(holes, key=lambda r: sum(v.co.y for v in r) / len(r))
stump = min(holes, key=lambda r: sum(v.co.z for v in r) / len(r)) if BODY == 'peg' else []
if len(front) > 40:                                      # every second vertex of a very fine edge goes into its neighbour
    bmesh.ops.weld_verts(bm, targetmap={front[i + 1]: front[i] for i in range(0, len(front) - 1, 2)})
bm.verts.index_update()
bm.verts.ensure_lookup_table()
keep = [v.index for r in loops(bm) for v in r]
bm.to_mesh(me)
bm.free()
g = body.vertex_groups.new(name='rim')
g.add(keep, 1., 'REPLACE')
only(body)
m = body.modifiers.new('fewer', 'DECIMATE')
m.ratio, m.use_collapse_triangulate = WHAT['keeps'], True
m.vertex_group, m.invert_vertex_group = 'rim', True
while body.modifiers[0] != m:
    bpy.ops.object.modifier_move_up(modifier=m.name)
bpy.ops.object.modifier_apply(modifier=m.name)
body.vertex_groups.remove(body.vertex_groups['rim'])
bpy.ops.object.mode_set(mode='EDIT')                     # laid out anew: some of the old picture's seams went with the triangles
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.010, area_weight=0., correct_aspect=True, scale_to_bounds=False)
bpy.ops.uv.pack_islands(rotate=True, margin=.010)
bpy.ops.object.mode_set(mode='OBJECT')
print(BODY, 'fur', len(me.polygons))

# ------------------------------------------------------------ a larger head, so that one can read its face from where a cook stands
bones = rig.data.bones
neck = bones['head'].head_local.copy()
skull = {body.vertex_groups[n].index for n in ('head', 'ear_l', 'ear_r')}
for v in me.vertices:
    w = sum(x.weight for x in v.groups if x.group in skull)
    v.co = v.co.lerp(neck + (v.co - neck) * WHAT['head'], w)
only(rig)
bpy.ops.object.mode_set(mode='EDIT')
for n in ('head', 'ear_l', 'ear_r'):
    e = rig.data.edit_bones[n]
    e.use_connect = False
    for end in ('head', 'tail'):
        setattr(e, end, neck + (getattr(e, end) - neck) * WHAT['head'])
bpy.ops.object.mode_set(mode='OBJECT')

# ------------------------------------------------------------ one sheet: on the left the fur, on the right the face from in front (and the wooden leg)
bm = bmesh.new()
bm.from_mesh(me)
uvs, deform = bm.loops.layers.uv.active, bm.verts.layers.deform.active
for f in bm.faces:
    f.smooth = True
    for l in f.loops:
        l[uvs].uv = (l[uvs].uv.x * .5, l[uvs].uv.y)
holes = loops(bm)
edge = max(holes, key=lambda r: sum(v.co.y for v in r) / len(r))
c = np.array([v.co for v in edge])
MID = V((0, 0, (c[:, 2].min() + c[:, 2].max()) / 2))
FAR = c[:, 1].max()
RX, RZ = np.abs(c[:, 0]).max(), (c[:, 2].max() - c[:, 2].min()) / 2
WIDE = max(RX, RZ) * 1.04                                # half as much as the right half of the sheet shows
turn_of = lambda v: math.atan2((v.co.z - MID.z) / RZ, v.co.x / RX)
edge.sort(key=turn_of)
head = body.vertex_groups['head'].index
face = []                                                # its faces


def ring(k, y, own=1.):
    """k: how wide, 1 is the edge itself; y: how far in front of it; own: 0 follows the edge, 1 is an even oval"""
    out = []
    for e in edge:
        t = turn_of(e)
        even = V((math.cos(t) * RX * k, FAR + y, MID.z + math.sin(t) * RZ * k))
        like = V((e.co.x * k, e.co.y + y, MID.z + (e.co.z - MID.z) * k))
        v = bm.verts.new(like.lerp(even, own))
        v[deform][head] = 1.
        out.append(v)
    return out


rows = [edge, ring(.985, .0028, .4), ring(.955, .0062, .8), ring(.925, .0074), ring(.900, .0070), ring(.880, .0060), [bm.verts.new((0, FAR + .0060, MID.z))]]
rows[-1][0][deform][head] = 1.
n = len(edge)
for a, b in zip(rows, rows[1:]):
    for k in range(n):
        q = list(dict.fromkeys([a[k], a[(k + 1) % n], b[(k + 1) % len(b)], b[k % len(b)]]))
        f = bm.faces.new(q)
        f.smooth = True
        face.append(f)
for f in face:
    for l in f.loops:
        p = l.vert.co
        l[uvs].uv = (.75 + p.x / WIDE * .245, .5 + (p.z - MID.z) / WIDE * .49)
    f.normal_update()
    p = f.calc_center_median()
    if f.normal.dot(V((p.x, .02, p.z - MID.z))) < 0:
        f.normal_flip()
points = [v.co.copy() for r in rows[1:] for v in r]


# ------------------------------------------------------------ the carved leg: a leather cup on the stump, a turned shaft with an iron band, a wooden paw
def put(p, bone):
    v = bm.verts.new(p)
    if bone not in body.vertex_groups:
        body.vertex_groups.new(name=bone)
    v[deform][body.vertex_groups[bone].index] = 1.
    return v


def lathe(line, sides, bone, u0, u1, v0, v1, turn=0.):
    """line: (middle, half width, half depth) from above to below. Its picture lies in that corner of the sheet"""
    rings = []
    for mid, w, d in line:
        rings.append([put(mid + V((math.cos(turn + 2 * math.pi * k / sides) * w, math.sin(turn + 2 * math.pi * k / sides) * d, 0)), bone) for k in range(sides)])
    long = [0.]
    for a, b in zip(line, line[1:]):
        long.append(long[-1] + (a[0] - b[0]).length + abs(a[1] - b[1]) * .5)
    for i in range(len(rings) - 1):
        for k in range(sides):
            f = bm.faces.new([rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % sides], rings[i][(k + 1) % sides]])
            f.smooth = True
            for l, (r, s) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
                l[uvs].uv = (u0 + (u1 - u0) * s / sides, v1 + (v0 - v1) * long[r] / long[-1])
    for r, top in ((rings[0], True), (rings[-1], False)):
        f = bm.faces.new(r if top else r[::-1])
        for l in f.loops:
            l[uvs].uv = ((u0 + u1) / 2 + (l.vert.co.x - line[0][0].x) * .4, (v1 if top else v0) + (-1 if top else 1) * .004)
    return rings


if BODY == 'peg':
    # The sheet's right half has room in its corners: the oval leaves them free. Three strips of it
    elbow, wrist, ball = (bones[k].head_local.copy() for k in ('forearm_l', 'paw_l', 'toes_l'))
    top = V((elbow.x, .0995, .1235))
    down = lambda t: top.lerp(wrist, t)
    lathe([(down(0.) + V((0, 0, .003)), .0150, .0170), (down(.02), .0168, .0186), (down(.20), .0150, .0162), (down(.42), .0122, .0128), (down(.45), .0108, .0112)], 9, 'forearm_l', .505, .620, .925, .995)
    lathe([(down(.40), .0088, .0092), (down(.55), .0094, .0098), (down(.60), .0074, .0078), (down(.80), .0070, .0074), (down(.90), .0084, .0088), (down(1.0), .0082, .0086), (down(1.05), .0060, .0062)], 8, 'forearm_l', .505, .620, .005, .075)
    lathe([(V((wrist.x, wrist.y, wrist.z + .0045)), .0062, .0066), (V((wrist.x, wrist.y + .002, wrist.z - .004)), .0092, .0092), (V((wrist.x, wrist.y + .003, wrist.z - .014)), .0082, .0084),
           (V((wrist.x, ball.y + .001, .0170)), .0098, .0110), (V((wrist.x, ball.y + .004, .0090)), .0122, .0150), (V((wrist.x, ball.y + .005, .0022)), .0124, .0158), (V((wrist.x, ball.y + .005, .0004)), .0108, .0140)],
          9, 'paw_l', .880, .995, .905, .995)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)        # the game draws the outside only
print('edges between two faces that look to different sides', sum(1 for e in bm.edges if len(e.link_faces) == 2 and not e.is_contiguous))
bm.to_mesh(me)
bm.free()
print('all', len(me.polygons), 'triangles; the face', len(edge), 'round, middle %.4f high, front %.4f, %.4f x %.4f; the sheet shows %.4f' % (MID.z, FAR + .0060, RX, RZ, WIDE))

# ------------------------------------------------------------ colours come from coats.py; every picture lies on one material
if 'Prosthetic' in bpy.data.objects:
    bpy.data.objects.remove(bpy.data.objects['Prosthetic'])
me.materials.clear()
me.materials.append(bpy.data.materials.new('Cat'))
for p in me.polygons:
    p.material_index = 0
body.name = me.name = 'Cat'
col = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER') if 'Col' not in me.color_attributes else me.color_attributes['Col']
for d in col.data:
    d.color = (1., 0., 0., 1.)
me.color_attributes.active_color = col

for v in me.vertices:                                    # four bones a vertex and no more: the game would choose for itself which to forget, and the seams would open
    all_ = sorted(((x.weight, x.group) for x in v.groups if x.weight > 0), reverse=True)
    most = sum(w for w, _ in all_[:4])
    for i, (w, k) in enumerate(all_):
        if i < 4:
            body.vertex_groups[k].add([v.index], w / most, 'REPLACE')
        else:
            body.vertex_groups[k].remove([v.index])

# ------------------------------------------------------------ clips
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'poses.py'), encoding='utf-8').read())
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=False,
                          export_yup=True, export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
                          export_force_sampling=True, export_frame_step=1, export_anim_slide_to_zero=True, export_reset_pose_bones=True,
                          export_optimize_animation_size=True, export_def_bones=False, export_materials='EXPORT', export_image_format='NONE',
                          export_vertex_color='ACTIVE', export_all_vertex_colors=False)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index('--blend') + 1])
