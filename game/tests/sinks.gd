extends Node
## Nothing may sink into what it lies on. Every thing of the kitchen, one beside the other on a floor of its own far above the camp, and after
## three seconds its body has to lie on the wood, not in it, and so has what you see of a raw food. Ends with an error when one of them doesn't. A new food is asked here by itself.
##   godot --headless --fixed-fps 60 res://tests/sinks.tscn                    all of it, about a minute
##   godot --headless --fixed-fps 60 res://tests/sinks.tscn -- pan boards      only these: lay thrown pan pot burnt boards calm taken
##   godot --headless --fixed-fps 60 res://tests/sinks.tscn -- thrown egg bun_top       only these kinds
## SEED=2: other throws. Version 0.29 fails: a third of the cooked foods was up to 3 cm deep in the table

const DEEP := 0.006              # a thing may press itself in by so much
const LOOK := 0.015              # and what you see of it may reach so much deeper than its body does. The stalk of a round one isn't asked: it rolls
const HIGH := 40.0
const STEP := 1.4
const ALONG := 20                # so many in a row
const CASES := ["lay", "thrown", "pan", "pot", "burnt", "boards", "calm", "taken"]

var main := Main.new()
var k: Kitchen
var rng := RandomNumberGenerator.new()
var only: Array = []
var bad := 0


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	rng.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 1
	var said := Array(OS.get_cmdline_user_args())
	only = said.filter(func(s: String) -> bool: return not s in CASES)
	get_tree().root.add_child.call_deferred(main)
	await wait(0.3)
	k = main.kitchen
	main.start()
	k.get_node("Guests").coming = false
	await wait(0.6)
	_floor()
	for what: String in CASES:
		if said.size() == only.size() or what in said:
			if what == "calm":
				await _calm()
			elif what == "taken":
				await _taken()
			else:
				await _case(what)
	print("sinks: ", "all of it lies on the wood" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)


func _floor() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ALONG * STEP + 4.0, 0.12, ALONG * STEP + 4.0)
	box.margin = 0.004
	c.shape = box
	c.position.y = HIGH - 0.06
	b.add_child(c)
	k.add_child(b)


func _turned() -> Basis:
	return Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)


func _put(kind: String, at: Vector3, turn := Basis()) -> Item:
	var it := k.make(kind, k.new_id(), Transform3D(turn, at + Vector3.UP * HIGH))
	if it:
		it.home = it.global_transform
	return it


static func cook(f: Food, how: String) -> void:
	match how:
		"pan":
			f.wear(1.0, 0.7, 0.0, false)
		"burnt":
			f.wear(1.8, 1.0, 0.3, false)
		"pot":                                                # as if it had just been taken out
			f.afloat = true
			f.wear(1.3, 0.5, 0.2, true)
			f.afloat = false
			f.settle()


func _case(what: String) -> void:
	var all: Array = []          # [thing, the board under it or null]
	var n := 0
	for kind: String in Cards.all:
		var c: Dictionary = Cards.all[kind]
		if only and not kind in only or not c.has("mass") or c.mass > 4.0 or c.get("solid", []).is_empty():
			continue
		if what != "lay" and not Foods.ALL.has(kind) or what == "boards" and c.mass > 0.5:
			continue
		var at := Vector3((n % ALONG - ALONG / 2) * STEP, 0.0, (n / ALONG - ALONG / 2) * STEP)
		n += 1
		var board: Item = _put("board", at + Vector3.UP * 0.001) if what == "boards" else null
		var it := _put(kind, at + Vector3.UP * (0.12 if what == "lay" else 0.5), Basis() if what == "lay" else _turned())
		if it == null:
			continue
		if it is Food:
			cook(it, "pot" if what == "boards" else what)
		if what != "lay":
			it.fly(Vector3(rng.randf_range(-0.6, 0.6), -6.0, rng.randf_range(-0.6, 0.6)), Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), 0))
		all.append([it, board])
	await wait(3.0)
	var sunk: Array = []
	var seen: Array = []
	for one: Array in all:
		if not is_instance_valid(one[0]):
			continue
		var d := deep(one[0])
		if one[1]:
			d = maxf(d, deep(one[1]))
		if d > DEEP:
			sunk.append([d, one[0].kind])
		elif what in ["lay", "thrown"] and one[0] is Food and one[0].global_position.y > HIGH - 0.1 and not one[0].card.solid.any(func(s: Dictionary) -> bool: return s.has("egg")):
			d = HIGH - lowest_seen(one[0])
			if d > LOOK:
				seen.append([d, one[0].kind])
	sunk.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_say(sunk.is_empty(), "%s: %d of %d in the wood%s" % [what, sunk.size(), all.size(),
		"" if sunk.is_empty() else ", " + ", ".join(sunk.slice(0, 12).map(func(s: Array) -> String: return "%s %.0f mm" % [s[1], s[0] * 1000.0]))])
	if what in ["lay", "thrown"]:
		seen.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		_say(seen.is_empty(), "%s: %d look as if they were in the wood%s" % [what, seen.size(),
			"" if seen.is_empty() else ", " + ", ".join(seen.slice(0, 40).map(func(s: Array) -> String: return "%s %.0f mm" % [s[1], s[0] * 1000.0]))])
	for one: Array in all:
		for it: Variant in one:
			if is_instance_valid(it):
				k.remove_item(it.id)
	await wait(0.1)


## how far it reaches into something solid or into another thing
func deep(it: Item) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.exclude = [it.get_rid()]
	q.collision_mask = 1 | Item.LAYER
	var most := 0.0
	for c in it.get_children():
		if c is CollisionShape3D and c.shape:
			q.shape = c.shape
			q.transform = it.global_transform * c.transform
			var p := it.get_world_3d().direct_space_state.collide_shape(q, 16)
			for n in range(0, p.size(), 2):
				most = maxf(most, p[n].distance_to(p[n + 1]))
			most = maxf(most, HIGH + ShapeMath.reach(c.shape, q.transform, Vector3.DOWN) if it.global_position.y > HIGH - 0.1 else 0.0)
	return most


## the height of the lowest point you see of a raw food
func lowest_seen(f: Food) -> float:
	var y := INF
	for p in f._pts:
		y = minf(y, (f.global_transform * p).y)
	return y


## heaps come to rest: a body that trembles costs time in every picture, and with friends a message too
func _calm() -> void:
	var heap: Array[Item] = []
	for n in 6:
		heap.append(_put("bowl", Vector3(0, 0.03 + n * 0.05, 0)))
	heap.append(_put("bowl", Vector3(2, 0.002, 0)))
	for n in 20:
		heap.append(_put("walnut", Vector3(2 + rng.randf_range(-0.03, 0.03), 0.06 + n * 0.035, rng.randf_range(-0.03, 0.03))))
	for x: float in [4.0, 6.0]:
		heap.append(_put("board", Vector3(x, 0.002, 0)))
		var some := ["carrot", "tomato", "garlic", "mushroom", "potato", "onion", "sausage", "dill"].filter(func(s: String) -> bool: return Foods.ALL.has(s))
		for n in 16:
			var f: Food = _put(some[n % some.size()], Vector3(x + rng.randf_range(-0.1, 0.1), 0.1 + n * 0.05, rng.randf_range(-0.15, 0.15)), _turned())
			cook(f, "pan" if x > 5.0 else "")
			heap.append(f)
	heap.append(_put("pot", Vector3(8, 0.002, 0)))
	heap.append(_put("lid", Vector3(8, 0.165, 0)))
	await wait(8.0)
	var awake := heap.filter(func(i: Item) -> bool: return is_instance_valid(i) and not i.sleeping)
	_say(awake.size() <= 1, "calm: %d of %d still move in their heaps after 8 seconds %s" % [awake.size(), heap.size(), awake.map(func(i: Item) -> String: return i.kind)])
	for it in heap:
		if is_instance_valid(it):
			k.remove_item(it.id)


## what lay on a thing that is taken away comes down: a body that sleeps hung in the air
func _taken() -> void:
	var hangs: Array = []
	for by_hand: bool in [true, false]:
		var two: Array = []
		for one: Array in [["potato", "pot"], ["pestle", "pot"], ["onion", "bowl"], ["mortar", "board"], ["board", "carrot"]]:
			if by_hand and one[0] == "board":                    # it comes along on the board
				continue
			var at := Vector3(two.size() * 2.0, 0, 0)
			two.append([_put(one[0], at + Vector3.UP * 0.01), one[1], at])
		await wait(1.0)
		for t: Array in two:
			t.append(_put(t[1], t[2] + Vector3(0.06, 0.30 if t[0].kind == "mortar" else 0.10, 0)))
		await wait(4.0)
		for t: Array in two:
			var under: Item = t[0]
			if by_hand:
				var h := k.flat.hand()
				k.grab(h, under, under.easy_grip(h.side, Vector3.ZERO, Vector3.BACK))
			k.remove_item(under.id)
		await wait(2.0)
		for t: Array in two:
			var low := INF
			for c in t[3].get_children():
				if c is CollisionShape3D:
					low = minf(low, -ShapeMath.reach(c.shape, t[3].global_transform * c.transform, Vector3.DOWN))
			if low > HIGH + 0.005 or t[3].is_vessel() and t[3].global_basis.y.y < 0.99:
				hangs.append("%s %.0f mm, %.0f degrees askew" % [t[1], (low - HIGH) * 1000.0, rad_to_deg(t[3].global_basis.y.angle_to(Vector3.UP))])
			k.remove_item(t[3].id)
		await wait(0.1)
	_say(hangs.is_empty(), "taken: %d hang in the air or stand askew after what they lay on was taken away %s" % [hangs.size(), hangs])


func _say(good: bool, what: String) -> void:
	print("ok      " if good else "FAILED  ", what)
	if not good:
		bad += 1
