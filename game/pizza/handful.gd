class_name Handful
extends Item
## A handful of torn cheese. It is one thing with so many millilitres in it, and gets smaller while you strew it.

const FULL := 62.0
const STEPS := 8                 # sizes it is drawn in

var left := FULL
var _seen := -1
static var _heaps: Array[ArrayMesh] = []


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.material_override = Paint.mat("res://pizza/strewn.png")
	add_child(skin)
	_wide = 0.036
	show_left()


func show_left() -> void:
	if _heaps.is_empty():
		for i in STEPS:
			var part := (i + 1.0) / STEPS
			_heaps.append(Shreds.heap(0.040 * pow(part, 0.38), 0.030 * pow(part, 0.38), 5 + 4 * i, 4))
	var n := clampi(ceili(left / FULL * STEPS) - 1, 0, STEPS - 1)
	if n != _seen:
		_seen = n
		skin.mesh = _heaps[n]


func pack() -> PackedByteArray:
	return PackedFloat32Array([left]).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	if data.size() == 4:
		left = clampf(data.decode_float(0), 0.0, FULL)
		show_left()
