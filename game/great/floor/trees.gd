class_name ForestTrees
extends Node3D
## All trees of the forest, out of tools/art/great/trees: fine, plain, far, and a picture that faces the eye, by distance, changing dot by dot.
## Like great/trees/grove.gd, but made for a land that is loaded while one rides: trees come and go by squares of 16 m, each square's rows lie
## ready as the engine wants them, and sorting them again only puts rows together, which takes well under a millisecond or two.
const DIR := "res://assets/great/trees/"
const KINDS := ["beech_0", "beech_1", "beech_2", "beech_old", "beech_young", "beech_dead", "oak_0", "beech_pole", "beech_sapling"]      # as wood.py numbers them
const PICTURED := 7                                          # so many of them have a picture
const SOONER := [1.0, 1.0, 1.0, 1.0, 0.75, 0.9, 1.0, 0.55, 0.4]      # small ones get plain nearer to the eye
const STEPS := [[8.5, 11.5], [25.0, 32.0], [62.0, 78.0]]      # metres: fine to plain, plain to far, far to picture
const SLIM := [0.17, 0.17, 0.17, 0.17, 0.03, 0.17, 0.17, 0.0, 0.0]      # what throws the shade is drawn in, or its flat sides lie as dark planks on the fine trunk
const ENDS := 260.0
const ROW := 20                                              # numbers a tree
const HALF := 11.4                                           # from a square's middle to its corner
var shade := 50.0                                            # so far away a tree still throws its shade
var counted := {}
var _crowds := []                                            # [kind][way]: the nodes that draw it. Ways: fine, plain, far, near shade, farther shade
var _pictures: MultiMeshInstance3D
var _squares := {}                                           # Vector2i: {middle, kinds = {kind: rows}}
var _at := Vector3.INF
var _to := Vector3.ZERO
var changed := true


func make(paint: Callable, coat: Texture2D) -> void:
	for k in KINDS.size():
		var all: Node = (load(DIR + KINDS[k] + ".glb") as PackedScene).instantiate()
		var tree: String = KINDS[k].get_slice("_", 0)
		var s: float = SOONER[k]
		var ways := []
		var settled := {}
		for way in 5:
			var got := []
			for part: String in ["wood", "leaves"]:                  # the crowns throw their own shade too
				var l: int = [0, 1, 2, 1 if part == "wood" else 2, 2][way]      # a crown's shade needs no finer one
				var found: MeshInstance3D = all.find_child("%s_%d" % [part, l], true, false)
				if found == null:
					continue
				var m: ShaderMaterial
				if part == "wood":
					m = paint.call("tree_wood", {skin = load(DIR + tree + "_bark.png"), skin_way = load(DIR + tree + "_bark_way.png"), coat = coat, slim = SLIM[k] if way > 2 else 0.0})
				else:
					m = paint.call("tree_leaves_near" if way < 2 else "tree_leaves", {leaves = load(DIR + tree + "_leaves.png"), thick = 0.8 if tree == "oak" else 1.0})
					if way < 2:
						m.render_priority = 110                       # after the ink
				if way < 3:
					var from: Array = STEPS[way - 1] if way else [-2.0, -1.0]
					var f := s if way else 1.0
					m.set_shader_parameter("reach", Vector4(from[0] * f, from[1] * f, STEPS[way][0] * s, STEPS[way][1] * s))
				if part == "leaves" and l:
					if not settled.has(l):
						settled[l] = _settled(found.mesh)
					found.mesh = settled[l]
				var n := _crowd(found.mesh, m)
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if way > 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				got.append(n)
			ways.append(got)
		_crowds.append(ways)
		all.free()
	var forms := PackedVector2Array()
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string(DIR + "pictures.json")):
		forms.append(Vector2(p[0], p[1]))
	forms.resize(12)
	_pictures = _crowd(QuadMesh.new(), paint.call("tree_picture", {sheet = load(DIR + "pictures.png"), sheet_way = load(DIR + "pictures_way.png"), forms = forms, reach = Vector4(STEPS[2][0], STEPS[2][1], 1e6, 2e6)}))
	_pictures.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## In the plainer shapes some of the highest sprays have lost the twig they sat on and float over the crown: lets each down onto what lies under it
func _settled(mesh: Mesh) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var spray := {}                                            # corner: its spray, which is a list of corners
	for i in range(0, index.size(), 3):
		var own: Array = spray.get(index[i], spray.get(index[i + 1], spray.get(index[i + 2], [])))
		for k in 3:
			if not spray.has(index[i + k]):
				spray[index[i + k]] = own
				own.append(index[i + k])
	var all := []
	var seen := {}
	for c: int in spray:
		var first: int = spray[c][0]
		if not seen.has(first):
			seen[first] = true
			var mid := Vector3.ZERO
			for o: int in spray[c]:
				mid += v[o]
			all.append([mid / spray[c].size(), spray[c]])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0].y < y[0].y)
	for i in range(all.size() * 3 / 5, all.size()):
		var near := Vector3.INF
		var best := INF
		for k in i:
			var to: Vector3 = all[k][0] - all[i][0]
			var d := Vector3(to.x, to.y * 2.5, to.z).length_squared()      # what floats is mostly too high, so height counts more
			if d < best:
				best = d
				near = to
		var d := sqrt(best)
		if d > 1.3:
			var go := near * (1.0 - 1.3 / d)
			all[i][0] += go
			for o: int in all[i][1]:
				v[o] += go
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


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
	for k in KINDS.size():
		lists.append([PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()])
	var far := PackedFloat32Array()
	for where: Vector2i in _squares:
		var q: Dictionary = _squares[where]
		var v: Vector3 = q.middle - eye
		v.y = 0.0
		var d := v.length()
		if d > ENDS:
			continue
		var seen := _in(v, d, HALF + 9.0, flat, cone)
		if not seen and d > shade + HALF:
			continue
		for k: int in q.kinds:
			var rows: PackedFloat32Array = q.kinds[k]
			var s: float = SOONER[k]
			if d - HALF > STEPS[1][1] * s + 1.0 and d - HALF > shade:      # far off: the whole square at once
				if d - HALF < (STEPS[2][1] + 1.0) * s:
					lists[k][2].append_array(rows)
				if k < PICTURED and d + HALF > STEPS[2][0] * s - 1.0:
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
					if e > (STEPS[1][0] - 1.6) * s and e < (STEPS[2][1] + 1.6) * s:
						lists[k][2].append_array(row)
				if e < shade * s:
					lists[k][3 if e < 20.0 * s else 4].append_array(row)
	counted = {fine = 0, plain = 0, far = 0, picture = far.size() / ROW, squares = _squares.size()}
	for k in KINDS.size():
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
	var reach := shade + 10.0 if for_shade else ENDS + 20.0
	n.custom_aabb = AABB(Vector3(_at.x - reach, _at.y - 40.0, _at.z - reach), Vector3(reach * 2.0, 90.0, reach * 2.0))
