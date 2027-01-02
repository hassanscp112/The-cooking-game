"""Nothing in the real lands changes at once any more, in a COPY of game/, after forward.py, clash.py, bend_lands.py and centre_lands.py: soft_lands.py GAME_COPY
   Today a square of 512 m appears in one frame and the far ground under it vanishes, and a tree's fine shape is exchanged for its plainer one in one frame. Here both are drawn for a
   while and every dot of the small picture shows one of the two, more and more of the new one. What counts is how far away it is, not the time, so standing still nothing changes."""
import glob, os, re, shutil, sys
G = sys.argv[1]
INC = '#include "res://lands/soft.gdshaderinc"\n'
open(G + '/lands/soft.gdshaderinc', 'w').write('''// Whoever gives way and whoever takes its place ask the same question with the same distance, so every dot has exactly one of them. See Throng and Country.
#ifndef SOFT
#define SOFT
#include "res://lands/planet.gdshaderinc"
#ifndef CENTRE
global uniform vec3 world_eye;                                 // who all this is sorted for
global uniform sampler2D world_rings : filter_nearest, repeat_disable;      // each square of the map: between which distances its own things end and the far land begins
global uniform vec3 world_shift;                               // from the engine's places to the map's
global uniform sampler2D world_walls : filter_nearest, repeat_disable;      // where the great walls stand, 16 m a dot (Skyline)
#endif
instance uniform vec4 soft_band = vec4(-2.0, -1.0, 1e8, 1e9);       // this fineness begins from x to y metres and ends from z to w
instance uniform vec2 soft_kind = vec2(1.0, 0.0);                   // x 1: distances count on the map, 0: through the air. y 1: it is a tree of the far land, which makes room, 2: its ground, 0.2: near ground, -1: something big
instance uniform vec2 soft_home = vec2(0.0);                     // the middle of the land something big belongs to: walls come as a whole, by how far that is
uniform vec2 soft_ring = vec2(1e8, 1e9);                            // all things of this square end here

/// how much of the walls of the land round `home` is there already
float walls(vec2 home) {
	return 1.0 - smoothstep(490.0, 605.0, length(max(abs(world_eye.xz + world_shift.xz - home) - 256.0, vec2(0.0))));
}

bool kept(vec3 p, vec2 at) {
	float flat_ = distance(p.xz, world_eye.xz);
	float d = soft_kind.x > 0.5 ? flat_ : distance(p, world_eye);
	vec3 face = cross(dFdx(p), dFdy(p));
	float level_ = abs(face.y) / max(length(face), 1e-9);               // 1 flat ground, 0 a wall
	if (soft_kind.y > 0.5) {
		vec2 square = floor((p.xz + world_shift.xz) / 512.0);
		vec3 r = texelFetch(world_rings, clamp(ivec2(square) + 8, ivec2(0), ivec2(15)), 0).rgb;
		float gone = 1.0 - smoothstep(r.x - 60.0, r.y - 60.0, flat_);      // a little later than the near one comes: seen flatly, two grounds half a metre apart are 50 m apart along the eye's way, and there would be holes
		if (soft_kind.y > 1.5 && level_ < 0.55 && texelFetch(world_walls, ivec2(floor((p.xz + world_shift.xz) / 16.0)) + 256, 0).r > 0.5) {
			return false;                                       // a real wall stands here, from as far as one sees (Skyline)
		}
		if (soft_kind.y > 1.5 && r.z > 0.5 && level_ < 0.5) {                      // where the far land is steep a wall comes, and that comes as a whole
			gone = max(gone, walls(square * 512.0 + 256.0));
		}
		if (dotted(at, gone, true)) {
			return false;
		}
	} else if (soft_kind.y < -0.5 || soft_kind.y < 0.1 && soft_home.x != 0.0 && max(abs(p.x + world_shift.x - soft_home.x), abs(p.z + world_shift.z - soft_home.y)) > 256.0) {
		if (!dotted(at, walls(soft_home), true)) {
			return false;
		}
	} else if (flat_ > soft_ring.x && !dotted(at, max(1.0 - smoothstep(soft_ring.x, soft_ring.y, flat_), soft_home.x != 0.0 && level_ < 0.7 ? walls(soft_home) : 0.0), true)) {
		return false;
	}
	if (d > soft_band.z && !dotted(at, 1.0 - smoothstep(soft_band.z, soft_band.w, d), true)) {
		return false;
	}
	return d >= soft_band.y || !dotted(at, 1.0 - smoothstep(soft_band.x, soft_band.y, d), true);
}
#endif
''')
n, skipped = 0, []
for f in sorted(glob.glob(G + '/lands/**/*.gdshader*', recursive=True)):
    if f.endswith('.uid') or 'planet.gdshaderinc' in f or 'soft.gdshaderinc' in f: continue
    t = open(f).read(); m = re.search(r'^void fragment\(\)\s*\{\n', t, re.M)
    if not m or 'kept(' in t: continue
    if re.search(r'\bPOSITION\b\s*=', re.sub(r'//[^\n]*', '', t)) or f.endswith('sky.gdshader'): skipped.append(os.path.relpath(f, G + '/lands')); continue
    t = t[:m.end()] + '\tif (!kept((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy)) {\n\t\tdiscard;\n\t}\n' + t[m.end():]
    a = t.index('#include') if '#include' in t else None; assert a is not None, f
    t = t[:a] + INC + t[a:]; open(f, 'w').write(t); n += 1
p = G + '/project.godot'; t = open(p).read()
if 'world_rings' not in t:
    add = 'world_walls={\n"type": "sampler2D",\n"value": ""\n}\nworld_eye={\n"type": "vec3",\n"value": Vector3(0, 0, 0)\n}\nworld_shift={\n"type": "vec3",\n"value": Vector3(0, 0, 0)\n}\nworld_rings={\n"type": "sampler2D",\n"value": ""\n}\n'
    t = t.replace('[shader_globals]\n\n', '[shader_globals]\n\n' + add); open(p, 'w').write(t)
def change(f, *pairs):
    f = G + '/' + f; t = open(f).read()
    for a, b in pairs:
        if b in t: continue
        assert t.count(a) == 1, (f, t.count(a), a); t = t.replace(a, b)
    open(f, 'w').write(t)
# what stands so high that one sees it over the whole land does not come and go with its square: it stands there from the beginning, and nothing has to look like it
shutil.copy(os.path.dirname(os.path.abspath(__file__)) + '/skyline.gd', G + '/lands/skyline.gd')
c = G + '/.godot/global_script_class_cache.cfg'; t = open(c).read()
if 'Skyline' not in t:
    i = t.index('{'); open(c, 'w').write(t[:i] + '{\n"base": &"Land",\n"class": &"Skyline",\n"icon": "",\n"is_abstract": false,\n"is_tool": false,\n"language": &"GDScript",\n"path": "res://lands/skyline.gd"\n}, ' + t[i:])
change('lands/land.gd',
 ('\t\tif realm and realm.not_here(self, String(n.name), n.mesh.get_aabb()):\n', '\t\tif realm and (realm.not_here(self, String(n.name), n.mesh.get_aabb()) or not self is Skyline and Skyline.has_it(self, n)):\n'),
 ('\tif told.has("veils"):\n', '\tif told.has("veils") and not (realm and Skyline.all.has(land)):\n'))
# crowds: the squares near a border between two finenesses are in both
change('lands/throng.gd',
 ('static var whole := false', 'static var soft := true\nvar _soft: Array[float] = []                                # so many metres before its end each fineness begins to give way\nstatic var whole := false'),
 ('\t_until = told.until\n', '\t_until = told.until\n\tfor u: float in _until:\n\t\t_soft.append(clampf(u * 0.22, 1.5, 60.0) if soft else 0.001)\n'),
 ('\t_cells = all.cells\n', '\t_cells = all.cells\n\tvar level_ := -1\n'),
 ('\t\tvar pieces := []\n', '\t\tvar pieces := []\n\t\tlevel_ += 1\n\t\tvar band := Vector4(-2.0, -1.0, _until[level_] - _soft[level_], _until[level_])\n\t\tif level_:\n\t\t\tband.x = _until[level_ - 1] - _soft[level_ - 1]\n\t\t\tband.y = _until[level_ - 1]\n'),
 ('\t\t\tadd_child(n)\n\t\t\tpieces.append([n, mm])', '\t\t\tadd_child(n)\n\t\t\tn.set_instance_shader_parameter("soft_band", band)\n\t\t\tn.set_instance_shader_parameter("soft_kind", Vector2(1.0 if _cell > 0.0 else 0.0, 1.0 if gives_way else 0.0))\n\t\t\tpieces.append([n, mm])'),
 ('''				if near < _until[i]:
					got[i].append(k)
					break
''', '''				if near < _until[i]:
					got[i].append(k)
					var end_ := (near + _cell * 1.42) if _cell > 0.0 else near + 2.0 * float(c[1])
					if end_ < _until[i] - _soft[i]:
						break
'''),
 ('return i if high < _until[i] else -1', 'return i if high + _cell * 1.42 < _until[i] - _soft[i] else -1'))
# squares: the far land stays under a square until all of it has come close enough
change('lands/country.gd',
 ('func _make_room(at: Vector2i, room: bool) -> void:\n', '''static var rings_of := [Vector2(470.0, 590.0), Vector2(190.0, 310.0)]      # a whole land, a border
var _rings: Image
var _ring_pic: ImageTexture


func _ring(at: Vector2i) -> Vector2:
	return rings_of[0] if plots.get(at) is Stay else rings_of[1]


## tells the shaders which squares are up, and hides the far land where it is wholly hidden anyway
func _tell(eye: Vector3) -> void:
	if _rings == null:
		_rings = Image.create(16, 16, false, Image.FORMAT_RGBF)
		_ring_pic = ImageTexture.create_from_image(_rings)
		RenderingServer.global_shader_parameter_set("world_rings", _ring_pic)
	_rings.fill(Color(-2.0, -1.0, 0.0))
	for p: Plot in plots.values():
		if p.there:
			var r := _ring(p.square)
			_rings.set_pixel(p.square.x + 8, p.square.y + 8, Color(r.x, r.y, 1.0 if p is Stay else 0.0))
			var mid := (Vector2(p.square) + Vector2(0.5, 0.5)) * SQUARE
			var far := ((Vector2(eye.x, eye.z) - mid).abs() + Vector2.ONE * SQUARE * 0.5).length()
			var hidden := far < r.x - 70.0
			for c in crowds:
				if c.gives_way and c.without.has(p.square) != hidden:
					if hidden:
						c.without[p.square] = true
					else:
						c.without.erase(p.square)
					c._at = Vector3.INF
			if _far.has(p.square) and hidden:
				_far[p.square][0].visible = false
				_far[p.square][1].visible = false
	_ring_pic.update(_rings)


func _make_room(at: Vector2i, room: bool) -> void:
	if room:
		_seen = Vector3.INF
		return
'''),
 ('_far[at][0].visible = near and not up', '_far[at][0].visible = near'),
 ('_far[at][1].visible = not near and not up\n', '_far[at][1].visible = not near\n\t\t_tell(eye)\n'),
 ('\tvar eye := cam.global_position\n\tvar next: Plot = null', '\tvar eye := cam.global_position\n\tRenderingServer.global_shader_parameter_set("world_eye", eye + LandEye.zero)\n\tRenderingServer.global_shader_parameter_set("world_shift", -LandEye.zero)\n\tvar next: Plot = null'))
t = open(G + '/lands/country.gd').read(); t = t.replace('visible = near and not up', 'visible = near').replace('_far[at][1].visible = not near\n', '_far[at][1].visible = ((Vector2(eye.x, eye.z) - (Vector2(at) + Vector2(0.5, 0.5)) * SQUARE).abs() + Vector2.ONE * SQUARE * 0.5).length() > 700.0      # the finer and the plainer far land, both on the way from one to the other\n'); t = t.replace('\t\t\tvar up: bool = plots.has(at) and plots[at].there\n', ''); open(G + '/lands/country.gd', 'w').write(t)
change('lands/realm.gd',
 ('\twhole.free()\n\tvar water := MeshInstance3D.new() ', '\twhole.free()\n\tGlobe.noise()\n\tSkyline.raise(self)\n\tvar water := MeshInstance3D.new() '),
 # a far piece shared by three lands copied its copies along: drawn twice, and the second time without being told that it is far land
 ('\t\tfor k: float in mine:  ', '\t\tvar more: Array[Node] = []\n\t\tfor k: float in mine:  '), ('\t\t\t\tn.add_child(one)\n', '\t\t\t\tmore.append(one)\n\t\tfor one in more:\n\t\t\tn.add_child(one)\n'),
 # the sky has room for two lands' clouds. Where three meet, the third takes the second's place in one frame: the second has to have faded to nothing by then
 ('leans_much = smoothstep(0.0, 1.0, _mix[b] / (_mix[a] + _mix[b])) if a != b else 0.0', 'var third: float = _mix[them[2]] if them.size() > 2 else 0.0\n\tleans_much = smoothstep(0.0, 1.0, (_mix[b] - third) / maxf(_mix[a] + _mix[b] - 2.0 * third, 1e-5)) if a != b else 0.0'),
 ('\t\tadd_child(n)\n\t\t_far.get_or_add', '\t\tadd_child(n)\n\t\tfor one: MeshInstance3D in [n] + n.get_children():\n\t\t\tone.set_instance_shader_parameter("soft_kind", Vector2(1.0, 2.0))\n\t\t\tone.set_instance_shader_parameter("soft_band", Vector4(-2.0, -1.0, 780.0, 900.0) if w[0] == "far0" else Vector4(720.0, 840.0, 1e8, 1e9))\n\t\t_far.get_or_add'))
change('lands/stay.gd', ("\t\tr._light_up(which, r._hour))\n", """\t\tr._light_up(which, r._hour)
\t\tfor m in land._all:
\t\t\tm.set_shader_parameter("soft_ring", Country.rings_of[0])
\t\tfor g: GeometryInstance3D in land.find_children("*", "GeometryInstance3D", true, false):
\t\t\tg.set_instance_shader_parameter("soft_home", Vector2(land.place.x, land.place.z))
\t\t\tif g.material_override == land._mats.get("near"):     # a land's ground and roads reach out over the borders, and there they come like the border
\t\t\t\tg.set_instance_shader_parameter("soft_kind", Vector2(1.0, 0.2))
\t\tfor g in land.get_children():                       # walls and rocks one sees from far off: the far land has nothing that could stand for them, so they reach beyond the ring
\t\t\tif g is MultiMeshInstance3D or g is MeshInstance3D and g.mesh and g.mesh.get_aabb().size.y > 18.0 and g.material_override != land._mats.get("near"):
\t\t\t\tg.set_instance_shader_parameter("soft_kind", Vector2(1.0, -1.0))
\t\tif land.own and land.own.get("sea") is Node:          # a coast's own sea comes with its land, as it always did: the real world has one sea that is always there
\t\t\tfor g: GeometryInstance3D in land.own.sea.find_children("*", "GeometryInstance3D", true, false):
\t\t\t\tg.set_instance_shader_parameter("soft_home", Vector2.ZERO)
\t\t\t\tif g.material_override is ShaderMaterial:
\t\t\t\t\tg.material_override.set_shader_parameter("soft_ring", Vector2(1e8, 1e9)))
"""))
change('lands/border.gd', ("* Country.SQUARE)\n\treturn mine[what]", "* Country.SQUARE)\n\t\tmine[what].set_shader_parameter(\"soft_ring\", Country.rings_of[1])\n\treturn mine[what]"))
print(n, 'paints give way softly; left alone:', ' '.join(skipped))
