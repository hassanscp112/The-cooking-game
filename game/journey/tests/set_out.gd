extends "res://evening/tests/save.gd"
## A journey begins, is saved, goes on, and leaves the endless game as it was:
##   godot --headless --fixed-fps 60 res://journey/tests/set_out.tscn
var j: Journey

func tests() -> Array[Callable]:
	super()
	return [_endless, _sets_out, _goes_on, _endless_again, _counts_otherwise, _clean_up]


var _was := {}
var _rail := Vector3.ZERO
func _look() -> Dictionary:
	var out := {}
	for it in k.items:
		if it.id < 40000 and not it is Haul:
			out[it.id] = [it.kind, it.home.origin.snappedf(0.01)]
	return {items = out, tables = _by_name(), laid = k._laid.size(), crates = (k.get_node("Pantry") as Pantry).crates.map(func(q: Pantry.Crate) -> Array: return [q.kind, q.position.snappedf(0.001)])}


func _by_name() -> Dictionary:
	var out := {}
	for t in k.tables:
		out[t.spot] = [t.at, t.half]
	return out


func _endless() -> void:
	j = k.get_node("Journey")
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	await wait(1.0)
	check("the endless game has the cooking cart", not Journey.on and k.tables[0].half == Kitchen.TABLE)
	_rail = e.rail.position
	_was = _look()


## the table at the back really rests on the cart: its two props stand on blocks at the posts, and go up with it without going through anything
func _props() -> void:
	var cart := j.cart
	var legs := cart.get_node("Tail/Legs") as Node3D
	var long := OpenCart._prop().length()
	var here := cart.global_transform.affine_inverse()
	var foot := func(s: float) -> Vector3: return here * legs.global_transform * Vector3(0, -long, s * OpenCart.FOOT.z)
	for s: float in [-1.0, 1.0]:
		check("the table's prop stands on its block", foot.call(s).distance_to(OpenCart.FOOT * Vector3(1, 1, s)) < 0.003, foot.call(s))
	var through := []
	for i in 51:
		cart.parked(i / 50.0)
		var f: Vector3 = foot.call(1.0)
		var top: Vector3 = here * legs.global_position
		for n in 11:                                         # all along it: behind the posts, or right on the block
			var q := f.lerp(top, n / 10.0)
			if q.x > -OpenCart.HALF.x - 0.010 or n == 0 and q.y < OpenCart.FOOT.y - 0.004 and q.x > -OpenCart.HALF.x - 0.034:
				through.append([i / 50.0, n, q.snappedf(0.001)])
	check("and it folds up without going through the cart", through.is_empty(), through.slice(0, 4))
	cart.parked(1.0)


func _sets_out() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	await wait(1.0)
	check("a journey", Journey.on and k.tables[0].half == OpenCart.HALF)
	check("the rail for the slips is on this cart too", k.tables[0].gap(Vector2(e.rail.position.x, e.rail.position.z + 0.02)) == 0.0 and Evening.SLIP_Z > OpenCart.EDGE - 0.03, e.rail.position)
	check("no stoves, no shelf wagon, but a back board", k.tables.map(func(t: Table) -> String: return t.spot).all(func(s: String) -> bool: return s in ["", "tray_stand", "tail"] or s.begins_with("shop")), k.tables.map(func(t: Table) -> String: return t.spot))
	_props()
	check("one pot for the cook, and one over the travelers' fire", k.of("pot").is_empty() and _pots() == [Tripod.POT, CampTripod.BIG], _pots())
	var board := thing("board")
	check("the board lies on the back board", board.global_position.distance_to(board.home.origin) < 0.03 and k.table_at(Vector2(board.global_position.x, board.global_position.z)).spot == "tail", [board.global_position, board.home.origin])
	for it in k.items:
		if it.id < 39000 and not it.shelved and it.kind != "bucket" and it.kind != "ladle" and it.kind != "cauldron":
			check("%s %d lies still" % [it.kind, it.id], it.global_position.distance_to(it.home.origin) < 0.03 and it.global_position.y > 0.9, [it.global_position, it.home.origin])
	var p: Pantry = k.get_node("Pantry")
	check("the knife, the salt and the bowls all came along, the rest comes one by one", k.of("knife").size() == 1 and k.of("bowl").size() == 3 and [11, 29, 30].all(func(id: int) -> bool: return k.thing(id) != null) and p.sack("salt") and p.sack("spoon"))
	var floating: Array = k.items.filter(func(it: Item) -> bool:
		return it.id < 40000 and it.kind != "cauldron" and it.global_position.y > 0.6 and k.table_at(Vector2(it.global_position.x, it.global_position.z)) == null and not it.kind in ["trug", "lantern", "ladle"])
	var fell := k.items.filter(func(it: Item) -> bool: return it is Food and it.global_position.y < 0.6 and not it.shelved)
	check("and no food lies on the ground", fell.is_empty(), fell.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position]))
	check("nothing hangs where a table was", floating.is_empty(), floating.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position]))
	var fallen: Array = k.items.filter(func(it: Item) -> bool: return it.kind in ["lamb", "tail_fat", "meat", "carrot", "onion", "mushroom"] and not it.shelved and it.global_position.y < 0.6)
	check("no food lies on the ground", fallen.is_empty(), fallen.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position]))
	for it in k.items:
		if it.id < 40000 and it.global_position.y > 0.9 and k.table_at(Vector2(it.global_position.x, it.global_position.z)) and not it is Haul:
			for q: Pantry.Crate in (k.get_node("Pantry") as Pantry).crates:
				var d := it.global_position - q.position
				check("%s %d stands in no crate" % [it.kind, it.id], absf(d.x) > 0.17 or absf(d.z) > 0.15, d)
	check("two crates on the cart", p.crates.size() == 2 and p.crates.all(func(q: Pantry.Crate) -> bool: return absf(q.position.y - 1.0) < 0.001 and k.tables[0].gap(Vector2(q.position.x, q.position.z)) == 0.0), p.crates.map(func(q: Pantry.Crate) -> Vector3: return q.position))
	check("with something in them", p.crates.all(func(q: Pantry.Crate) -> bool: return q.gives(q.position) != null and q.gives(q.position).global_position.distance_to(q.position) < 0.25))


func _goes_on() -> void:
	e.coins = 12
	var was := _look()
	main.to_front()
	await wait(0.3)
	check("in the menu the pots hang over their fires", not Journey.on and _pots() == [Tripod.POT, CampTripod.BIG], _pots())
	await start_again()
	await wait(0.5)
	check("it goes on as a journey", Journey.on and e.coins == 12)
	check("everything as it was", _look() == was, [_look(), was])
	main.to_front()
	await wait(0.2)
	var w := Saved.read()
	w.game = "older"
	w.whole = {nonsense = true}
	Saved.write(w)
	await start_again()
	await wait(0.5)
	check("another version of the game: still a journey", Journey.on and e.coins == 12 and _look() == was)


## a friend whose table was laid differently: the pot keeps its number, and nothing that hangs on it breaks
func _counts_otherwise() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	await wait(1.0)
	var t := k.get_node("Travel") as Travel
	check("pot and bucket have their own numbers", k.thing(Tripod.POT) is Hung and k.thing(Liquids.BUCKET) != null and k.thing(Liquids.BUCKET).kind == "bucket" and _pots() == [Tripod.POT, CampTripod.BIG])
	t.pot.hang("cart")                                       # off its chain it no longer counts as something that hangs
	var w := k.whole()
	w.items = w.items.filter(func(n: Array) -> bool: return n[0] != Tripod.POT)
	k.become(w)
	await wait(0.3)
	check("the pot stays when the host doesn't name it", k.thing(Tripod.POT) == t.pot and is_instance_valid(t.pot))
	k.remove_item(Tripod.POT)
	await wait(0.5)
	check("and without it the journey goes on", t.cart == null and Journey.on and not is_instance_valid(t.pot))
	(k.get_node("Tripod") as Tripod).tidy()


func _endless_again() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(1.0)
	check("the rail for the slips too", e.rail.position == _rail, e.rail.position)
	var now := _look()
	for what: String in now:
		check("the endless game is as before: " + what, now[what] == _was[what], _differ(now[what], _was[what]))


func _differ(a: Variant, b: Variant) -> Variant:
	if a is Dictionary:
		return a.keys().filter(func(x: Variant) -> bool: return a[x] != b.get(x)).map(func(x: Variant) -> Array: return [x, a[x], b.get(x)]) + b.keys().filter(func(x: Variant) -> bool: return not a.has(x))
	return [a, b]


func _pots() -> Array:
	return k.of("cauldron").map(func(i: Item) -> int: return i.id)
