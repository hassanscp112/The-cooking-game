class_name Strips
extends MultiMeshInstance3D
## Shaved strips of meat, any number of them drawn in one go: those that fall, and a pile that lies somewhere.
## One strip is a line of eight numbers, the same on every device: how long and wide it is (metres), how far it is bent (radians), how brown it is,
## the shares of chicken, of fat and of raw meat in it, and a number of its own from 0 to 1.

const ALONG := 5
const ACROSS := 3
const THICK := 0.0062                        # the fat middle of a strip
const DENSE := 0.72 * 1.05                   # grams in a cubic centimetre of the box round it

enum { LONG, WIDE, BENT, BROWN, CHICKEN, FAT, RAW, SEED }

var many := 0
var _mm := MultiMesh.new()
static var _net: ArrayMesh
static var _paint: ShaderMaterial


func _init(most := 64) -> void:
	if _net == null:
		_net = _make_net()
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shawarma/strip.gdshader")
		_paint.set_shader_parameter("flesh", preload("res://shawarma/flesh.png"))
		_paint.set_shader_parameter("thick", Roll.THICK)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.use_colors = true
	_mm.mesh = _net
	_mm.instance_count = most
	_mm.visible_instance_count = 0
	multimesh = _mm
	material_override = _paint
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func _make_net() -> ArrayMesh:
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for side in 2:
		var o := uv.size()
		for i in ALONG + 1:
			for k in ACROSS + 1:
				uv.append(Vector2(float(i) / ALONG, float(k) / ACROSS))
				uv2.append(Vector2(1 - side, 0))
		for i in ALONG:
			for k in ACROSS:
				var a := o + i * (ACROSS + 1) + k
				var q := [a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1]
				if side == 0:
					q.reverse()
				ix.append_array(q)
	var p := PackedVector3Array()
	for t in uv:
		p.append(Vector3(t.x - 0.5, 0, t.y - 0.5) * 0.1)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func room() -> int:
	return _mm.instance_count


func put(i: int, at: Transform3D, s: PackedFloat32Array) -> void:
	_mm.set_instance_transform(i, at)
	_mm.set_instance_custom_data(i, Color(s[LONG], s[BENT], s[BROWN] / 1.25, s[SEED]))
	_mm.set_instance_color(i, Color(s[WIDE] * 8.0, s[CHICKEN], s[FAT], s[RAW]))


func move(i: int, at: Transform3D) -> void:
	_mm.set_instance_transform(i, at)


func show_only(n: int) -> void:
	many = n
	_mm.visible_instance_count = n


static func grams(s: PackedFloat32Array) -> float:
	return s[LONG] * s[WIDE] * THICK * DENSE * 1.0e6


## Where the end of a strip is, seen from its middle, and which way it goes on there: the same bend as in strip.gdshader
static func end_of(s: PackedFloat32Array) -> Transform3D:
	var bend := s[BENT] * (0.75 + 0.5 * s[SEED])
	var a := bend * 0.5
	var r := s[LONG] / maxf(absf(bend), 0.05) * (1.0 if bend >= 0.0 else -1.0)
	return Transform3D(Basis(Vector3.BACK, a), Vector3(r * sin(a), r * (1.0 - cos(a)), 0))
