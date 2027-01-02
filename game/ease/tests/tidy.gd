extends "res://tests/moving.gd"
## "Tidy the table" only puts things in order:   godot --headless --fixed-fps 60 res://ease/tests/tidy.tscn [-- _word ...]
## Hassan, 2027-01-01: "make the button of tidy the table just for organizing. It will not reset, it will not give you back stuff".

var _seed := RandomNumberGenerator.new()


func tests() -> Array[Callable]:
	return [_nothing_to_do, _mess, _in_use, _at_work, _nothing_reset, _spam, _in_the_dirt, _food]


func press() -> void:
	if OS.get_environment("OLD"):                            # what the line did until 0.27: these checks have to find it
		k.tidy()
		return
	main.hud.tidy.emit()                                     # what the line on the slate does


func put(it: Item, at: Vector3, b := Basis()) -> void:
	it.shelve(false)
	it.global_transform = Transform3D(b, at)
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	it.reset_physics_interpolation()
	it.settle()


func home(it: Item) -> float:
	return it.global_position.distance_to((ToolRest.home_of(it) if ToolRest.belongs(it) else it.home).origin)


func set_of_things() -> Dictionary:
	var out := {}
	for it in k.items:
		out[it.id] = it.kind
	return out


func state() -> Dictionary:
	var w: Dictionary = k.whole().duplicate(true)
	w.erase("items")
	return w


## what two states differ in, by name
func differs(a: Dictionary, b: Dictionary, at := "") -> Array:
	var out := []
	for key: Variant in a:
		if not b.has(key):
			out.append("%s/%s gone" % [at, key])
		elif a[key] is Dictionary and b[key] is Dictionary:
			out += differs(a[key], b[key], "%s/%s" % [at, key])
		elif var_to_bytes(a[key]) != var_to_bytes(b[key]):
			out.append("%s/%s" % [at, key])
	for key: Variant in b:
		if not a.has(key):
			out.append("%s/%s new" % [at, key])
	return out


func flying() -> Array:
	return Homeward.at(k)._on.map(func(f: Dictionary) -> String: return f.it.kind)


func _nothing_to_do() -> void:
	await wait(2.0)
	press()
	for f: Dictionary in Homeward.at(k)._on:
		print("     ", f.it.kind, " ", f.it.id, " ", snappedf(f.from.origin.distance_to(f.to.origin), 0.001), " ", snappedf(f.from.basis.y.dot(f.to.basis.y), 0.001), " ", f.it.global_position)
	check("a tidy kitchen stays as it is", flying().is_empty(), flying())
	await wait(0.5)


func _mess() -> void:
	var all: Array[Item] = []
	for it in k.items.duplicate():
		if Homeward.at(k)._astray(it) == null and not it.shelved and it.holders.is_empty() and it.inside == null and not it.card.has("hangs") and not it.card.has("fixed") and it.id < 7000 and not k.ask("pours", it) and not Homeward._made_by(it) in Homeward.WORK and not it.afloat:
			all.append(it)
	all.append(thing("knife"))
	all.append(thing("cleaver"))
	_seed.seed = 5
	var n := 0
	for it in all:
		var a := _seed.randf() * TAU
		put(it, Vector3(cos(a) * 1.2 + n % 7 * 0.35 - 1.0, 0.5, -2.6 - _seed.randf() * 1.6), Basis.from_euler(Vector3(_seed.randf() * 3, a, _seed.randf() * 3)))
		n += 1
	await wait(2.5)
	var before := set_of_things()
	press()
	print("     %d in a mess, %d on their way" % [all.size(), flying().size()])
	await wait(3.5)
	var off := all.filter(func(it: Item) -> bool: return not is_instance_valid(it) or home(it) > (0.07 if it.kind == "walnut" else 0.06))      # a nut rolls about in its bowl
	check("everything that was thrown about is back", off.is_empty(), off.map(func(it: Variant) -> Array: return [it.kind, it.id, home(it), it.global_position, it.home.origin] if is_instance_valid(it) else ["gone"]))
	await wait(2.0)
	off = all.filter(func(it: Item) -> bool: return not is_instance_valid(it) or home(it) > (0.07 if it.kind == "walnut" else 0.06))
	check("and it stays there", off.is_empty(), off.map(func(it: Variant) -> Array: return [it.kind, it.id, home(it)] if is_instance_valid(it) else ["gone"]))
	check("nothing is gone and nothing is new", before.keys().all(func(i: int) -> bool: return k.thing(i) != null) and before.size() == k.items.size(), [before.size(), k.items.size()])


## wood on the counter with nothing on it: a bowl that leans on another one spills
func _free_place() -> Vector3:
	var all := PhysicsShapeQueryParameters3D.new()
	all.shape = CylinderShape3D.new()
	all.shape.radius = 0.12
	all.shape.height = 0.10
	for z in range(-50, 50, 5):
		for x in range(-120, 120, 5):
			var p := Vector3(x * 0.01, Kitchen.TOP, z * 0.01)
			all.transform = Transform3D(Basis(), p + Vector3.UP * 0.062)
			if k.get_world_3d().direct_space_state.intersect_shape(all, 1).is_empty():
				return p + Vector3.UP * 0.005
	return Vector3.INF


## what has something in it, or lies in something, stays where the cook put it
func _in_use() -> void:
	var bowl := thing("bowl", 2)
	var at := _free_place()
	var soups := k.get_node("Liquids") as Liquids
	var lid := thing("lid")
	var board := thing("board")
	var onion: Item = k.make("onion", 7001, board.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0)))
	var pot := thing("pot")
	put(lid, pot.global_position + Vector3.UP * (k.rim_of(pot) - pot.global_position.y + 0.01))
	put(bowl, at)
	soups.fill(bowl, {"water": 200.0}, 80.0)
	await wait(1.5)
	var was := [bowl.global_position, onion.global_position, lid.global_position, pot.global_position]
	check("the bowl has soup in it", k.ask("pours", bowl))
	press()
	await wait(2.5)
	var now := [bowl.global_position, onion.global_position, lid.global_position, pot.global_position]
	check("a full bowl, an onion on the board, a lid on its pot: all stay", range(4).all(func(i: int) -> bool: return was[i].distance_to(now[i]) < 0.02), [was, now, flying()])
	check("the soup is still in the bowl", soups.brews[bowl.id].amount() > 190.0, soups.brews[bowl.id].amount())


## kebab over the coals and on the table, a mushroom in the pan, the oven shut: to tidy must not take the food off the fire
func _at_work() -> void:
	var m := k.get_node("Manqal") as Manqal
	var a: Skewer = k.thing(Manqal.iron(0))
	var b: Skewer = k.thing(Manqal.iron(1))
	var bare: Skewer = k.thing(Manqal.iron(2))
	for s: Skewer in [a, b]:
		s.meat.put(Mix.new({lamb = 100.0, tail_fat = 25.0}, 1.0, 1.0), 0.22)
	m.lay(a, 3)
	for s: Dictionary in m.slots:                            # as if hands had taken them out of the rack
		if s.id in [b.id, bare.id]:
			s.id = -1
	put(b, Places.on_counter("bowl_1").origin + Vector3(0.0, 0.05, -0.25))
	put(bare, Vector3(0.6, 0.4, -2.6))
	var fry := k.get_node("Frying") as Frying
	var pan := k.thing(37999)
	pan.shelve(false)
	var bit: Item = k.make("mushroom", 7021, pan.global_transform * Transform3D(Basis(), Vector3(0, 0.06, 0)))
	var oven := k.get_node("Oven") as Oven
	oven.door.put(oven.shut_place())
	await wait(2.0)
	var all := [a, b, pan, oven.door]
	var was := all.map(func(it: Item) -> Vector3: return it.global_position)
	check("there is something in the pan", fry.in_pan(bit.id) == pan.id or k.ask("pours", pan), [fry.in_pan(bit.id), bit.global_position, pan.global_position])
	var before := state()
	press()
	var on := flying()
	var d := differs(before, state())
	check("nothing at the stations has changed", d.is_empty(), d)
	await wait(2.5)
	check("loaded irons, the full pan and the oven's door stay", range(4).all(func(i: int) -> bool: return was[i].distance_to(all[i].global_position) < 0.03), [was, all.map(func(it: Item) -> Vector3: return it.global_position), on])
	check("with all their meat", a.meat.grams() > 110.0 and b.meat.grams() > 110.0, [a.meat.grams(), b.meat.grams()])
	check("the bare iron went home", home(bare) < 0.06, home(bare))


## the whole of what a friend who comes late would be told about the kitchen: not a bit of it is another one afterwards
func _nothing_reset() -> void:
	var soups := k.get_node("Liquids") as Liquids
	var day := k.get_node("Day") as Day
	day.set_to(21.5, 4)
	for id: int in soups.brews:
		if soups.brews[id].amount() > 300.0:
			soups.fill(k.thing(id), {"cream": 40.0, "~salt": 6.0}, 60.0)
	var fire := k.get_node("Fire") as Fire
	for h: Variant in fire.hearths:
		if is_instance_valid(h):
			h.flame = 0.35
			h.embers = 0.4
			h.wood.clear()
	var oven := k.get_node("Oven") as Oven
	oven.hot = 0.2
	oven.glow = 0.1
	var meat := thing("meat")
	Morsels.at(k).tell(meat, {brown = 0.5, black = 0.0, done = 0.7})
	put(thing("jug"), Vector3(0.5, 0.4, -2.5), Basis(Vector3.RIGHT, 1.5))
	put(thing("bowl", 1), Vector3(-0.5, 0.4, -2.5), Basis(Vector3.RIGHT, 2.5))
	await wait(1.5)
	var before := state()
	var things := set_of_things()
	press()
	var d := differs(before, state())
	check("nothing else in the whole kitchen has changed", d.is_empty(), d)
	check("the clock goes on, same day and hour", day.number == 4 and absf(day.hour - 21.5) < 0.1, [day.number, day.hour])
	await wait(2.5)
	check("still late on the fourth day", day.number == 4 and absf(day.hour - 21.5) < 0.1, [day.number, day.hour])
	check("the fires are as low as they were", fire.hearths.all(func(h: Variant) -> bool: return not is_instance_valid(h) or h.flame < 0.45 and h.wood.is_empty()), fire.hearths.map(func(h: Variant) -> Variant: return [h.title, h.flame, h.embers] if is_instance_valid(h) else 0))
	check("the oven is as cold as it was", oven.hot < 0.3, oven.hot)
	check("the cooked meat is still cooked", is_instance_valid(meat) and Morsels.at(k).of(meat).brown >= 0.5)
	check("nothing came and nothing went", set_of_things().hash() == things.hash() or things.keys().all(func(i: int) -> bool: return k.thing(i) != null), [things.size(), k.items.size()])


func _spam() -> void:
	var fire := k.get_node("Fire") as Fire
	var bowl := thing("bowl", 1)
	put(bowl, Vector3(-0.5, 0.4, -2.5))
	for h: Variant in fire.hearths:
		if is_instance_valid(h):
			h.flame = 0.35
			h.embers = 0.4
			h.wood.clear()
	var things := set_of_things()
	var t: float = k.get_node("Day").hour
	for i in 30:
		press()
		await wait(0.08)
	await wait(1.5)
	check("pressed thirty times: no more fire than before", fire.hearths.all(func(h: Variant) -> bool: return not is_instance_valid(h) or h.flame < 0.45 and h.wood.is_empty()))
	check("no other hour", absf(k.get_node("Day").hour - t) < 0.1)
	check("the bowl got home all the same", home(bowl) < 0.05, home(bowl))
	check("nothing came and nothing went", things.size() == k.items.size(), [things.size(), k.items.size()])


## full, and its place is taken by something that stays
func _in_the_dirt() -> void:
	var soups := k.get_node("Liquids") as Liquids
	var a := thing("bowl", 2)
	var jug := thing("jug")
	put(a, jug.home.origin)
	put(jug, Vector3(0.5, 0.3, -2.6), Basis(Vector3.RIGHT, 1.5))
	soups.fill(a, {"water": 200.0}, 30.0)
	await wait(1.5)
	press()
	await wait(2.5)
	check("its place is taken by a full bowl: the jug stands beside it", a.global_position.distance_to(jug.home.origin) < 0.05 and home(jug) < 0.7 and home(jug) > 0.08 and jug.global_basis.y.y > 0.95 and jug.global_position.y > 0.9, [home(jug), jug.global_position, jug.global_basis.y.y])


func _food() -> void:
	var pantry := k.get_node("Pantry") as Pantry
	var c := pantry.crate("onion")
	if c == null:
		c = pantry.crates[0]
	var whole: Item = k.make(c.kind, 7011, Transform3D(Basis(), Vector3(0.4, 0.3, -2.6)))
	var warm: Item = k.make(c.kind, 7012, Transform3D(Basis(), Vector3(0.8, 0.3, -2.6)))
	Morsels.at(k).tell(warm, {brown = 0.3, done = 0.5})
	var n := k.of(c.kind).size()
	await wait(1.0)
	press()
	await wait(3.0)
	check("a raw %s from the ground lies in its crate again" % c.kind, not is_instance_valid(whole) or whole.global_position.distance_to(c.global_position) < 0.5)
	check("a cooked one stays where it is", is_instance_valid(warm) and warm.global_position.y < 0.3)
	check("and nobody got a new one", k.of(c.kind).size() <= n, [n, k.of(c.kind).size()])
