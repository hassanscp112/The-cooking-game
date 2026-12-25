class_name EggHolds
extends Node
## An egg cracked over other food closes around it: while it is raw the pieces stick out of it, and when its white has set they belong
## to it. Mince, onion and tomato under three eggs are makhlama. From then on they go wherever the egg goes: over in the air, onto the
## turner, onto a plate, into a traveler.
##
## Whoever has the pan says which pieces an egg holds and how they lie in it; after that nothing needs to be told.

var kitchen: Kitchen
var fry: Frying
var all := {}                    # number of an egg -> {number of a piece: [its place in the egg, the pan it was fried in, seen from the egg]}
var _was := {}                   # number of an egg -> where it was drawn last
var _late := {}


## the white has just set. Only whoever has the pan asks this
func close(pan: Item, i: Skillet, e: Egg) -> void:
	var ids := PackedInt32Array()
	var seats: Array[Transform3D] = []
	var back := e.global_transform.affine_inverse()
	for b in i.t.bits:
		var o := kitchen.thing(b.id)
		if o == null or o is Egg or b.air > 0.05 and not b.rests:
			continue
		var p := back * b.at.origin
		var far := Vector2(p.x, p.z)
		var way := fposmod(far.angle(), TAU) / TAU * Egg.RAYS
		if far.length() < e.rays[int(way) % Egg.RAYS].x * 0.96 and p.y < 0.032:
			ids.append(b.id)
			seats.append((back * i.t.place(b)).orthonormalized())
	if ids.is_empty():
		return
	var iron := (back * pan.drawn()).orthonormalized()
	_close_now(pan.id, e.id, ids, seats, iron)
	if fry._others():
		_hear_close.rpc(pan.id, e.id, ids, seats, iron)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_close(pan_id: int, egg: int, ids: PackedInt32Array, seats: Array[Transform3D], iron: Transform3D) -> void:
	if fry._from_boss(pan_id) and ids.size() == seats.size() and ids.size() <= Tumble.FULL and iron.is_finite() and seats.all(func(s: Transform3D) -> bool: return s.is_finite()):
		_close_now(pan_id, egg, ids, seats, iron)


func _close_now(pan_id: int, egg: int, ids: PackedInt32Array, seats: Array[Transform3D], iron: Transform3D) -> void:
	var e := kitchen.thing(egg) as Egg
	if e == null:
		return
	var mine: Dictionary = all.get_or_add(egg, {})
	for n in ids.size():
		var o := kitchen.thing(ids[n])
		if o == null:
			continue
		if fry.pans.has(pan_id):
			fry.pans[pan_id].drop(ids[n])
		o.ride(null)
		o.inside = e
		o.afloat = true
		o.by_spoon = true
		o.settle()
		mine[ids[n]] = [seats[n].orthonormalized(), iron]
	_was.erase(egg)


## stirred to pieces before it was firm: everything is loose in the pan again
func open(egg: int, pan: Item) -> void:
	if not all.has(egg):
		return
	var mine: Dictionary = all[egg]
	all.erase(egg)
	for id: int in mine:
		var o := kitchen.thing(id)
		if o:
			fry._take_in(pan, o, fry.pans[pan.id].speed, Vector3.ZERO)


func frame() -> void:
	if _late:
		for egg: int in _late.keys():
			if kitchen.thing(egg) and _late[egg].keys().all(func(id: int) -> bool: return kitchen.thing(id) != null):
				for id: int in _late[egg]:
					_close_now(-1, egg, PackedInt32Array([id]), [_late[egg][id][0]] as Array[Transform3D], _late[egg][id][1])
				_late.erase(egg)
	for egg: int in all.keys():
		var e := kitchen.thing(egg) as Egg
		var mine: Dictionary = all[egg]
		if e == null:                                         # eaten, and they with it
			for id: int in mine:
				var o := kitchen.thing(id)
				if o:
					o.skin.visible = false
					if kitchen.host():
						kitchen.vanish(o)
			all.erase(egg)
			_was.erase(egg)
			continue
		var at := e.drawn()
		if _was.get(egg) == at and e.gone() <= 0.0:
			continue
		_was[egg] = at
		for id: int in mine:
			var o := kitchen.thing(id)
			if o == null:
				mine.erase(id)
				continue
			var seat: Transform3D = mine[id][0]
			o.global_transform = at * seat
			if o is Food and o.dice:
				(o.skin.material_override as ShaderMaterial).set_shader_parameter("pan", at * (mine[id][1] as Transform3D))
			o.skin.visible = seat.origin.x < lerpf(0.075, -0.075, e.gone())


func egg_of(id: int) -> int:
	for egg: int in all:
		if all[egg].has(id):
			return egg
	return -1


## what is in this egg, for whoever eats it
func bites(e: Item) -> Array:
	var m := Morsels.at(kitchen)
	var out := []
	if m:
		for id: int in all.get(e.id, {}):
			if kitchen.thing(id):
				out.append(m.bite(kitchen.thing(id)))
	return out


func let_all_go() -> void:
	for egg: int in all:
		for id: int in all[egg]:
			var o := kitchen.thing(id)
			if o:
				o.afloat = false
				o.by_spoon = false
				o.inside = null
				o.skin.visible = true
				if o is Food:
					fry.chips.leave(o)
				o.settle()
				o.reset_physics_interpolation()
	all.clear()
	_was.clear()
