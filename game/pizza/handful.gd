class_name Handful
extends Item
## A handful of torn cheese. It is one thing with so many millilitres in it, and gets smaller while you strew it.

const FULL := 58.0
const STEPS := 8                 # sizes it is drawn in

var left := FULL
var _seen := -1
static var _heaps: Array[ArrayMesh] = []


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://pizza/shred.gdshader")
	m.set_shader_parameter("grain", preload("res://pizza/grain.png"))
	m.set_shader_parameter("loose", true)
	skin.material_override = m
	add_child(skin)
	_wide = 0.036
	show_left()


func show_left() -> void:
	if _heaps.is_empty():
		for i in STEPS:
			_heaps.append(_heap(int(44.0 * (i + 1.0) / STEPS)))
	var n := clampi(ceili(left / FULL * STEPS) - 1, 0, STEPS - 1)
	if n != _seen:
		_seen = n
		skin.mesh = _heaps[n]


## so many shreds in a mound, the lowest first
static func _heap(many: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	return Shreds.many(range(many).map(func(i: int) -> Transform3D:
		var q := sqrt((i + 0.5) / 44.0)
		var a := i * 2.4
		var out := (1.0 - q * 0.75) * 0.034
		return Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), r.randf() * TAU, r.randf_range(-0.7, 0.7))), Vector3(cos(a) * out, 0.004 + q * q * 0.026, sin(a) * out))))


func pack() -> PackedByteArray:
	return PackedFloat32Array([left]).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	if data.size() == 4:
		left = clampf(data.decode_float(0), 0.0, FULL)
		show_left()
