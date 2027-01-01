class_name Menu
extends Node
## Brings the pointer, a finger, keys or a controller to the start (title.gd) and to the slate (board.gd).
## At the start: point at a word in the soup and press. Everywhere: Esc, Back or B goes one step back.

signal start

var title: Title
var hud: Hud
var view: PixelView
var _pressed := ""
var _keys := false               # somebody uses keys: the pointer has to move again before it counts
var _busy := false
var _new := true                 # other words have come up


func words() -> Array[String]:
	var out: Array[String] = ["COOK", "JOIN", "SETTINGS"]
	if not OS.has_feature("mobile"):
		out.append("QUIT")
	return out


## after COOK, if there is a cart one can go on with
func _which_cart() -> void:
	_keys = _keys and title.over != ""
	var list: Array[String] = ["GO ON", "NEW CART", "BACK"]
	if Saved.old_ones():
		list.insert(2, "OLD CARTS")
	title.turn_over(list)
	hud.cart(Saved.about())


## a new one: out on the road with an open cart and a fire one builds, or the cooking cart at the roadside for ever
func _which_way() -> void:
	if Phone.here():                                         # only the endless one is for phones
		_what_cart()
		return
	_keys = _keys and title.over != ""
	title.turn_over(["JOURNEY", "ENDLESS", "BACK"] as Array[String])
	hud.cart({})


var _journey := false            # the two words after JOURNEY or after ENDLESS

## The endless one: from the first morning with a pot and a knife, or with everything one can cook with.
## A journey: from the cold fireplace on, or with both carts and a camp that stands, to try the road at once
func _what_cart(journey := false) -> void:
	_journey = journey
	_keys = _keys and title.over != ""
	title.turn_over(["EMPTY CART", "FULL CART", "BACK"] as Array[String])
	hud.cart({})


var _all := false                # FULL CART

## and then, with every new one: does somebody have to show you how to cook? See guide/
func _who_cooks(all: bool) -> void:
	_all = all
	_keys = _keys and title.over != ""
	title.turn_over(["TEACH ME", "I CAN COOK", "BACK"] as Array[String])
	hud.cart({}, "Do you want a tutorial?")


## one step back from the words that swim there now
func _words_before() -> void:
	if "TEACH ME" in title.words:
		_what_cart(_journey)
	elif "FULL CART" in title.words and not Phone.here():
		_which_way()
	elif ("ENDLESS" in title.words or "FULL CART" in title.words) and Saved.for_here():
		_which_cart()
	else:
		_first_words()


func _first_words() -> void:
	title.turn_over(words())
	hud.cart({})


## one of the old carts comes back, and today's is laid aside
func take(file: String) -> void:
	if not _busy and title.on and Saved.take_back(file):
		_busy = true
		hud.cart({})
		title.sit_anew()
		start.emit()


## one was thrown away. It was the last one: that word goes, too
func thrown() -> void:
	if title.on and "OLD CARTS" in title.words and Saved.old_ones().is_empty():
		_which_cart()


func open() -> void:
	_busy = false
	hud.cart({})
	_pressed = ""
	title.open(words())
	_pointer(true)


## a mitten with one finger out, instead of the arrow
func _pointer(on: bool) -> void:
	if not on or DisplayServer.get_name() == "headless":
		Input.set_custom_mouse_cursor(null)
		return
	var rows: Array = Marks.PICTURES.finger
	var k := maxi(2, roundi(get_window().size.y / 240.0))
	var w: int = rows[0].length()
	var i := Image.create((w + 2) * k, (rows.size() + 2) * k, false, Image.FORMAT_RGBA8)
	for pass_ in 2:
		for y in rows.size():
			for x in w:
				if rows[y][x] == "#":
					if pass_ == 0:
						i.fill_rect(Rect2i(x * k, y * k, 3 * k, 3 * k), Hud.INK)
					else:
						i.fill_rect(Rect2i((x + 1) * k, (y + 1) * k, k, k), Marks.CHALK)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(i), Input.CURSOR_ARROW, Vector2(4 * k + k * 0.5, k))


func _process(_dt: float) -> void:
	if title.on:
		title.still = hud.board.open() or title.flying()
		if title.turning() or title.flying():
			_new = true
		elif _new and not hud.board.open():
			_new = false
			if PadInput.on and title.over == "":             # a controller has no pointer: it is always on a word
				_step(0)
		if hud.board.called and not hud.board.open() and not _busy and not title.flying() and not title.turning():      # a friend asks
			hud.board.show_page("called", title.cam)


func _unhandled_input(e: InputEvent) -> void:
	if not title.on or title.flying() or title.turning():
		return
	if hud.board.open():
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not hud.board.covers(e.position):
			hud.board.back()                                 # beside the slate: away with it
		return
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var at := view.to_view(e.position)
		if e is InputEventMouseMotion and _keys and e.relative.length() < 2.0:
			return
		_keys = false
		title.point(at)
		var w := title.word_at(at)
		_over(w)
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_pressed = w
			else:
				if w != "" and w == _pressed:
					choose(w)
				_pressed = ""
				if e.device == InputEvent.DEVICE_ID_EMULATION:       # the finger is gone, and the spoon with it
					title.point(Vector2.INF)
					_over("")
	elif e.is_action_pressed("ui_accept"):
		if title.over:
			choose(title.over)
		else:
			_step(0)
	else:
		for k: Array in [["ui_down", 1], ["ui_right", 1], ["ui_up", -1], ["ui_left", -1]]:
			if e.is_action_pressed(k[0], true):
				_step(k[1])


func _over(w: String) -> void:
	if w != title.over:
		title.over = w
		if w:
			title.lift(w)


func _step(by: int) -> void:
	_keys = true
	title.point(Vector2.INF)
	var list := title.words
	var i := list.find(title.over)
	_over(list[posmod(i + by, list.size())] if i >= 0 else list[0])


func choose(w: String) -> void:
	if _busy:
		return
	title.dunk(w)
	match w:
		"COOK" when Saved.for_here():
			_which_cart()
		"BACK":
			_words_before()
		"COOK", "NEW CART":
			_which_way()
		"JOURNEY", "ENDLESS":
			_what_cart(w == "JOURNEY")
		"EMPTY CART", "FULL CART":
			_who_cooks(w == "FULL CART")
		"GO ON", "TEACH ME", "I CAN COOK":
			_busy = true
			hud.cart({})
			if w == "GO ON":
				Saved.go_on()
			else:
				Settings.put("guide", w == "TEACH ME")
				if w == "TEACH ME":                          # from the beginning
					Settings.put("learnt", "")
				Saved.start_new(_all, _journey)              # the old one is laid aside
			await get_tree().create_timer(0.30).timeout
			start.emit()
		"OLD CARTS":
			hud.board.show_page("carts", title.cam)
		"JOIN":
			hud.board.show_page("join", title.cam)
		"SETTINGS":
			hud.board.show_page("settings", title.cam)
		"QUIT":
			_busy = true
			await get_tree().create_timer(0.55).timeout
			get_tree().quit()


## Esc and its relatives. True if there was something to go back from
func back() -> bool:
	if hud.board.open():
		hud.board.back()
		return true
	if title.on and not _busy and "BACK" in title.words and not title.turning():
		_words_before()
		return true
	return false
