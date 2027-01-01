"""The thin cart for the game, from art/cart/thin and the lanterns of art/cart/phone.
   python prepare_thin_cart.py CART.glb KIT.glb OUT_DIR
Writes thin.glb (Cart, Lanterns, Lantern_Glow: what stands in the camp, three draws), thin_parts.glb (the same cart in the pieces that move on the
road, each with the point it turns or slides from), thin.png and thin.json: where its lanterns, posts, shelves, axles, hook and eyes are, how far
posts and roof sink for the road, and its solid shapes, which follow what one sees to about a centimetre because a hand in VR stops at them."""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'cart'))
import config
from phone_glb import Src, join, move
from sdfkit import Glb

CART, KIT, OUT = sys.argv[1:4]
config.use('thin')
C = config.C
os.makedirs(OUT, exist_ok=True)
cart, kit = Src(CART), Src(KIT)
PX = 2048

pieces = {}
for nd in cart.j['nodes']:
    if 'mesh' in nd:
        n = nd['name'].split('.')[0]
        pieces[n] = cart.part(n)
slot = {n['name']: np.array(n.get('translation', [0, 0, 0]), float) for n in cart.j['nodes'] if n['name'].startswith('Slot_')}
if any('color' in i['name'] for i in cart.j.get('images', [])):
    cart.picture('color').resize((PX, PX), Image.LANCZOS).save(os.path.join(OUT, 'thin.png'), optimize=True)

g = Glb()
g.j['materials'] = [dict(name='Cart'), dict(name='Kit'), dict(name='Glow')]
whole = join([move(p, R, t) for p, R, t in pieces.values()])
g.add('Cart', *whole, 0)
lamp, glow, flames = [], [], []
for i in range(1, 5):
    for m, l in ((0, lamp), (1, glow)):
        p, R, t = kit.part(f'Lantern_{i}', m)
        l.append(move(p, R, slot[f'Slot_Lantern_{i}']))
    v = glow[-1][0]
    flames.append(((v.min(0) + v.max(0)) / 2).round(3).tolist())
g.add('Lanterns', *join(lamp), 1)
g.add('Lantern_Glow', *join(glow), 2)
g.save(os.path.join(OUT, 'thin.glb'))

g = Glb()
g.j['materials'] = [dict(name='Cart')]
pivots = {}
for n, (p, R, t) in pieces.items():                                   # a wheel lies round its own axle, already turned to its side
    g.add(n, *move(p, R), 0)
    pivots[n] = np.round(t, 4).tolist()
g.save(os.path.join(OUT, 'thin_parts.glb'))


# ------------------------------------------------------------------ solid shapes, in the game's axes: x along, y up, z to the travelers
def box(x0, x1, y0, y1, z0, z1):
    return [[round((x0 + x1) / 2, 4), round((y0 + y1) / 2, 4), round((z0 + z1) / 2, 4)], [round(x1 - x0, 4), round(y1 - y0, 4), round(z1 - z0, 4)]]


cx, cy, h, th = C['counter_x'], C['counter_y'], C['counter_h'], C['counter_th']
bx, by, my, z0 = C['body_x'], C['body_y'], C['mid_y'], C['body_z0']
a, b, under = C['stud_l'] - .0425, C['stud_r'] + .0425, h - th
near = dict(boxes=[], hulls=[], rods=[])                              # what hands and food touch at the counter: few and simple
far = dict(boxes=[], hulls=[], rods=[])                               # everything else
near['boxes'] += [box(-cx, cx, under, h, -cy, cy)]
near['boxes'] += [box(a, b, z0, z0 + .121, -my, my), box(a, b, z0, under, my - .062, my)]     # the shelf's floor, and the boards to the travelers
near['boxes'] += [box(a, a + .075, z0, under, -my, my), box(b - .075, b, z0, under, -my, my), box(a, b, under - .07, under, -my, -my + .060)]
if C['mid_stud']:                                                     # the post in the middle of the shelf; the one towards the travelers stands in the boards
    near['boxes'] += [box((a + b) / 2 - .0375, (a + b) / 2 + .0375, z0, under, -my, -my + .060)]
near['boxes'] += [box(a, b, under - .07, under, -by, by)]               # the rails of the body run on under the counter, over the shelf
far['boxes'] += [box(-bx, a, z0, under, -by, by), box(b, bx, z0, under, -by, by)]
for s in (-1, 1):                                                     # the moulding under the counter's lip
    far['boxes'] += [box(-cx + .03, cx - .03, under - .029, under, s * (cy - .030) - .018, s * (cy - .030) + .018)]
pw = C['post_w']


def shaft(x, z, rows):
    """a stretch of a post: rows of height, width and how much its corners are cut, as in base.py"""
    out = []
    for y, s, c in rows:
        for q in ((-.5 + c, -.5), (.5 - c, -.5), (.5, -.5 + c), (.5, .5 - c), (.5 - c, .5), (-.5 + c, .5), (-.5, .5 - c), (-.5, -.5 + c)):
            out.append([round(x + q[0] * pw * s, 4), round(h + y, 4), round(z + q[1] * pw * s, 4)])
    return out


def bar(p, q, u, wide, thick):
    """a straight bar with square edges from p to q; u: across its thickness"""
    p, q = np.array(p, float), np.array(q, float)
    d = (q - p) / np.linalg.norm(q - p)
    u = np.array(u, float) - np.dot(u, d) * d
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    return [(e + i * wide / 2 * w + k * thick / 2 * u).round(4).tolist() for e in (p, q) for i in (-1, 1) for k in (-1, 1)]


for x in (-1, 1):
    for z in (-1, 1):
        X, Z = x * C['post_x'], z * C['post_y']
        near['hulls'] += [shaft(X, Z, [(0, 1.06, .05), (.055, 1.06, .05), (.215, 1.02, .05)]), shaft(X, Z, [(.215, .95, .21), (1.04, .95, .21)]), shaft(X, Z, [(1.04, 1.02, .05), (C['post_top'] - h, 1.0, .05)])]
        for d, sg, r in (((1, 0), -x, .52), ((0, 1), -z, C['knee_y'])):                   # the curved knees up to the beams
            path = [(pw / 2 - .012 + r * (1 - math.cos(t)), C['post_top'] - r + .03 + r * math.sin(t)) for t in np.linspace(0, math.pi / 2, 4 if r > .3 else 3)]
            pt = [(X + d[0] * sg * o, y, Z + d[1] * sg * o) for o, y in path]
            for p, q in zip(pt, pt[1:]):
                far['hulls'].append(bar(p, q, (d[0] * sg * (q[1] - p[1]), -abs(q[0] - p[0] + q[2] - p[2]), d[1] * sg * (q[1] - p[1])), .054, .078))
loops, holders, catches = [[]] * 3
if C['notches']:                                                      # the ironwork for the road, see irons() and catch() in base.py
    loops = [[x, C['pole_z'], z * C['pole_y']] for x in C['loop_x'] for z in (-1, 1)]
    holders = [[-C['holder_x'], C['holder_z'], z * C['holder_y']] for z in (-1, 1)]
    catches = [[x * C['post_x'], round(h + C['notches'][0] - .008, 4), round(z * (C['post_y'] - pw / 2 - .055), 4)] for x in (-1, 1) for z in (-1, 1)]
    for x, y, z in catches:
        near['boxes'].append(box(x - .024, x + .024, h, y + .012, z - .026, z + .030) if z > 0 else box(x - .024, x + .024, h, y + .012, z - .030, z + .026))
    for x, y, z in holders:
        low = y - C['holder_r'] - .010
        far['boxes'] += [box(x - .016, x + .016, y - .015, y + .040, z + k - .005, z + k + .005) for k in (-C['holder_r'] - .005, C['holder_r'] + .005)]
        far['boxes'] += [box(x - .016, x + .016, low, low + .016, z - .030, z + .030), box(x - .016, -bx + .029, low - .010, low + .006, z - .013, z + .013), box(-bx + .021, -bx + .031, y - .16, y + .01, z - .02, z + .02)]
        far['rods'].append([[-bx + .029, y - .140, z], [x + .070, round(low - .008, 4), z], .009])
    for x, y, z in loops:                                             # a ring is only solid where it hangs from the cart
        far['rods'].append([[x, y + C['loop_r'], z], [x, C['small_r'] if x < 0 else C['big_r'], z], .015])
for R, x in ((C['big_r'], C['big_x']), (C['small_r'], C['small_x'])):
    r0, r1 = R + C['guard_gap'], R + C['guard_gap'] + C['guard_th'] + .006
    for s in (-1, 1):
        an = np.linspace(-.12, math.pi + .12, 8)
        for t0, t1 in zip(an, an[1:]):                                # the guard, an arch of seven pieces
            far['hulls'].append([[round(x + math.cos(t) * r * (1 if r == r0 else 1.008), 4), round(R + math.sin(t) * r * (1 if r == r0 else 1.008), 4), round(s * z, 4)]
                                 for t in (t0, t1) for r in (r0, r1) for z in (C['guard_y0'], C['guard_y1'])])
        o = C['wheel_y'] + .018
        far['hulls'].append([[round(x + math.cos(q) * R, 4), round(R + math.sin(q) * R, 4), round(s * z, 4)] for q in np.linspace(0, 2 * math.pi, 21)[:-1] for z in (o - C['wheel_w'] / 2 + .004, o + C['wheel_w'] / 2 - .004)])
        far['rods'].append([[x, R, round(s * (C['wheel_y'] - .062), 4)], [x, R, round(s * (C['wheel_y'] + .078), 4)], .055])
hy, ht = C['handle_y'], C['handle_tip']
path = [(-bx + .02, hy, .700), (-bx - .16, hy, .715), (-bx - .36, hy + (ht - hy) / 6, .765), (-bx - .54, (hy + ht) / 2, .842), (-bx - .70, hy + (ht - hy) * 5 / 6, .900), (-bx - .875, ht, .923)]
for s in (-1, 1):
    for i, (p, q) in enumerate(zip(path, path[1:])):
        far['rods'].append([[p[0], p[2], s * p[1]], [q[0], q[2], s * q[1]], round(.033 - .0018 * i, 4)])
far['rods'].append([[-bx - .76, .913, -C['handle_bar']], [-bx - .76, .913, C['handle_bar']], .023])
for z in (-1, 1):                                                     # the beams
    far['boxes'].append(box(-C['post_x'] - .036, C['post_x'] + .036, C['post_top'], C['post_top'] + .11, z * C['post_y'] - .048, z * C['post_y'] + .048))
for x in (-1, 1):
    far['boxes'].append(box(x * C['post_x'] - .044, x * C['post_x'] + .044, C['post_top'] + .01, C['post_top'] + .12, -C['post_y'] - .04, C['post_y'] + .04))
rx, ry, ex, ez, tz = C['roof_x'], C['roof_y'], C['ridge_x'], C['eave_z'], C['ridge_z']


def shell(o, eave, top):
    """a hipped roof: its four eave corners `o` further out, and its slopes up to the two ends of the ridge"""
    e = [[-rx - o, eave, -ry - o], [rx + o, eave, -ry - o], [rx + o, eave, ry + o], [-rx - o, eave, ry + o]]
    k = [[-ex, top, 0], [ex, top, 0]]
    return e, [[e[0], k[0], k[1]], [e[0], k[1], e[1]], [e[1], k[1], e[2]], [e[2], k[1], k[0]], [e[2], k[0], e[3]], [e[3], k[0], e[0]]]


inner, below = shell(0, ez - .05, tz - .05)
outer, over = shell(.075, ez + .14, tz + .165)
drop = [[x, ez - .13, z] for x, _, z in outer]                        # to where the cut straw ends; the loose handfuls under it give way
faces = below + over
for i in range(4):
    k = (i + 1) % 4
    faces += [[outer[i], outer[k], drop[k]], [outer[i], drop[k], drop[i]], [drop[i], drop[k], inner[k]], [drop[i], inner[k], inner[i]]]
faces = [[[round(float(c), 4) for c in v] for v in t] for t in faces]
info = dict(half=[cx, cy], top=h, posts=[[x * C['post_x'], z * C['post_y']] for x in (-1, 1) for z in (-1, 1)], post=pw, post_shaft=round(pw * .915, 4), post_cut=round(pw * .915 * .225, 4),     # between its two collars a post is thinner, and its corners are cut: that much along each face
            beam=C['post_top'], flames=flames,
            axles=[[C['small_x'], C['small_r']], [C['big_x'], C['big_r']]],     # x and height, the one at the shafts first
            hook=[round(-bx - .012, 4), round(z0 + .040, 4), 0], eyes=[[round(bx + .014, 4), .574, round(s * (by - .035), 4)] for s in (-1, 1)],     # the ring that is pulled, the two that pull
            # by hand on the road: middles of the rings under the floor, of the forks in front, and the pins of the four tongues in the order of `posts`.
            # A tongue points outwards in z. `lifts`: how far the posts are sunk when it lies in a notch; `open`: how far it tips up to let a post pass, radians
            loops=loops, loop_r=C.get('loop_r', 0), holders=holders, holder_r=C.get('holder_r', 0), catches=catches, lifts=[round(t - C['notches'][0], 4) for t in C['notches']], open=1.05,
            sink=C['sink'], slots={k: v.round(4).tolist() for k, v in slot.items()}, pivots=pivots, solid=dict(counter=near, rest=far, roof=faces))
if '--grey' in sys.argv:                 # the shape before it is painted: the game then shows it in plain grey by itself
    info['grey'] = True
json.dump(info, open(os.path.join(OUT, 'thin.json'), 'w'))
v = whole[0]
print('size with its straw: x %.3f to %.3f, z %.3f to %.3f, top %.3f' % (v[:, 0].min(), v[:, 0].max(), v[:, 2].min(), v[:, 2].max(), v[:, 1].max()))
print('thin cart', len(whole[3]), 'triangles,', len(pieces), 'pieces; flames', flames, '; solid', {'counter': sum(map(len, near.values())), 'rest': sum(map(len, far.values())), 'roof': len(faces)})
