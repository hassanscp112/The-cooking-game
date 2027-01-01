extends "res://tests/play.gd"
## One of up to four cooks in the check friends.sh: does what a script says, with real hands, see tests/play.gd. More commands:
##   cart DIR         a new cart from the beginning, saved in there      calm    early in the evening of the third day, and nobody comes by themselves
##   fast N           time goes N times as fast                          coins N this much is in the jar (the host says so)
##   guest KIND [ID]  a traveler comes, maybe with something on its back serve N a good soup stands beside the slip of the Nth
##   need WHAT [N]    waits until this device sees it: sits N, heap, jar N, waits I, paid I, loose I, owned ID, pages N, dark, morning, cooks N
##   aim WHAT [I]     looks at it: jar, heap, bundle I, thing I (a loose one), flag I, lamp I, floor X Z
##   thing I          says where the loose one is. empty: lets go                        rename NAME   the newest page
##   back KIND        a traveler comes back for the newest dish in the book          need asked   its slip is here, with the drawing
##   child KIND WISH  somebody comes whose slip is a child's, see Kids.ALL
##   liked N         one more has eaten the first dish of the book: 0 loved it, 1 all right, 2 didn't like it (the host says so)
##   flag NAME        and on another device: after NAME
##   eve WORD         one line about the whole evening, to compare the devices
##   road DIR         like cart, but a journey                           kit ID   on the host: it is brought, paid, untied and carried to its flag, the short way
##   lying WORD       one line about what lies and stands about, to compare the devices

const PATIENCE := 42.0                                       # real seconds

var _quiet := false
var _asked := {}                                             # what somebody asked for out of the book, in its last words
var _drew := ""                                              # and what a child has drawn


func _process(dt: float) -> void:
	super(dt)
	if _quiet:
		_evening().guests().crowd.on = false
	for s: Dictionary in _evening().slips.values() if main.kitchen else []:
		if s.get("page_asked", ""):
			_asked = {say = s.say, dish = Meal.rough(_evening().page_of(s.page_asked).get("dish", {}))}
		if s.get("draws", ""):
			_drew = "%s %s" % [s.by, s.draws]


func _evening() -> Evening:
	return main.kitchen.get_node("Evening")


func _sees(w: PackedStringArray) -> bool:
	var e := _evening()
	var g := e.guests()
	var i := int(w[2]) if w.size() > 2 else 0
	var slot: Dictionary = e.gifts.slots[clampi(i, 0, 1)]
	match w[1]:
		"sits":
			return g.who.has(i) and g.who[i].state == "waiting" and e.slips.has(i) and e._seen[i].slip
		"heap":
			return not e.purse.heaps.is_empty()
		"jar":
			return e.coins >= i
		"waits", "loose":
			return slot.get("how", "") == w[1]
		"paid":
			return e.gifts.paid(i)
		"owned":
			return w[2] in e.gifts.owned
		"pages":
			return e.pages.size() >= i
		"asked":
			return _asked.get("dish", []).size() > 0
		"dark":
			return e.dark
		"morning":
			return Day.number > 3
		"cooks":
			return main.kitchen.cooks.size() >= i
	return false


func _place(w: PackedStringArray) -> Vector3:
	var e := _evening()
	var i := int(w[2]) if w.size() > 2 else 0
	match w[1]:
		"jar":
			return e.purse.jar.global_position + Vector3.UP * 0.1
		"heap":
			return e.purse.heaps.values()[0][0] + Vector3.UP * 0.004 if e.purse.heaps else Vector3(0, 1, 0.5)
		"bundle":
			return e.gifts.middle(i)
		"thing":
			var it := main.kitchen.thing(Gifts.FIRST + i)
			return it.global_position + Vector3.UP * 0.12 if it else Vector3.ZERO
		"flag":
			return e.gifts.place(e.gifts.slots[i].id).origin if e.gifts.slots[i] else Vector3.ZERO
		"lamp":
			return Clearing.LAMPS[i]
	return Vector3(i, 0, float(w[3]))


static func _xyz(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"cart":
			Saved.dir = out.path_join(w[1]) + "/"
			Saved.start_new(false)
		"road":
			Saved.dir = out.path_join(w[1]) + "/"
			Saved.start_new(false, true)
		"kit":
			var y := _evening().gifts
			y.bring(0, w[1])
			while y.slots[0].get("how", "") != "waits":
				await get_tree().process_frame
			var price: int = Worth.gift(w[1]).price
			_evening()._all(_evening()._into_jar, [PackedInt32Array(), price, price])
			y._in_bowl(0, price)
			y.cut(0)
			while k.thing(Gifts.FIRST) == null:
				await get_tree().process_frame
			k.thing(Gifts.FIRST).global_position = y.place(w[1]).origin + Vector3.UP * 0.02
			while not w[1] in y.owned:
				await get_tree().process_frame
		"elsewhere":                                         # salt and a bowl where the coals belong, and both tables that come later get another place. On the host
			var m := k.get_node("Moves") as Moves
			m.cart.send("tray", Transform3D(Basis(), Places.on_counter("pot").origin))
			var b: Item = k.of("bowl")[0]
			b.global_position = Places.on_counter("basket").origin + Vector3.UP * 0.004
			for s: Array in [["stoves", Vector2(-2.6, -12.0), 0.3], ["cutting", Vector2(1.9, -11.6), 2.6]]:
				m.goes(s[0], Moves.flat(s[1], s[2]))
				m._say_place.rpc(s[0], s[1].x, s[1].y, s[2])
		"lying":
			var all := {}
			var where := {}
			var cart := (k.get_node("Moves") as Moves).cart
			for p: String in OnCart.ALL:
				if cart.here(p):
					where[p] = _xyz(cart.line(p).at.origin)
			for it in k.items:
				if (it.id < 7000 or it.id >= 39500 and it.id < 39900) and not it is Food and it.kind != "walnut" and it.global_position.y > -10.0:
					var at := it.global_position if it is Trug else it.home.origin
					where[str(it.id)] = _xyz(it.global_position)
					all[str(it.id)] = [it.kind] + [at.x, at.y, at.z].map(func(x: float) -> String: return "%.2f" % x)
			var l: Liquids = k.get_node("Liquids")
			print("LYING %s " % w[1], JSON.stringify({things = all, where = where, tables = k.tables.map(func(t: Table) -> String: return t.spot), coals = l.embers.beds.map(func(b: Node3D) -> bool: return b.visible), rest = ToolRest.alone,
				laid = k._laid.map(func(p: Array) -> int: return p[1]), full = l.brews.keys().filter(func(id: int) -> bool: return k.thing(id) != null and l.brews[id].amount() > 50.0).map(func(id: int) -> Array: return [id, l.brews[id].parts.keys()])}, "", true))
		"calm":
			(k.get_node("Guests") as Guests).coming = true
			await get_tree().process_frame
			await get_tree().process_frame
			var day: Day = k.get_node("Day")
			day.set_to(18.0, 3)
			_quiet = true
		"fast":
			Engine.time_scale = float(w[1])
		"coins":
			var e := _evening()
			e._all(e._into_jar, [PackedInt32Array(), int(w[1]), int(w[1])])
		"guest":
			var g := _evening().guests()
			if w.size() > 2:
				_evening().gifts.bring(_evening().gifts.room(), w[2])
			g.next_kind = w[1]
			g.next_kids = []
			g.call_one(w[2] if w.size() > 2 else "")
			g.next_kind = ""
		"serve":
			var e := _evening()
			var n := int(w[1])
			e.slips[n].want = {}
			e.slips[n].erase("no")
			var b: Item = k.items.filter(func(q: Item) -> bool: return q.kind == "bowl")[n - 1]
			b.global_transform = Transform3D(Basis(), Vector3(Evening.SPOTS[e.slips[n].spot] + 0.02, Kitchen.TOP + 0.002, Places.front("bowls")))
			b.reset_physics_interpolation()
			var l: Liquids = k.get_node("Liquids")
			l.brews[b.id] = Brew.new({water = 330.0, broth = 60.0, carrot = 60.0, onion = 40.0}, 64.0)
			l.brews[b.id].melted["~salt"] = l.brews[b.id].amount() * 0.0075
			l._changed = true
		"back":
			var e := _evening()
			var p: Dictionary = e.pages[-1]
			e.guests().next_kind = w[1]
			e.guests().next_kids = []
			var n := e.guests().call_one()
			e.guests().next_kind = ""
			var spot := e._free_spot()
			e.slips[n] = {id = "page", want = {like = p.dish}}
			e._all(e._slip, [n, Wishes.BACK.any[0] % p.name, w[1], spot, p.key])
		"order":                                             # order KIND MEAL: somebody comes and wants this one meal, see Orders.ALL. On the host
			var e := _evening()
			e.guests().next_kind = w[1]
			e.guests().next_kids = []
			var n := e.guests().call_one()
			await get_tree().process_frame
			await get_tree().process_frame
			var o := Orders.order(w[2])
			e.slips[n].merge({want = {order = o}}, true)
			e.slips[n].erase("no")
			e._all(e._slip, [n, o.name + ".", w[1], e.slips[n].spot, "", "", o])
		"answer":                                            # answer N: what it says to a dish that is nearly the one it has ordered. On the host
			var e := _evening()
			e._all(e._verdict, [int(w[1]), "Nearly.", 6, "pleased", "all", {}, e.slips[int(w[1])].order.of.map(func(k_: String) -> bool: return k_ != e.slips[int(w[1])].order.of[-1])])
		"orders":                                            # what every slip on the counter says
			var e := _evening()
			var all := []
			for n: int in e.slips:
				if e.slips[n].get("order", {}):
					all.append([n, e.slips[n].order.name, e.slips[n].order.of, e.slips[n].get("right", []), e.remembers(n).get("what", "")])
			print("ORDERS ", JSON.stringify(all))
		"child":                                             # somebody comes with a child's slip: child KIND WISH, see Kids.ALL
			var e := _evening()
			e.guests().next_kind = "sleeper"
			e.guests().next_kids = []
			var n := e.guests().call_one()
			e.guests().next_kind = ""
			var wish: Dictionary = Kids.ALL[w[2]]
			var spot := e._free_spot()
			e.slips[n] = {id = "kid " + w[2], want = wish.want}
			e._all(e._slip, [n, wish.get("say", ""), w[1], spot, "", wish.get("draws", "")])
		"need":
			var until := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
			while not _sees(w):
				if Time.get_ticks_msec() > until:
					print("NEVER SEEN: ", c)
					return
				await get_tree().process_frame
			print("T%.1f sees %s" % [Time.get_ticks_msec() / 1000.0, " ".join(w.slice(1))])
		"aim":
			await _look(_place.bind(w), 0.3)
			print("AIM %s job %s over %s" % [w[1], k.flat.job, k.flat.over.kind if k.flat.over else "-"])
		"flag":                                              # flag NAME ... after NAME: one device waits for another
			FileAccess.open(out.path_join("../" + w[1] + ".flag"), FileAccess.WRITE).store_8(1)
		"after":
			while not FileAccess.file_exists(out.path_join("../" + w[1] + ".flag")):
				await get_tree().process_frame
		"thing":                                             # where the loose one is, and in whose hands
			var it := k.thing(Gifts.FIRST + int(w[1]))
			print("THING ", [it.global_position.snappedf(0.01), it.boss, it.shelved, snappedf(it.quiet, 0.01), it.holders.size(), it.freeze, k.my_cook().place, k.flat.job] if it else "none", " wants ", _place(PackedStringArray(["", "flag", w[1]])).snappedf(0.01))
		"empty":
			k.release(k.flat.hand())
		"rename":
			var e := _evening()
			if e.pages:
				e.rename(e.pages[-1].key, " ".join(w.slice(1)))
		"liked":                                            # somebody more has eaten the first dish of the book
			_evening()._all(_evening()._counted, [_evening().pages[0].key, int(w[1])])
		"eve":
			var e := _evening()
			var slips := e.slips.keys()
			slips.sort()
			var owned := e.gifts.owned.duplicate()
			owned.sort()
			print("EVE %s " % w[1], JSON.stringify({coins = e.coins, tag = e.purse.shown, today = e.today, heaps = e.purse.heaps.keys(), slips = slips, owned = owned, slots = e.gifts.slots.map(func(s: Dictionary) -> String: return "%s %s %s" % [s.id, s.paid, s.how] if s else "-"),
				pages = e.pages.map(func(p: Dictionary) -> String: return "%s: %s" % [p.key, p.name]), ate = e.pages.map(Meal.ate), asked = _asked, drew = _drew, dark = e.dark, day = Day.number, on = e.on, crates = ",".join((k.get_node("Pantry") as Pantry)._here)}, "", true))
			var home := Saved._from_friends()
			print("HOME ", JSON.stringify(home.map(func(p: Dictionary) -> String: return "%s %s" % [p.name, Meal.ate(p)])))
		_:
			await super(c)
