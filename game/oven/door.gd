class_name OvenDoor
extends Item
## The oven's door: a slab off the end of a log, with a bent branch to hold it by. Its zero is the middle of that handle, the slab stands behind it at -Z.
## In the mouth of the oven it chokes the flames and keeps heat and steam in. Without anybody's hand it is there or leans on the wagon.

const LOW := -0.112                      # the same numbers as in tools/art/oven_tools.py
const BACK := -0.078

var stands := false                      # in the mouth


func _oven() -> Oven:
	return kitchen.get_node_or_null("Oven") as Oven if is_instance_valid(kitchen) else null


func _physics_process(dt: float) -> void:
	if mine() and not freeze and holders.is_empty() and global_position.distance_to(home.origin) > 0.05:      # left somewhere: back to its place at the oven
		_lost += dt
		if _lost > 1.6:
			_lost = 0.0
			lean()
		return
	super(dt)


## 1 leans on the wagon, 2 stands in the mouth, 0 on its way or in a hand
func rests() -> int:
	return 0 if holders or carrier or inside or _tips >= 0.0 else 2 if stands else 1 if global_position.distance_to(home.origin) < 0.06 else 0


## it leans on the wagon again
func lean() -> void:
	put(home)


## it is there, without a way to it
func put(to: Transform3D) -> void:
	global_transform = to
	shelve(true)
	reset_physics_interpolation()
	kitchen._still[id] = false


## somebody with full hands nudged it: it goes there by itself, in an arc
func tip_out() -> void:
	if kitchen.linked():
		_hear_tip.rpc()
	_hear_tip()


@rpc("any_peer", "reliable", "call_remote", 5)
func _hear_tip() -> void:
	if holders.is_empty():
		_tips = 0.0
		_was = global_transform
		stands = false
		shelve(true)
		Sfx.play("wood", global_position, 0.5, 0.8)


var _tips := -1.0
var _was := Transform3D()


## everybody sees for himself where it is: put near one of its two places it stands right there
func _process(dt: float) -> void:
	var o := _oven()
	if o == null:
		return
	if _tips >= 0.0:
		_tips += dt / 0.55
		var k := smoothstep(0.0, 1.0, _tips)
		var t := _was.interpolate_with(home, k)
		t.origin += o.room.global_basis.z * 0.22 * sin(PI * minf(k, 1.0))
		global_transform = t.orthonormalized()
		if _tips >= 1.0 or holders:
			_tips = -1.0
			if holders.is_empty():
				lean()
				Sfx.play("door_thud", global_position, 0.3, 1.2)
		return
	var there := o.shut_place()
	var was := stands
	stands = holders.is_empty() and carrier == null and global_position.distance_to(there.origin) < 0.06
	if stands and not shelved and mine():
		put(there)
	elif holders.is_empty() and carrier == null and not shelved and mine() and global_position.distance_to(home.origin) < 0.06:
		lean()
	if stands != was and stands:
		Sfx.play("door_thud", there.origin, 0.27, 0.95)
		Sfx.play("wood", there.origin, 0.35, 0.62)
		Sfx.buzz(18)
