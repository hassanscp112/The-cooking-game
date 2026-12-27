extends "res://tests/play.gd"
## Like play.tscn, with a few words more for the frying pan:
##   dinner [HOW MUCH] (cut food falls into the pan), beef, heat H (how hot the iron is at once), oil ML, water ML, sliced WHAT MM HALVES, brown SECONDS (as if it had fried that long),
##   over [S] (look at the pan), flick FAR S (heights of the picture, seconds)


func _fry() -> Frying:
	return main.kitchen.get_node("Frying")


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"dinner":
			InPan.dinner(k, float(w[1]) if w.size() > 1 else 1.0)
		"beef":
			InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.022).slice(1, 4))
		"whole":                                             # whole ones, which every table knows
			var some := InPan.whole(k, "mushroom").slice(0, 3) + InPan.whole(k, "onion").slice(0, 2)
			InPan.fill(k, some)
			for i in some.size():                              # side by side: what lies on top of the others is not in the pan, and a hand would take it
				var a := TAU * i / some.size()
				some[i].global_position = InPan.pan(k).global_position + Vector3(cos(a) * 0.07, 0.07, sin(a) * 0.07)
		"lies":                                              # one line per piece in the pan, to compare tables
			for id: int in _fry().pans:
				var t: Tumble = _fry().pans[id]
				var pan := k.thing(id)
				print("PAN %d at %.3f %.3f %.3f awake %s held %d" % [id, pan.global_position.x, pan.global_position.y, pan.global_position.z, t.awake, pan.holders.size()])
				for b in t.bits:
					var p := t.now.affine_inverse() * b.at.origin
					print("BIT %d %s side %d at %.4f %.4f %.4f" % [b.id, k.thing(b.id).kind, b.side, p.x, p.y, p.z])
			for it in k.items:
				if it.kind in ["mushroom", "onion", "carrot"] and it.id < Pantry.FIRST:
					print("AT %d %s %.3f %.3f %.3f in %d" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z, it.inside.id if it.inside else -1])
		"egg":                                               # egg X Z [broken]: one falls into the pan there, seen from its middle
			var pan := InPan.pan(k)
			_fry()._open_now(-1, pan.id, k.new_id(), pan.global_position + Vector3(float(w[1]), 0.09, float(w[2])), float(w[1]) * 40.0, w.size() > 3, k.me())
		"crack":                                             # crack X Z [broken]: the egg out of the nest goes into the pan there, and all friends hear it
			var pan := InPan.pan(k)
			var shell: EggShell = k.items.filter(func(x: Item) -> bool: return x is EggShell and x.holders.is_empty())[0]
			_fry().open_egg(shell, pan, pan.global_position + Vector3(float(w[1]), 0.09, float(w[2])), w.size() > 3)
		"some":                                              # some KIND N: whole ones, which every table knows, fall into the pan
			InPan.fill(k, InPan.whole(k, w[1]).slice(0, int(w[2])))
		"draws":                                             # draws NAME: what the picture costs right now, without its shadows and with them
			RenderingServer.render_loop_enabled = true
			for i in 4:
				await RenderingServer.frame_post_draw
			var r: RID = main.view.view.get_viewport_rid()
			var n := func(shade: bool, what: int) -> int: return RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW if shade else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what)
			print("DRAWS %-10s %3d draws %6d triangles, shadows %3d and %6d" % [w[1], n.call(false, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), n.call(false, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), n.call(true, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), n.call(true, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
			RenderingServer.render_loop_enabled = false
		"gone":                                              # gone: without the frying pan, to compare
			_fry().visible = false
			for o in k.items:
				if o.id >= PanStore.FIRST and o.id <= PanStore.LAST:
					o.visible = false
		"mark":                                              # mark NAME: the others may go on
			FileAccess.open(OS.get_cmdline_user_args()[0] + "/mark_" + w[1], FileAccess.WRITE).store_string("x")
		"after":                                             # after NAME: waits until somebody has said it
			while not FileAccess.file_exists(OS.get_cmdline_user_args()[0] + "/mark_" + w[1]):
				await get_tree().process_frame
		"state":                                             # state NAME: everything about the pan that has to be alike at every table
			_state(w[1])
		"mix":                                               # mix GRAMS: a bowl of falafel mix stands next to the pan
			PanMix.bowl(k, float(w[1]))
		"load":                                              # load N: so many are in the falafel maker
			var m: Mould = k.items.filter(func(o: Item) -> bool: return o is Mould)[0]
			m.heap_up(PanMix.handful(100.0), int(w[1]))
		"falafel":                                           # falafel N [HOLDS]: so many lie in the pan
			for i in int(w[1]):
				var a := i * 2.4
				var p := InPan.pan(k).global_position + Vector3(cos(a), 0, sin(a)) * 0.092 * sqrt((i + 0.3) / float(w[1])) + Vector3.UP * 0.05
				var o := k.make("falafel", k.new_id(), Transform3D(Basis(Vector3.UP, a), p)) as Falafel
				o.made_of(PanMix.handful(25.0, float(w[2]) if w.size() > 2 else 0.9), 25.0)
				o.fly(Vector3.DOWN * 0.2, Vector3.ZERO)
		"batter":                                            # batter ML: beaten eggs are poured into the pan
			k.get_node("Liquids").fill(InPan.pan(k), {egg_white = float(w[1]) * 0.67, egg_yolk = float(w[1]) * 0.33}, 18.0)
		"fried":                                             # fried SECONDS: the eggs have been there so much longer
			for id: int in _fry().irons:
				var i: Skillet = _fry().irons[id]
				for n in int(float(w[1]) / 0.05):
					_fry()._run_eggs(k.thing(id), i, i.t.speed, 0.05)
					i.cook(0.05, _fry().sears, k, _fry()._show)
		"iron":
			for id: int in _fry().irons:
				var i: Skillet = _fry().irons[id]
				print("IRON heat %.2f fire %.2f fat %.1f water %.1f juice %.1f greased %.2f high %.4f smoke %.2f crusts %d | %s" % [i.heat, i.fire, i.fat(), i.water(), i.juice, i.greased, i.pool.high, i.smoke, i.crusts.size(),
						" ".join(i.t.bits.map(func(b: Tumble.Bit) -> String: return "%s d%.2f b%.2f/%.2f s%.1f%s" % [k.thing(b.id).kind, _fry().sears[b.id].done, _fry().sears[b.id].brown[b.side], _fry().sears[b.id].average(), b.stuck, "~" if b.swims else ""]))])
		"heat":
			for id: int in _fry().irons:
				_fry().irons[id].heat = float(w[1])
		"oil":
			k.get_node("Liquids").fill(InPan.pan(k), {oil = float(w[1])}, 20.0)
		"water":
			k.get_node("Liquids").fill(InPan.pan(k), {water = float(w[1])}, 20.0)
		"sliced":                                            # cut WHAT THICK HALVES
			InPan.fill(k, InPan.cut(k, _one(w[1]), float(w[2]) * 0.001, int(w[3])))
		"chopped":                                           # chopped WHAT THICK GRID (mm) [HOW MANY SLICES]
			var some := InPan.chopped(k, _one(w[1]), float(w[2]) * 0.001, float(w[3]) * 0.001)
			InPan.fill(k, some.slice(0, int(w[4])) if w.size() > 4 else some)
			print("CHIPS ", some.map(func(o: Food) -> int: return o.dice.chips.size()), " triangles ", some.map(func(o: Food) -> int: return o.skin.mesh.surface_get_array_len(0) / 3))
		"take":                                              # take KIND: into the hand, wherever it lies
			var it := thing(w[1])
			var at: Vector3 = it.global_transform * f_grip(it)
			await _look(func() -> Vector3: return at, 0.5)
			await super._do("click")
			await super._do("wait 0.9")
			print("TOOK ", k.flat.hand().held)
		"at":                                                # at KIND [DX DY DZ] [S]: looks at the first one of these
			var o: Item = k.items.filter(func(x: Item) -> bool: return x.kind == w[1] and x.holders.is_empty())[0]
			var off := Vector3(float(w[2]), float(w[3]), float(w[4])) if w.size() > 4 else Vector3.UP * 0.01
			var s := 0.0
			while s < (float(w[5]) if w.size() > 5 else 0.6):
				k.flat.look_to(o.global_position + off)
				await get_tree().process_frame
				s += get_process_delta_time()
		"held":                                              # held X Y Z: how it is turned in the hand, to try it out
			k.flat.hand().held.card["carry"] = Vector3(float(w[1]), float(w[2]), float(w[3]))
		"butter":                                            # butter X Z: a lump falls into the pan there, seen from its middle
			k.make("dihn", k.new_id(), Transform3D(Basis(Vector3.UP, 0.8), InPan.pan(k).global_position + Vector3(float(w[1]), 0.05, float(w[2]))))
		"new":                                               # new KIND X Z [TURN]: one more thing on the counter
			var made := k.make(w[1], k.new_id(), Transform3D(Basis(Vector3.UP, float(w[4]) if w.size() > 4 else 0.0), Vector3(float(w[2]), Kitchen.TOP + 0.004, float(w[3]))))
			made.set_boss(k.me())
		"into":                                              # into KIND WHAT ML: so much of a liquid in the first one of these
			k.get_node("Liquids").fill(k.items.filter(func(x: Item) -> bool: return x.kind == w[1])[-1], {w[2]: float(w[3])}, 20.0)
		"fire":
			_fry().blaze.light(InPan.pan(k), true)
		"lid":                                               # it lies on the pan
			var lid: Item = k.items.filter(func(x: Item) -> bool: return x.kind == "lid")[0]
			lid.global_transform = Transform3D(Basis(), InPan.pan(k).global_position + Vector3(0, 0.052, 0))
			lid.reset_physics_interpolation()
			lid.fly(Vector3.ZERO, Vector3.ZERO)
		"turned":
			turn_all()
		"brown":
			for i in int(float(w[1]) / 0.12):
				for id: int in _fry().irons:
					var iron: Skillet = _fry().irons[id]
					iron.warm(iron.fire, 0.12)
					iron.cook(0.12, _fry().sears, k, _fry()._show)
		"over":
			var s := 0.0
			while s < (float(w[1]) if w.size() > 1 else 0.5):
				k.flat.look_to(InPan.pan(k).global_position + Vector3.UP * 0.02)
				await get_tree().process_frame
				s += get_process_delta_time()
		"flick":
			await super._do("down")
			await super._do("wait 0.3")
			await super._do("drag 0 -%s %s" % [w[1], w[2]])
			await super._do("up")
		_:
			await super._do(line)


## a whole one: from the table, or a new one if none lies there
func _one(kind: String) -> Food:
	var there := InPan.whole(main.kitchen, kind)
	if there:
		return there[0]
	return main.kitchen.make(kind, main.kitchen.new_id(), Transform3D(Basis(), Vector3(0.0, Kitchen.TOP + 0.6, -0.1))) as Food


func _state(at: String) -> void:
	var k := main.kitchen
	var f := _fry()
	for id: int in f.pans:
		var i: Skillet = f.irons[id]
		print("STATE %s %s heat %.2f fat %.1f burns %d singed %d lid %d held %d" % [at, "pan" if k.thing(id).kind == Frying.PAN else k.thing(id).kind, i.heat, i.fat(), int(f.blaze.on(id)), int(f.blaze.singed.has(id)), int(f.lids.has(id)), k.thing(id).holders.size()])
		for b in i.t.bits:
			var p := i.t.now.affine_inverse() * b.at.origin
			print("STATE %s in_%d_%s x %.3f z %.3f side %d done %.2f" % [at, b.id, k.thing(b.id).kind, p.x, p.z, b.side, f.sears[b.id].done if f.sears.has(b.id) else -1.0])
	for id: int in f.holds.all:
		print("STATE %s egg_%d holds %d" % [at, id, f.holds.all[id].size()])
	for s in f.stores:
		print("STATE %s store_%s top %d" % [at, s.kind, s.crate.ids[0]])
	for o in k.items:
		if (o is Egg or o is ButterLump or o.kind == "mushroom" and o.id < 1000) and not o.afloat:
			var p := o.global_position
			print("STATE %s out_%d_%s x %.2f y %.2f z %.2f" % [at, o.id, o.kind, p.x, p.y, p.z])


## every piece in the pan is turned upside down at once
func turn_all() -> void:
	for id: int in _fry().pans:
		var t: Tumble = _fry().pans[id]
		for b in t.bits.duplicate():
			t.turn_over(b, Vector3.RIGHT)


func f_grip(it: Item) -> Vector3:
	var g: Dictionary = it.card.grips[0]
	return (g.bar + g.to) * 0.5 if g.has("bar") else g.get("ball", Vector3.ZERO)
