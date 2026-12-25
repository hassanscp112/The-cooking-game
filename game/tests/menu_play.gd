extends "res://tests/play.gd"
## play.gd for the menus: the start is there as in the real game, and there is a mouse, a finger and keys.
##   point X Y [S]          the mouse goes there, 0..1 of the window        press / release / tap X Y
##   word WORD              the mouse goes to that word in the soup          key NAME     up, down, left, right, accept, cancel
##   type 482913            on the keyboard, _ is a gap; enter
##   saved DAY COINS [KIND SEAT ...]     there is a cart to go on with, and these sit there           saved          there is none
##   old DAY COINS          there is an old cart too, say it before `saved`
##   nobody / sit KIND SEAT FACE     who sits by the fire                     glass 0/1    without or with words and buttons
##   board PAGE             that page of the slate                          set NAME VALUE     a setting
##   pages N                N dishes in the notebook, before `saved` they are in the save            book    take it down
##   guest KIND S           looks at that traveler
##   asks KIND [I]          that one asks for the dish on page I again, or for nothing special
##   loved I                one more: somebody loved dish I
##   pals NAME ...          these friends are online on a pretended Steam (nothing: no Steam)         called NAME [WHERE]    that one asks for you
##   found NAME:COOKS ...  these kitchens are found
##   cart                   says whether there is a cart to go on with
##   hint WAY               the small moving picture for that movement (down, side, out, fro, round)
##   film                   first of all, with --write-movie FILE.avi --fixed-fps 30
##   seen                   what is on the screen, in words                 come          as if a friend were here (for pictures only)

var _at := Vector2(0.5, 0.2)


func _prepare() -> void:
	main.lively = true
	main.hasty = true
	Settings.keep = false


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	Settings.keep = false
	var room := Vector2(get_window().size)
	match w[0]:
		"point":
			await _go(Vector2(float(w[1]), float(w[2])), float(w[3]) if w.size() > 3 else 0.3)
		"word":
			var p := Vector3.ZERO
			var n := 0
			for l in main.title._letters:
				if main.title.words[l.word] == " ".join(w.slice(1)):
					p += l.node.global_position
					n += 1
			await _go(main.title_cam.unproject_position(p / n) / Vector2(main.view.view.size), 0.5)
		"press", "release":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = w[0] == "press"
			e.position = _at * room
			e.global_position = e.position
			Input.parse_input_event(e)
			await get_tree().process_frame
		"pals":
			var p: Node = load("res://tests/pals_stand_in.gd").new()
			p.there = w.size() > 1
			p.say(Array(w.slice(1)).map(func(n: String) -> String: return n.replace("_", " ")))
			Net.pals = p
		"cart":                                             # is there one to go on with?
			print("CART ", Saved.there(), " ", Saved.about())
		"found":
			Net.search(false)
			var l := {}
			for k in w.slice(1):
				l["steam:" + k.get_slice(":", 0)] = {name = k.get_slice(":", 0).replace("_", " "), cooks = int(k.get_slice(":", 1))}
			main.hud.kitchens(l)
		"called":
			Net.invited.emit(w[1].replace("_", " "), w[2] if w.size() > 2 else "steam:1")
		"tap":
			_finger(0, Vector2(float(w[1]), float(w[2])), 1)
			await get_tree().create_timer(0.08).timeout
			_finger(0, Vector2(float(w[1]), float(w[2])), -1)
			await get_tree().process_frame
		"key":
			for down in [true, false]:
				var e := InputEventAction.new()
				e.action = "ui_" + w[1]
				e.pressed = down
				Input.parse_input_event(e)
				await get_tree().process_frame
		"type":
			for ch in w[1].replace("_", " "):
				for down in [true, false]:
					var e := InputEventKey.new()
					e.unicode = ch.unicode_at(0) if down else 0
					e.keycode = ch.unicode_at(0) as Key
					e.pressed = down
					Input.parse_input_event(e)
					await get_tree().process_frame
		"enter":
			for down in [true, false]:
				var e := InputEventKey.new()
				e.keycode = KEY_ENTER
				e.physical_keycode = KEY_ENTER
				e.pressed = down
				Input.parse_input_event(e)
				await get_tree().process_frame
		"set":
			Settings.put(w[1], str_to_var(w[2]))
		"board":
			main.hud.board.show_page(w[1], main.view.view.get_camera_3d())
		"sit":
			var g: Guests = main.kitchen.get_node("Guests")
			var n := g._next
			g._next += 1
			var t := g._new(n, int(w[2]), w[1])
			t.skip_to(t.seat_spot.at, t.seat_spot.face, true, w[3] if w.size() > 3 else "", null)
			t.wait_here()
		"come":
			var k := main.kitchen
			k.add_cook(77, 1, "Ali")
			k.cooks[77].place = Vector2(0.9, 1.6)
			k.cooks[77].head = Vector3(0.9, 1.64, 1.6)
		"hint":                                             # hint WAY: the moving picture for that movement
			main.set_process(false)
			get_tree().process_frame.connect(func() -> void: main.hud.aim("hint", true, false, w[1]))
		"film":                                             # with --write-movie: draws every picture, and the pointer too
			RenderingServer.render_loop_enabled = true
			var top := CanvasLayer.new()
			top.layer = 50
			var hand := Control.new()
			hand.draw.connect(func() -> void:
				if main.hud.touch:
					for k in _fingers:
						hand.draw_circle(_fingers[k] * hand.get_viewport_rect().size, 26.0, Color(1, 1, 1, 0.35))
				elif Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
					main.hud._inked_on(hand, "finger", _at * hand.get_viewport_rect().size + Vector2(1.5, 13), 3.0))
			top.add_child(hand)
			add_child(top)
			get_tree().process_frame.connect(hand.queue_redraw)
		"old":
			Saved.dir = "user://pictures/"
			Saved.write({game = "", cart = {day = int(w[1]), coins = int(w[2])}, whole = {}})
			Saved.start_new()
			await get_tree().create_timer(1.1).timeout           # they are told apart by the second
		"saved":
			Saved.dir = "user://pictures/"
			for f: String in DirAccess.get_files_at(Saved.dir):
				DirAccess.remove_absolute(Saved.dir + f)
			if w.size() > 1:
				var e: Evening = main.kitchen.get_node("Evening")
				var g: Guests = main.kitchen.get_node("Guests")
				var whole: Dictionary = e._fresh.duplicate(true)
				for n: int in g.who.keys():
					g._on_gone(n)
				for i in range(3, w.size(), 2):
					var t := g._new(900 + i, int(w[i + 1]), w[i])
					t.skip_to(t.seat_spot.at, t.seat_spot.face, true, "waiting")
					t.wait_here()
				whole.parts.Guests = g.pack()
				Saved.write({game = Saved.game(), cart = {day = int(w[1]), coins = int(w[2]), hour = 18.6, pages = e.pages}, whole = whole})
				for n: int in g.who.keys():
					g._on_gone(n)
				main.menu.open()
		"pages":
			var e: Evening = main.kitchen.get_node("Evening")
			e.pages = load("res://tests/book_pages.gd").new(int(w[1])).pages
			e.pages_changed.emit()
		"guest":                                            # guest KIND S: looks at that one
			var at: Array = main.kitchen.get_node("Guests").who.values().filter(func(t: Traveler) -> bool: return t.kind == w[1])
			await _look(func() -> Vector3: return at[0].global_position + Vector3(0, 0.7, 0), float(w[2]))
		"asks":
			var e: Evening = main.kitchen.get_node("Evening")
			for n: int in e.guests().who:
				if e.guests().who[n].kind == w[1] and e.slips.has(n):
					var p: Dictionary = e.pages[int(w[2])] if w.size() > 2 else {}
					e.slips[n].want = {same = p.key} if p else {}
					e._slip(n, "That %s again, please." % p.name if p else "Something warm. Anything.", w[1], e.slips[n].spot, p.get("key", ""))
					e.papers._write(n)
		"loved":
			var e: Evening = main.kitchen.get_node("Evening")
			var p: Dictionary = load("res://tests/book_pages.gd").new(int(w[1]) + 1).pages[-1]
			for t: Traveler in main.kitchen.get_node("Guests").who.values():
				if t.kind == p.by:
					t.face.say("delighted")
			await get_tree().create_timer(0.8).timeout
			e._into_book(p)
		"book":
			main.hud.show_book()
		"nobody":
			var there: Guests = main.kitchen.get_node("Guests")
			for t: Traveler in there.who.values():
				t.free()
			there.who.clear()
		"glass":
			main.hud.visible = w[1] == "1"
		"seen":
			print("SEEN title ", main.title.on, " over ", main.title.over, " board ", main.hud.board.page, " focus ", _focus(), " cooking ", main.cooking, " mouse ", Input.mouse_mode, " toast ", main.hud._toast.text)
		_:
			await super(c)


func _focus() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return "" if f == null else f.text if f is LineEdit else f.picture + " " + f.text


func _go(to: Vector2, secs: float) -> void:
	var room := Vector2(get_window().size)
	var from := _at
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var p := from.lerp(to, smoothstep(0.0, 1.0, minf(t / secs, 1.0)))
		var e := InputEventMouseMotion.new()
		e.position = p * room
		e.global_position = e.position
		e.relative = (p - _at) * room
		_at = p
		Input.parse_input_event(e)


func _finger(k: int, p: Vector2, what: int) -> void:
	super(k, p, what)
	if what < 0:
		_fingers.erase(k)
