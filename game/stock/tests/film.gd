extends "res://trader/tests/film.gd"
## What stands at the stations runs out, too: a cook buys eggs, butter, a box for the mortar and charcoal, and brings each to its place at home:
##   godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://stock/tests/film.tscn -- round_ sweeps coals eggs
## One shot for each word, see film_trip.gd


## the stations stand in the camp
func _stations() -> void:
	day.set_to(11.0, 3)
	day.running = false
	for id: String in ["pan", "mortar", "manqal"]:
		if not k.has_node({pan = "Frying", mortar = "Mortars", manqal = "Manqal"}[id]):
			var had := e.gifts.kits.there()
			e.gifts.give(Worth.gift(id), PackedInt32Array())
			await frames(3)
			e.gifts.kits.finds_room(had)                     # as when somebody unwraps it, see Gifts._do_open
			await frames(20)
	await frames(20)


func round_() -> void:
	await _stations()
	day.set_to(13.0, 3)
	await frames(10)
	await trip("grocery", ["charcoal", "egg", "dihn", "mortar_box"])


## only this in the basket on my arm
func _carries(what: Dictionary) -> void:
	var g: Gather = k.get_node("Gather")
	if g.trug_of(k.me()) == null:
		g.act("wear", [Gather.TRUGS[2]])
		await frames(6)
	var t := g.trug_of(k.me())
	t.things.clear()
	for kind: String in what:
		for i in what[kind]:
			t.add(kind)
	t._dirty = true


func _unloads(what: String, from: Vector2, to: Vector2, at: Vector3) -> void:
	await put(from.x, from.y, Vector2(at.x, at.z), -0.4)
	await frames(40)
	rolls(what, true)
	await steps(to, at, 1.2)
	await frames(10)
	f.back = true
	var n := 0
	while n < 300 and (n < 30 or f.working()):
		n += 1
		await get_tree().process_frame
	await eyes(at, 0.5, 1.2)
	rolls(what, false)


func sweeps() -> void:
	await _stations()
	var st := Stock.at(k)
	var n := 0
	for it in st.vessels("mortar_box"):
		if it.card.has("stocked"):
			st.level[it.id] = Stock.full(it) * [0.05, 0.3, 0.12, 0.0][n % 4]
			n += 1
	await _carries({bag_mortar_box = 1})
	var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Mortars.SPOT)[0]
	var mid := t.out(Vector2(0.0, 0.18))
	await _unloads("sweeps", t.out(Vector2(0.5, -1.9)), t.out(Vector2(0.0, -0.80)), Vector3(mid.x, t.top, mid.y))


func coals() -> void:
	await _stations()
	var mq := k.get_node("Manqal") as Manqal
	var it := k.of("charcoal")[0] as Item
	Stock.at(k).level[it.id] = 2.0
	for x in range(-7, 8):
		mq.coals.tip(x * 0.1, 0.0, 3.0, 0.8)
	await _carries({bag_charcoal = 1})
	var q := func(away: float, side := 0.0) -> Vector2:
		var p := mq.to_global(Vector3(mq.to_local(it.global_position).x + side, 0, -away))
		return Vector2(p.x, p.z)
	await _unloads("coals", q.call(2.0, -0.6), q.call(1.0), it.global_position)


func eggs() -> void:
	await _stations()
	var p := k.get_node("Pantry") as Pantry
	p.gets("egg", -int(Stock.at(k).has("egg") * 0.9))
	await _carries({egg = 12})
	var at := (Stock.at(k).place("egg") as Node3D).global_position
	var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Kits.ON.pan)[0]
	var mine := t.mine(Vector2(at.x, at.z))
	await _unloads("eggs", t.out(Vector2(mine.x - 0.9, -2.0)), t.out(Vector2(mine.x - 0.20, -0.80)), at)
