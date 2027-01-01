class_name Paint
## One place for the painted materials, so every piece of the kitchen shares them.

static var _kept := {}


static func mat(picture: String, glow := 0.0, tint := Color.WHITE) -> ShaderMaterial:
	var k := "%s|%s|%s" % [picture, glow, tint]
	if not _kept.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/world.gdshader")
		m.set_shader_parameter("paint", load(picture))
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("tint", tint)
		_kept[k] = m
	return _kept[k]


## the light on what you aim at
static func aimed(skin: MeshInstance3D) -> Material:
	if skin.has_meta("aimed"):                               # it has a light of its own
		return skin.get_meta("aimed")
	var on := skin.material_override as ShaderMaterial
	if on and on.has_meta("plain"):                           # its shape is made by its own shader, no light can lie over it
		return null
	if on == null or on.shader != preload("res://look/world.gdshader") and not on.has_meta("aimed"):   # a shader of its own with a `paint`: set_meta("aimed", true)
		return preload("res://look/aimed.tres")
	var paint: Texture2D = on.get_shader_parameter("paint")
	var tint = on.get_shader_parameter("tint")
	var k := "aimed|%s|%s" % [paint.get_rid(), tint]
	if not _kept.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/aimed.gdshader")
		m.set_shader_parameter("paint", paint)
		if tint != null:
			m.set_shader_parameter("tint", tint)
		_kept[k] = m
	return _kept[k]


static func dress(node: Node, m: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = m
	for c in node.get_children():
		dress(c, m)


## the mesh called `part` inside a model file
static func has(model: String, part_name: String) -> bool:
	return _scene(model).find_child(part_name, true, false) != null


static func _scene(model: String) -> Node:
	if not _kept.has(model):
		_kept[model] = (load(model) as PackedScene).instantiate()
	return _kept[model]


static func part(model: String, part_name: String) -> MeshInstance3D:
	var n := _scene(model).find_child(part_name, true, false)
	var c := MeshInstance3D.new()
	c.name = part_name
	c.mesh = n.mesh
	return c


## only the shape of a part. Never `part(...).mesh`: the body round it would stay behind for ever, and the finished game crashes while it closes
static func mesh(model: String, part_name: String) -> Mesh:
	return _scene(model).find_child(part_name, true, false).mesh


## the game closes: nothing may be left over for the engine to trip on
static func forget() -> void:
	for k in _kept:
		if _kept[k] is Node:
			_kept[k].free()
	_kept.clear()
