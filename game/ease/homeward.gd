class_name Homeward
extends Node
## Things on the way back to their place, in a short arc. One key does that with what you hold (FlatHands._put_away). Whoever let go of
## it moves it, so friends see the same flight, and anybody may take it out of the air.

const FAR := 30.0                # from farther away nothing flies home: it is put down where you are
## with something in them these are a meal, or on the way to be one: they stay with the cook
const MEALS := ["bowl", "deep_bowl", "noodle_bowl", "plate", "flat_plate", "glass", "pot", "wide_pot", "bigpot", "cauldron", "pan", "frypan",
	"kettle", "roast_pan", "tray", "big_tray", "mixing_bowl", "wash_bowl", "rib_dish", "fish_tray", "leaf_dish"]

var kitchen: Kitchen
var _on := []                    # {it, from, to, high, t, secs, turn}


static func at(k: Kitchen) -> Homeward:
	var h := k.get_node_or_null("Homeward") as Homeward
	if h == null:
		h = Homeward.new()
		h.name = "Homeward"
		h.kitchen = k
		k.add_child(h)
	return h


## where this belongs, or null: it has no place, or somebody took it, or it isn't what it was
static func place(it: Item, from: Vector3, outline: Array) -> Variant:
	var k := it.kitchen
	if it.cargo or it.train or it.kind.begins_with("ware_") or it.kind in MEALS and k.ask("pours", it):
		return null
	var born := it.id >= 7000 and it.id < 35000 or it.one_of_many()      # made while you play: its home is only where it came to be. See "Numbers" in the README
	var to := it.home
	if ToolRest.belongs(it):
		to = ToolRest.home_of(it)
	elif it is Food:
		if it.cuts > 0 or it.root != it.id or not Morsels.at(k).of(it).fresh():
			return null
		if born:
			var pantry := k.get_node_or_null("Pantry") as Pantry
			for c: Pantry.Crate in pantry.crates if pantry else []:
				if c.kind == it.kind and c.room() > 0 and c.global_position.distance_to(from) < FAR:
					return c.global_transform * Transform3D(Basis(Vector3.UP, it.global_basis.get_euler().y), Vector3(0, 0.17, 0))
			return null
	elif born or it.id >= 36200 and it.id < 37000:      # a basket of the shop's
		return null
	if to.origin.distance_to(from) > FAR:
		return null
	return to if room(it, to, outline) else null


static func room(it: Item, to: Transform3D, outline: Array) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = Item.LAYER
	q.exclude = [it.get_rid()]
	for f: Array in outline:
		q.shape = f[0]
		q.transform = Transform3D(to.basis, to.origin + Vector3.UP * 0.004) * (f[1] as Transform3D)
		for hit in it.get_world_3d().direct_space_state.intersect_shape(q, 4):
			var o := hit.collider as Item
			if o and not o.holders and not o.shelved and o.global_position.distance_to(o.home.origin) > 0.04:      # its old neighbours made room for it before
				return false
	return true


func send(it: Item, to: Transform3D) -> void:
	var from := it.global_transform
	var far := from.origin.distance_to(to.origin)
	_on = _on.filter(func(f: Dictionary) -> bool: return f.it != it)
	_on.append({it = it, from = from, to = to, high = clampf(far * 0.22, 0.12, 1.6), t = 0.0, secs = clampf(0.22 + far * 0.09, 0.28, 1.5)})
	it.laid = false
	it.collision_mask = 0
	it.collision_layer = Item.CARRIED                        # or its neighbours would still bump into it, and it threw them off the shelf when it came
	it.linear_damp = 0.0
	Sfx.play("grab", from.origin, 0.4, 1.2)


func flies(it: Item) -> bool:
	return _on.any(func(f: Dictionary) -> bool: return is_same(f.it, it))


func _physics_process(dt: float) -> void:
	for f: Dictionary in _on.duplicate():
		if not is_instance_valid(f.it):
			_on.erase(f)
			continue
		var it: Item = f.it
		if it.holders or it.inside or it.carrier or not it.mine():      # somebody has it
			_end(f)
			continue
		f.t += dt
		var u: float = minf(f.t / f.secs, 1.0)
		if u >= 1.0:
			_end(f)
			it.global_transform = f.to
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
			it._last_v = Vector3.ZERO
			it.reset_physics_interpolation()
			it.quiet = 0.0
			it.sleeping = true                               # it lay like this before
			if it.has_method("came_home"):                   # some don't simply lie there
				it.call("came_home")
			kitchen.knock(it, "wood", clampf(0.2 + it.mass * 0.12, 0.2, 0.5))
			continue
		var s := smoothstep(0.0, 1.0, u)
		var p: Vector3 = f.from.origin.lerp(f.to.origin, s) + Vector3.UP * f.high * sin(u * PI)
		it.freeze = false
		it.sleeping = false
		it.linear_velocity = (p - it.global_position) / dt
		var want: Quaternion = f.from.basis.get_rotation_quaternion().slerp(f.to.basis.get_rotation_quaternion(), s)
		var by := want * it.global_basis.get_rotation_quaternion().inverse()
		by = -by if by.w < 0.0 else by
		it.angular_velocity = by.get_axis() * by.get_angle() / dt if by.get_angle() > 0.0005 else Vector3.ZERO


func _end(f: Dictionary) -> void:
	_on.erase(f)
	f.it.linear_damp = 0.15
	f.it.settle()
