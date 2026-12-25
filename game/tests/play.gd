extends Node
## Plays by itself from a small script and takes pictures, so every change can be looked at.
##   godot res://tests/play.tscn -- OUT_DIR "start; on onion; click; shot a"
## Fingers: phone (show the buttons), touch K X Y, slide K X Y S, lift_finger K
## Commands: start, title, wait S, on NAME [S] [x y z] (look at a thing), to X Y Z [S] (look at a place), down, up, click,
##           drag X Y S (movement while a job runs), circle TURNS S, yaw A, pitch A, walk X Y S, sprint 0/1, hop, friend [S], where WORD, go X Z (stand there),
##           shot NAME, cam X Y Z TX TY TZ FOV, mycam, say, only KIND.., bring KIND.., season NAME GRAMS, faces WORD

var main: Main
var out := ""


var _trace: FileAccess
var _film := false
var _frames := 0
var _mark := "-"


func _process(dt: float) -> void:
	_report()
	if _film:
		get_viewport().get_texture().get_image().save_jpg(out.path_join("f%05d.jpg" % _frames), 0.92)
		_frames += 1
	if _trace == null or main.kitchen.my_cook() == null:
		return
	var c := main.kitchen.my_cook()
	var row := [_mark, "%.5f" % dt]
	var body := c.camera.global_transform.affine_inverse()      # as you see it
	for h in c.hands:
		var p: Vector3 = body * h.shown.origin
		var q: Quaternion = (body.basis * h.shown.basis).get_rotation_quaternion()
		row.append_array(["%.5f" % p.x, "%.5f" % p.y, "%.5f" % p.z, "%.5f" % q.x, "%.5f" % q.y, "%.5f" % q.z, "%.5f" % q.w])
	row.append_array(["%.5f" % c.head.x, "%.5f" % c.head.y, "%.5f" % c.head.z, "%.5f" % c.yaw, "%.5f" % c.pitch, "%.4f" % main.kitchen.flat._tip])
	_trace.store_line(" ".join(row))


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = Main.new()
	main.name = "Main"
	_prepare()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false            # only draw when a picture is taken
	for c in a[1].split(";"):
		await _do(c.strip_edges())
	get_tree().quit()


## before it goes into the tree
func _prepare() -> void:
	pass


var _watch := false


func _report() -> void:
	if _watch:
		var f := main.kitchen.flat
		var j: HandJob = f._job
		var cuts := main.kitchen.get_node("Cuts")
		if j and f.hand().held and "_state" in j:
			var e: Array = cuts.edge_of(f.hand().held)
			print("%s st %d high %.4f v %.2f top %.4f stroke %.3f edge %.4f off %.4f slit %s n %d" % [Engine.get_process_frames(), j._state, j._high - 1, j._v, j._top - 1, j._stroke, (f.hand().held.global_transform * (e[0] as Vector3).lerp(e[1], 0.62)).y - 1, j._flat(j._edge() - j._at - j._blade * j._stroke).length(), cuts.slits.values().map(func(x: Object) -> float: return snappedf(x.deep, .01)), main.kitchen.items.size()])


func thing(n: String) -> Item:
	if n.is_valid_int():                                      # by its number: that is the same for all players
		return main.kitchen.thing(int(n))
	var k := int(n.get_slice("#", 1)) if "#" in n else 0
	for it in main.kitchen.items:
		if it.kind == n.get_slice("#", 0):
			if k == 0:
				return it
			k -= 1
	return null


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	var s := Vector2(main.view.view.size)
	match w[0]:
		"start":
			main.start()
		"sum":                                              # one line per device, to compare tables
			var t := ""
			for it in main.kitchen.items:
				t += "%s " % it.global_position.snappedf(0.01)
			var d: Dough = thing("dough")
			var hs := 0.0
			for k in Dough.N:
				hs += d.h[k] * (k % 17)
			print("SUM dough %.4f amount %.7f presses %d r %.4f | %s" % [hs, d.amount(), d.presses, d.radius, t])
			print("WHO ", " ".join(main.kitchen.items.map(func(i: Item) -> String: return "%s:%d:%.1f" % [i.kind, i.boss % 1000, minf(i.quiet, 9.9)])))
		"bench":
			await _bench()
		"look":                                             # look 1: the other picture
			main.view.choose(int(w[1]), false)
		"check":
			main.speed_check()
		"mode":
			print("MODE ", RenderingServer.get_current_rendering_method())
		"print":
			print("T%.1f " % (Time.get_ticks_msec() / 1000.0), w[1], " cooks ", main.kitchen.cooks.keys(), " me ", main.kitchen.me(), " online ", Net.online, " cooking ", main.cooking, " note ", main.hud._note.text, " toast ", main.hud._toast.text)
		"leave":
			main.leave()
		"join":
			main.go(w[1])
		"found":
			print("found ", Net.found, " own ", Net._own())
		"joinfound":
			while Net.found.is_empty():
				await get_tree().process_frame
			main.go(Net.found.keys()[0])
		"joinsign":                                             # types the code of the first kitchen on the pretended internet
			while DirAccess.get_files_at(OS.get_environment("COOKING_SIGNS")).is_empty():
				await get_tree().process_frame
			main.go(DirAccess.get_files_at(OS.get_environment("COOKING_SIGNS"))[0])
		"deaf":                                                 # deaf 1: the internet is cut, without anybody saying goodbye
			Net.far.peer.deaf = w[1] == "1"
		"untilcode":
			while Net.code == "":
				await get_tree().process_frame
		"net":
			print("NET %s hosting %s online %s code %s reaching %s cooks %d here %s note '%s' ways %s" % [w[1], Net.hosting, Net.online, Net.code, Net.reaching, main.kitchen.cooks.size(), main.cooking, main.hud._note.text,
				Net._doors.doors.map(func(d: Doors.Door) -> String: return ("far" if d.far else "near") + str(d.who.size())) if Net._doors else []])
		"until":                                            # until COOKS: wait for that many cooks
			while main.kitchen.cooks.size() != int(w[1]):
				await get_tree().process_frame
		"cut":                                              # the network goes away, as when a phone sleeps
			OS.delay_msec(int(float(w[1]) * 1000.0))
		"touch":                                                # x z strength: rings on the water
			(get_tree().get_first_node_in_group("water") as Water).touched(Vector3(float(w[1]), 0, float(w[2])), float(w[3]))
		"table":                                             # table SPOT: one more table, see Table.SPOTS
			main.kitchen.bring_table(w[1])
		"meal":                                              # meal KIND KIND...: as if somebody got it, for the slate
			main.kitchen.get_node("Slate")._add(PackedStringArray(w.slice(1)))
		"hour":                                             # hour H: the clock is put there
			main.kitchen.get_node("Day").set_to(float(w[1]))
			await get_tree().create_timer(0.25).timeout
		"gate":                                             # gate East|West 0..1: how far it stands open
			for g in main.find_children("Way_" + w[1], "", true, false):
				if g is Gate:
					g.open = float(w[2])
		"clock":                                             # the clock goes; clock now: what it says
			main.kitchen.get_node("Day").running = true
			if w.size() > 1:
				print("CLOCK %.4f %d" % [Day.hour, Day.number])
		"morning":
			main.kitchen.get_node("Day").to_morning()
		"wait":
			await get_tree().create_timer(float(w[1])).timeout
		"on":
			var it := thing(w[1])
			var spot := Vector3(float(w[3]), float(w[4]), float(w[5])) if w.size() > 5 else Vector3(0, 0.02, 0)
			await _look(func() -> Vector3: return it.global_transform * spot, float(w[2]) if w.size() > 2 else 0.3)
		"to":
			var p := Vector3(float(w[1]), float(w[2]), float(w[3]))
			await _look(func() -> Vector3: return p, float(w[4]) if w.size() > 4 else 0.3)
		"click":
			f.grip = true
			for i in 4:
				await get_tree().process_frame
			f.grip = false
			await get_tree().process_frame
		"drag":
			var t := 0.0
			while t < float(w[3]):
				await get_tree().process_frame
				t += get_process_delta_time()
				f.drag += Vector2(float(w[1]), float(w[2])) * get_process_delta_time() / float(w[3])
		"circle":
			var t := 0.0
			while t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var turn := TAU * float(w[1]) / float(w[2])
				f.drag += Vector2.from_angle(turn * t) * 0.13 * turn * get_process_delta_time()
		"down":
			f.grip = true
		"up":
			f.grip = false
		"phone":
			main.hud.touch = true
			main.hud.cooking(main.cooking)
		"finger":                                           # finger NUMBER X Y: it comes down there
			_finger(int(w[1]), Vector2(float(w[2]), float(w[3])), 1)
		"touch_on":                                         # touch_on FINGER NAME x y z
			var on: Vector2 = main.kitchen.my_cook().camera.unproject_position(thing(w[2]).global_transform * Vector3(float(w[3]), float(w[4]), float(w[5])))
			_finger(int(w[1]), on / s, 1)
		"finger_at":                                        # finger_at NUMBER x y z: comes down on this place in the kitchen
			_finger(int(w[1]), main.kitchen.my_cook().camera.unproject_position(Vector3(float(w[2]), float(w[3]), float(w[4]))) / s, 1)
		"slide_at":                                         # slide_at NUMBER x y z S: slides to a place in the kitchen
			var there: Vector2 = main.kitchen.my_cook().camera.unproject_position(Vector3(float(w[2]), float(w[3]), float(w[4]))) / s
			await _do("slide %s %f %f %s" % [w[1], there.x, there.y, w[5]])
		"slide":                                            # slide FINGER X Y S
			var k := int(w[1])
			var from: Vector2 = _fingers[k]
			var to := Vector2(float(w[2]), float(w[3]))
			var t := 0.0
			while t < float(w[4]):
				await get_tree().process_frame
				t += get_process_delta_time()
				_finger(k, from.lerp(to, minf(1.0, t / float(w[4]))), 0)
		"swap":                                             # the other hand leads
			f.swap = true
			await get_tree().process_frame
		"hands":                                            # what is in the right and the left one, who leads, and what pressing would do
			print("HANDS right %s left %s leads %s job %s over %s" % (main.kitchen.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-")
				+ [["right", "left"][f.lead], f.job, f.over.kind if f.over else "-"]))
		"lift_finger":
			_finger(int(w[1]), _fingers[int(w[1])], -1)
		"fov":
			main.kitchen.my_cook().camera.fov = float(w[1])
		"go":
			var me := main.kitchen.my_cook()
			me.place = Vector2(float(w[1]), float(w[2]))
			me.yaw = me.table_yaw()
			f.look = Vector2.ZERO
		"yaw":
			main.kitchen.my_cook().yaw = float(w[1])
		"pitch":
			main.kitchen.my_cook().pitch = float(w[1])
		"turn":                                             # turn RADIANS: the head, a little
			main.kitchen.my_cook().yaw += float(w[1])
		"friend":                                           # friend [S]: look at the other cook
			var o: Cook = main.kitchen.cooks.values().filter(func(x: Cook) -> bool: return not x.local)[0]
			await _look(func() -> Vector3: return o.head + Vector3.DOWN * 0.3, float(w[1]) if w.size() > 1 else 0.3)
		"horse":                                            # horse mouth|back [S]: look at it there; horse say: how it is; at the end `theirs`: the traveler's
			var stable: Stable = main.kitchen.get_node("Stable")
			if w[1] == "bring":                               # horse bring grey: the next traveler comes with this one
				stable.next_look = w[2]
				main.kitchen.get_node("Guests").call_one()
				return
			if w[1] == "home":                                # horse home: its traveler has had enough
				main.kitchen.get_node("Guests").who[stable.visit.who].leave(Paths.way_out())
				return
			var horse: Horse = stable.visit.horse if stable.visit and "theirs" in w else stable.ours
			if w[1] == "say":
				var o := horse.global_transform.affine_inverse()
				var held := f.hand().held
				print("HORSE feels ", horse.feels(), " mouth ", (o * horse.mouth()).snappedf(0.01), " held ", (o * held.global_position).snappedf(0.01) if held else "", " neck ", horse.bones.neck.snappedf(0.01), " low ", snappedf(horse._nose_low, 0.01), " out ", snappedf(horse._nose_out, 0.01), " quiet ", snappedf(horse.quiet, 0.1))
				return
			await _look(func() -> Vector3: return horse.global_transform * horse.bones.carried("head", Vector3(0, 1.42, -1.12)) if w[1] == "mouth" else horse.global_transform * Vector3(0, 1.2, 0), float(w[2]) if w.size() > 2 else 0.3)
		"where":                                            # where WORD: who is where, with what
			var t := "WHERE %s" % w[1]
			for o: Cook in main.kitchen.cooks.values():
				t += " | %s %.2f %.2f air %.2f %s" % ["me" if o.local else "friend", o.place.x, o.place.y, o.air, o.hands[0].held.kind if o.hands[0].held else "-"]
			print(t, " job ", f.job)
		"things":                                           # everything on the tables, and where
			for o in main.kitchen.items:
				if not o.shelved:
					print("THING %d %s %s" % [o.id, o.kind, o.global_position.snappedf(0.01)])
		"sprint":
			f.sprint = w[1] == "1"
		"hop":
			f.hop = true
		"walk":
			f.walk = Vector2(float(w[1]), float(w[2]))
			await get_tree().create_timer(float(w[3])).timeout
			f.walk = Vector2.ZERO
		"cam":
			main.title_cam.fov = float(w[7])
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		"close":                                            # close AROUND UP FAR [left]: looks at a hand from there, in degrees and metres, 0 0 is your own side
			var me := main.kitchen.my_cook()
			var at: Vector3 = me.hands[1 if w.size() > 4 else 0].shown * Vector3(0, 0, 0.02)
			var way := me.facing() * Basis(Vector3.UP, deg_to_rad(float(w[1]))) * Basis(Vector3.RIGHT, -deg_to_rad(float(w[2]))) * Vector3.BACK
			main.title_cam.fov = 40
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(at + way * float(w[3]), at)
		"bare":                                             # nothing but the picture: no dot, no words
			main.hud.visible = false
		"eater":                                            # eater AROUND UP FAR: looks at what the first traveler has in its hands, 0 0 is straight from the front
			for t: Traveler in main.kitchen.get_node("Guests").who.values():
				var at := t.bowl.global_position + Vector3.UP * 0.06 if is_instance_valid(t.bowl) else t.global_position + Vector3.UP * 1.2
				var way := t.global_basis.orthonormalized() * Basis(Vector3.UP, deg_to_rad(float(w[1]))) * Basis(Vector3.RIGHT, -deg_to_rad(float(w[2]))) * Vector3.BACK
				main.title_cam.fov = 40
				main.set_process(false)
				main.title_cam.make_current()
				main.view.use_camera(main.title_cam)
				main.title_cam.look_at_from_position(at + way * float(w[3]), at)
				print("EATER %s has %s, %.2f gone, face %s" % [t.state, t.bowl.kind if is_instance_valid(t.bowl) else "nothing", Ware.eaten(t.bowl) if is_instance_valid(t.bowl) else 0.0, t.face.shown])
				break
		"mycam":
			main.set_process(true)
			main.kitchen.my_cook().camera.make_current()
			main.view.use_camera(main.kitchen.my_cook().camera)
		"hands":                                            # hands NAME (left): the hand of this moment, from the cook's eyes and from both sides
			await HandShots.take(main, out.path_join(w[1] + ".png"), ["eyes", "left", "right"], int(w.size() > 2))
		"shot":
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			RenderingServer.render_loop_enabled = false
		"kebab":                                            # kebab N [S]: N skewers with meat, S seconds on the coals
			var mq: Manqal = main.kitchen.get_node("Manqal")
			for i in int(w[1]):
				var sk: Skewer = main.kitchen.thing(Manqal.FIRST + Manqal.SKEWER + i)
				if sk.shelved:
					mq._lay(sk.id, i, 0.0)
				if sk.meat.bare() or w.size() < 3:
					sk.meat.made(Manqal.first_mix().take(Skewer.FULL), Skewer.FULL)
			if w.size() > 2:
				for n in int(float(w[2]) * 4.0):
					if n % 32 == 31:
						mq.turn(255, 1.0)
						for o: Dictionary in mq.slots:
							o.roll = o.goal
						mq._hold_skewers(0.0)
						mq.irons.seat()
					mq.coals.step(0.1)
					mq.coals.step(0.15)
					mq._cook(0.25)
		"coals":                                            # coals settled|full|empty: the manqal as after ten minutes, or filled but cold
			var co: Coals = main.kitchen.get_node("Manqal").coals
			if w[1] == "empty":
				co.empty()
			else:
				co.settled()
			if w[1] == "full":
				for x in [co.hot, co.ash, co.wild]:
					x.fill(0.0)
		"grill":                                            # grill S TURN: the coals and the meat are S seconds further, turned every TURN seconds
			var mq: Manqal = main.kitchen.get_node("Manqal")
			mq.irons.seat()
			for n in int(float(w[1]) * 4.0):
				if w.size() > 2 and n % int(float(w[2]) * 4.0) == int(float(w[2]) * 4.0) - 1:
					mq.turn(255, 1.0)
					for o: Dictionary in mq.slots:
						o.roll = o.goal
					mq._hold_skewers(0.0)
					mq.irons.seat()
				mq.coals.step(0.1)
				mq.coals.step(0.15)
				mq._cook(0.25)
		"basin":                                            # basin GRAMS [MIXED WORKED]: kebab meat in the wide basin
			var bs: Basin = main.kitchen.thing(Manqal.FIRST + Manqal.BASIN)
			var mx := Manqal.first_mix().take(float(w[1]))
			if w.size() > 3:
				mx.mixed = float(w[2])
				mx.worked = float(w[3])
			bs.fill_with(mx)
		"mince":                                            # mince X Z KIND GRAMS KIND GRAMS ...: a heap that has been chopped a while, on the block
			var bu: Butcher = main.kitchen.get_node("Manqal").butcher
			var pl: Mince = main.kitchen.make("mince", main.kitchen.new_id(), bu.place(Vector2(float(w[1]), float(w[2]))))
			pl.shelve(true)
			for k in range(3, w.size(), 2):
				pl.add(Mix.of(w[k], float(w[k + 1])), Vector2(0.03 * cos(k * 2.0), 0.03 * sin(k * 2.0)))
			for k in 26:
				pl.mound.chop(Vector2(sin(k * 0.6) * 0.04, 0), Vector2(sin(k * 0.9), 2).normalized(), 0.115, 0.05)
				pl.mound.gather(0.22)
			pl.mix.fine = pl.mound.mean()[1]
			pl.mix.mixed = 0.5
			pl.redraw()
		"wraps":                                            # what lies in every bread, and how far it is closed
			var wr: Wraps = main.kitchen.get_node("Manqal").wraps
			for id: int in wr.shuts:
				print("WRAP %d shut %.2f of %.2f, room %.3f x %.3f, in it %s" % [id, wr.shuts[id].now, wr.shuts[id].goal, wr.shuts[id].size.x, wr.shuts[id].size.y, wr.fills[id].things().map(func(x: Item) -> String: return x.kind) if wr.fills.has(id) else []])
		"meat":                                             # meat [WHEN]: one line with all there is of the kebab, to compare players. WHEN: at this second of the clock
			while w.size() > 1 and Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
			print("AT %.1f %s holds %s and %s" % [fmod(Time.get_unix_time_from_system(), 1000.0), f.job, f.hand().held, f.other().held])
			print("MEAT ", JSON.stringify(_meat()))
		"heaps":                                            # every heap of mince, and what is in the basin
			for it in main.kitchen.items:
				if it is Mince or it is Basin:
					print("NOTE %s %d at %s: %.0f g %s mixed %.2f worked %.2f fine %.2f high %.0f mm wide %.0f mm" % [it.kind, it.id, it.global_position.snappedf(0.001), it.mix.grams(), it.mix.parts, it.mix.mixed, it.mix.worked, it.mix.fine, it.mound.peak() * 1e3, it.mound.reach() * 1e3])
		"frames":                                           # frames 1, frames 0: every frame from here to there as jpg (run with --fixed-fps 24)
			_film = w[1] == "1"
			RenderingServer.render_loop_enabled = _film
		"trace":                                            # trace FILE: writes down every frame from here on (hand, left hand, view), for tests/smooth.py
			_trace = FileAccess.open(out.path_join(w[1]), FileAccess.WRITE)
		"mark":
			_mark = w[1]
		"see":
			print("SEE state ", f.state, " job ", f.job, " over ", f.over.kind if f.over else "", " held ", f.hand().held.kind if f.hand().held else "", " cargo ", f.hand().held.cargo.size() if f.hand().held else 0, " done ", f.done, " place ", f._place.origin.snappedf(0.001), f._place_ok)
		"ladle":                                            # out of the big pot and onto the table
			OnTable.ladle(main.kitchen)
		"swing":                                            # how far the big pot hangs out of the middle in metres, and what is in it
			for it in main.kitchen.items:
				if it is Hung:
					print("SWING ", (it.lean * Hung.LONG).snapped(Vector2.ONE * 0.001), " fast ", snappedf(it.speed.length() * Hung.LONG, 0.01), " in it ", main.kitchen.riders(it).map(func(o: Item) -> String: return "%s %s" % [o.kind, (o.global_position - it.global_position).snapped(Vector3.ONE * 0.01)]))
		"open":                                             # open NAME DX DY DZ D X Z: cut it there and lay the piece down at X Z, its cut face up
			var fd: Food = thing(w[1])
			var cu := main.kitchen.get_node("Cuts")
			var n := Vector3(float(w[2]), float(w[3]), float(w[4])).normalized()
			var id := main.kitchen.new_id()
			var pc: Food = cu._split(fd, n, float(w[5]), id, true, 1)
			if pc:
				pc.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC   # laid down, not swept over the table
				pc.freeze = true
				var b := Basis(Quaternion(n, Vector3.UP))
				pc.global_transform = Transform3D(b, Vector3(float(w[6]), 1.035 - pc.lump.along(n).x + pc.mid.dot(n), float(w[7])))
		"cube":                                             # cube NAME STEP X Z: cut all over into cubes of that size, laid out in rows there
			var kn := main.kitchen.get_node("Cuts")
			var bits: Array[Food] = [thing(w[1])]
			for n: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
				for i in 60:
					var cutted := false
					for fo: Food in bits.duplicate():
						var r: Vector2 = fo.lump.along(n)
						if r.y - r.x > float(w[2]) * 1.5:
							var pc: Food = kn._split(fo, n, r.x + float(w[2]), main.kitchen.new_id(), true, 1)
							if pc:
								bits.append(pc)
								cutted = true
					if not cutted:
						break
			for i in bits.size():
				var p := Vector2(float(w[3]) + (i % 5) * 0.045, float(w[4]) + int(i / 5.0) * 0.045)
				var low := 0.0
				for q in bits[i]._pts:
					low = minf(low, q.y)
				bits[i].global_transform = Transform3D(Basis(), Vector3(p.x, main.kitchen.top_at(p) - low + 0.001, p.y))
				bits[i].reset_physics_interpolation()
			print("cube: %d pieces" % bits.size())
		"spear":                                            # spear N KIND KIND ...: loose pieces of these foods, one of each in turn, on to skewer N until it is full
			var sk: Skewer = main.kitchen.thing(Manqal.FIRST + Manqal.SKEWER + int(w[1]))
			if sk.shelved:
				main.kitchen.get_node("Manqal")._lay(sk.id, int(w[1]), 0.0)
			var none := 0
			for i in 60:
				var kind: String = w[2 + i % (w.size() - 2)]
				none += 1
				for it in main.kitchen.items:
					if it.kind == kind and it is Food and it.inside == null and it.carrier == null and not it.shelved and it.holders.is_empty() and main.kitchen.get_node("Manqal").irons.thread(sk, it):
						none = 0
						break
				if none > w.size():
					break
		"give":                                             # give KIND X Z [YAW]: a new one lies down there
			var at := Vector2(float(w[2]), float(w[3]))
			var g := main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[4]) if w.size() > 4 else 0.0)), Vector3(at.x, main.kitchen.top_at(at) + 0.036, at.y)))
			g.home = g.global_transform
		"gone":                                             # gone NAME: away with it
			main.kitchen.vanish(thing(w[1]))
		"done":                                             # done NAME 0..2: how well cooked it is and all that was cut off it
			var root: int = thing(w[1]).root
			for it in main.kitchen.items:
				if it is Food and it.root == root:
					main.kitchen.get_node("Liquids")._given[it.id] = minf(float(w[2]), 1.0)
					it.set_cooked(float(w[2]))
		"only":                                             # only KIND ...: exactly these ingredients on the cart. bring KIND ...: these too
			(main.kitchen.get_node("Pantry") as Pantry).only(Array(w.slice(1)))
		"bring":
			(main.kitchen.get_node("Pantry") as Pantry).bring(Array(w.slice(1)))
		"fill":                                             # fill NAME WHAT=ML ...: a hot soup of that in it, ~salt=GRAMS too
			var soups: Liquids = main.kitchen.get_node("Liquids")
			var what := {}
			for q in w.slice(2):
				what[q.get_slice("=", 0)] = float(q.get_slice("=", 1))
			var b := Brew.new(what, 90.0)
			soups.brews[thing(w[1]).id] = b
			if soups.flows.has(thing(w[1]).id):
				soups.flows[thing(w[1]).id].begin(b.colour())
		"season":                                           # season NAME GRAMS: salt into it
			(main.kitchen.get_node("Liquids") as Liquids).season(thing(w[1]), {"~salt": float(w[2])})
		"faces":                                            # what the tasting spoon and the friends' hoods show, and what the pantry has
			var tasting := Tasting.at(main.kitchen)
			print("FACES %s spoon %s hoods %s pantry %s" % [w[1], tasting._spoons.values().map(func(x: Dictionary) -> String: return x.word + ":" + "+".join(x.pictures) if x.left > 0.0 else "-"),
				tasting._hoods.values().map(func(x: Dictionary) -> String: return x.face.shown if x.face.shown else "-"), ",".join((main.kitchen.get_node("Pantry") as Pantry)._here)])
		"brew":                                             # brew NAME DEGREES KIND ML KIND ML ...: this is in it now
			var what := {}
			for i in range(3, w.size() - 1, 2):
				what[w[i]] = float(w[i + 1])
			main.kitchen.get_node("Liquids").brews[thing(w[1]).id] = Brew.new(what, float(w[2]))
		"lay":                                              # lay NAME X Y Z: it stands there now
			var it := thing(w[1])
			it.empty_out()
			it.global_transform = Transform3D(Basis(it.global_basis.get_rotation_quaternion()), Vector3(float(w[2]), float(w[3]), float(w[4])))
			it.reset_physics_interpolation()
		"guest":                                            # guest [KIND]: a traveler comes; nobody else does
			main.kitchen.get_node("Guests").coming = false
			main.kitchen.get_node("Guests").next_kind = w[1] if w.size() > 1 else ""
			main.kitchen.get_node("Guests").call_one()
		"guests":                                           # where they are and what they do
			for t: Traveler in main.kitchen.get_node("Guests").who.values():
				print("GUEST ", t.state, " ", t.global_position.snappedf(0.01), " face ", t.face.shown)
		"tea":                                              # what is steeping, and what is in every vessel of the tea corner
			var l: Liquids = main.kitchen.get_node("Liquids")
			var t: Node = main.kitchen.get_node("Tea")
			print("TEA steeps ", t.steeps, " sugar ", t.sugar)
			for it in main.kitchen.items:
				if it.kind in ["quri", "kettle", "glass"] and l.brews[it.id].amount() > 0.5:
					var b: Brew = l.brews[it.id]
					print("   %s %.1f degrees %s %s" % [it.kind, b.heat, b.parts, b.melted])
		"watch":
			_watch = not _watch
		"pieces":                                           # how every piece of a food lies: place, size, how far it has tipped over
			for it in main.kitchen.items:
				if it is Food and it.root == thing(w[1]).root:
					var ax: Vector3 = it.global_basis * (Vector3.UP if it.traits.axis == 1 else Vector3.BACK)
					print("PIECE %d at %s size %.1f x %.1f x %.1f mm tipped %.0f" % [it.id, it.global_position.snappedf(0.001), it._half.x * 2000, it._half.y * 2000, it._half.z * 2000, rad_to_deg(asin(clampf(absf(ax.y), 0, 1)))])
		"foods":                                            # one line per piece of food, to compare tables
			main.kitchen.get_node("Cuts").mincer.finish()
			for it in main.kitchen.items:
				if it is Food:
					var on: Item = null if it.afloat else it.inside if it.inside else it.carrier
					var pot := main.kitchen.vessel_at(it.global_position, it) if on == null else null
					print("FOOD %d %s cuts %d corners %d mm3 %d at %.3f %.3f %.3f on %d in %d chips %d %d" % [it.id, it.kind, it.cuts, it.lump.p.size(), roundi(it.volume() * 1e9), it.global_position.x, it.global_position.y, it.global_position.z, on.id if on else -1, pot.id if pot else -1, it.dice.chips.size() if it.dice else 1, roundi(it.dice.hearts().size() + 1e4 * it.dice.lead.reduce(func(sum: float, t: Transform3D) -> float: return sum + absf(t.origin.x) + absf(t.origin.z), 0.0)) if it.dice else 0])
		"opens":                                            # opens NAME KIND: from now on it can become that, as a carp can become an opened one
			var o: Food = thing(w[1])
			o.traits = o.traits.duplicate()
			o.traits.back = {line = PackedVector3Array([Vector3(0, 0.05, -0.1), Vector3(0, 0.05, 0.1)]), deep = 0.02, opens = w[2]}
		"becomes":                                           # becomes NAME: and now it does
			print("TURN ", main.kitchen.get_node("Cuts").turn_into(thing(w[1]), thing(w[1]).traits.back.opens))
		"film":                                             # from here on every frame is drawn: for --write-movie
			RenderingServer.render_loop_enabled = true
			print("FILM from picture ", Engine.get_process_frames())
		"known":                                            # known WORD...: this player has seen the pictures of these movements often enough
			for what in w.slice(1):
				main.hud._hinted[what] = 99.0
		"cutting":                                          # where the knife is in its work
			var j: HandJob = f._job if f._job and "_top" in f._job else null
			var cuts := main.kitchen.get_node("Cuts")
			var e: Array = cuts.edge_of(f.hand().held) if f.hand().held else [Vector3.ZERO]
			print("CUT state ", j._state if j else -1, " high ", snappedf(j._high, .0001) if j else 0, " top ", snappedf(j._top, .0001) if j else 0, " floor ", snappedf(j._floor, .0001) if j else 0,
				" edge ", (f.hand().held.global_transform * e[0]).snappedf(.0001) if f.hand().held else 0, " slits ", cuts.slits.values().map(func(x: Object) -> float: return snappedf(x.deep, .01)), " skid ", cuts._skid.keys(), " things ", main.kitchen.items.size())
		"cuts":                                             # from here on: one line for every cut
			main.kitchen.get_node("Cuts").through.connect(func(a: Food, b: Food) -> void:
				var j: HandJob = f._job
				var n: Vector3 = j._blade.cross(Vector3.UP) if j and "_blade" in j else Vector3.LEFT
				print("CUTS frame %d %s %d: %.0f mm, new %d: %.0f mm at %.3f %.3f" % [Engine.get_process_frames(), a.kind, a.id, (a.span(n).y - a.span(n).x) * 1000, b.id, (b.span(n).y - b.span(n).x) * 1000, b.global_position.x, b.global_position.z]))
		"say":
			for it in main.kitchen.items:
				print(it.id, " ", it.kind, " ", it.global_position.snappedf(0.001), " up ", snappedf(it.global_basis.y.y, 0.01), " v ", snappedf(it.linear_velocity.length(), 0.01), " held ", it.holders.size(), " boss ", it.boss)
			print("cook ", main.kitchen.cooks.keys(), " state ", f.state if f else -1, " fps ", Engine.get_frames_per_second())


## what the busy pieces of script cost, in thousandths of a second. A slow phone needs about 6 to 10 times as long
func _bench() -> void:
	var k := main.kitchen
	var d: Dough = thing("dough")
	var c := k.my_cook()
	var h := c.hands[0]
	h.aim = Transform3D(Basis(Vector3.UP, PI), d.global_position + Vector3(0, 0.045, 0))
	var pts := h.press_points()
	var out := {}
	var time := func(what: String, times: int, f: Callable) -> void:
		var t := Time.get_ticks_usec()
		for i in times:
			f.call()
		out[what] = snappedf((Time.get_ticks_usec() - t) / 1000.0 / times, 0.001)
	time.call("dough press", 30, func() -> void: d.feel(pts))
	time.call("dough settle", 30, func() -> void: d._level(0.03))
	time.call("dough draw", 30, func() -> void: d._draw())
	time.call("dough marks", 30, func() -> void: d._calm = 5; d._fade_marks())
	time.call("dough top_at", 30, func() -> void: d.top_at(d.global_position))
	time.call("hand frame", 100, func() -> void: h.show_frame(0.016, true))
	time.call("fingers wrap", 30, func() -> void: h.fingers.wrap(k.items[5].shapes(), h.grip))
	time.call("flat frame", 60, func() -> void: main.kitchen.flat.frame(0.016))
	time.call("kitchen frame", 60, func() -> void: k._process(0.016))
	time.call("riders", 60, func() -> void: k.riders(k.items[5]))
	print("BENCH ", out)
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for v in [main.view.view, get_viewport()]:
		var r: RID = v.get_viewport_rid()
		print("DRAWS ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow draws ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	print("MEMORY textures ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " MB, buffers ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, " MB")


var _fingers := {}


func _finger(k: int, p: Vector2, what: int) -> void:
	var size := Vector2(get_window().size)
	var was: Vector2 = _fingers.get(k, p)
	_fingers[k] = p
	if what == 0:
		var d := InputEventScreenDrag.new()
		d.index = k
		d.position = p * size
		d.relative = (p - was) * size
		Input.parse_input_event(d)
	else:
		var t := InputEventScreenTouch.new()
		t.index = k
		t.position = p * size
		t.pressed = what > 0
		Input.parse_input_event(t)


## turns the head smoothly until it looks at a place, following it if it moves
func _look(at: Callable, secs: float) -> void:
	var f := main.kitchen.flat
	var c := main.kitchen.my_cook()
	var yaw := c.yaw
	var pitch := c.pitch
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.look_to(at.call())
		var e := smoothstep(0.0, 1.0, minf(1.0, t / secs))
		c.yaw = lerp_angle(yaw, c.yaw, e)
		c.pitch = lerpf(pitch, c.pitch, e)


## all there is of the kebab in numbers
func _meat() -> Dictionary:
	var mq: Manqal = main.kitchen.get_node("Manqal")
	var sums := func(m: Meat) -> Dictionary:
		var shape := 0.0
		for i in m.a.size():
			shape += m.a[i] * 1e4 * (i % 17)
		var brown := 0.0
		for b in m.brown:
			brown += b / m.brown.size()
		var done := 0.0
		for b in m.done:
			done += b / m.done.size()
		return {grams = m.grams(), shape = shape, brown = brown, done = done, squeezed = m.squeezes, salt = m.mix.parts.get("~salt", 0.0)}
	var out := {}
	for it in main.kitchen.items:
		if it is Skewer:
			out["skewer %d" % it.id] = sums.call(it.meat) if not it.meat.bare() else {}
			out["skewer %d" % it.id].merge({slot = mq.slot_of(it.id), pieces = (it as Skewer).pieces.things().size()})
		elif it is Kebab:
			out["kebab %d" % it.id] = sums.call(it.meat)
			out["kebab %d" % it.id].dust = mq.dusting.on.get(it.id, [0, 0.0])[1]
			out["kebab %d" % it.id].inside = it.inside.id if it.inside else -1
		elif it is Mince or it is Basin:
			out["%s %d" % [it.kind, it.id]] = {grams = it.mix.grams(), mixed = it.mix.mixed, worked = it.mix.worked, fine = it.mix.fine, high = it.mound.peak() * 100.0, wide = it.mound.reach() * 100.0}
		elif Wraps.is_bread(it) and mq.wraps.shuts.has(it.id):
			var fill := mq.wraps.fill_of(it)
			out["bread %d" % it.id] = {shut = mq.wraps.shuts[it.id].goal, holds = fill.things().size() if fill else 0, x = it.global_position.x, z = it.global_position.z}
	var hot := 0.0
	for x in mq.coals.hot:
		hot += x / mq.coals.hot.size()
	out.coals = {hot = hot}
	return out
