extends "res://tests/play.gd"
## Plays like play.gd, and knows a few words more about fish:
##   stand N FAR DEGREES    an open, flat, seasoned carp stands on stakes N (0, 1, 2)
##   carp X Y Z             an open flat carp lies there
##   coat KIND [TOOL [half]]  every open carp has this sauce on it, or only one half of it
##   lay [N]                an open carp lies on the embers, or the one from ring N
##   done X BROWN           every open carp is cooked and browned so far
##   eat SHARE              so much of every open carp is eaten
##   put KIND X Y Z         a new thing
##   iron N AT KIND..       iron N has this on it and lies on the manqal at place AT, -1 not
##   held N                 iron N is in the right hand
##   rings                  how the three rings are
##   season N               turmeric, salt and tamarind on it
##   haste X                the fire works so many times faster
##   secs S                 the fire works for S seconds at once
##   fish                   how all open carp are


func _sea() -> Seafood:
	return main.kitchen.get_node("Seafood")


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"stand":
			var it := main.kitchen.make("carp_open", main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 1.3, 0))) as Carp
			it.pressed = 1.0
			_sea().put_on(it, _sea().stands[int(w[1])], float(w[2]), deg_to_rad(float(w[3])))
		"carp":
			var it := main.kitchen.make("carp_open", main.kitchen.new_id(), Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3])))) as Carp
			it.pressed = 1.0
		"coat":                                                  # coat KIND: it is all covered, as if somebody had taken their time
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					var k: Dictionary = Brew.KINDS[w[1]]
					var tool: Dictionary = Cards.all[w[2] if w.size() > 2 else "sauce_spoon"]
					for j in 3 if w.size() > 3 else 6:
						var x := (j + 0.5) / 6.0 * 2.0 - 1.0
						var last := Vector2(x * Carp.along(Carp.HIGH, 0.03), 0.01)
						for i in 14:
							var y := (i + 1.0) / 15.0
							var p := Vector2(x * Carp.along(Carp.HIGH, y) * 0.95 + 0.006 * sin(i * 1.7 + j), y * Coat.LONG)
							if w[1] == "tamarind":
								it.strew("tamarind", it.global_transform * it.flat_spot(p), 0.25, 0.03)
								it.coated().varnish(last, p, float(tool.coat) * 2.0 * float(tool.wide) * last.distance_to(p) * 1000.0, tool.wide, 1.0)
								last = p
								continue
							it.coated().stroke(last, p, float(tool.coat) * 2.0 * float(tool.wide) * last.distance_to(p) * 1000.0 * 0.85, k.colour, k.get("pulp", 0.0), tool.wide, 0.0 if tool.has("scoops") else 1.0)
							last = p
					it.changed = true
		"lay":                                                   # an open carp lies on the embers, or the one from ring N
			var it: Carp
			if w.size() > 1:
				it = _sea().stands[int(w[1])].fish
				_sea().stands[int(w[1])].fish = null
			else:
				it = main.kitchen.make("carp_open", main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 1.3, 0))) as Carp
				it.pressed = 1.0
			_sea().lay_on(it, PI * 0.5)
		"eat":                                                   # eat SHARE: so much of every open carp is gone
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					it.eaten_to(float(w[1]))
					print("EATEN left %.2f, next from here %s" % [it.left(), it.next_bite(main.kitchen.my_cook().head)])
		"done":                                                  # done X BROWN: every open carp is this far, inside and out
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					for i in Carp.N:
						it.done[i] = float(w[1])
						it.brown[0][i] = float(w[2]) * (0.75 + 0.5 * fposmod(i * 0.618, 1.0))
						it.brown[1][i] = float(w[2])
						it.wet[0][i] = 0.1
					it.changed = true
					Morsels.at(main.kitchen).tell(it, it.told())
		"put":                                                   # put KIND X Y Z
			main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(), Vector3(float(w[2]), float(w[3]), float(w[4]))))
		"rings":
			for s in _sea().stands:
				print("RING far %.2f turn %.2f peek %.2f fish %s job %s" % [s.far, s.turn, s.peek, s.id, main.kitchen.my_cook().hands[0].mood])
		"season":
			var it := _sea().stands[int(w[1])].fish
			for j in 7:
				for i in 9:
					var p := it.at((i + 0.5) / 9.0, (j + 0.5) / 7.0)
					it.strew("turmeric", p, 0.32 + 0.12 * sin(i * 2.1 + j), 0.045)
					it.strew("tamarind", p, 0.22 + 0.10 * sin(i * 1.3 + j * 2.2), 0.045)
			for j in 14:
				it.strew("salt", it.at(fposmod(j * 0.618, 1.0), fposmod(j * 0.381 + 0.1, 1.0)), 0.7, 0.03)
		"haste":
			_sea().haste = float(w[1])
		"secs":
			for i in int(float(w[1]) * 4.0):
				_sea()._warm(0.25)
				for id: int in _sea().threads.on:
					_sea().threads._cook(main.kitchen.thing(id), _sea().threads.on[id], 0.25)
		"held":                                                  # held N: iron N is in the right hand
			main.kitchen.grab(main.kitchen.my_cook().hands[0], main.kitchen.thing(Threads.FIRST + int(w[1])), Transform3D(Basis(), Vector3(0, 0.02, 0.06)))
		"iron":
			var s := main.kitchen.thing(Threads.FIRST + int(w[1])) as ThinSkewer
			var mq: Manqal = main.kitchen.get_node("Manqal")
			for k in w.slice(3):
				var o := main.kitchen.make(k.get_slice("/", 0), main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 1.3, -0.3))) as Food
				if "/" in k:                                         # a chunk out of its middle: so many mm along each axis, the longest first
					var l := o.lump
					var ax := o.box()[1] as Basis
					var half := o.box()[0] as Vector3
					var order := [0, 1, 2]
					order.sort_custom(func(i: int, j: int) -> bool: return half[i] > half[j])
					for i in k.get_slice_count("/") - 1:
						var way: Vector3 = ax[order[i]]
						var h := float(k.get_slice("/", i + 1)) * 0.0005
						var mid: float = way.dot(o.heart())
						l = l.cut(way, mid + h).get("under", l)
						l = l.cut(way, mid - h).get("over", l)
					o.reshape(l, l.middle)
				_sea().threads._push(s.id, o.id, true)
			if int(w[2]) >= 0:
				mq._lay(s.id, int(w[2]), 0.0)
				mq._hold_skewers(0.0)
				s.reset_physics_interpolation()
		"both":
			var it := main.kitchen.make(w[2], int(w[1]), Transform3D(Basis(), Vector3(float(w[3]), float(w[4]), float(w[5]))))
			if it is Carp:
				it.pressed = 1.0
		"ring":
			_sea().put_on(main.kitchen.thing(int(w[2])), _sea().stands[int(w[1])], float(w[3]) if w.size() > 3 else Seafood.STAND, float(w[4]) if w.size() > 4 else 0.0)
		"tendto":
			_sea().tend(_sea().stands[int(w[1])], float(w[2]), float(w[3]), 0.0, true)
		"push":
			for k in w.slice(2):
				_sea().threads.push(main.kitchen.thing(Threads.FIRST + int(w[1])), main.kitchen.thing(int(k)))
				await get_tree().create_timer(0.25).timeout
		"onion":
			var it := main.kitchen.thing(int(w[1])) as Carp
			for i in 4:
				_sea().garnish.strewn(it, "onion_sumac", float(w[2]) / 4.0, it.at(0.2 + 0.15 * i, 0.4))
		"lemon":
			var l := main.kitchen.thing(int(w[1])) as Food
			if l.lump == Foods.whole("lemon"):
				main.kitchen.get_node("Cuts").part(l, l.global_basis * Vector3.FORWARD, l.global_transform * l.heart())
				await get_tree().create_timer(0.3).timeout
			var on := main.kitchen.thing(int(w[2])) as Carp
			_sea().squeeze(l, on, on.at(0.4, 0.5) + Vector3.UP * 0.1, _sea().juice(l) * 0.6)
		"bites":
			var it := main.kitchen.thing(int(w[1])) as Carp
			for i in int(w[2]):
				_sea().bite(it, it.next_bite(Vector3(float(w[3]), float(w[4]), float(w[5]))), 0.03)
				await get_tree().create_timer(0.1).timeout
		"sea":
			var all := {}
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					all["fish%d" % it.id] = [it.left(), Carp.mean(it.brown[0]), Carp.mean(it.brown[1]), Carp.mean(it.done), Carp.mean(it.tamarind), it.coat.much() / 20.0 if it.coat else 0.0, Carp.mean(it.coat.film) if it.coat else 0.0, it.global_position.x, it.global_position.y, it.global_position.z]
				if it.kind == "lemon":
					all["lemon%d" % it.id] = [_sea().juice(it) / 100.0]
			for i in _sea().stands.size():
				var s := _sea().stands[i]
				all["ring%d" % i] = [s.id, s.far, wrapf(s.turn, -PI, PI)]
			for id: int in _sea().threads.on:
				for b: Threads.Bit in _sea().threads.on[id]:
					all["iron%d_%d" % [id, b.id]] = [b.at] + Array(b.sear.brown)
			for id: int in _sea().garnish.lies:
				all["lies%d" % id] = [_sea().garnish.lies[id].size()]
			for t in ["herb_brush"]:
				all[t] = [(thing(t) as SauceTool).ml / 34.0]
			print("SEA %s %s" % [w[1], JSON.stringify(all)])
		"draws":
			var ours: Array[Node3D] = [_sea()]
			for it in main.kitchen.items:
				if it is Carp or it is Shrimp or (it.id >= 38800 and it.id < 39000):
					ours.append(it)
			RenderingServer.render_loop_enabled = true
			for on in [true, false]:
				for n in ours:
					n.visible = on
				await get_tree().create_timer(0.3).timeout
				for i in 3:
					await RenderingServer.frame_post_draw
				var r: RID = main.view.view.get_viewport_rid()
				var line := "with   " if on else "without"
				for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
					line += "  %d draws %d triangles" % [RenderingServer.viewport_get_render_info(r, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(r, type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
				print("DRAWN ", line)
			var names := {}
			for n in ours:
				n.visible = true
			for n in ours:
				var from := String(n.name) if n is Item else ""
				for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
					if g.is_visible_in_tree() and (g.get_viewport().get_camera_3d() == null or g.get_viewport().get_camera_3d().is_position_in_frustum(g.global_position)):
						var key := (from if from else String(g.get_parent().name)) + "/" + String(g.name)
						names[key] = names.get(key, 0) + (g.mesh.get_surface_count() if g is MeshInstance3D and g.mesh else 1)
			print("OURS ", names)
			RenderingServer.render_loop_enabled = false
		"who":
			var cam: Camera3D = main.view.view.get_camera_3d()
			var far := {}
			var rest := {}
			for g: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
				if not g.is_visible_in_tree():
					continue
				var box := g.global_transform * g.get_aabb()
				var d := cam.global_position.distance_to(box.get_center())
				if g.visibility_range_end > 0.0 and d > g.visibility_range_end or d < g.visibility_range_begin or not cam.get_frustum().all(func(f: Plane) -> bool: return not f.is_point_over(box.get_support(-f.normal))):
					continue
				var many: int = g.mesh.get_surface_count() if g is MeshInstance3D and g.mesh else 1
				var up: Node = g
				while up and not up is Item and up.get_parent() != main and up.get_parent() != main.kitchen:
					up = up.get_parent()
				if up is Item:
					var key := ("far " if d > 3.0 else "near ") + ("own" if g.material_override == null or g.material_override.resource_path or not Paint._kept.values().has(g.material_override) else String(Paint._kept.find_key(g.material_override)))
					far[key] = far.get(key, 0) + many
				else:
					var key := String(up.name) if up else "?"
					rest[key] = rest.get(key, 0) + many
			print("ITEMS ", far)
			print("REST ", rest)
		"job":
			var f := main.kitchen.flat
			var h := f.hand().held
			print("JOB '%s' held %s over %s hit %s" % [f.job, h.kind if h else "-", f.over.kind if f.over else "-", f._hit.get("collider")])
			for id: int in _sea().threads.on:
				for b: Threads.Bit in _sea().threads.on[id]:
					var o := main.kitchen.thing(b.id)
					print("  IRON %d %s at %.3f half %.3f done %.2f brown %.2f %s heats %s" % [id, o.kind, b.at, b.half, b.sear.done, b.sear.average(), b.sear.brown, b.sear.heats])
			if h is ThinSkewer:
				for o in main.kitchen.items:
					if o is Food and o.global_position.distance_to(f._hit.get("position", Vector3.ZERO)) < 0.2:
						print("  NEAR %s takes %s near %s box %s thin %.4f" % [o.kind, _sea().threads.takes(h, o), f._near(o.global_position), o.box()[0], o.thin()])
		"dish":                                                  # dish NAME: what a judge would read of it
			print("DISH ", Dish.of(main.kitchen, thing(w[1])))
			for it in main.kitchen.items:
				if it is Shrimp or it is Food and it.kind in ["carp", "bunni", "small_fish"]:
					if it.afloat or it.inside:
						print("  IN IT %s %s" % [it.kind, Morsels.at(main.kitchen).of(it).short() if Morsels.at(main.kitchen).of(it).has_method("short") else [Morsels.at(main.kitchen).of(it).done]])
		"tray":                                                  # would travelers gather round it?
			var g: Guests = main.kitchen.get_node("Guests")
			for it in main.kitchen.items:
				if Feast.is_for(it):
					print("TRAY quiet %.2f up %.2f fish %s ready %s place %s raw %s hands %s" % [it.quiet, it.global_basis.y.y, Feast.food(main.kitchen, it), Feast.ready(main.kitchen, it), Feast.place(main.kitchen, it, []), Dish.of(main.kitchen, it).get("raw"), Feast.hands_at(main.kitchen, it)])
					print("  DISH ", Dish.of(main.kitchen, it))
		"fish":
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					print("FISH %d done %.2f inside %.2f skin %.2f hot %.2f wet %.2f at %s" % [it.id, Carp.mean(it.done), Carp.mean(it.brown[0]), Carp.mean(it.brown[1]), it.hot, Carp.mean(it.wet[0]), it.global_position.snappedf(0.01)])
		_:
			await super._do(c)
