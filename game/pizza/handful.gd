class_name Handful
extends Item
## A handful of what is strewn: torn cheese, olives, corn ... It is one thing with so many millilitres in it, and gets smaller while you strew it.

const STEPS := 8                 # sizes it is drawn in

var left := 0.0
var _seen := -1
var ran := 0.0                   # millilitres that have run out of it and that nobody has taken yet
var _had := -1.0                 # millilitres, before the fire got at it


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


## Cheese runs: the heap sinks down, and what has run is no handful any more but lies in the pan or swims in the soup. Who cooks it says so, see cooking/nature.gd
func wear(done: float, gone: float, melted: float, _wet := false) -> void:
	if Nature.of(kind).runs <= 0.0:                          # a leaf goes limp, corn and olives swell a little and then wrinkle
		var d := minf(done, 1.0)
		skin.scale = Vector3(1.0 - 0.15 * d, 1.0 - 0.55 * d, 1.0 - 0.15 * d) if Strewn.KINDS[kind].soft.x > 0.0 else Vector3.ONE * (1.0 + 0.05 * d - 0.16 * gone)
		return
	if melted <= 0.0:
		return
	if _had < 0.0:
		_had = left
	ran += maxf(0.0, left - _had * (1.0 - melted))
	left = _had * (1.0 - melted)
	show_left()
	skin.scale = Vector3(1.0 + 0.5 * melted, 1.0 - 0.6 * melted, 1.0 + 0.5 * melted)


func pack() -> PackedByteArray:
	return PackedFloat32Array([left]).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	if data.size() == 4:
		left = clampf(data.decode_float(0), 0.0, full())
		show_left()
