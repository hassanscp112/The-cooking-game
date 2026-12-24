class_name Stable
extends Node3D
## Our own horse: it pulled the cart here, and for the evening it stands at the cart's shafts and watches what is cooked.
## A piece of the kitchen, see PARTS in core/kitchen.gd.

const PLACE := Vector3(-3.62, 0, 0.42)            # between its four feet
const FACES := -1.42                              # looks to the counter

var kitchen: Kitchen
var ours := Horse.new(1)


func _ready() -> void:
	ours.ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))
	add_child(ours)
	ours.dress()
	ours.stand_at(PLACE, FACES)
	ours.watch = _worth_a_look
	for x in [-0.45, 0.15, 0.62]:
		var p := ours.transform * Vector3(0, 0, x)
		kitchen.blocks.append(Vector3(p.x, p.z, 0.46))


func _worth_a_look() -> Variant:
	var c := kitchen.my_cook()
	return c.head if c else null
