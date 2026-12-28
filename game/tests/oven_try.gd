extends "res://tests/pizza_try.gd"
## Plays the oven by itself for pictures and films. More commands:
##   fire FLAME EMBERS HOT, stackwood (looks at the split wood beside the oven), ground X Z (looks at a place on the ground, in the oven's own space)
##   buns GRAMS LONG X Z ... (raw ones lie in there), shutit 0|1, pans KIND X Z (it stands in there), tan (what is known), times N (everything in there N times faster)


func oven() -> Oven:
	return main.kitchen.get_node("Oven")


## a raw loaf or bun of good dough, ready to go in
static func bun(k: Kitchen, grams: float, long: float, at: Vector3, degrees := 0.0) -> ShapedDough:
	var s: ShapedDough = (k.get_node("Bakery") as Bakery).sticks.rope(at, grams, long, degrees)
	s.long = maxf(long, s.ball())
	s.sat = 1.0
	s.puff = 0.9
	s.fit()
	s.look()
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
		"olook":                                            # olook X Y Z: looks there, in the oven's own space
			var at := Vector3(float(w[1]), float(w[2]), float(w[3]))
			await _look(func() -> Vector3: return oven().room.to_global(at), 0.35)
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
		"puts_down":                                        # what is in the hands is where it belongs again, without a way to it
			var it: Item = k.my_cook().hands[k.flat.lead].held
			k.release(k.my_cook().hands[k.flat.lead])
			if k.my_cook().hands[1 - k.flat.lead].held == it:
				k.release(k.my_cook().hands[1 - k.flat.lead])
			if it and it.has_method("lean"):
				it.call("lean")
			elif it:
				it.global_transform = it.home
		"hold":                                             # hold KIND: a new one is in the hands
			var me := k.my_cook()
			var at := Vector3(me.place.x, 0.9, me.place.y) - me.facing().z * 0.5
			var it := k.make(w[1], k.new_id(), Transform3D(me.facing(), at))
			it.freeze = true
			k.flat._spot = Vector3.INF
			k.flat._start_take(it)
			await get_tree().create_timer(0.6).timeout
			print("SEE holds ", k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"))
		"same":                                             # same WHEN: all there is to compare with my friends
			var o := oven()
			var soups := k.get_node("Liquids") as Liquids
			var out_ := {hot = o.hot, flame = o.hearth.flame, embers = o.hearth.embers, wood = o.hearth.wood.size(), ash = o.ash, glow = o.glow, steam = o.steam(), shut = o.shut(), door = [], things = {}, breads = {}, water = {}}
			var dp := o.room.to_local(o.door.global_position)
			out_.door = [dp.x, dp.y, dp.z]
			for it in k.items:
				if it.inside == null and o.inside(it.global_position) and it != o.door:
					var p := o.room.to_local(it.global_position)
					out_.things[str(it.id)] = [p.x, p.y, p.z]
					if it is Loaf or it is ShapedDough:
						out_.breads[str(it.id)] = [it.baking.heart, it.baking.sum_up().x]
					if soups.brews.has(it.id):
						out_.water[str(it.id)] = [soups.brews[it.id].amount(), soups.brews[it.id].heat]
			print("SAME %s %s" % [w[1], JSON.stringify(out_)])
		"gets":                                             # gets KIND: this one comes into the hands, wherever it stands
			k.flat._spot = Vector3.INF
			k.flat._start_take(thing(w[1]))
			await get_tree().create_timer(0.8).timeout
			print("SEE holds ", k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"))
		"raw":                                              # raw X Z GRAMS LONG DEGREES [PATTERN N]: a loaf ready for the oven lies on the flour table
			var b := bun(k, float(w[3]), float(w[4]), Vector3(float(w[1]), 0.89, float(w[2])), float(w[5]))
			if w.size() > 7:
				b.scored(ShapedDough.score(w[6], int(w[7])))
				b.opened = 1.0
				b.look()
			print("SEE raw ", b.id)
		"rawin":                                            # rawin X Z GRAMS LONG DEGREES PATTERN N: one that lies in the oven already
			var o := oven()
			var b := bun(k, float(w[3]), float(w[4]), o.room.to_global(Vector3(float(w[1]), 0, float(w[2]))), float(w[5]))
			b.scored(ShapedDough.score(w[6], int(w[7])))
			b.opened = 1.0
			b.look()
			b.shelve(true)
			b.global_position = o.spot(b.global_position, 0.09)
		"loaves":                                           # what every bread is like just now
			for it in k.items:
				if it is Loaf or it is ShapedDough:
					var f: LoafForm = it.build if it is Loaf else it.form
					print("SEE bread %s %d long %.3f half %s low %.2f cap %.3f flat %.2f skin %.2f heart %.2f rise %.2f brown %s scale %s" % [it.kind, it.id, f.long, f.half.snappedf(0.001), f.low, f.cap, f.flat,
							it.baking.skin, it.baking.heart, it.baking.rise, Array(it.baking.brown).map(func(x: float) -> float: return snappedf(x, 0.01)), it.global_basis.get_scale().snappedf(0.001)])
		"known":                                            # no more pictures about how to move
			for n in ["take", "pour", "put", "hot", "turn", "rake", "feed", "open", "slice", "pull"]:
				k.flat.done[n] = true
		"seared":                                           # how far what lies in the frying pan is
			var iron: Skillet = (k.get_node("Frying") as Frying).irons.get(InPan.pan(k).id)
			print("SEE iron %.2f above %.2f" % [iron.heat, iron.above])
			var m := Morsels.at(k)
			for it in k.of_food() if k.has_method("of_food") else k.items:
				if it is Food and it.inside == InPan.pan(k):
					print("SEE bit %s done %.2f brown %.2f black %.2f" % [it.kind, m.of(it).done, m.of(it).brown, m.of(it).black])
		"panned":                                           # panned KIND KIND ...: pieces of these lie in the frying pan, with a little oil
			(k.get_node("Liquids") as Liquids).fill(InPan.pan(k), {oil = 12.0}, 20.0)
			var bits: Array[Food] = []
			for kind in w.slice(1):
				var f := k.make(kind, k.new_id(), Transform3D(Basis(), InPan.pan(k).global_position + Vector3(0, 0.5, 0))) as Food
				f.freeze = true
				await get_tree().process_frame
				var all := InPan.cut(k, f, 0.018, 1)
				all.sort_custom(func(a: Food, b: Food) -> bool: return a.mass > b.mass)
				for b in all.slice(5):
					k.vanish(b)
				bits.append_array(all.slice(0, 5))
			InPan.fill(k, bits)
			await get_tree().create_timer(1.2).timeout
			for b in bits.duplicate():
				if b.inside == null:
					bits.erase(b)
					k.vanish(b)
			print("SEE in the pan ", bits.map(func(b: Food) -> String: return b.kind))
		"water":                                            # water ML X Z: poured in there
			var o := oven()
			o.takes_pour(null, o.room.to_global(Vector3(float(w[2]), 0.01, float(w[3]))), float(w[1]), Color.WHITE)
		"which":                                            # which vessels go through the mouth
			var J := load("res://input/jobs/oven_pot.gd")
			var seen := {}
			for it in k.items:
				if not seen.has(it.kind) and (Hollow.of(it) != null or Frying.fries(it)):
					seen[it.kind] = "%s round %.3f tall %.3f" % ["yes" if J.goes_in(it) else "no", it.round_part(), J._tall(it)]
			for n in seen:
				print("SEE vessel ", n, " ", seen[n])
		"times":
			for h: Hearth in [oven().hearth]:
				h.set_meta("times", float(w[1]))
		_:
			await super(c)
