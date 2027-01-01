class_name Planks
extends RefCounted
## Plain wooden pieces for what the travel part adds to the cart: the bench, the wedge, the poles. One paint for each brightness.

var _night: Night
var _paints := {}


func _init(night: Night) -> void:
	_night = night


func paint(bright: float) -> ShaderMaterial:
	if not _paints.has(bright):
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for t in ["tile_a", "tile_b", "tile_c"]:
			m.set_shader_parameter(t, preload("res://assets/scans/wood.png"))
		m.set_shader_parameter("tint", Color(bright, bright * 0.80, bright * 0.62))
		if _night:
			_night.lit(m)
		_paints[bright] = m
	return _paints[bright]


func box(to: Node3D, size: Vector3, at: Vector3, bright: float) -> MeshInstance3D:
	var c := BoxMesh.new()
	c.size = size
	return put(to, c, at, bright)


func put(to: Node3D, mesh: Mesh, at: Vector3, bright: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint(bright)
	m.position = at
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)
	return m
