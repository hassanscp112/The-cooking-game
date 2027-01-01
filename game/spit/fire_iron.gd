class_name FireIron
extends Item
## The iron that lies in the embers of the spit and of the tower. Pushed in it opens them and they blaze up, drawn out they sink under their ash.
## So one sees from its handle how strong the fire is. A hand moves it, nobody carries it off. What it does: "the iron in the embers" in turner.gd
## Only what one sees slides: its body lies along the whole way, so whoever clicks again without moving still finds it.

const FILE := "res://spit/fire_iron.glb"
const GRIP := 0.066                          # half as long as its handle; the same numbers are in tools/art/fire_iron.py
const LONG := {fire_iron = 0.52, fire_iron_short = 0.36}       # from the middle of its handle to the end of its blade
const SLIDES := {fire_iron = 0.18, fire_iron_short = 0.145}    # so far it goes in
const SAYS := ["Gentle fire", "Good fire", "Fierce fire"]      # the word under the dot

var on: Turner
var berth: Transform3D                       # where it lies, seen from its fire


static func lies(handle: Vector3, tip_: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(tip_ - handle), handle)


func _dress() -> void:
	super()
	card = card.duplicate()                              # its word is its own: two fires may burn differently
	skin.layers = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func settle() -> void:
	collision_layer = LAYER
	collision_mask = 0
	freeze = true


func empty_out() -> void:
	pass


func hear(_at: Transform3D, _v: Vector3) -> void:
	pass


func _physics_process(_dt: float) -> void:
	quiet = 9.0                                          # nothing to tell about its place


## players may carry the whole station somewhere else, and its iron sticks out further than what stands on it: so it sees to that by itself
func goes_along() -> void:
	var at := on.global_transform * berth
	if not at.is_equal_approx(global_transform):
		global_transform = at
		home = at


## it lies as the fire is
func slid() -> void:
	skin.position.z = -SLIDES[kind] * on.fire
	card.called = SAYS[0 if on.goal < 0.25 else 1 if on.goal < 0.75 else 2]


## the middle of its handle, in the world, and how it lies
func handle() -> Transform3D:
	return skin.global_transform


## the middle of its way, and that stays where it is
func middle() -> Vector3:
	return global_transform * Vector3(0, 0, -0.5 * SLIDES[kind])


## Where one looks who moves it, so that one sees what the fire does: where its blade lies in the open embers, or from the handle a little towards the meat
func watched() -> Vector3:
	return global_transform * Vector3(0, 0.02, -LONG[kind] - 0.02) if kind == "fire_iron" else middle() + on.global_basis * Vector3(-0.05, 0.03, 0.0)


## the end of its blade
func tip() -> Vector3:
	return skin.global_transform * Vector3(0, -0.03, -LONG[kind])
