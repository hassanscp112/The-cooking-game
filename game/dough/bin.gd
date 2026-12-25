class_name FlourBin
extends Item
## The flour in the hollow at the end of the big trough (game/stations): endless, and nobody carries it away. For Grains it is a round vessel with
## loose flour in it like any other; what one sees is one skin from wall to wall over both.

const HALF := Vector2(0.150, 0.283)
const SPOKES := 48
const ROUNDS := [0.0, 0.022, 0.044, 0.064, 0.082, 0.098, 0.112, 0.124, 0.137]      # then on to the walls

static var _net: ArrayMesh
var _mat := ShaderMaterial.new()
var _view: HeapView
var _flour := MeshInstance3D.new()


func _dress() -> void:
	card = Cards.all[kind]
	if _net == null:
		_net = _make_net()
	skin = MeshInstance3D.new()                              # empty: what is laid over an aimed thing would lie flat, only the shader lifts the net
	add_child(skin)
	_flour.mesh = _net
	_flour.custom_aabb = AABB(Vector3(-HALF.x, 0, -HALF.y), Vector3(HALF.x * 2, 0.3, HALF.y * 2))
	_mat.shader = preload("res://dough/bin.gdshader")
	_mat.set_shader_parameter("paint", preload("res://dough/dough.png"))
	_flour.material_override = _mat
	_flour.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.add_child(_flour)


## somebody points at it. Only its own shader knows its shape, so nothing else may be drawn over it
func light(on: bool) -> void:
	_mat.set_shader_parameter("aimed", 1.0 if on else 0.0)


func _process(_dt: float) -> void:
	var g := Grains.at(kitchen)
	var v: HeapView = g.views.get(id) if g else null
	if v == _view or v == null:
		return
	_view = v                                                # the same picture of heights, but not its own round skin
	v.top.layers = 0
	_mat.set_shader_parameter("heights", v.mat.get_shader_parameter("heights"))
	_mat.set_shader_parameter("field", v.mat.get_shader_parameter("field"))


static func _make_net() -> ArrayMesh:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	var many := ROUNDS.size() + 5
	for i in SPOKES:
		var u := Vector2.from_angle(TAU * (i + 0.5) / SPOKES)
		var far := minf(HALF.x / maxf(absf(u.x), 1e-4), HALF.y / maxf(absf(u.y), 1e-4))
		for j in many:
			var r: float = minf(ROUNDS[j], far) if j < ROUNDS.size() else lerpf(minf(ROUNDS[-1], far), far, (j - ROUNDS.size() + 1) / 5.0)
			p.append(Vector3(u.x * r, 0.0, u.y * r))
			n.append(Vector3.UP)
	for i in SPOKES:
		var a := i * many
		var b := (i + 1) % SPOKES * many
		for j in many - 1:
			ix.append_array([a + j, a + j + 1, b + j + 1, a + j, b + j + 1, b + j])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
