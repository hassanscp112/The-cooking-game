"""Bends the lands of the test map like a planet, in a COPY of game/: bend_lands.py GAME_COPY. Never run it on the real one.
   Every shader of lands/, look/, village/, horse/, travelers/ that has places of its own gets one line at the end of its vertex(), and those that bring their own
   air no longer get the engine's as well (Compatibility leaves that out by itself when ... see README)."""
import re, sys, os, glob, shutil
G = sys.argv[1]; HERE = os.path.dirname(os.path.abspath(__file__))
shutil.copy(HERE + '/planet.gdshaderinc', G + '/lands/planet.gdshaderinc')
INC = '#include "res://lands/planet.gdshaderinc"\n'
LINE = '\tVERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);\n'

def body_end(t, name):
    """where the closing bracket of a function lies"""
    m = re.search(r'^void ' + name + r'\(\)\s*\{', t, re.M)
    if not m: return -1
    d, i = 1, m.end()
    while d:
        if t[i:i + 2] == '//': i = t.index('\n', i)
        d += (t[i] == '{') - (t[i] == '}'); i += 1
    return i - 1

done, left = 0, []
for f in sorted(sum((glob.glob(f'{G}/{d}/**/*.gdshader*', recursive=True) for d in ('lands', 'look', 'village', 'horse', 'travelers', 'shops', 'cats')), [])):
    if f.endswith('.uid') or f.endswith('planet.gdshaderinc'): continue
    t = open(f).read()
    if 'on_planet' in t or 'shader_type canvas_item' in t: continue
    e = body_end(t, 'vertex'); inc = f.endswith('inc')
    code = re.sub(r'//[^\n]*', '', t)
    if e < 0:
        if inc or [x for x in re.findall(r'#include\s+"([^"]+)', t) if 'as_written' not in x]: left.append(os.path.relpath(f, G)); continue           # its vertex() is in an include
        f0 = re.search(r'^void fragment', t, re.M)
        if not f0: left.append(os.path.relpath(f, G)); continue
        t = t[:f0.start()] + 'void vertex() {\n' + LINE + '}\n\n' + t[f0.start():]
    elif re.search(r'\bPOSITION\b\s*=', code): left.append(os.path.relpath(f, G)); continue            # drawn straight onto the picture (sky, ink, glows): by hand
    else: t = t[:e] + LINE + t[e:]
    at = re.search(r'^render_mode[^;]*;[^\n]*\n|^shader_type[^;]*;[^\n]*\n(?!\s*render_mode)', t, re.M)
    t = INC + t if inc else t[:at.end()] + INC + t[at.end():]
    if not inc and re.search(r'through_(air|leaves)|plant\.gdshaderinc', t) and 'fog_disabled' not in t: t = re.sub(r'^render_mode ', 'render_mode fog_disabled, ', t, count=1, flags=re.M)
    open(f, 'w').write(t); done += 1
print(done, 'bent; by hand or not at all:', ' '.join(left))
# the sky reaches down to the edge of the sea, which lies lower the higher one stands
f = G + '/lands/sky.gdshader'; t = open(f).read()
if 'world_dips' not in t:
    t = t.replace('uniform vec3 top = ', 'global uniform float world_dips;                                   // how far below level the edge of the world lies (planet.gdshaderinc)\nuniform vec3 top = ', 1)
    a = '\tfloat up = asin(clamp(way.y, -1.0, 1.0));\n'; assert a in t
    t = t.replace(a, '\tfloat up = asin(clamp(way.y, -1.0, 1.0));\n\tup = (up + world_dips) / (1.0 + world_dips / 1.5708);\n\tway = vec3(way.x, 0.0, way.z) / max(length(way.xz), 1e-5) * cos(up) + vec3(0.0, sin(up), 0.0);\n', 1)
    open(f, 'w').write(t)
p = G + '/project.godot'; t = open(p).read()
if 'shader_globals' not in t:
    t += '\n[shader_globals]\n\n' + ''.join(f'{n}={{\n"type": "float",\n"value": 0.0\n}}\n' for n in ('world_bent', 'world_dips')) + 'world_noise={\n"type": "sampler2D",\n"value": ""\n}\n'
    open(p, 'w').write(t)
# whoever leaves things out because they lie beside the picture has to look for them where they are drawn
f = G + '/lands/throng.gd'; t = open(f).read()
if 'static var bent' not in t:
    t = t.replace('static var whole := false', 'static var bent := 0.0                                       # 1 / 2R of the planet, see planet.gdshaderinc\nstatic var whole := false', 1)
    t = t.replace('\t\tvar to: Vector3 = b[4] - p\n', '\t\tvar to: Vector3 = b[4] - p\n\t\tvar out_ := Vector2(to.x, to.z).length()\n\t\tto.y -= out_ * out_ * bent\n\t\tvar box: Vector3 = b[5] + Vector3.UP * (2.0 * out_ * Vector2(b[5].x, b[5].z).length() * bent)\n', 1)
    t = re.sub(r'(_beyond\((?:right|left|above), (?:low|to), -?)b\[5\]', r'\1box', t)
    t = t.replace('\t\t\tto = c[0] - p\n', '\t\t\tto = c[0] - p\n\t\t\tto.y -= (to.x * to.x + to.z * to.z) * bent\n', 1)
    open(f, 'w').write(t)
