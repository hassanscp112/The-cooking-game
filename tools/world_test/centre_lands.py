"""The moving zero (globe.gd) for the real lands and the riding on them, in a COPY of game/, after forward.py, clash.py and bend_lands.py: centre_lands.py GAME_COPY"""
import re, sys, os, glob, shutil
G = sys.argv[1]; HERE = os.path.dirname(os.path.abspath(__file__)); shutil.copy(HERE + '/globe.gd', G + '/lands/globe.gd')
c = G + '/.godot/global_script_class_cache.cfg'; t = open(c).read()
if '"Globe"' not in t:
    i = t.index('{'); open(c, 'w').write(t[:i] + '{\n"base": &"RefCounted",\n"class": &"Globe",\n"icon": "",\n"is_abstract": false,\n"is_tool": false,\n"language": &"GDScript",\n"path": "res://lands/globe.gd"\n}, ' + t[i:])
p = G + '/project.godot'; t = open(p).read()
if 'world_centre' not in t: open(p, 'w').write(t + 'world_centre={\n"type": "vec3",\n"value": Vector3(0, 0, 0)\n}\n')
n = 0
for f in glob.glob(G + '/lands/**/*.gdshader*', recursive=True):                   # a land's zero lies at `land_at` on the test map, and the engine's at `world_centre`
    if f.endswith('.uid'): continue
    t = o = open(f).read()
    if 'world_centre' in t: continue
    t = re.sub(r'^(?!uniform )(.*)$', lambda m: re.sub(r'(?<!\w)land_at\b', '(land_at - world_centre)', m[1]), t, flags=re.M)
    if f.endswith('light.gdshaderinc'): t = t.replace('uniform vec3 land_at', 'global uniform vec3 world_centre;\nuniform vec3 land_at', 1)
    if t != o: open(f, 'w').write(t); n += 1
def change(f, *pairs):
    t = open(G + '/' + f).read()
    for a, b in pairs:
        if b in t: continue
        assert a in t, (f, a); t = t.replace(a, b)
    open(G + '/' + f, 'w').write(t)
change('lands/land_eye.gd', ('\tglobal_position = cam.global_position - place\n\tglobal_basis', '\tglobal_position = cam.global_position - zero - place\n\tglobal_basis'), ('p + _place)', 'p + zero + _place)'), ('var _place :=', 'static var zero := Vector3.ZERO                              # where the test map\'s own zero lies now, as the engine counts\nvar _place :='))
change('lands/glass.gd', ('Basis.IDENTITY, place)', 'Basis.IDENTITY, place + LandEye.zero)'))
change('lands/country.gd', ('func arrive(eye: Vector3) -> void:\n', 'func arrive(eye: Vector3) -> void:\n\teye -= LandEye.zero\n'), ('micros: int) -> bool:\n', 'micros: int) -> bool:\n\teye -= LandEye.zero\n'))
change('lands/realm.gd', ('func floor_at(x: float, z: float) -> float:\n', 'func floor_at(x: float, z: float) -> float:\n\tx -= LandEye.zero.x\n\tz -= LandEye.zero.z\n'),
    ('func _process(dt: float) -> void:\n', '''## where on the globe the middle of the test map lies. Called when that or the engine's zero has changed
var middle_x := 0.0
var middle_z := 0.0


func stand() -> void:
	position = Globe.here(middle_x, middle_z)
	LandEye.zero = position
	RenderingServer.global_shader_parameter_set("world_centre", -position)


func _process(dt: float) -> void:
'''))
change('lands/roam/solids.gd', ('func round(p: Vector3) -> void:\n', 'func round(p: Vector3) -> void:\n\tposition = realm.position\n\tp -= position\n'), ('var at := c.global_position\n', 'var at := c.global_position - position\n'), ('_body(w[2], w[1].global_transform, 1)', '_body(w[2], Transform3D(w[1].global_basis, w[1].global_position - position), 1)'))
R = 'lands/roam/roam.gd'
change(R, ('\tsolids.realm = realm\n', '\tsolids.realm = realm\n\tsolids.add_to_group("map")\n\trealm.add_to_group("map")\n'), ('\tvar plot: Plot = realm.plots.get(Vector2i(floori(p.x / Country.SQUARE)', '\tp -= realm.position\n\tvar plot: Plot = realm.plots.get(Vector2i(floori(p.x / Country.SQUARE)'),
    ('func go_to(p: Vector3, turn: float) -> void:\n', 'func go_to(p: Vector3, turn: float) -> void:                 # p: as the test map counts\n\tGlobe.settle(realm.middle_x + p.x, realm.middle_z + p.z)\n\trealm.stand()\n\tp += realm.position\n'),
    ('\tdt = minf(dt, 0.1)\n\tif horse == null or horse.bones == null:\n\t\treturn\n', """\tdt = minf(dt, 0.1)
\tif horse == null or horse.bones == null:
\t\treturn
\tvar zero := [Globe.x, Globe.z]
\tif Globe.follow(feet, world):
\t\trealm.stand()
\t\tfeet += Globe.here(zero[0], zero[1])
"""))
change(R, ('\tsolids.round(feet)\n\t_place(dt)\n', """\tsolids.round(feet)
\t_place(dt)
\tif _log:
\t\tvar row := [Time.get_unix_time_from_system(), Globe.map_x(feet), feet.y, Globe.map_z(feet), Globe.moves, Globe.took, dt]
\t\tfor f in band.friends():
\t\t\trow.append_array([Globe.map_x(f.horse.position), f.horse.position.y, Globe.map_z(f.horse.position)])
\t\t_log.store_csv_line(PackedStringArray(row.map(func(v: Variant) -> String: return "%.6f" % v)))
\t\t_log.flush()
"""), ('var _zero := Vector3.ZERO\n', '') if False else ('var _leaps := false\n', 'var _leaps := false\nvar _log: FileAccess\n'))
# a friend says where their own zero lies, and then everything as their engine counts it
change('lands/roam/band.gd', ('\t\t_hear.rpc(roam.feet,', '\t\t_hear.rpc(Globe.x, Globe.z, roam.feet,'), ('func _hear(at: Vector3,', 'func _hear(zx: float, zz: float, at: Vector3,'),
    ('\tvar f := cooks.get(multiplayer.get_remote_sender_id()) as Fellow\n\tif f and at', '\tvar f := cooks.get(multiplayer.get_remote_sender_id()) as Fellow\n\tvar off := Globe.here(zx, zz)\n\tat += off\n\thorse += off\n\tif f and at'),
    ('hour = roam.hour, at = roam.feet,', 'hour = roam.hour, zero = [Globe.x, Globe.z], at = roam.feet,'))
for f in sorted(glob.glob(G + '/lands/**/*.gdshader', recursive=True)):        # whoever has land_at of its own and nothing that says where the centre is
    s = open(f).read()
    if 'world_centre)' in s and 'light.gdshaderinc' not in s and 'global uniform vec3 world_centre' not in s and not re.search(r'include "(?!res://lands/planet|res://look/as_written)', s):
        open(f, 'w').write(s.replace('uniform vec3 land_at', 'global uniform vec3 world_centre;\nuniform vec3 land_at', 1)); print('   the centre told to', os.path.basename(f))
# What friends and horses remember. Guessing from the number (globe.gd) fails for who is nearer than 200 m to the zero: a friend then stood 256 m away for some frames
def more(f, text):
    p = G + '/' + f; s = open(p).read()
    if 'func shifted' not in s: open(p, 'w').write(s.rstrip('\n') + '\n\n\n' + text)
more('horse/horse.gd', '''func shifted(by: Vector3) -> void:
	for i in _path.size():
		_path[i] -= by
	_from -= by
	for f in _feet:
		f.at -= by
		f.from -= by
''')
more('lands/roam/fellow.gd', '''func shifted(by: Vector3) -> void:
	at -= by
	if news:
		news.at -= by
		news.horse[0] -= by
	head -= by
	place = Vector2(at.x, at.z)
	for h in hands:
		h.aim.origin -= by
		h.shown.origin -= by
	runner.feet -= by
	runner._new = true
''')
change('lands/land_eye.gd', ('static var zero := Vector3.ZERO', 'static var ahead := Vector3.ZERO                             # for tests: the lands are sorted for who stands so much further on\nstatic var zero := Vector3.ZERO'),
    ('\tglobal_position = cam.global_position - zero', '\tglobal_position = cam.global_position + ahead - zero'))
WORDS = open(HERE + '/roam_words.txt').read()
change(R, ('\t\t\t"hour":\n', WORDS + '\t\t\t"hour":\n'))
change(R, ('\t\tif realm.comes(p, 60000):', '\t\tif realm.comes(p + realm.position, 60000):'), ('await _beside(w.at, w.yaw)', 'await _beside(w.at + Globe.here(w.zero[0], w.zero[1]), w.yaw)'))
t = open(G + '/' + R).read()
if 'at -= realm.position' not in t:
    t = re.sub(r'(func _beside\(at: Vector3[^\n]*\n)', r'\1\tat -= realm.position\n', t); assert 'at -= realm.position' in t; open(G + '/' + R, 'w').write(t)
print(n, 'paints count from the moving zero')
