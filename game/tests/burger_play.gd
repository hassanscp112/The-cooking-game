extends "res://tests/pan_play.gd"
## Like pan_play.tscn, with a few words more for burgers:
##   by TABLE (stands before it), fire (the plate is hot by now), ball X Z [GRAMS] [HIGH MM] [DONE BROWN] (falls on the plate, seen from its middle; already so flat),
##   pile X Z KIND KIND .. (a pile on the counter; KIND@DX,DZ in millimetres out of the middle; patty:110:0.9:0.6 grams, done, brown;
##   baked: the lower half of a bun out of the oven, and the second time its upper half),
##   burgers (one line per piece of meat, pile and slice of cheese, to compare tables), put KIND X Z [HIGH] (a thing lies there on the plate), give KIND (one lies on the counter before you)


var _peek := OS.get_environment("PEEK").to_int()      # a film to look over first: one picture for so many frames
var _n := 0
var _peeking := false


func _process(dt: float) -> void:
	if _peek > 0:
		if _peeking:
			_n += 1
			if _n % _peek == 1:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(out.path_join("p%04d.jpg" % (_n / _peek)), 0.9)
			RenderingServer.render_loop_enabled = _n % _peek == 0 or _n < 2
		return
	super._process(dt)


func _plate() -> Item:
	return (main.kitchen.get_node("Burger") as Burgers).plate


## one slice out of the middle of it
func _slice(kind: String, at: Vector3) -> Item:
	var k := main.kitchen
	var it := k.make(kind, k.new_id(), Transform3D(Basis(), at)) as Food
	it.set_boss(k.me())
	var all := InPan.cut(k, it, 0.007)
	var one := all[all.size() / 2]
	for o in all:
		if o != one:
			k.vanish(o)
	one.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), at)
	return one


func _cooked(p: Patty, what: PackedStringArray) -> void:
	var g := float(what[1]) if what.size() > 1 else 100.0
	(main.kitchen.get_node("Burger") as Burgers)._mixed(p, Mix.new({beef = g * 0.9, tail_fat = g * 0.1, "~salt" = g * 0.012}, 1.0, 0.6))
	p.high = 0.0095
	p.rag = 1.0
	p.lace = 0.012
	p.reshape()
	var b := float(what[3]) if what.size() > 3 else 0.65
	p.heats = Vector2.ONE * 1.3
	p.warm = 1.0
	p.look(float(what[2]) if what.size() > 2 else 1.0, PackedFloat32Array([b * 0.7, b, b * 0.7, b * 0.7, b, b * 0.7]))
	Morsels.at(main.kitchen).tell(p, {done = float(what[2]) if what.size() > 2 else 1.0, brown = b, how = "pan", heat = 82.0})


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"film":                                             # film 1, film 0: says which frames of the movie are meant
			print("SEE FILM ", w[1], " ", Engine.get_process_frames())
			_peeking = w[1] == "1"
			RenderingServer.render_loop_enabled = _peeking
		"arms":
			var me: Cook = main.kitchen.my_cook()
			for h in me.hands:
				var c: Camera3D = main.get_viewport().get_camera_3d() if main.get_viewport().get_camera_3d() else me.camera
				print("ARM ", h.side, " ", h.mood, " held ", h.held, " hand ", c.global_transform.affine_inverse() * h.shown.origin, " px ", c.unproject_position(h.shown.origin), " elbow ", c.unproject_position(h.elbow), " shoulder ", c.global_transform.affine_inverse() * me.shoulder(h.side), " pitch ", me.pitch)
		"by":                                                # by block: before this table, see core/places.gd
			var me := k.my_cook()
			me.place = Places.stand(w[1])
			me.yaw = me.table_yaw()
			k.flat.look = Vector2.ZERO
		"fire":
			_fry().irons[_plate().id].heat = 0.86
		"ball":
			var at := _plate().global_transform * Vector3(float(w[1]), 0.03, float(w[2]))
			var p := k.make("patty", k.new_id(), Transform3D(Basis(Vector3.UP, randf() * TAU), at)) as Patty
			p.set_boss(k.me())
			if w.size() > 3:
				p.made_of(Mix.new({beef = float(w[3]) * 0.90, tail_fat = float(w[3]) * 0.10}, 1.0, 0.6))
			if w.size() > 4:
				p.high = float(w[4]) * 0.001
				p.rag = 1.0
				p.lace = 0.015
				p.reshape()
			if w.size() > 6:
				await get_tree().create_timer(0.4).timeout
				var s: Skillet.Sear = _fry().sears[p.id]
				s.done = float(w[5])
				p.warm = clampf(s.done, 0.0, 1.0)
				s.brown = PackedFloat32Array([float(w[6]) * 0.6, 0, float(w[6]) * 0.6, float(w[6]) * 0.6, float(w[6]), float(w[6]) * 0.6])
				_fry()._show(p.id, s)
		"put":
			var it := k.make(w[1], k.new_id(), _plate().global_transform * Transform3D(Basis(), Vector3(float(w[2]), 0.012, float(w[3]))))
			it.set_boss(k.me())
		"give":                                              # give KIND X Z: also a slice (cheese_block onion beetroot potato), patty:110:1:0.6 or a whole one (onion:1)
			var what := w[1].split(":")
			var at := Vector3(float(w[2]), Kitchen.TOP + 0.01, float(w[3]))
			var it := _slice(what[0], at) if what[0] in ["cheese_block", "onion", "beetroot", "potato"] and what.size() < 2 else k.make(what[0], k.new_id(), Transform3D(Basis(Vector3.UP, 0.4), at))
			it.set_boss(k.me())
			if it is Patty:
				_cooked(it, what)
		"pile":
			var at := Vector3(float(w[1]), Kitchen.TOP + 0.012, float(w[2]))
			var base: Item = null
			var lid: Item = null
			for i in range(3, w.size()):
				var how := w[i].split("@")
				var what := how[0].split(":")
				var it: Item = lid
				if what[0] == "baked" and lid == null:
					var two: Array[Item] = load("res://tests/burger.gd").halves(k, at)
					it = two[0]
					lid = two[1]
				elif what[0] == "baked":
					it.shelve(false)
					lid = null
				else:
					it = _slice(what[0], at + Vector3.UP * 0.2) if what[0] in ["cheese_block", "onion", "beetroot", "potato"] and what.size() < 2 else k.make(what[0], k.new_id(), Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.UP * (0.0 if base == null else 0.2)))
				it.set_boss(k.me())
				if it is Patty:
					_cooked(it, what)
				if base == null:
					base = it
					await get_tree().create_timer(0.3).timeout
				else:
					var off := Vector2.ZERO
					if how.size() > 1:
						off = Vector2(float(how[1].get_slice(",", 0)), float(how[1].get_slice(",", 1))) * 0.001
					var t := (k.get_node("Burger") as Burgers).towers
					t.put(base, t.arrange(base, [it] as Array[Item], off))
					await get_tree().create_timer(0.12).timeout
		"melted":                                            # melted NAME: a slice of cheese lies on it already and has gone soft
			var on := thing(w[1])
			var b := k.get_node("Burger") as Burgers
			var one := _slice("cheese_block", on.global_position + Vector3.UP * 0.1)
			(on as Patty).warm = 1.0
			b.towers.put(on, b.towers.arrange(on, [one] as Array[Item], Vector2.ZERO))
			await get_tree().create_timer(0.3).timeout
			if b.melts.has(one.id):
				b.melts[one.id].much = 0.7
		"cheeseon":                                          # cheeseon NAME [DX DZ]: a cold slice lies on it, so far out of the middle (mm)
			var on := thing(w[1])
			var one := _slice("cheese_block", on.global_position + Vector3.UP * 0.1)
			if on is Patty:
				on.warm = 1.0
			var t := (k.get_node("Burger") as Burgers).towers
			t.put(on, t.arrange(on, [one] as Array[Item], Vector2(float(w[2]), float(w[3])) * 0.001 if w.size() > 3 else Vector2.ZERO))
		"soft":                                              # soft PATTY MUCH: the cheese on it is just so soft and stays so
			var on := thing(w[1]) as Patty
			on.warm = 0.0
			for l: Tower.Layer in (k.get_node("Burger") as Burgers).towers.all[on.id].layers:
				(k.get_node("Burger") as Burgers).melts[l.id].much = float(w[2])
		"away":                                              # away X Z R: nothing lies there any more
			for it in k.items.duplicate():
				if Vector2(it.global_position.x - float(w[1]), it.global_position.z - float(w[2])).length() < float(w[3]):
					k.vanish(it)
		"bitten":                                            # bitten SHARE: a guest has eaten so much of the first pile (needs travelers/ware.gd)
			load("res://travelers/ware.gd").bite_off(k.thing((k.get_node("Burger") as Burgers).towers.all.keys()[0]), float(w[1]))
		"burgers":                                           # all there is to compare between tables: meat, piles, cheese
			var b := k.get_node("Burger") as Burgers
			for it in k.items:
				if it is Patty:
					var sear: Skillet.Sear = _fry().sears.get(it.id)
					print("MEAT %d high %.4f rag %.2f lace %.3f grams %.1f at %.3f %.3f %.3f done %.2f" % [it.id, it.high, it.rag, it.lace, it.mix.grams(), it.global_position.x, it.global_position.y, it.global_position.z, sear.done if sear else -1.0])
			for id: int in b.towers.all:
				var t: Tower = b.towers.all[id]
				var o := k.thing(id)
				print("PILE %d high %.3f at %.3f %.3f %.3f held %d of %s" % [id, t.high, o.global_position.x, o.global_position.y, o.global_position.z, o.holders.size(), " ".join(t.layers.map(func(l: Tower.Layer) -> String: return "%d:%s:%.3f:%.3f:%.3f" % [l.id, k.thing(l.id).kind, l.at.x, l.y, l.at.y]))])
			for id: int in b.melts:
				print("MELT %d much %.2f" % [id, b.melts[id].much])
			var n := {}
			for it in k.items:
				if it.kind in ["patty", "bun_top", "bun_bottom", "cheese_block", "onion"] and it.id < Pantry.FIRST:
					n[it.kind] = n.get(it.kind, 0) + 1
			n.sort()
			print("COUNT ", n)
			print("BOWL %.0f" % (k.items.filter(func(o: Item) -> bool: return o is Basin and not o.card.get("ready", false))[0] as Basin).mix.grams(), " ready %.0f" % ((k.get_node("Burger") as Burgers)._mince().mix.grams()))
		"shake":                                             # shakes the first pile as nobody carries a burger
			var t: Tower = (k.get_node("Burger") as Burgers).towers.all.values()[0]
			for i in 12:
				t.sway_v += Vector2(0.9, 0.4) * (1.0 if i % 2 else -1.0)
				await get_tree().create_timer(0.09).timeout
		"over_pile":                                         # over_pile [N]: looks at the top of the first pile, or of that one
			var ts: Array = (k.get_node("Burger") as Burgers).towers.all.values()
			if ts.is_empty():
				return
			var t: Tower = ts[int(w[1]) if w.size() > 1 else 0]
			var p := k.thing(t.base).global_position + Vector3.UP * (t.high + 0.03)
			await super._do("to %f %f %f .4" % [p.x, p.y, p.z])
		"until_word":                                        # until_word WORD [S]: waits until the word under the dot has this in it, S seconds at most
			var t := 0.0
			while t < (float(w[2]) if w.size() > 2 else 20.0) and not main.hud._word.contains(w[1]):
				await get_tree().process_frame
				t += get_process_delta_time()
		"orders_on":                                         # wishes, judging and coins, as in the game itself
			(main.kitchen.get_node("Evening") as Evening).on = true
		"dish":                                              # dish NAME: what somebody who eats it gets, and what they would say
			var d := Dish.of(main.kitchen, thing(w[1]))
			print("SEE DISH ", d, " face ", Taste.face_for(d))
		"flip":
			for b: Tumble.Bit in _fry().pans[_plate().id].bits:
				_fry().pans[_plate().id].turn_over(b, Vector3.BACK)
		_:
			await super._do(line)
