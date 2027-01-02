extends "res://tests/menu.gd"
## Checks the dish notebook without a screen: every drawing, the book on the cart, the page that comes flying, turning and naming.
##   godot --headless --fixed-fps 60 res://tests/book.tscn

const WHAT := ["soup", "tea", "bread", "noodles", "rice", "dolma", "kebab", "fried", "masgouf", "roast", "pizza", "cold", "burger", "shawarma", "wrap", "carp"]
var some: Object


func _ready() -> void:
	_drawings()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	Settings.keep = false
	main.start()
	await wait(1.0)
	some = load("res://tests/book_pages.gd").new(0)
	Notebook.stand_in = some
	_hung()._listen()
	await _nothing_yet()
	await _flies()
	await _read()
	await _name()
	await _finger_and_stick()
	await _asked_again()
	await _real()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _hung() -> HungBook:
	return main.kitchen.get_node("Notebook")


func _book() -> Notebook:
	return main.hud.board.book


## the middle of the left or the right page on the window, or where the name stands
func _on(part: String) -> Vector2:
	var b := _book()
	var at: Vector2 = {left = Vector2(166, 250), right = Vector2(498, 330), name = Vector2(450, 62)}[part]
	return b.get_global_transform_with_canvas() * at * Vector2(get_window().size) / main.hud.size


func _click(part: String) -> void:
	await _mouse(_on(part))
	await _button(true)
	await _button(false)


# ------------------------------------------------------------ the drawings

func _drawings() -> void:
	for k: String in Sketch.FOODS:
		check("no cross in the drawing of " + k, not _crossed(Sketch.draw_food(k)))
	for form: String in Sketch.SHAPED:                       # dumplings, buns, balls: whatever somebody shapes, in whatever they cook it
		for w: String in ["fried", "boiled", "steamed", "soup", "rice", "noodles", "roast", "warm"]:
			var d := {what = w, how = "pan" if w == "fried" else "oven" if w == "roast" else "pot", form = form, heat = 60.0, colour = Color(0.7, 0.5, 0.3), kinds = {"flour": 0.3, "lamb": 0.4, "onion": 0.2, "parsley": 0.1, "honey": 0.06, w if w in ["rice", "noodles"] else "carrot": 0.5}}
			var bare := d.duplicate()
			bare.erase("form")
			check("no cross in the drawing of a %s, %s" % [form, w], not _crossed(Sketch.draw(d)))
			check("   and one sees what it is", Sketch.draw(d).get_data() != Sketch.draw(bare).get_data())
	for w: String in WHAT:
		for i in 6:                                          # a few of each, every time with something else in it
			var kinds := {}
			for n in 1 + i:
				kinds[Sketch.FOODS.keys()[(i * 11 + n * 7 + w.length() * 5) % Sketch.FOODS.size()]] = 0.4 / (n + 1)
			var d := {what = w, colour = Color(0.7, 0.35, 0.12), kinds = kinds}
			var img := Sketch.draw(d)
			check("a drawing of %s" % w, img.get_size() == Vector2i(Sketch.W, Sketch.H) and not img.is_invisible())
			check("no cross in a drawing of %s with %s" % [w, kinds.keys()], not _crossed(img))
			check("the same dish, the same drawing", i > 0 or Sketch.draw(d).get_data() == img.get_data())
	var plain := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for k in 7:
		plain.set_pixel(k + 1, 4, Color(Sketch.INK, 0.95))
		plain.set_pixel(4, k + 1, Color(Sketch.INK, 0.95))
	check("the check finds one", _crossed(plain))
	var hearts := [[[1, 0, 0], 5.0], [[0, 1, 0], 2.5], [[7, 2, 1], 4.0], [[1, 2, 9], 1.0], [[1, 0, 8], 0.5], [[1, 0, 30], 0.0], [[9, 1, 0], 5.0]]
	for h: Array in hearts:
		check("hearts for %s" % [h[0]], Meal.hearts({ate = h[0]}) == h[1], Meal.hearts({ate = h[0]}))
	check("a page from an older save: one loved it", Meal.hearts({}) == 5.0 and Meal.ate({}) == [1, 0, 0])
	for p: Dictionary in load("res://tests/book_pages.gd").new(10).pages:
		var said := Notebook._said(p)
		var last: Array = said[-1]
		check("who said what fits under the drawing of %s" % p.name, said[0][0] >= 14.0 and last[0] + 59.0 + Chalk.FONT.get_string_size(last[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x <= Notebook.PAGE.x - 14.0, said)
	check("a food nobody has drawn yet is still something", not Sketch.draw_food("something_new").is_invisible())
	check("two parts of an egg are one egg", Sketch.list({what = "fried", kinds = {egg_white = 0.5, egg_yolk = 0.3}}) == PackedStringArray(["egg"]))
	check("what a food is called", Sketch.word("vine_leaf") == "vine leaf", Sketch.word("vine_leaf"))


## two thin lines of ink across each other, upright or slanting, anywhere in it
func _crossed(i: Image) -> bool:
	var on := func(x: int, y: int) -> int:
		if x < 0 or y < 0 or x >= i.get_width() or y >= i.get_height():
			return 0
		var c := i.get_pixel(x, y)
		return 1 if c.a > 0.93 and absf(c.r - Sketch.INK.r) + absf(c.g - Sketch.INK.g) + absf(c.b - Sketch.INK.b) < 0.02 else 0
	for y in i.get_height():
		for x in i.get_width():
			if on.call(x, y):
				var straight: int = on.call(x - 1, y) + on.call(x + 1, y) + on.call(x, y - 1) + on.call(x, y + 1)
				var slanting: int = on.call(x - 1, y - 1) + on.call(x + 1, y - 1) + on.call(x - 1, y + 1) + on.call(x + 1, y + 1)
				if straight == 4 and slanting == 0 or straight == 0 and slanting == 4:
					return true
	return false


# ------------------------------------------------------------ the book

func _nothing_yet() -> void:
	main.hud.show_book()
	await wait(0.5)
	check("an empty book can be read too", _book() != null and _book().here().is_empty())
	check("then it is not on its cord", not _hung()._hangs.visible)
	await _click("right")
	await wait(0.6)
	check("and there is nothing to turn", _book().at == 0 and _book()._way == 0)
	await _key("cancel")
	await wait(0.4)
	check("Esc hangs it back", not main.hud.board.open() and _hung()._hangs.visible)


func _flies() -> void:
	some.add(0)
	await wait(0.3)
	check("a new page comes through the air", _hung()._sheets.size() == 1 and Notebook.fresh.size() == 1)
	var c := main.kitchen.my_cook()
	var near := 9.0
	for i in 110:
		await get_tree().process_frame
		if _hung()._sheets:
			near = minf(near, (_hung()._sheets[0].node as Node3D).global_position.distance_to(c.head))
	check("past the cook's eyes, not into them", near > 0.25, near)
	await wait(0.6)
	check("and into the book, which swings", _hung()._sheets.is_empty() and _hung().swinging())
	await wait(9.0)
	var calls := false
	for i in 300:
		await get_tree().process_frame
		calls = calls or _hung().swinging()
	check("it swings again now and then", calls)
	var f := main.kitchen.flat                               # walks there, looks at it and presses
	c.place = Vector2(HungBook.AT.x + 1.18, -1.12)
	await wait(0.2)
	f.look_to(_hung().global_transform * Vector3(0, -HungBook.DROP - HungBook.SIZE.y * 0.5, 0.03))
	await wait(0.3)
	check("the hand finds it", f.job == "read", f.job)
	check("it lights up", _hung().skin.material_overlay != null)
	f._begin()
	await wait(0.6)
	check("pressing on it takes it down", main.hud.board.page == "book" and _book() != null)
	check("it is open at the new dish", _book().here().get("name", "") == "Red Sunset")
	check("now somebody has seen it", Notebook.fresh.is_empty())
	await _key("cancel")
	await wait(0.4)
	for i in range(1, 5):
		some.add(i)
	await wait(2.6)
	check("four more", _hung()._sheets.is_empty() and Notebook.fresh.size() == 4, Notebook.fresh.size())
	some.pages = some.pages.duplicate(true)
	some.pages.append_array(load("res://tests/book_pages.gd").new(9).pages.slice(5))
	some.pages_changed.emit()
	check("many at once are a book from before: nothing flies", _hung()._sheets.is_empty() and Notebook.fresh.size() == 4)
	some.pages.resize(5)
	some.pages_changed.emit()
	await wait(0.2)


func _read() -> void:
	main.hud.show_book()
	await wait(0.6)
	var b := _book()
	var from := b.at
	check("the book opens at a dish nobody has read yet", some.pages[from].key not in Notebook.fresh and from > 0, from)
	while b.at > 0:
		await _click("left")
		await wait(0.6)
	await _click("left")
	await wait(0.6)
	check("back to the first dish, and no further", b.at == 0)
	await _click("right")
	await wait(0.6)
	check("a click on the right page: the next dish", b.at == 1, b.at)
	for i in 3:
		await _click("right")
	await wait(1.6)
	check("clicking fast loses no more than it can turn", b.at in [3, 4], b.at)
	await _key("left")
	await wait(0.6)
	var was := b.at
	await _key("right")
	await wait(0.6)
	check("keys turn too", b.at == was + 1)
	while b.at < 4:
		await _key("right")
		await wait(0.6)
	await _key("right")
	await wait(0.6)
	check("the last one is the last one", b.at == 4)
	check("all of them read", Notebook.fresh.is_empty(), Notebook.fresh)


func _type(t: String) -> void:
	for ch in t:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.unicode = ch.unicode_at(0) if down else 0
			e.keycode = ch.unicode_at(0) as Key
			e.pressed = down
			Input.parse_input_event(e)
			await get_tree().process_frame


func _name() -> void:
	var b := _book()
	await _click("name")
	await wait(0.1)
	check("a click on the name: the pen", b.writing())
	await _type("Moon Soup")
	check("what one writes takes the place of the old one", b._name.text == "Moon Soup", b._name.text)
	await _key("cancel")
	await wait(0.2)
	check("Esc puts the pen down, the book stays open", not b.writing() and main.hud.board.page == "book")
	check("that is its name now", some.pages[4].name == "Moon Soup", some.pages[4].name)
	await _click("name")
	await wait(0.1)
	b._name.text = "   "
	b._put_down()
	check("no name at all: it keeps the one it had", some.pages[4].name == "Moon Soup" and b._name.text == "Moon Soup")
	await _click("name")
	await _type("The longest name anybody could ever want")
	check("a name fits on the page", b._name.text.length() == Notebook.LONG and Chalk.FONT.get_string_size(b._name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b._name.get_theme_font_size("font_size")).x < b._name.size.x + 4)
	var at := b.at
	await _click("left")
	await wait(0.6)
	check("a click beside it only puts the pen down", b.at == at and not b.writing())
	some.rename(some.pages[at].key, "Ali's Moon")
	await wait(0.1)
	check("a friend gave it another name: one sees it at once", b._name.text == "Ali's Moon", b._name.text)
	await _mouse(Vector2(8, 8))
	await _button(true)
	await _button(false)
	await wait(0.4)
	check("a click beside the book closes it", not main.hud.board.open())


func _swipe(a: Vector2, b: Vector2) -> void:
	for i in 8:
		var e: InputEvent
		if i in [0, 7]:
			e = InputEventScreenTouch.new()
			e.pressed = i == 0
		else:
			e = InputEventScreenDrag.new()
			e.relative = (b - a) / 6.0
		e.position = a.lerp(b, i / 7.0)
		Input.parse_input_event(e)
		await get_tree().process_frame


func _finger_and_stick() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	main.hud.show_book()
	await wait(0.6)
	var b := _book()
	check("it opens where one stopped reading", b.at == 4, b.at)
	await _swipe(_on("left"), _on("right"))
	await wait(0.6)
	check("a swipe to the right: back", b.at == 3, b.at)
	await _swipe(_on("right"), _on("left"))
	await wait(0.6)
	check("a swipe to the left: on", b.at == 4, b.at)
	await _finger(_on("left"))
	await wait(0.6)
	check("a finger on the left page: back", b.at == 3, b.at)
	for v: float in [0.2, 0.7, 0.9, 1.0, 0.95, 1.0, 0.98, 0.6, 0.0]:       # one push of a stick
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_LEFT_X
		e.axis_value = -v
		Input.parse_input_event(e)
		await wait(0.05)
	await wait(0.8)
	check("one push of a stick is one page", b.at == 2, b.at)
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_DPAD_RIGHT
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.6)
	check("a controller's arrows", b.at == 3, b.at)
	await _finger(_on("name"))
	await wait(0.2)
	check("a finger on the name: the pen", b.writing())
	main.hud.board.keyboard = func() -> int: return get_window().size.y / 2
	await wait(0.8)
	check("a phone's keyboard doesn't cover it", b._name.get_global_rect().end.y < main.hud.size.y * 0.5, b._name.get_global_rect().end.y)
	main.hud.board.keyboard = func() -> int: return 0
	await _key("cancel")
	await _key("cancel")
	await wait(0.4)
	check("closed", not main.hud.board.open())
	main.hud.touch = false


## a traveler asks for a dish out of the book: it hangs open there until they have it
func _asked_again() -> void:
	var e: Evening = main.kitchen.get_node("Evening")
	var h := _hung()
	Notebook.fresh.clear()
	check("nobody asks: it hangs there shut", h.shows == "" and h._open == 0.0 and h._wants.is_empty())
	var none := {say = "", by = "nest", spot = 0, line = ""}
	e.slips[901] = none.merged({page_asked = "a dish that isn't in it"})
	await wait(0.6)
	check("a dish nobody has cooked yet: still shut", h.shows == "")
	e.slips[901] = none.merged({page_asked = some.pages[1].key, by = "door"})
	await wait(1.6)
	check("somebody asks for one again: it opens there", h.shows == some.pages[1].key and h._open == 1.0, h.shows)
	check("both pages can be seen", h._faces[0].is_visible_in_tree() and h._faces[1].is_visible_in_tree() and not h._leaf.visible)
	var c := main.kitchen.my_cook()
	for i in 2:                                              # who looks at a page sees its front
		var n: Vector3 = h._faces[i].global_basis * Vector3(0, 0, -1.0 if i == 0 else 1.0)
		check("page %d looks at the cooks" % i, n.dot((c.head - h._faces[i].global_position).normalized()) > 0.5, n)
	main.hud.show_book()
	await wait(0.5)
	check("taken down, it is open at that dish", _book().at == 1, _book().at)
	await _key("cancel")
	await wait(0.4)
	e.slips[902] = none.merged({page_asked = some.pages[3].key})
	await wait(HungBook.EACH + 1.6)
	check("two of them ask: it turns to the other one by itself", h.shows == some.pages[3].key, h.shows)
	await wait(HungBook.EACH + 1.6)
	check("and back", h.shows == some.pages[1].key, h.shows)
	e.slips[901].line = "As good as the last time."
	await wait(1.6)
	check("the first one has it: the book stays with the other", h.shows == some.pages[3].key, h.shows)
	e.slips.erase(901)
	e.slips.erase(902)
	await wait(1.6)
	check("nobody asks any more: it shuts", h.shows == "" and h._open == 0.0 and not h._faces[0].visible and Notebook.open_at == "")
	for p: Dictionary in load("res://tests/book_pages.gd").new(10).pages:
		var foods := Meal.rough(p.dish)
		check("roughly what went in, never numbers or steps: %s" % p.name, foods.size() > 0 and foods.all(func(f: Array) -> bool: return f[1] in [1, 2, 3]), foods)
		for pic: Image in [HungBook.left_page(p.dish, p.by), HungBook.right_page(p.dish)]:
			check("a page of %s without a cross" % p.name, pic.get_width() > 40 and not _crossed(pic))


## with the evening's own pages, as soon as it has them
func _real() -> void:
	some.pages_changed.disconnect(_hung()._changed)
	Notebook.stand_in = null
	Notebook.fresh.clear()
	var e: Node = main.kitchen.get_node_or_null("Evening")
	_hung()._listen()
	if Notebook.source(main.kitchen) == null:
		main.hud.show_book()
		await wait(0.4)
		check("no evening with pages: an empty book, no fault", _book() != null and _book().pages().is_empty())
		await _key("cancel")
		return
	check("the evening's pages are the book's", Notebook.source(main.kitchen) == e and e.pages.is_empty())
	var dish := {what = "soup", asked = true, good = true, amount = 0.8, colour = Color(0.72, 0.33, 0.10), kinds = {carrot = 0.2, onion = 0.1, water = 0.5}}
	var page: Dictionary = e._worth_a_page(dish, {asked = true, good = true}, "lantern")
	if page.is_empty():                                      # what counts as a dish is for the evening to say, here it only has to be one
		page = {key = Meal.key(dish), name = "Red Sunset", dish = dish, by = "lantern", day = 1}
	e._into_book(page)
	await wait(0.4)
	check("a dish somebody loved: its page is on its way", _hung()._sheets.size() == 1 and Notebook.fresh.has(page.key))
	await wait(2.4)
	main.hud.show_book()
	await wait(0.6)
	check("it can be read", _book().here().get("name") == page.name, _book().here())
	await _click("name")
	await _type("Pot of Gold")
	await _key("accept")
	await _key("cancel")
	await _key("cancel")
	await wait(0.4)
	check("its new name is in the evening's book", e.pages[0].name == "Pot of Gold", e.pages[0].name)
	check("and will be saved", e.to_keep().pages[0].name == "Pot of Gold")
	e.pages = []
	e.pages_changed.emit()
	check("a new cart, an empty book", _hung()._keys.is_empty() and Notebook.fresh.is_empty())
