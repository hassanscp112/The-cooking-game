class_name Handful
extends Item
## A handful of what is strewn: torn cheese, olives, corn ... It is one thing with so many millilitres in it, and gets smaller while you strew it.

const STEPS := 8                 # sizes it is drawn in

var left := 0.0
var _seen := -1


func full() -> float:
	return Strewn.KINDS[kind].full


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.material_override = Strewn.paint(kind)
	add_child(skin)
	_wide = 0.036
	left = full()
	show_left()


## true: it looks smaller now
func show_left() -> bool:
	var n := clampi(ceili(left / full() * STEPS) - 1, 0, STEPS - 1)
	if n == _seen:
		return false
	_seen = n
	skin.mesh = Strewn.in_hand(kind, n, STEPS)
	return true


## something else in the hand, or more or less of it
func become(what: String, ml: float) -> void:
	if what != kind:
		kind = what
		card = Cards.all[kind]
		skin.material_override = Strewn.paint(kind)
		_seen = -1
	left = clampf(ml, 0.0, full())
	show_left()


func pack() -> PackedByteArray:
	return PackedFloat32Array([left]).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	if data.size() == 4:
		left = clampf(data.decode_float(0), 0.0, full())
		show_left()
