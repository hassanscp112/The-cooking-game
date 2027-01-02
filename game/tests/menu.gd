extends Node
## Checks the start, the slate and the settings without a screen:
##   godot --headless --fixed-fps 60 res://tests/menu.tscn

var main := Main.new()
var bad := 0
var good := 0
var _at := Vector2.ZERO


func _ready() -> void:
	Saved.dir = "user://menu-test/"                         # not the cart of whoever plays on this device
	_no_carts()
	_kept()
	_marks()
	_letters()
	main.lively = true
	Saved.dir = "user://test_%d/" % OS.get_process_id()      # not the cart somebody cooks with here
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	Settings.keep = false
	Net.pals = load("res://tests/pals_stand_in.gd").new()
	await wait(1.0)
	await _credits()
	await _start()
	await _pause()
	await _heard()
	await _friends()
	await _join()
	_no_carts()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
		print("WRONG: ", what, "  ", more)


## a letter nobody has rolled yet would only leave a gap in the soup
func _letters() -> void:
	for w: String in Title.MOODS:
		var none := Array(w.replace(" ", "").split("")).filter(func(c: String) -> bool: return Letters._strokes(c).is_empty())
		check("every letter of %s is there" % w, none.is_empty(), none)


# ------------------------------------------------------------ helpers

func _mouse(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.relative = at - _at
	_at = at
	Input.parse_input_event(e)
	await get_tree().process_frame


func _button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = _at
	e.global_position = _at
	Input.parse_input_event(e)
	await get_tree().process_frame


func _finger(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.05)


func _key(what: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = "ui_" + what
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


## the middle of a word in the soup, on the window
func _word(w: String) -> Vector2:
	var p := Vector3.ZERO
	var n := 0
	for l in main.title._letters:
		if main.title.words[l.word] == w:
			p += l.node.global_position
			n += 1
	return main.title_cam.unproject_position(p / n) / Vector2(main.view.view.size) * Vector2(get_window().size)


## a click on a word after which other words come up
func _choose(w: String) -> void:
	await _mouse(Vector2(5, 5))
	await _mouse(_word(w))
	await _button(true)
	await _button(false)
	await wait(1.2)


func _pot() -> int:
	return CampTripod.BIG


# ------------------------------------------------------------ the checks

func _kept() -> void:
	Settings.begin()
	Settings.now = Settings.USUAL.duplicate()                # whatever this device's own are
	check("nothing set: the game is as it was made", is_equal_approx(Settings.turn(), 1.0) and is_equal_approx(Settings.light(), 1.0) and is_equal_approx(Settings.button(), 1.0) and absf(Settings.loud(8.0)) < 0.01)
	Settings.file = "user://settings-test.cfg"
	Settings.keep = true
	Settings.put("look", 8.0)
	Settings.put("name", "Tester")
	Settings.now = Settings.USUAL.duplicate()
	Settings._read = false
	Settings.begin()
	check("settings are there again the next time", Settings.now.look == 8.0 and Settings.now.name == "Tester", Settings.now)
	check("friends read the name one has set", Net.my_name() == "Tester")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.now = Settings.USUAL.duplicate()
	Settings.keep = false


## No picture may have a cross in it. That is a dot with neighbours on all four sides and empty corners, and also an arrow with a thin
## line behind its head: small as they are, it looks like one lying down.
func _marks() -> void:
	for n: String in Marks.PICTURES:
		var rows: Array = Marks.PICTURES[n]
		check("the lines of the picture %s are equally long" % n, rows.all(func(r: String) -> bool: return r.length() == rows[0].length()))
		check("no cross in the picture " + n, not _cross(rows))
	check("the check finds an arrow with a line", _cross(["...#.....", "..##.....", ".########", "..##.....", "...#....."]))
	check("the check finds a plain cross", _cross(["..#..", "..#..", "#####", "..#..", "..#.."]))


func _cross(rows: Array) -> bool:
	var on := func(p: Vector2i) -> bool: return p.y >= 0 and p.y < rows.size() and p.x >= 0 and p.x < rows[0].length() and rows[p.y][p.x] == "#"
	for y in rows.size():
		for x: int in rows[0].length():
			var p := Vector2i(x, y)
			if not (on.call(p) and [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].all(func(d: Vector2i) -> bool: return on.call(p + d))):
				continue
			if not [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)].any(func(d: Vector2i) -> bool: return on.call(p + d)):
				return true
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var side := Vector2i(d.y, d.x)
				var thin := 0
				for i in range(1, 9):
					if not on.call(p + d * i):
						break
					thin = thin + 1 if not on.call(p + d * i + side) and not on.call(p + d * i - side) else 0
				if thin >= 3:
					return true
	return false


func _start() -> void:
	var t := main.title
	check("the game starts at the pot", t.on and not main.cooking)
	await wait(2.5)
	var soup: Liquids = main.kitchen.get_node("Liquids")
	var real := t._kept
	check("the words swim in a soup of their own", soup.brews[_pot()] == t._own and real != null and real != t._own)
	for w: String in t.words:
		await _mouse(_word(w))
		await _mouse(_word(w) + Vector2(1, 0))
		check("pointing at " + w, t.over == w, t.over)
	var far := 0.0
	for i in 40:                                             # stirring like mad
		await _mouse(_word("JOIN").lerp(_word("QUIT"), 0.5 + 0.5 * sin(i * 0.7)) + Vector2(0, 40 * cos(i * 0.9)))
		for l in t._letters:
			far = maxf(far, l.p.distance_to(l.home))
	check("one can stir them, but always read them", far > 0.004 and far < 0.05, far)
	await _mouse(Vector2(5, 5))
	check("beside the pot is nothing", t.over == "")
	await wait(1.0)
	await _key("down")
	check("keys: the first word", t.over == t.words[0], t.over)
	await _key("down")
	check("keys: the next word", t.over == t.words[1], t.over)
	await _key("accept")
	await wait(0.4)
	check("Join opens the slate", main.hud.board.page == "join", main.hud.board.page)
	await _key("cancel")
	check("one step back, and the slate is gone", not main.hud.board.open())
	await wait(0.5)
	await _choose("COOK")
	check("a new cart: a journey, or the endless one", t.words == (["JOURNEY", "ENDLESS", "BACK"] as Array[String]) and t.on, t.words)
	for w: String in t.words:
		await _mouse(_word(w))
		await _mouse(_word(w) + Vector2(1, 0))
		check("pointing at " + w, t.over == w, t.over)
	await _choose("ENDLESS")
	check("the endless one: an empty cart or a full one", t.words == (["EMPTY CART", "FULL CART", "BACK"] as Array[String]) and t.on, t.words)
	for w: String in t.words:
		await _mouse(_word(w))
		await _mouse(_word(w) + Vector2(1, 0))
		check("pointing at " + w, t.over == w, t.over)
	await _key("cancel")
	await wait(1.2)
	check("Esc: one step back", t.words.has("ENDLESS"), t.words)
	await _key("cancel")
	await wait(1.2)
	check("Esc: the first words again", t.words.has("COOK"), t.words)
	var g: Guests = main.kitchen.get_node("Guests")
	var e: Evening = main.kitchen.get_node("Evening")
	var sat := g.who.values()
	var at := _spots(g)
	await _choose("COOK")
	await _choose("ENDLESS")
	await _choose("FULL CART")
	check("does somebody have to show you how to cook?", t.words == (["TEACH ME", "I CAN COOK", "BACK"] as Array[String]) and t.on and main.hud._asks != "", t.words)
	for w: String in t.words:
		await _mouse(_word(w))
		await _mouse(_word(w) + Vector2(1, 0))
		check("pointing at " + w, t.over == w, t.over)
	await _mouse(_word("I CAN COOK"))
	await _button(true)
	await _button(false)
	await wait(0.6)
	check("up from the pot", t.flying() and main.cooking)
	await wait(1.6)
	check("and into the cook's eyes", not t.on and main.view.view.get_camera_3d() == main.kitchen.my_cook().camera)
	check("the real soup is back in the pot", absf(soup.brews[_pot()].amount() - real.amount()) < 30.0 and soup.brews[_pot()].bits == real.bits and soup.really.is_empty(), [soup.brews[_pot()].everything(), real.everything()])
	check("the same two sit there and are the first guests", g.who.size() == 2 and g.who.values().all(func(w: Traveler) -> bool: return w in sat and w.state == "waiting" and w.sitting > 0.9) and _spots(g) == at, [_spots(g), at])
	check("each has told a slip", e.slips.size() == 2 and g.who.keys().all(func(n: int) -> bool: return e.slips.has(n)), e.slips.keys())


func _pause() -> void:
	var h := main.kitchen.my_cook().hands[0]
	await _key("cancel")
	await wait(0.5)
	check("Esc: the slate", main.hud.board.page == "pause" and main.hud.paused())
	check("only two mittens at a time", not h.visible)
	await _key("cancel")
	await wait(0.4)
	check("Esc again: cook on", not main.hud.paused() and h.visible and not main.hud.board.visible)
	main.hud.show_pause(true)
	await wait(0.4)
	for i in 4:
		await _key("down")
	await _key("accept")
	await wait(0.2)
	check("five lines down are the settings", main.hud.board.page == "settings", main.hud.board.page)
	await _key("cancel")
	check("back to the first page", main.hud.board.page == "pause")
	main.hud.board.put_away()
	await wait(0.4)
	main.leave()
	await wait(1.0)
	check("leaving goes back to the pot", main.title.on and not main.cooking and main.title._own != null)
	await _carts()
	main.start()
	check("nothing jumps: it flies again", main.title.flying())
	await wait(1.6)
	check("cooking again", main.cooking and not main.title.on)


## the credits can be read to their end, and the licence texts that have to come along are really there
func _credits() -> void:
	var b := main.hud.board
	b.show_page("settings", main.title_cam)
	await wait(0.4)
	check("credits stand on the settings at the start", _line("Credits") != null)
	_line("Credits").pressed.emit()
	await wait(0.2)
	var r: LongText = b._lines[1]
	var all := " ".join(r.rows.map(func(q: Dictionary) -> String: return q.text))
	check("the credits are there", b.page == "credits" and "Hassan" in all and "freesound.org" in all and "Jacquard" in all, all.left(80))
	check("nothing is wider than the slate", r.rows.all(func(q: Dictionary) -> bool: return Chalk.FONT.get_string_size(q.text.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, q.letters).x <= r.size.x - 20.0))
	await _key("down")
	await wait(0.5)
	check("down goes down", r.at > 50.0 and r.has_focus(), r.at)
	await _key("end")
	await wait(0.8)
	check("End: the last line", absf(r.at - r.end()) < 2.0, [r.at, r.end()])
	var window := Vector2(get_window().size) / main.hud.size
	await _mouse(r.get_global_rect().get_center() * window)
	await _button(true)
	await _mouse((r.get_global_rect().get_center() + Vector2(0, 90)) * window)
	check("dragging moves it", r.end() - r.at > 50.0, r.end() - r.at)
	await _button(false)
	await wait(1.5)
	for i in 3:
		r.go(9999.0)
		await wait(0.3)
	await _key("down")
	check("and on to the line below", _line("Licence texts") != null and _line("Licence texts").has_focus())
	await _key("accept")
	await wait(0.3)
	r = b._lines[1]
	all = " ".join(r.rows.map(func(q: Dictionary) -> String: return q.text))
	for word: String in ["Juan Linietsky", "GP Garcia", "Delano Lourenco", "SIL OPEN FONT LICENSE", "Apache License", "FreeType"]:
		check("the licences have " + word, b.page == "licences" and all.containsn(word))
	await _key("cancel")
	check("back to the credits", b.page == "credits", b.page)
	b.put_away()
	await wait(0.4)


func _line(text: String) -> Chalk:
	for l in main.hud.board._lines:
		if l is Chalk and l.text == text and not l.is_queued_for_deletion():
			return l
	return null


func _no_carts() -> void:
	for d: String in [Saved.dir + Saved.ASIDE + "/", Saved.dir]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute(d + f)
			DirAccess.remove_absolute(d)


## a cart from before: go on with it, or begin a new one
func _carts() -> void:
	var t := main.title
	var g: Guests = main.kitchen.get_node("Guests")
	var soup: Liquids = main.kitchen.get_node("Liquids")
	check("leaving wrote it down", Saved.there())
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	await _mouse(_word("GO ON"))
	await _button(true)
	await _button(false)
	await wait(2.2)
	check("go on: cooking", main.cooking and not t.on)
	check("and the menu's soup was not written down", not soup.brews[_pot()].parts.has("#carrot"), soup.brews[_pot()].parts)
	for w: Traveler in g.who.values():                       # two sit down, and one stops
		w.queue_free()
	g.who.clear()
	for s: Array in [[0, "wanderer"], [4, "door"]]:
		var w := g._new(g._next, s[0], s[1])
		g._next += 1
		w.skip_to(w.seat_spot.at, w.seat_spot.face, true, "waiting")
		w.wait_here()
	await main.leave()
	await wait(0.5)
	var all := _who(g)
	check("the same ones sit there at the menu, and one more", _who(g) == {0: "wanderer", 1: _who(g).get(1), 4: "door"}, _who(g))
	await wait(1.0)
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	await _mouse(_word("GO ON"))
	await _button(true)
	await _button(false)
	await wait(0.6)
	check("going on with them: they stay where they are", _who(g) == all and g.who.values().all(func(w: Traveler) -> bool: return w.state == "waiting" and w.sitting > 0.9), [_who(g), all])
	await wait(1.6)
	await main.leave()
	await wait(1.2)
	_no_carts()
	Saved.write({game = "", cart = {day = 4, coins = 23}, whole = {}})
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	check("COOK: go on, or a new cart", t.words == (["GO ON", "NEW CART", "BACK"] as Array[String]) and t.on and not t.flying(), t.words)
	check("day and coins in chalk on the pot", main.hud._cart == {day = 4, coins = 23}, main.hud._cart)
	await _key("cancel")
	await wait(1.2)
	check("Esc: the first words again", t.words.has("COOK") and main.hud._cart.is_empty(), t.words)
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	await _mouse(_word("BACK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	check("BACK does the same", t.words.has("COOK"), t.words)
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	await _choose("NEW CART")
	check("which one", t.words.has("JOURNEY") and main.hud._cart.is_empty() and Saved.there(), t.words)
	await _choose("BACK")
	check("back to the cart one has, nothing has happened to it", t.words.has("GO ON") and main.hud._cart == {day = 4, coins = 23} and Saved.old().is_empty(), t.words)
	await _choose("NEW CART")
	await _choose("ENDLESS")
	await _choose("EMPTY CART")
	await _choose("I CAN COOK")
	var before := _who(main.kitchen.get_node("Guests"))
	await wait(1.2)
	check("those who sat there are all who are there", before.size() > 1 and _who(main.kitchen.get_node("Guests")) == before and (main.kitchen.get_node("Evening") as Evening).slips.size() == before.size(), [before, _who(main.kitchen.get_node("Guests"))])
	check("a new cart: cooking", main.cooking and not t.on)
	check("from the first morning on, nothing is there yet", not main.kitchen.get_node("Evening").gifts.everything)
	check("the old one is laid aside, not thrown away", Saved.old().size() == 1 and Saved.old()[0].coins == 23, Saved.old())
	await main.leave()
	await wait(1.2)
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	check("now there are old carts", t.words == (["GO ON", "NEW CART", "OLD CARTS", "BACK"] as Array[String]), t.words)
	await _mouse(_word("OLD CARTS"))
	await _button(true)
	await _button(false)
	await wait(0.6)
	check("they stand on the slate", main.hud.board.page == "carts" and main.hud.board._lines.any(func(l: Control) -> bool: return l is Chalk and l.text == "Day 4"))
	await _key("cancel")
	await wait(0.4)
	check("Esc: the slate is gone, the words are still there", not main.hud.board.open() and t.words.has("OLD CARTS"))
	await _mouse(Vector2(5, 5))
	await _mouse(_word("OLD CARTS"))
	await _button(true)
	await _button(false)
	await wait(0.6)
	var was := Saved._read(Saved.dir + Saved.ASIDE + "/" + Saved.old()[0].file)
	_line("Day 4").pressed.emit()
	await wait(0.3)
	check("one of them has a page of its own, and COOK ON is pointed at", main.hud.board.page == "cart" and (main.hud.board._first as Chalk).text == "Cook on", main.hud.board.page)
	var f: LineEdit = main.hud.board._lines.filter(func(l: Control) -> bool: return l is LineEdit)[0]
	f.text = "First try"
	f.text_changed.emit(f.text)
	f.text_submitted.emit(f.text)
	await wait(0.1)
	was.cart.name = "First try"
	check("it has a name now, and all else is as it was", Saved.old()[0].name == "First try" and Saved._read(Saved.dir + Saved.ASIDE + "/" + Saved.old()[0].file).hash() == was.hash(), Saved.old())
	main.hud.board.back()
	await wait(0.3)
	check("and stands with it among the others", main.hud.board.page == "carts" and _line("First try") != null and _line("Day 4") == null)
	var one := FileAccess.get_file_as_bytes(Saved.dir + Saved.ASIDE + "/" + Saved.old()[0].file)
	for i in 8:                                              # many more
		var copy := FileAccess.open("%s%s/day_9_%d.save" % [Saved.dir, Saved.ASIDE, 100 + i], FileAccess.WRITE)
		copy.store_buffer(one)
		copy.close()
		Saved.rename("day_9_%d.save" % (100 + i), "Copy %d" % i)
	main.hud.board._rewrite()
	check("six are on a page, and a word for more", main.hud.board._lines.size() == 8 and _line("More").hint == "1 of 2", main.hud.board._lines.map(func(l: Control) -> String: return l.text if l is Chalk else ""))
	_line("More").pressed.emit()
	check("the rest is on the next", _line("Copy 0") != null and _line("First try") == null and _line("More").hint == "2 of 2")
	_line("Copy 0").pressed.emit()
	await wait(0.2)
	_line("Throw away").pressed.emit()
	check("one press throws nothing away", Saved.old().size() == 9 and _line("Really? For good") != null)
	_line("Really? For good").focus_exited.emit()
	check("and pointing at something else takes that back", _line("Throw away") != null and _line("Really? For good") == null)
	_line("Throw away").pressed.emit()
	_line("Really? For good").pressed.emit()
	await wait(0.3)
	check("two do, and one is back at the list, on the same page", Saved.old().size() == 8 and main.hud.board.page == "carts" and _line("Copy 0") == null and _line("Copy 1") != null, Saved.old().size())
	for i in range(1, 8):
		Saved.throw_away("day_9_%d.save" % (100 + i))
	check("nothing else was touched", Saved.old().size() == 1 and Saved.old()[0].name == "First try" and Saved.there(), Saved.old())
	main.hud.board._rewrite()
	check("the page before, when this one is empty", _line("First try") != null and _line("More") == null)
	_line("First try").pressed.emit()
	await wait(0.3)
	_line("Cook on").pressed.emit()
	await wait(2.4)
	var e: Evening = main.kitchen.get_node("Evening")
	check("the old cart is back, one cooks", main.cooking and not t.on and Day.number == 4 and e.coins == 23, [main.cooking, t.on, Day.number, e.coins])
	check("and the other one is laid aside", Saved.old().size() == 1 and Saved.old()[0].day == 1, Saved.old())
	await main.leave()
	await wait(1.0)
	check("it keeps its name", Saved.about().get("name", "") == "First try", Saved.about())
	await _mouse(Vector2(5, 5))
	await _mouse(_word("COOK"))
	await _button(true)
	await _button(false)
	await wait(1.2)
	await _mouse(_word("OLD CARTS"))
	await _button(true)
	await _button(false)
	await wait(0.6)
	_line("Day 1").pressed.emit()
	await wait(0.2)
	_line("Throw away").pressed.emit()
	_line("Really? For good").pressed.emit()
	await wait(1.2)
	check("the last one is thrown away: that word is gone", t.words == (["GO ON", "NEW CART", "BACK"] as Array[String]) and _line("None is left") == null, t.words)
	main.hud.board.back()
	await wait(0.4)
	_no_carts()


## who sits by the fire: seat -> kind
func _spots(g: Guests) -> Array:
	return g.who.values().map(func(w: Traveler) -> Vector3: return w.global_position.snappedf(0.01))


func _who(g: Guests) -> Dictionary:
	var out := {}
	for t: Traveler in g.who.values():
		if t.state != "leaving":
			out[t.seat_no] = t.kind
	var keys := out.keys()
	keys.sort()
	var sorted := {}
	for k: int in keys:
		sorted[k] = out[k]
	return sorted


func _heard() -> void:
	var c := main.kitchen.my_cook().camera
	Settings.put("view", 80.0)
	check("a wider view at once", is_equal_approx(c.fov, 80.0), c.fov)
	Settings.put("sound", 0.0)
	check("quiet at once", AudioServer.get_bus_volume_db(0) < -60.0, AudioServer.get_bus_volume_db(0))
	Settings.put("bright", 8.0)
	check("brighter at once", main.view.material.get_shader_parameter("exposure") > 1.2)
	main.hud.touch = true
	main.hud.cooking(true)
	var was := main.hud.stick_at()
	check("the stick is on the left", was.x < main.hud.size.x * 0.5 and main.hud.jump_at().x > main.hud.size.x * 0.5)
	Settings.put("left", true)
	check("left-handed: the other way round", main.hud.stick_at().x > main.hud.size.x * 0.5 and main.hud.jump_at().x < main.hud.size.x * 0.5)
	Settings.put("buttons", 10.0)
	check("bigger buttons", main.hud.stick_wide() > Hud.STICK * 1.5)
	Settings.now = Settings.USUAL.duplicate()
	for k: String in Settings.USUAL:
		Settings.now[k] = null
		Settings.put(k, Settings.USUAL[k])
	await _finger(main.hud._menu_at() * Vector2(get_window().size) / main.hud.size)
	await wait(0.5)
	check("a finger on the three lines: the slate", main.hud.board.page == "pause", main.hud.board.page)
	main.hud.touch = false


## friends on a pretended Steam: calling them, and being called
func _friends() -> void:
	var b: Board = main.hud.board
	var pals: Node = Net.pals
	var line := func(t: String) -> Chalk:
		for l in b._lines:
			if l is Chalk and l.text == t:
				return l
		return null
	main.hud.show_pause(true)
	await wait(0.6)
	check("without Steam there is nobody to call", line.call("Invite") == null)
	pals.there = true
	pals.say(["Ali", "Sara"])
	await wait(0.7)
	check("Steam is there: the slate offers it by itself", line.call("Invite") != null)
	check("and you still point at the same line", get_viewport().gui_get_focus_owner() == line.call("Cook on"))
	line.call("Invite").pressed.emit()
	check("who is online", b.page == "invite" and line.call("Ali") and line.call("Sara") and line.call("Ali").hint == "playing")
	line.call("Sara").grab_focus()
	pals.say(["Zaid", "Sara"])
	await wait(0.7)
	var order := b._lines.slice(1).map(func(l: Chalk) -> String: return l.text)
	check("somebody new comes below, nobody changes places", order == ["Ali", "Sara", "Zaid"], order)
	check("who went is not called", line.call("Ali").hint == "gone")
	line.call("Ali").pressed.emit()
	check("and nothing is sent to them", pals.sent.is_empty())
	check("the hand stays on the same friend", get_viewport().gui_get_focus_owner() == line.call("Sara"))
	await _key("accept")
	check("one press calls", pals.sent == ["Sara"] and line.call("Sara").hint == "invited", pals.sent)
	await _key("accept")
	check("but only once", pals.sent == ["Sara"])
	pals.say(range(15).map(func(i: int) -> String: return "Friend %d" % i))
	b.show_page("invite", b._cam, false)
	check("many friends: a few at a time", b._lines.size() == 8 and line.call("More").hint == "1 of 3", b._lines.size())
	for i in 2:
		line.call("More").pressed.emit()
	check("the last ones", line.call("Friend 14") != null and line.call("Friend 0") == null and line.call("More").hint == "3 of 3")
	line.call("More").pressed.emit()
	check("and round again", line.call("Friend 0") != null)
	pals.say([])
	b.show_page("invite", b._cam)
	check("nobody online: it says so", b._sheet.get_children().any(func(c: Node) -> bool: return c is Chalk and c.text == "Nobody is online"))
	b.show_page("pause", b._cam)
	b.show_page("invite", b._cam, false)
	pals.room = false
	await wait(0.7)
	check("no more place: back to the first page, without that line", b.page == "pause" and line.call("Invite") == null, b.page)
	b.put_away()
	await wait(0.4)
	Net.invited.emit("Somebody With A Very Long Name Indeed", "127.0.0.1:9")
	await wait(0.2)
	check("a friend asks while you cook: a line at the top, and nothing stops", main.hud._call.visible and not b.open())
	check("it fits", main.hud._call_at.position.x > 0.0 and main.hud._call_at.end.x < main.hud.size.x, main.hud._call_at)
	Net.invited.emit("Ali", "127.0.0.1:9")
	await _key("cancel")
	await wait(0.3)
	check("on the slate one can say yes", line.call("Go to Ali") != null and not main.hud._call.visible)
	check("but not by pressing too fast", get_viewport().gui_get_focus_owner() == line.call("Cook on"))
	b.put_away()
	b.called.since -= 200000
	await wait(0.2)
	check("after a while it is too late", b.called.is_empty())
	Net.invited.emit("Ali", "127.0.0.1:9")
	main.hud.show_pause(true)
	Net.hosting = true
	main.kitchen.add_cook(77, 1, "Omar")
	var go: Chalk = line.call("Go to Ali")
	go.grab_focus()
	await _key("accept")
	check("others are in your kitchen: it asks first", main.cooking and go.text.begins_with("Really"))
	main.kitchen.drop_cook(77)
	await _key("accept")
	await wait(0.6)
	check("yes: out of this kitchen, and on the way to that one", not main.cooking and main.title.on and b.page == "knock" and Net.address == "127.0.0.1:9", [main.cooking, b.page, Net.address])
	await _key("cancel")
	await wait(0.5)
	check("never mind: at the start again", not b.open() and main.title.on, b.page)
	b.show_page("settings", main.title_cam)
	Net.invited.emit("Ali", "127.0.0.1:9")
	await wait(0.4)
	check("a friend asks at the start: not in the middle of something", b.page == "settings")
	await _key("cancel")
	await wait(0.6)
	check("but then", b.page == "called")
	await _key("cancel")
	await wait(0.6)
	check("not now", not b.open() and b.called.is_empty())
	Net.invited.emit("Ali", "127.0.0.1:9")
	await wait(0.6)
	line.call("Go there").pressed.emit()
	await wait(0.2)
	check("go there", b.page == "knock", b.page)
	main._failed("Nobody answered.")
	check("nobody there: the slate says why", b.page == "join" and b._note.text == "Nobody answered.")
	pals.there = false
	pals.room = true
	b.put_away()
	await wait(0.4)
	main.start()
	await wait(1.8)


func _join() -> void:
	main.leave()
	await wait(2.0)
	Net.search(false)                                        # what else is running here is not to be found
	main.hud.board.show_page("join", main.title_cam)
	await wait(0.4)
	var f: LineEdit = main.hud.board._lines.filter(func(l: Control) -> bool: return l is LineEdit)[0]
	f.grab_focus()
	main.hud.board.keyboard = func() -> int: return get_window().size.y / 2
	await wait(1.0)
	check("a phone's keyboard doesn't cover what one types", f.get_global_rect().end.y < main.hud.size.y * 0.5, f.get_global_rect().end.y)
	main.hud.board.keyboard = func() -> int: return 0
	f.text = "48a2 9137"
	f.text_changed.emit(f.text)
	check("a friend's number: six digits, read out in threes", f.text == "482 913", f.text)
	main.hud.board.found({"1.2.3.4:5": {name = "Ali", cooks = 2}})
	check("somebody is typing: the list waits", main.hud.board._found.is_empty())
	f.release_focus()
	main.hud.board.found({"1.2.3.4:5": {name = "Ali", cooks = 2}})
	check("a kitchen on this Wi-Fi", main.hud.board._lines.any(func(l: Control) -> bool: return l is Chalk and l.text == "Ali"))
	main.hud.knocking(true)
	check("knocking", main.hud.board.page == "knock")
	main._failed("Nobody answered.")
	check("nobody there: back to the list, with a word why, and the number still stands there", main.hud.board.page == "join" and main.hud.board._note.text == "Nobody answered." and main.hud.board._typed == "482 913")
