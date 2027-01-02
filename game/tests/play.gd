extends Node
## Plays by itself from a small script and takes pictures, so every change can be looked at.
##   godot res://tests/play.tscn -- OUT_DIR "start; on onion; click; shot a"
## Fingers: phone (show the buttons), touch K X Y, slide K X Y S, lift_finger K
## Commands: dish NAME, start, title, wait S, on NAME [S] [x y z] (look at a thing), to X Y Z [S] (look at a place), down, up, click,
##           drag X Y S (movement while a job runs), circle TURNS S, yaw A, pitch A, walk X Y S, sprint 0/1, hop, friend [S], where WORD, go X Z (stand there),
##           costs (what every part adds to the picture), casts (who throws a shade into the lamp), whose, draws NAME,
##           fill THING WHAT GRAMS [X Z], shot NAME, cam X Y Z TX TY TZ FOV, mycam, say, only KIND.., bring KIND.., season NAME GRAMS, faces WORD

var main: Main
var out := ""


var _trace: FileAccess
var _film := false
var _frames := 0
var _mark := "-"


var _follow := ""
var _mine := 0
var _follow_n := 0
var _strip := 0.0                                                # a small picture every so many seconds, all of them on sheets of 5 x 5 when it ends: a whole piece of work at one look
var _strip_t := 0.0
var _strip_name := ""
var _strips: Array[Image] = []


var _arms := ""                                                 # how much of the picture my own arms cover during a piece of work
var _arms_all := PackedFloat32Array()


func _process(dt: float) -> void:
	_report()
	if _arms and main.kitchen.my_cook():
		var see := 0.0
		for h in main.kitchen.my_cook().hands:
			see += load("res://tests/in_view.gd").covers(h)
		_arms_all.append(see)
	if _strip > 0.0:
		_strip_t += dt
		if _strip_t >= _strip:
			_strip_t = 0.0
			RenderingServer.force_draw(false)
			var got := get_viewport().get_texture().get_image()
			got.convert(Image.FORMAT_RGB8)
			got.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			_strips.append(got)
			if _strips.size() == 25:
				_strip_out()
	if _follow:
		_follow_n += 1
		var until := Time.get_ticks_msec() + 4000
		while not FileAccess.file_exists("%s/f%08d.png" % [_follow, _follow_n]) and Time.get_ticks_msec() < until:
			OS.delay_msec(3)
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
	if OS.has_environment("OLD_TABLE") or OS.has_environment("OLD_CAMP"):
		Cook.seats = [[Vector2(0.0, -1.10), PI], [Vector2(0.0, 1.10), 0.0], [Vector2(0.95, -1.10), PI], [Vector2(-0.95, 1.10), 0.0]]
	if OS.has_environment("OLD_TABLE"):                    # the counter as it was up to 0.11: for scripts that are about something else than places
		OnTable.before()
	elif OS.has_environment("OLD_CAMP"):                   # as it was until 0.16: `go` and `to` beside a station mean the same place beside it today
		OnTable.wide()
	if OS.get_environment("OLD_CAMP") == "whole":          # and the stations themselves stand where they were
		OnTable.camp_then()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false            # only draw when a picture is taken
	main.mouse.set_process(false)                          # nobody sits at the keys: `walk` and `sprint` are meant
	Net.lost.connect(func() -> void: print("LINE CUT at %.1f s" % (Time.get_ticks_msec() / 1000.0)))
	for c in a[1].split(";"):
		c = c.strip_edges()
		await _do(OnTable.since_then(c) if OS.has_environment("OLD_CAMP") else c)
	get_tree().quit()


var _strip_n := 0


func _strip_out() -> void:
	if _strips.is_empty():
		return
	var rows := ceili(_strips.size() / 5.0)
	var sheet := Image.create(480 * 5, 270 * rows, false, Image.FORMAT_RGB8)
	for i in _strips.size():
		sheet.blit_rect(_strips[i], Rect2i(0, 0, 480, 270), Vector2i(i % 5 * 480, i / 5 * 270))
	sheet.save_jpg(out.path_join("%s_%d.jpg" % [_strip_name, _strip_n]), 0.85)
	_strip_n += 1
	_strips.clear()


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


## the irons that lie on the manqal at the start, one after the other from its fifth place on: there the coals are full
func _irons(mq: Manqal) -> void:
	var on := range(Manqal.SKEWERS - Butcher.RACK).filter(func(i: int) -> bool: return main.kitchen.thing(Manqal.iron(i)).shelved)
	for i: int in on:
		var was := mq.slot_of(Manqal.iron(i))
		if was >= 0:
			mq.slots[was].id = -1
	for i: int in on:
		mq._lay(Manqal.iron(i), i + 4, 0.0)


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


static func _sorted(all: Array) -> Array:
	all.sort()
	return all


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	var s := Vector2(main.view.view.size)
	match w[0]:
		"start":
			main.start()
			if OS.has_environment("OLD_TABLE"):
				OnTable.loose(main.kitchen)
		"newcart":                                          # instead of start: the real first morning, with nothing but what one starts with (newcart full: with everything; newcart journey: an open cart)
			Saved.dir = "user://test_%d/" % OS.get_process_id()
			Saved.everything = w.size() > 1 and w[1] != "journey"
			Saved.journey = w.size() > 1 and w[1] == "journey"
			main.start()
			main.kitchen.get_node("Evening").begin()
			main.kitchen.get_node("Guests").coming = true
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
		"whose":                                            # who in the kitchen is drawn from here, the most first: draws, triangles, name
			_whose()
		"costs":                                            # what every part really adds to a picture from here: draws and triangles, its shade included. Slow
			await _costs()
		"casts":                                            # who throws a shade into the lamp over the counter: how far off, how high, triangles
			for g: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
				if g.is_visible_in_tree() and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and g.layers and g is MeshInstance3D and g.mesh and g.get_viewport() == main.view.view:
					var box := g.global_transform * g.get_aabb()
					var mid := box.get_center()
					if mid.distance_to(main.place.night.key.global_position) < 5.2 + box.size.length() * 0.5:
						print("CASTS %.2f far %.3f high %d parts %s" % [Vector2(mid.x, mid.z).length(), box.size.y, g.mesh.get_surface_count(), String(main.get_path_to(g))])
		"lods":                                             # lods PIXELS: how rough far things may get before one sees it (1 is the engine's own)
			main.view.view.mesh_lod_threshold = float(w[1])
		"draws":                                            # draws NAME: how much there is to draw from here
			await _draws(w[1])
		"pace":                                             # pace NAME: what a frame has cost since the last one, only true without a picture
			if _paces.is_empty():
				get_tree().process_frame.connect(func() -> void:
					var t := Time.get_ticks_usec()
					_paces.append((t - _pace_at) / 1000.0)
					_pace_at = t)
				_pace_at = Time.get_ticks_usec()
			else:
				var l := _paces.duplicate()
				l.sort()
				print("PACE %s: middle %.2f ms, one in twenty over %.2f, worst %.2f, frames %d" % [w[1], l[l.size() / 2], l[l.size() * 19 / 20], l[-1], l.size()])
				_paces.clear()
				_pace_at = Time.get_ticks_usec()
			_paces.append(0.0)
		"part":                                             # part TITLE 0|1: this station is put away, or brought, as when a traveler leaves it
			if w[2] == "0":
				main.kitchen.drop_part(w[1])
			else:
				main.kitchen.bring_part(w[1])
		"hide":                                             # hide NODE: a part of the kitchen, or every thing of a kind; again shows it
			for n in main.kitchen.get_children():
				if n is Node3D and (n.name == w[1] or n is Item and n.kind == w[1]):
					n.visible = not n.visible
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
		"friends":
			print("FRIENDS ", w[1], " ", Net.pals.friends(), " may invite ", Net.pals.can_invite(), " list ", Net.found.keys().map(func(k: String) -> String: return "%s %s %d" % [k.get_slice(":", 0), Net.found[k].name, Net.found[k].cooks]))
		"invite":                                               # invite ID: on the pretended Steam
			while not Net.pals.can_invite():
				await get_tree().process_frame
			print("INVITED ", Net.pals.invite(int(w[1])))
		"sayyes":                                               # waits for an invitation and accepts it in Steam's window
			var ask: Array = await Net.invited
			print("ASKED by ", ask[0])
			Net.pals.asked.emit(int(ask[1].get_slice(":", 1)))
		"untilplays":                                           # untilplays ID: until that friend on the pretended Steam has the game open
			while not Net.pals.friends().any(func(f: Dictionary) -> bool: return f.id == int(w[1]) and f.playing):
				await get_tree().create_timer(0.2).timeout
			await get_tree().create_timer(0.5).timeout
		"joinfound":
			var mine := func() -> Array: return Net.pals.found.keys().filter(func(k: String) -> bool: return w.size() < 2 or Net.pals.found[k].name == " ".join(w.slice(1)))
			while mine.call().is_empty():                    # joinfound NAME: that friend's on Steam, else the first there. On this Wi-Fi the list itself would lead there without Steam
				await get_tree().process_frame
			main.go(mine.call()[0])
		"joinsign":                                             # types the code of the first kitchen on the pretended internet
			while DirAccess.get_files_at(OS.get_environment("COOKING_SIGNS")).is_empty():
				await get_tree().process_frame
			main.go(DirAccess.get_files_at(OS.get_environment("COOKING_SIGNS"))[0])
		"deaf":                                                 # deaf 1: the internet is cut, without anybody saying goodbye
			var p: RoughPeer = Net.far.peer if "peer" in Net.far and Net.far.peer else Net.pals._api.peer
			p.deaf = w[1] == "1"
		"doze":                                                 # the phone slept a moment: it goes back in before the host has noticed anything
			Net._on_cut()
		"freeze":                                               # freeze SECONDS: stands completely still, like a weak phone that builds the kitchen
			OS.delay_msec(int(float(w[1]) * 1000.0))
		"untilout":                                              # until the connection is noticed to be gone
			while Net.online:
				await get_tree().process_frame
		"untilsaid":                                             # untilsaid WORD: until that stands in the line at the top
			while not w[1] in main.hud._toast.text:
				await get_tree().process_frame
			print("SAID ", main.hud._toast.text)
		"untilcode":
			while Net.code == "":
				await get_tree().process_frame
		"net":
			print("NET %s hosting %s online %s code %s reaching %s cooks %d here %s note '%s' ways %s" % [w[1], Net.hosting, Net.online, Net.code, Net.reaching, main.kitchen.cooks.size(), main.cooking, main.hud._note.text,
				Net._doors.doors.map(func(d: Doors.Door) -> String: return ("far" if d.far else "near") + str(d.who.size())) if Net._doors else []])
		"meet":                                             # meet N NAME: goes on when N players have come to this word, all in the same moment
			FileAccess.open(out.path_join("met_%s_%d" % [w[2], OS.get_process_id()]), FileAccess.WRITE).close()
			while Array(DirAccess.get_files_at(out)).filter(func(n: String) -> bool: return n.begins_with("met_%s_" % w[2])).size() < int(w[1]):
				await get_tree().process_frame
		"until":                                            # until COOKS: wait for that many cooks
			while main.kitchen.cooks.size() != int(w[1]):
				await get_tree().process_frame
		"journey":                                          # journey LABEL: how far the fire, the cart and the roof are; journey do NAME ARG..: a deed as if by hand (id: the next free number)
			var j := main.kitchen.get_node("Journey") as Journey
			if w[1] == "do":
				var args := []
				for a in w.slice(3):
					args.append(main.kitchen.new_id() if a == "id" else (Transform3D(Basis(), Vector3(1.0, 0.7, -7.0)) if a == "place" else (float(a) if a.is_valid_float() else a)))
				j.act(w[2], args)
			else:
				var q: Pantry = main.kitchen.get_node("Pantry")
				var ev: Evening = main.kitchen.get_node("Evening")
				print("JOURNEY ", w[1], " ", JSON.stringify({on = Journey.on, ground = j.ground, fire = j.fire.pack() if j.fire else {}, warm = Journey.warm(), wood = j.fire._hearth().wood.size() if j.fire else 0, up = j.fire.up if j.fire else false,
					loose = j.fire.loads().map(func(it: FireLoad) -> Array: return it.pieces()) if j.fire else [], roof = j.roof, stands = Array(j.stands), pulled = snappedf(j.pulled, 0.01), hung = j.hung,
					parts = j.parts().map(func(it: Item) -> Array: return [it.id, it.global_position.snappedf(0.1)]) if j.cart else [], room = j.room() if j.cart else 0,
					rain = snappedf(JourneyRain.now, 0.1), coins = ev.coins, slots = ev.gifts.slots.slice(0, 2).map(func(g: Dictionary) -> Array: return [g.get("id", ""), g.get("paid", 0)]), owned = ev.gifts.owned,
					crates = q.crates.map(func(c: Pantry.Crate) -> Array: return [c.kind, c.position.snappedf(0.01)]), pot = main.kitchen.of("cauldron")[0].global_position.snappedf(0.1), ladle = main.kitchen.thing(5).home.origin.snappedf(0.1)}))
		"gather":                                           # gather N: lays so many pieces into the first fire, one after the other, whatever is still wanted
			var j := main.kitchen.get_node("Journey") as Journey
			for i in int(w[1]):
				var left := range(CampFire.slots()).filter(func(n: int) -> bool: return not j.fire.has(n) and j.fire.may(CampFire.slot_kind(n)))
				if left.is_empty():
					break
				var one: int = left[0]
				j.lay(one, j.fire.gap(CampFire.slot_kind(one), main.kitchen.my_cook().place))
				await get_tree().create_timer(0.05).timeout
		"tripod":                                           # tripod: poles and pot over the first fire, as if by hand
			var tr := main.kitchen.get_node("Travel") as Travel
			for deed: Array in [["lay", tr.poles.id, "stand", 0.0, Vector2.INF], ["open", 1.0], ["lay", tr.pot.id, "chain", 0.0, Vector2.INF]]:
				var n := 0
				while deed[1] is int and deed[1] == tr.pot.id and not tr.stands() and n < 180:      # the pot waits until the poles stand
					n += 1
					await get_tree().process_frame
				tr.act(deed[0], deed.slice(1))
				await get_tree().create_timer(0.3).timeout
		"sparks":                                           # sparks N: so many strikes at the first fire
			var j := main.kitchen.get_node("Journey") as Journey
			for i in int(w[1]):
				j.act("strike", [1.0, j.fire.global_position + Vector3.UP * 0.3])
				await get_tree().create_timer(0.08).timeout
		"crates_of":                                          # crates_of KIND..: from now on there are crates of it. On the host
			(main.kitchen.get_node("Pantry") as Pantry).bring(Array(w.slice(1)))
		"roof":                                             # roof bring | roof pay N | roof cut: hoops and cloth beside the cart. On the host. roof put N: tries so many times to put roof and shelf on the cart; roof pull N: pulls it N tenths
			var gi := (main.kitchen.get_node("Evening") as Evening).gifts
			if w[1] == "bring":
				gi.bring(0, "roof")
			elif w[1] == "cut":
				gi.cut(0)
			elif w[1] == "put":
				var j := main.kitchen.get_node("Journey") as Journey
				for i in int(w[2]):
					for one in j.parts():
						j.put(one.id, one.number(), -1.0)
					await get_tree().create_timer(0.12).timeout
			elif w[1] == "pull":                             # so many times a tenth of the way
				for i in int(w[2]):
					(main.kitchen.get_node("Journey") as Journey).act("cover", [0.1])
					await get_tree().create_timer(0.08).timeout
			else:
				gi._in_bowl(0, int(w[2]))
		"kitchen":                                          # kitchen ready | lead | pay N: on the host. kitchen home: everybody has eaten, on every device. kitchen stage N: goes on when it is that far. kitchen do NAME ARG..: a deed as if by hand. kitchen LABEL: how far it is
			await _kitchen(w)
		"crates":                                           # everybody lifts every crate that waits on the ground onto the cart
			var j := main.kitchen.get_node("Journey") as Journey
			for what: String in j.ground.keys():
				j.lift_crate(what)
		"earn":
			(main.kitchen.get_node("Evening") as Evening).coins = int(w[1])
		"meet":                                             # meet NAME COOKS: goes on when so many players have come to this word, for scripts on one machine
			FileAccess.open(out.path_join("meet_%s_%d" % [w[1], OS.get_process_id()]), FileAccess.WRITE).close()
			while Array(DirAccess.get_files_at(out)).filter(func(n: String) -> bool: return n.begins_with("meet_%s_" % w[1])).size() < int(w[2]):
				await get_tree().create_timer(0.05).timeout
		"once":                                             # once NAME COOKS: the same, for one who doesn't count
			while Array(DirAccess.get_files_at(out)).filter(func(n: String) -> bool: return n.begins_with("meet_%s_" % w[1])).size() < int(w[2]):
				await get_tree().create_timer(0.05).timeout
		"follow":                                           # follow DIR: from now on as slow as the player whose --write-movie fills DIR (f.png), both with the same --fixed-fps. So friends move at the right speed in a film
			_follow = w[1]
			_follow_n = Array(DirAccess.get_files_at(_follow)).filter(func(n: String) -> bool: return n.begins_with("f0") and n.ends_with(".png")).size()
		"cut":                                              # the network goes away, as when a phone sleeps
			OS.delay_msec(int(float(w[1]) * 1000.0))
		"touch":                                                # x z strength: rings on the water
			(get_tree().get_first_node_in_group("water") as Water).touched(Vector3(float(w[1]), 0, float(w[2])), float(w[3]))
		"table":                                             # table SPOT: one more table, see Table.SPOTS, or "post": the bakers' lamp
			if w[1] == "post":
				Stations.bring_post(main.kitchen)
			else:
				main.kitchen.bring_table(w[1])
		"fame":                                              # fame N: so much of it. fame +N: a meal has just brought that much
			var fame: Fame = main.kitchen.get_node("Fame")
			if w[1].begins_with("+"):
				fame._earned(-1, fame.points + int(w[1]), int(w[1]))
				fame._show(-1)
			else:
				fame._is(int(w[1]))
		"far":                                               # far KIND [MEAL]: somebody who has walked very far comes, with a gift, and wants this; nobody else does
			var fame: Fame = main.kitchen.get_node("Fame")
			var folk: Guests = main.kitchen.get_node("Guests")
			main.kitchen.get_node("Evening").on = true
			folk.coming = false
			fame.next_meal = w[2] if w.size() > 2 else ""
			folk.next_kind = w[1]
			folk.next_kids = []
			folk.call_one()
			folk.next_kind = ""
		"bundle":                                            # bundle [open]: waits until one of them stands at the counter with what it brought, or until that lies open
			var gifts: Bundles = (main.kitchen.get_node("Fame") as Fame).gifts
			while not gifts.all.values().any(func(b: Dictionary) -> bool: return b.open or w.size() < 2 and b.node.visible):
				await get_tree().process_frame
		"served":                                            # served BOWL WHAT=ML ...: a soup of that, with all the prawns and meat on their cloth in it, all of it done, stands before their slip. served tasted | pays | gone: waits for that
			var eve: Evening = main.kitchen.get_node("Evening")
			var gifts: Bundles = (main.kitchen.get_node("Fame") as Fame).gifts
			var n: int = eve.slips.keys().filter(func(i: int) -> bool: return str(eve.slips[i].get("far", "")) != "").back()
			if w[1] == "tasted":
				while not eve.slips.get(n, {}).has("verdict"):
					await get_tree().process_frame
				return
			if w[1] == "pays":
				var it_is: Traveler = (main.kitchen.get_node("Guests") as Guests).who[n]
				while it_is.state != "paying":
					await get_tree().process_frame
				return
			if w[1] == "gone":
				while gifts.all.has(n):
					await get_tree().process_frame
				return
			await _do("lay %s %f %f %f" % [w[1], Evening.SPOTS[eve.slips[n].spot] + 0.02, Kitchen.TOP + 0.002, Places.front("bowls")])
			await _do("fill " + " ".join(w.slice(1)))
			(main.kitchen.get_node("Liquids") as Liquids).brews[thing(w[1]).id].heat = 66.0
			for it in main.kitchen.items.duplicate():
				if it is Shrimp and it.global_position.distance_to(gifts.all[n].at.origin) < 0.3:
					Morsels.at(main.kitchen).tell(it, {done = 1.1, heat = 66.0, how = "pot"})
					(main.kitchen.get_node("Liquids") as Liquids)._go(it.id, thing(w[1]).id)
		"farsay":                                            # farsay LABEL: fame, what lies open and with what on it, and who has it, for two to compare
			var fame: Fame = main.kitchen.get_node("Fame")
			var lie := []
			for it in main.kitchen.items:
				if Specials.rare(it.kind):
					lie.append([it.kind, it.id, [] if it.holders else [snappedf(it.global_position.x, 0.05), snappedf(it.global_position.z, 0.05)], it.holders.size()])
			lie.sort()
			print("FAR ", w[1], " ", JSON.stringify({fame = fame.points, shown = fame.shown, met = fame.met.keys(), gifts = fame.gifts.all.values().map(func(b: Dictionary) -> Array: return [b.kind, b.meal, b.open, b.node.visible]), lie = lie, star = main.kitchen.get_node("Evening").slips.values().map(func(q: Dictionary) -> Array: return [q.by, q.say]), toast = main.hud._toast.text}))
		"meal":                                              # meal KIND KIND...: as if somebody got it, for the slate
			main.kitchen.get_node("Slate")._add(PackedStringArray(w.slice(1)))
		"hour":                                             # hour H [DAY]: the clock is put there
			main.kitchen.get_node("Day").set_to(float(w[1]), int(w[2]) if w.size() > 2 else Day.number)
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
		"hurl":                                             # hurl [SECONDS]: the throwing button
			f.hurl = true
			for i in maxi(2, int(float(w[1]) * 60) if w.size() > 1 else 2):
				await get_tree().process_frame
			f.hurl = false
			await get_tree().process_frame
		"home":                                             # what I hold goes back to its place
			f.back = true
			await get_tree().process_frame
		"tidied":                                           # the line on the slate is pressed. tidied WORD: how the kitchen is, for two to compare
			if w.size() == 1:
				main.hud.tidy.emit()
			else:
				var tk := main.kitchen
				var fires: Array = (tk.get_node("Fire") as Fire).hearths.filter(func(q: Variant) -> bool: return is_instance_valid(q)).map(func(q: Variant) -> float: return q.flame)
				print("TIDIED %s lid %.3f bowl %.3f day %d hour %.2f flame %.2f held %d things %d" % [w[1], thing("lid").global_position.distance_to(thing("lid").home.origin), thing("bowl#1").global_position.distance_to(thing("bowl#1").home.origin),
					tk.get_node("Day").number, tk.get_node("Day").hour, fires.max(), int(f.hand().held != null), tk.items.size()])
		"low":                                              # every fire has burnt down, and it is the evening of the third day
			main.kitchen.get_node("Day").set_to(19.0, 3)
			main.kitchen.get_node("Day")._tell()
			for q: Variant in (main.kitchen.get_node("Fire") as Fire).hearths:
				if is_instance_valid(q):
					q.flame = 0.35
					q.embers = 0.35
					q.wood.clear()
		"own":                                              # own NAME [other]: it is in my hand, or in the other one
			var it := thing(w[1])
			var h := f.other() if w.size() > 2 else f.hand()
			it.shelve(false)
			main.kitchen.grab(h, it, it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK))
		"seen":                                             # seen NAME S: how high it flies in that time
			var top := 0.0
			var until := Time.get_ticks_msec() + int(float(w[2]) * 1000.0)
			while Time.get_ticks_msec() < until:
				top = maxf(top, thing(w[1]).global_position.y)
				await get_tree().process_frame
			print("SEEN %.2f" % top)
		"ease":                                             # how far knife and salt are from their places, and whether I smell something
			print("EASE knife %.3f salt %.3f smells %d" % [thing("knife").global_position.distance_to(ToolRest.home_of(thing("knife")).origin), thing("salt_cellar").global_position.distance_to(thing("salt_cellar").home.origin), main.smell.found.size()])
		"slips":                                            # slips N: so many slips stand in the rail, though nobody has come
			var ev: Evening = main.kitchen.get_node("Evening")
			var say := ["Something hot, please", "Fish, but not a dry one", "Anything with bread", "Tea. Strong.", "A soup like my mother's", "Meat! A lot", "Not too salty this time", "Something green", "Whatever smells so good", "Rice"]
			var who := ["wanderer", "lantern", "sleeper", "door", "nest"]
			ev.on = true                                       # they can be taken
			for i in int(w[1]):
				ev._slip(900 + i, say[i], who[i % 5], i)
				ev.papers.lay(900 + i, ev.slip_place(900 + i))
		"claim":                                            # claim N [cook]: this slip has my sign, or that of another: "claim 901 friend" is a cook who isn't there
			if w.size() > 2 and not main.kitchen.cooks.has(77):
				main.kitchen.add_cook(77, 1, w[2].capitalize())
			(main.kitchen.get_node("Evening") as Evening)._claimed(int(w[1]), 77 if w.size() > 2 else main.kitchen.me())
		"slip":                                             # slip N: looks at that slip in the rail
			var on_rail: Vector3 = (main.kitchen.get_node("Evening") as Evening).slip_place(int(w[1])).origin
			await _look(func() -> Vector3: return on_rail + Vector3.UP * 0.03, 0.3)
		"missing":                                          # missing NUMBER NAME: a friend who isn't there has this tool, and I look at its empty place
			if not main.kitchen.cooks.has(77):
				main.kitchen.add_cook(77, 1, w[2].capitalize())
			var has: Cook = main.kitchen.cooks[77]
			has.head = Vector3(-0.9, 1.5, 1.8)               # on the other side of the counter
			has.yaw = 0.0
			var lost := main.kitchen.thing(int(w[1]))
			lost.shelve(false)
			lost.freeze = true
			lost.global_transform = Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.6), Vector3(-0.66, 1.28, 1.36))
			lost.reset_physics_interpolation()
			main.kitchen._hold(77, 0, lost.id, lost.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
			await _look(func() -> Vector3: return ToolRest.home_of(lost).origin, 0.3)
		"take":                                             # take N: as a click at it would
			(main.kitchen.get_node("Evening") as Evening).claim(int(w[1]))
		"signs":                                            # signs LABEL: whose sign is on which slip, by seats
			var ev: Evening = main.kitchen.get_node("Evening")
			print("SIGNS %s %s" % [w[1], " ".join(_sorted(ev.slips.keys()).map(func(n: int) -> String: return str(ev.sign_of(n).get("seat", "-"))))])
		"show":                                             # show: what the dot is on, for everybody. show WHAT NAME: a friend who isn't there shows that thing
			if w.size() > 2:
				if not main.kitchen.cooks.has(77):
					main.kitchen.add_cook(77, 1, w[2].capitalize())
				Showing.at(main.kitchen)._do_show(77, "thing", thing(w[1]).id, Vector3.ZERO, Names.of(thing(w[1])))
			else:
				f.shows = true
				await get_tree().process_frame
		"shown":                                            # shown LABEL: who shows what here
			var sh := Showing.at(main.kitchen)
			print("SHOWN %s %s" % [w[1], " ".join(_sorted(sh.all.keys()).map(func(c: int) -> String: return "%d:%s:%s" % [main.kitchen.cooks[c].seat, sh.all[c].kind, sh.all[c].word.replace(" ", "_")]))])
		"bigpot":                                           # bigpot LABEL: how far the cooks' big pot is tipped, degrees, and how much is in it
			var hu := main.kitchen.thing(Tripod.POT) as Hung
			print("BIGPOT %s %d %d" % [w[1], roundi(rad_to_deg(hu.tip)), roundi((main.kitchen.get_node("Liquids") as Liquids).brews[Tripod.POT].amount())])
		"oldcarts":                                         # oldcarts NAME NAME ..: so many old carts are laid aside. oldcart I: the page of this one
			for i in w.size() - 1:
				Saved._put({game = "", cart = {day = 3 + i * 5, coins = 41 + i * 137, name = w[i + 1].replace("_", " ").replace("-", ""), parts = {Journey = {}} if i % 3 == 1 else {}}}, "%s%s/day_%d_%d.save" % [Saved.dir, Saved.ASIDE, 3 + i * 5, 1000 - i])
		"oldcart":
			main.hud.board._old = Saved.old()[int(w[1])]
			main.hud.board.show_page("cart", main.hud.board._cam, false)
			await get_tree().create_timer(0.3).timeout
		"throws":                                           # the first press on that line
			main.hud.board._lines.filter(func(l: Control) -> bool: return l is Chalk and l.text == "Throw away")[0].pressed.emit()
		"stock":                                            # stock onion 2: so many are in that crate, on a journey
			(main.kitchen.get_node("Pantry") as Pantry).gets(w[1], int(w[2]) - (main.kitchen.get_node("Pantry") as Pantry).left(w[1]))
		"brings":                                           # brings garlic oil: the cart has crates and jars for these
			(main.kitchen.get_node("Pantry") as Pantry).bring(Array(w.slice(1)))
		"needs":                                            # what is on the list here
			print("NEEDS ", ShoppingList.needs(main.kitchen))
		"orders":                                           # all of them before my eyes, and away again
			main.hud.orders.turn()
		"scorch":                                           # scorch NAME TO: it gets darker, up to there, a little every moment
			for i in 12:
				Morsels.at(main.kitchen).tell(thing(w[1]), {brown = lerpf(0.6, float(w[2]), i / 11.0), black = 0.0, done = 1.0})
				await get_tree().create_timer(0.2).timeout
		"paused":                                           # does the world wait? It does while I am alone and the slate is up
			print("PAUSED %s with %d" % [get_tree().paused, main.kitchen.cooks.size()])
		"page":                                             # page NAME: this page of the slate
			main.hud.board.show_page(w[1], main.hud.board._cam if main.hud.board._cam else main.kitchen.my_cook().camera)
			await get_tree().create_timer(0.8).timeout
		"swap":                                             # the other hand leads
			f.swap = true
			await get_tree().process_frame
		"hands":                                            # hands NAME (left): the hand of this moment, from the cook's eyes and from both sides
			await HandShots.take(main, out.path_join(w[1] + ".png"), ["eyes", "left", "right"], int(w.size() > 2))
		"fists":                                            # every hand with a bread in it, as it is seen here: is it round that bread's handle?
			for who: Cook in main.kitchen.cooks.values():
				for h in who.hands:
					if h.held is Flatbread:
						var g: Dictionary = h.held.card.grips[0]
						var on := h.held.drawn().affine_inverse() * (h.shown * Fingers.hollow(float(g.get("r", 0.03))))
						print("FIST %d %d closed %s off %.3f" % [who.peer, h.number, not h._bar.is_empty(), on.distance_to(Geometry3D.get_closest_point_to_segment(on, g.bar, g.to)) if g.has("bar") else -1.0])
		"both":                                             # what is in the right and the left one, who leads, and what pressing would do
			print("HANDS right %s left %s leads %s job %s over %s" % (main.kitchen.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-")
				+ [["right", "left"][f.lead], f.job, f.over.kind if f.over else "-"]))
		"lift_finger":
			_finger(int(w[1]), _fingers[int(w[1])], -1)
		"fov":
			main.kitchen.my_cook().camera.fov = float(w[1])
		"batch":
			var b: Batch = main.kitchen.get_node("Bakery").batch(thing("trough"))
			print("BATCH one %.2f off %.2f middle %.3v flour %.0f water %.0f high %.3f" % [b.one, b.off, b.middle(), b.flour(), b.water(), b.highest()])
		"heap":                                             # heap trough flour 500 [x z]: it falls in there
			var v := thing(w[1])
			var at := v.global_transform * Vector3(float(w[4]) if w.size() > 5 else 0.0, 0.05, float(w[5]) if w.size() > 5 else 0.0)
			main.kitchen.get_node("Bakery").pour_in(v, {w[2]: float(w[3])}, 20.0, at)
		"ribbons":                                          # what the knife made of a folded sheet, and what the strips became
			for nn in main.kitchen.items:
				if nn is Ribbons:
					print("RIBBONS ", nn.id, " of ", nn.dough_id, " cuts ", nn.cuts.size(), " loose ", snappedf(nn.looseness(), 0.001), " g ", snappedf(nn.grams(), 0.1), " at ", nn.global_position.snapped(Vector3.ONE * 0.001))
				elif nn is NoodleBundle:
					print("BUNDLE ", nn.id, " count ", nn.count, " long ", snappedf(nn.long, 0.001), " g ", snappedf(nn.grams, 0.1), " at ", nn.global_position.snapped(Vector3.ONE * 0.001))
		"doughs":                                           # what is in every dough
			for it in main.kitchen.items:
				if it is Dough:
					print("DOUGH %d at %.2v g %.0f r %.3f tall %.3f kneaded %.2f tense %.2f puff %.2f wet %.2f floury %.2f cover %d whirl %.1f fists %.3f mix %s loose %s" % [it.id, it.global_position, it.grams(), it.radius, it.tall, it.kneaded, it.tense, it.puff, it.wet(), it.floury, it.cover, it.whirl, it._fists, it.mix, it.loose])
		"go":
			var me := main.kitchen.my_cook()
			me.place = Vector2(float(w[1]), float(w[2]))
			me.yaw = me.table_yaw()
			f.look = Vector2.ZERO
		"pgo" when w.size() == 2:                           # pgo TABLE: stands where one works at this table
			var at_it := Places.stand(w[1])
			main.kitchen.my_cook().place = at_it
			main.kitchen.my_cook().yaw = main.kitchen.my_cook().table_yaw()
			f.look = Vector2.ZERO
		"pgo":                                              # pgo PLACE X Z: stands at a station (see Places.GROUND), seen from its middle in its own measures, and looks at it
			var on := Places.at(w[1]) * Vector3(float(w[2]), 0, float(w[3]))
			var cook := main.kitchen.my_cook()
			cook.place = Vector2(on.x, on.z)
			var way := on - Places.at(w[1]) * Vector3(clampf(float(w[2]), -Places.GROUND[w[1]].half.x, Places.GROUND[w[1]].half.x), 0, 0)
			cook.yaw = atan2(way.x, way.z)
			f.look = Vector2.ZERO
		"pnew":                                             # pnew KIND PLACE X Y Z [DEGREES]: like new, at a station
			var there := Places.at(w[2]) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[6]) if w.size() > 6 else 0.0)), Vector3(float(w[3]), float(w[4]), float(w[5])))
			main.kitchen.make(w[1], main.kitchen.new_id(), there).home = there
		"pto":                                              # pto PLACE X Y Z [S]: looks at a place of it, Y from the ground
			var spot := Places.at(w[1]) * Vector3(float(w[2]), float(w[3]), float(w[4]))
			await _do("to %f %f %f%s" % [spot.x, spot.y, spot.z, " " + w[5] if w.size() > 5 else ""])
		"tgo":                                              # tgo X Z: to a place seen from the rice table: x along it, z from the cook's side (minus) to the fire
			var rt := DolmaStation.at(main.kitchen).table
			var me := main.kitchen.my_cook()
			me.place = rt.out(Vector2(float(w[1]), float(w[2])))
			me.yaw = me.table_yaw()
			f.look = Vector2.ZERO
		"tto":                                              # tto X Y Z: looks at a place, seen from the rice table
			var rt := DolmaStation.at(main.kitchen).table
			var there := rt.out(Vector2(float(w[1]), float(w[3])))
			await _look(func() -> Vector3: return Vector3(there.x, float(w[2]), there.y), 0.3)
		"tcam":                                             # tcam X Y Z TX TY TZ FOV: like cam, seen from the rice table
			var rt := DolmaStation.at(main.kitchen).table
			var ca := rt.out(Vector2(float(w[1]), float(w[3])))
			var cb := rt.out(Vector2(float(w[4]), float(w[6])))
			await _do("cam %f %s %f %f %s %f %s" % [ca.x, w[2], ca.y, cb.x, w[5], cb.y, w[7]])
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
				t += " | %s %.2f %.2f air %.2f %s high %.2f" % ["me" if o.local else "friend", o.place.x, o.place.y, o.air, o.hands[0].held.kind if o.hands[0].held else "-", o.head.y]
			print(t, " job ", f.job)
		"how":                                              # how WORD THING..: where each of them is, who has it, what is in it
			for n in w.slice(2):
				var o := thing(n)
				print("HOW %s | %s %s | in hands of %d | inside %d" % [w[1], n, o.global_position.snappedf(0.01), o.holders.size(), o.cargo.size() + o.train.size()])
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
		"round":                                            # round RADIANS S: walks ahead and turns by so much a second
			f.walk = Vector2(0, -1)
			for i in int(float(w[2]) * 60.0):
				main.kitchen.my_cook().yaw += float(w[1]) / 60.0
				await get_tree().process_frame
			if w.size() < 4:
				f.walk = Vector2.ZERO
		"cam":
			main.title_cam.fov = float(w[7])
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		"spy":                                              # spy THING HIGH BACK FOV [ASIDE]: the camera hangs over it, on the cook's side, and looks at it
			var on := thing(w[1]).global_position
			var from := (main.kitchen.my_cook().global_position - on) * Vector3(1, 0, 1)
			from = from.normalized() if from.length() > 0.05 else Vector3.BACK
			var eye := on + from.rotated(Vector3.UP, float(w[5]) if w.size() > 5 else 0.0) * float(w[3]) + Vector3.UP * float(w[2])
			await _do("cam %f %f %f %f %f %f %s" % [eye.x, eye.y, eye.z, on.x, on.y, on.z, w[4]])
		"ride":                                             # ride S X Y Z TX TY TZ FOV X Y Z TX TY TZ: the camera goes from here to there, looking there and there
			var n := func(i: int) -> Vector3: return Vector3(float(w[i]), float(w[i + 1]), float(w[i + 2]))
			await _do("cam %s" % " ".join(w.slice(2, 9)))
			var t := 0.0
			while t < float(w[1]):
				t += get_process_delta_time()
				var a := smoothstep(0.0, 1.0, t / float(w[1]))
				main.title_cam.look_at_from_position((n.call(2) as Vector3).lerp(n.call(9), a), (n.call(5) as Vector3).lerp(n.call(12), a))
				await get_tree().process_frame
		"close":                                            # close AROUND UP FAR [left]: looks at a hand from there, in degrees and metres, 0 0 is your own side
			var me := main.kitchen.my_cook()
			var at: Vector3 = me.hands[1 if w.size() > 4 else 0].shown * Vector3(0, 0, 0.02)
			var way := me.facing() * Basis(Vector3.UP, deg_to_rad(float(w[1]))) * Basis(Vector3.RIGHT, -deg_to_rad(float(w[2]))) * Vector3.BACK
			main.title_cam.fov = 40
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(at + way * float(w[3]), at)
		"new":                                              # new KIND X Y Z DEGREES [lay]: puts a new thing there, lying as it lies on a table
			var lay: Vector3 = Cards.all[w[1]].get("lay", Vector3.ZERO)
			var it := main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[5]))) * Basis.from_euler(lay * PI / 180.0), Vector3(float(w[2]), float(w[3]), float(w[4]))))
			it.reset_physics_interpolation()
		"away":                                             # away KIND: takes all of these off the table
			for it in main.kitchen.items.duplicate():
				if it.kind == w[1]:
					main.kitchen.remove_item(it.id)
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
		"map":                                              # map NAME: the picture, and over it in colours what a press would do at every place in it
			await _map(w[1])
		"mycam":
			main.set_process(true)
			main.kitchen.my_cook().camera.make_current()
			main.view.use_camera(main.kitchen.my_cook().camera)
		"sleeves":                                             # sleeves NAME: from now on it is measured how much of the picture my arms cover; sleeves: that was it, one line says so
			if _arms and _arms_all:
				var sum := 0.0
				var many := 0
				var all := Array(_arms_all)
				for a: float in all:
					sum += a
					many += int(a > 0.20)
				all.sort()
				print("ARMS %s: %.1f %% of the picture, %.1f %% in the worst tenth, %.0f %% of the time more than a fifth of it" % [_arms, sum * 100.0 / all.size(), float(all[int(all.size() * 0.9)]) * 100.0, many * 100.0 / all.size()])
			_arms_all.clear()
			_arms = w[1] if w.size() > 1 else ""
		"strip":                                            # strip NAME EVERY: from now on a small picture every so many seconds, on sheets; strip: that was all
			_strip_out()
			_strip = float(w[2]) if w.size() > 2 else 0.0
			_strip_t = _strip
			_strip_name = w[1] if w.size() > 1 else ""
			_strip_n = 0
		"shot":
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			RenderingServer.render_loop_enabled = false
		"kebab":                                            # kebab N [S]: N skewers with meat, S seconds on the coals
			var mq: Manqal = main.kitchen.get_node("Manqal")
			_irons(mq)
			for i in int(w[1]):
				var sk: Skewer = main.kitchen.thing(Manqal.iron(i))
				if sk.meat.bare() or w.size() < 3:
					sk.meat.made(Manqal.first_mix().take(Skewer.FULL), Skewer.FULL)
			if w.size() > 2:
				for n in int(float(w[2]) * 4.0):
					if n % 32 == 31:
						mq.turn((1 << Manqal.PLACES) - 1, 1.0)
						for o: Dictionary in mq.slots:
							o.roll = o.goal
						mq._hold_skewers(0.0)
						mq.irons.seat()
					mq.coals.step(0.1)
					mq.coals.step(0.15)
					mq._cook(0.25)
		"fires":                                             # how the fires of the spit and of the tower are here
			for n: String in ["Spit", "Tower"]:
				var of: Turner = main.kitchen.get_node(n)
				print("FIRE %s %.2f glows %.2f iron %.3f" % [n, of.fire, of.beds[0].hot[20], of.iron.skin.position.z])
		"embers":                                           # embers 0|0.5|1 [tower]: the iron in them lies like this, and they have glown like that for a while
			var of: Turner = main.kitchen.get_node("Tower" if w.size() > 2 else "Spit")
			of._burns_at(float(w[1]))
			for b in of.beds:
				b.settled()
		"spit":                                             # spit SPEED [ANGLE [tower]]: it turns so fast, radians a second
			var sp: Turner = main.kitchen.get_node("Tower" if w.size() > 3 else "Spit")
			sp.speed = float(w[1])
			sp._runs = Turner.RUNS
			if w.size() > 2:
				sp.angle = float(w[2])
		"thin":                                             # thin WHICH FROM TO D: that roll was shaved round to D metres, between these metres along it
			for k in 32:
				main.kitchen.get_node("Shawarma").seats[int(w[1])].roll.cut(float(w[2]), float(w[3]), TAU * k / 32.0, float(w[4]), float(w[4]))
		"roll":                                             # roll WHICH red|chicken|empty [S]: this roll of shawarma is new, and has turned over the fire for S seconds
			main.kitchen.get_node("Shawarma").fresh_roll(int(w[1]), ["red", "chicken"].find(w[2]), float(w[3]) if w.size() > 3 else 61.0)
		"aside":                                            # aside 1|0: the lying roll of shawarma makes room for a whole animal, or goes back on the spit
			var sha: Shawarma = main.kitchen.get_node("Shawarma")
			print("ASIDE ", sha.put_away(Places.at("animal_bench").translated(Vector3.UP * 0.93)) if w[1] == "1" else sha.put_back())
		"panful":                                           # panful WHICH GRAMS [chicken]: so much shaved meat lies in the pan of this roll already
			var full: Shawarma.Seat = main.kitchen.get_node("Shawarma").seats[int(w[1])]
			for i in 400:
				if full.pile.grams >= float(w[2]):
					break
				var lo := fmod(i * 0.618034 + 0.3, 1.0)
				full.pile.add(PackedFloat32Array([Shawarma._breaks_at(lo), 0.020 + 0.012 * fmod(lo * 5.0, 1.0), 0.6, 0.55 + 0.45 * fmod(lo * 9.0, 1.0), float(w.size() > 3), 0.12 * fmod(lo * 3.0, 1.0), 0.0, lo]),
						(fmod(lo * 11.0, 1.0) - 0.5) * 0.40, (fmod(lo * 7.0, 1.0) - 0.5) * 0.08)
			main.kitchen.get_node("Shawarma")._show_pile(full)
		"stuffed" when w[1].is_valid_float():                                          # stuffed X Y Z YAW HANDFULS [chicken]: a flatbread lies there with shaved meat in it
			var sw: Shawarma = main.kitchen.get_node("Shawarma")
			var br: Flatbread = main.kitchen.make("flatbread", main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, float(w[4])), Vector3(float(w[1]), float(w[2]), float(w[3]))))
			for i in int(w[5]):
				var much := StripPile.new(Shawarma.PAN)
				for k in 60:
					if much.grams < Shavings.HANDFUL:
						var lo := fmod((k + i * 37) * 0.618034 + 0.3, 1.0)
						much.add(PackedFloat32Array([Shawarma._breaks_at(lo), 0.020 + 0.012 * fmod(lo * 5.0, 1.0), 0.6, 0.55 + 0.45 * fmod(lo * 9.0, 1.0), float(w.size() > 6), 0.12 * fmod(lo * 3.0, 1.0), 0.0, lo]), 0, 0)
				sw.fill(sw._handful(main.kitchen.new_id(), br.global_transform, Shavings.pack_strips(much.strips)), br)
			print("STUFFED %d with %.0f g, %d pieces, %.3f high, all %s" % [br.id, WrapFilling.grams_in(br), sw._bundles[br.id].pile.strips.size(), sw.high_in(br), br.full()])
		"shaved":                                           # shaved: both rolls of shawarma, their pans and all handfuls in one line each
			for st: Shawarma.Seat in main.kitchen.get_node("Shawarma").seats:
				print("SHAVED %d slices %d cuts %d grams %d pan %d pieces %d angle %.2f lies %.2f %.2f" % [st.number, st.roll.kinds.size(), st.roll.cuts, st.roll.grams(), st.pile.grams, st.pile.strips.size(), st.angle(), st.load_.global_position.x, st.load_.global_position.y])
			for it in main.kitchen.items:
				if it is Shavings:
					print("HANDFUL %d grams %d pieces %d at %.2f %.2f %.2f" % [it.id, it.grams(), it.pile.strips.size(), it.global_position.x, it.global_position.y, it.global_position.z])
				if it is Flatbread and it.filling:
					var bu: WrapFilling = main.kitchen.get_node("Shawarma")._bundles.get(it.id)
					print("WRAP %d grams %d pieces %d shut %.2f high %.3f topped %d with %d" % [it.id, WrapFilling.grams_in(it), bu.pile.strips.size() if bu else -1, it.roll.w, it.roll.z, bu._bits.size() if bu else 0, it.filling.size()])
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
					mq.turn((1 << Manqal.PLACES) - 1, 1.0)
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
				print("WRAP %d rolled %.2f shut %.2f of %.2f, room %.3f x %.3f, in it %s" % [id, wr.shuts[id].tube, wr.shuts[id].now, wr.shuts[id].goal, wr.shuts[id].size.x, wr.shuts[id].size.y, wr.fills[id].things().map(func(x: Item) -> String: return x.kind) if wr.fills.has(id) else []])
		"meat":                                             # meat [WHEN]: one line with all there is of the kebab, to compare players. WHEN: at this second of the clock
			while w.size() > 1 and Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
			print("AT %.1f %s holds %s and %s" % [fmod(Time.get_unix_time_from_system(), 1000.0), f.job, f.hand().held, f.other().held])
			print("MEAT ", JSON.stringify(_meat()))
		"heaps":                                            # every heap of mince, and what is in the basin
			for it in main.kitchen.items:
				if it is Mince or it is Basin:
					print("NOTE %s %d at %s: %.0f g %s mixed %.2f worked %.2f fine %.2f high %.0f mm wide %.0f mm" % [it.kind, it.id, it.global_position.snappedf(0.001), it.mix.grams(), it.mix.parts, it.mix.mixed, it.mix.worked, it.mix.fine, it.mound.peak() * 1e3, it.mound.reach() * 1e3])
		"live":                                             # from here on every frame is drawn, also between pictures: soup, smoke and falling leaves need that
			RenderingServer.render_loop_enabled = true
		"frames":                                           # frames 1, frames 0: every frame from here to there as jpg (run with --fixed-fps 24)
			_film = w[1] == "1"
			RenderingServer.render_loop_enabled = _film
		"film":                                             # film 1, film 0: every frame from here to there as jpg (run with --fixed-fps 24). Only film: every frame is drawn from here on, for --write-movie
			_film = w.size() > 1 and w[1] == "1"
			RenderingServer.render_loop_enabled = _film or w.size() < 2
			if w.size() < 2:
				print("FILM from picture ", Engine.get_process_frames())
		"trace":                                            # trace FILE: writes down every frame from here on (hand, left hand, view), for tests/smooth.py
			_trace = FileAccess.open(out.path_join(w[1]), FileAccess.WRITE)
		"mark":
			_mark = w[1]
		"made":                                             # made N: so many dolma you have made already, and your hands are that quick
			DolmaByHand.made = int(w[1])
		"pack":                                             # pack N [tight]: so many rolls lie in the wide pot, ring by ring
			var ds := DolmaStation.at(main.kitchen)
			var pot := thing("wide_pot")
			var pk := ds.pack_of(pot)
			var near := Vector2(0, 0.13)
			for i in int(w[1]):
				var r := Wrap.new()
				r.seed = float(i % 2) + fmod(i * 0.377, 0.97)
				r.tight = float(w[2]) if w.size() > 2 else 0.2
				r.fill = Lot.handful({rice = 17.0, lamb = 17.0, onion = 5.0, parsley = 1.0, dill = 0.6, tomato_paste = 1.6, "~salt" = 0.36})
				if w.size() > 3:                             # pack N tight cooked
					r.skin = float(w[3])
					r.done = float(w[3])
					r.meat = float(w[3])
					r.sauce = float(w[3])
				var t := pk.place(r, near, fmod(r.seed * 7.31, 1.0))
				near = Vector2(t.origin.x, t.origin.z).rotated(0.6)
				var q := t.basis.get_rotation_quaternion()
				ds.tell_pot(pot, "add", [-1, [r.pack()], PackedFloat32Array([t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w])])
			print("SAY packed ", pk.what.size(), " high ", snappedf(pk.top(), 0.001), " level ", snappedf(pk.level(), 0.001), " firm ", snappedf(pk.firm(), 0.01), " ml ", roundi(pk.ml()))
		"hearth":                                           # the wide pot stands on the clay stove, with all that is in it
			var ds := DolmaStation.at(main.kitchen)
			thing("wide_pot").global_transform = Transform3D(Basis(Vector3.UP, ds.stove.turn), Vector3(ds.STOVE.x, DolmaStation.SEAT + 0.002, ds.STOVE.y))
		"veg":                                              # veg STATE: a row of vegetables on the board: 0 shut, 1 open, 2 filled
			var rb := thing("roll_board") as RollBoard
			var ds := DolmaStation.at(main.kitchen)
			for i in RollBoard.MANY:
				ds.tell(rb, "lay", [i, randf(), Wrap.CUPS[(i * 3) % 4], false, -1])
				if w[1] != "0":
					ds.tell(rb, "core", [i, -1])
				if w[1] == "2":
					var h := Lot.handful({rice = 17.0, lamb = 17.0, onion = 5.0, parsley = 1.0, dill = 0.6, tomato_paste = 1.6, "~salt" = 0.36})
					ds.tell(rb, "fill", [i, h.parts, 60.0])
		"stuffed":                                          # stuffed KIND N [cooked] [burnt] [ml]: so many of that kind lie in the wide pot too
			var ds := DolmaStation.at(main.kitchen)
			var pot := thing("wide_pot")
			var pk := ds.pack_of(pot)
			var near := Vector2(0, 0.13)
			for i in int(w[2]):
				var r := Wrap.new()
				r.kind = w[1] if w[1] != "cup" else Wrap.CUPS[i % 4]
				r.seed = Wrap.new_seed(r.kind)
				r.tight = 0.2
				r.open = 1.0 if r.cup() else 0.0
				if r.kind != "rib":
					r.fill = Lot.handful({rice = 17.0, lamb = 17.0, onion = 5.0, parsley = 1.0, dill = 0.6, tomato_paste = 1.6, "~salt" = 0.36})
					r.fill.ml = (30.0 if r.kind == "onion" else 42.0 if r.kind == "leaf" else float(Wrap.BODY[r.kind][1])) if w.size() < 6 else float(w[5])
				var far := float(w[3]) if w.size() > 3 else 0.0
				for k: String in ["skin", "done", "meat", "sauce"]:
					r.set(k, far)
				r.black = float(w[4]) if w.size() > 4 else 0.0
				var t := pk.place(r, near, fmod(r.seed * 7.31, 1.0))
				near = Vector2(t.origin.x, t.origin.z).rotated(0.6)
				var q := t.basis.get_rotation_quaternion()
				ds.tell_pot(pot, "add", [-1, [r.pack()], PackedFloat32Array([t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w])])
			print("SAY packed ", pk.what.size(), " high ", snappedf(pk.top(), 0.001), " firm ", snappedf(pk.firm(), 0.01))
		"cooked":                                           # what the pot has done to the rolls so far
			for id: int in DolmaStation.at(main.kitchen).packs:
				var pk: Pack = DolmaStation.at(main.kitchen).packs[id]
				var br: Brew = (main.kitchen.get_node("Liquids") as Liquids).brews.get(id)
				var mean := func(k: String) -> float: return snappedf(pk.what.reduce(func(a: float, r: Wrap) -> float: return a + float(r.get(k)), 0.0) / maxi(pk.what.size(), 1), 0.01)
				print("SAY ", main.kitchen.thing(id).kind, " n ", pk.what.size(), " heat ", roundi(pk.heat), " skin ", mean.call("skin"), " rice ", mean.call("done"), " meat ", mean.call("meat"), " drunk ", mean.call("drunk"), " burst ", mean.call("burst"), " black ", mean.call("black"), " crust ", snappedf(pk.crust, 0.01), " stuck ", snappedf(pk.stuck, 0.01), " top ", snappedf(pk.top(), 0.001), " rested ", roundi(pk.rested), " tips ", range(pk.what.size()).reduce(func(a: float, i: int) -> float: return maxf(a, snappedf(pk.at[i].origin.y + Pack.size(pk.what[i]).y, 0.0001)), 0.0), " plate ", main.kitchen.riders(main.kitchen.thing(id)).map(func(o: Item) -> float: return snappedf(main.kitchen.thing(id).to_local(o.global_position).y, 0.0001)), " sauce ", roundi(br.amount()) if br else 0, " at ", roundi(br.heat) if br else 0)
		"rest":                                             # rest S: the pot has been standing off the fire for so long, pressed
			for pk: Pack in DolmaStation.at(main.kitchen).packs.values():
				pk.rested = float(w[1])
				pk.press(0.3)
				pk.press(0.3)
				if w.size() > 2:                             # rest S HEAT
					pk.heat = float(w[2])
		"cake", "turnover":                                 # cake N Q: so many cooked rolls lie on the big tray, turned over this well. turnover Q: whatever is packed
			if w[0] == "cake":
				await _do("pack %s 0.2 1" % w[1])
			var ds := DolmaStation.at(main.kitchen)
			var fl := PotFlip.new()
			fl.pot = thing("wide_pot").id
			fl.tray = thing("big_tray").id
			fl.base = thing("wide_pot").global_transform
			fl.high = DolmaStation._rim(thing("wide_pot"))
			ds._turned_over(fl)
			ds._opens(fl, float(w[-1]), 7, 0.5)
		"rank":                                             # rank: how much shorter a frame is without each part of the kitchen, in ms. Every second frame goes without it
			var from := [0]
			var got := []
			var frame := func() -> void: from[0] = Time.get_ticks_usec()
			var last := _at_the_end(func() -> void: got.append((Time.get_ticks_usec() - from[0]) / 1000.0))
			get_tree().process_frame.connect(frame)
			var all := []
			for n: Node in main.kitchen.get_children().filter(func(n: Node) -> bool: return not n is Item) + main.get_children().filter(func(n: Node) -> bool: return n != main.kitchen and not n is TextureRect):
				var with := []
				var without := []
				var way := n.process_mode
				for k in 160:
					n.process_mode = way if k % 2 else Node.PROCESS_MODE_DISABLED
					got.clear()
					while got.is_empty():
						await get_tree().process_frame
					(with if k % 2 else without).append(got[-1])
				n.process_mode = way
				with.sort()
				without.sort()
				all.append([with[40] - without[40], n.name, with[40]])
			get_tree().process_frame.disconnect(frame)
			last.queue_free()
			all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			for a: Array in all.slice(0, 40):
				print("RANK %.2f %s of %.2f" % a)
		"cost":                                             # cost: what the scripts take, in ms, for a step of the physics and for a frame, without the profiler. Nothing else may run
			var from := [0, 0]
			var steps := []
			var frames := []
			var step := func() -> void: from[0] = Time.get_ticks_usec()
			var frame := func() -> void:
				if from[0] > 0:
					steps.append((Time.get_ticks_usec() - from[0]) / 1000.0)
				from[0] = 0
				from[1] = Time.get_ticks_usec()
			var last := _at_the_end(func() -> void: frames.append((Time.get_ticks_usec() - from[1]) / 1000.0))
			get_tree().physics_frame.connect(step)
			get_tree().process_frame.connect(frame)
			for i in 240:
				await get_tree().process_frame
			get_tree().physics_frame.disconnect(step)
			get_tree().process_frame.disconnect(frame)
			last.queue_free()
			steps.sort()
			frames.sort()
			print("COST step %.2f frame %.2f" % [steps[steps.size() / 2], frames[frames.size() / 2]])
		"awake":                                            # awake: what the physics still moves here, and what doesn't come to rest
			var up: Array = main.kitchen.moving_ones().map(func(i: Item) -> String: return "%s %d" % [i.kind, i.id])
			print("AWAKE %d of %d free: %s" % [up.size(), main.kitchen.free_ones().size(), ", ".join(up)])
		"spent":                                            # spent [NODE...]: what these parts of the kitchen, or all, take a frame, in thousandths of a second
			for n in w.slice(1) if w.size() > 1 else main.kitchen.parts.map(func(p: Node) -> String: return p.name):
				var node: Node = main.kitchen.get_node(n)
				if not node.has_method("_process"):
					continue
				var all := []
				for i in 240:
					await get_tree().process_frame
					var at := Time.get_ticks_usec()
					node._process(0.0)
					all.append((Time.get_ticks_usec() - at) / 1000.0)
				all.sort()
				print("SPENT %.3f middle %s worst %.3f" % [all[120], n, all[-1]])
		"liq":                                              # liq VESSEL: what runs in it and how it looks
			var bq := main.kitchen.get_node("Liquids") as Liquids
			var bb: Brew = bq.brews.get(thing(w[1]).id)
			var bf: Flow = bq.flows.get(thing(w[1]).id)
			print("SAY liq ", bb.parts if bb else {}, " colour ", bb.colour() if bb else Color(), " cloud ", bb.cloud() if bb else 0.0, " shown ", bf.shown if bf else Color(), " busy ", bf.busy if bf else 0.0, " turn ", bf.turn if bf else 0.0, " spoon ", bf.spoon if bf else Vector4())
		"rice":                                             # rice VESSEL GRAMS [drunk g] [done] [starch] [loose] [crust]: so much of it lies in there
			var g := Grains.at(main.kitchen)
			var n := func(i: int, or_: float) -> float: return float(w[i]) if w.size() > i else or_
			g._arrive(thing(w[1]).id, Lot.handful({rice = float(w[2])}, {drunk = n.call(3, 0.0), done = n.call(4, 0.0), starch = n.call(5, 1.0), loose = n.call(6, 1.0), crust = n.call(7, 0.0), heat = 95.0 if n.call(4, 0.0) > 0.0 else 15.0}), Vector2.ZERO, g.lot(thing(w[1])).heap.rim.x * 0.9 if g.lot(thing(w[1])) else 0.1)
			g.lot(thing(w[1])).crust = n.call(7, 0.0)
		"golden":                                           # golden VESSEL MUCH: cooked rice with so much crust in it
			var hh := Lot.handful({rice = 60.0}, {drunk = 90.0, done = 1.0, starch = 0.15, loose = 0.8, heat = 90.0})
			hh.tint.a = float(w[2])
			Grains.at(main.kitchen)._arrive(thing(w[1]).id, hh, Vector2.ZERO, 0.06)
			await get_tree().create_timer(0.4).timeout
			for v: Node in thing(w[1]).get_children():
				if v is HeapView:
					print("SAY gold ", v.gold, " seen ", v.gold.visible if v.gold else false)
		"pour":                                             # pour VESSEL WHAT ML DEGREES
			(main.kitchen.get_node("Liquids") as Liquids).fill(thing(w[1]), {w[2]: float(w[3])}, float(w[4]))
		"fire":                                             # fire 0..1: the clay stove's door
			DolmaStation.at(main.kitchen).goal = float(w[1])
		"dish":                                             # dish THING: what somebody who eats it would say
			var di := Dish.of(main.kitchen, thing(w[1]))
			var short := func(d: Dictionary) -> String: return ", ".join(d.keys().filter(func(k: String) -> bool: return d[k] >= 0.03).map(func(k: String) -> String: return "%s %.2f" % [k, d[k]]))
			if di:
				print("SAY dish ", w[1], ": ", di.what, " ", di.word, " bad '", di.bad, "' ", roundi(di.grams), " g, ", roundi(di.heat), " deg, raw ", snappedf(di.raw, 0.01), " right ", snappedf(di.right, 0.01), " over ", snappedf(di.over, 0.01), " burnt ", snappedf(di.burnt, 0.01), " dry ", snappedf(di.dry, 0.01), " fills ", snappedf(di.fills, 0.01), " biggest ", snappedf(di.biggest, 0.1))
				print("SAY   tastes ", short.call(di.taste), "; of ", short.call(di.kinds))
			else:
				print("SAY dish ", w[1], ": nothing to eat")
		"eaten":                                            # eaten THING SHARE: so much of it is gone. What fingers bring up from it hangs over it
			for old in get_tree().get_nodes_in_group("fingers"):
				old.queue_free()
			var up: Node3D
			for part in main.kitchen.parts:
				if up == null and part.has_method("handful"):
					up = part.handful(thing(w[1]))
			for part in main.kitchen.parts:
				if part.has_method("eaten_from"):
					part.eaten_from(thing(w[1]), float(w[2]))
			if up:
				up.add_to_group("fingers")
				add_child(up)
				up.global_position = thing(w[1]).global_position + Vector3(0, 0.14, 0)
		"fast":                                             # fast X: time runs X times as fast
			Engine.time_scale = float(w[1])
		"till":                                             # till packed|gripped|helped|turned|free: waits until rolls lie in the wide pot, or until the pot under the tray is that far; 30 s at most
			var dl := DolmaStation.at(main.kitchen)
			var until := Time.get_ticks_msec() + 30000
			while Time.get_ticks_msec() < until:
				var pf: PotFlip = dl.flips.values()[0] if dl.flips else null
				if w[1] == "packed" and dl.packs.values().any(func(q: Pack) -> bool: return not q.empty()) or w[1] == "free" and pf == null \
						or pf and (w[1] == "gripped" and pf.who != 0 or w[1] == "helped" and pf.helper != 0 or w[1] == "turned" and pf.turned):
					break
				await get_tree().process_frame
		"door":                                             # looks at the grip of the clay stove's iron door
			await _look(func() -> Vector3: return DolmaStation.at(main.kitchen).handle(), 0.3)
		"meals":                                            # all rice and dolma there is, for comparing two players
			var ms := DolmaStation.at(main.kitchen)
			for id: int in ms.packs:
				var pk: Pack = ms.packs[id]
				if not pk.empty():
					print("PACK ", id, " ", pk.what.size(), " ", int(pk.cake), " ", ",".join(range(pk.what.size()).map(func(i: int) -> String: return "%.3f:%.3f:%.3f:%.3f" % [pk.what[i].seed, pk.at[i].origin.x, pk.at[i].origin.z, pk.what[i].drunk])))
			for it in main.kitchen.items:
				if it is Rolls:
					print("ROLLS ", it.id, " ", it.wraps.size())
				elif it is RollBoard:
					print("BOARD ", it.id, " ", it.leaves(), " ", it.filled(), " ", ",".join(it.goal.map(func(g: float) -> String: return "%.2f" % g)))
			var mg := Grains.at(main.kitchen)
			for id: int in mg.lots:
				if mg.lots[id].heap.ml > 5.0 and main.kitchen.thing(id) and not main.kitchen.thing(id).card.get("refills", false):
					print("LOT ", id, " ", roundi(mg.lots[id].heap.ml), " ", roundi(mg.lots[id].grams()), " ", roundi(mg.lots[id].drunk), " %.2f %.2f %.2f" % [mg.lots[id].done, mg.lots[id].starch, mg.lots[id].stands])
			print("DOOR %.2f flips %d" % [ms.goal, ms.flips.size()])
		"lot":                                              # lot VESSEL: what the rice in it is like
			var l := Grains.at(main.kitchen).lot(thing(w[1]))
			var b: Brew = (main.kitchen.get_node("Liquids") as Liquids).brews.get(thing(w[1]).id)
			if l:
				print("SAY golden ", l.mean(), " skin ", l.heap.skin, " plain ", l.heap.plain, " stands ", snappedf(l.stands, 0.01))
				print("SAY ", w[1], " ml ", roundi(l.heap.ml), " rice ", roundi(l.grams()), " drunk ", roundi(l.drunk), " of ", roundi(l.thirst()), " done ", snappedf(l.done, 0.01), " starch ", snappedf(l.starch, 0.01), " loose ", snappedf(l.loose, 0.01), " broken ", snappedf(l.broken, 0.01), " crust ", snappedf(l.crust, 0.01), " heat ", roundi(l.heat), " water ", roundi(b.amount()) if b else 0, " at ", roundi(b.heat) if b else 0)
		"dye":                                              # dye VESSEL: the colours its water has in the picture and in the sums
			var so := main.kitchen.get_node("Liquids") as Liquids
			var fw: Flow = so.flows.get(thing(w[1]).id)
			if fw:
				print("SAY dye ", w[1], " start ", fw._start, " goal ", fw.goal, " shown ", fw.shown, " picture ", fw.picture().get_image().get_pixel(40, 40), " clear ", fw.clear)
		"flips":
			for pf: PotFlip in DolmaStation.at(main.kitchen).flips.values():
				print("SAY flip a ", snappedf(pf.a, 0.01), " turned ", pf.turned, " up ", snappedf(pf.up, 0.001), " opened ", pf.opened, " fast ", snappedf(pf.fast, 0.01))
			for id: int in DolmaStation.at(main.kitchen).packs:
				var pk: Pack = DolmaStation.at(main.kitchen).packs[id]
				print("SAY ", main.kitchen.thing(id).kind, " holds ", pk.what.size(), " firm ", snappedf(pk.firm(), 0.01), " high ", snappedf(pk.top(), 0.001))
		"off":                                              # off NAME: it stands on the ground out of the way
			thing(w[1]).global_position = Vector3(-3.2, 0.9, -3.0)
			main.kitchen.remove_item(thing(w[1]).id)
		"see":
			print("SEE state ", f.state, " job ", f.job, " over ", f.over.kind if f.over else "", " held ", f.hand().held.name if f.hand().held else "", " cargo ", f.hand().held.cargo.size() if f.hand().held else 0, " on it ", main.kitchen.riders(f.over).map(func(o: Item) -> String: return o.name) if is_instance_valid(f.over) else [], " done ", f.done, " place ", f._place.origin.snappedf(0.001), f._place_ok)
		"ladle":                                            # out of the big pot and onto the table
			OnTable.ladle(main.kitchen)
		"swing":                                            # how far the big pot hangs out of the middle in metres, and what is in it
			for it in main.kitchen.items:
				if it is Hung and it.id != CampTripod.BIG:       # the cooks' own, not the travelers'
					print("SWING ", (it.lean * Hung.LONG).snapped(Vector2.ONE * 0.001), " fast ", snappedf(it.speed.length() * Hung.LONG, 0.01), " lift ", snappedf(it.lift, 0.001), " in it ", main.kitchen.riders(it).map(func(o: Item) -> String: return "%s %s" % [o.kind, (o.global_position - it.global_position).snapped(Vector3.ONE * 0.01)]))
		"make":                                             # make KIND X Y Z [DEGREES]: one more thing
			main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[5]) if w.size() > 5 else 0.0)), Vector3(float(w[2]), float(w[3]), float(w[4]))))
		"find":                                             # find KIND [NUMBER] [S] [FAR]: goes to what grows in the forest and looks at it, FAR metres away
			var ga: Gather = main.kitchen.get_node("Gather")
			for wp in ga.patches:
				if wp.kind == w[1]:
					var n := int(w[2]) if w.size() > 2 else 0
					var pl := wp.middle(n)
					var me := main.kitchen.my_cook()
					var from := (Vector2(0.5, 3.0) - Vector2(pl.x, pl.z)).normalized() * (float(w[4]) if w.size() > 4 else 0.95)
					me.place = main.kitchen.room_for(me.place, Vector2(pl.x, pl.z) + from)
					await _look(func() -> Vector3: return pl, float(w[3]) if w.size() > 3 else 0.5)
					break
		"beside":                                           # beside NUMBER DX DZ [S]: stands there from the thing with that number and looks at it
			var bs := main.kitchen.thing(int(w[1]))
			var mc := main.kitchen.my_cook()
			mc.place = main.kitchen.room_for(mc.place, Vector2(bs.global_position.x + float(w[2]), bs.global_position.z + float(w[3])))
			await _look(func() -> Vector3: return bs.global_transform * Vector3(0, -0.10, -0.60) if bs is Barrow else bs.global_position, float(w[4]) if w.size() > 4 else 0.5)
		"trunk":                                            # trunk NUMBER END [S]: stands at that end of a fallen tree and looks at where the saw goes
			var tr: Trunk = (main.kitchen.get_node("Woods") as Woods).trunks[int(w[1])]
			var tp := tr.global_transform * Vector3(tr.cut_at(int(w[2])), 0.05, 0)
			var tc := main.kitchen.my_cook()
			tc.place = main.kitchen.room_for(tc.place, Vector2(tp.x + tr.global_basis.z.x, tp.z + tr.global_basis.z.z))
			await _look(func() -> Vector3: return tp, float(w[3]) if w.size() > 3 else 0.5)
		"barrow":                                           # barrow LOGS X Z YAW [friend]: the wheelbarrow with so much in it is in your hands there, or a friend sits in it
			var ba := main.kitchen.thing(Woods.BARROW) as Barrow
			for i in int(w[1]):
				ba.add(Timber.whole(300 + i, 0.088 + 0.004 * (i % 3), 0.32))
			var by := main.kitchen.my_cook()
			by.place = Vector2(float(w[2]), float(w[3]))
			by.yaw = float(w[4])
			for h in by.hands:
				main.kitchen.grab(h, ba, load("res://input/jobs/wood_barrow.gd").grip_of(h.side))
			f._go(FlatHands.CARRY)
			if w.size() > 5:
				var fr := main.kitchen.add_cook(77, 1, "")
				fr.place = by.place
				(main.kitchen.get_node("Woods") as Woods)._do_ride(77, ba.id)
		"stick":                                            # stick NUMBER [S]: goes to a stick on the forest floor and looks at it
			var tw := (main.kitchen.get_node("Woods") as Woods).twigs
			var sp := tw.at[int(w[1])].origin
			var sc := main.kitchen.my_cook()
			sc.place = main.kitchen.room_for(sc.place, Vector2(sp.x, sp.z + 0.7))
			await _look(func() -> Vector3: return sp, float(w[2]) if w.size() > 2 else 0.4)
		"forest":                                           # what the forest and all its wood look like here, to compare players
			var wo: Woods = main.kitchen.get_node("Woods")
			var gr: Gather = main.kitchen.get_node("Gather")
			var fi: Fire = main.kitchen.get_node("Fire")
			var n := func(q: Vector3) -> Array: return [snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)]
			var kinds := func(l: Array) -> Array: return l.map(func(t: Timber) -> Array: return [t.log, Array(t.how), snappedf(t.weight(), 0.001)])
			var o := {
				stacks = wo.stacks.map(func(x: WoodStack) -> Array: return kinds.call(x.parts)),
				trunks = wo.trunks.map(func(x: Trunk) -> Array: return [x.off, x.deep.map(func(d: float) -> float: return snappedf(d, 0.002))]),
				hazel = Array(gr.hazel.there) if gr.hazel else [], twigs = hash(wo.twigs.there), twigs_left = wo.twigs.there.count(1),
				plants = gr.patches.map(func(x: WildPatch) -> int: return hash([x.there, x.open])), plants_left = gr.patches.reduce(func(sum: int, x: WildPatch) -> int: return sum + x.there.count(1), 0),
				fire = kinds.call(fi.camp.wood.map(func(x: Hearth.Burning) -> Timber: return x.t)), pieces = {}, trugs = {}, barrow = {}, arms = {}}
			for it in main.kitchen.items:
				if it is WoodPiece:
					o.pieces[str(it.id)] = kinds.call([it.shape])[0] + [n.call(it.global_position)]
				elif it is Trug:
					o.trugs[str(it.id)] = [it.worn, it.things.map(func(x: Dictionary) -> String: return x.kind)]
				elif it is Armful:
					o.arms[str(it.id)] = [kinds.call(it.parts), it.holders.map(func(x: Hand) -> int: return x.cook.peer)]
				elif it is Barrow:
					var rc: Cook = main.kitchen.cooks.get(it.rider)
					o.barrow = {rider = it.rider, parts = kinds.call(it.parts), at = n.call(it.global_position), by = it.holders.map(func(x: Hand) -> int: return x.cook.peer), sits = snappedf(rc.head.distance_to(it.drawn() * (Barrow.SEAT - Barrow.HANDS + Vector3(0, Cook.SITS, -0.02))), 0.01) if rc else 0.0}
			print("FOREST ", w[1] if w.size() > 1 else "", " ", JSON.stringify(o))
		"skin":                                             # skin PART MODEL PICTURE X Y Z [DEGREES] [TILT]: only a shape to look at
			var sk := Paint.part("res://" + w[2], w[1])
			sk.material_override = Paint.mat("res://" + w[3])
			main.add_child(sk)
			sk.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[7]) if w.size() > 7 else 0.0)) * Basis(Vector3.RIGHT, deg_to_rad(float(w[8]) if w.size() > 8 else 0.0)), Vector3(float(w[4]), float(w[5]), float(w[6])))
		"burn":                                             # burn S: the fire is that much later
			for i in int(float(w[1]) * 4.0):
				main.kitchen.get_node("Fire").camp.burn(0.25)
		"bread":                                            # bread ID wrap L W T SHUT | bread ID roll U OPEN TUCK | bread ID flat | bread ID eaten SHARE | bread ID soak X Y Z G
			var b := thing(w[1]) as Flatbread
			match w[2]:
				"wrap": b.wrap(float(w[3]), float(w[4]), float(w[5]), float(w[6]))
				"roll": b.roll_up(float(w[3]), float(w[4]), float(w[5]))
				"flat": b.flat()
				"hang": _hang_up(b)
				"fill": b.put_in({place = Vector3(float(w[3]), 0.0, float(w[4])), length = float(w[5]), width = float(w[6]), thick = float(w[7]), turn = 0.0, grams = 90.0, bites = [], own = PackedByteArray(), by = "play"})
				"marks":                                         # does the bread know where the picture has its points?
					for i in 9:
						for j in 9:
							var q := Vector2((i - 4) / 4.2 * 0.125, (j - 4) / 4.2 * 0.165)
							if q.length() < b._rim_at(q) * 0.97:
								var m := MeshInstance3D.new()
								m.mesh = BoxMesh.new()
								m.mesh.size = Vector3(0.004, 0.004, 0.004)
								b.add_child(m)
								m.transform = b.over_it(Vector3(q.x, 0.001, q.y))
				"eaten": b.eaten_to(float(w[3]))
				"turn": main.kitchen.get_node("Bakery").breads.tell_turn(b, Vector2(float(w[3]), float(w[4])), 0.0, 1)
				"soak": b.soak(b.global_position + Vector3(float(w[3]), float(w[4]), float(w[5])), float(w[6]), Color(0.42, 0.10, 0.03))
				"make": print("BREAD ", main.kitchen.make("flatbread", main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, float(w[6]) if w.size() > 6 else 0.0), Vector3(float(w[3]), float(w[4]), float(w[5])))).id)
		"iron":                                             # iron HEAT: the burger plate is this hot now
			var plate: Item = main.kitchen.items.filter(func(i): return i.kind == "iron_plate")[0]
			main.kitchen.get_node("Frying").irons[plate.id].heat = float(w[1])
			print("PLATE ", plate.id, " ", plate.global_position)
		"bit":                                              # bit X Y Z GRAMS: a small lump of good dough
			var g := float(w[4])
			var b := main.kitchen.make("dough", main.kitchen.new_id(), Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3])))) as Dough
			var by := pow(g / Dough.GRAMS, 1.0 / 3.0)
			b.new = false
			b.mix = {flour = g * 0.61, water = g * 0.38, "~salt" = g * 0.01}
			b.kneaded = 0.9
			b.floury = 0.5
			for i in Dough.N:
				b.x[i] *= by
				b.z[i] *= by
				b.h[i] *= by
			b._weigh(b.grams() / Dough.DENSE * 1e-6)
			b._wet = b.wet()
			b._new_body()
			b._dirty = true
		"rope":                                             # rope X Y Z GRAMS LONG [TURNED BY DEGREES]: dough rolled out this long already
			main.kitchen.get_node("Bakery").sticks.rope(Vector3(float(w[1]), float(w[2]), float(w[3])), float(w[4]), float(w[5]), float(w[6]) if w.size() > 6 else 0.0)
		"halve":                                            # halve NAME NX NY NZ [OFF] [GAP]: a flat cut through it, that way, so far from its middle, and the new piece so far away
			var whole_ := thing(w[1]) as Food
			var side_ := Vector3(float(w[2]), float(w[3]), float(w[4])).normalized()
			var new_: Food = main.kitchen.get_node("Cuts").part(whole_, side_, whole_.global_transform * whole_.heart() + side_ * (float(w[5]) if w.size() > 5 else 0.0))
			if new_ and w.size() > 6:
				new_.global_position += side_ * float(w[6]) * signf(side_.dot(new_.global_position - whole_.global_position))
		"loaf":                                             # loaf X Y Z GRAMS LONG PUFF DONE BROWN [DEGREES] [SHARP]: bread, or dough on its way to it
			main.kitchen.get_node("Bakery").loaves.ready_made(Vector3(float(w[1]), float(w[2]), float(w[3])), float(w[4]), float(w[5]), float(w[6]), float(w[7]), float(w[8]), float(w[9]) if w.size() > 9 else 0.0, {sharp = float(w[10]) if w.size() > 10 else 0.5,
				slits = PackedVector4Array() if w.size() < 12 else ShapedDough.score(w[11], int(w[12])), opened = 1.0})
		"dumplings":                                        # dumplings NAME MANY DONE: so many of them swim in it
			var v := thing(w[1])
			for n in int(w[2]):
				var o: Dumpling = main.kitchen.make("dumpling", main.kitchen.new_id(), v.global_transform * Transform3D(Basis(Vector3.UP, n * 2.0), Vector3(0.03 * sin(n * 2.4), 0.12 + n * 0.03, 0.03 * cos(n * 2.4))))
				o.made_of(thing("dough"), 0.02)
				Morsels.at(main.kitchen).tell(o, {done = float(w[3]), mix = Dough.known(o.mix)})
		"wound":                                            # wound NAME GRAMS LONG [PUFF]: a stick with dough round it
			main.kitchen.get_node("Bakery").sticks.wound(thing(w[1]), float(w[2]), float(w[3]), float(w[4]) if w.size() > 4 else 0.0)
		"browned":                                          # browned SECONDS: every bread on a stick was that long over a good fire, turned all the time
			for b in main.kitchen.items:
				if b is BreadStick and not b.bare():
					for i in int(float(w[1]) * 5.0):
						var h := PackedFloat32Array()
						h.resize(b.brown.size())
						for k in h.size():
							h[k] = 0.62 * (1.0 + 0.10 * sin(k % 8 * 2.4 + k / 8 * 1.9)) * (1.1 - 0.05 * (k / 8))
						Browning.step(b.brown, b.wet, h, 0.2)
						b.done = minf(1.4, b.done + BreadStick.THROUGH * 0.56 * 0.2)
					b.show_baking()
		"sticks":                                           # one line: what is rolled, and what is on the sticks and how brown
			print("STICKS ", JSON.stringify(main.kitchen.get_node("Bakery").sticks.told()))
		"sheet":                                            # sheet X Y Z GRAMS RADIUS [HERB GRAMS]: a dough rolled out this wide
			print("SHEET ", sheet(main.kitchen, Vector3(float(w[1]), float(w[2]), float(w[3])), float(w[4]), float(w[5]), {w[6]: float(w[7])} if w.size() > 6 else {}).id)
		"baked":                                            # what is known about every bread
			for b in main.kitchen.items.filter(func(i): return i is Flatbread and not i.shelved):
				print("BREAD ", b.id, " ", b.global_position, " ", b.how, " blow ", snappedf(b.blow, 0.01), " turned ", b.turned, " turning ", b.turning, " ", b.baking.sum_up() if b.baking else "ready", " up ", b.global_basis.y, " thick ", snappedf(b.thick, 0.0001), " floor ", main.kitchen.floor_under(b) if main.kitchen.has_method("floor_under") else _below(b), " ", main.kitchen.get_node("Bakery").eats(b) if b.baking else "")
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
		"cube":                                             # cube NAME STEP X Z [N]: cut all over into cubes of that size, laid out in rows there. With N only so many, close together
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
			while w.size() > 5 and bits.size() > int(w[5]):
				main.kitchen.vanish(bits.pop_back())
			var apart := 0.045 if w.size() < 6 else float(w[2]) * 1.35
			for i in bits.size():
				var p := Vector2(float(w[3]) + (i % 5) * apart, float(w[4]) + int(i / 5.0) * apart)
				var low := 0.0
				for q in bits[i]._pts:
					low = minf(low, q.y)
				bits[i].global_transform = Transform3D(Basis(), Vector3(p.x, main.kitchen.top_at(p) - low + 0.001, p.y))
				bits[i].reset_physics_interpolation()
			print("cube: %d pieces" % bits.size())
		"spear":                                            # spear N KIND KIND ...: loose pieces of these foods, one of each in turn, on to skewer N until it is full
			var sk: Skewer = main.kitchen.thing(Manqal.iron(int(w[1])))
			if sk.shelved:
				_irons(main.kitchen.get_node("Manqal"))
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
			var li: Liquids = main.kitchen.get_node("Liquids")
			li.brews[thing(w[1]).id] = Brew.new(what, float(w[2]))
			if li.flows.has(thing(w[1]).id):                          # and it looks like that at once
				li.flows[thing(w[1]).id].begin(li.brews[thing(w[1]).id].colour())
		"lay":                                              # lay NAME X Y Z [DEGREES]: it stands there now, turned as it was or like this
			var it := thing(w[1])
			it.empty_out()
			it.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[5]))) if w.size() > 5 else Basis(it.global_basis.get_rotation_quaternion()), Vector3(float(w[2]), float(w[3]), float(w[4])))
			it.reset_physics_interpolation()
		"guest":                                            # guest [KIND]: a traveler comes; nobody else does
			main.kitchen.get_node("Guests").coming = false
			main.kitchen.get_node("Guests").next_kind = w[1] if w.size() > 1 else ""
			main.kitchen.get_node("Guests").call_one()
		"wish":                                             # wish WHAT WORD...: this is what the first traveler wants, and the slip says so; wish: what came of it
			var e: Evening = main.kitchen.get_node("Evening")
			for n: int in e.slips:
				if w.size() > 1:
					e.slips[n].want = {what = [w[1]]}
					e.slips[n].say = " ".join(w.slice(2))
					e.papers._write(n)
				print("SLIP ", e.slips[n])
				break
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
		"opening":                                          # legs whose bone is just being taken out, and how far that is
			for o: Object in main.kitchen.get_node("Cuts").boning._open.values():
				print("OPENING %.2f" % o.way)
		"opens":                                            # opens NAME KIND: from now on it can become that, as a carp can become an opened one
			var o: Food = thing(w[1])
			o.traits = o.traits.duplicate()
			o.traits.back = {line = PackedVector3Array([Vector3(0, 0.05, -0.1), Vector3(0, 0.05, 0.1)]), deep = 0.02, opens = w[2]}
		"becomes":                                           # becomes NAME: and now it does
			print("TURN ", main.kitchen.get_node("Cuts").turn_into(thing(w[1]), thing(w[1]).traits.back.opens))
		"draw":                                             # from here to the next shot every frame is drawn: water that is stirred needs that
			RenderingServer.render_loop_enabled = true
		"movie":                                            # from here on every frame is drawn: for --write-movie
			RenderingServer.render_loop_enabled = true
			print("FILM from picture ", Engine.get_process_frames())
		"clear":                                            # the counter as in the real game: no loose vegetables
			for it: Item in main.kitchen.items.duplicate():
				if it is Food and it.id < 1000:
					main.kitchen.vanish(it)
		"face":                                             # face [S]: look at the first traveler
			var t: Traveler = main.kitchen.get_node("Guests").who.values()[0]
			await _look(func() -> Vector3: return t.global_transform * t.puppet.joint("head"), float(w[1]) if w.size() > 1 else 0.3)
		"before":                                           # before M [SIDE]: stand so far before the first traveler's hands
			var g: Guests = main.kitchen.get_node("Guests")
			var t: Traveler = g.who.values()[0]
			var to := g.wants_at(t)
			var out_of := (t.global_transform.basis * Vector3.FORWARD) * float(w[1]) + (t.global_transform.basis * Vector3.RIGHT) * (float(w[2]) if w.size() > 2 else 0.0)
			main.kitchen.my_cook().place = Vector2(to.x + out_of.x, to.z + out_of.z)
			main.kitchen.my_cook().yaw = atan2(out_of.x, out_of.z)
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
func _kitchen(w: Array) -> void:
	var k: Kitchen = main.kitchen
	var j := k.get_node("Journey") as Journey
	var kc := j.kitchen_cart
	var e := k.get_node("Evening") as Evening
	var g := k.get_node("Guests") as Guests
	match w[1]:
		"ready":                                            # the first fire burns and the roof is on the cart
			j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}, roof = Journey.DONE})
		"lead":
			g.coming = false
			g.call_one("kitchen")
			e.gifts.bring(0, "kitchen")
		"pay":
			e.gifts._in_bowl(0, int(w[2]))
		"home":                                             # everybody who eats has gone. On every device
			e._send_home()
		"stage":
			while kc.stage < int(w[2]):
				await get_tree().process_frame
		"far":                                              # kitchen far METRES: the old cart is pushed so far
			while kc.back < float(w[2]) and kc.stage == KitchenComes.FREE:
				await get_tree().process_frame
		"do":
			kc.act(w[2], w.slice(3).map(func(a: String) -> Variant: return a == "yes" if a in ["yes", "no"] else int(a) if a.is_valid_int() else float(a)))
		_:
			var there := {}
			for it in k.items:
				if it.holders.is_empty() and it.is_visible_in_tree() and it.global_position.y > -5.0:
					there[str(it.id)] = [it.kind, snappedf(it.global_position.x, 0.01), snappedf(it.global_position.y, 0.01), snappedf(it.global_position.z, 0.01)]
			var at := func(n: Node3D) -> Array: return [snappedf(n.global_position.x, 0.01), snappedf(n.global_position.z, 0.01), snappedf(n.global_rotation.y, 0.01)] if n else []
			print("KITCHEN ", w[1], " ", JSON.stringify({stage = kc.stage, held = kc.held_up(), pulls = kc.pulls, hitched = kc.hitched, back = snappedf(kc.back, 0.01), s = snappedf(kc.s, 0.01), high = snappedf(kc.high, 0.01), stowed = kc.stowed.map(func(q: float) -> float: return snappedf(q, 0.01)),
				new = at.call(kc.cart), old = at.call(j.cart), horse = at.call(kc.horse if is_instance_valid(kc.horse) else null), tables = k.tables.map(func(t: Table) -> Array: return [t.spot, t.at.snappedf(0.01), t.half]),
				blocks = k.blocks.size(), coins = e.coins, owned = e.gifts.owned, slots = e.gifts.slots.slice(0, 2).map(func(q: Dictionary) -> Array: return [q.get("id", ""), q.get("paid", 0)]), warm = Journey.warm(),
				crates = (k.get_node("Pantry") as Pantry).crates.map(func(c: Pantry.Crate) -> Array: return [c.kind, c.position.snappedf(0.01), c.ids, c.places.map(func(p: Transform3D) -> Vector3: return p.origin.snappedf(0.02))]), items = there}))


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
	for part: String in ["Woods", "Fire", "Gather"]:             # with everything under them, but only what counts every frame
		for n: Node in [k.get_node(part)] + k.get_node(part).find_children("*", "", true, false):
			if n.has_method("_process"):
				var name_ := "%s %s" % [part, n.get_script().get_global_name() if n.get_script() else n.get_class()]
				var was: float = out.get(name_, 0.0)
				time.call(name_, 40, func() -> void: n._process(0.016))
				out[name_] = snappedf(out[name_] + was, 0.001)
	print("BENCH ", out)
	await _draws("bench")


func _whose() -> void:
	var cam: Camera3D = main.view.view.get_camera_3d()
	var planes := cam.get_frustum()
	var out := {}
	for n: Node in main.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or g.get_viewport() != main.view.view:
			continue
		var box := g.global_transform * g.get_aabb()
		var gone: bool = g.visibility_range_end > 0.0 and cam.global_position.distance_to(box.get_center()) > g.visibility_range_end
		for pl: Plane in planes:
			gone = gone or pl.is_point_over(box.get_support(-pl.normal))
		if gone:
			continue
		var m: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
		var times: int = 1 if not g is MultiMeshInstance3D else g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		if m == null or times == 0:
			continue
		var tris := 0
		for i in m.get_surface_count():
			tris += (m.surface_get_array_index_len(i) if m is ArrayMesh and m.surface_get_array_index_len(i) > 0 else m.surface_get_array_len(i) if m is ArrayMesh else (m.get_mesh_arrays()[Mesh.ARRAY_INDEX].size() if m is PrimitiveMesh else 0)) / 3 * times
		var top: Node = g
		while top.get_parent() and top.get_parent() != main and top.get_parent() != main.kitchen and top.get_parent() != main.view.view:
			top = top.get_parent()
		var who: String = "item %s" % top.kind if top is Item else String(top.name)
		if OS.has_environment("DEEP") and not top is Item:      # every single one of them
			var mt: Material = g.material_override if g.material_override else m.surface_get_material(0)
			who = "%s/%s mat %s vis %s" % [top.name, top.get_path_to(g), mt.get_instance_id() % 100000 if mt else 0, g.cast_shadow]
		var l: Array = out.get_or_add(who, [0, 0])
		l[0] += m.get_surface_count()
		l[1] += tris
	var names := out.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return out[x][0] > out[y][0])
	var all := [0, 0]
	for x: String in names:
		all[0] += out[x][0]
		all[1] += out[x][1]
	print("WHOSE all ", all)
	for x: String in names.slice(0, 400):
		print("WHOSE %4d %7d %s" % [out[x][0], out[x][1], x])


## hides one after another and asks the renderer what is missing then
func _costs() -> void:
	RenderingServer.render_loop_enabled = true
	var r: RID = main.view.view.get_viewport_rid()
	var ask := func() -> Array:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var n := []
		for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			n.append(RenderingServer.viewport_get_render_info(r, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
			n.append(RenderingServer.viewport_get_render_info(r, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		return n
	main.get_tree().paused = true
	var groups := {}
	for g: Node in main.kitchen.get_children() + main.view.view.get_children() + main.find_children("*", "Clearing", true, false):
		if g is Clearing:
			for x in g.get_children():
				if x is GeometryInstance3D and x.visible:
					var what: Mesh = x.multimesh.mesh if x is MultiMeshInstance3D and x.multimesh else x.mesh if x is MeshInstance3D else null
					var called := String(x.name) if not String(x.name).begins_with("@") else "a sort of %d triangles" % (what.get_faces().size() / 3) if what else String(x.name)
					(groups.get_or_add("camp: " + called, []) as Array).append(x)
		elif g is Node3D and not g is Camera3D and g.visible and g != main.kitchen and g.find_children("*", "Clearing", true, false).is_empty():
			(groups.get_or_add("item " + g.kind if g is Item else String(g.name), []) as Array).append(g)
	var full: Array = await ask.call()
	print("COSTS all ", full)
	var out := []
	for k: String in groups:
		for n: Node3D in groups[k]:
			n.visible = false
		var now: Array = await ask.call()
		for n: Node3D in groups[k]:
			n.visible = true
		if now != full:
			out.append([full[0] - now[0] + full[2] - now[2], full[1] - now[1], full[3] - now[3], k, groups[k].size()])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for o: Array in out:
		print("COSTS %4d draws %7d triangles %6d in the shade  %s (%d)" % o)
	main.get_tree().paused = false


## how much there is to draw from here
func _draws(from: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for v in [main.view.view, get_viewport()]:
		var r: RID = v.get_viewport_rid()
		print("DRAWS ", from, " ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow draws ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.viewport_get_render_info(r, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	print("MEMORY textures ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " MB, buffers ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, " MB")


var _paces: Array[float] = []
var _pace_at := 0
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
		if not is_instance_valid(c) or not is_instance_valid(f):       # the connection broke meanwhile: look again as the new cook
			while main.kitchen.my_cook() == null or main.kitchen.flat == null:
				await get_tree().process_frame
			await _look(at, secs)
			return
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
			out["bread %d" % it.id] = {shut = mq.wraps.shuts[it.id].goal, rolled = mq.wraps.shuts[it.id].tube_goal, open = mq.wraps.shuts[it.id].open, holds = fill.things().size() if fill else 0, x = it.global_position.x, z = it.global_position.z}
	var hot := 0.0
	for x in mq.coals.hot:
		hot += x / mq.coals.hot.size()
	out.coals = {hot = hot}
	return out


## a bread over a skewer that nobody sees, for a while
static func sheet(k: Kitchen, at: Vector3, g: float, r: float, more := {}) -> Dough:
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), at)) as Dough
	d.new = false
	d.mix = {flour = g * 0.61, water = g * 0.38, "~salt" = g * 0.01}
	d.mix.merge(more)
	d.kneaded = 0.85
	d.floury = 0.5
	for i in Dough.N:
		d.x[i] *= r / Dough.ROUND
		d.z[i] *= r / Dough.ROUND
		d.h[i] = 0.004 if i > Dough.N - 1 - Dough.SPOKES else 0.006
	d._weigh(d.grams() / Dough.DENSE * 1e-6)
	d._wet = d.wet()
	d._new_body()
	d._specks()
	d._dirty = true
	return d


func _below(b: Item) -> float:
	var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * 0.05, b.global_position + Vector3.DOWN * 0.1)
	q.exclude = [b.get_rid()]
	var h := b.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if h else 0.0


func _hang_up(b: Flatbread) -> void:
	b.freeze = true
	var there := b.global_transform
	for i in 900:
		if not is_instance_valid(b):
			return
		b.global_transform = there
		b.hang(Vector3(0, 0, -0.1), Vector3(0, 0, 0.1), 0.014)
		await get_tree().process_frame
	b.freeze = false


## comes after everything else in a frame
class Last extends Node:
	var says: Callable

	func _process(_dt: float) -> void:
		says.call()


func _at_the_end(says: Callable) -> Node:
	var n := Last.new()
	n.says = says
	n.process_priority = 1000000
	add_child(n)
	return n


func _map(title: String) -> void:
	var f := main.kitchen.flat
	RenderingServer.force_draw(true, 0.02)
	var pic := get_viewport().get_texture().get_image()
	var many := {}
	var step := 6
	f.by_finger = true
	for y in range(step / 2, 360, step):
		for x in range(step / 2, 640, step):
			f.at = Vector2(x, y)
			f._see()
			var what := "%s %s" % [f._job.get_script().resource_path.get_file().get_basename() if f._job else "-", f.job]
			many[what] = many.get(what, 0) + 1
			if f.job == "":
				continue
			var c := Color.from_hsv(fposmod(what.hash() * 0.0000137, 1.0), 1.0, 1.0)
			var k := pic.get_width() / 640.0
			pic.fill_rect(Rect2i(Vector2i(Vector2(x - 1, y - 1) * k), Vector2i(Vector2(2, 2) * k)), c)
	f.by_finger = false
	var names := many.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return many[a] > many[b])
	for n: String in names:
		print("MAP %s: %s %d #%s" % [title, n, many[n], Color.from_hsv(fposmod(n.hash() * 0.0000137, 1.0), 1.0, 1.0).to_html(false)])
	pic.save_png(out.path_join(title + ".png"))
