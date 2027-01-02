class_name Grove
extends Node3D
## Many trees of the first forest, each drawn as plainly as its distance allows. Every change goes dot by dot (level.gdshaderinc), nothing jumps.
##   Grove.globals()                       once, before any of its paints is loaded, where the project doesn't have them: world_bent and world_noise
##   var g := Grove.new(); add_child(g); g.plant([[Transform3D, "beech_0"], ...])
##   g.look(eye, forwards, half_angle, to_sun)   every frame: sorts again after 2 m or 8 degrees
##   g.paints                               all its materials: give them the hour (tests/stage.gd shows what they want)
## Four ways to draw a tree: fine, plain, far, and a picture that faces the eye. What throws shade is always the plain or the far shape.
const DIR := "res://assets/great/trees/"
const PICTURED := ["beech_0", "beech_1", "beech_2", "beech_old", "beech_young", "beech_dead", "oak_0", "oak_1", "oak_2", "oak_old", "oak_wide", "oak_young", "oak_dead", "alder_0", "alder_1", "alder_2", "hornbeam_0", "hornbeam_old", "beech_edge_0", "beech_edge_1", "oak_edge_0", "birch_0", "birch_1", "willow_0"]      # the order on the sheet; smaller ones have no picture and end before
const KINDS := ["beech_0", "beech_1", "beech_2", "beech_old", "beech_young", "beech_dead", "beech_pole", "beech_sapling", "oak_0", "oak_1", "oak_2", "oak_old", "oak_wide", "oak_young", "oak_small", "oak_dead",
	"oak_stump", "oak_stump_small", "oak_stump_old", "beech_stump_old", "beech_stump_torn", "oak_fallen", "beech_fallen", "oak_limb", "beech_bush", "hazel_0", "hazel_1", "alder_0", "alder_1", "alder_2", "alder_young", "hornbeam_0", "hornbeam_1", "hornbeam_old", "hornbeam_young", "beech_edge_0", "beech_edge_1", "oak_edge_0", "hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1", "birch_0", "birch_1", "birch_young", "willow_0", "willow_1"]
const NEAR := {beech_young = 0.75, beech_dead = 0.9, beech_pole = 0.55, beech_sapling = 0.4, oak_young = 0.7, oak_small = 0.45, oak_dead = 0.9, oak_stump = 0.7, oak_stump_small = 0.4, oak_stump_old = 0.7, beech_stump_old = 0.65, beech_stump_torn = 0.8, oak_limb = 0.6, beech_bush = 0.55, hazel_0 = 0.6, hazel_1 = 0.6, alder_0 = 0.85, alder_1 = 0.85, alder_2 = 0.9, alder_young = 0.55, hornbeam_0 = 0.8, hornbeam_1 = 0.75, hornbeam_old = 0.9, hornbeam_young = 0.5, beech_edge_1 = 0.9, hawthorn_0 = 0.6, hawthorn_1 = 0.5, blackthorn_0 = 0.55, blackthorn_1 = 0.45, bramble_0 = 0.5, bramble_1 = 0.4, birch_0 = 0.9, birch_1 = 0.85, birch_young = 0.5, willow_0 = 0.7, willow_1 = 0.55}      # small ones are plain sooner
const THIN := ["beech_sapling", "beech_bush", "oak_small", "hazel_0", "hazel_1", "alder_young", "hornbeam_young", "hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1", "birch_young", "willow_0", "willow_1"]      # their stems are drawn after the ink
const SLIM := {beech_young = 0.015, oak_young = 0.015, beech_pole = 0.0, beech_sapling = 0.0, oak_small = 0.0, beech_bush = 0.0, hazel_0 = 0.0, hazel_1 = 0.0, oak_stump = 0.05, oak_stump_small = 0.02, oak_stump_old = 0.05, beech_stump_old = 0.05, beech_stump_torn = 0.05, oak_fallen = 0.05, beech_fallen = 0.05, oak_limb = 0.0, alder_0 = 0.05, alder_1 = 0.05, alder_2 = 0.08, alder_young = 0.0, hornbeam_0 = 0.07, hornbeam_1 = 0.06, hornbeam_old = 0.13, hornbeam_young = 0.0, beech_edge_1 = 0.12, hawthorn_0 = 0.0, hawthorn_1 = 0.0, blackthorn_0 = 0.0, blackthorn_1 = 0.0, bramble_0 = 0.0, bramble_1 = 0.0, birch_0 = 0.05, birch_1 = 0.04, birch_young = 0.0, willow_0 = 0.0, willow_1 = 0.0}
const SKINS := {hazel = ["beech", Color(0.84, 0.70, 0.52)], hawthorn = ["alder", Color(1.15, 1.05, 0.95)], blackthorn = ["beech", Color(0.40, 0.35, 0.34)], bramble = ["beech", Color(0.62, 0.46, 0.36)], willow = ["hornbeam", Color(0.78, 0.76, 0.62)]}      # these wear the bark of another kind, in a colour of their own
const MOSSY := {oak_stump_old = 0.95, beech_stump_old = 0.95, beech_stump_torn = 0.35, oak_stump = 0.45, oak_fallen = 0.60, beech_fallen = 0.50, oak_limb = 0.40}
var steps := [[12.0, 16.0], [34.0, 42.0], [105.0, 125.0]]        # metres: fine to plain, plain to far, far to picture
var ends := 3000.0
var shade_plain := 24.0                                        # up to here the plain shape throws the shade, then the far one
var shade_ends := 110.0
var paints: Array[ShaderMaterial] = []
var triangles := {}                                            # and how many triangles those are; the shade's are drawn once for each part of the sun's shade they lie in, up to 4 times
var _size := {}
var counted := {}                                              # how many trees of each way the last sorting found
var _trees := []
var _crowds := {}
var _pictures: MultiMeshInstance3D
var _at := Vector3.INF
var _to := Vector3.ZERO
static var _dots: Texture2D
static var _told := false


static func globals(bent := 0.0) -> void:
	_dots = load(DIR + "dots.png")
	if not _told and not ProjectSettings.has_setting("shader_globals/world_bent"):
		RenderingServer.global_shader_parameter_add("world_bent", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, bent)
		RenderingServer.global_shader_parameter_add("world_noise", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _dots)
	_told = true
	RenderingServer.global_shader_parameter_set("world_bent", bent)
	RenderingServer.global_shader_parameter_set("world_noise", _dots)


static func paint(shader: String, pictures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://great/trees/%s.gdshader" % shader)
	for k: String in pictures:
		m.set_shader_parameter(k, load(DIR + pictures[k] + ".png"))
	return m


## name: of a tree, like "oak_0". What stands before the line is its kind, and each kind has its own bark and leaves
static func bark(name := "beech_0", late := false) -> ShaderMaterial:
	var k := name.get_slice("_", 0)
	var lies := "stump" in name or "fallen" in name or "limb" in name
	var pictures := {skin = k + "_bark", skin_way = k + "_bark_way", moss = "moss"}
	if lies:
		pictures.merge({under_earth = "under_earth", under_rings = "under_rings"})
	if k in SKINS:
		pictures.skin = SKINS[k][0] + "_bark"
		pictures.skin_way = SKINS[k][0] + "_bark_way"
	var thin := late and name in THIN
	var m := paint("wood_thin" if thin else "wood", pictures)
	if thin:
		m.render_priority = 105                                  # after the ink, before the leaves
	m.set_shader_parameter("top_moss", MOSSY.get(name, 0.45) if lies else 0.0)
	if k in SKINS:
		m.set_shader_parameter("tint", SKINS[k][1])
	return m


static func leaves(near: bool, name := "beech_0") -> ShaderMaterial:
	var k := name.get_slice("_", 0)
	var m := paint("leaves_near" if near else "leaves", {leaves = k + "_leaves"})
	if k == "oak":
		m.set_shader_parameter("shine", Color(0.50, 0.62, 0.22))      # thicker, less light comes through
	elif k == "birch":
		m.set_shader_parameter("shine", Color(0.66, 0.74, 0.24))      # thin, and all of them hang in the light
	elif k == "alder":
		m.set_shader_parameter("shine", Color(0.44, 0.58, 0.20))      # thick and dark
	if near:
		m.render_priority = 110                                 # after the ink
	return m


func plant(list: Array) -> void:
	_trees.clear()
	for i in list.size():
		var t: Transform3D = list[i][0]
		_trees.append([t, list[i][1], Color(fposmod(i * 0.618, 1.0), fposmod(i * 0.381 + 0.2, 1.0), 0, 0), NEAR.get(list[i][1], 1.0), t.basis.y.length()])
	var made := {}
	for t: Array in _trees:
		if not made.has(t[1]):
			made[t[1]] = true
			_kind(t[1])
	if _pictures == null and ResourceLoader.exists(DIR + "pictures.png"):
		_pictures = MultiMeshInstance3D.new()
		var q := QuadMesh.new()
		_pictures.multimesh = _crowd(q)
		var m := paint("picture", {sheet = "pictures", sheet_way = "pictures_way"})
		var f := FileAccess.open(DIR + "pictures.json", FileAccess.READ)
		var forms := PackedVector2Array()
		for p: Array in JSON.parse_string(f.get_as_text()):
			forms.append(Vector2(p[0], p[1]))
		forms.resize(24)
		m.set_shader_parameter("forms", forms)
		_pictures.material_override = m
		_pictures.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pictures)
		paints.append(m)
	_at = Vector3.INF


func _crowd(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true                                      # or the shapes' own colours are lost in Compatibility
	mm.mesh = mesh
	return mm


func _kind(k: String) -> void:
	if _crowds.has(k + "0"):
		return
	var all: Node = (load(DIR + k + ".glb") as PackedScene).instantiate()
	var s: float = NEAR.get(k, 1.0)
	for way: String in ["0", "1", "2", "shade1", "shade2"]:
		var l := int(way.right(1))
		var shade := way.begins_with("shade")
		var got := []
		for part: String in ["wood", "leaves"]:
			var mesh: MeshInstance3D = all.find_child("%s_%d" % [part, l], true, false)
			if mesh == null:
				continue
			var n := MultiMeshInstance3D.new()
			n.multimesh = _crowd(mesh.mesh)
			var m := bark(k, way in ["0", "1"]) if part == "wood" else leaves(way in ["0", "1"], k)
			if shade and part == "wood":
				m.set_shader_parameter("slim", SLIM.get(k, 0.17))
			if not shade:
				var from: Array = steps[l - 1] if l else [-2.0, -1.0]
				var to: Array = steps[l]
				m.set_shader_parameter("reach", Vector4(from[0] * (s if l else 1.0), from[1] * (s if l else 1.0), to[0] * s, to[1] * s))
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
			paints.append(m)
			got.append(n)
		_crowds[k + way] = got
	all.free()


func look(eye: Vector3, to: Vector3, half: float, to_sun: Vector3) -> void:
	var flat := Vector3(to.x, 0, to.z)
	var steep := absf(to.normalized().y)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	if Vector2(eye.x - _at.x, eye.z - _at.z).length() < 2.0 and flat.angle_to(_to) < 0.14:
		return
	_at = eye
	_to = flat
	triangles = {seen = 0, shade = 0}
	var wide := half + 0.16 + steep * 0.9                       # looking up one sees more to the sides
	var cone := cos(minf(wide, PI))
	var lists := {}
	var pictures := []
	counted = {fine = 0, plain = 0, far = 0, picture = 0, shade = 0}
	var shade_way := Vector3(-to_sun.x, 0, -to_sun.z) / maxf(to_sun.y, 0.12)
	for t: Array in _trees:
		var p: Vector3 = t[0].origin
		var v := Vector3(p.x - eye.x, 0, p.z - eye.z)
		var d := v.length()
		var s: float = t[3]
		var r: float = 10.0 * t[4] * s                                # its crown may reach into the picture when its trunk doesn't
		var seen := _in(v, d, r, flat, cone)
		if seen:
			if d < (steps[0][1] + 2.0) * s:
				_put(lists, t[1] + "0", t); counted.fine += 1
			if d > (steps[0][0] - 2.0) * s and d < (steps[1][1] + 2.0) * s:
				_put(lists, t[1] + "1", t); counted.plain += 1
			if d > (steps[1][0] - 2.0) * s and d < (steps[2][1] + 2.0) * s:
				_put(lists, t[1] + "2", t); counted.far += 1
			if t[1] in PICTURED and d > (steps[2][0] - 2.0) * s and d < ends:
				pictures.append(t); counted.picture += 1
		if d < shade_ends * s:
			var some := seen
			for k: float in [8.0, 16.0, 24.0, 32.0]:             # does its shade fall where one looks?
				if some:
					break
				var w := v + shade_way * k * s
				some = _in(w, w.length(), r, flat, cone)
			if some:
				_put(lists, t[1] + ("shade1" if d < shade_plain * s else "shade2"), t); counted.shade += 1
	for k: String in _crowds:
		for n: MultiMeshInstance3D in _crowds[k]:
			_fill(n, lists.get(k, []), false)
	if _pictures:
		_fill(_pictures, pictures, true)


func _in(v: Vector3, d: float, r: float, flat: Vector3, cone: float) -> bool:
	return d < r + 2.0 or cos(maxf(acos(clampf(v.dot(flat) / d, -1, 1)) - asin(minf(r / d, 1.0)), 0.0)) > cone


func _put(lists: Dictionary, k: String, t: Array) -> void:
	if not lists.has(k):
		lists[k] = []
	lists[k].append(t)


func _fill(n: MultiMeshInstance3D, list: Array, picture: bool) -> void:
	n.visible = not list.is_empty()
	if list.is_empty():
		return
	var mm := n.multimesh
	if mm.instance_count < list.size():
		mm.instance_count = list.size() + 8
	mm.visible_instance_count = list.size()
	if not _size.has(mm.mesh):
		_size[mm.mesh] = mm.mesh.surface_get_array_index_len(0) / 3 if mm.mesh is ArrayMesh else 2
	triangles["seen" if n.cast_shadow == 0 else "shade"] += _size[mm.mesh] * list.size()
	var box := AABB(list[0][0].origin, Vector3.ZERO)
	for i in list.size():
		var t: Transform3D = list[i][0]
		mm.set_instance_transform(i, t)
		var c: Color = list[i][2]
		if picture:
			c.b = PICTURED.find(list[i][1]) / 255.0
			c.a = fposmod(t.basis.get_euler().y / TAU, 1.0)
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, c)
		box = box.expand(t.origin)
	n.custom_aabb = AABB(box.position - Vector3(13, 30 if n.cast_shadow == 0 else 3, 13), box.size + Vector3(26, 70, 26))
