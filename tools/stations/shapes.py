"""The bodies of the four side stations, and the lamp on a post for the bakers: shapes only, make.py paints them.
Everything is written in the table's own x and z (metres, y up), the same numbers as in game/core/table.gd: 1.44 x 0.72 m of
working surface, 0.88 m high. What is agreed with the parts that work on them stands in game/stations/README.md."""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'cart'))
import bpy
import numpy as np
from mathutils import Vector, geometry

from cartlib import RNG, Part, lerp, ngon, rect, unit, v3

W, D, H = .72, .36, .88
UP = v3(0, 0, 1)


def P(x, h, z):
    """a place on the table (x, height, z) -> where Blender has it"""
    return v3(x, -z, h)


# ------------------------------------------------------------ small helpers

def loft(p, rows, mat, closed=True, top=None, bottom=False, smooth=False, tone=.5, flip=False):
    """Skin over rows of points, from low to high, seen from outside running to the left. `top`: paint for a lid on the last row."""
    n = len(rows[0])
    V = np.vstack(rows)
    m = n if closed else n - 1
    L = np.zeros((len(rows), n + 1))
    for j, r in enumerate(rows):
        for i in range(1, n + 1):
            L[j, i] = L[j, i - 1] + np.linalg.norm(np.asarray(r[i % n]) - r[i - 1])
    hs = [0.]
    for j in range(1, len(rows)):
        hs.append(hs[-1] + float(np.mean(np.linalg.norm(np.asarray(rows[j]) - rows[j - 1], axis=1))))
    F, UV = [], []
    for j in range(len(rows) - 1):
        for i in range(m):
            k = (i + 1) % n
            q = [j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i]
            t = [(hs[j], L[j, i]), (hs[j], L[j, i + 1]), (hs[j + 1], L[j + 1, i + 1]), (hs[j + 1], L[j + 1, i])]
            keep = [a for a in range(4) if np.linalg.norm(V[q[a]] - V[q[(a + 1) % 4]]) > 1e-5]
            if len(keep) < 3:
                continue
            q, t = [q[a] for a in keep], [t[a] for a in keep]
            F.append(q[::-1] if flip else q)
            UV.append(t[::-1] if flip else t)
    p.add(V, F, UV, mat, smooth=smooth, tone=tone)
    if top:
        lid(p, rows[-1], top, tone=tone, down=flip)
    if bottom:
        lid(p, rows[0], mat, tone=tone, down=not flip)


def lid(p, pts, mat, tone=.5, down=False):
    """a flat piece inside a line of points"""
    pts = [np.asarray(q, float) for q in pts]
    n = np.zeros(3)
    for i in range(len(pts)):
        n += np.cross(pts[i], pts[(i + 1) % len(pts)])
    n = unit(n) * (-1 if down else 1)
    x = unit(pts[1] - pts[0])
    y = np.cross(n, x)
    flat = [(float(np.dot(q, x)), float(np.dot(q, y))) for q in pts]
    F, UV = [], []
    for t in geometry.tessellate_polygon([[Vector((a, b, 0)) for a, b in flat]]):
        t = list(t)
        a, b, c = (flat[k] for k in t)
        s = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(s) < 1e-9:
            continue
        if s < 0:
            t = t[::-1]
        F.append(t)
        UV.append([flat[k] for k in t])
    p.add(pts, F, UV, mat, tone=tone)


def turn_round(p):
    """At the stump and the hearth the cook stands at the table's -z and looks over the food at the fire. Both are written with z growing
    towards the cook, as it is easier to think, and turned here at the end: z changes its sign, x stays."""
    p.V = [np.asarray(v, float) * np.array([1, -1, 1]) for v in p.V]
    p.F = [list(f)[::-1] for f in p.F]
    p.UV = [list(u)[::-1] for u in p.UV]


def round_rect(hx, hz, r, n, start=0.):
    """n places round a rectangle with round corners and which way is out there; runs so that `loft` faces outwards"""
    a, b = hx - r, hz - r
    legs = [('l', 2 * b), ('c', math.pi / 2 * r), ('l', 2 * a), ('c', math.pi / 2 * r)] * 2
    full = sum(l for _, l in legs)
    out = []
    for i in range(n):
        s = ((i / n + start) % 1.) * full
        x, z, face = hx, b, 0.                               # begins at +x, runs over the back (-z), -x, the front
        for k, (what, l) in enumerate(legs):
            quarter = k // 2
            if s <= l or k == 7:
                break
            s -= l
        c = [(a, -b), (-a, -b), (-a, b), (a, b)][quarter]    # the corner at the end of this side
        th = quarter * math.pi / 2                           # this side looks to (cos, -sin)
        nx, nz = math.cos(th), -math.sin(th)
        if what == 'l':
            tx, tz = nz, -nx                                 # along the side
            tx, tz = -math.sin(th), -math.cos(th)
            half = b if quarter % 2 == 0 else a
            out.append((np.array([c[0] + nx * r - tx * (l - s), c[1] + nz * r - tz * (l - s)]), np.array([nx, nz])))
        else:
            t = th + s / r
            nx, nz = math.cos(t), -math.sin(t)
            out.append((np.array([c[0] + nx * r, c[1] + nz * r]), np.array([nx, nz])))
    return out


def plank(p, a, b, w, t, up=UP, mat='oak', bev=.0, ends=True, tone=.5, seg=1):
    """a board without the costly little chamfers at its ends"""
    p.sweep([lerp(np.asarray(a, float), np.asarray(b, float), k / seg) for k in range(seg + 1)], rect(w, t, bev), up, mat, cap=0, caps=ends, tone=tone)


def rod(p, pts, radii, n=5, mat='bark', up=(1, 0, 0), smooth=True, caps=True, tone=.5):
    """a branch: thickness at each point"""
    pts = [np.asarray(q, float) for q in pts]
    L = [0.]
    for i in range(1, len(pts)):
        L.append(L[-1] + np.linalg.norm(pts[i] - pts[i - 1]))
    t = [l / L[-1] for l in L]
    p.sweep(pts, ngon(1, n), up, mat, scale=lambda s: (float(np.interp(s, t, radii)),) * 2, cap=0, smooth=smooth, caps=caps, tone=tone)


def carve(p, first, tools):
    """takes the shapes `tools` (closed Parts) out of all that was added to p since piece number `first`"""
    mats = {}
    def ob(part, lo=0):
        me = bpy.data.meshes.new('t')
        V = np.vstack(part.V)
        F = part.F[lo:]
        me.from_pydata([tuple(v) for v in V], [], F)
        for m in part.M[lo:]:
            if m not in mats:
                mats[m] = bpy.data.materials.new('carve_' + m)
        names = sorted(set(part.M[lo:]))
        for m in names:
            me.materials.append(mats[m])
        me.polygons.foreach_set('material_index', [names.index(m) for m in part.M[lo:]])
        import bmesh
        b = bmesh.new()
        b.from_mesh(me)
        bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context='VERTS')
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5)
        b.to_mesh(me)
        b.free()
        o = bpy.data.objects.new('t', me)
        bpy.context.scene.collection.objects.link(o)
        return o
    body = ob(p, first)
    dead = [body]
    for t in tools:
        c = ob(t)
        dead.append(c)
        m = body.modifiers.new('cut', 'BOOLEAN')
        m.operation, m.solver, m.object = 'DIFFERENCE', 'EXACT', c
    dg = bpy.context.evaluated_depsgraph_get()
    e = body.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(e)
    names = [m.name.replace('carve_', '').split('.')[0] for m in me.materials]
    V = np.array([v.co for v in me.vertices])
    F = [list(q.vertices) for q in me.polygons]
    M = [names[q.material_index] for q in me.polygons]
    for k in ('F', 'UV', 'M', 'A', 'S'):
        del getattr(p, k)[first:]
    for f, m in zip(F, M):
        q = V[f]
        nn = np.zeros(3)
        for i in range(len(q)):
            nn += np.cross(q[i], q[(i + 1) % len(q)])
        a = int(np.argmax(np.abs(nn)))
        uv = [(float(v[(a + 1) % 3]), float(v[(a + 2) % 3])) for v in q]
        p.add(q, [list(range(len(f)))], [uv], m, seed=.5)
    for o in dead:
        bpy.data.objects.remove(o, do_unlink=True)


def lantern(p, x, h, z, turn=0., hang=True, big=1.0):
    """The little brother of the cart's lanterns; (x, h, z) is the middle of its flame. Five bars, upright only: a hoop round
    them would draw crosses on the panes. Hanging, its ring is 0.20 m above the flame."""
    c = P(x, h - .085 * big, z)
    n = 8
    r0 = v3(math.cos(turn), math.sin(turn), 0)
    k = lambda pr: [(r * big, q * big) for r, q in pr]
    p.lathe(k([(0, 0), (.066, 0), (.070, .020), (.052, .030)]), n, c, UP, 'iron', False, ref=r0)
    p.lathe(k([(.050, .158), (.082, .150), (.036, .198), (.021, .224), (0, .236)]), n, c, UP, 'iron', False, ref=r0)
    p.lathe(k([(.054, .029), (.054, .158)]), n, c, UP, 'horn', False, seed=.5, ref=r0)
    for i in range(5):
        a = turn + 2 * math.pi * i / 5
        d = v3(math.cos(a), math.sin(a), 0)
        p.sweep([c + d * .059 * big + UP * .022 * big, c + d * .059 * big + UP * .160 * big], rect(.015, .011, 0), d, 'iron', cap=0, caps=False)
    if hang:
        p.ring(c + UP * .252 * big, v3(math.cos(turn + .5), math.sin(turn + .5), 0), .021, .0052, 6, 3, 'iron')


# ------------------------------------------------------------ mortar and cold food: a big old stump

SW, SD = 1.05, .45                                          # half of the stump's top: two old trees that grew into one


def stump():
    """z grows towards the cook in here, see turn_round"""
    p = Part('Stump')
    W, D = SW, SD
    RNG.seed(5)
    n = 48
    ring = round_rect(W, D, .20, n)
    full = np.array([q for q, _ in ring])
    face = np.array([f for _, f in ring])
    ang = np.array([math.atan2(q[1] / D, q[0] / W) for q in full])
    # toes: where a root goes into the ground the bark comes out. The side at -x stays straight, the butcher's block touches it
    toes = [(-.35, .20, .30), (.42, .15, .22), (1.18, .13, .26), (2.02, .15, .24), (-.98, .19, .26), (-1.72, .22, .28), (-2.35, .17, .22)]
    def toe(a):
        return max(d * math.exp(-(((a - m + math.pi) % (2 * math.pi) - math.pi) / w) ** 2) for m, d, w in toes)
    push = np.array([toe(a) for a in ang])
    ridge = np.array([RNG.uniform(-.010, .013) for _ in range(n)])
    back = np.clip((-full[:, 1] - D + .16) / .16, 0, 1) * np.clip((W - .10 - np.abs(full[:, 0] - .05)) / .2, 0, 1)      # behind, the part that broke off stands out further
    flat = face[:, 0] < -.75
    keep = np.clip((-face[:, 0] - .35) / .55, 0, 1) ** .5
    def row(h, out, toes_, j=0):
        o = out + ridge * (1 + .4 * math.sin(j * 2.1)) + push * toes_ + back * .085
        o = np.minimum(np.maximum(o, .012), .018 + .30 * (1 - keep))
        q = full + face * o[:, None]
        return [P(x, h, z) for x, z in q]
    rows = [row(-.07, .100, 1.65, 0), row(.05, .062, 1.25, 1), row(.17, .038, .74, 2), row(.36, .016, .32, 3), row(.60, .006, .14, 4), row(.80, .022, .08, 5), row(.866, .016, .06, 6)]
    loft(p, rows, 'bark')
    inner = [P(x, H, z) for x, z in full + face * np.where(flat, .002, np.maximum(back * .06, .004))[:, None]]
    loft(p, [rows[-1], inner], 'rind')
    lid(p, inner, 'stump_top')
    # what tore when the tree went over: a comb of splinters along the edge that looks at the cart. Low enough to see the fire over it
    # and to reach over it from the counter, and highest beside the branch
    for x, w, high, lean, z in ((-.690, .085, .040, .01, .004), (-.600, .110, .085, -.02, .010), (-.495, .100, .060, .02, .0), (-.400, .075, .050, .01, .0), (-.315, .100, .105, -.02, .012), (-.225, .070, .065, .015, -.004), (-.130, .125, .165, .035, .016), (-.040, .070, .090, .02, -.006), (.045, .110, .070, .03, .010),
                                (.140, .105, .150, -.03, .004), (.235, .085, .115, .0, .014), (.330, .110, .235, .035, .010), (.425, .080, .145, .01, .002), (.515, .100, .100, -.02, .008), (.610, .090, .130, .02, .002), (.700, .080, .060, .01, .006)):
        a = P(x, H - .035, -D - .034 - z)
        top = P(x + lean, H + high, -D - .044 - z * 1.6)
        p.sweep([a, lerp(a, top, .55), top], rect(w * 1.35, .058, 0), (0, 1, 0), 'splinter', scale=lambda s: (float(np.interp(s, [0, .55, 1], [1, .84, .13])), float(np.interp(s, [0, 1], [1, .3]))), cap=0, caps=False, tone=RNG.uniform(.3, .8))
    # roots that crawl away, flat enough to walk over: the longest at the end where nobody works
    for a, l, bend, r in ((-.42, .50, .5, .064), (-1.06, .34, -.6, .056), (-1.80, .36, .5, .060), (.50, .34, -.5, .050), (1.95, .22, .4, .042)):
        i = int(np.argmin(np.abs((ang - a + math.pi) % (2 * math.pi) - math.pi)))
        s, d = full[i] + face[i] * .07, face[i]
        side = np.array([-d[1], d[0]])
        pts = [P(*(lambda q, h: (q[0], h, q[1]))(s + d * l * t + side * bend * l * .30 * math.sin(t * 2.6), h)) for t, h in ((0, .13), (.25, .085), (.5, .050), (.75, .018), (1, -.05))]
        rod(p, pts, [r * 1.25, r, r * .85, r * .62, r * .3], 5, 'bark', (0, 0, 1), caps=False)
    # tree fungus, like three small shelves
    for a, h, r in ((-.30, .60, .105), (-.10, .47, .125), (-.34, .345, .085)):
        i = int(np.argmin(np.abs(ang - a)))
        c, d = full[i] + face[i] * .012, face[i]
        side = np.array([-d[1], d[0]])
        edge = [c + d * r * math.sin(math.pi * k / 6) * .95 + side * r * math.cos(math.pi * k / 6) for k in range(7)]
        up = [P(q[0], h + .012, q[1]) for q in edge]
        top = [P(*(lambda q: (q[0], h + .040, q[1]))(c + (q - c) * .45)) for q in edge]
        low = [P(*(lambda q: (q[0], h - .035, q[1]))(c + (q - c) * .35)) for q in edge]
        loft(p, [low, up, top], 'fungus', closed=False, tone=RNG.random())
        lid(p, top, 'fungus', down=False)
    # one branch still lives a little, bends over the table and carries the lantern, at the cook's far left
    b = [P(x + W - .72, h, z - D + .36) for x, h, z in ((.50, .58, -.40), (.575, .98, -.475), (.615, 1.32, -.485), (.665, 1.62, -.455), (.655, 1.86, -.385), (.575, 1.965, -.29), (.455, 1.945, -.215), (.385, 1.985, -.165))]
    rod(p, b, [.062, .047, .038, .032, .027, .021, .015, .007], 6, 'bark', (1, 0, 0), caps=False)
    rod(p, [b[2] + UP * .05, b[2] + v3(.075, .05, .16), b[2] + v3(.10, .13, .25)], [.017, .013, .004], 4, 'bark', caps=False)
    rod(p, [b[4], b[4] + v3(.045, .06, .13), b[4] + v3(.02, .12, .24)], [.014, .010, .003], 4, 'bark', caps=False)
    lantern(p, .89, 1.655, -.365, .3)
    p.sweep([P(.89, 1.95, -.365), P(.89, 1.835, -.365)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    turn_round(p)
    return p


# ------------------------------------------------------------ dough: a floury trough

def trough():
    p = Part('Trough')
    RNG.seed(21)
    x0, x1 = -.72, 1.045
    # the lid one works on: three wide old boards
    z = -D
    for w in (.262, .205, .253):
        plank(p, P(-W + RNG.uniform(0, .010), H - .021, z + w / 2), P(W - .002, H - .021, z + w / 2), w, .042, UP, 'pale', tone=RNG.uniform(.35, .7))      # make.py draws the joints: a real gap is thinner than a dot and flickers
        z += w
    # the long sides lean out: 0.835 high at the rim, 0.58 at the floor
    top, low, t = .312, .205, .030
    for s in (-1, 1):
        q = [P(x0, .835, s * top), P(x1, .835, s * top)]
        a = [P(x0, .56, s * low), P(x0, .835, s * top), P(x0, .835, s * (top - t)), P(x0, .60, s * (low - t + .035))]
        b = [v + v3(x1 - x0, 0, 0) for v in a]
        F = [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3]]
        uv = [[(0, 0), (1.76, 0), (1.76, .3), (0, .3)], [(0, .3), (1.76, .3), (1.76, .33), (0, .33)], [(0, .4), (1.76, .4), (1.76, .65), (0, .65)]]
        if s < 0:
            F, uv = [f[::-1] for f in F], [u[::-1] for u in uv]
        p.add(a + b, F, uv, 'oak', tone=.45 + .2 * s)
    p.add([P(x0, .60, -low), P(x1, .60, -low), P(x1, .60, low), P(x0, .60, low)], [[3, 2, 1, 0]], [[(0, .4), (1.76, .4), (1.76, 0), (0, 0)]], 'pale', tone=.6)
    p.add([P(x0, .555, -low), P(x1, .555, -low), P(x1, .555, low), P(x0, .555, low)], [[0, 1, 2, 3]], [[(0, 0), (1.76, 0), (1.76, .4), (0, .4)]], 'dark', tone=.5)
    # inner wall between the closed part and the open flour
    p.board(P(.708, .60, 0), P(.708, .838, 0), .60, .026, (1, 0, 0), 'oak', 0, 1, taper=(1.0, 1), cap=0)
    # the two ends: thick boards with ears to carry it by
    for x, s in ((x0 - .022, -1), (x1 + .016, 1)):
        hi = .875 if s < 0 else .905
        ears = [(-.17, .505), (.17, .505), (.245, .60), (.325, .79), (.405, .835), (.415, hi - .02), (.375, hi), (.23, hi - .012), (.13, hi - (.004 if s < 0 else .030)), (-.13, hi - (.004 if s < 0 else .030)), (-.23, hi - .012), (-.375, hi), (-.415, hi - .02), (-.405, .835), (-.325, .79), (-.245, .60)]
        if s < 0:                                            # this one ends under the lid
            ears = [(-.17, .505), (.17, .505), (.245, .60), (.318, .79), (.345, .836), (-.345, .836), (-.318, .79), (-.245, .60)]
        p.prism(ears, .044, P(x, 0, 0), (0, 1, 0), (0, 0, 1), 'oak', .006, tone=.35)
    # grips at the closed end
    p.sweep([P(x0 - .02, .725, 0), P(x0 - .085, .735, 0), P(x0 - .125, .752, 0)], rect(.26, .056, .016), UP, 'oak', scale=lambda s: (lerp(1, .80, s), lerp(1, .8, s)), cap=0, tone=.3)
    # legs: four branches as they grew, none like the other
    for x, z, bow, r in ((-.50, -.19, .045, .043), (-.53, .20, -.05, .046), (.83, -.19, -.05, .045), (.80, .20, .04, .042)):
        sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1)
        pts = [P(x, .60, z), P(x + bow * .8, .42, z + sz * .055), P(x + sx * .05 + bow, .22, z + sz * .050), P(x + sx * .085, .06, z + sz * .095), P(x + sx * .105, -.06, z + sz * .115)]
        rod(p, pts, [r * 1.15, r * .92, r, r * .84, r * .95], 6, 'bark_thin', (1, 0, 0), caps=False)
    # a wooden rod from the far side bends over the open flour and carries the lantern
    a = [P(.93, .52, .30), P(.945, .90, .385), P(.965, 1.30, .420), P(.955, 1.66, .425), P(.895, 1.88, .400), P(.785, 1.950, .355), P(.665, 1.915, .305), P(.625, 1.880, .285)]
    rod(p, a, [.026, .025, .023, .021, .018, .015, .011, .005], 5, 'rod', (1, 0, 0), caps=False)
    for h in (.62, .79):                                     # tied to the trough
        k = lerp(a[0], a[1], (h - .52) / .38)
        p.ring(k, unit(a[1] - a[0]), .030, .008, 6, 3, 'rope')
    lantern(p, .665, 1.615, .305, 1.0)
    p.sweep([P(.665, 1.915, .305), P(.665, 1.795, .305)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    # a little hand broom for the flour hangs at the cook's side of the open end
    k = P(1.085, .80, -.20)
    p.nail(P(1.080, .825, -.20), (1, 0, 0), .011, .030, 5)
    p.sweep([k + UP * .015 + v3(.02, 0, 0), k - UP * .12 + v3(.018, 0, 0)], ngon(.012, 5), (0, 1, 0), 'rod', cap=0, smooth=True)
    p.sweep([k - UP * .11 + v3(.018, 0, 0), k - UP * .17 + v3(.02, 0, 0), k - UP * .285 + v3(.026, -.012, 0)], ngon(1, 6, .034, .020), (1, 0, 0), 'straw', scale=lambda s: (lerp(.55, 1.5, s), lerp(.7, 1.1, s)), cap=0, smooth=True)
    return p


# ------------------------------------------------------------ rice and dolma: a low clay hearth

# It is the biggest of the side stations, 2.10 x 0.90 m (Hassan, 2027-01-01: "make the dolma place bigger"). z grows towards the cook in all of these
HW, HD = 1.05, .45
STOVE = (-1.49, .03)                                         # middle of the stove the clay goes round: 0.44 m from the end of the boards
STEP = (1.35, .12)                                           # and of the round step at the other end
NICHES = (-.70, .0, .70)                                     # what is open to the cook: split wood beside the stove, cloths, jars
BEHIND = -.58                                                # one more at the back
CLOTHS = ((-.084, .100, .042), (.000, .096, .044), (.084, .101, .041), (-.043, .169, .041), (.044, .171, .044))      # rolled up in their basket: x and height in it, radius
TRAYS = ((.16, .60, 1.), (.70, .565, .74))                   # the trays on its back: x, height, how big


def arch(x, wide, high, foot, deep, front=.42):
    """what is taken out of the clay for a niche: a low round arch, open to the front, which is at z = front"""
    t = Part('tool')
    hw = wide / 2
    line = [(-hw, foot), (hw, foot), (hw, foot + high * .55)] + [(hw * math.cos(a), foot + high * .55 + high * .45 * math.sin(a)) for a in (math.pi * k / 6 for k in range(1, 6))] + [(-hw, foot + high * .55)]
    rows = []
    for z, s in ((front - deep, .90), (front + .28, 1.04)):
        rows.append([P(x + a * s, foot + (b - foot) * s, z) for a, b in line])
    loft(t, rows, 'clay_dark', top='clay_dark', bottom=True, flip=False)
    return t


def clay():
    """z grows towards the cook in here, see turn_round"""
    p = Part('Hearth')
    RNG.seed(9)
    W, D = HW, HD
    # the body: thrown up by hand, wider at the ground, round at the corners
    def row(h, out, r, wob=0., k=0):
        """once round it: three points on each corner, the same ones at every height, or thin slivers run down the clay there"""
        w, d = W + out, D + out
        q = []
        for cx, cz, a0, side in ((1, 1, 0, 6), (-1, 1, 90, 2), (-1, -1, 180, 6), (1, -1, 270, 2)):      # side: points on the way to the next corner
            m = np.array([cx * (w - r), cz * (d - r)])
            for g in (0, 45, 90):
                f = np.array([math.cos(math.radians(a0 + g)), math.sin(math.radians(a0 + g))])
                q.append((m + f * r, f))
            f = q[-1][1]
            to = q[-1][0] + (np.array([-2 * (w - r), 0]) if side == 6 and cz > 0 else np.array([2 * (w - r), 0]) if side == 6 else np.array([0, -2 * (d - r)]) if cx < 0 else np.array([0, 2 * (d - r)]))
            q += [(lerp(q[-1][0], to, i / (side + 1)), f) for i in range(1, side + 1)] if side else []
        return [P(a[0] + f[0] * wob * math.sin(i * 1.9 + k), h, a[1] + f[1] * wob * math.sin(i * 1.9 + k)) for i, (a, f) in enumerate(q[::-1])]
    rows = [row(-.07, .100, .20, .014, 0), row(.055, .088, .20, .014, 1), row(.13, .050, .17, .011, 2), row(.45, .020, .14, .009, 3), row(.845, .022, .08, .003, 5), row(H - .001, .012, .05, 0, 0)]
    loft(p, rows, 'clay', top='clay', bottom=True)
    back = arch(BEHIND, .46, .42, .10, .30, D + .06)         # one more on the side nobody works at, for the wood that dries there
    back.V = [np.asarray(v, float) * np.array([1, -1, 1]) for v in back.V]
    back.F = [list(f)[::-1] for f in back.F]
    carve(p, 0, [arch(x, .50, h, .085, .40, D + .06) for x, h in zip(NICHES, (.47, .45, .465))] + [back])
    # the low wall behind the worktop, with a hump the lantern stands on. It goes down to the ground and is what one sees from behind
    line = [(-W - .055, -.07), (W + .055, -.07), (W + .034, .30), (W + .018, .885), (.88, .910), (.55, .930), (.24, .980), (.075, 1.012), (-.175, 1.012), (-.35, .980), (-.66, .938), (-.94, .922), (-W - .018, .895), (-W - .035, .36)]
    m0 = len(p.F)
    p.prism(line, .125, P(0, 0, -D - .068), (1, 0, 0), (0, 0, 1), 'clay', 0)
    carve(p, m0, [back])
    # its worktop: worn boards let into the clay
    z = -D + .068
    for i, w in enumerate((.198, .181, .205, .180)):         # make.py draws the dark joints
        l, r = -W + .065 + RNG.uniform(0, .02), W - .070 - RNG.uniform(0, .02)
        lid(p, [P(l, H + .0015, z + w), P(r, H + .0015, z + w), P(r, H + .0015, z), P(l, H + .0015, z)], 'pale', tone=RNG.uniform(.25, .6))
        z += w
    # split wood in the niche beside the stove, all lying one way
    for x, h, r, turn in ((-.140, .150, .062, .4), (-.005, .146, .058, 1.3), (.130, .150, .064, .1), (-.075, .262, .058, 2.0), (.062, .258, .060, .8), (-.010, .366, .052, 1.7)):
        d = RNG.uniform(-.02, .03)
        x += NICHES[0]
        p.sweep([P(x, h, D - .26), P(x + RNG.uniform(-.01, .01), h, D + .005 + d)], ngon(r, 5, rot=turn), UP, 'splinter' if r > .059 else 'bark_thin', cap=0, tone=RNG.uniform(.2, .8))
    # cloths for the pots in a flat basket in the middle one, rolled up
    c = P(NICHES[1], .085, D - .155)
    p.lathe([(.120, 0), (.158, .055), (.172, .112), (.158, .114), (0, .060)], 10, c, UP, 'coil', False, wob=.02)
    for x, h, r in CLOTHS:
        d, l = RNG.uniform(-.008, .008), .084 if h < .13 else .108      # the lower ones lie inside the rim
        p.sweep([c + P(x, h, -l + d), c + P(x, h, l + d)], ngon(r, 9, rot=x * 30), UP, 'linen', cap=0, tone=RNG.uniform(.2, .8), smooth=True)
    # a jar of vine leaves in the last, its mouth tied with cloth, and a small one beside it
    for x, z, q, k in ((-.055, D - .175, 1., 9), (.145, D - .130, .62, 7)):
        c = P(NICHES[2] + x, .085, z)
        p.lathe([(.085 * q, 0), (.138 * q, .095 * q), (.130 * q, .200 * q), (.080 * q, .262 * q)], k, c, UP, 'pot_clay', True)
        p.lathe([(.108 * q, .230 * q), (.090 * q, .262 * q), (.078 * q, .296 * q), (0, .312 * q)], k, c, UP, 'linen', False, wob=.05)
        if q == 1:
            p.ring(c + UP * .262, UP, .090, .010, 9, 3, 'rope')
    # behind: split wood in its niche, the cut ends outwards, and the trays the rice is shaken in, each on a peg
    for x, h, r, turn in ((-.120, .158, .056, .9), (-.008, .154, .052, .2), (.100, .158, .054, 1.6), (-.066, .252, .050, .5), (.044, .250, .054, 2.2), (-.012, .340, .046, 1.1)):
        d = RNG.uniform(-.02, .03)
        x += BEHIND
        p.sweep([P(x, h, -D + .14), P(x + RNG.uniform(-.01, .01), h, -D - .090 - d)], ngon(r, 5, rot=turn), UP, 'splinter' if r > .053 else 'bark_thin', cap=0, tone=RNG.uniform(.2, .8))
    for x, h, q in TRAYS:
        c = P(x, h, -D - .100)
        p.lathe([(0, .0), (.150 * q, .004), (.205 * q, .030), (.222 * q, .066), (.212 * q, .070), (.194 * q, .036), (.0, .018)], 14 if q == 1 else 10, c + v3(0, .056, 0), v3(0, .995, .10), 'coil', False, wob=.02)
        p.sweep([c + UP * .20 * q - v3(0, .06, 0), c + UP * (.20 * q + .015) + v3(0, .055, 0)], ngon(.014, 5), UP, 'rod', cap=0)
    lantern(p, -.05, 1.012 + .085 * 1.08, -D - .066, .2, hang=False, big=1.08)
    # the hearth goes on round the stove at the +z cook's left ... and is lower the further it goes. The stove's own front stays open
    (sx, sz), r0, r1 = STOVE, .250, .400
    rows = []
    k = 12
    for i in range(-1, k + 2):
        t = min(max(i / k, 0), 1)
        end = i < 0 or i > k                                  # the last bit at both ends is thinner and lower: a round end
        a = lerp(math.radians(27), math.radians(-222), t) + (.09 if i < 0 else -.10 if i > k else 0)
        h = lerp(.838, .33, t ** .85) + .012 * math.sin(i * 2.3) - (.035 if end else 0)
        o = r1 + .012 * math.sin(i * 1.7) + .15 * max(0, 1 - t * 4.0) - (.04 if end else 0)
        q = r0 + (.030 if end else 0)
        ca, sa = math.cos(a), math.sin(a)
        f = lambda r, y: P(sx + ca * r, y, sz + sa * r)
        rows.append([f(o + .055, -.06), f(o + .020, .12), f(o, h - .035), f(o - .045, h), f(q + .035, h), f(q, h - .03), f(q, -.06)])
    loft(p, rows, 'clay', closed=False, flip=True)
    lid(p, rows[-1], 'clay', down=True)
    lid(p, rows[0], 'clay', down=False)
    # and at the other end a round step for the tray, a hand lower than the boards
    n2 = 16
    def ring_(r, y, w, grow):
        out = []
        for i in range(n2):
            t = -2 * math.pi * i / n2
            q = r + w * math.sin(i * 2.2) + grow * max(0, -math.cos(t)) ** 2      # below, the clay runs over into the body
            out.append(P(STEP[0] + math.cos(t) * q, y, STEP[1] + math.sin(t) * q))
        return out
    loft(p, [ring_(.330, -.07, .012, .05), ring_(.300, .08, .010, .06), ring_(.264, .40, .006, .08), ring_(.262, .665, .003, .06), ring_(.268, .700, 0, 0), ring_(.240, .7195, 0, 0)], 'clay', top='clay')
    turn_round(p)
    return p


# ------------------------------------------------------------ the pantry: a small wagon with steps for shelves

def wheel(p, x, z, R, out):
    """nine spokes: an odd number never lines up to a cross"""
    c = P(x, R - .03, z)
    ax = v3(0, -out, 0)
    n = 18
    r0, r1, t = R * .80, R, .052
    prof = [(r1, -t / 2), (r1, t / 2), (r0, t / 2), (r0, -t / 2), (r1, -t / 2)]
    p.lathe(prof[:2], n, c, ax, 'iron', False, seed=.3)
    p.lathe(prof[1:], n, c, ax, 'oak', False, grain='ring', seed=.4, tone=.4)
    p.lathe([(.058, -.05), (.070, .0), (.066, .055), (.040, .072), (0, .078)], 9, c, ax, 'oak', False, tone=.25)
    for i in range(9):
        a = 2 * math.pi * i / 9 + .17
        d = v3(math.cos(a), 0, math.sin(a))
        p.sweep([c + d * .045, c + d * (r0 + .006)], rect(.046, .034, 0), (0, 1, 0), 'oak', scale=lambda s: (lerp(1.1, .82, s), 1), cap=0, caps=False, tone=.55)


def wagon():
    p = Part('Wagon')
    RNG.seed(33)
    step, up = .236, .125
    zs = [-D, -D + step, -D + 2 * step, -D + 3 * step, .638]
    hs = [H, H + up, H + 2 * up, H + 3 * up]
    # the shelves, and the boards that close the front of each step
    for i in range(4):
        z0, z1 = zs[i], zs[i + 1]
        w = (z1 - z0) / 2
        for k in range(2):
            plank(p, P(-W, hs[i] - .015, z0 + w * (k + .5)), P(W, hs[i] - .015, z0 + w * (k + .5)), w, .030, UP, 'pale' if i == 0 else 'oak', ends=False, tone=RNG.uniform(.3, .7))
        if i:
            p.add([P(-W, hs[i - 1] - .01, z0 + .004), P(W, hs[i - 1] - .01, z0 + .004), P(W, hs[i] - .026, z0 + .004), P(-W, hs[i] - .026, z0 + .004)], [[0, 1, 2, 3][::-1]], [[(0, 0), (1.44, 0), (1.44, .1), (0, .1)][::-1]], 'dark', tone=.5)
    # the box under them: boards in front and behind, a floor
    for y0, y1, t in ((.445, .600, .35), (.602, .735, .6), (.737, .850, .45)):
        plank(p, P(-W, (y0 + y1) / 2, -D + .012), P(W, (y0 + y1) / 2, -D + .012), y1 - y0, .024, (0, 1, 0), 'ochre', ends=False, tone=t)
    y = .445
    for i, h in enumerate((.20, .19, .205, .21)):
        plank(p, P(-W, y + h / 2, .628), P(W, y + h / 2, .628), h - .003, .024, (0, -1, 0), 'ochre', ends=False, tone=RNG.uniform(.3, .7))
        y += h
    p.add([P(-W, .45, -D), P(W, .45, -D), P(W, .45, .638), P(-W, .45, .638)], [[0, 1, 2, 3]], [[(0, 0), (1.44, 0), (1.44, 1), (0, 1)]], 'dark')
    # the sides follow the steps, a little higher, so nothing rolls off
    e = .040
    line = [(-D - .006, .43), (.655, .43), (.655, hs[3] + e + .01), (zs[3] + .02, hs[3] + e + .01), (zs[3] - .015, hs[3] + e - .02), (zs[3] - .015, hs[2] + e), (zs[2] - .015, hs[2] + e), (zs[2] - .015, hs[1] + e), (zs[1] - .015, hs[1] + e), (zs[1] - .015, hs[0] + e), (-D + .02, hs[0] + e), (-D - .006, hs[0] + e - .022)]
    for x, t in ((-W - .014, .4), (W + .014, .6)):
        p.prism([(-a, b) for a, b in line], .028, P(x, 0, 0), (0, 1, 0), (0, 0, 1), 'ochre', .005, tone=t)
    # one axle, two wheels, and legs so that it stands level without a horse
    for z, s in ((-D - .075, -1), (.655 + .075, 1)):
        wheel(p, -.33, z, .40, -s)
    plank(p, P(-.33, .37, -D - .06), P(-.33, .37, .70), .075, .075, UP, 'dark', ends=False)
    for z in (-D + .05, .59):
        p.sweep([P(.63, .46, z), P(.655, .22, z), P(.675, -.06, z)], rect(.062, .056, 0), (0, 1, 0), 'oak', cap=0, caps=False, tone=.4)
    # shafts to pull it by
    for z in (-D + .05, .59):
        p.sweep([P(.60, .425, z), P(.80, .430, z), P(.98, .475, z), P(1.13, .545, z)], rect(.052, .052, 0), UP, 'oak', scale=lambda s: (lerp(1, .72, s), lerp(1, .72, s)), cap=0, tone=.5)
    # a tail board low down for two sacks
    for k, z in enumerate((-.227, 0, .227)):
        plank(p, P(-1.10, .487, z), P(-.745, .487, z), .224, .026, UP, 'oak', tone=(.35, .6, .45)[k])
    for z in (-.25, .25):
        p.sweep([P(-.735, .44, z), P(-1.05, .462, z)], rect(.050, .050, 0), (0, 1, 0), 'dark', cap=0)
    plank(p, P(-1.105, .525, -.345), P(-1.105, .525, .345), .062, .024, (1, 0, 0), 'dark', .005, tone=.5)
    # posts at the third step, a beam over them, and a small straw roof that falls to the back
    zp, front = .395, -.44
    slope = lambda z: 2.10 - (z - front) * .215
    for x, s in ((-W - .045, -1), (W + .045, 1)):
        p.sweep([P(x, .62, zp), P(x, 1.35, zp), P(x + s * .012, slope(zp) - .045, zp)], rect(.056, .062, .008), (0, 1, 0), 'oak', cap=0, tone=.4)
        plank(p, P(x + s * .008, slope(front + .12) - .055, front + .13), P(x + s * .010, slope(.70) - .055, .69), .050, .056, UP, 'dark', ends=False)      # runs with the roof and ends in the two beams: beams that go over each other would draw a cross
        p.sweep([P(x + s * .004, 1.42, zp - .02), P(x + s * .006, 1.70, zp - .15), P(x + s * .008, 1.93, zp - .47)], rect(.044, .044, 0), (1, 0, 0), 'oak', cap=0, caps=False, tone=.6)      # a bent brace
    for z in (front + .12, .70):
        plank(p, P(-W - .14, slope(z) - .035, z), P(W + .14, slope(z) - .035, z), .058, .070, UP, 'dark', .008)
    straw(p, slope, front, .86)
    x = .56
    lantern(p, x, 1.735, front + .12, .7)
    p.sweep([P(x, slope(front + .12) - .03, front + .12), P(x, 1.915, front + .12)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    return p


def straw(p, slope, z0, z1):
    """two courses of straw on boards, their lower ends cut in a rough line"""
    hx = W + .20
    nu = 10
    def course(a, b, lift, thick, tone, fringe=()):
        top, low, tip = [], [], []
        for i in range(nu + 1):
            u = i / nu
            x = lerp(-hx, hx, u)
            sag = .030 * math.sin(math.pi * u) + .010 * math.sin(i * 2.7)
            r = RNG.uniform(-.03, .03)
            top.append([P(x, slope(a) + lift + thick * .55 - sag, a), P(x, slope(lerp(a, b, .55)) + lift + thick - sag, lerp(a, b, .55)), P(x, slope(b) + lift + thick * .78 - sag, b + r)])
            low.append([P(x, slope(a) - .002, a + .015), P(x, slope(b) + min(lift, .02) - .035 - sag, b + r + RNG.uniform(-.015, .03))])
        T, L = np.array(top), np.array(low)
        V = np.vstack([T.reshape(-1, 3), L.reshape(-1, 3)])
        o = (nu + 1) * 3
        F, UV, E = [], [], []
        ln = abs(b - a)
        for i in range(nu):
            q = lambda c, j: c * 3 + j
            u0, u1 = i / nu * 2 * hx, (i + 1) / nu * 2 * hx
            for j, (v0, v1) in enumerate(((0, .55), (.55, 1.))):
                F.append([q(i, j), q(i, j + 1), q(i + 1, j + 1), q(i + 1, j)]); UV.append([(v0 * ln, u0), (v1 * ln, u0), (v1 * ln, u1), (v0 * ln, u1)]); E.append(False)
            F.append([q(i, 2), o + i * 2 + 1, o + i * 2 + 3, q(i + 1, 2)]); UV.append([(u0, 0), (u0, .12), (u1, .12), (u1, 0)]); E.append(True)      # the cut ends
            F.append([o + i * 2, q(i, 0), q(i + 1, 0), o + i * 2 + 2]); UV.append([(u0, .06), (u0, 0), (u1, 0), (u1, .06)]); E.append(True)
            F.append([o + i * 2 + 1, o + i * 2, o + i * 2 + 2, o + i * 2 + 3]); UV.append([(ln, u0), (0, u0), (0, u1), (ln, u1)]); E.append(False)
        for i, flip in ((0, False), (nu, True)):
            f = [i * 3 + 1, i * 3, o + i * 2, o + i * 2 + 1, i * 3 + 2]
            uv = [(ln / 2, 0), (0, 0), (0, .05), (ln, .05), (ln, 0)]
            F.append(f[::-1] if flip else f); UV.append(uv[::-1] if flip else uv); E.append(True)
        p.add(V, F, UV, 'thatch', E, tone=tone)
        for z, edge in fringe:                               # single straws hang over the edge, uneven
            y = slope(z) + (.012 if z > a + .1 else 0)
            for i in range(17):
                x0 = lerp(-hx + .01, hx - .10, i / 16) + RNG.uniform(-.02, .02)
                w, l = RNG.uniform(.05, .10), RNG.uniform(.045, .125)
                q = [P(x0, y + .035, z + edge * .006), P(x0 + w, y + .035, z + edge * .006), P(x0 + w * RNG.uniform(.2, .8), y - l, z + edge * RNG.uniform(.0, .03))]
                p.add(q, [[0, 1, 2], [2, 1, 0]], [[(0, 0), (0, w), (l, w / 2)], [(l, w / 2), (0, w), (0, 0)]], 'thatch', tone=RNG.uniform(.2, .8))
    course(lerp(z0, z1, .44), z1, .012, .085, .45, [(z1 + .012, 1)])
    course(z0, lerp(z0, z1, .60), .060, .095, .6, [(z0 - .004, -1)])


# ------------------------------------------------------------ the bakers' lamp between tannour and oven

def post():
    p = Part('Post')
    RNG.seed(2)
    a = [P(0, -.12, 0), P(.012, .42, .010), P(-.018, .95, .018), P(.006, 1.42, .004), P(.030, 1.80, -.010), P(.012, 2.02, -.045), P(-.075, 2.115, -.075), P(-.190, 2.085, -.085), P(-.255, 2.12, -.08)]
    rod(p, a, [.046, .040, .036, .033, .029, .025, .020, .015, .006], 6, 'bark_thin', (0, 1, 0), caps=False)
    rod(p, [a[4], a[4] + v3(.055, .035, .12), a[4] + v3(.075, .03, .21)], [.017, .012, .004], 4, 'bark_thin', caps=False)
    lantern(p, -.185, 1.80, -.085, .9)
    p.sweep([P(-.185, 2.09, -.085), P(-.185, 1.98, -.085)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    for t, r in ((.4, .062), (2.3, .055), (4.3, .066)):      # wedged with three stones
        q = P(math.cos(t) * .085, .012, math.sin(t) * .085)
        p.lathe([(r, -.05), (r * .95, .012), (r * .5, .045), (0, .05)], 5, q, UP, 'stone', False, wob=.12)
    return p


ALL = [stump, trough, clay, wagon, post]
