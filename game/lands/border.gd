class_name Border
extends Plot
## A square between lands. Its shape is its own, all else is the neighbours': the ground is drawn once for each of them, in that land's own paint, and only where it is theirs;
## and what grows there are that land's plants.

var _kinds := {}                                             # land: shapes of its crowds
var _by := {}                                                # land: its paints here


func _begin() -> void:
	_reads = WorkerThreadPool.add_task(_read)
	for f: String in ["near_faces.png", "owners.png", "shade_near_a.png", "shade_near_b.png", "land.glb"]:
		_wants.append(_folder + f)
	var them: Array = JSON.parse_string(FileAccess.get_file_as_string(_folder + "names.json"))
	for l: String in them:
		for f: String in ["near_lies.png", "kinds.glb", "plants.png"]:
			if ResourceLoader.exists(country.each[l].folder + f):
				_wants.append(country.each[l].folder + f)
	ResourceLoader.load_threaded_request(_wants[0])


func _read() -> void:
	var them: Array = JSON.parse_string(FileAccess.get_file_as_string(_folder + "places.json"))
	_heights = FileAccess.get_file_as_bytes(_folder + "heights.bin").to_float32_array()
	var rows := FileAccess.get_file_as_bytes(_folder + "places.bin").to_float32_array()
	for t: Dictionary in them:
		for c: Dictionary in t.crowds:
			c.squares = Throng.squares_of(c, rows)
	told = {lands = them}


func mat_of(l: String, what: String) -> ShaderMaterial:
	var mine: Dictionary = _by.get_or_add(l, {})
	if not mine.has(what):
		mine[what] = (country as Realm).paint(l, what, _folder, (Vector2(square) + Vector2(0.5, 0.5)) * Country.SQUARE)
	return mine[what]


func _plan() -> void:
	var meshes := {}
	for r in _held:
		if r is PackedScene and r.resource_path == _folder + "land.glb":
			var whole: Node = r.instantiate()
			for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
				meshes[String(n.name)] = n.mesh
			whole.free()
	for t: Dictionary in told.lands:
		var l: String = t.land
		_todo.append(mat_of.bind(l, "near"))
		for i: float in t.pieces:
			_todo.append(func() -> void:
				var n := MeshInstance3D.new()
				n.mesh = meshes["near_%d" % int(i)]
				n.material_override = mat_of(l, "near")
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.layers = 2
				add_child(n))
		if t.crowds:
			_todo.append(func() -> void:
				var k: Node = (load((country as Realm).each[l].folder + "kinds.glb") as PackedScene).instantiate()
				var mine := {}
				for n: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
					mine[String(n.name)] = [n.mesh, String(n.mesh.surface_get_material(0).resource_name)]
				k.free()
				_kinds[l] = mine)
		for c: Dictionary in t.crowds:
			_todo.append(func() -> void:
				var one := Throng.new()
				one.set_up(c, PackedFloat32Array(), _kinds[l], func(what: String) -> ShaderMaterial: return mat_of(l, what), [])
				add_child(one)
				crowds.append(one))
			_todo.append(func() -> void:
				crowds.back().see(country.eye()))


## the wind and whatever else a neighbour's own script moves goes on here, as long as that land is up
func breathe() -> void:
	for l: String in _by:
		var stay := (country as Realm).stay_of(l)
		if stay == null or not stay.there:
			continue
		for what: String in _by[l]:
			var d: Dictionary = (country as Realm).each[l].dress.get(what, {})
			if d.has("moves") and stay.land._mats.has(what):
				for k: String in d.moves:
					_by[l][what].set_shader_parameter(k, stay.land._mats[what].get_shader_parameter(k))


func take_down(long: int) -> bool:
	for l: String in _by:
		for m: ShaderMaterial in _by[l].values():
			(country as Realm).forget_own(l, m)
	_by.clear()
	return super(long)
