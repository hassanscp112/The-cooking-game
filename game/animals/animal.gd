class_name Animal
extends Item
## A whole animal, ready for the kitchen: no head, no wool, nothing inside. It is only what its parts hang on, each of them a Limb. It is carried
## with both hands, lies on its bench or on a table, or turns on the spit with the bar through it.
## Its zero is the middle of the bar, its -z goes to the neck, +y is its back. When the last part is off, nothing is left of it.

const SPECIES := "res://animals/%s.json"

var limbs: Array[Limb] = []                  # in the order of its plan. null: that one is off
var plan: Array = []                         # see animals.gd, PLANS
var seat_on: Node3D                          # the place on the spit it turns with, or null
var fire := 0.0                              # how hot it is right now


func _dress() -> void:
	card = Cards.all[kind]
	plan = Animals.plan(kind)
	ShapeMath.add_bodies(card.solid, self)
	skin = Paint.part(card.file, card.model)                 # the cords that hold it on the bar
	skin.material_override = Paint.mat(card.paint)
	skin.visible = false
	add_child(skin)
	_wide = 0.30
	process_priority = -1                                    # before its parts, after nothing: the spit asks for itself
	limbs.resize(plan.size())


func shapes_middle() -> Vector3:
	return Vector3(0, -0.02, 0.03)


func settle() -> void:
	super.settle()
	collision_layer = 0                                      # one takes hold of a part, never of the thing they hang on
	if seat_on:
		freeze = true
		collision_mask = 0
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for l in limbs:
		if is_instance_valid(l) and l.on_body == self:
			l.settle()


func hold_changed() -> void:
	super.hold_changed()
	var a := Animals.at(kitchen)
	if a == null:
		return
	if holders:
		a.taken(self)
	elif mine():
		a.put_down(self)


## it goes for good, whoever says so: the spit must not keep turning it
func _exit_tree() -> void:
	var a := Animals.at(kitchen) if is_queued_for_deletion() and is_instance_valid(kitchen) and kitchen.is_inside_tree() else null
	if a:
		a.taken(self)
		a.all.erase(self)


func _process(_dt: float) -> void:
	if seat_on and is_instance_valid(seat_on):
		global_transform = seat_on.global_transform.orthonormalized()


## One hand in front, one behind, from whatever side one comes: never both on the same pair of legs. The grips are fore, fore, hind, hind, see part.gd
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	var hind := near.z > 0.0 if absf(near.z) > 0.04 else side < 0.0
	var g: Dictionary = card.grips[(2 if hind else 0) + (0 if arm.x > 0.0 else 1)]
	var one := card.duplicate()
	one.grips = [g]
	return Grips.easy(one, side, (g.bar + g.to) * 0.5, arm, at.basis.inverse() * Vector3.UP)


func kilos() -> float:
	var g := 0.0
	for l in limbs:
		if is_instance_valid(l):
			g += l.mass
	return g


func left_on() -> int:
	return limbs.reduce(func(n: int, l: Variant) -> int: return n + int(is_instance_valid(l) and l.on_body == self), 0)
