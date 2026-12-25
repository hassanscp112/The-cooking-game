extends "res://tests/pizza_try.gd"
## Plays the oven by itself for pictures and films. More commands:
##   fire FLAME EMBERS HOT, stackwood (looks at the split wood beside the oven), ground X Z (looks at a place on the ground, in the oven's own space)
##   buns GRAMS LONG X Z ... (raw ones lie in there), shutit 0|1, pans KIND X Z (it stands in there), tan (what is known), times N (everything in there N times faster)


func oven() -> Oven:
	return main.kitchen.get_node("Oven")


static func bun(k: Kitchen, grams: float, long: float, at: Vector3, turn := 0.0) -> ShapedDough:
	var d: Dough = k.make("dough", k.new_id(), Transform3D(Basis(), at))
	d.start({flour = 0.6 * grams, water = 0.385 * grams, salt = 0.015 * grams}, 0.9)
	d.risen = 1.0
	var b := k.get_node("Bakery") as Bakery
	var s := b.sticks.shape(d, Vector2(1, 0))
	return s


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	match w[0] if w else "":
		"fire":
			oven().hearth.flame = float(w[1])
			oven().hearth.embers = float(w[2])
			oven().hot = float(w[3])
			if float(w[1]) < 0.35:
				oven().hearth.wood.clear()
				oven().hearth._build()
		"ogo":                                              # ogo X Z [S]: goes there, in the oven's own space, looking at its mouth
			var p := oven().room.to_global(Vector3(float(w[1]), 0, float(w[2])))
			await super("go %f %f" % [p.x, p.z])
		"stackwood":
			var s: WoodStack = k.get_node("Woods").stacks[int(w[1]) if w.size() > 1 else 1]
			await _look(func() -> Vector3: return s.global_position + Vector3.UP * 0.1, 0.35)
		"doorspot":
			await _look(func() -> Vector3: return oven().door.global_position, 0.35)
		"shutit":
			var o := oven()
			o.door.global_transform = o.shut_place() if int(w[1]) else o.door.home
			o.door.shelve(true)
		"pans":
			var it: Item = k.make(w[1], k.new_id(), oven().room.global_transform * Transform3D(Basis(), Vector3(float(w[2]), 0.01, float(w[3]))))
			print("SEE made ", it.id)
		"tan":
			var o := oven()
			print("SEE oven hot %.2f flame %.2f embers %.2f wood %d ash %.2f glow %.2f steam %.2f shut %s door %s" % [o.hot, o.hearth.flame, o.hearth.embers, o.hearth.wood.size(), o.ash, o.glow, o.steam(), o.shut(), o.room.to_local(o.door.global_position).snappedf(0.01)])
			for it in k.items:
				if o.inside(it.global_position) and it.inside == null:
					print("SEE in it: %s %d at %s shelved %s" % [it.kind, it.id, o.room.to_local(it.global_position).snappedf(0.01), it.shelved])
			var hit: Dictionary = k.flat._hit
			print("SEE hit ", hit.get("collider"), " ", o.room.to_local(hit.position).snappedf(0.01) if hit.has("position") else "", " far ", hit.position.distance_to(k.my_cook().head) if hit.has("position") else "")
			var it2 := k.flat.hand().held
			if it2:
				print("SEE held ", it2.kind, " at ", o.room.to_local(it2.global_position).snappedf(0.01), " its z ", (o.room.global_basis.inverse() * it2.global_basis.z).snappedf(0.01), " fist on ", k.flat.hand().fist_on().snappedf(0.01), " = ", o.room.to_local(it2.global_transform * k.flat.hand().fist_on()).snappedf(0.01), " cook ", o.room.to_local(k.my_cook().head).snappedf(0.01))
			print("SEE stacks ", k.get_node("Woods").stacks.map(func(q: WoodStack) -> Array: return [q.parts.size(), o.room.to_local(q.global_position).snappedf(0.01)]))
			print("SEE hands ", k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"), " job ", k.flat.job, " over ", k.flat.over.kind if k.flat.over else "-")
		"times":
			for h: Hearth in [oven().hearth]:
				h.set_meta("times", float(w[1]))
		_:
			await super(c)
