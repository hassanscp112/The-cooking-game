extends "res://tests/pan_play.gd"
## pan_play.gd with a word more for eating and sitting (yum/), for yum_two.sh:
##   lay KIND N            so many of it lie behind the cart, where no traveler and nobody's hands are: only the host says this
##   mine KIND N           the Nth of them into the right hand       drop       away with what is in it
##   bench LOG METRES      sits down there with a click              stand      a step, and up again
##   see MINE|NAME [DOWN]  looks at a friend's hood (`mate`), into their plate (`plate`), or into the fire (`fire`)
##   press S               holds the button so long                  yum NAME   one line about all of it, to compare tables

const ROW := Vector3(0.0, 0.0, -4.4)

var laid := {}


func _nth(kind: String, n: int) -> Item:
	return main.kitchen.items.filter(func(i: Item) -> bool: return i.kind == kind and i.id >= 7000 and i.id < 9000)[n]


func _mate() -> Cook:
	var c := main.kitchen.my_cook()
	var all := main.kitchen.cooks.values().filter(func(o: Cook) -> bool: return o != c)
	all.sort_custom(func(a: Cook, b: Cook) -> bool: return a.head.distance_to(c.head) < b.head.distance_to(c.head))
	return all[0]


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	var y: Yum = k.get_node_or_null("Yum")
	match w[0]:
		"lay":
			for i in int(w[2]):
				var p := ROW + Vector3(0.35 * k.items.filter(func(o: Item) -> bool: return o.id >= 7000 and o.id < 9000).size(), 0, 0)
				p.y = Clearing.high(Vector2(p.x, p.z)) + 0.02
				var it := k.make(w[1], k.new_id(), Transform3D(Basis(), p))
				if w[1] == "bowl":
					k.get_node("Liquids").brews[it.id] = Brew.new({"water": 240.0, "~salt": 2.0}, 58.0)
				if w[1] == "flat_plate":
					for j in 6:
						k.make("falafel", k.new_id(), Transform3D(Basis(), p + Vector3(0.045 * cos(j * TAU / 6), 0.03, 0.045 * sin(j * TAU / 6))))
		"mine":
			var it := _nth(w[1], int(w[2]))
			var h := k.my_cook().hands[0]
			var g := it.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.3, 1))
			h.aim = it.global_transform * g
			k.grab(h, it, g)
			await get_tree().create_timer(1.0).timeout
		"drop":
			k.release(k.my_cook().hands[0])
			await get_tree().create_timer(0.3).timeout
		"bench":
			var at := y._on(int(w[1]), float(w[2]))
			var s := y._side(int(w[1]), 1.0 if y._side(int(w[1]), 1.0).dot(Vector2(Clearing.FIRE.x - at.x, Clearing.FIRE.z - at.z)) > 0.0 else -1.0)
			k.my_cook().place = Vector2(at.x, at.z) + s * 0.9
			await _look(func() -> Vector3: return at + Vector3.DOWN * 0.02, 0.4)
			await _do("press 0.05")
			await get_tree().create_timer(0.8).timeout
		"stand":
			k.flat.walk = Vector2(0, -1)
			await get_tree().create_timer(0.3).timeout
			k.flat.walk = Vector2.ZERO
		"see":
			var down := float(w[2]) if w.size() > 2 else 0.0
			match w[1]:
				"mate": await _look(func() -> Vector3: return _mate().head + Vector3.DOWN * down, 0.4)
				"plate": await _look(func() -> Vector3: return _mate().hands[0].held.global_position + Vector3.UP * 0.01, 0.5)
				"fire": await _look(func() -> Vector3: return Clearing.FIRE + Vector3.UP * 0.2, 0.4)
		"press":
			print("JOB ", k.flat.job)
			k.flat.grip = true
			await get_tree().create_timer(float(w[1])).timeout
			k.flat.grip = false
			await get_tree().create_timer(0.7).timeout
		"yum":
			var out_ := []
			for it: Item in k.items:
				if it.id >= 7000 and it.id < 9000 and it.kind != "falafel":
					var l: Dictionary = k.get_node("Liquids").brews
					out_.append([it.kind, it.id, snappedf(Ware.eaten(it), 0.01), k.riders(it).size() if it.cargo.is_empty() else it.cargo.size(), snappedf(l[it.id].amount(), 1.0) if l.has(it.id) else 0.0])
			out_.sort()
			var who := {}
			for c: Cook in k.cooks.values():
				who[c.peer] = [y.seats.get(c.peer, []), snappedf(c.head.x, 0.01), snappedf(c.head.y, 0.01), snappedf(c.head.z, 0.01)]
			print("YUM ", JSON.stringify({at = w[1], things = out_, cooks = who, falafel = k.items.filter(func(i: Item) -> bool: return i.kind == "falafel" and i.id >= 7000).size(), heard = y.heard}))
		_:
			await super(line)
