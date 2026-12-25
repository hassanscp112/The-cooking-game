extends Node
## Plays travelers in the running game and keeps pictures of it.
##   godot --fixed-fps 30 --path game res://travelers/tests/film.tscn -- OUT_DIR EVERY "come; until waiting; soup 0.5; wait 4" [cam X Y Z TX TY TZ FOV]
## EVERY: one picture for so many frames (0: only `shot NAME`). Without cam it is seen through the cook's eyes.
## come [N]        N travelers come          until STATE     waits for the first one to get there
## soup HEAT [..]  a bowl on the counter: heat, salt, burnt          food        a bowl with an onion and a walnut
## thing KIND [X Z] glass, tray, plate, skewer or something real like loaf_1, on the counter       tray [N]  a cook brings N glasses over
## serve [HEAT N]  with `orders`: everybody who waits, or N of them, gets a soup beside its slip       alone   nobody else sets off by itself
## wish KEY KEY ...   the first child wants that, the second that (evening/kids.gd)
## home            all of them go home now           bare            no paper beside the hand
## all STATE [SEC] waits until every one of them is there
## judge FACE EATS COINS [minds]   somebody takes orders and says how the food is: judge salty half 3 (eats: spits, half, all, bounce)
## gifts YAW KIND ID ...   they stand in a row, each with that bundle from evening/worth.gd on its back
## rice [GRAMS KIND]   cooked rice on a real plate, on the counter
## fish [DONE BROWN]   a grilled carp on the big tray by the fire, when game/seafood/ is here
## brings ID       somebody comes with that bundle from evening/worth.gd on its back
## scene NAME / cut   from here to there it is drawn: for films made with --write-movie
## near X Z FAR    waits until the first one is that near to it
## why             says what the travelers think of the big tray
## orders          the game's own slips, judging and coins
## late            whoever waits falls asleep now
## bring [KIND LEFT]  the cook holds the bowl out to it, or a glass, loaf_1, ..., in the right hand (0) or the left (1)                   say FACE    only the face
## who NAME        the next ones look like this        seat / counter   one more, already on its seat, or two steps from the counter
## row X Z GAP YAW NAME ...   these stand side by side   arc R FROM TO NAME ...   or round the fire     each FACE FACE ...   and one after the other says this
## visor           the first one's loose visor falls shut
## hour H          the clock is put there
## quiet           no fire, no wind: for listening to the rest (record with --write-movie OUT.avi)
## grey HIGH BROAD  the next ones are plain figures of this size, 1 1 is the first traveler's
## self / follow DX DY DZ HIGH FOV   a camera at the first traveler, turned with it, or going along
## go X Z YAW PITCH / cam ... / mycam         shot NAME              fps         how long a frame takes

var main: Main
var g: Guests
var out := ""
var every := 0
var n := 0
var running := false
var dish := {}


class NoDrops:
	func drop(_at: Vector3, _v: Vector3, _size: float, _c: Color) -> void: pass
	func splash(_at: Vector3, _c: Color, _strong: float, _wide := 0.0, _small := 1.0) -> void: pass


class StandInSoup extends Node:                     # until the real soup is here
	var dish := {}
	var brews := {}
	var drops := NoDrops.new()
	func taste(b: Item) -> Dictionary: return dish.get(b.id, {}) if dish.get(b.id, {}).get("amount", 0.0) > 0.03 else {}
	func drink(b: Item, part: float) -> void:
		if dish.has(b.id): dish[b.id].amount = maxf(0.0, dish[b.id].amount - part)


var soup := StandInSoup.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	every = int(a[1])
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	main.start()
	g = main.kitchen.get_node_or_null("Guests")
	if g == null:
		g = Guests.new()
		g.name = "Guests"
		g.kitchen = main.kitchen
		main.kitchen.add_child(g)
		main.kitchen.parts.append(g)
	if main.kitchen.get_node_or_null("Liquids") == null:
		soup.name = "Liquids"
		main.kitchen.add_child(soup)
	main.hud.visible = false
	for i in 20:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = OS.has_feature("movie")
	g.next_kids = []
	running = true
	if a.size() > 3:
		await _do(a[3])
	for c in a[2].split(";"):
		await _do(c.strip_edges())
	running = false
	print("FILM ", n, " frames")
	get_tree().quit()


func first() -> Traveler:
	return g.who.values()[0] if g.who else null


func _bowl(i := 0) -> Item:
	for it in main.kitchen.items:
		if it.kind == "bowl":
			if i == 0:
				return it
			i -= 1
	return null


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var me := main.kitchen.my_cook()
	match w[0]:
		"come":
			for i in int(w[1]) if w.size() > 1 else 1:
				g.call_one()
				await get_tree().create_timer(1.7).timeout
		"who":                                          # who NAME: the next ones are of this kind (see figure.gd); alone: whoever
			g.next_kind = w[1] if w.size() > 1 else ""
		"kids":                                         # kids KIND ...: the next one brings these children along; alone: nobody
			g.next_kids = Array(w.slice(1))
		"family":                                       # family sits / orders: the next ones, all on the log, or two steps from the counter
			var k := g.call_one()
			await get_tree().process_frame
			for t: Traveler in g.family(g.who[k]):
				t.new_run()
				if w[1] == "sits":
					t.laid = true
					t.skip_to(t.spot, t.yaw, true, "")
					t.wait_here()
				else:
					t.stand_at(Vector3(0.6 - 0.5 * float(t is Little), 0, 3.2), 0.0)
					g._arrive(t.number, [])
		"child":                                        # child KIND: the first child fetches that from the counter (a bowl, a glass, loaf_1)
			for t: Traveler in g.who.values():
				if t is Little:
					var it := _bowl() if w.size() < 2 or w[1] == "bowl" else main.kitchen.items.filter(func(o: Item) -> bool: return o.kind == w[1])[0] as Item
					g._meals[t.number] = {bowl = it.id}
					g._all(g._fetch, [t.number, it.id])
					break
		"full":                                         # full N: so many sit there already, whoever they are
			for i in int(w[1]):
				var k := g.call_one()
				await get_tree().process_frame
				if k > 0:
					var t: Traveler = g.who[k]
					t.new_run()
					t.laid = true
					t.skip_to(t.spot, t.yaw, true, "")
					t.wait_here()
		"waited":                                       # waited SECONDS: all of them, so long already
			for t: Traveler in g.who.values():
				t.waited = float(w[1])
		"visor":                                        # the first one's loose visor falls
			first()._visor_falls(first().new_run())
		"quiet":                                        # without fire and wind, to hear the rest
			for key: String in ["fire", "wind"]:
				Sfx._kept.erase(key)
				if Sfx._going.has(key):
					Sfx._going[key].p.stop()
		"grey":                                         # grey HIGH BROAD: the next ones are plain and of this size
			g.figure = StandIn.build.bind(float(w[1]), float(w[2]))
		"seat", "counter":                              # without the walk: already on its seat, or two steps from the counter
			var k := g.call_one()
			await get_tree().process_frame
			var t: Traveler = g.who[k]
			t.new_run()
			if w[0] == "seat":
				t.skip_to(t.spot, t.yaw, true, "")
				t.wait_here()
			else:
				t.stand_at(Vector3(0.6, 0, 1.75), 0.0)
				t.visible = true
				t.state = "waiting"
		"arc":                                          # arc R FROM TO NAME ...: they stand round the fire, on the far side
			for i in w.size() - 4:
				var a := deg_to_rad(lerpf(float(w[2]), float(w[3]), i / maxf(w.size() - 5, 1.0)))
				var at := Clearing.FIRE + Vector3(sin(a), 0, cos(a)) * float(w[1])
				await _do("row %f %f 0 %f %s" % [at.x, at.z, rad_to_deg(a) * 0.6, w[i + 4]])
		"row":                                          # row X Z GAP YAW NAME ...: these stand side by side there
			for i in w.size() - 5:
				var k := g._next
				g._next += 1
				g._all(g._come, [k, i % g.seats.size(), w[i + 5], ""])
				await get_tree().process_frame
				var t: Traveler = g.who[k]
				t.new_run()
				t.stand_at(Vector3(float(w[1]) + (i - (w.size() - 6) * 0.5) * float(w[3]), 0, float(w[2])), deg_to_rad(float(w[4])))
				t.visible = true
				t.state = "waiting"
		"each":                                         # each FACE FACE ...: what every one of them says
			for i in mini(w.size() - 1, g.who.size()):
				var t: Traveler = g.who.values()[i]
				t.face.say(w[i + 1])
		"until":
			var t := 0.0
			while first() and first().state != w[1] and t < 60.0:
				await get_tree().process_frame
				t += get_process_delta_time()
			print("%5.1f s  %s" % [n / 30.0, first().state if first() else "nobody"])
		"empty":
			while g.who:
				await get_tree().process_frame
		"face":                                         # waits until the face is there
			var t := 0.0
			while first() and first().face.shown == "" and t < 30.0:
				await get_tree().process_frame
				t += get_process_delta_time()
		"wait":
			await get_tree().create_timer(float(w[1])).timeout
		"soup", "food":
			var b := _bowl()
			b.global_transform = Transform3D(Basis(), Vector3(0.30, 1.003, 0.47))
			b.reset_physics_interpolation()
			var real: Node = main.kitchen.get_node_or_null("Liquids")
			if w[0] == "soup" and real != soup:
				var room := Hollow.of(b).room
				real.brews[b.id] = Brew.new({"broth": room * 0.40, "onion": room * 0.14, "carrot": room * 0.10, "beef": room * 0.10, "~salt": room * 0.74 * 0.009 * (1000.0 if room < 1.0 else 1.0)}, 20.0 + 80.0 * float(w[1]))
				print("salt ", real.brews[b.id].parts, "  ", main.kitchen.get_node("Evening").judge(first().number, b) if main.kitchen.has_node("Evening") else "")
				print("REAL ", real.taste(b))
			elif w[0] == "soup":
				soup.dish[b.id] = {amount = 0.8, heat = float(w[1]), salt = float(w[2]) if w.size() > 2 else 0.0, burnt = float(w[3]) if w.size() > 3 else 0.0, parts = {broth = 0.7, onion = 0.2}}
			else:
				for it in main.kitchen.items:
					if it.kind == "onion":
						it.global_transform = Transform3D(Basis(), Vector3(0.30, 1.03, 0.47))
						it.reset_physics_interpolation()
						break
		"thing":
			var at := Vector3(float(w[2]) if w.size() > 2 else 0.30, 1.008, float(w[3]) if w.size() > 3 else 0.47)
			var real := main.kitchen.items.filter(func(it: Item) -> bool: return it.kind == w[1])
			if real:
				real[0].global_transform = Transform3D(Basis(), at)
				real[0].reset_physics_interpolation()
				_tea(real[0])
			else:
				_tea(Stand.add(main.kitchen, w[1], at))
		"rice":                                         # rice [GRAMS KIND]: cooked rice on a real plate, on the counter
			var kind := w[2] if w.size() > 2 else "plate"
			await _do("thing " + kind)
			var on: Item = main.kitchen.items.filter(func(it: Item) -> bool: return it.kind == kind)[0]
			Grains.at(main.kitchen)._arrive(on.id, Lot.handful({rice = float(w[1]) if w.size() > 1 else 90.0}, {drunk = 1.5 * float(w[1] if w.size() > 1 else "90"), done = 1.0, starch = 0.15, loose = 0.8, heat = 70.0}), Vector2.ZERO, 0.05)
		"tray":
			var tray := _some("tray", Vector3(0.0, 1.003, -0.30))
			var glasses := main.kitchen.items.filter(func(it: Item) -> bool: return it.kind == "glass")
			for i in (int(w[1]) if w.size() > 1 else 6):
				var it: Item = glasses[i] if i < glasses.size() else Stand.add(main.kitchen, "glass", tray.global_position + Vector3(cos(TAU * i / 6.0) * 0.11, 0.022, sin(TAU * i / 6.0) * 0.11))
				_tea(it)
			await get_tree().create_timer(0.3).timeout
			for t: Traveler in g.who.values():
				await _carry_over(tray, t)
		"judge":
			_till().says = {face = w[1], eats = w[2], coins = int(w[3]), line = "", why = w[4] if w.size() > 4 else ""}
		"gift":                                         # gift [WIDE HIGH DEEP]: somebody brings something big on its back
			var e := _till()
			if w.size() > 3:
				e.size = Vector3(float(w[1]), float(w[2]), float(w[3]))
			g.call_one("bundle %d" % g._next)
		"loaded":                                       # loaded YAW: all who carry something stand in a row with it on their backs
			var e := _till()
			var x := -2.6
			for one in Figure.travelers():
				if Figure.of(one, "carries"):
					var t := g._new(900 + g.who.size(), 0, one)
					t.stand_at(Vector3(x, 0, 2.0), float(w[1]))
					t.carry(e.bundle(one), e.bundle_place.bind(one))
					t.lean = Vector3(0.40, 0, 0)
					t.state = "bringing"
					x += 0.95
		"brings":                                       # brings ID: somebody comes with that bundle from evening/worth.gd on its back
			main.kitchen.get_node("Evening").gifts.bring(0, w[1])
			g.call_one(w[1])
		"scene":                                        # scene NAME / cut: for a film with --write-movie; what lies between two scenes isn't drawn
			RenderingServer.render_loop_enabled = true
			print("SCENE %s %d" % [w[1], Engine.get_process_frames()])
		"near":                                         # near X Z FAR: waits until the first one is that near
			while first() and Vector2(first().global_position.x - float(w[1]), first().global_position.z - float(w[2])).length() > float(w[3]):
				await get_tree().process_frame
		"cut":
			print("CUT %d" % Engine.get_process_frames())
			await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
		"fish":                                         # fish [DONE BROWN]: a grilled carp lies on the big tray (game/seafood/)
			(load("res://travelers/tests/things.gd") as GDScript).grilled(main.kitchen, float(w[1]) if w.size() > 1 else 1.0, float(w[2]) if w.size() > 2 else 0.5)
		"why":                                          # why does nobody come to the big tray?
			for it in main.kitchen.items:
				if Feast.is_for(it):
					var f: Variant = Feast.food(main.kitchen, it)
					print("TRAY at %s quiet %.1f held %s up %.2f food %s left %s raw %s alone %.1f place %s" % [it.global_position, it.quiet, it.holders.size(), it.global_basis.y.y, f, f.left() if f else -1.0,
							Dish.of(main.kitchen, it).get("raw", "?"), g._clock - float(g._alone.get(it.id, g._clock)), Feast.place(main.kitchen, it, [])])
		"gifts":                                        # gifts YAW KIND LOOK_ID ...: the real bundles of game/evening/, one on each back
			var e := main.kitchen.get_node("Evening")
			e.set_process(false)
			e.gifts.set_process(false)
			for i in range(2, w.size() - 1, 2):
				var t := g._new(900 + g.who.size(), 0, w[i])
				var at := Vector2(-2.2 + 0.55 * (i - 2), 9.0)
				t.stand_at(Vector3(at.x, Clearing.high(at), at.y), float(w[1]))
				e.gifts.slots[0] = {id = w[i + 1], paid = 0, how = "comes", by = "", late = 0.0}
				e.gifts._show(0)
				var n: Node3D = e.gifts._shown[0].node
				t.carry(n, func() -> Transform3D: return Transform3D())
				t.lean = Vector3(0.40, 0, 0)
				t.state = "bringing"
		"wish":
			var e: Evening = main.kitchen.get_node("Evening")
			var of := g.who.values().filter(func(o: Traveler) -> bool: return o is Little)
			for i in w.size() - 1:
				var one: Dictionary = Kids.ALL[w[i + 1]]
				e._slip(of[i].number, one.get("say", ""), of[i].kind, e.slips[of[i].number].spot, "", one.get("draws", ""))
				e.slips[of[i].number].want = one.want
		"home":
			for t: Traveler in g.who.values():
				t.leave(Paths.way_out())
		"bare":
			main.kitchen.get_node("Evening").papers.hidden = true
		"alone":
			g.crowd.on = false
		"all":
			var t := 0.0
			while not g.who.values().all(func(o: Traveler) -> bool: return o.state == w[1]) and t < (float(w[2]) if w.size() > 2 else 60.0):
				await get_tree().process_frame
				t += get_process_delta_time()
			print("%5.1f s  all %s: %s" % [n / 30.0, w[1], g.who.values().map(func(o: Traveler) -> String: return o.kind + " " + o.state)])
		"serve":
			var e: Evening = main.kitchen.get_node("Evening")
			var left := int(w[2]) if w.size() > 2 else 99
			for m: int in e.slips.keys():
				if left > 0 and g.who.has(m) and g.who[m].state == "waiting" and not e.slips[m].has("eats"):
					print("%s asks: %s  %s" % [g.who[m].kind, e.slips[m].say, e.slips[m].get("want", {})])
					left -= 1
					var b := _bowl()
					await _do("soup " + (w[1] if w.size() > 1 else "0.5"))
					main.kitchen.items.erase(b)                          # the next one gets the next bowl
					main.kitchen.items.append(b)
					b.global_transform = Transform3D(Basis(), Vector3(Evening.SPOTS[e.slips[m].spot], 1.003, Evening.SERVE_Z - 0.10))
					b.reset_physics_interpolation()
		"orders":                                       # the real thing: slips, judging and coins of game/evening/
			main.kitchen.get_node("Evening").on = true
		"low":                                          # the wood in the camp fire is almost gone
			var f := main.kitchen.get_node("Fire")
			f.camp.wood.clear()
			f.camp.flame = 0.3
			g._fire_wait = 0.0
		"late":                                         # they have waited long enough to fall asleep
			for t: Traveler in g.who.values():
				t.waited = 999.0
		"bring":
			var it := _bowl() if w.size() < 2 else _some(w[1], Vector3(0.30, 1.008, 0.0))
			_tea(it)
			await _carry_over(it, first(), int(w[2]) if w.size() > 2 else 0)
		"say":
			for t: Traveler in g.who.values():
				t.face.say(w[1] if w.size() > 1 else "")
		"go":
			me.place = Vector2(float(w[1]), float(w[2]))
			me.yaw = float(w[3])
			me.pitch = float(w[4])
		"cam":
			_with = Vector3.ZERO
			main.set_process(false)
			main.title_cam.fov = float(w[7])
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		"bright":                                       # to judge movement, not the look
			var e: Environment = (main.world.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
			main.world.find_children("*", "WorldEnvironment", true, false)[0].get_parent().clear_air()
			e.ambient_light_energy = 3.0
			e.ambient_light_color = Color.WHITE
			e.fog_enabled = false
		"follow":                                       # follow DX DY DZ HIGH FOV: a camera that goes along, seen from the traveler's side
			main.set_process(false)
			main.title_cam.fov = float(w[5])
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			_with = Vector3(float(w[1]), float(w[2]), float(w[3]))
			_with_high = float(w[4])
		"self":                                         # self DX DY DZ HIGH FOV: the same, but still, and turned with the traveler (-Z is before it)
			await _do("follow " + " ".join(w.slice(1)))
			var t := first()
			main.title_cam.look_at_from_position(t.global_transform * _with, t.global_transform * Vector3(0, _with_high, 0))
			_with = Vector3.ZERO
		"mycam":
			_with = Vector3.ZERO
			me.camera.make_current()
			main.view.use_camera(me.camera)
		"look":
			main.view.choose(int(w[1]), false)
		"hour":                                             # the clock is put there
			main.kitchen.get_node("Day").set_to(float(w[1]))
			await get_tree().create_timer(0.3).timeout
		"shot":
			_keep("%s/%s.png" % [out, w[1]])
		"draws":                                        # draws WORD: what the graphics card has to do for this picture
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var of := func(kind: int, info: int) -> int: return RenderingServer.viewport_get_render_info(main.view.view.get_viewport_rid(), kind, info)
			var shade := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
			var many := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
			var tris := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
			print("DRAWS %s: %d travelers, %d draws, %d triangles, for the shades %d and %d" % [w[1] if w.size() > 1 else "", g.who.size(), of.call(0, many), of.call(0, tris), of.call(shade, many), of.call(shade, tris)])
		"lod":                                          # lod X: how soon the figures get simpler; 1 is the usual
			for t: Traveler in g.who.values():
				for m: MeshInstance3D in t.puppet.bones.find_children("*", "MeshInstance3D", true, false):
					m.lod_bias = float(w[1])
		"cost":
			var from := Time.get_ticks_usec()
			for i in 200:
				for t: Traveler in g.who.values():
					t.frame(1.0 / 60.0)
			print("COST ", g.who.size(), " travelers: ", (Time.get_ticks_usec() - from) / 200000.0, " ms a frame")


const Stand := preload("res://travelers/tests/things.gd")


func _some(kind: String, at: Vector3) -> Item:
	for it in main.kitchen.items:
		if it.kind == kind:
			return it
	return Stand.add(main.kitchen, kind, at)


## the cook carries it to this traveler, who takes it, or something that stands on it
func _carry_over(it: Item, t: Traveler, left := 0) -> void:
	var me: Cook = main.kitchen.my_cook()
	var h: Hand = me.hands[left]
	main.kitchen.flat = null
	var out_ := (t.global_transform.basis * Vector3(0, 0, -1)).normalized()
	me.place = Vector2(t.spot.x, t.spot.z) + Vector2(out_.x, out_.z) * 1.25
	if h.held != it:
		h.grip = it.grip_for(h.side, Vector3(0, 0.05, 0.08), Vector3(0.1, 0.4, 0.5))
		h.aim = it.global_transform * h.grip
		main.kitchen.grab(h, it, h.grip)
	var turn := Basis(Vector3.UP, atan2(out_.x, out_.z))
	var s := 0.0
	while h.held and not t._holding and s < 6.0:
		await get_tree().process_frame
		s += get_process_delta_time()
		var from := t.global_position + out_ * 1.1 + Vector3.UP * 1.12
		var to := g.wants_at(t)
		h.aim = Transform3D(turn, from.lerp(to, smoothstep(0.5, 2.0, s))) * h.grip
	print("handed over after ", snappedf(s, 0.1))
	if h.held:                                               # the others stay on it
		h.aim = Transform3D(turn, t.global_position + out_ * 1.1 + Vector3.UP * 1.12) * h.grip
	else:
		me.place = Vector2(-0.4, -0.75)                          # and back out of the picture
		h.aim = Transform3D(Basis(), Vector3(-0.1, 0.8, -0.7))


## a stand-in for the orders, in place of the real ones
func _till() -> Stand.SomeTill:
	var e := main.kitchen.get_node_or_null("Evening")
	if e and not e is Stand.SomeTill:
		main.kitchen.parts.erase(e)
		e.name = "Real_Evening"
		e.free()
		e = null
	if e == null:
		e = Stand.SomeTill.new()
		main.kitchen.add_child(e)
	return e


func _tea(it: Item) -> void:
	if it.kind != "glass":
		return
	var real: Node = main.kitchen.get_node_or_null("Liquids")
	if real == soup:
		soup.dish[it.id] = {amount = 0.8, heat = 0.6, parts = {tea = 0.9, sugar = 0.1}}
	else:
		real.brews[it.id] = Brew.new({"tea" if Brew.KINDS.has("tea") else "broth": Hollow.of(it).room * 0.8}, 70.0)


func _keep(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	RenderingServer.force_draw(false)
	var im := get_viewport().get_texture().get_image()
	if path.ends_with("jpg"):
		im.save_jpg(path, 0.95)
	else:
		im.save_png(path)
	RenderingServer.render_loop_enabled = OS.has_feature("movie")


var _with := Vector3.ZERO
var _with_high := 1.0


func _process(_dt: float) -> void:
	if _with and first():
		var p := first().spot + Vector3(0, first().global_position.y, 0)
		main.title_cam.look_at_from_position(p + _with, p + Vector3(0, _with_high, 0))
	if not running:
		return
	n += 1
	if every and n % every == 0:
		_keep("%s/f%05d.jpg" % [out, n / every])
