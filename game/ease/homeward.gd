class_name Homeward
extends Node
## Things on the way back to their place, in a short arc. One key does that with what you hold (FlatHands._put_away). Whoever let go of
## it moves it, so friends see the same flight, and anybody may take it out of the air.

const FAR := 30.0                # from farther away nothing flies home: it is put down where you are
## with something in them these are a meal, or on the way to be one: they stay with the cook
const MEALS := ["bowl", "deep_bowl", "noodle_bowl", "plate", "flat_plate", "dinner_plate", "glass", "pot", "wide_pot", "bigpot", "cauldron", "pan", "frypan",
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
	if it is Handful:                                        # the rest of it goes back into its own bowl
		var z := k.get_node_or_null("Pizzas") as Pizzas
		for t: Pizzas.Tub in z.tubs if z else []:
			if t.kind == it.kind and (it as Handful).fresh() and t.global_position.distance_to(from) < FAR:
				return t.global_transform * Transform3D(Basis(), Vector3(0, t.up, 0))
		return null
	if ToolRest.belongs(it):
		to = ToolRest.home_of(it)
	elif it.kind == "dinner_plate" and Plates.at(k):
		to = Plates.at(k).next_home(it)
	elif it is Food:
		if it.cuts > 0 or it.root != it.id or not Morsels.at(k).of(it).fresh():
			return null
		if born:
			var pantry := k.get_node_or_null("Pantry") as Pantry
			for c: Pantry.Crate in pantry.crates if pantry else []:
				if c.kind == it.kind and c.room() > 0 and c.global_position.distance_to(from) < FAR:
					return c.global_transform * Transform3D(Basis(Vector3.UP, it.global_basis.get_euler().y), Vector3(0, 0.17, 0))
			return null
	elif Stock.counts and Pantry.whole(it):                  # an egg
		var nest := (k.get_node("Pantry") as Pantry).other(it.kind) if k.has_node("Pantry") else null
		if nest and nest.room() > 0 and nest.global_position.distance_to(from) < FAR:
			return nest.global_transform * nest.heap.at[nest.left].translated(Vector3.UP * 0.02)
		return null
	elif born or it.id >= 36200 and it.id < 37000:      # a basket of the shop's
		return null
	if to.origin.distance_to(from) > FAR:
		return null
	return to if room(it, to, outline) else null


## plates stand in each other, whichever comes first
static func _one_pile(it: Item, o: Item) -> bool:
	return it.kind == "dinner_plate" and o.kind == it.kind and Plates.at(it.kitchen) != null and Plates.at(it.kitchen).piled(o)


static func room(it: Item, to: Transform3D, outline: Array) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = Item.LAYER
	q.exclude = [it.get_rid()]
	for f: Array in outline:
		q.shape = f[0]
		q.transform = Transform3D(to.basis, to.origin + Vector3.UP * 0.004) * (f[1] as Transform3D)
		for hit in it.get_world_3d().direct_space_state.intersect_shape(q, 4):
			var o := hit.collider as Item
			if o and not o.holders and not o.shelved and o.global_position.distance_to(o.home.origin) > 0.04 and not _one_pile(it, o):      # its old neighbours made room for it before
				return false
	return true


## "Tidy the table" on the slate. It only puts things in order: what was knocked over, rolled away or left lying about goes back to its place.
## Nothing is made new, filled up, emptied, lit or taken away, and the clock goes on. Hassan, 2027-01-01: "make the button of tidy the table just for
## organizing. It will not reset, it will not give you back stuff". Only the host does this. Says how many things went
func everything() -> int:
	var homes := {}                                          # thing -> where it goes
	for it in kitchen.items:
		var to: Variant = _astray(it)
		if to != null:
			homes[it] = to
	var plates := 0
	for it: Item in homes:                                   # one on the other, not all on the same place
		if it.kind == "dinner_plate" and Plates.at(kitchen):
			homes[it] = Plates.at(kitchen).next_home(it, plates)
			plates += 1
	var held := {}                                           # what lies in a vessel or on a tray -> all it lies in
	for v in kitchen.items:
		if (v.card.solid[0].has("wall") or v.card.has("tray") or v.kind in BOARDS) and not v.card.has("dips"):
			for o in _on_it(v):
				held.get_or_add(o, []).append(v)
	var less := true
	while less:                                              # one that stays may be the reason why another one stays
		less = false
		for it: Item in homes.keys():
			if not _may_go(it, homes, held):
				homes.erase(it)
				less = true
	var all := homes.keys()
	all.sort_custom(func(a: Item, b: Item) -> bool: return homes[a].origin.y < homes[b].origin.y)      # the lower bowl before the one that stands in it
	var gap := minf(0.06, 0.9 / maxf(1.0, all.size()))
	for i in all.size():
		kitchen.claim(all[i])
		send(all[i], homes[all[i]], i * gap, 1.0 / sqrt(all.size()))
	kitchen.tell_homing(PackedInt32Array(all.map(func(it: Item) -> int: return it.id)), all.size() * gap + 1.8)
	Sfx.play("puff", Vector3(0, 1.1, 0), 0.4)
	return all.size()


const BOARDS := ["board", "iron_plate"]
## food somebody works at or eats: it stays where it is, whatever it looks like
const WORK := ["Dough", "ShapedDough", "Flatbread", "Ribbons", "NoodleBundle", "Mince", "Kebab", "Patty", "Egg", "Curd", "ButterLump", "SoftEgg", "Handful", "PizzaSlice",
	"Slices", "Shavings", "Catch", "Giant", "UsedHood", "Barrow", "Armful", "WoodPiece", "FireLoad", "RoofPart", "Cloth"]


## where this has to go, or null: it is at home, in use, or not to be touched
func _astray(it: Item) -> Variant:
	if it.holders or it.inside or it.carrier or it.train or it.afloat or it.shelved or it.on_the_road or it.boss == Guests.NOBODY or flies(it):
		return null
	if it.card.has("hangs") or it.card.has("fixed") or it is Food and it.on_body or _made_by(it) in WORK or it.pace().length() > 1.5:
		return null
	if it is TravelGear and it.where != "" or it.has_method("bare") and not it.call("bare"):      # meat is on this iron
		return null
	var heat := 0.0
	if it is Food or it.is_vessel():                         # it stands on a fire or lies on the coals
		for p in kitchen.who(&"heat_under"):
			heat = maxf(heat, p.heat_under(it))
	if heat > 0.05:
		return null
	var to: Variant = place(it, it.global_position, [])
	if to == null or to.origin.distance_to(it.global_position) < 0.05 and (it.global_basis.y.dot(to.basis.y) > 0.9 or not it.card.solid[0].has("wall")):
		return null                                          # a rake may have rolled over where it lies, a bowl may not
	return to


static func _made_by(it: Item) -> String:
	return (it.get_script() as Script).get_global_name()


func _on_it(v: Item) -> Array[Item]:
	if not v.kind in BOARDS:
		return kitchen.riders(v)
	var out: Array[Item] = []
	var b := v.skin.mesh.get_aabb()
	for o in kitchen.items:
		var p := v.global_transform.affine_inverse() * o.global_position
		if o != v and not o.holders and p.x > b.position.x and p.x < b.end.x and p.z > b.position.z and p.z < b.end.z and p.y > b.end.y - 0.02 and p.y < b.end.y + 0.12:
			out.append(o)
	return out


## so near to a round thing that stays that it would stand on its foot
func _leans(it: Item, to: Transform3D, homes: Dictionary) -> bool:
	return kitchen.items.any(func(o: Item) -> bool: return o != it and not homes.has(o) and not o.holders and o.is_vessel() and absf(o.global_position.y - to.origin.y) < 0.05 and o.global_position.distance_to(to.origin) < o.wide() + it.wide())


## what never moves, like the knife block
func _in_the_way(it: Item, to: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	return FlatHands._outline(it).any(func(f: Array) -> bool:
		q.shape = f[0]
		q.transform = Transform3D(to.basis, to.origin + Vector3.UP * 0.02) * (f[1] as Transform3D)
		return not it.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty())


## is that its usual place, in there? The loaves live in their basket, the walnuts in their bowl
func _lives_in(o: Item, v: Item) -> bool:
	var p := v.home.affine_inverse() * o.home.origin
	return Vector2(p.x, p.z).length() < v.wide() and p.y > -0.02 and p.y < 0.4


func _may_go(it: Item, homes: Dictionary, held: Dictionary) -> bool:
	for v: Item in held.get(it, []):
		if not (homes.has(v) and (not it is Food or _lives_in(it, v))) and (it is Food or not v.kind in BOARDS):      # somebody put it in there. A knife on a board is only left lying
			return false
	for o: Item in held:
		if it in held[o] and not homes.has(o):               # and with this on it, it would be the tablecloth trick
			return false
	if not _taken(it, homes[it], homes):
		return true
	if not Item.near_ground(it.global_position, 0.3) and it.global_basis.y.dot(homes[it].basis.y) > 0.9:
		return false                                         # it stands well where it is
	var beside: Variant = _beside(it, homes)
	if beside == null:
		return false
	homes[it] = beside
	return true


## its place is taken, and it lies in the dirt: the nearest free one round there
func _beside(it: Item, homes: Dictionary) -> Variant:
	var to: Transform3D = homes[it]
	var space := it.get_world_3d().direct_space_state
	for ring in range(1, 6):
		for i in 12:
			var at := to.translated(Vector3(0.12 * ring, 0, 0).rotated(Vector3.UP, TAU * i / 12.0))
			var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(at.origin + Vector3.UP * 0.05, at.origin + Vector3.DOWN * 0.06, 1))
			if under and not homes.keys().any(func(o: Item) -> bool: return o != it and homes[o].origin.distance_to(at.origin) < o.wide() + it.wide()) and not _taken(it, at, homes, true) and not _leans(it, at, homes) and not _in_the_way(it, at):
				return at
	return null


## something that stays stands there. `all`: what is at home there counts, too
func _taken(it: Item, to: Transform3D, homes: Dictionary, all := false) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = Item.LAYER | int(all)                 # and not half on the edge of the knives' rest
	q.exclude = [it.get_rid()]
	for f: Array in FlatHands._outline(it):
		q.shape = f[0]
		q.transform = Transform3D(to.basis, to.origin + Vector3.UP * 0.004) * (f[1] as Transform3D)
		for hit in it.get_world_3d().direct_space_state.intersect_shape(q, 8):
			var o := hit.collider as Item
			if all and o == null:
				return true
			if o and not o.holders and not o.shelved and not homes.has(o) and not _one_pile(it, o) and (all or o.global_position.distance_to(o.home.origin) > 0.04):
				return true
	return false


## `wait`: seconds until it sets off. `loud`: many at once would only be a noise
func send(it: Item, to: Transform3D, wait := 0.0, loud := 1.0) -> void:
	var from := it.global_transform
	var far := from.origin.distance_to(to.origin)
	_on = _on.filter(func(f: Dictionary) -> bool: return f.it != it)
	_on.append({it = it, from = from, to = to, high = clampf(far * 0.22, 0.12, 1.6), t = -wait, loud = loud, secs = clampf(0.22 + far * 0.09, 0.28, 1.5)})
	it.laid = false
	it.homes_by = Time.get_ticks_msec() + int((wait + 1.8) * 1000.0)
	it.collision_mask = 0
	it.collision_layer = Item.CARRIED                        # or its neighbours would still bump into it, and it threw them off the shelf when it came
	it.linear_damp = 0.0
	Sfx.play("grab", from.origin, 0.4 * loud, 1.2)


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
		var u: float = clampf(f.t / f.secs, 0.0, 1.0)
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
			kitchen.knock(it, "wood", clampf(0.2 + it.mass * 0.12, 0.2, 0.5) * f.loud)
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
	f.it.homes_by = 0
	f.it.settle()
