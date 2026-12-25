extends "res://tests/play.gd"
## Fishing in the pond. The same small script as play.gd, and:
##   rod [N] (take this rod; the next commands mean it), near SIZE (the host puts a fish of that size close to the float), bait SORT,
##   hold (the friend grabs whoever fights and pulls for a while), pond (one line for comparing players), cast [HARD], put KIND X Y Z (a live fish there), have KIND (one in your hands), tails (where every fish is), fish S (wait until one bites, S seconds at most), land S (pull and let go until it hangs in the air), report


var FROM := Vector2(Clearing.camp().jetty.from[0], Clearing.camp().jetty.from[1])
var nr := 0
var TO := Vector2(Clearing.camp().jetty.to[0], Clearing.camp().jetty.to[1])


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	var part: Fishing = main.kitchen.get_node("Fishing")
	if not part.step.is_connected(_said):
		part.step.connect(_said)
	match w[0]:
		"fast":                                             # fast X: time runs so many times as fast
			Engine.time_scale = float(w[1])
		"rod":                                              # into the hands, from wherever it is
			nr = int(w[1]) if w.size() > 1 else 0
			var r := part.rods[nr]
			main.kitchen.my_cook().place = Vector2(r.global_position.x + 0.7, r.global_position.z)
			f.look_to(r.global_position)
			await _do("wait 0.2")
			f._spot = Vector3.INF
			f._start_take(r)
			await _do("wait 0.6")
		"jetty":                                            # jetty BACK: stand on its end, so far back from it, and look out
			var way := (TO - FROM).normalized()
			var me := main.kitchen.my_cook()
			me.place = TO - way * float(w[1]) + Vector2(-way.y, way.x) * (float(w[2]) if w.size() > 2 else 0.0)
			me.yaw = atan2(-way.x, -way.y)
			me.pitch = -0.24
		"cast":
			await _do("down")
			await _do("drag 0 0.42 0.35")
			await _do("drag 0 %.2f 0.10" % -(float(w[1]) if w.size() > 1 else 0.36))
			await _do("up")
			await _do("wait 1.4")
		"put", "have":
			var at := Vector3(float(w[2]), float(w[3]), float(w[4])) if w.size() > 4 else main.kitchen.my_cook().head + main.kitchen.my_cook().facing() * Vector3(0, -0.4, -0.6)
			var one: Catch = main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(), at))
			one.fishing = part
			one.set_boss(main.kitchen.me())
			if one is Giant:
				one.make_ends([main.kitchen.new_id(), main.kitchen.new_id()])
			if w[0] == "have":
				f._start_take(one)
		"near":
			var r := part.rods[nr]
			for s in part.shoal.fish:
				if s.size == int(w[1]) and s.mode == Shoal.ROAM:
					s.at = Vector2(r.float_at.x - 1.0, r.float_at.z - 0.8)
					s.shy = 0.0
					break
		"bait":
			part.tell("bait", [part.bowl.id, w[1], BaitBowl.MOST, Color.WHITE])
		"hold":                                             # hold S: round the waist of whoever fights, and pull, S seconds at most
			var t := 0.0
			while t < 20.0 and not part.rods.any(func(r: FishingRod) -> bool: return r.state == FishingRod.FISH):
				await get_tree().process_frame
				t += get_process_delta_time()
			var mate: Cook = part.rods.filter(func(r: FishingRod) -> bool: return r.state == FishingRod.FISH)[0].holders[0].cook
			var me := main.kitchen.my_cook()
			for r in part.rods:                                  # behind the last one in the row
				if r.state == FishingRod.FISH and r.crew:
					mate = main.kitchen.cooks[r.crew[-1]]
			var back := mate.facing() * Vector3(0, 0, 1.1)
			me.place = part.onto_jetty(mate.place + Vector2(back.x, back.z))
			f.look_to(mate.head + Vector3.DOWN * 0.5)
			await _do("wait 0.3")
			print("JOB ", f.job)
			t = 0.0
			var low := INF
			var far := 0.0
			while t < float(w[1]) and part.rods.any(func(r: FishingRod) -> bool: return r.state == FishingRod.FISH):
				await get_tree().process_frame
				t += get_process_delta_time()
				low = minf(low, me.stride.feet)
				far = maxf(far, me.place.distance_to(mate.place))
				f.grip = true
				f.drag.y += get_process_delta_time() * 0.3
				if fmod(t, 3.0) < 0.017:
					print("HOLDS state %d hand %.2v waist %.2v from %.2v" % [f.state, f.hand().aim.origin, mate.head, me.head])
			f.grip = false
			print("HELD %.1f, sits %.1f" % [t, me._sits])
			print("HELD ON lowest feet %.2f, farthest %.2f" % [low, far])
		"lift":                                             # lift: what is on the line is tired and right here, and the last pull is a strong one
			var r := part.rods[nr]
			while r.state != FishingRod.FISH:
				f.grip = true
				f.drag.y += 0.02
				await get_tree().process_frame
			await _do("wait 0.3")
			var to := (r.fish_at - r.tip()) * Vector3(1, 0, 1)
			r.fish_at = r.tip() + to.normalized() * 1.0
			r.fish_at.y = part.level - 0.05
			r.fresh = 0.0
			r._tip_v = Vector3.UP * 5.0
			r._lift(part.shoal.size_of(r.number))
			f.grip = false
		"tire":                                             # tire [MUCH]: what is on the line has hardly any strength left, or so much
			part.rods[nr].fresh = float(w[1]) if w.size() > 1 else 0.31
		"catch":                                            # catch S: wait with empty hands until something flies into them
			var me := main.kitchen.my_cook()
			var t := 0.0
			while t < float(w[1]) and me.hands[0].held == null:
				await get_tree().process_frame
				t += get_process_delta_time()
				for o in main.kitchen.items:
					if o is Catch and o.pace().length() > 1.0:
						f.look_to(o.global_position)
			await _do("wait 0.5")
			print("CAUGHT %s after %.1f" % [me.hands[0].held, t])
		"step":                                             # step WHAT S: until this has happened, S seconds at most
			var t := 0.0
			_last = ""
			while _last != w[1] and t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
		"stick":                                            # stick N: one out of the forest in your hands, before the empty fork N
			var r := part.rods[int(w[1])]
			var me := main.kitchen.my_cook()
			var back := r.home.basis.y * Vector3(1, 0, 1)
			me.place = Vector2(r.home.origin.x, r.home.origin.z) + Vector2(back.x, back.z).normalized() * 0.95
			f.look_to(r.home * Vector3(0, 0, -0.3))
			if w.size() < 3:
				var one := main.kitchen.make("hazel_stick", main.kitchen.new_id(), Transform3D(me.facing(), me.head + me.facing() * Vector3(0.2, -0.5, -0.5)))
				one.set_boss(main.kitchen.me())
				await _do("wait 0.1")
				f._spot = Vector3.INF
				f._start_take(one)
			await _do("wait 0.6")
			print("JOB ", f.job)
		"made":
			print("MADE ", part.rods.map(func(r: FishingRod) -> String: return "%.2f%s" % [r.wound, "*" if r.own_made else ""]))
		"roll":                                             # for a film (--write-movie --fixed-fps 30): from here on every picture is drawn, and never faster than the clock
			RenderingServer.render_loop_enabled = true
			main.hud.visible = w.size() < 2                    # roll clean: without the writing
			var each := 33333 * (int(w[2]) if w.size() > 2 else 1)   # roll clean 3: three times as slow, the friends then play with "fast 0.333"
			var n := [0, Time.get_ticks_usec()]
			print("ROLL frame %d" % Engine.get_process_frames())
			get_tree().process_frame.connect(func() -> void:
				n[0] += 1
				var ahead: int = n[1] + n[0] * each - Time.get_ticks_usec()
				if ahead > 0:
					OS.delay_usec(ahead)
				elif ahead < -200000:
					n[1] -= ahead)
		"stroll":                                           # stroll X Z [PITCH]: walks there and looks where it goes
			var me := main.kitchen.my_cook()
			var to := Vector2(float(w[1]), float(w[2]))
			var tilt := float(w[3]) if w.size() > 3 else -0.25
			while me.place.distance_to(to) > 0.12:
				var d := to - me.place
				var dt := get_process_delta_time()
				var off := wrapf(atan2(-d.x, -d.y) - me.yaw, -PI, PI)
				if d.length() > 0.5:
					me.yaw += clampf(off * 5.0, -2.6, 2.6) * dt
				me.pitch = lerpf(me.pitch, tilt, 1.0 - exp(-3.0 * dt))
				f.walk = Vector2(0, -1).rotated(-off) * clampf(d.length() * 1.2, 0.25, 0.62) * smoothstep(1.4, 0.4, absf(off))
				await get_tree().process_frame
			f.walk = Vector2.ZERO
		"bare":                                             # as if hazel grew in this forest: only the first rod is there
			for i in range(1, Fishing.RODS):
				part.rods[i].make(-1.0)
		"rods":                                             # somebody has already made all of them
			for r in part.rods:
				r.own_made = r.id > Fishing.FIRST
				r.make(1.0)
		"port":                                             # the host writes down which port it got, so several tests can run at once
			FileAccess.open(out.path_join("port"), FileAccess.WRITE).store_string(str(Net.port))
		"meet":                                             # and a friend waits for that and joins
			while not FileAccess.file_exists(out.path_join("port")):
				await get_tree().create_timer(0.2).timeout
			await _do("wait 0.3")
			await super._do("join 127.0.0.1:" + FileAccess.get_file_as_string(out.path_join("port")))
		"slap":                                             # swing what you hold from one side to the other, friend in front
			await _do("down")
			print("JOB ", f.job)
			await _do("drag -0.3 0 0.4")
			await _do("drag 0.7 0 0.14")
			await _do("wait 0.2")
			await _do("up")
		"beside":                                           # beside D: in front of the first friend, so far away, face to face
			for o: Cook in main.kitchen.cooks.values():
				if not o.local:
					var me := main.kitchen.my_cook()
					var b := o.facing() * Vector3(0, 0, -float(w[1]))
					me.place = o.place + Vector2(b.x, b.z)
					f.look_to(o.head + Vector3.DOWN * 0.3)
					break
		"cook":                                             # where the cooks are
			for o: Cook in main.kitchen.cooks.values():
				print("COOK %d %s %.2f,%.2f head %.2f sits %.1f" % [o.peer, "me" if o.local else "friend", o.place.x, o.place.y, o.head.y, o._sits])
		"untill":                                           # until this second of the clock
			while Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
		"hang":                                             # hang SIZE: such a fish hangs on the line, as if it had just been pulled out
			var r := part.rods[nr]
			r.fish_at = r.line.end
			part.tell("lift", [r.id, main.kitchen.new_id(), int(w[1]), r.line.at[FishLine.N - 1], Vector3.ZERO])
		"giant":                                            # giant X Z YAW LIFE: it lies on the grass there. giant: where it is, who has it
			if w.size() > 4:
				var ground := main.kitchen.floor_at(Vector2(float(w[1]), float(w[2])), -INF)
				var g: Giant = main.kitchen.make("catch_giant", main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, float(w[3])) * Basis(Vector3.BACK, PI / 2), Vector3(float(w[1]), ground + 0.12, float(w[2]))))
				g.fishing = part
				g.set_boss(main.kitchen.me())
				g.make_ends([main.kitchen.new_id(), main.kitchen.new_id()])
				g.life = float(w[4])
			for g in main.kitchen.items:
				if g is Giant:
					print("GIANT at %.2v head %.2v tail %.2v life %.2f boss %d held %s lying %s pulled %.2f stuck %.2f job %s" % [g.global_position, g.ends[0].global_position, g.ends[1].global_position, g.life, g.boss, g.ends.map(func(e: GiantEnd) -> int: return e.cook().peer if e.cook() else 0), g.lying.keys(), g.pulled(), g.stuck, f.job])
		"beside_giant":                                     # beside_giant ALONG FAR UP [FOV]: the camera stands beside it, across from that place of it, and looks at it
			for g in main.kitchen.items:
				if g is Giant:
					var z := Vector3(g.global_basis.z.x, 0, g.global_basis.z.z).normalized()
					var p := g.global_transform * Vector3(0, 0, float(w[1]))
					var from := p + Vector3(-z.z, 0, z.x) * float(w[2]) + Vector3.UP * float(w[3])
					p.y += 0.35
					await super._do("cam %f %f %f %f %f %f %s" % [from.x, from.y, from.z, p.x, p.y, p.z, w[4] if w.size() > 4 else "50"])
					break
		"greedy":                                           # the giant comes for whatever small fish hangs on a line, from close by
			part.shoal.greed = 1.0
			for s in part.shoal.fish:
				if s.size == Shoal.GIANT:
					s.at = Vector2(part.rods[nr].float_at.x - 3.0, part.rods[nr].float_at.z)
					s.mode = Shoal.ROAM
					s.shy = 0.0
		"wake":                                             # wake LIFE: the giant on the grass has so much strength again
			for g in main.kitchen.items:
				if g is Giant:
					g.life = float(w[1])
					g._next = 0.8
		"lively":                                           # for pictures: the giant never gets tired here, and throws nobody off
			get_tree().process_frame.connect(func() -> void:
				for g in main.kitchen.items:
					if g is Giant:
						g.life = 0.6
						g._next = 5.0)
		"see_giant":                                        # see_giant ALONG [FAR SIDE]: stand beside this place of it, metres along it, and look there
			for g in main.kitchen.items:
				if g is Giant:
					var me := main.kitchen.my_cook()
					var z := Vector2(g.global_basis.z.x, g.global_basis.z.z).normalized()
					var p := g.global_transform * Vector3(0, 0, float(w[1]))
					var far := float(w[2]) if w.size() > 2 else 0.9
					me.place = Vector2(p.x, p.z) + Vector2(-z.y, z.x) * far * (float(w[3]) if w.size() > 3 else 1.0)
					await _do("wait 0.15")
					f.look_to(p)
					break
			await _do("wait 0.4")
			print("JOB ", f.job, " ", f.job and f._job.title())
		"bench":                                            # what a frame of the fishing costs here, in thousandths of a second
			var time := func(what: String, n: int, go: Callable) -> void:
				var t0 := Time.get_ticks_usec()
				for i in n:
					go.call()
				print("BENCH %s %.3f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0 / n])
			time.call("pond", 200, func() -> void: part._process(0.016))
			time.call("four rods", 200, func() -> void:
				for r in part.rods:
					r._process(0.016))
			for o in main.kitchen.items:
				if o is Catch:
					time.call(o.kind, 100, func() -> void: o._process(0.016))
			time.call("kitchen", 100, func() -> void: main.kitchen._process(0.016))
			time.call("hands", 100, func() -> void: main.kitchen.flat.frame(0.016))
		"cost":                                             # what the graphics card draws of this view; cost bare: without everything of the fishing part
			var own: Array[Node3D] = [part]
			for o in main.kitchen.items:
				if o.id >= Fishing.FIRST and o.id < Fishing.FIRST + 20 or o is Catch:
					own.append(o)
			for with: bool in [true, false]:
				for n in own:
					n.visible = with
				RenderingServer.render_loop_enabled = true
				for i in 4:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				var v: RID = main.view.view.get_viewport_rid()
				var i := func(what: int, k: int) -> int: return RenderingServer.viewport_get_render_info(v, what, k)
				var seen := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
				var shade := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
				var n := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
				var t := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
				print("COST %s draws %d triangles %d, shadows %d and %d" % ["with fishing" if with else "without", i.call(seen, n), i.call(seen, t), i.call(shade, n), i.call(shade, t)])
			for n in own:
				n.visible = true
		"dbg":
			var r := part.rods[nr]
			print("STEP DBG cook %.2v yaw %.2f rod %.2v tip %.2v fish %.2v over %.2v long %.2f up %.2f side %.2f" % [main.kitchen.my_cook().place, main.kitchen.my_cook().yaw, r.global_position, r.line.at[0], r.line.at[FishLine.N - 1], r.over, r.line.long, f._job._up if f._job and "_up" in f._job else -1.0, f._job._side if f._job and "_side" in f._job else -1.0])
		"pond":
			var out := "POND"
			for r in part.rods:
				out += " rod%d:%d:%d:%s:%.1f,%.1f" % [r.id - Fishing.FIRST, r.state, r.boss, r.bait, r.line.at[11].x, r.line.at[11].z]
			var cs := []
			for o in main.kitchen.items:
				if o is Catch:
					cs.append(" %s#%d:%s:%d:%.1f,%.1f,%.1f" % [o.kind, o.id, o.pail.id if o.pail else "-", o.hue, o.global_position.x, o.global_position.y, o.global_position.z])
			cs.sort()
			out += "".join(cs) + " bowl:%s:%d" % [part.bowl.group, part.bowl.left]
			for s in part.shoal.fish:
				out += " f%d:%.1f,%.1f" % [s.mode, s.at.x, s.at.y]
			print(out)
		"tame":                                             # they are tired
			for o in main.kitchen.items:
				if o is Catch:
					o.life = 0.0
		"tails":
			for o in main.kitchen.items:
				if o is Catch:
					print("TAIL %s at %.2v life %.2f held %d pail %s" % [o.kind, o.global_position, o.life, o.holders.size(), o.pail])
		"fish":
			var t := 0.0
			while t < float(w[1]) and part.rods[nr].bite <= 0.0:
				await get_tree().process_frame
				t += get_process_delta_time()
			print("BITE after %.1f" % t)
		"land":
			var r := part.rods[nr]
			var t := 0.0
			while t < float(w[1]) and r.state == FishingRod.FISH:
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				if fmod(t, 4.0) < dt:
					print("FIGHT %.0f fresh %.2f slip %.2f pull %.2f help %.2f long %.2f far %.2f flat %.2f high %.2f me %.1v fish %.2v tip %.2v under it %.1f" % [t, r.fresh, r.slip, r.pull, r.help, r.line.long, r.fish_at.distance_to(r.tip()), Vector2(r.fish_at.x - r.tip().x, r.fish_at.z - r.tip().z).length(), r.tip().y - part.level, main.kitchen.my_cook().place, r.fish_at, r.tip(), part.water_at(r.tip())])
				if w.size() > 2 and r.fresh < 0.30 and Vector2(r.fish_at.x - r.tip().x, r.fish_at.z - r.tip().z).length() > 1.4:
					f.grip = true                              # only holding on: it comes in by itself
					continue
				if w.size() > 2 and r.fresh < 0.30:      # land S hard: the last pull is a strong one
					f.grip = true
					await _do("drag 0 -0.30 0.3")
					await _do("drag 0 0.55 0.12")
					await _do("wait 0.25")
					print("HARD ", r.state)
					continue
				f.grip = fmod(t, 1.7) < 1.15 and r.slip < 0.6
				if f.grip:
					f.drag.y += dt * 0.7
			f.grip = false
			print("LAND after %.1f state %d fresh %.2f" % [t, r.state, r.fresh])
		"report":
			var r := part.rods[nr]
			print("ROD state %d long %.2f tip %.2v float %.2v bite %.2f fish %d fresh %.2f slip %.2f pull %.2f job %s flat %d" % [r.state, r.line.long, r.line.at[0], r.float_at, r.bite, r.number, r.fresh, r.slip, r.pull, f.job, f.state])
			print("SHOAL ", part.shoal.fish.map(func(s: Shoal.Swimmer) -> String: return "%d:%d(%.1f %.1f)" % [s.size, s.mode, s.at.x, s.at.y]))
		_:
			await super(c)


## every step of the fishing, as this player hears it
var _last := ""


func _said(what: String, a: Array) -> void:
	_last = what
	if not what in ["tug", "nose"]:
		print("STEP %.1f %s %s" % [Time.get_ticks_msec() / 1000.0, what, a])
