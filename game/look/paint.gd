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


static func dress(node: Node, m: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = m
	for c in node.get_children():
		dress(c, m)


## the mesh called `part` inside a model file
static func part(model: String, part_name: String) -> MeshInstance3D:
	if not _kept.has(model):
		_kept[model] = (load(model) as PackedScene).instantiate()
	var n: Node = _kept[model].find_child(part_name, true, false)
	var c := MeshInstance3D.new()
	c.name = part_name
	c.mesh = n.mesh
	return c


## the game closes: nothing may be left over for the engine to trip on
static func forget() -> void:
	for k in _kept:
		if _kept[k] is Node:
			_kept[k].free()
	_kept.clear()
