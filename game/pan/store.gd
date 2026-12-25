class_name PanStore
extends Node3D
## What never runs out beside the pan: eggs in their nest, butter in its pot. The model is only for the eye; what lies on top is real.
## Take it and after a moment the next one is there. Put a whole one back and it is part of the heap again.
## Like the crates of the pantry, for things that are no food to cut. The host decides when a new one comes and what number it has.

const FIRST := 37000
const LAST := 37999
const SOON := 0.35
const RISES := 0.40

var kitchen: Kitchen
var kind := ""
var number := 0                  # the first of my hundred numbers
var top: Array[Transform3D] = [] # where the real ones lie, in here
var crate: Pantry.Crate
var _next := 0
var _in: Array[Transform3D] = []  # the same, seen from the crate


func setup(k: Kitchen, what: String, model: String, at: Transform3D, places: Array, half: Vector3, n: int) -> void:
	kitchen = k
	kind = what
	name = "Store_" + what
	number = FIRST + n * 200
	_next = number
	crate = Pantry.Crate.new()
	crate.kitchen = k
	crate.kind = what
	crate.half = half
	crate.collision_layer = 1
	crate.collision_mask = 0
	crate.transform = at
	add_child(crate)
	var m := Paint.part("res://pan/pan.glb", model)
	m.material_override = Paint.mat("res://pan/pan.png", 0.0)
	crate.add_child(m)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = half.x
	s.height = half.y * 2.0
	c.shape = s
	c.position.y = half.y
	crate.add_child(c)
	for p: Transform3D in places:
		crate.places.append(at * p)
		_in.append(p)
		crate.ids.append(-1)
		crate.gone.append(0.0)
	for i in places.size():
		_put(i, _next, false)
		_next += 1


## its crate stands somewhere else now
func moved() -> void:
	for i in crate.places.size():
		crate.places[i] = crate.global_transform * _in[i]


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _physics_process(dt: float) -> void:
	if not kitchen.host():
		return
	for i in crate.ids.size():
		var it := kitchen.thing(crate.ids[i])
		if it and it.shelved:
			crate.gone[i] = 0.0
			continue
		crate.gone[i] += dt
		if crate.gone[i] > SOON:
			crate.gone[i] = 0.0
			for k in 200:
				_next = number + (_next - number + 1) % 200
				if not kitchen.by_id.has(_next):
					break
			_say(i, _next)
			if _friends():
				_say.rpc(i, _next)
	if Engine.get_physics_frames() % 4 == 0:
		for it in kitchen.items:                               # laid back: it goes down into the heap before it can roll off
			if it.kind == kind and not it.shelved and it.holders.is_empty() and it.inside == null and it.carrier == null and not it.afloat \
					and it.linear_velocity.length() < 1.3 and not it.get("cracked") and crate.over(it.global_position) and crate.to_local(it.global_position).y < 0.13:
				kitchen.vanish(it, true)
				return


@rpc("authority", "reliable", "call_remote", 4)
func _say(i: int, id: int) -> void:
	if i >= 0 and i < crate.places.size() and kitchen.thing(id) == null:
		_put(i, id, true)


func _put(i: int, id: int, rises: bool) -> void:
	var it := kitchen.make(kind, id, crate.places[i])
	it.shelve(true)
	crate.ids[i] = id
	if rises:
		it.skin.position = it.global_basis.inverse() * Vector3.DOWN * 0.030
		it.create_tween().tween_property(it.skin, "position", Vector3.ZERO, RISES).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## the friend who comes later: these are the ones on top
func pack() -> Array:
	return crate.ids.duplicate()


func unpack(ids: Array) -> void:
	for i in mini(ids.size(), crate.ids.size()):
		crate.ids[i] = int(ids[i])
		var it := kitchen.thing(crate.ids[i])
		if it and it.holders.is_empty() and it.global_position.distance_to(crate.places[i].origin) < 0.02:
			it.shelve(true)


func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it.id >= number and it.id < number + 200 and not it.shelved and it.holders.is_empty() and it.inside == null:
			kitchen.vanish(it, true)
