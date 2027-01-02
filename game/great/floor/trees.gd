class_name ForestTrees
extends Node3D
## All trees of the forest, out of tools/art/great/trees: fine, plain, far, and a picture that faces the eye, by distance, changing dot by dot.
## Like great/trees/grove.gd, but made for a land that is loaded while one rides: trees come and go by squares of 16 m, each square's rows lie
## ready as the engine wants them, and sorting them again only puts rows together, which takes well under a millisecond or two.
const DIR := "res://assets/great/trees/"
var kinds := []                                              # their names, numbered as wood.py did; those with a picture come first, in the order of its sheet
var sooner := []                                             # small ones get plain nearer to the eye (Grove.NEAR, the trees' own numbers)
const STEPS := [[8.5, 11.5], [25.0, 32.0], [62.0, 78.0]]      # metres: fine to plain, plain to far, far to picture
const LONG := {oak_fallen = 1.7, beech_fallen = 1.6}         # the eye may stand at their end while their middle is far
var ends := 260.0                                            # so far pictures are drawn. In great/wood it is less: from there on the far view has them
const STEMS := {alder_0 = [1.45, 1.77], alder_1 = [1.73, 2.32], alder_2 = [0.41, 0.42], beech_0 = [0.80, 0.54], beech_1 = [0.79, 0.57], beech_2 = [0.75, 0.64], beech_dead = [0.72, 0.59], beech_edge_0 = [0.76, 7.48], beech_edge_1 = [0.41, 4.29], beech_old = [1.00, 0.67], beech_pole = [0.06, 0.06], beech_young = [0.21, 0.24], birch_0 = [0.39, 0.40], birch_1 = [0.78, 1.16], hornbeam_0 = [0.47, 0.56], hornbeam_1 = [0.83, 3.72], hornbeam_old = [0.73, 1.09], oak_0 = [0.87, 0.67], oak_1 = [0.75, 0.64], oak_2 = [1.07, 0.79], oak_dead = [0.84, 0.69], oak_edge_0 = [0.93, 5.74], oak_old = [1.24, 0.96], oak_wide = [1.21, 2.20], oak_young = [0.20, 0.33]}      # tools/art/great/floor/stems.py: metres from the middle of the foot, up to 2.5 m and above. Farther out is no trunk any more, and what is right before the eyes fades
const ROW := 20                                              # numbers a tree
const HALF := 11.4                                           # from a square's middle to its corner
var shade := 50.0                                            # so far away a tree still throws its shade
var counted := {}
var lasts := []                                              # so far its plainest shape is drawn, [from, to]: as far as the pictures begin, or, where a kind has none, as far as one sees something of its size
var _crowds := []                                            # [kind][way]: the nodes that draw it. Ways: fine, plain, far, near shade, farther shade
var _pictures: MultiMeshInstance3D
var _squares := {}                                           # Vector2i: {middle, kinds = {kind: rows}}
var _at := Vector3.INF
var _to := Vector3.ZERO
var changed := true


func make(paint: Callable, coat: Texture2D, names: Array) -> void:
	kinds = names
	for n: String in kinds:
		sooner.append(LONG.get(n, Grove.NEAR.get(n, 1.0)))
	for k in kinds.size():
		var all: Node = (load(DIR + kinds[k] + ".glb") as PackedScene).instantiate()
		var tree: String = kinds[k].get_slice("_", 0)
		var s: float = sooner[k]
		var size: Vector3 = (all.find_child("wood_2", true, false) as MeshInstance3D).mesh.get_aabb().size
		var last := STEPS[2][0] * s if k < Grove.PICTURED.size() else maxf(STEPS[2][0] * s, clampf(18.0 * maxf(size.y, size.x * 0.65), 50.0, 120.0))
		lasts.append([last, last * STEPS[2][1] / STEPS[2][0]])
		var ways := []
		for way in 5:
			var got := []
			for part: String in ["wood", "leaves"]:                  # the crowns throw their own shade too
				var l: int = [0, 1, 2, 1 if part == "wood" else 2, 2][way]      # a crown's shade needs no finer one
				var found: MeshInstance3D = all.find_child("%s_%d" % [part, l], true, false)
				if found == null:
					continue
				var m: ShaderMaterial
				if part == "wood":
					var name: String = kinds[k]
					var bark: String = Grove.SKINS[tree][0] if tree in Grove.SKINS else tree
					var thin := way < 2 and name in Grove.THIN
					var lies := "stump" in name or "fallen" in name or "limb" in name
					m = paint.call("tree_wood_thin" if thin else "tree_wood", {skin = load(DIR + bark + "_bark.png"), skin_way = load(DIR + bark + "_bark_way.png"), stem = Vector2(STEMS[name][0], STEMS[name][1]) if name in STEMS else Vector2(1e3, 1e3), coat = coat, fine = ForestFloor.picture("bark_fine"), oak = float(bark in ["oak", "alder"]),
							slim = Grove.SLIM.get(name, 0.17) if way > 2 else 0.0, lies = float(name in LONG or "limb" in name), top_moss = Grove.MOSSY.get(name, 0.45) if lies else 0.0, tint = Grove.SKINS[tree][1] if tree in Grove.SKINS else Color.WHITE})
					if lies:
						m.set_shader_parameter("under_earth", load(DIR + "under_earth.png"))
						m.set_shader_parameter("under_rings", load(DIR + "under_rings.png"))
					if thin:
						m.render_priority = 105                       # after the ink, before the leaves
				else:
					m = paint.call("tree_leaves_near" if way < 2 else "tree_leaves", {leaves = load(DIR + tree + "_leaves.png"), thick = {oak = 0.8, alder = 0.7}.get(tree, 1.0)})
					if way < 2:
						m.render_priority = 110                       # after the ink
				if way < 3:
					var from: Array = STEPS[way - 1] if way else [-2.0, -1.0]
					var f := s if way else 1.0
					m.set_shader_parameter("reach", Vector4(from[0] * f, from[1] * f, STEPS[way][0] * s, STEPS[way][1] * s) if way < 2 else Vector4(from[0] * f, from[1] * f, lasts[k][0], lasts[k][1]))
				var n := _crowd(found.mesh, m)
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if way > 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				got.append(n)
			ways.append(got)
		_crowds.append(ways)
		all.free()
	var forms := PackedVector2Array()
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string(DIR + "pictures.json")):
		forms.append(Vector2(p[0], p[1]))
	forms.resize(24)
	_pictures = _crowd(QuadMesh.new(), paint.call("tree_picture", {sheet = load(DIR + "pictures.png"), sheet_way = load(DIR + "pictures_way.png"), forms = forms, reach = Vector4(STEPS[2][0], STEPS[2][1], 1e6, 2e6)}))
	_pictures.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _crowd(mesh: Mesh, m: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.visible = false
	add_child(n)
	return n


## a square of the land has come. rows: kind: its trees
func put(where: Vector2i, rows: Dictionary) -> void:
	var middle := Vector3.ZERO
	for k: int in rows:
		middle.y = rows[k][7]
	_squares[where] = {middle = Vector3(where.x * 16.0 + 8.0, middle.y, where.y * 16.0 + 8.0), kinds = rows}
	changed = true


func drop(where: Vector2i) -> void:
	if _squares.erase(where):
		changed = true


## every picture: sorts again when the eye has gone two metres or turned a little
func look(eye: Vector3, to: Vector3, half: float) -> void:
	var flat := Vector3(to.x, 0, to.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	if not changed and Vector2(eye.x - _at.x, eye.z - _at.z).length() < 1.5 and flat.angle_to(_to) < 0.12:
		return
	changed = false
	_at = eye
	_to = flat
	var wide := half + 0.15 + absf(to.normalized().y) * 0.9      # looking up one sees more to the sides
	var cone := cos(minf(wide, PI))
	var lists := []                                             # [kind][way]: rows
	for k in kinds.size():
		lists.append([PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()])
	var far := PackedFloat32Array()
	for where: Vector2i in _squares:
		var q: Dictionary = _squares[where]
		var v: Vector3 = q.middle - eye
		v.y = 0.0
		var d := v.length()
		if d > ends + HALF:
			continue
		var seen := _in(v, d, HALF + 9.0, flat, cone)
		if not seen and d > shade + HALF:
			continue
		for k: int in q.kinds:
			var rows: PackedFloat32Array = q.kinds[k]
			var s: float = sooner[k]
			if d - HALF > STEPS[1][1] * s + 1.0 and d - HALF > shade:      # far off: the whole square at once
				if d - HALF < lasts[k][1] + 1.0:
					lists[k][2].append_array(rows)
				if k < Grove.PICTURED.size() and d + HALF > STEPS[2][0] * s - 1.0:
					far.append_array(rows)
				continue
			for i in range(0, rows.size(), ROW):
				var x := rows[i + 3] - eye.x
				var z := rows[i + 11] - eye.z
				var e := sqrt(x * x + z * z)
				var row := rows.slice(i, i + ROW)
				if seen:
					if e < (STEPS[0][1] + 1.6) * s:
						lists[k][0].append_array(row)
					if e > (STEPS[0][0] - 1.6) * s and e < (STEPS[1][1] + 1.6) * s:
						lists[k][1].append_array(row)
					if e > (STEPS[1][0] - 1.6) * s and e < lasts[k][1] + 1.6:
						lists[k][2].append_array(row)
				if e < shade * s:
					lists[k][3 if e < 20.0 * s else 4].append_array(row)
	counted = {fine = 0, plain = 0, far = 0, picture = far.size() / ROW, squares = _squares.size()}
	for k in kinds.size():
		counted.fine += lists[k][0].size() / ROW
		counted.plain += lists[k][1].size() / ROW
		counted.far += lists[k][2].size() / ROW
		for way in _crowds[k].size():
			for n: MultiMeshInstance3D in _crowds[k][way]:
				_fill(n, lists[k][way], way > 2)
	_fill(_pictures, far, false)


func _in(v: Vector3, d: float, r: float, flat: Vector3, cone: float) -> bool:
	return d < r + 2.0 or cos(maxf(acos(clampf(v.dot(flat) / d, -1, 1)) - asin(minf(r / d, 1.0)), 0.0)) > cone


func _fill(n: MultiMeshInstance3D, rows: PackedFloat32Array, for_shade: bool) -> void:
	n.visible = not rows.is_empty()
	if rows.is_empty():
		return
	var mm := n.multimesh
	var many := rows.size() / ROW
	if mm.instance_count < many or mm.instance_count > many * 3 + 40:
		mm.visible_instance_count = -1
		mm.instance_count = many + many / 4 + 4
	mm.visible_instance_count = many
	rows.resize(mm.instance_count * ROW)
	mm.buffer = rows
	var reach := shade + 10.0 if for_shade else ends + 20.0
	n.custom_aabb = AABB(Vector3(_at.x - reach, _at.y - 40.0, _at.z - reach), Vector3(reach * 2.0, 90.0, reach * 2.0))
