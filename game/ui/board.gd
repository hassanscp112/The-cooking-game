class_name Board
extends Control
## The one thing all menus are written on: a slate in a wooden frame that a cook holds up before your eyes, with your own mittens.
## The slate itself is a real thing in the small picture; what is written on it is drawn at full size on the glass, exactly over it.
##   show_page("pause", camera)     put_away()     back()

signal start_check
signal go(where: String)
signal follow(where: String)     # a friend asked for you: away from here, and there
signal leave
signal take(file: String)        # an old cart
signal thrown                    # and one that nobody wants any more
signal turn_back                 # no longer to that friend
signal tidy
signal turned                    # put up, put away, or another page

const FAR := 0.16                # metres before the eye, so near that nothing in the kitchen can stand before it
const HAND := 1180.0             # how many dots of the glass a metre of mitten is
const RIM := 24.0                # the wooden frame
const LAYER := 16                # its own light, the same everywhere
const COME := 0.30               # seconds
const PAD := Vector2(38, 26)

var page := ""
var cooking := false             # held up in the middle of the game, or at the start
var kitchen: Kitchen
var view: PixelView
var colour := Color.WHITE        # the player's own, for the sleeves
var _cam: Camera3D
var _thing := Node3D.new()       # one unit is one dot of the glass
var _wood: MeshInstance3D
var _stone: MeshInstance3D
var _hands: Array[Node3D] = []
var _fingers: Array[Fingers] = []
var _sheet := Control.new()      # what is written
var _lines: Array[Control] = []
var _note: Label
var _dots: Chalk
var _way := []                   # the pages one came through
var _in := 0.0
var _lift := 0.0
var keyboard := func() -> int: return DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0      # tests have one of their own
var _t := 0.0
var _found := {}
var _typed := ""                 # a friend's number
var _said := ""
var _big := Vector2(600, 560)
var book: Notebook               # while it is open
var called := {}                 # the friend who asks this player to come: {title, where}
var _pals := []                  # friends one could call, in the order they were first seen: {id, name, playing, here, said}
var _pals_from := 0
var _look := 0.0
var _offers := ""                # what the pause slate offers beside the usual
static var me: Board


func _init() -> void:
	me = self
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_sheet.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_build()


func _exit_tree() -> void:
	if not _thing.is_inside_tree():
		_thing.free()


## a dry knock of wood, as when a slate is set down
static func click(loud := 0.5) -> void:
	hear("wood", loud, 1.35)


static func hear(what: String, loud: float, pitch := 1.0) -> void:
	if me and is_instance_valid(me._cam) and me._cam.is_inside_tree():
		Sfx.play(what, me._cam.global_position - me._cam.global_basis.z * 0.5, loud, pitch)


## is this place on the slate or its frame?
func covers(at: Vector2) -> bool:
	return Rect2(_sheet.position, _big).grow(RIM * 1.5).has_point(at)


func open() -> bool:
	return page != ""


# ------------------------------------------------------------ the thing itself

func _build() -> void:
	_thing.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_wood = MeshInstance3D.new()
	_wood.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(0.92, 0.74, 0.58))
	_stone = MeshInstance3D.new()
	_stone.mesh = QuadMesh.new()
	_stone.material_override = Paint.mat("res://assets/ui/slate.png", 0.35)
	_thing.add_child(_wood)
	_thing.add_child(_stone)
	var lamp := OmniLight3D.new()                            # warm, from the lower left, where the fire always seems to be
	lamp.light_color = Color("ffb070")
	lamp.light_energy = 1.5
	lamp.omni_range = 0.9
	lamp.omni_attenuation = 0.7
	lamp.light_cull_mask = LAYER
	lamp.name = "Lamp"
	_thing.add_child(lamp)
	lamp.position = Vector3(-420, -260, 620)
	for n in 2:
		var hold := Node3D.new()                             # the mitten and its sleeve
		var h: Node3D = load("res://assets/hands/hand_%s.glb" % ("right" if n == 0 else "left")).instantiate()
		hold.add_child(h)
		_thing.add_child(hold)
		var f := Fingers.new(1.0 if n == 0 else -1.0)
		f.attach(h.find_children("*", "Skeleton3D", true, false)[0])
		f.speed = 1000.0
		_hands.append(hold)
		_fingers.append(f)
	for m: MeshInstance3D in _thing.find_children("*", "MeshInstance3D", true, false) + [_wood, _stone]:
		m.layers = LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 0.5


func _frame(size_: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var h := size_ * 0.5
	var k := 1.0 / 900.0                                     # the boards are made in metres, for the grain
	for s: float in [-1.0, 1.0]:
		Pantry._board(st, r, Vector3(s * (h.x + RIM * 0.45), 0, 0) * k, Vector3(RIM * 0.5, h.y - 1, 11) * k, 1)
	for s: float in [-1.0, 1.0]:
		Pantry._board(st, r, Vector3(0, s * (h.y + RIM * 0.45), 1.5) * k, Vector3(h.x + RIM + 9, RIM * 0.5, 12) * k, 0)
	Pantry._board(st, r, Vector3(0, 0, -8) * k, Vector3(h.x, h.y, 3) * k, 1)
	_wood.mesh = st.commit()
	_wood.scale = Vector3.ONE / k
	(_stone.mesh as QuadMesh).size = size_
	_stone.position.z = 1.0


func _grip(size_: Vector2) -> void:
	for n in 2:
		var side := 1.0 if n == 0 else -1.0
		var palm := Basis(Vector3(0, -side, 0), Vector3(0, 0, -1), Vector3(side, 0, 0))      # palm to you, fingers behind the slate
		var b := Basis(Vector3.BACK, side * -0.55) * Basis(Vector3.UP, side * 0.22) * palm
		_hands[n].transform = Transform3D(b.scaled(Vector3.ONE * HAND), Vector3(side * (size_.x * 0.5 + (RIM if book == null else 10.0) + 46), -size_.y * 0.5 + 96, -34))
		_fingers[n].pose(0.30, 0.10, 0.10, 0.12, 0.14, 0.05)
		_fingers[n].want[0] = -0.55
		_fingers[n].update(1.0)


# ------------------------------------------------------------ up and down

func show_page(name_: String, cam: Camera3D, fresh := true) -> void:
	if name_ == "join" and page != "knock":
		_said = ""
		_found = {}
	if name_ == "invite":
		_pals = []
		_pals_from = 0
		_ask_pals()
	if fresh:
		_way.clear()
	elif page != "":
		_way.append(page)
	var was := page
	page = name_
	visible = true
	_cam = cam
	if _thing.get_parent() != cam:
		if _thing.get_parent():
			_thing.get_parent().remove_child(_thing)
		cam.add_child(_thing)
	if was == "":
		_in = 0.0
		var p := Paint.mat("res://assets/hands/hand.png").duplicate()
		p.set_shader_parameter("band", colour)
		for h in _hands:
			Paint.dress(h, p)
		if name_ == "book":
			hear("book_open", 0.8)
		else:
			hear("wood", 0.5, 0.8)
	_write()
	_place()
	turned.emit()


func put_away() -> void:
	if page == "":
		return
	if page == "book":
		hear("book_shut", 0.8)
	page = ""
	_way.clear()
	_wipe()
	turned.emit()


## at once, before the camera it hangs on goes away
func let_go() -> void:
	put_away()
	_in = 0.0
	visible = false
	if _thing.get_parent():
		_thing.get_parent().remove_child(_thing)


func back() -> void:
	if book and book.writing():                              # only the pen goes down
		book._put_down()
		return
	if page != "book":
		click()
	_turn_back()


func _turn_back() -> void:
	if page == "knock":
		turn_back.emit()
	elif page == "called":
		called = {}
	if _way.is_empty():
		put_away()
	else:
		page = _way.pop_back()
		_write()
		turned.emit()


func _wipe() -> void:
	for l in _sheet.get_children():
		_sheet.remove_child(l)
		l.queue_free()
	_lines.clear()
	book = null
	_note = null
	_dots = null


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_in = move_toward(_in, 1.0 if page else 0.0, dt / (COME if page else COME * 0.6))
	if _in == 0.0 and page == "" or not is_instance_valid(_cam):
		visible = false
		if _thing.get_parent():
			_thing.get_parent().remove_child(_thing)
		return
	_look -= dt
	if _look <= 0.0:
		_look = 0.5
		_look_again()
	if _dots and int(_t * 2.5) % 4 != int((_t - dt) * 2.5) % 4:
		_dots.text = "Looking " + ".".repeat(int(_t * 2.5) % 4)
		_dots.queue_redraw()
	if int(_t * 2.5) != int((_t - dt) * 2.5):
		for n: String in ["Moving", "Who"]:
			var w := _sheet.get_node_or_null(n)
			if w:
				w.queue_redraw()
	_lift = lerpf(_lift, _in_the_way(), 1.0 - exp(-12.0 * dt)) if _in > 0.0 else 0.0
	_place()


## a phone's keyboard comes up from below: how far the slate has to go up so that one sees what one types
func _in_the_way() -> float:
	var f := get_viewport().gui_get_focus_owner()
	if not (f is LineEdit and _sheet.is_ancestor_of(f)):
		return 0.0
	var high: float = maxf(keyboard.call() * size.y / maxf(get_window().size.y, 1.0), PadKeys.high(size.y))
	return maxf(0.0, f.get_global_rect().end.y + _lift + 18.0 - (size.y - high)) if high > 0.0 else 0.0


## the slate comes up from below like something one lifts, a little turned, and then it is quite still, so that one can read
func _place() -> void:
	var room := size if size.y > 0.0 else get_viewport_rect().size
	var rest := Vector2(room.x * (0.5 if cooking else 0.60), room.y * 0.5)
	var k := minf(1.0, minf((room.y - 24.0) / (_big.y + RIM * 2.0), (room.x - 40.0) / (_big.x + 220.0)))
	var e := _in - 1.0
	e = 1.0 + 2.2 * e * e * e + 1.2 * e * e if page else _in * _in        # up with a little too much swing, down without
	var at := (rest + Vector2(40.0, room.y * 0.95) * (1.0 - e)).round() if _in < 1.0 else rest.round()
	at.y -= _lift
	var lean := 0.20 * (1.0 - e)
	_sheet.size = _big
	_sheet.pivot_offset = _big * 0.5
	_sheet.scale = Vector2.ONE * k
	_sheet.position = at - _big * 0.5
	_sheet.rotation = lean
	var dot := 2.0 * FAR * tan(deg_to_rad(_cam.fov * 0.5)) / room.y
	if book:
		book.far = FAR / (dot * k)
	_thing.transform = Transform3D(Basis(Vector3.BACK, -lean).scaled(Vector3.ONE * dot * k), Vector3((at.x - room.x * 0.5) * dot, (room.y * 0.5 - at.y) * dot, -FAR))


# ------------------------------------------------------------ what is written on it

func _write() -> void:
	_wipe()
	call("_page_" + page)
	_wood.visible = book == null
	_stone.visible = book == null
	if book == null:
		_frame(_big)
	_grip(_big)
	var first: Control = null
	for i in _lines.size():                                  # up and down go round
		var l := _lines[i]
		l.focus_neighbor_top = l.get_path_to(_lines[i - 1])
		l.focus_neighbor_bottom = l.get_path_to(_lines[(i + 1) % _lines.size()])
		l.focus_neighbor_left = NodePath(".")
		l.focus_neighbor_right = NodePath(".")
		if first == null and not (l is Chalk and l.picture == "back") and l.name != "Come":      # nobody goes away by pressing twice
			first = l
	if first and not Hud.by_touch() and book == null:
		first.grab_focus()
	_first = first


var _first: Control


## somebody takes a controller while nothing is pointed at
func point_first() -> void:
	var c := book.line() if book else _first
	if is_instance_valid(c):
		c.grab_focus()


## other buttons now: on some pages there are pictures of them
func other_device() -> void:
	if page in ["controls", "settings", "comfort", "pause"] and not _pressing():
		_rewrite()


## the same page once more, because something on it is different. What was pointed at still is
func _rewrite() -> void:
	var at := ""
	for l in _lines:
		if l is Chalk and l.has_focus():
			at = l.text if l.name.begins_with("@") else str(l.name)
	_write()
	for l in _lines:
		if at and l is Chalk and at in [l.text, str(l.name)]:
			l.grab_focus()


## as much of a name as there is room for
static func _short(t: String, wide: float, letters := 32) -> String:
	if Chalk.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x <= wide:
		return t
	while t.length() > 1 and Chalk.FONT.get_string_size(t + "..", HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > wide:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + ".."


func _head(text: String) -> float:
	var arrow := Chalk.new("press", "back", "")
	arrow.position = Vector2(PAD.x - 14, PAD.y - 6)
	arrow.size = Vector2(66, 54)
	arrow.pressed.connect(_turn_back)
	_sheet.add_child(arrow)
	var h := Chalk.new("words", "", text)
	h.letters = 42
	h.position = Vector2(PAD.x + 62, PAD.y - 6)
	h.size = Vector2(_big.x - PAD.x * 2 - 62, 54)
	_sheet.add_child(h)
	_lines.append(arrow)
	var y := PAD.y + 58
	_rule(y)
	return y + 12


func _rule(y: float) -> void:
	var r := Control.new()
	r.material = Chalk.mat()
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.position = Vector2(PAD.x, y)
	r.draw.connect(func() -> void: Marks.line(r, Vector2.ZERO, Vector2(_big.x - PAD.x * 2, 0), Color(Marks.CHALK, 0.45), 3.0, int(y)))
	_sheet.add_child(r)


func _line(y: float, l: Chalk, high := 52.0) -> Chalk:
	l.position = Vector2(PAD.x, y)
	l.size = Vector2(_big.x - PAD.x * 2, high)
	_sheet.add_child(l)
	if l.kind != "words":
		_lines.append(l)
	return l


func _press(y: float, picture: String, text: String, what: Callable, high := 52.0) -> Chalk:
	var l := _line(y, Chalk.new("press", picture, text), high)
	if what.is_valid():
		l.pressed.connect(what)
	return l


func _slide(y: float, picture: String, text: String, key: String, from: float, to: float, step := 1.0, words := Callable()) -> Chalk:
	var l := Chalk.new("slide", picture, text)
	l.from = from
	l.to = to
	l.step = step
	l.value = float(Settings.now[key])
	l.words = words
	l.set_to.connect(func(v: float) -> void: Settings.put(key, v))
	return _line(y, l)


func _switch(y: float, picture: String, text: String, key: String) -> Chalk:
	var l := Chalk.new("switch", picture, text)
	l.value = 1.0 if Settings.now[key] else 0.0
	l.set_to.connect(func(v: float) -> void: Settings.put(key, v > 0.5))
	return _line(y, l)


func _field(at: Rect2, text: String, empty: String, long: int) -> LineEdit:
	var f := LineEdit.new()
	f.text = text
	f.caret_column = text.length()
	f.placeholder_text = empty
	f.max_length = long
	f.position = at.position
	f.size = at.size
	f.material = Chalk.mat()
	f.add_theme_font_override("font", Chalk.FONT)
	f.add_theme_font_size_override("font_size", 32)
	f.add_theme_color_override("font_color", Marks.CHALK)
	f.add_theme_color_override("font_placeholder_color", Color(Marks.CHALK, 0.72))
	f.add_theme_color_override("caret_color", Marks.CHALK)
	f.add_theme_color_override("selection_color", Color(Marks.CHALK, 0.25))
	f.add_theme_constant_override("caret_width", 3)
	for s: String in ["normal", "focus", "read_only"]:
		f.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	f.draw.connect(func() -> void: Marks.line(f, Vector2(0, f.size.y - 4), Vector2(f.size.x, f.size.y - 4), Color(Marks.CHALK, 0.9 if f.has_focus() else 0.5), 3.0, 9))
	f.focus_entered.connect(func() -> void:
		f.queue_redraw()
		if not Hud.by_touch() and not PadInput.on:           # one can type at once
			f.edit.call_deferred())
	f.focus_exited.connect(f.queue_redraw)
	f.mouse_entered.connect(func() -> void: if not Hud.by_touch() and not PadInput.on: f.grab_focus())
	_sheet.add_child(f)
	_lines.append(f)
	return f


# -------- join: the kitchens on this Wi-Fi, or the number a friend reads out

func _page_join() -> void:
	_big = Vector2(600, 512)
	var y := _head("Join a friend")
	_rows(y)
	var low := _big.y - PAD.y - 100
	_rule(low - 8)
	var f := _field(Rect2(PAD.x + 48, low + 4, 270, 50), _typed, "Friend's number", 8)
	f.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	f.text_changed.connect(func(t: String) -> void:              # digits only, and a gap in the middle, as it is read out
		var d := ""
		for c in t:
			if c >= "0" and c <= "9" and d.length() < 6:
				d += c
		_typed = d if d.length() < 4 else d.substr(0, 3) + " " + d.substr(3)
		if _typed != t:
			f.text = _typed
			f.caret_column = _typed.length())
	var knock := Chalk.new("press", "", "Knock")
	knock.position = Vector2(_big.x - PAD.x - 130, low + 2)
	knock.size = Vector2(130, 52)
	var send := func() -> void:
		if _typed != "":
			go.emit(_typed)
	knock.pressed.connect(send)
	f.text_submitted.connect(func(_s: String) -> void: send.call())
	_sheet.add_child(knock)
	_lines.append(knock)
	_note = Label.new()
	_note.material = Chalk.mat()
	_note.add_theme_font_override("font", Chalk.FONT)
	_note.add_theme_font_size_override("font_size", 28)
	_note.add_theme_color_override("font_color", Color(0.98, 0.74, 0.50))
	_note.position = Vector2(PAD.x + 48, low + 60)
	_note.size = Vector2(_big.x - PAD.x * 2 - 48, 40)
	_note.text = _said
	_sheet.add_child(_note)


## somebody is on the way to a friend: that can take a while, and one can turn back
func _page_knock() -> void:
	_big = Vector2(460, 300)
	var who := Control.new()
	who.material = Chalk.mat()
	who.mouse_filter = MOUSE_FILTER_IGNORE
	who.size = Vector2(_big.x, 120)
	who.draw.connect(func() -> void:
		var at := int(_t * 2.5) % 4                          # a hood on its way, and what it leaves behind
		for i in 4:
			if i != at:
				who.draw_rect(Rect2(Vector2(_big.x * 0.5 - 90 + i * 60 - 3, 71).round(), Vector2(6, 6)), Color(Marks.CHALK, 0.5))
		Marks.draw(who, "hood", Vector2(_big.x * 0.5 - 90 + at * 60, 64), 5.0, Marks.CHALK))
	who.name = "Moving"
	_sheet.add_child(who)
	var w := _line(118, Chalk.new("words", "", "Knocking"))
	w.position.x = (_big.x - Chalk.FONT.get_string_size("Knocking", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x) * 0.5 - 4.0
	_press(200, "back", "Never mind", func() -> void: back())


func _rows(y: float) -> void:
	if _found.is_empty():
		_dots = _line(y, Chalk.new("words", "", "Looking"))
		_dots.position.x += 48
		_dots.modulate.a = 0.9
		var w := _line(y + 44, Chalk.new("words", "", "on Wi-Fi and Steam" if Net.pals.can() else "on this Wi-Fi"))
		w.position.x += 48
		w.letters = 28
		w.modulate.a = 0.85
		return
	var all := _found.keys().filter(func(k: String) -> bool: return int(_found[k].cooks) < Net.MOST)
	for k: String in all + _found.keys().filter(func(k: String) -> bool: return k not in all):      # first where there is room
		var f: Dictionary = _found[k]
		var l := _press(y, "pot", _short(str(f.name), 300.0), func() -> void: go.emit(k), 56)
		var full := int(f.cooks)
		var seats := Control.new()                           # four hoods: who is there, and who could still come
		seats.material = Chalk.mat()
		seats.mouse_filter = MOUSE_FILTER_IGNORE
		seats.draw.connect(func() -> void:
			for i in 4:
				Marks.draw(seats, "hood" if i < full else "free", Vector2(l.size.x - 138 + i * 38, 28), 3.0, Marks.CHALK, 0.95 if i < full else 0.35))
		l.add_child(seats)
		y += 58
		if y > _big.y - 190:
			break


func found(list: Dictionary) -> void:
	if page != "join" or str(list) == str(_found) or _pressing():
		return
	var writes := _typed != ""
	for l in _lines:
		if l is LineEdit and l.has_focus() and (writes or Hud.by_touch()):      # don't take the pen out of somebody's hand
			return
	_found = list.duplicate(true)
	_rewrite()


func note(t: String) -> void:
	_said = t
	if _note:
		_note.text = t


# -------- the carts one had before

const CARTS := 6                 # on one page
var _carts_from := 0
var _old := {}                   # the one you have pressed, see Saved.old()


func _page_carts() -> void:
	var all := Saved.old_ones()
	var pages := maxi(1, ceili(all.size() / float(CARTS)))
	_carts_from = mini(_carts_from, (pages - 1) * CARTS)
	_big = Vector2(560, PAD.y * 2 + 74 + (maxi(1, mini(all.size(), CARTS)) + (1 if pages > 1 else 0)) * 58)
	var y := _head("Old carts")
	if all.is_empty():
		_line(y, Chalk.new("words", "", "None is left"))
	for c: Dictionary in all.slice(_carts_from, _carts_from + CARTS):
		var l := _press(y, "wheel" if c.journey else "pot", _short(c.name, 300.0) if c.name else "Day %d" % c.day, func() -> void:
			_old = c
			show_page("cart", _cam, false), 56)
		_coins(l, c.coins)
		y += 58
	if pages > 1:
		var l := _press(y, "", "More", func() -> void:
			_carts_from = (_carts_from + CARTS) % (pages * CARTS)
			_rewrite(), 56)
		l.name = "More"
		l.hint = "%d of %d" % [_carts_from / CARTS + 1, pages]


func _coins(l: Chalk, n: int) -> void:
	var many := Control.new()
	many.material = Chalk.mat()
	many.mouse_filter = MOUSE_FILTER_IGNORE
	many.draw.connect(func() -> void:
		var t := str(n)
		many.draw_string(Chalk.FONT, Vector2(l.size.x - 14 - Chalk.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, 39), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Marks.CHALK)
		Marks.draw(many, "coin", Vector2(l.size.x - 104, 28), 2.5, Color(0.93, 0.72, 0.34)))
	l.add_child(many)


## one of them: cook on with it, give it a name, or throw it away
func _page_cart() -> void:
	_big = Vector2(560, PAD.y * 2 + 74 + 4 * 58)
	var y := _head(_short(_old.name, 380.0, 42) if _old.name else "Day %d" % _old.day)
	var what := _line(y, Chalk.new("words", "wheel" if _old.journey else "pot", "%s, day %d" % ["Journey" if _old.journey else "Endless", _old.day]), 56)
	_coins(what, _old.coins)
	_mark(y + 116, "pencil")
	var f := _field(Rect2(PAD.x + 48, y + 116, _big.x - PAD.x * 2 - 60, 50), _old.name, "Give it a name", Saved.LONG_NAME)
	f.text_changed.connect(func(t: String) -> void: _old.name = t.strip_edges())
	var writes := func() -> void:
		if _old.name != _old.get("was", ""):
			_old.was = _old.name
			Saved.rename(_old.file, _old.name)
	_old.was = _old.name
	var goes := _press(y + 58, "ladle", "Cook on", func() -> void:
		writes.call()
		take.emit(_old.file), 56)
	_lines.erase(goes)                                       # it stands over the name, and is the first that is pointed at
	_lines.insert(_lines.find(f), goes)
	f.focus_exited.connect(writes)
	f.text_submitted.connect(func(_t: String) -> void:
		writes.call()
		_rewrite())
	f.tree_exiting.connect(writes)
	var away := _press(y + 174, "broom", "Throw away", Callable(), 56)
	away.pressed.connect(func() -> void:
		if away.text == "Throw away":                        # never by one press
			away.text = "Really? For good"
			away.tint = Color(0.93, 0.55, 0.45)
			away.queue_redraw()
			return
		_old.was = _old.name                                 # nothing is written into it any more
		Saved.throw_away(_old.file)
		hear("page", 0.6, 0.7)
		_turn_back()
		thrown.emit())
	away.focus_exited.connect(func() -> void:
		away.text = "Throw away"
		away.tint = Color(0, 0, 0, 0)
		away.queue_redraw())


# -------- in the middle of cooking

func _page_pause() -> void:
	_offers = _offered()
	var more := 54.0 * _offers.count("+")
	_big = Vector2(520, 576 + more)
	var y := PAD.y - 4
	var who := Control.new()
	who.material = Chalk.mat()
	who.mouse_filter = MOUSE_FILTER_IGNORE
	who.position = Vector2(PAD.x, y)
	who.size = Vector2(_big.x - PAD.x * 2, 140)
	who.draw.connect(_draw_company.bind(who))
	who.name = "Who"
	_sheet.add_child(who)
	y += 140
	_rule(y)
	y += 10
	if called:
		var come := _press(y, "letter", _short("Go to " + str(called.title), 380.0), Callable())
		come.name = "Come"
		come.tint = Color(0.95, 0.78, 0.45)
		var text := come.text
		come.pressed.connect(func() -> void:
			if come.text == text and _all_go(come):
				return
			_say_yes())
		come.focus_exited.connect(func() -> void: come.text = text)
		y += 54
	_press(y, "pot", "Cook on", put_away).hint = "" if _company() else "Everything waits"
	if _can_call():
		y += 54
		_press(y, "free", "Invite", func() -> void: show_page("invite", _cam, false))
	_press(y + 54, "broom", "Tidy the table", func() -> void:
		put_away()
		tidy.emit())
	_press(y + 108, "pad" if PadInput.on else "mouse" if not Hud.by_touch() else "finger", "Controls", func() -> void: show_page("controls", _cam, false))
	_switch(y + 162, "book", "Tutorial", "guide")
	_press(y + 216, "ladle", "Settings", func() -> void: show_page("settings", _cam, false))
	var out := _press(y + 270, "leave", "Leave", Callable())
	out.pressed.connect(func() -> void:
		if out.text == "Leave" and _all_go(out):
			return
		put_away()
		leave.emit())
	out.focus_exited.connect(func() -> void: out.text = "Leave")


## this is your kitchen and others are in it: they would have to go too, so it asks once
func _all_go(l: Chalk) -> bool:
	if not Net.hosting or kitchen == null or kitchen.cooks.size() < 2:
		return false
	l.text = "Really? All must go"
	l.queue_redraw()
	return true


## four hoods in their colours with the names under them, and how friends get in
func _draw_company(on: Control) -> void:
	var there := {}
	if kitchen:
		for c: Cook in kitchen.cooks.values():
			there[c.seat % 4] = "You" if c.local else c.title
	for i in 4:
		var x := on.size.x * (i + 0.5) / 4.0
		var here: bool = there.has(i)
		Marks.draw(on, "hood" if here else "free", Vector2(x, 28), 5.0, Cook.COLORS[i].lightened(0.25) if here else Marks.CHALK, 1.0 if here else 0.25)
		if here:
			var t: String = there[i]
			while t.length() > 2 and Chalk.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x > on.size.x / 4.0 - 6.0:
				t = t.substr(0, t.length() - 1)
			on.draw_string(Chalk.FONT, Vector2(x - 60, 76), t, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Marks.CHALK)
	if there.size() >= 4 or not (Net.hosting or Net.code):                      # friends who are in can read the code out too
		return
	var big := 40 if Net.code else 30                                           # through the internet; without it the short one, for the same Wi-Fi
	var n := Net.code.substr(0, 3) + " " + Net.code.substr(3) if Net.code else Net.number()
	if Net.reaching and Net.code == "":
		n = ". . . .".substr(0, 1 + (int(_t * 2.5) % 4) * 2)
	if n == "":
		return
	var word := "Friends type  "
	var a := Chalk.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var b := Chalk.FONT.get_string_size(n if n[0] != "." else ". . . .", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var x := (on.size.x - a - b) * 0.5
	on.draw_string(Chalk.FONT, Vector2(x, 122), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Marks.CHALK)
	on.draw_string(Chalk.FONT, Vector2(x + a, 122), n, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.95, 0.78, 0.45))


func company_changed() -> void:
	var w := _sheet.get_node_or_null("Who")
	if w:
		w.queue_redraw()


# -------- calling a friend, and being called

func _can_call() -> bool:
	return cooking and Net.pals.can_invite() and kitchen != null and kitchen.cooks.size() < Net.MOST


## changes when the pause slate has another line to offer than a moment ago
func _offered() -> String:
	return ("+" + str(called.where) if called else "") + ("+i" if _can_call() else "") + (" friends" if _company() else "")


## somebody else is in this kitchen: then it goes on while one reads, see Main._rest()
func _company() -> bool:
	return kitchen != null and kitchen.cooks.size() > 1


func _look_again() -> void:
	if _pressing():
		return
	match page:
		"pause":
			if _offers != _offered():
				_rewrite()
		"invite":
			if not _can_call():                              # the last place is taken, or Steam is gone
				_turn_back()
			elif _ask_pals():
				_rewrite()


## not while somebody holds a line down: it would be another one when they let go
func _pressing() -> bool:
	return _lines.any(func(l: Control) -> bool: return l is Chalk and l._down)


## Who is online. Nobody changes places while one looks at them, or one would call somebody else: new ones come below. True if it looks different
func _ask_pals() -> bool:
	var was := str(_pals)
	var now := {}
	for f: Dictionary in Net.pals.friends():
		now[f.id] = f
	for p: Dictionary in _pals:
		if p.said and Time.get_ticks_msec() - p.since > 30000:      # one may ask again
			p.said = ""
		p.here = now.has(p.id)
		if p.here:
			p.name = str(now[p.id].name)
			p.playing = bool(now[p.id].playing)
			now.erase(p.id)
	for f: Dictionary in now.values():
		_pals.append({id = f.id, name = str(f.name), playing = bool(f.playing), here = true, said = "", since = 0})
	return str(_pals) != was


func _page_invite() -> void:
	const ROWS := 6
	var pages := ceili(_pals.size() / float(ROWS))
	_big = Vector2(560, PAD.y * 2 + 74 + 56 * (clampi(_pals.size(), 2, ROWS) + (1 if pages > 1 else 0)))
	var y := _head("Invite")
	if _pals.is_empty():
		var w := _line(y, Chalk.new("words", "", "Nobody is online"))
		w.position.x += 48
		w.modulate.a = 0.9
	for p: Dictionary in _pals.slice(_pals_from, _pals_from + ROWS):
		var l := _press(y, "hood", _short(p.name, 280.0), Callable(), 56)
		l.name = "Pal%d" % _pals.find(p)
		l.hint = p.said if p.said else ("gone" if not p.here else "playing" if p.playing else "")
		if not p.here or p.said:
			l.modulate.a = 0.6
		l.pressed.connect(func() -> void:
			if p.here and p.said != "invited":
				p.said = "invited" if Net.pals.invite(p.id) else "not sent"
				p.since = Time.get_ticks_msec()
				l.hint = p.said
				l.modulate.a = 0.6
				l.queue_redraw())
		y += 56
	if pages > 1:
		var l := _press(y, "", "More", func() -> void:
			_pals_from = (_pals_from + ROWS) % (pages * ROWS)
			_rewrite(), 56)
		l.hint = "%d of %d" % [_pals_from / ROWS + 1, pages]


## at the start: somebody asks for this player
func _page_called() -> void:
	_big = Vector2(460, 300)
	var head := Control.new()
	head.material = Chalk.mat()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.size = Vector2(_big.x, 116)
	var t := _short(str(called.get("title", "")), _big.x - 200.0, 34) + " invites you"
	head.draw.connect(func() -> void:
		Marks.draw(head, "letter", Vector2(_big.x * 0.5, 44), 4.0, Color(0.95, 0.78, 0.45))
		head.draw_string(Chalk.FONT, Vector2(0, 104), t, HORIZONTAL_ALIGNMENT_CENTER, _big.x, 34, Marks.CHALK))
	_sheet.add_child(head)
	_press(142, "pot", "Go there", _say_yes)
	_press(200, "back", "Not now", func() -> void: back())


func _say_yes() -> void:
	var where := str(called.get("where", ""))
	called = {}
	if where:
		follow.emit(where)


# -------- the notebook: not the slate, but held up the same way

func _page_book() -> void:
	_big = Notebook.BIG
	book = Notebook.new(kitchen)
	_sheet.add_child(book)
	_thing.add_child(book.thing)
	for m: MeshInstance3D in book.thing.find_children("*", "MeshInstance3D", true, false):
		m.layers = LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 0.5
	var arrow := Chalk.new("press", "back", "")
	arrow.tint = Sketch.INK
	arrow.position = Vector2(16, 14)
	arrow.size = Vector2(66, 54)
	arrow.pressed.connect(back)
	_sheet.add_child(arrow)
	_lines.append(arrow)
	_lines.append_array(book.lines())


## a click beside it closes it
func _unhandled_input(e: InputEvent) -> void:
	if page == "book" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not covers(e.position):
		get_viewport().set_input_as_handled()
		back()


# -------- settings

func _page_settings() -> void:
	var phone := OS.has_feature("mobile") or Hud.by_touch()
	_big = Vector2(620, 0)
	var rows: Array[Callable] = [
		func(y: float) -> void: _slide(y, "ear", "Sound", "sound", 0, 10),
		func(y: float) -> void: _slide(y, "tree", "Forest", "forest", 0, 10),
		func(y: float) -> void: _slide(y, "turn", "Look speed", "thumb" if PadInput.on else "look", 1, 10),
		func(y: float) -> void: _slide(y, "eye", "View", "view", 50, 90, 2, func(v: float) -> String: return str(int(v))),
		func(y: float) -> void: _slide(y, "flame", "Brightness", "bright", 0, 10),
		func(y: float) -> void:
			var l := _press(y, "picture", "Picture", Callable())
			l.hint = view.title() if view else ""
			l.pressed.connect(func() -> void:
				view.choose((view.look + 1) % PixelView.LOOKS.size())
				l.hint = view.title()
				l.queue_redraw()),
	]
	if phone:
		rows.append(func(y: float) -> void: _slide(y, "button", "Buttons", "buttons", 1, 10))
		rows.append(func(y: float) -> void: _switch(y, "battery", "Save battery", "calm"))
	else:
		rows.append(func(y: float) -> void: _switch(y, "corners", "Full screen", "full"))
	rows.append(func(y: float) -> void: _press(y, "mitten", "Comfort", func() -> void: show_page("comfort", _cam, false)))
	rows.append(func(y: float) -> void:
		_mark(y, "hood")
		var f := _field(Rect2(PAD.x + 48, y, 300, 50), Settings.now.name, Net.my_name(), 16)
		f.text_changed.connect(func(t: String) -> void: Settings.put("name", t.strip_edges().replace("|", " "))))
	if cooking:
		rows.append(func(y: float) -> void: _press(y, "clock", "Speed check", func() -> void:
			put_away()
			start_check.emit()).hint = "%d seconds" % SpeedCheck.LONG)
	else:
		rows.append(func(y: float) -> void: _press(y, "heart", "Credits", func() -> void: show_page("credits", _cam, false)))
	var high := 52.0 if rows.size() < 10 else 50.0
	_big.y = PAD.y * 2 + 66 + rows.size() * high
	var y := _head("Settings")
	for r in rows:
		r.call(y)
		y += high


# -------- whose work is in the game. Both texts lie in licences/ and go along with every build

func _page_credits() -> void:
	_big = Vector2(900, 620)
	var y := _head("Credits")
	_read(y, "res://licences/CREDITS.txt", 32, _big.y - PAD.y - 56.0 - y)
	_press(_big.y - PAD.y - 50.0, "slip", "Licence texts", func() -> void: show_page("licences", _cam, false))


func _page_licences() -> void:
	_big = Vector2(900, 620)
	var y := _head("Licence texts")
	_read(y, "res://licences/LICENCES.txt", 28, _big.y - PAD.y - y)


func _read(y: float, file: String, letters: int, high: float) -> void:
	var r := LongText.new(file, letters, _big.x - PAD.x * 2)
	r.position = Vector2(PAD.x, y)
	r.size = Vector2(_big.x - PAD.x * 2, high)
	_sheet.add_child(r)
	_lines.append(r)


## what makes it easier for one and would bother another
func _page_comfort() -> void:
	var phone := OS.has_feature("mobile") or Hud.by_touch()
	var all := [["finger" if phone else "mitten", "Helping hands", "helps"], ["flame", "Burning sign", "smell"], ["flip", "Upside-down look", "flip"]]
	if phone:
		all.append(["mitten", "Left-handed", "left"])
		all.append(["bell" if Marks.PICTURES.has("bell") else "button", "Phone shakes", "shakes"])
	else:
		all = [["word", "Names", "names"]] + all + [["mouse", "Hand works on", "works_on"], ["hush", "Quiet when away", "hush"]]
	if PadInput.on:
		all = all.filter(func(a: Array) -> bool: return a[2] != "left") + [["pad", "Rumble", "rumble"]]
	_big = Vector2(620, PAD.y * 2 + 66 + all.size() * 54.0)
	var y := _head("Comfort")
	for a: Array in all:
		_switch(y, a[0], a[1], a[2])
		y += 54.0


func _mark(y: float, what: String) -> void:
	var m := _line(y, Chalk.new("words", what, ""))
	m.size.x = 48


# -------- controls: a picture and a word or two

func _page_controls() -> void:
	var touch := Hud.by_touch()
	_big = Vector2(900, 584)
	var y := _head("Controls")
	if PadInput.on:
		_pad_controls(y)
		return
	var all := [["drag", "Look"], ["tap", "Take, put,\ngo there"], ["stick", "Walk,\nfar: run"], ["palm", "Hand for\nthe dot"], ["hold", "Cut, stir,\npour, move\na station"], ["arrow", "Jump"], ["fling", "Throw"], ["spin", "Turn what\nyou hold"], ["home", "Put away"], ["slips", "All orders"], ["show", "Show a\nfriend"]] if touch \
			else [["click", "Take,\nput down"], ["right", "Throw"], ["hold", "Cut, stir,\npour, move\na station"], ["wheel", "Turn what\nyou hold,\nalso F"], ["other", "Other\nhand"], ["keys", "Walk"], ["shift", "Run"], ["space", "Jump"], ["home", "Put away"], ["slips", "All orders"], ["show", "Show a\nfriend"]]
	for i in all.size():
		var c := Control.new()
		c.material = Chalk.mat()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.position = Vector2(PAD.x + (i % 3) * 280, y + 6 + (i / 3) * 116)
		c.size = Vector2(270, 110)
		c.draw.connect(_draw_control.bind(c, all[i][0], all[i][1], touch))
		_sheet.add_child(c)


func _pad_controls(y: float) -> void:
	var all := [["right", "Right hand:\ntake, put,\ncut, stir"], ["left", "Left hand"], ["look", "Look, and\nmove your\nhand"], ["walk", "Walk,\npress: run"],
		["throw", "Throw"], ["turn", "Turn what\nyou hold"], ["away", "Put away"], ["swap", "Change\nhands"], ["jump", "Jump"], ["orders", "All orders"], ["show", "Show a\nfriend"]]
	for i in all.size():
		var c := Control.new()
		c.material = Chalk.mat()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.position = Vector2(PAD.x + (i % 3) * 280, y + 6 + (i / 3) * 116)
		c.size = Vector2(270, 110)
		c.draw.connect(func() -> void:
			var m := Vector2(50, 46)
			match all[i][0]:
				"look":
					PadMarks.stick(c, m, 0, Vector2.ZERO, false, true)
				"walk":
					PadMarks.stick(c, m, 1, Vector2.ZERO, false, true)
				_:
					PadMarks.draw(c, all[i][0], m, false, true)
			_say_beside(c, all[i][1]))
		_sheet.add_child(c)


func _say_beside(on: Control, word: String) -> void:
	var said := word.split("\n")
	for i in said.size():
		on.draw_string(Chalk.FONT, Vector2(114, 56 + (i - (said.size() - 1) * 0.5) * 30.0), said[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Marks.CHALK)


func _draw_control(on: Control, what: String, word: String, touch: bool) -> void:
	var c := Marks.CHALK
	var m := Vector2(50, 46)
	match what:
		"click":
			Marks.draw(on, "mouse", m, 5.0, c)
		"right":
			Marks.draw(on, "mouse_right", m, 5.0, c)
		"other":
			_key(on, m, "Q", 30)
		"home", "slips":
			if touch:
				on.draw_arc(m, 32, 0, TAU, 28, Color(c, 0.8), 3.0)
				Marks.draw(on, "away" if what == "home" else "slip", m, 4.0, c)
			else:
				_key(on, m, "R" if what == "home" else "Tab", 30 if what == "home" else 58)
		"show":
			if touch:
				on.draw_arc(m, 32, 0, TAU, 28, Color(c, 0.8), 3.0)
				Marks.draw(on, "eye", m, 4.0, c)
			else:                                            # the wheel, pressed
				Marks.draw(on, "bare", m, 5.0, c)
				on.draw_rect(Rect2(m + Vector2(-7, -20), Vector2(14, 20)), Color(0.90, 0.50, 0.20))
		"fling":
			on.draw_arc(m, 32, 0, TAU, 28, Color(c, 0.8), 3.0)
			for i in 4:
				on.draw_circle(m + Vector2(-0.46 + i * 0.22, 0.26 - sin((i + 0.4) * 0.62) * 0.52) * 32.0, 1.8 + 0.6 * i, c)
			on.draw_circle(m + Vector2(13, -6), 5.5, Color(0.90, 0.50, 0.20))
		"spin":
			on.draw_arc(m, 32, 0, TAU, 28, Color(c, 0.8), 3.0)
			Marks.round_arrows(on, m, 16.0, c)
		"hold":
			Marks.draw(on, "finger" if touch else "mouse", m + Vector2(-6, 0), 5.0 if touch else 4.0, c)
			for i in 9:                                      # round and round
				var a := TAU * i / 11.0 - 0.4
				on.draw_rect(Rect2((m + Vector2(-6, 0) + Vector2.from_angle(a) * Vector2(50, 44)).round() - Vector2(3, 3), Vector2(6, 6)), Color(0.90, 0.50, 0.20))
		"wheel":
			Marks.draw(on, "bare", m, 5.0, Color(c, 0.75))
			on.draw_rect(Rect2((m + Vector2(-2.5, -17.5)).round(), Vector2(5, 15)), Color(0.90, 0.50, 0.20))
			for s: float in [-1.0, 1.0]:                     # forwards and back
				for i in 4:
					on.draw_rect(Rect2((m + Vector2(43.0 - (14 - i * 4), s * (9 + i * 4) - 2)).round(), Vector2(28 - i * 8, 4)), Color(0.90, 0.50, 0.20))
		"keys":
			for k: Array in [["W", Vector2(0, -20)], ["A", Vector2(-34, 14)], ["S", Vector2(0, 14)], ["D", Vector2(34, 14)]]:
				_key(on, m + k[1], k[0], 30)
		"shift":
			_key(on, m, "Shift", 84)
		"space":
			_key(on, m, "Space", 96)
		"tap":
			Marks.draw(on, "finger", m, 6.0, c)
		"drag":
			Marks.draw(on, "finger", m + Vector2(0, 8), 5.0, c)
			Marks.draw(on, "turn", m + Vector2(0, -32), 5.0, Color(0.90, 0.50, 0.20))
		"stick":
			on.draw_arc(m, 36, 0, TAU, 28, Color(c, 0.8), 3.0)
			on.draw_circle(m + Vector2(0, -20), 13, c)
		"palm":
			on.draw_arc(m, 36, 0, TAU, 32, Color(0.90, 0.50, 0.20), 3.5)
			Marks.draw(on, "mitten", m, 4.0, c)
		"arrow":
			on.draw_arc(m, 32, 0, TAU, 28, Color(c, 0.8), 3.0)
			on.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -15), m + Vector2(15, 9), m + Vector2(-15, 9)]), c)
	_say_beside(on, word)


func _key(on: Control, at: Vector2, t: String, wide: float) -> void:
	var r := Rect2(at - Vector2(wide * 0.5, 15), Vector2(wide, 30))
	for l in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
		Marks.line(on, l[0], l[1], Color(Marks.CHALK, 0.75), 3.0, 5)
	on.draw_string(Chalk.FONT, at + Vector2(-wide * 0.5, 8), t, HORIZONTAL_ALIGNMENT_CENTER, wide, 24, Marks.CHALK)
