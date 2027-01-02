extends "res://tests/book.gd"
## The start and the notebook with a controller alone:   godot --headless --fixed-fps 60 res://tests/pad_menu.tscn

var h := Thumb.new()


func _ready() -> void:
	add_child(h)
	Saved.dir = "user://test_%d/" % OS.get_process_id()      # not the cart somebody cooks with here
	_no_carts()
	main.lively = true
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	Settings.keep = false
	Net.pals = load("res://tests/pals_stand_in.gd").new()
	await _words()
	await _reads()
	_no_carts()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _words() -> void:
	var t := main.title
	await wait(2.5)
	h.left(Vector2(0, 1))
	await wait(0.15)
	h.left(Vector2.ZERO)
	await wait(0.1)
	check("the stick goes to the first word", PadInput.on and t.over == t.words[0], t.over)
	h.left(Vector2(0, 1))
	await wait(0.15)
	h.left(Vector2.ZERO)
	await wait(0.1)
	check("one push, one word", t.over == t.words[1], t.over)
	await h.tap(JOY_BUTTON_DPAD_DOWN)
	check("the arrows too", t.over == "SETTINGS", t.over)
	await h.tap(JOY_BUTTON_A)
	await wait(0.4)
	check("the settings", main.hud.board.page == "settings", main.hud.board.page)
	for i in 2:                                              # past the arrow at the top, round to the last line
		await h.tap(JOY_BUTTON_DPAD_UP)
	await h.tap(JOY_BUTTON_A)
	await wait(0.4)
	check("the credits", main.hud.board.page == "credits", main.hud.board.page)
	var r: LongText = main.hud.board._lines[1]
	await h.tap(JOY_BUTTON_DPAD_DOWN)
	await wait(0.4)
	check("the arrows move the credits", r.at > 50.0, r.at)
	await h.tap(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.4)
	check("to the right a whole page", r.at > 300.0, r.at)
	await h.tap(JOY_BUTTON_B)
	await wait(0.2)
	check("B: back to the settings", main.hud.board.page == "settings", main.hud.board.page)
	await h.tap(JOY_BUTTON_B)
	await wait(0.4)
	check("B: back at the pot", not main.hud.board.open() and t.on)
	await h.tap(JOY_BUTTON_DPAD_UP)
	check("where one was", t.over == "JOIN", t.over)
	await h.tap(JOY_BUTTON_A)
	await wait(0.4)
	check("the page for friends", main.hud.board.page == "join", main.hud.board.page)
	print("       pointed at: ", get_viewport().gui_get_focus_owner())
	await h.tap(JOY_BUTTON_START)
	await wait(0.4)
	check("Start does nothing there", t.on and main.hud.board.page == "join", main.hud.board.page)
	for i in 3:
		if not main.hud.board.open():
			break
		await h.tap(JOY_BUTTON_B)
		await wait(0.3)
	await h.tap(JOY_BUTTON_DPAD_UP)
	check("cook", t.over == "COOK", t.over)
	await h.tap(JOY_BUTTON_A)
	await wait(1.2)
	check("the ways come, and the first one is meant", t.words[0] == "JOURNEY" and t.over == "JOURNEY", [t.words, t.over])
	await h.tap(JOY_BUTTON_B)
	await wait(1.2)
	check("B: one step back", t.words.has("COOK"), t.words)
	await h.tap(JOY_BUTTON_DPAD_DOWN) if t.over == "" else null
	for i in 5:
		if t.over == "COOK":
			break
		await h.tap(JOY_BUTTON_DPAD_DOWN)
	await h.tap(JOY_BUTTON_A)
	await wait(1.2)
	for i in 5:
		if t.over == "ENDLESS":
			break
		await h.tap(JOY_BUTTON_DPAD_DOWN)
	await h.tap(JOY_BUTTON_A)
	await wait(1.2)
	for i in 5:
		if t.over == "FULL CART":
			break
		await h.tap(JOY_BUTTON_DPAD_DOWN)
	await h.tap(JOY_BUTTON_A)
	await wait(1.2)
	check("does somebody have to show you how to cook?", t.words.has("TEACH ME"), t.words)
	for i in 5:
		if t.over == "I CAN COOK":
			break
		await h.tap(JOY_BUTTON_DPAD_DOWN)
	check("the stick reaches every answer", t.over == "I CAN COOK", t.over)
	h.left(Vector2(0, -1))                                   # already pushing when it begins
	await h.tap(JOY_BUTTON_A)
	await wait(2.4)
	h.left(Vector2.ZERO)
	check("and one cooks", main.cooking and not t.on)
	await wait(0.5)


func _reads() -> void:
	some = load("res://tests/book_pages.gd").new(5)
	Notebook.stand_in = some
	_hung()._listen()
	await wait(0.5)
	await h.tap(JOY_BUTTON_START)
	await wait(0.4)
	check("the slate", main.hud.board.page == "pause", main.hud.board.page)
	await h.tap(JOY_BUTTON_START)
	await wait(0.4)
	check("and away", not main.hud.board.open())
	var c := main.kitchen.my_cook()
	var f := main.kitchen.flat
	h.c = c
	c.place = Vector2(HungBook.AT.x + 1.18, -1.12)           # at the cord of the book
	await wait(0.3)
	var s := await h.human(func() -> Vector3: return _hung().global_transform * Vector3(0, -HungBook.DROP - HungBook.SIZE.y * 0.5, 0.03), func() -> bool: return f.job == "read")
	check("one aims at the book", s >= 0.0, f.job)
	await h.squeeze(0)
	await wait(0.6)
	check("and takes it", main.hud.board.page == "book" and _book() != null, main.hud.board.page)
	if _book() == null:
		return
	var b := _book()
	while b.at > 0:
		await h.tap(JOY_BUTTON_LEFT_SHOULDER)
		await wait(0.6)
	check("the left shoulder turns back to the first page", b.at == 0)
	await h.tap(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(0.6)
	check("the right one turns on", b.at == 1, b.at)
	await h.tap(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.6)
	check("an arrow too", b.at == 2, b.at)
	h.left(Vector2(-1, 0))
	await wait(1.2)
	h.left(Vector2.ZERO)
	await wait(0.6)
	check("one push of the stick is one page", b.at == 1, b.at)
	await h.tap(JOY_BUTTON_A)
	await wait(0.4)
	check("A: the letters, to give the dish a name", main.pad.keys.open() and b.writing(), [main.pad.keys.open(), b.writing()])
	while b._name.text:
		await h.tap(JOY_BUTTON_X, 0.03)
	await h.tap(JOY_BUTTON_A)
	check("a letter", b._name.text.length() == 1, b._name.text)
	var name_ := b._name.text
	await h.tap(JOY_BUTTON_START)
	await wait(0.3)
	check("done, and the page has its name", not main.pad.keys.open() and some.pages[1].name == name_ and main.hud.board.page == "book", [some.pages[1].name, main.hud.board.page])
	await h.tap(JOY_BUTTON_B)
	await wait(0.5)
	check("B hangs it back", not main.hud.board.open() and _hung()._hangs.visible)
