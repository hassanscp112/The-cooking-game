"""The cleaver and the wooden rest the cutting tools lie on, painted on the kit's picture (game/assets/cart/kit.png), and the cook's knife with a
picture of its own (game/tools/knife.png, from photo scans) -> game/tools/tools.glb
   python tools/art/cutting_tools.py SCANS_DIR
Handle along +Z, blade towards -Z, its edge down (-Y), like the kitchen knife. The rest: zero is the middle of its foot on the table,
-Z is the cook's side."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sdfkit import Glb  # noqa: E402

IRON = (352, 432, 452, 528)          # pieces of the picture, pixels of 1024: left, top, right, bottom
STEEL = (400, 246, 414, 306)
WOOD = (694, 309, 766, 346)          # the grain runs along u
DARK = (311, 233, 344, 304)          # the grain runs along v


class Shape:
    def __init__(self):
        self.v, self.n, self.u, self.t = [], [], [], []

    def face(self, pts, uv, out=None, normals=None):
        """a flat convex piece, its corners in any sense of turning; `out`: roughly which way it looks"""
        p = np.array(pts, float)
        nn = np.zeros(3)
        for i in range(1, len(p) - 1):
            nn += np.cross(p[i] - p[0], p[i + 1] - p[0])
        if np.linalg.norm(nn) < 1e-12:
            return
        nn /= np.linalg.norm(nn)
        k = list(range(len(p)))
        if out is not None and np.dot(nn, out) < 0:
            nn, k = -nn, k[::-1]
        at = len(self.v)
        for i in range(len(p)):
            self.v.append(p[i])
            self.n.append(nn if normals is None else normals[i])
            self.u.append(uv[i])
        self.t += [(at + k[0], at + k[i], at + k[i + 1]) for i in range(1, len(k) - 1)]

    def save(self, g, name):
        t = np.array(self.t)
        g.add(name, np.array(self.v), np.array(self.n), np.array(self.u) / 1024.0, t, 0)
        v = np.array(self.v)
        print(name, v.min(0).round(4), v.max(0).round(4), len(t), 'triangles')


def spread(box, a, b, turn=False):
    """a, b 0..1 -> a place in that piece of the picture"""
    if turn:
        a, b = b, a
    return box[0] + (box[2] - box[0]) * min(max(a, 0), 1), box[1] + (box[3] - box[1]) * min(max(b, 0), 1)


def cleaver():
    s = Shape()
    half = .0036
    low = [(-.0740, -.0700), (-.0790, -.1050), (-.0808, -.1500), (-.0800, -.2000), (-.0745, -.2480)]          # y, z of the edge, heel to front
    into = [(y + .0165, z) for y, z in low]
    front = [(-.050, -.2600), (.010, -.2640), (.0310, -.2560)]
    back = [(.0365, -.2100), (.0365, -.1300), (.0300, -.0760), (.0215, -.0560)]
    heel = [(-.0040, -.0560), (-.0110, -.0690)]
    ring = into + front + back + heel
    c = np.array((.0105, -.2300))                                                                            # the hole it can be hung by
    hole = [(c[0] + .0088 * math.cos(a), c[1] + .0088 * math.sin(a)) for a in np.arange(8) * math.tau / 8 + .3]

    def iron(y, z):
        return spread(IRON, (z + .270) / .215, (.040 - y) / .125)

    def steel(z, k):
        return spread(STEEL, k, (z + .27) / .21)
    ang = lambda q: math.atan2(q[1] - c[1], q[0] - c[0]) % math.tau
    for x in (-1, 1):
        a = sorted(ring, key=ang)
        b = sorted(hole, key=ang)
        i = j = 0
        while i < len(a) or j < len(b):                                                                       # one ring after the other round the hole
            p, q = a[i % len(a)], b[j % len(b)]
            na, nb = ang(a[i % len(a)]) + math.tau * (i // len(a)), ang(b[j % len(b)]) + math.tau * (j // len(b))
            ga = (ang(a[(i + 1) % len(a)]) + math.tau * ((i + 1) // len(a))) if i < len(a) else 1e9
            gb = (ang(b[(j + 1) % len(b)]) + math.tau * ((j + 1) // len(b))) if j < len(b) else 1e9
            if ga <= gb:
                r = a[(i + 1) % len(a)]
                i += 1
            else:
                r = b[(j + 1) % len(b)]
                j += 1
            s.face([(x * half, *w) for w in (p, q, r)], [iron(*w) for w in (p, q, r)], (x, 0, 0))
        for k in range(len(low) - 1):                                                                          # the ground edge
            q = [low[k], low[k + 1], into[k + 1], into[k]]
            s.face([(0, *q[0]), (0, *q[1]), (x * half, *q[2]), (x * half, *q[3])], [steel(q[0][1], .9), steel(q[1][1], .9), steel(q[2][1], .1), steel(q[3][1], .1)], (x, -.2, 0))
    rim = into[-1:] + front + back + heel + into[:1]
    mid = np.array((-.02, -.16))
    for p, q in zip(rim, rim[1:]):
        o = np.array((0, *((np.array(p) + q) / 2 - mid)))
        s.face([(-half, *p), (half, *p), (half, *q), (-half, *q)], [iron(p[0], p[1]), iron(p[0] - .008, p[1]), iron(q[0] - .008, q[1]), iron(q[0], q[1])], o)
    for k, e in ((0, (0, 0, 1)), (-1, (0, 0, -1))):                                                            # heel and front of the ground part
        s.face([(-half, *into[k]), (half, *into[k]), (0, *low[k])], [steel(low[k][1], .2)] * 3, e)
    for w in range(8):                                                                                        # inside the hole
        p, q = hole[w], hole[(w + 1) % 8]
        o = np.array((0, *(c - (np.array(p) + q) / 2)))
        s.face([(-half, *p), (half, *p), (half, *q), (-half, *q)], [spread(IRON, .5, .5)] * 4, o)
    # collar and handle, round, a little thicker at its end so that it doesn't slip
    yc = .0085
    lathe(s, yc, [(-.0600, .0100), (-.0600, .0162), (-.0430, .0166), (-.0430, .0140)], lambda a, z: spread(IRON, a, (z + .06) / .04), wide=.86)
    lathe(s, yc, [(-.0430, .0135), (-.0300, .0140), (.0150, .0146), (.0560, .0136), (.0860, .0158), (.0990, .0150), (.1040, .0100), (.1045, .0)], lambda a, z: spread(DARK, a, (z + .045) / .15), wide=.86)
    return s


def lathe(s, yc, line, paint, wide=1.0, sides=8):
    """a round thing along z: line of (z, radius)"""
    a = np.arange(sides + 1) * math.tau / sides + math.tau / sides / 2
    for (z0, r0), (z1, r1) in zip(line, line[1:]):
        slope = np.array((z1 - z0, r0 - r1))                                                                    # how the skin leans: along r, along z
        slope = slope / max(np.linalg.norm(slope), 1e-9)
        for k in range(sides):
            p, nn, uv = [], [], []
            for ang, z, r in ((a[k], z0, r0), (a[k + 1], z0, r0), (a[k + 1], z1, r1), (a[k], z1, r1)):
                p.append((math.cos(ang) * r * wide, yc + math.sin(ang) * r, z))
                nn.append(np.array((math.cos(ang) * slope[0], math.sin(ang) * slope[0], slope[1])))
                uv.append(paint((k + (ang != a[k])) / sides, z))
            if r1 < 1e-6:
                p, nn, uv = p[:3], nn[:3], uv[:3]
            m = np.mean(nn, axis=0)
            s.face(p, uv, m, nn)


def block(s, lo, hi, paint, tilt=None, skip=()):
    """a box; `tilt`: moves its corners"""
    lo, hi = np.array(lo, float), np.array(hi, float)
    for ax in range(3):
        for sg in (0, 1):
            if (ax, sg) in skip:
                continue
            b, c = [k for k in range(3) if k != ax]
            q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                p = lo.copy()
                p[ax] = (lo, hi)[sg][ax]
                p[b] = (lo, hi)[i][b]
                p[c] = (lo, hi)[j][c]
                q.append(p)
            o = np.zeros(3)
            o[ax] = 1 if sg else -1
            uv = [paint(ax, p) for p in q]
            s.face([tilt(p) if tilt else p for p in q], uv, tilt_way(o, tilt))


def tilt_way(o, tilt):
    return o if tilt is None else np.array(tilt(o)) - np.array(tilt(np.zeros(3)))


X, FRONT, BACK, THICK, SLOPE = .155, -.225, .215, .022, math.radians(9)
LEAN = math.radians(35)                                                                                         # so far a blade leans over: one sees its side, and the next one still has room
# what lies in it, from the board on: where its edge stands, and how high its handle lies over the wood. The same places as in game/tools/rest.gd
TOOLS = [(.149, .0118), (.110, .0118), (.071, .0118), (.032, .0118), (-.017, .0041), (-.055, .0378)]
HANDLE = [-.0335, -.0335, -.0335, -.0335, -.0204, -.0708]                                                       # from its edge to the middle of its handle, across


def rest():
    """a sloping board with teeth sawn across it. Every blade leans on one, its edge down in the notch, and the ends of the handles lie in a cradle"""
    s = Shape()
    c, n = math.cos(SLOPE), math.sin(SLOPE)

    def lean(p):                                                                                               # the plank goes up away from the cook
        return np.array((p[0], .0235 + p[1] * c + (p[2] - FRONT) * n, FRONT + (p[2] - FRONT) * c - p[1] * n))

    def wood(shift, wide):
        def f(ax, p):
            across = (p[0] - shift) / wide
            along = (p[2] - FRONT) / (BACK - FRONT)
            if ax == 0:
                across = p[1] / wide
            if ax == 2:
                return spread(WOOD, .02, across)
            return spread(WOOD, along, across)
        return f

    def ridge(line, z0, z1, paint, skip=()):
        """a line across the board, (x, height), pulled along it from z0 to z1. Closed at both ends, open below"""
        for i, ((x0, h0), (x1, h1)) in enumerate(zip(line, line[1:])):
            if i in skip:
                continue
            q = [(x0, h0, z0), (x1, h1, z0), (x1, h1, z1), (x0, h0, z1)]
            o = np.array((-(h1 - h0), x1 - x0, 0)) * (1 if x1 > x0 or (x1 == x0 and h1 < h0) else -1)
            if x1 == x0:
                o = np.array((1 if h1 < h0 else -1, 0, 0), float)
            s.face([lean(p) for p in q], [paint(i, p) for p in q], tilt_way(o, lean))
        for z, sg in ((z0, -1), (z1, 1)):
            for (x0, h0), (x1, h1) in zip(line, line[1:]):
                q = [(x0, 0, z), (x1, 0, z), (x1, h1, z), (x0, h0, z)]
                q = [p for k, p in enumerate(q) if k < 2 or p[1] > 1e-6]
                if len(q) > 2 and abs(x1 - x0) > 1e-6:
                    s.face([lean(p) for p in q], [spread(WOOD, .3 + (p[0] + X) * 1.4, .15 + p[1] * 9) for p in q], tilt_way(np.array((0, 0, sg), float), lean))

    edge = [-X, -.066, .052, X]                                                                                 # three planks side by side, not all of one length
    ends = [(FRONT + .004, BACK - .010), (FRONT, BACK), (FRONT + .007, BACK - .003)]
    for k in range(3):
        a, b = edge[k] + (.0012 if k else 0), edge[k + 1] - (.0012 if k < 2 else 0)
        block(s, (a, -THICK, ends[k][0]), (b, (.0, .0012, -.0008)[k], ends[k][1]), wood(a - (0, .01, .003)[k], .115), lean)
    # the teeth: from the notch of one tool up to the notch of the next
    t = math.tan(LEAN)
    for k, (x, _) in enumerate(TOOLS):
        to = TOOLS[k + 1][0] + .0015 if k < 5 else -X + .004
        top = (x - to) * t
        z0, z1 = FRONT + .188 + (.004, .0, .003, .001, .002, .0)[k], FRONT + .372 - (.002, .005, .0, .004, .001, .006)[k]
        cut = .16 * k % .7
        ridge([(to, 0), (to, top - .002), (to + .003, top - .001), (x, 0)], z0, z1, lambda i, p, cut=cut, x=x: spread(WOOD, (p[2] - FRONT) / (BACK - FRONT), .04 + cut * .4 + (x - p[0]) * 5 if i else .02 + p[1] * 3))
    # the cradle for the ends of the handles, one hollow for each
    line = [(X - .004, 0), (X - .004, .0165)]
    mids = [(x + d, h) for (x, h), d in zip(TOOLS, HANDLE)]
    for k, (x, h) in enumerate(mids):
        line += [(x + .0085, h + .0015), (x, h - .0012), (x - .0085, h + .0015)]
        if k < 5:
            x2, h2 = mids[k + 1]
            line.append(((x + x2) / 2 - (.006 if k == 4 else 0), max(h, h2) + .006 if k < 3 else (h + h2) / 2 + .009))
    line += [(-X + .004, .0440), (-X + .004, 0)]
    ridge(line[::-1], FRONT + .024, FRONT + .042, lambda i, p: spread(WOOD, (p[0] + X) / (2 * X), .2 + (p[2] - FRONT) * 9 + p[1] * 5))

    def foot(ax, p):
        return spread(WOOD, (p[0] + X) / (2 * X), .1 + p[1] * 7)
    top = lean((0, -THICK, BACK - .055))
    block(s, (-X + .012, 0, top[2] - .020), (X - .012, top[1] - .001, top[2] + .020), foot, skip=((1, 0), (1, 1)))
    block(s, (-X + .012, 0, FRONT + .020), (X - .012, .004, FRONT + .055), foot, skip=((1, 0), (1, 1)))
    return s


# ------------------------------------------------------------ the cook's knife: the blade of the cart's kit, on a new handle
SHEET = (256, 128)
SCANS = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/cc0/scans'
Z0, Z1, Y0, Y1 = -.300, -.058, .0365, -.0425                                    # what the upper half of the picture shows of the blade
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
hexc = lambda h: np.array([int(h[k:k + 2], 16) for k in (1, 3, 5)], float)
mix = lambda a, b, t: a + (b - a) * t[..., None]


def kit_part(name):
    import json
    import struct
    d = open(os.path.join(HERE, '../../game/assets/cart/kit.glb'), 'rb').read()
    n = struct.unpack('<I', d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]

    def get(i):
        a = j['accessors'][i]
        w = j['bufferViews'][a['bufferView']]
        k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        t = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a['componentType']]
        return np.frombuffer(b, t, a['count'] * k, w.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    q = [m for m in j['meshes'] if m['name'] == name][0]['primitives'][0]
    return get(q['attributes']['POSITION']).astype(float), get(q['attributes']['NORMAL']).astype(float), get(q['indices']).reshape(-1, 3)


def scan(name, w, h, box=(0, 0, 1, 1)):
    from PIL import Image
    c = Image.open(os.path.join(SCANS, name, 'colour.jpg')).convert('RGB')
    c = c.crop([int(q * k) for q, k in zip(box, (c.width, c.height) * 2)]).resize((w, h), Image.LANCZOS)
    return np.asarray(c, float)


def flat(c, wide):
    """only its marks, 1 on average: without the big light and dark patches"""
    from scipy import ndimage
    g = c.mean(-1)
    g = g / ndimage.gaussian_filter(g, wide, mode='reflect')
    return (g - g.mean()) / g.std()


def knife():
    from PIL import Image
    from scipy import ndimage
    v, n, t = kit_part('Kitchen_Knife')
    blade = t[(np.abs(v[t][:, :, 0]).max(1) < .0026) & (v[t][:, :, 2].max(1) < -.0610)]
    s = Shape()
    side = lambda y, z: ((z - Z0) / (Z1 - Z0) * 1024, (Y0 - y) / (Y0 - Y1) * 512)
    for f in blade:
        s.t.append(tuple(range(len(s.v), len(s.v) + 3)))
        for k in f:
            s.v.append(v[k])
            s.n.append(n[k])
            s.u.append(side(v[k][1], v[k][2]))
    # the handle: a collar of iron, wood that swells in the middle and at its end, two rivets. It drops a little towards its end
    at = len(s.v)
    wood = lambda a, z: ((z + .052) / .144 * 640, 512 + 512 * (.03 + .94 * abs((a * 2 + .5) % 2 - 1)))
    iron = lambda a, z: (680 + 250 * (a % 1), 560 + 3200 * (z + .066))
    lathe(s, .0066, [(-.0640, .0080), (-.0640, .0130), (-.0625, .0138), (-.0520, .0140), (-.0508, .0128)], iron, wide=.80)
    lathe(s, .0066, [(-.0508, .0124), (-.0360, .0129), (-.0080, .0141), (.0220, .0132), (.0500, .0130), (.0710, .0150), (.0800, .0150), (.0862, .0118), (.0880, .0060), (.0882, .0)], wood, wide=.80)
    for z, r in ((-.0270, .0137), (.0360, .0131)):
        for x in (-1, 1):
            c = np.array((x * (r * .9239 * .80 + .0006), .0066, z))
            ring = [c + (0, .0031 * math.cos(a), .0031 * math.sin(a)) for a in np.arange(8) * math.tau / 8]
            s.face(ring, [(976 + 34 * math.cos(a), 580 + 68 * math.sin(a)) for a in np.arange(8) * math.tau / 8], (x, 0, 0))
    for k in range(at, len(s.v)):
        s.v[k] = s.v[k] - np.array((0, .036 * (s.v[k][2] + .058), 0))

    # its picture. Above: the blade from the side, tip left. Below: the handle, tip left, once round it from the belly over the side to the back
    W, H = SHEET
    z, y = np.meshgrid(Z0 + (np.arange(W) + .5) / W * (Z1 - Z0), Y0 + (np.arange(64) + .5) / 64 * (Y1 - Y0))
    low = {}
    for k in np.unique(blade):
        if abs(v[k][0]) < .0002 and v[k][2] > -.29:
            low[round(v[k][2], 4)] = v[k][1]
    q = np.array(sorted(low.items()))
    edge = np.interp(z, q[:, 0], q[:, 1])
    back = np.interp(z, [-.297, -.262, -.226, -.160, -.061], [.021, .029, .0342, .0315, .0275])
    m = flat(scan('iron_worn-dark', W, 64, (0, .1, 1, .5)), 9)
    rust = scan('iron_rust-heavy', W, 64, (.05, .30, .95, .75)).mean(-1)
    rust = ndimage.gaussian_filter((rust - rust.mean()) / rust.std(), .7)
    lines = ndimage.gaussian_filter(np.random.default_rng(4).random((64, W)), (.45, 14), mode='wrap')      # whetstone and years, along the blade
    lines = (lines - lines.mean()) / lines.std()
    c = mix(hexc('#6f7474') * np.ones((64, W, 3)), hexc('#a3a7a4'), np.clip(.45 + .17 * lines + .10 * m, 0, 1))
    skin = step(.013, .003, back - y + .0030 * rust + .0016 * m)                      # what the smith's fire left along the back
    c = mix(c, mix(hexc('#2c2b2c') * np.ones((64, W, 3)), hexc('#4c4643'), np.clip(.4 + .3 * m, 0, 1)), skin * .90)
    c = mix(c, hexc('#6d4630'), step(-.9, -1.9, rust) * step(-.150, -.066, z) * .55)     # a little rust near the handle, where nobody wipes
    c = mix(c, hexc('#565957'), step(.0112, .0098, y - edge) * step(.0078, .0094, y - edge) * .55)
    c = mix(c, hexc('#cdd0cb'), step(.0100, .0070, y - edge) * (.62 + .12 * np.clip(lines, -1, 1)))      # the ground edge
    top = c * .92
    m = 160
    g = scan('wood_oiled-worn-table', m, 64, (.05, .05, .95, .41))
    d = flat(scan('wood_oiled-dark', m, 64, (0, .2, .9, .56)), 8)
    lum = flat(g, 14)
    w = mix(mix(hexc('#2e1a0e') * np.ones((64, m, 3)), hexc('#7a4b28'), np.clip(.52 + .20 * lum + .22 * d, 0, 1)), hexc('#9a6a3c'), step(.6, 2.2, lum) * .35)
    x, a = np.meshgrid((np.arange(m) + .5) / m, (np.arange(64) + .5) / 64)
    w *= (1 - .55 * step(.10, 0, x) - .45 * step(.86, 1, x))[..., None]                 # dirt sits at both ends, the middle is worn by the hand
    w = mix(w, hexc('#a77848'), np.exp(-((x - .50) / .22) ** 2) * step(.55, .95, a) * .30)
    r = np.zeros((64, W - m, 3))
    k = flat(scan('iron_worn-dark', W - m, 64, (.2, .5, .6, .8)), 7)
    r[:] = mix(hexc('#2f2e30') * np.ones((64, W - m, 3)), hexc('#62605e'), np.clip(.42 + .24 * k, 0, 1))
    yy, xx = np.meshgrid(np.arange(64) + .5, np.arange(W - m) + .5, indexing='ij')
    far = np.hypot(xx - (976 / 4 - m), (yy - 580 / 8 + 64) * 1.0)
    r = mix(r, hexc('#8d7a55'), step(8.5, 7.5, far))
    r = mix(r, hexc('#c2ab78'), step(5.5, 2.0, np.hypot(xx - (976 / 4 - m) + 2, yy - 580 / 8 + 64 + 2)) * .7)
    sheet = np.concatenate([top, np.concatenate([w, r], 1)], 0)
    Image.fromarray(sheet.clip(0, 255).astype(np.uint8)).save(os.path.join(HERE, '../../game/tools/knife.png'))
    return s


if __name__ == '__main__':
    g = Glb()
    g.j['materials'] = [dict(name='Kit')]
    cleaver().save(g, 'Cleaver')
    rest().save(g, 'Tool_Rest')
    knife().save(g, 'Cook_Knife')
    g.save(os.path.join(HERE, '../../game/tools/tools.glb'))
