extends "res://tests/play.gd"
## play.gd with everything drawn all the time (the soup's colours live in pictures that are drawn step by step), and some
## commands for the soup:
##   godot --write-movie DIR/film.avi --fixed-fps 30 res://tests/soup_play.tscn -- DIR "start; stir 4 3; ..."
## stir TURNS SECONDS (while a job runs), brews (what is in everything), heat KIND DEGREES, put KIND#N X Z (set a thing down there),
## drop KIND#N PIECES (cut it and throw it in),
## mix KIND#N LIQUID ML (it is in there at once, as a cloud), swirl KIND#N SECONDS (stirs without a hand),
## boil SECONDS (so much later at once),
## fresh KIND#N (its colour is what is in it, at once), known WORD.. (no hint for this motion),
## season KIND#N ~salt GRAMS, soak KIND#N ML (rice drinks so much),
## meal WATER FOOD=GRAMS ... (the pot holds a soup of this, all of it done), meal_in KIND#N WATER FOOD=GRAMS ... (another vessel does)


func _ready() -> void:
	RenderingServer.render_loop_enabled = true
	super._ready()


func _do(c: String) -> void:
	RenderingServer.render_loop_enabled = true
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var l: Liquids = main.kitchen.get_node_or_null("Liquids")
	match w[0]:
		"brews":
			for id: int in l.brews:
				var b: Brew = l.brews[id]
				print("BREW %d %s %.1f ml of %.0f, %.1f deg, fire %.2f, boils %.2f, thick %.2f, %s" % [id, main.kitchen.thing(id).kind, b.amount(), Hollow.of(main.kitchen.thing(id)).room, b.heat, l.fire_under(main.kitchen.thing(id)), l.boils(main.kitchen.thing(id)), b.thick(), b.everything()])
		"soup":                                             # soup [WHEN]: one line, to compare players. WHEN: at this second of the clock
			while w.size() > 1 and Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
			if w.size() > 1 and Time.get_unix_time_from_system() > float(w[1]) + 0.5:
				print("LATE by %.1f s: what this one says is from another moment" % (Time.get_unix_time_from_system() - float(w[1])))
			var out := ""
			for id: int in l.brews:
				var b: Brew = l.brews[id]
				var keys := b.everything().keys()
				keys.sort()
				out += "%d:%.1f:%.1f" % [id, b.amount(), b.heat]
				for p in keys:
					out += ":%s=%.1f" % [p, b.everything()[p]]
				if b.amount() > 2000.0:                          # how well done every piece is, 0..100, as it is drawn
					for o in main.kitchen.items:
						if o is Food and l._given.has(o.id):
							out += ":%s%d=%.1f" % [o.kind, o.id, 100.0 * float(Morsels.at(main.kitchen).of(o).done) if Morsels.at(main.kitchen) and not o._paint.get_shader_parameter("cooked") is float else 100.0 * o._paint.get_shader_parameter("cooked")]
				for o in main.kitchen.items:                     # and which of them swim in here
					if o.afloat and o.inside and o.inside.id == id:
						out += ":in_%s%d=1" % [o.kind, o.id]
				out += " "
			print("SOUP ", out)
		"lots":                                             # lots WORD KIND#N..: what lies dry in there, and how many balls one sees of it
			var g := Grains.at(main.kitchen)
			for n in w.slice(2):
				var o := thing(n)
				print("LOTS %s %d %s ml %.1f %s balls %d" % [w[1], o.id, o.kind, g.ml(o), g.lot(o).parts if g.lot(o) else {}, (g.balls[o.id] as Balls).n if g.balls.has(o.id) else 0])
		"info":                                             # what its top is drawn with
			var t: Surface = l.tops.get(thing(w[1]).id)
			if t:
				print("INFO flow ", t.flow != null, " fine ", t.flow.fine if t.flow else false, " ", ["plain", "cloud", "deep", "depth", "wide", "pot", "moving_colour"].map(func(n: String) -> String: return "%s=%s" % [n, t.mat.get_shader_parameter(n)]), " seen ", t.visible, " same ", t.material_override == t.mat)
		"egg":                                              # egg KIND#N X Z: one is opened over it there, seen from its middle
			var v: Item = thing(w[1])
			var at := v.global_position + Vector3(float(w[2]), 0.10, float(w[3]))
			if not l.egg_in(v, at):
				l.fill(v, {egg_white = Egg.WHITE, egg_yolk = Egg.YOLK}, 18.0)
		"gone_on":                                          # gone_on KIND 1.6: every piece of this kind has cooked so far
			for o in main.kitchen.items:
				if o.kind == w[1]:
					Morsels.at(main.kitchen).tell(o, {done = float(w[2])})
		"swims":                                            # how every piece swims: how deep, how slanted, and how high the soup stands there
			var by: Liquids = main.kitchen.get_node("Liquids")
			for b in by.bits.things.values():
				var top: Surface = by.tops.get(b.home)
				if top and not b.falls:
					print("SWIMS %d %s p %.2f %.2f size %.3f mass %.3f y %.4f of %.4f flat %.4f arm %.3f tip %.2f yaw %.2f %s%s" % [b.thing.id, b.thing.kind, b.p.x, b.p.y, b.size / top.wide, b.mass, b.y, top.high - by.kitchen.thing(b.home).global_position.y, b.flat, b.arm, b.tip.length(), b.yaw, "heavy " if b.under else "light ", "lies" if b.lies else ""])
		"lies":                                             # where every piece of food lies in the pot, and how far the wall is there
			var pot := thing("pot")
			var h := Hollow.of(pot)
			for o in main.kitchen.items:
				if o is Food and o.global_position.distance_to(pot.global_position) < 0.35 and o.lump:
					var far := 0.0
					var out := -9.0
					var at := Vector3.ZERO
					for v: Vector3 in o.lump.hull(o.mid):
						var p: Vector3 = pot.global_transform.affine_inverse() * (o.global_transform * (o.form * v))
						var d := Vector2(p.x, p.z).length() - h.at(p.y)
						if d > out:
							out = d
							at = p
					print("LIES %s inside %s afloat %s: %.1f mm through the wall at height %.1f mm" % [o, o.inside, o.afloat, out * 1000.0, at.y * 1000.0])
		"broth":                                            # the pot on the cart is full of finished soup, as the older scripts expect
			OnTable.soup(main.kitchen)
		"cook":                                             # cook SECONDS: so much later, at once
			for i in int(w[1]):
				l._cook(1.0)
				if i % 10 == 9:
					await get_tree().process_frame
		"fresh":                                            # fresh KIND#N: all of it looks the way it is by now, without anybody stirring
			l.flows[thing(w[1]).id].begin(l.brews[thing(w[1]).id].colour())
		"known":                                            # known WORD..: the player has done this before, no hint for it
			for i in range(1, w.size()):
				main.kitchen.flat.done[w[i].replace("_", " ")] = true
		"heat":
			l.brews[thing(w[1]).id].heat = float(w[2])
		"mix":
			var v := thing(w[1])
			var one := Brew.new({w[2]: float(w[3])}, 20.0)
			l.brews[v.id].add(one.parts, 60.0)
			for i in 6:
				l.flows[v.id].drop(Vector2.from_angle(i * 1.1) * 0.35, 0.22, one.colour(), 0.85)
		"season":                                           # season KIND#N WHAT MUCH: grams of ~salt, or millilitres of something that flows
			l.season(thing(w[1]), {w[2]: float(w[3])})
		"heap":                                             # heap KIND#N WHAT GRAMS [S]: so much rice or flour is poured into it, over S seconds
			var secs := float(w[4]) if w.size() > 4 else 0.0
			for i in maxi(1, int(secs * 10.0)):
				Grains.at(l.kitchen).give(thing(w[1]), Lot.handful({w[2]: float(w[3]) / maxi(1, int(secs * 10.0))}), Vector2.from_angle(i * 0.9) * 0.02, 0.03)
				if secs > 0.0:
					await get_tree().create_timer(0.1).timeout
		"soak":                                             # soak KIND#N ML: so much of it is drunk. Only on the host
			print("SOAKED ", l.soak(thing(w[1]), float(w[2])))
		"meal", "meal_in":                                  # meal WATER FOOD=GRAMS ...: the pot holds a soup of this, all of it done. meal_in KIND#N WATER ...: that vessel
			var pot := thing("pot" if w[0] == "meal" else w[1])
			if w[0] == "meal_in":
				w = w.slice(1)
			var b := Brew.new({water = float(w[1])}, 100.0)
			for one in w.slice(2):
				var part := one.split("=")
				if part[0].begins_with("~"):
					b.add({part[0]: float(part[1])}, 100.0)
				else:
					var ml := float(part[1]) * (1.0 if Larder.line(part[0]).flows else Liquids.JUICE / 1000.0)
					b.add({part[0]: ml}, 100.0)
					b.enrich(ml * Liquids.RICH * Broths.rich(part[0]))
			l.brews[pot.id] = b
			if l.flows.has(pot.id):
				l.flows[pot.id].begin(b.colour())
			print("MEAL %s: %.0f ml, thick %.2f, cloud %.2f, fat %.2f, #%s" % [" ".join(w.slice(2)), b.amount(), b.thick(), b.cloud(), b.fat(), b.colour().to_html(false)])
		"boil":                                             # boil SECONDS: so much later at once, with everything that swims in there getting on
			var all := Morsels.at(main.kitchen)
			for i in int(w[1]):
				l._cook(1.0)
				for n in 4:
					all.now += 0.25
					all._in_pots(0.25)
				if i % 4 == 3:
					await get_tree().physics_frame
		"stuck":                                            # stuck KIND#N 0..1: so much sits on the bottom
			l.stew.stuck[thing(w[1]).id] = float(w[2])
		"swirl":
			var v := thing(w[1])
			var t := 0.0
			while t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var p := Vector2.from_angle(-t * 5.0) * 0.5
				l.flows[v.id].push(p, Vector2(p.y, -p.x) * 5.0, get_process_delta_time())
			l.flows[v.id].leave()
		"whirl":                                            # whirl RADIANS S: the cook spins round
			var t := 0.0
			while t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
				main.kitchen.my_cook().yaw += float(w[1]) * get_process_delta_time() / float(w[2])
		"put":
			var it := thing(w[1])
			it.global_position = Vector3(float(w[2]), Kitchen.TOP + 0.004 + (float(w[4]) if w.size() > 4 else 0.0), float(w[3]))
			it.reset_physics_interpolation()
		"drop":                                             # drop KIND#N PIECES [VESSEL]: cut into so many, one after the other into the pot
			var pot := thing(w[3] if w.size() > 3 else "pot")
			var f: Food = thing(w[1])
			f.global_position = pot.global_position + Vector3.UP * 0.6      # scraps on the ground would be gone
			f.settle()
			var axis := Vector3.UP if Foods.ALL[f.kind].axis == 1 else Vector3.BACK
			var s: Vector2 = f.lump.along(axis)
			var heap: Array[Food] = [f]
			for i in range(1, int(w[2])):
				var cuts := main.kitchen.get_node("Cuts")
				var d := lerpf(s.x, s.y, float(i) / int(w[2]))
				var pc: Food = cuts._split(f, axis, d, main.kitchen.new_id(), true, main.kitchen.me())
				if pc:
					heap.append(pc)
					if main.kitchen.linked() and main.kitchen.multiplayer.get_peers():
						cuts._hear_cut.rpc(f.id, f.cuts, axis, d, pc.id, true)
			for o: Food in heap.duplicate():                      # a mushroom's stalk is not in one piece with its rim
				heap.append_array(main.kitchen.get_node("Cuts")._part_ways(o).slice(1))
			var up := maxf(Kitchen.TOP, pot.global_position.y) + 0.5
			for i in heap.size():
				for t in 12:                                     # up first, then across: on the friends' tables it must not go through the pot's wall
					heap[i].global_position = Vector3(heap[i].global_position.x, up, heap[i].global_position.z)
					heap[i].linear_velocity = Vector3.ZERO
					await get_tree().physics_frame
				heap[i].global_position = pot.global_position + Vector3(0.05 * cos(i * 2.4), 0.34, 0.05 * sin(i * 2.4))
				heap[i].linear_velocity = Vector3.ZERO
				await get_tree().create_timer(0.22).timeout
		"stir":
			var t := 0.0
			var f := main.kitchen.flat
			while t < float(w[2]):
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				var turn := TAU * float(w[1]) / float(w[2])
				f.drag += Vector2.from_angle(turn * t) * 0.115 * turn * dt
		"shot":
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
		_:
			await super._do(c)
			RenderingServer.render_loop_enabled = true
