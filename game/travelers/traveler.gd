class_name Traveler
extends Node3D
## Somebody who comes to the cart to eat. Stands with its zero on the ground under the counter's edge and looks to -Z, at the cook.
## The game only ever calls: arrive(), eat(good), leave(). In between a traveler waits by itself, in its own way.

signal arrived
signal finished(good: bool)            # done eating and done showing what it thought of it
signal gone
signal bump(strength: float)           # something shakes the cook
signal omen(strength: float)           # the lamps notice before you do: 0 calm, 1 nearly out

const TOP := 1.0                       # height of the counter
var busy := false                      # in the middle of something, not just waiting
var here := false
var bowl: Node3D                       # what it was served
var eyes := Callable()                 # gives the place of the cook's eyes in the world, if there is a cook to look at
var _run := 0                          # every new thing it does cancels the one before


func arrive() -> void:
	pass


## already at the cart, without the arriving
func stand() -> void:
	pass


func eat(_good: bool) -> void:
	pass


func leave() -> void:
	pass


## waits, and says whether this is still what it should be doing
func rest(secs: float, run: int) -> bool:
	await get_tree().create_timer(secs, true, false, false).timeout
	return is_inside_tree() and run == _run


func new_run() -> int:
	_run += 1
	return _run


## a bowl of soup of the traveler's own, for as long as serving is not part of the game yet
static func soup_bowl() -> Node3D:
	var b := Node3D.new()
	var m := Paint.part(Cards.KIT, "Soup_Bowl")
	m.material_override = Paint.mat(Cards.KIT_PAINT)
	b.add_child(m)
	var s := MeshInstance3D.new()
	s.name = "Soup"
	var c := CylinderMesh.new()
	c.top_radius = 0.0735
	c.bottom_radius = 0.05
	c.height = 0.02
	c.radial_segments = 14
	c.rings = 1
	s.mesh = c
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("7a4a1c")
	sm.roughness = 0.35
	sm.metallic_specular = 0.4
	s.material_override = sm
	s.position.y = 0.053
	b.add_child(s)
	return b
