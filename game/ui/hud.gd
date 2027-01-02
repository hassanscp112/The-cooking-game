class_name Hud
extends Control
## Everything on the glass: the slate with the menus (board.gd), the point you aim with, small moving pictures that show a
## movement until you have done it once, who your friends are, and the few buttons a phone needs. All of it at full size.
## What can be in the world is in the world: the start is title.gd.

signal go(where: String)
signal follow(where: String)
signal leave
signal check
signal turn_back
signal tidy
signal pressed_button(b: String)

const INK := Color(0.05, 0.035, 0.03)
const CHALK := Marks.CHALK
const CARROT := Color(0.93, 0.55, 0.24)
const FONT := preload("res://assets/ui/chalk.ttf")
const NAME := preload("res://assets/ui/name.ttf")
const WORD := 32                 # every word over the picture is at least this large, in the smallest window too
const SMALL := 28                # only what one looks up: speed, version, friends far away
const EDGE := 12                 # and has a dark edge, for snow and fire behind it
const TAUGHT := 3                # so often the ring says which button
const STICK := 84.0              # the buttons of a phone, half as wide as they are, in a picture that is 720 high: 1 mm is about 10 of these
const HAND := 64.0
const JUMP := 38.0
const MENU := 30.0
static var _touch := false
static var me: Hud
var touch: bool:
	get: return _touch
	set(v): _touch = v
var board := Board.new()
var front := Control.new()       # the game's name, at the start
var kitchen: Kitchen
var view: PixelView
var _on := false                 # cooking
var _cart := {}
var _asks := ""
var _note := Label.new()
var _toast := Label.new()
var _speed := Label.new()
var _glass := Control.new()      # the buttons of a phone
var _aim := Control.new()
var _names := Control.new()
var orders := OrderFan.new()     # every slip at once, see evening/order_fan.gd
var fame := FameBar.new()        # how well known the cart is, see ui/fame_bar.gd
var guide := GuidePage.new()     # somebody shows you how to cook, see guide/
var smell: Smell
var _burns := Control.new()      # where it burns while you look elsewhere
var signs := Signs.new()         # what a friend shows you
var _word := ""                  # what you look at
var _word_t := 0.0
var _order_t := 0.0
var _away_t := 0.0
var _aim_what := ""
var _aim_new := false
var _way := ""
var _aim_busy := false
var _ring_now := {}              # see ring()
var _ring_at := Vector2.INF
var _ring_was := 0.0             # how full it was
var _ring_pops := {}             # the piece that has just come -> 1..0
var _ring_hop := 0.0             # the whole ring jumps a little with it
var _ring_small := 0.0           # 1: the hands are at work
var _ring_end := {}              # it is full: {at, t}
var _ring_done := 0              # so many were filled
var _row := Control.new()
var _row_now := {}               # see row()
var _row_was := {}               # row -> {mark: how far}
var _row_pops := {}
var _row_t := 0.0                # so long it still shows
var _row_a := 0.0
var _stamp := ""
var _stamp_t := 0.0
var _toast_t := 0.0
var _toast_light := false
var _toast_off := Vector2.ZERO   # how far its two ends are from the edges of the picture
var _note_t := 0.0
var _jump_t := 0.0
var _throw_t := 0.0
var _full := false               # something is in your hands
var _turns := false              # and it can be turned
var _told := {}                  # what the two buttons do with it: seconds each of them was up
var _menu_t := 0.0
var _stick_to := Vector2.ZERO
var _stick_t := 0.0
var _safe := Rect2()             # without the holes and round corners of a phone
var _away: Array[Node3D] = []    # not drawn while the slate is up
var _hinted := {}                # movement -> seconds its picture was up: at some point enough is enough
var _call := Control.new()       # a friend asks for you, while you cook
var _call_t := 0.0
var _call_at := Rect2()
var _met := {}                   # friend -> seconds since they came: their name stays a moment


static func by_touch() -> bool:
	return _touch


func is_cooking() -> bool:
	return _on


## a controller instead of the mouse, or the other way round: every picture of a button is another one now
func other_device() -> void:
	_tell = []
	for c: Control in [_aim, _glass, _call]:
		c.queue_redraw()
	board.other_device()


func _init() -> void:
	me = self
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available()
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 28
	theme = t
	var dots: FontFile = NAME                                # its letters are made of squares, and those stay sharp
	dots.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	dots.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED


func _ready() -> void:
	orders.kitchen = kitchen
	fame.kitchen = kitchen
	signs.kitchen = kitchen
	signs.view = view
	signs.hud = self
	guide.hud = self
	for c: Control in [orders, _names, _burns, signs, _row, guide, _aim, _glass, front, _call]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	_glass.add_sibling(fame)
	_aim.draw.connect(_draw_aim)
	_row.draw.connect(_draw_row)
	_glass.draw.connect(_draw_glass)
	_names.draw.connect(_draw_names)
	_burns.draw.connect(_draw_burns)
	front.draw.connect(_draw_front)
	_call.draw.connect(_draw_call)
	_call.visible = false
	for l: Array in [[_toast, 34], [_note, WORD], [_speed, SMALL]]:
		edge(l[0], l[1])
		add_child(l[0])
	_toast.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 26)
	_note.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 20)
	_note.grow_vertical = GROW_DIRECTION_BEGIN
	_speed.position = Vector2(20, 14)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_speed.visible = false
	board.kitchen = kitchen
	board.view = view
	add_child(board)
	board.go.connect(func(w: String) -> void: go.emit(w))
	board.follow.connect(func(w: String) -> void: follow.emit(w))
	board.leave.connect(func() -> void: leave.emit())
	board.tidy.connect(func() -> void: tidy.emit())
	board.start_check.connect(func() -> void: check.emit())
	board.turn_back.connect(func() -> void: turn_back.emit())
	board.turned.connect(_turned)
	resized.connect(_fit)
	Settings.hear(func(_w: String) -> void: _fit())
	cooking(false)


## how a word looks that lies on the picture
static func edge(l: Label, big := WORD) -> void:
	l.add_theme_font_size_override("font_size", big)
	l.add_theme_color_override("font_color", CHALK)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", EDGE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE


func _fit() -> void:
	_safe = Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var s := Vector2(DisplayServer.screen_get_size())
		var r := Rect2(DisplayServer.get_display_safe_area())
		if s.x > 0.0 and r.size.x > s.x * 0.5:
			var k := size / s
			_safe = Rect2(r.position * k, r.size * k)
		var high := s.y / maxf(float(DisplayServer.screen_get_dpi()), 60.0) * 25.4      # millimetres
		_by_screen = clampf(68.0 / maxf(high, 1.0), 0.55, 1.15)
	for c: Control in [_aim, _glass, front]:
		c.queue_redraw()


# ------------------------------------------------------------ at the start

func _draw_front() -> void:
	_draw_cart()
	_draw_asks()
	var at := Vector2(_safe.position.x + 34, size.y - 268)
	for i in 3:
		var t: String = ["The", "Cooking", "Game"][i]
		var p := at + Vector2(0, i * 84)
		front.draw_string_outline(NAME, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, 16, INK)
		front.draw_string(NAME, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Color(0.93, 0.89, 0.80))
	front.draw_string_outline(FONT, Vector2(at.x + 4, size.y - 26), "Test " + str(ProjectSettings.get_setting("application/config/version")), HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, EDGE, INK)
	front.draw_string(FONT, Vector2(at.x + 4, size.y - 26), "Test " + str(ProjectSettings.get_setting("application/config/version")), HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, CHALK)


## what stands in chalk on the iron of the pot: the cart one can go on with, {day, coins}. Empty: nothing. `asks`: or what the words in the soup answer
func cart(what: Dictionary, asks := "") -> void:
	_cart = what
	_asks = asks
	front.queue_redraw()


func _draw_cart() -> void:
	if _cart.is_empty():
		return
	var day := "%sDay %d" % [_cart.name + "   " if _cart.has("name") else "", _cart.day]
	var all := str(_cart.coins)
	var a := FONT.get_string_size(day, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
	var b := FONT.get_string_size(all, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
	var x := size.x * 0.5 - (a + 70.0 + b) * 0.5
	var y := size.y - 20.0
	front.draw_string_outline(FONT, Vector2(x, y), day, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
	front.draw_string(FONT, Vector2(x, y), day, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK)
	Marks.draw(front, "coin", Vector2(x + a + 48.0, y - 10.0), 2.5, Color(0.93, 0.72, 0.34))
	front.draw_string_outline(FONT, Vector2(x + a + 70.0, y), all, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
	front.draw_string(FONT, Vector2(x + a + 70.0, y), all, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK)


## a question, and the words in the soup are its answers
func _draw_asks() -> void:
	if _asks:
		front.draw_string_outline(FONT, Vector2(0, size.y - 22.0), _asks, HORIZONTAL_ALIGNMENT_CENTER, size.x, 38, 12, INK)
		front.draw_string(FONT, Vector2(0, size.y - 22.0), _asks, HORIZONTAL_ALIGNMENT_CENTER, size.x, 38, CHALK)


func kitchens(found: Dictionary) -> void:
	board.found(found)


## a word about joining: on the slate if it is there, else on the glass
func note(t: String) -> void:
	_note.text = t
	board.note(t)
	_note.visible = board.page != "join"
	_note_t = 9.0


## on the way to a friend: the slate says so. It came to nothing: back to where one asks
func knocking(on: bool) -> void:
	if on and board.page == "join":
		board.show_page("knock", view.view.get_camera_3d(), false)
	elif on and board.page in ["", "called"] and not _on:    # straight there, without the list
		board.show_page("knock", view.view.get_camera_3d())
	elif not on and board.page == "knock":
		board.show_page("join", view.view.get_camera_3d())


# ------------------------------------------------------------ while cooking

func cooking(on: bool) -> void:
	_on = on
	board.cooking = on
	if on:
		note("")
	if not on:
		_met.clear()
		if board.page not in ["join", "settings", "knock", "called"]:
			board.put_away()
	_turned()


## the two mittens that hold the slate are yours, so the ones at the table are put away meanwhile, with what they hold
func _hands_off(off: bool) -> void:
	for n: Variant in _away:
		if is_instance_valid(n):
			n.visible = true
	_away.clear()
	var c := kitchen.my_cook() if kitchen else null
	if off and c:
		var soup: Liquids = kitchen.get_node_or_null("Liquids")
		for h: Hand in c.hands:
			_away.append(h)
			if h.held:
				_away.append(h.held.skin)
				if soup and soup.tops.has(h.held.id):
					_away.append(soup.tops[h.held.id])
		for n in _away:
			n.visible = false


func _turned() -> void:
	_hands_off(paused())
	front.visible = not _on and not board.open()
	_glass.visible = _on and touch and not board.open()
	_aim.visible = _on and not board.open()
	_row.visible = _aim.visible
	guide.visible = _aim.visible
	_names.visible = _on
	_burns.visible = _on and not board.open()
	signs.visible = _burns.visible
	if board.open() or not _on:
		orders.shut()
	if board.page == "join":
		_note.visible = false
		board.found(Net.found)


func paused() -> bool:
	return _on and board.open()


func show_pause(on: bool) -> void:
	if on:
		var c := kitchen.my_cook()
		board.colour = Cook.COLORS[c.seat % 4] if c else Color.WHITE
		board.show_page("pause", c.camera if c else get_viewport().get_camera_3d())
	else:
		board.put_away()


func show_book() -> void:
	var c := kitchen.my_cook()
	if c and not board.open():
		board.colour = Cook.COLORS[c.seat % 4]
		board.show_page("book", c.camera)


## who is here, and who came or went: [name, colour] of each friend
func friends(now: Dictionary) -> void:
	for who: int in now:
		if not _met.has(who):
			_met[who] = 0.0
			if _on:
				toast("%s is here" % now[who], 3.0, true)
	for who: int in _met.keys():
		if not now.has(who):
			_met.erase(who)
			if _on:
				toast("Somebody left" if now.is_empty() and Net.online else "A friend left", 3.0, true)
	board.company_changed()
	_glass.queue_redraw()


func _draw_names() -> void:
	var c := kitchen.my_cook() if kitchen else null
	if c == null or c.camera == null or board.open() or view == null:
		return
	var room := Vector2(view.view.size)
	for o: Cook in kitchen.cooks.values():
		if o.local:
			continue
		var at := o.head + Vector3(0, 0.46, 0)
		if c.camera.is_position_behind(at):
			continue
		var p := c.camera.unproject_position(at) / room * size
		p.y = maxf(p.y, 104.0)                               # somebody tall and near: over the hood then
		var far := c.head.distance_to(o.head)
		var aside := (p - size * 0.5).length() / size.y
		var a: float = maxf(1.0 - smoothstep(4.0, 5.0, _met.get(o.peer, 9.0)), 1.0 - smoothstep(0.22, 0.40, aside)) * (1.0 - smoothstep(9.0, 14.0, far))
		if a < 0.02:
			continue
		var big := int(clampf(34.0 - far * 1.2, 24.0, WORD))
		var w := FONT.get_string_size(o.title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		p = (p - Vector2(w * 0.5, 0)).round()
		_names.draw_string_outline(FONT, p, o.title, HORIZONTAL_ALIGNMENT_LEFT, -1, big, EDGE, Color(INK, a))
		_names.draw_string(FONT, p, o.title, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(Cook.COLORS[o.seat % 4].lightened(0.55), a))


# ------------------------------------------------------------ a friend asks for you

## While you cook it is only a line at the top, and the slate has "Go to ..." then. At the start the slate comes up with it
func called(title_: String, where: String) -> void:
	board.called = {title = title_, where = where, since = Time.get_ticks_msec()}
	_call_t = 8.0
	_call.queue_redraw()
	Board.hear("page", 0.6)


func _calling(dt: float) -> void:
	var c := board.called
	if c and Time.get_ticks_msec() - c.since > 180000 and board.page != "called":      # they have started without you
		board.called = {}
	if board.called.is_empty() or board.page in ["called", "pause"]:      # it stands on the slate
		_call_t = 0.0
	elif not board.open():
		_call_t = maxf(_call_t - dt, 0.0)
	_call.visible = _call_t > 0.0 and not board.open() and _on
	_call.modulate.a = clampf(_call_t * 2.0, 0.0, 1.0)


func _draw_call() -> void:
	if board.called.is_empty():
		return
	var t := Board._short(str(board.called.title), 320.0) + " invites you"
	var w := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var key := 0.0 if touch or not _on else 74.0             # what one presses to get to the slate
	var x := roundf((size.x - w - 50.0 - key) * 0.5)
	var y := _safe.position.y + 96.0
	_call_at = Rect2(x - 16.0, y - 32.0, w + key + 82.0, 64.0)
	_inked_on(_call, "letter", Vector2(x + 16.0, y), 3.0)
	_call.draw_string_outline(FONT, Vector2(x + 50.0, y + 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, EDGE, INK)
	_call.draw_string(FONT, Vector2(x + 50.0, y + 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, CHALK)
	if key:
		var r := Rect2(x + w + 72.0, y - 15.0, 52.0, 30.0)
		if PadInput.on:
			PadMarks.small(_call, "menu", r.get_center())
		else:
			_keycap(_call, r, "Esc")


func _keycap(on: Control, r: Rect2, t: String) -> void:
	on.draw_rect(r.grow(2.0), INK)
	on.draw_rect(r, CHALK)
	on.draw_rect(r.grow(-3.0), Color(0.20, 0.17, 0.15))
	on.draw_string(FONT, Vector2(r.position.x, r.position.y + 24.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, CHALK)


# ------------------------------------------------------------ a phone's buttons

func stick_wide() -> float:
	return STICK * _size()


func hand_wide() -> float:
	return HAND * _size()


func jump_wide() -> float:
	return JUMP * _size()


## as big as the player wants them, and on a tablet no bigger than on a phone: thumbs are the same
func _size() -> float:
	return Settings.button() * _by_screen


func _menu_at() -> Vector2:
	var r := MENU * _size()
	return Vector2(_safe.end.x - r - 26.0, _safe.position.y + r + 22.0)


func _aside(x: float) -> float:
	return _safe.position.x + x if Settings.now.left else _safe.end.x - x


## where the stick is: under the thumb as long as that walks
func stick_at() -> Vector2:
	if _stick_mid != Vector2.INF:
		return _stick_mid
	var r := stick_wide()
	return Vector2(_safe.end.x - r - 52.0 if Settings.now.left else _safe.position.x + r + 52.0, size.y - r - 46.0)


var _stick_mid := Vector2.INF
var _by_screen := 1.0


func stick_from(p: Vector2) -> void:
	var r := stick_wide() * 0.6
	_stick_mid = p.clamp(Vector2(r, r), size - Vector2(r, r))
	_stick_t = 1.0
	_glass.queue_redraw()


func stick_to(p: Vector2) -> void:
	var d := p - _stick_mid
	var most := stick_wide() * 1.7
	if _stick_mid != Vector2.INF and d.length() > most:
		_stick_mid = p - d.normalized() * most


func stick_home() -> void:
	_stick_mid = Vector2.INF
	_glass.queue_redraw()


## this is where the thumb that walks comes down
func walks_at(p: Vector2) -> bool:
	return (p.x > size.x * 0.64 if Settings.now.left else p.x < size.x * 0.36) and p.y > size.y * 0.36


## the big one under the other thumb: it does what the dot in the middle is on
func hand_at() -> Vector2:
	return Vector2(_aside(hand_wide() + 62.0), size.y - hand_wide() - 42.0)


## and the small ones in a bow round it, `n` from below to the far side
func _round_hand(n: int) -> Vector2:
	var way := Vector2.from_angle(PI + deg_to_rad(-4.0 + 41.0 * n)) * (hand_wide() + jump_wide() * 1.55)
	return hand_at() + (Vector2(-way.x, way.y) if Settings.now.left else way)


func jump_at() -> Vector2:
	return _round_hand(0)


func throw_at() -> Vector2:
	return _round_hand(1)


## back to its place
func away_at() -> Vector2:
	return _round_hand(2)


## turns what is in the hand
func turn_at() -> Vector2:
	return _round_hand(3)


## which of them a thumb came down on, or ""
func thumb_at(p: Vector2) -> String:
	if p.distance_to(hand_at()) < hand_wide() * 1.06:
		return "hand"
	var best := ""
	var near := jump_wide() * 1.4
	for b: Array in [["jump", jump_at(), true], ["hurl", throw_at(), can_throw()], ["away", away_at(), can_put_away()], ["turn", turn_at(), can_turn()]]:
		var d := p.distance_to(b[1])
		if b[2] and d < near:
			near = d
			best = b[0]
	if best == "" and p.distance_to(hand_at()) < hand_wide() * 1.3:
		return "hand"
	return "stick" if best == "" and _stick_mid == Vector2.INF and p.distance_to(stick_at()) < stick_wide() * 1.2 else best


## all orders: beside the one for the menu
func orders_at() -> Vector2:
	return _menu_at() - Vector2(MENU * _size() * 2.0 + 24.0, 0)


## what the dot is on, for friends: only while one is there
func show_at() -> Vector2:
	return orders_at() - Vector2(MENU * _size() * 2.0 + 24.0, 0)


func can_show() -> bool:
	return _met.size() > 0


var _show_t := 0.0
var _lacks_t := 0
var _lacks_now := false


## are you where the camp's missing things are sold? Asked about once a second
func _lacks() -> bool:
	if Time.get_ticks_msec() > _lacks_t:
		_lacks_t = Time.get_ticks_msec() + 900
		_lacks_now = not ShoppingList.needs(kitchen).is_empty()
	return _lacks_now


func put_away() -> void:
	_away_t = 0.15
	_glass.queue_redraw()


func can_turn() -> bool:
	return _turns


var turn_down := false:          # a finger is on it
	set(v):
		if v != turn_down:
			turn_down = v
			_glass.queue_redraw()
var hand_down := false:
	set(v):
		if v != hand_down:
			hand_down = v
			_glass.queue_redraw()


func can_throw() -> bool:
	return _full


func can_put_away() -> bool:
	return _full or _backs != ""


## What R, or the small button, does right here: "Put a kilo back". "": nothing of its own
func backs(t: String) -> void:
	if t != _backs:
		_backs = t
		_aim.queue_redraw()
		_glass.queue_redraw()


var _backs := ""


func _draw_backs() -> void:
	if _backs == "" or _aim_busy and _ring_now.is_empty():
		return
	var w := FONT.get_string_size(_backs, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	if touch:                                                # beside its button
		var b := away_at()
		var x := b.x - jump_wide() - 16.0 - w if not Settings.now.left else b.x + jump_wide() + 16.0
		_aim.draw_string_outline(FONT, Vector2(x, b.y + 9.0), _backs, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 9, INK)
		_aim.draw_string(FONT, Vector2(x, b.y + 9.0), _backs, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CHALK)
		return
	var p := Vector2(roundf(size.x * 0.5 - w * 0.5) + 16.0, roundf(size.y * 0.5) + 108.0)
	if PadInput.on:
		PadMarks.draw(_aim, "away", Vector2(p.x - 26.0, p.y - 8.0))
	else:
		_keycap(_aim, Rect2(p.x - 38.0, p.y - 20.0, 28.0, 28.0), "R")
	_aim.draw_string_outline(FONT, p, _backs, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
	_aim.draw_string(FONT, p, _backs, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CHALK)


func thrown() -> void:
	_throw_t = 0.15
	_glass.queue_redraw()


## what is in your hands: with something in them there are two things to do with it, and nobody guesses the second one. A small picture of
## the button and a word, until you have done each once. A station can only be put down
func hands(full: bool, done: Dictionary, throws := true, adds := false, puts := true, turns := false) -> void:
	if (full and turns) != _turns:
		_turns = full and turns
		_glass.queue_redraw()
	if (full and throws) != _full:
		_full = full and throws
		_glass.queue_redraw()
	var now := []
	if full:
		for w: Array in [["many", "Add one, hold for more"]] if adds else [["put", "Put down"], ["wheel", "Turn"], ["hurl", "Throw"], ["back", "Put away"]]:
			if not done.has(w[0]) and (puts or w[0] != "put") and (throws or w[0] in ["put", "many", "wheel"]) and (turns or w[0] != "wheel") and float(_told.get(w[0], 0.0)) < 40.0:
				now.append(w)
	elif not done.has("list") and float(_told.get("list", 0.0)) < 40.0 and _lacks():
		now.append(["list", "Shopping list"])
	elif can_show() and not done.has("show") and float(_told.get("show", 0.0)) < 40.0:
		now.append(["show", "Show a friend"])
	if now != _tell:
		_tell = now
		_aim.queue_redraw()


var _tell := []


func _draw_tell() -> void:
	if _tell.is_empty() or _aim_busy:
		return
	if touch:
		_draw_tell_thumb()
		return
	var y := size.y - 34.0
	for i in range(_tell.size() - 1, -1, -1):
		var what: String = _tell[i][0]
		var word: String = _tell[i][1]
		var w := FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
		var x := _safe.end.x - 40.0 - w
		_aim.draw_string_outline(FONT, Vector2(x, y + 9.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
		_aim.draw_string(FONT, Vector2(x, y + 9.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK)
		if PadInput.on:
			PadMarks.draw(_aim, {put = "left" if kitchen.flat and kitchen.flat.hand().number == 1 else "right", many = "right", hurl = "throw", wheel = "turn", back = "away", show = "show", list = "orders"}[what], Vector2(x - 36.0, y))
			y -= 48.0
			continue
		if what == "list":
			_keycap(_aim, Rect2(x - 68.0, y - 15.0, 55.0, 30.0), "Tab")
			y -= 48.0
			continue
		if what == "back":
			_keycap(_aim, Rect2(x - 43.0, y - 15.0, 30.0, 30.0), "R")
			y -= 48.0
			continue
		_inked_on(_aim, {hurl = "mouse_right", wheel = "bare", show = "bare"}.get(what, "mouse"), Vector2(x - 28.0, y), 3.0)
		if what == "show":
			_aim.draw_rect(Rect2(x - 32.0, y - 12.0, 8.0, 13.0), CARROT)
		if what == "wheel":
			_aim.draw_rect(Rect2(x - 30.0, y - 11.0, 4.0, 10.0), CARROT)
		y -= 48.0


## On glass: one word at a time, beside its button, and the one it means glows
func _draw_tell_thumb() -> void:
	var w := _thumb_word()
	if w.is_empty():
		return
	var word: String = w[1]
	var long := FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
	var b := _button_of(w[0])
	var at := Vector2(size.x * 0.5, size.y - 25.0)
	if w[0] == "wheel":                                      # the outermost one: over it
		at = Vector2(clampf(b.x, _safe.position.x + long * 0.5 + 20.0, _safe.end.x - long * 0.5 - 20.0), b.y - jump_wide() - 20.0)
	elif w[0] in ["show", "list"]:                           # under it
		at = Vector2(minf(b.x, _safe.end.x - long * 0.5 - 20.0), b.y + MENU * _size() + 34.0)
	elif w[0] != "many":                                     # beside it, towards the middle
		at = b + Vector2((jump_wide() + 18.0 + long * 0.5) * (1.0 if Settings.now.left else -1.0), 10.0)
	at = (at - Vector2(long * 0.5, 0)).round()
	_aim.draw_string_outline(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
	_aim.draw_string(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK)


func _thumb_word() -> Array:
	for w: Array in _tell:
		if w[0] != "put" and (w[0] == "many" or float(_told.get(w[0], 0.0)) < 9.0):
			return w
	return []


func _button_of(what: String) -> Vector2:
	return orders_at() if what == "list" else throw_at() if what == "hurl" else turn_at() if what == "wheel" else show_at() if what == "show" else away_at()


func button_at(p: Vector2) -> String:
	if _call.visible and _call_at.has_point(p):              # to the slate, where one can say yes
		return "menu"
	if _glass.visible and p.distance_to(orders_at()) < MENU * _size() + 10.0:
		return "orders"
	if _glass.visible and can_show() and p.distance_to(show_at()) < MENU * _size() + 10.0:
		return "show"
	return "menu" if _glass.visible and p.distance_to(_menu_at()) < MENU * _size() + 20.0 else ""


func press(b: String) -> void:
	if b == "orders":
		_order_t = 0.2
	elif b == "show":
		_show_t = 0.2
	else:
		_menu_t = 0.2
	pressed_button.emit(b)


func jumped() -> void:
	_jump_t = 0.15
	_glass.queue_redraw()


func stick(to: Vector2) -> void:
	_stick_to = to
	_stick_t = 1.0 if to != Vector2.ZERO else _stick_t
	_glass.queue_redraw()


## thin rings one looks through. They get clearer under the finger
func _draw_glass() -> void:
	var a := 0.40 + 0.35 * _stick_t
	var c := stick_at()
	var r := stick_wide()
	_ring(c, r, a)
	_glass.draw_circle(c + _stick_to * r * 0.8, r * 0.36 + 2.0, Color(INK, a))
	_glass.draw_circle(c + _stick_to * r * 0.8, r * 0.36, Color(CARROT if _stick_to.length() > 1.05 else CHALK, a))
	var h := hand_at()                                       # the big one. It is bright when the dot is on something
	var g := hand_wide()
	var hot := _aim_what not in ["", "put", "throw"] or _aim_busy
	var n := 1.0 if hand_down else 0.80 if hot else 0.45
	_glass.draw_circle(h, g, Color(CHALK, 0.22) if hand_down else Color(INK, n * 0.40))
	_glass.draw_arc(h, g, 0, TAU, 48, Color(INK, n), 8.0)
	_glass.draw_arc(h, g, 0, TAU, 48, Color(CARROT if hot or hand_down else CHALK, n), 4.0)
	Marks.draw(_glass, "mitten", h, g * 0.105 * (0.92 if hand_down else 1.0), Color(CHALK, maxf(n, 0.60)))
	var glow := _thumb_word()
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	var w := jump_wide()
	var j := jump_at()
	var b := 0.95 if _jump_t > 0.0 else 0.45
	_ring(j, w, b)
	_glass.draw_colored_polygon(PackedVector2Array([j + Vector2(0, -0.44) * w, j + Vector2(0.44, 0.24) * w, j + Vector2(-0.44, 0.24) * w]), Color(CHALK, b))
	if _full:                                                # something flies off in an arc
		var t := throw_at()
		var d := 0.95 if _throw_t > 0.0 else 0.55
		_ring(t, w, d)
		for i in 4:
			var at := t + Vector2(-0.46 + i * 0.22, 0.26 - sin((i + 0.4) * 0.62) * 0.52) * w
			_glass.draw_circle(at, (0.055 + 0.018 * i) * w, Color(CHALK, d))
		_glass.draw_circle(t + Vector2(0.42, -0.20) * w, 0.17 * w, Color(CARROT, d))
	if can_put_away():
		var e := 0.95 if _away_t > 0.0 else 0.55
		_ring(away_at(), w, e)
		Marks.draw(_glass, "away", away_at(), w * 0.10, Color(CHALK, e))
	if _turns:
		var s := turn_at()
		var d := 0.95 if turn_down else 0.55
		_ring(s, w, d)
		Marks.round_arrows(_glass, s, w * 0.50, Color(CHALK, d))
	if glow and glow[0] != "many":
		_glass.draw_arc(_button_of(glow[0]), MENU * _size() + 1.0 if glow[0] in ["show", "list"] else w + 1.0, 0, TAU, 40, Color(CARROT, 0.45 + 0.55 * beat), 5.0)
	var m := _menu_at()
	var k := _size()
	var o := 0.95 if _order_t > 0.0 or orders.on else 0.45
	_ring(orders_at(), MENU * k, o)
	Marks.draw(_glass, "slip", orders_at(), 3.6 * k, Color(CHALK, maxf(o, 0.6)))
	if can_show():
		var q := 0.95 if _show_t > 0.0 else 0.45
		_ring(show_at(), MENU * k, q)
		Marks.draw(_glass, "eye", show_at(), 3.6 * k, Color(CHALK, maxf(q, 0.6)))
	_ring(m, MENU * k, 0.45 if _menu_t <= 0.0 else 0.95)
	for i in 3:
		_glass.draw_rect(Rect2((m + Vector2(-12, -10.5 + i * 9) * k).round(), (Vector2(24, 3) * k).round()), Color(CHALK, 0.6 if _menu_t <= 0.0 else 1.0))


func _ring(c: Vector2, r: float, a: float) -> void:
	_glass.draw_circle(c, r, Color(INK, a * 0.35))
	_glass.draw_arc(c, r, 0, TAU, 40, Color(INK, a), 6.0)
	_glass.draw_arc(c, r, 0, TAU, 40, Color(CHALK, a), 2.5)


# ------------------------------------------------------------ the point you aim with, and the movement a job wants

## `way`: how the player should move, see HandJob.motion()
func aim(what: String, fresh: bool, busy := false, way := "") -> void:
	_way = way
	fresh = fresh and way != "" and _hinted.get(what, 0.0) < 14.0
	if what != _aim_what or fresh != _aim_new or busy != _aim_busy or fresh:
		_aim_what = what
		_aim_new = fresh
		_aim_busy = busy
		_aim.queue_redraw()
		if touch:
			_glass.queue_redraw()


## what you look at has a name. It comes when the eye rests there for a moment. `at`: under a finger, which hides it: then over that
## `more`: a smaller line under that
func named(t: String, at := Vector2.INF, more := "", tint := CHALK) -> void:
	if more != _more or tint != _tint:
		_more = more
		_tint = tint
		_aim.queue_redraw()
	if t != _word or (at == Vector2.INF) != (_word_at == Vector2.INF):
		_word = t
		_word_t = 0.0
		_aim.queue_redraw()
	elif at != _word_at and _word:
		_aim.queue_redraw()
	_word_at = at


var _word_at := Vector2.INF
var _more := ""
var _tint := CHALK


## is the word under the dot there by now? A sign on a missing tool comes with it
func word_shown() -> bool:
	return _word != "" and _word_t > RESTS * 0.6 and not _aim_busy


func _draw_word() -> void:
	var a := smoothstep(RESTS, RESTS + 0.15, _word_t) if _word_at == Vector2.INF else smoothstep(0.03, 0.12, _word_t)
	if _word == "" or a <= 0.0 or _aim_busy:
		return
	var big := 36 if touch else WORD
	var p := Vector2(0, roundf(size.y * 0.5) + 44.0)
	if _word_at != Vector2.INF:
		var w := FONT.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		p = Vector2(clampf(_word_at.x, w * 0.5 + 24.0, size.x - w * 0.5 - 24.0) - size.x * 0.5, maxf(_word_at.y - 92.0 * _by_screen, 60.0)).round()
	_aim.draw_string_outline(FONT, p, _word, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, EDGE, Color(INK, a))
	_aim.draw_string(FONT, p, _word, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, Color(CHALK, a))
	if _more:
		var under := p + Vector2(0, big)
		_aim.draw_string_outline(FONT, under, _more, HORIZONTAL_ALIGNMENT_CENTER, size.x, big - 6, EDGE, Color(INK, a))
		_aim.draw_string(FONT, under, _more, HORIZONTAL_ALIGNMENT_CENTER, size.x, big - 6, Color(_tint, a * 0.85))


# ------------------------------------------------------------ where the finger is

var _rest_at := Vector2.INF
var _rest := 0.0
var _taps := []                  # [place, seconds]


## a finger rests here: a thin ring round it, and it fills up (`part`) before something as big as a station comes up. INF: none does
func filling(at: Vector2, part: float) -> void:
	if at != _rest_at or part != _rest:
		_rest_at = at
		_rest = part
		_aim.queue_redraw()


## a tap was understood. INF: the big button
func tapped(at: Vector2) -> void:
	if at != Vector2.INF:
		_taps.append([at, 0.0])
		_aim.queue_redraw()


func _draw_finger() -> void:
	for t: Array in _taps:
		var u: float = t[1] / 0.28
		_aim.draw_arc(t[0], lerpf(20.0, 54.0, sqrt(u)), 0, TAU, 40, Color(INK, 0.5 * (1.0 - u)), 7.0)
		_aim.draw_arc(t[0], lerpf(20.0, 54.0, sqrt(u)), 0, TAU, 40, Color(CHALK, 0.9 * (1.0 - u)), 3.0)
	if _rest_at == Vector2.INF or _aim_what in ["", "throw"]:
		return
	var wide := 62.0 * _by_screen
	_aim.draw_arc(_rest_at, wide, 0, TAU, 48, Color(INK, 0.45), 8.0)
	_aim.draw_arc(_rest_at, wide, 0, TAU, 48, Color(CHALK, 0.70), 3.0)
	if _rest > 0.0:
		_aim.draw_arc(_rest_at, wide, -PI * 0.5, -PI * 0.5 + TAU * _rest, 48, CARROT, 8.0)


# ------------------------------------------------------------ the first time on glass: a finger shows what fingers do. See input/lessons.gd

var _lesson := ""
var _lesson_at := Vector2.INF
var _lesson_t := 0.0


## "look", "tap" or "walk", or "": none. `at`: what it taps on
func lesson(what: String, at := Vector2.INF) -> void:
	if what != _lesson:
		_lesson = what
		_lesson_t = 0.0
		_aim.queue_redraw()
	_lesson_at = at


func _draw_lesson() -> void:
	if _lesson == "":
		return
	var t := fmod(_lesson_t, 2.2) / 2.2
	var a := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.86, 0.98, t))
	var k := 7.0 * _by_screen
	var tip := Vector2(-0.5, -3.6) * k                       # of the finger in the picture
	match _lesson:
		"look":                                              # it wipes to the side and back
			var mid := size * Vector2(0.56, 0.40)
			var u := smoothstep(0.16, 0.46, t) - smoothstep(0.50, 0.80, t)
			var far := 150.0 * _by_screen
			for i in 9:
				var x := lerpf(-far, far, i / 8.0)
				if x <= lerpf(-far, far, u) + 4.0:
					_dot(mid + Vector2(x, 0), a * 0.85)
			_lesson_finger(mid + Vector2(lerpf(-far, far, u), 0) - tip, k, a)
		"tap":                                               # down, a ring, up
			var down := smoothstep(0.24, 0.34, t) * (1.0 - smoothstep(0.50, 0.62, t))
			var u := clampf((t - 0.34) / 0.36, 0.0, 1.0)
			if t > 0.34 and u < 1.0:
				_aim.draw_arc(_lesson_at, lerpf(14.0, 62.0, sqrt(u)) * _by_screen, 0, TAU, 40, Color(INK, 0.5 * (1.0 - u)), 8.0)
				_aim.draw_arc(_lesson_at, lerpf(14.0, 62.0, sqrt(u)) * _by_screen, 0, TAU, 40, Color(CARROT, 1.0 - u), 4.0)
			_lesson_finger(_lesson_at + Vector2(14, 34) * _by_screen * (1.0 - down) - tip, k, a)
		"walk":                                              # the thumb pushes the stick forwards
			var u := smoothstep(0.20, 0.42, t) * (1.0 - smoothstep(0.74, 0.86, t))
			var c := stick_at()
			for i in 4:
				if u * 4.0 > i:
					_dot(c + Vector2(0, -stick_wide() * (0.25 + 0.27 * i)), a * 0.85)
			_lesson_finger(c + Vector2(0, -stick_wide() * 0.85 * u) - tip, k, a)


func _dot(at: Vector2, a: float) -> void:
	var q := at.round()
	_aim.draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), Color(INK, 0.8 * a))
	_aim.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(CARROT, a))


func _lesson_finger(at: Vector2, k: float, a: float) -> void:
	for o: Vector2 in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4), Vector2(0, 4)]:
		Marks.draw(_aim, "finger", at + o, k, Color(INK, a))
	Marks.draw(_aim, "finger", at, k, Color(CHALK, a))


const RESTS := 0.35              # seconds


# ------------------------------------------------------------ something burns where you don't look

## where signs at the edge of the picture stand
func free_room() -> Rect2:
	return _safe.grow_individual(-70, -130, -70, -size.y * 0.42) if touch else _safe.grow_individual(-70, -120, -70, -110)      # on glass the lower corners belong to the thumbs


func _draw_burns() -> void:
	var c := kitchen.my_cook() if kitchen else null
	if smell == null or c == null or c.camera == null:
		return
	var room := free_room()
	for f: Array in smell.found:
		var at := Smell.edge(c.camera, f[0], room)
		if at == Vector2.INF:
			continue
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * lerpf(4.0, 11.0, f[1]))
		var way := (at - room.get_center()).normalized()
		var color := Color(0.93, 0.72, 0.34).lerp(Color(0.96, 0.36, 0.14), f[1])
		var dot: float = 4.5 + 1.0 * f[1] + 0.5 * beat
		for i in 3:                                          # smoke over it
			var u := fposmod(Time.get_ticks_msec() / 1400.0 + i / 3.0, 1.0)
			_burns.draw_circle(at + Vector2(sin(u * 5.0 + i * 2.0) * 7.0, -24.0 - u * 34.0), 5.0 + u * 7.0, Color(0.42, 0.38, 0.35, 0.55 * (1.0 - u)))
		for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
			Marks.draw(_burns, "flame", at + o, dot, INK)
		Marks.draw(_burns, "flame", at, dot, color.lightened(0.10 * beat))
		var tip := at + way * (42.0 + 4.0 * beat)            # a solid head, no line behind it
		var side := way.orthogonal()
		_burns.draw_colored_polygon(PackedVector2Array([tip + way * 16.0, tip - way * 5.0 + side * 17.0, tip - way * 5.0 - side * 17.0]), INK)
		_burns.draw_colored_polygon(PackedVector2Array([tip + way * 10.0, tip - way * 2.0 + side * 11.0, tip - way * 2.0 - side * 11.0]), color)


func _draw_aim() -> void:
	_draw_tell()
	_draw_word()
	_draw_backs()
	_draw_ring()
	_draw_finger()
	_draw_lesson()
	if (not touch or _word_at == Vector2.INF and _rest_at == Vector2.INF) and (not _aim_busy or _ring_now and not _ring_now.busy):
		var c := (size * 0.5).round()
		var r := 4.0 if _aim_what in ["", "offer", "put", "throw"] else 6.0
		_aim.draw_rect(Rect2(c - Vector2(r + 2, r + 2), Vector2(r + 2, r + 2) * 2.0), Color(INK, 0.85))
		_aim.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), CHALK)
	if not _aim_new or _lesson != "":                          # one thing after the other
		return
	# a mouse with its left button down, or a finger, that moves the way you should
	var t := fmod(Time.get_ticks_msec() / 1000.0, 1.6) / 1.6
	var at := Vector2(size.x * 0.5, size.y - 104.0).round()
	if _way.begins_with("drive"):
		_draw_drive(at, t, "S" if _way == "drive_back" else "W")
		return
	var way := Vector2.ZERO
	var dots := []
	var pressed := true
	var tips := []               # broad arrow heads, in steps. Never dots to the left and right of a line: that would be a cross
	match _way:
		"down":
			way = Vector2(0, lerpf(-34, 34, smoothstep(0.1, 0.8, t)))
			for i in 4:
				dots.append(Vector2(52, -42 + i * 13))
			tips.append([Vector2(52, 38), Vector2.DOWN])
		"up":
			way = Vector2(0, lerpf(34, -34, smoothstep(0.1, 0.8, t)))
			for i in 4:
				dots.append(Vector2(52, 42 - i * 13))
			tips.append([Vector2(52, -38), Vector2.UP])
		"fro":
			way = Vector2(0, sin(t * TAU) * -34.0)
			for i in 3:
				dots.append(Vector2(52, -13 + i * 13))
			for s: float in [-1.0, 1.0]:
				tips.append([Vector2(52, s * 48), Vector2(0, s)])
		"round":
			way = Vector2.from_angle(t * TAU) * 34.0
			for i in 14:
				dots.append(Vector2.from_angle(TAU * i / 14.0) * 62.0)
		"out":
			way = Vector2(sin(t * TAU) * 38.0, 0)
			for s: float in [-1.0, 1.0]:
				for i in 2:
					dots.append(Vector2(s * (74 + i * 13), 0))
				tips.append([Vector2(s * 124, 0), Vector2(s, 0)])
		"click":                                            # down and up again, and it was heard
			pressed = t > 0.30 and t < 0.48
			way = Vector2(0, 6.0 if pressed else 0.0)
			var open := smoothstep(0.30, 0.55, t)
			if open > 0.0 and t < 0.75:
				for i in 7:
					dots.append(Vector2.from_angle(PI + PI * (i + 0.5) / 7.0) * lerpf(44.0, 66.0, open))
		"hold":                                             # stay on it: dots go round until it comes up
			for i in 14:
				if t * 1.35 > i / 14.0:
					dots.append(Vector2.from_angle(TAU * i / 14.0 - PI / 2) * 62.0)
		"wheel" when not PadInput.on:
			tips.append([Vector2(0, -78), Vector2.UP])
			tips.append([Vector2(0, 78), Vector2.DOWN])
			dots.append(Vector2(0, -20.0 + 14.0 * sin(t * TAU)))
		"side", "left":
			var m := -1.0 if _way == "left" else 1.0
			way = Vector2(m * lerpf(-46, 46, smoothstep(0.1, 0.8, t)), 0)
			for i in 7:
				dots.append(Vector2(m * (-58 + i * 13), 44))
			tips.append([Vector2(m * 64, 44), Vector2(m, 0)])
	for d: Vector2 in dots:
		var q := (at + d).round()
		_aim.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(INK, 0.8))
		_aim.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), CARROT)
	for n: Array in tips:
		var along: Vector2 = n[1]
		for ink: float in [3.0, 0.0]:
			for i in 4:
				var q: Vector2 = at + n[0] - along * (4.0 + i * 6.0)
				var half := along.abs() * 3.0 + along.orthogonal().abs() * (3.0 + i * 5.0) + Vector2(ink, ink)
				_aim.draw_rect(Rect2((q - half).round(), half * 2.0), INK if ink else CARROT)
	if PadInput.on:
		_draw_thumb(at, way, t)
		return
	_inked_on(_aim, "finger" if touch else "mouse" if pressed else "bare", at + way, 4.0)
	if _way == "wheel" and not touch:
		_aim.draw_rect(Rect2((at + dots[0]).round() - Vector2(4, 7), Vector2(8, 14)), CARROT)


## The right trigger held, and the stick beside it that moves the way you should
func _draw_thumb(at: Vector2, way: Vector2, t: float) -> void:
	if _way == "wheel":                                      # the left and the right arrow
		PadMarks.arrows(_aim, at, Vector2.LEFT if t < 0.5 else Vector2.RIGHT)
	elif _way in ["hold", "click"]:
		PadMarks.draw(_aim, "right", at + (Vector2.ZERO if _way == "hold" else way), _way == "hold" or t > 0.30 and t < 0.48)
		return
	else:
		PadMarks.stick(_aim, at, 0, way / 38.0, true)
	PadMarks.draw(_aim, "right", at + Vector2(-150.0, 0.0), true)


## The keys that drive the horses: W goes down again and again, and Shift beside them for a gallop. On glass the stick, pushed forwards
func _draw_drive(at: Vector2, t: float, key: String) -> void:
	var down := smoothstep(0.12, 0.22, t) * (1.0 - smoothstep(0.70, 0.82, t))
	if PadInput.on:
		PadMarks.stick(_aim, at, 1, Vector2(0, (-1.0 if key == "W" else 1.0) * down), true)
		if key == "W":
			PadMarks.draw(_aim, "run", at + Vector2(-236, 0))
			_say_at("Gallop", at + Vector2(-192, 9))
			PadMarks.draw(_aim, "jump", at + Vector2(116, 0))
			_say_at("Get off", at + Vector2(146, 9))
		return
	if touch:
		_ring(at, 44.0, 0.9)
		var k := at + Vector2(0, (-26.0 if key == "W" else 26.0) * down)
		_aim.draw_circle(k, 19.0, INK)
		_aim.draw_circle(k, 16.0, CHALK.lerp(CARROT, down))
		return
	for k: Array in [["W", Vector2(0, -22), 38.0], ["A", Vector2(-44, 22), 38.0], ["S", Vector2(0, 22), 38.0], ["D", Vector2(44, 22), 38.0], ["Shift", Vector2(-126, 22), 92.0]]:
		var on := down if k[0] == key else 0.0
		var r := Rect2((at + k[1] - Vector2(k[2] * 0.5, 19.0 - 3.0 * on)).round(), Vector2(k[2], 38.0))
		_aim.draw_rect(r.grow(3.0), INK)
		_aim.draw_rect(r, CHALK.lerp(CARROT, on))
		_aim.draw_rect(r.grow(-3.0), Color(INK, 1.0).lerp(CARROT, on * 0.55))
		_aim.draw_string(FONT, r.position + Vector2(0, 28), k[0], HORIZONTAL_ALIGNMENT_CENTER, k[2], 26, CHALK)


func _say_at(word: String, at: Vector2) -> void:
	_aim.draw_string_outline(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
	_aim.draw_string(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK)


## a chalk picture with a dark line round it, to stand on anything
func _inked_on(on: Control, what: String, at: Vector2, dot: float) -> void:
	for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
		Marks.draw(on, what, at + o, dot, INK)
	Marks.draw(on, what, at, dot, CHALK)


# ------------------------------------------------------------ all that isn't cooking: hold, and a ring fills up. See input/easy_job.gd

## {what, word, part 0..1, knocks, grey, busy, beat}, or {}: nothing. `at`: where the finger is
func ring(r: Dictionary, at := Vector2.INF) -> void:
	if r.is_empty() and _ring_now.is_empty():
		return
	if r and _ring_now.get("what", "") == r.what:
		var n: int = r.knocks
		for i in range(floori(_ring_was * n + 0.001), floori(r.part * n + 0.001)):
			_ring_pops[i] = 1.0
			_ring_hop = 1.0
			if r.busy:
				Sfx.buzz(12)
		if r.part >= 1.0 and _ring_was < 1.0:
			_ring_end = {at = _ring_middle(), t = 0.0}
			_ring_done += 1
	else:
		if _ring_was > 0.8 and _ring_was < 1.0 and _ring_now.get("busy", false) and _ring_end.is_empty():      # the last knock, and the thing that had the ring is gone with it
			_ring_end = {at = _ring_middle(), t = 0.0}
			_ring_done += 1
		_ring_pops.clear()
		_ring_hop = 0.0
	_ring_was = r.get("part", 0.0)
	_ring_now = r
	_ring_at = at
	_aim.queue_redraw()


func _ring_middle() -> Vector2:
	return _ring_at if touch and _ring_at != Vector2.INF else (size * 0.5).round()


func _draw_ring() -> void:
	var wide := 84.0 if touch else lerpf(40.0, 26.0, _ring_small)      # while the hands work one looks at them, not at it
	if _ring_end:
		var u: float = _ring_end.t / 0.45
		var a := 1.0 - u
		_aim.draw_arc(_ring_end.at, wide + 34.0 * sqrt(u), 0, TAU, 48, Color(CARROT, a), 7.0 * a + 1.0)
		for i in 11:                                         # an odd number: no two of them lie on one line through the middle
			var way := Vector2.from_angle(TAU * i / 11.0 + 0.3)
			var q: Vector2 = _ring_end.at + way * (wide + 14.0 + 52.0 * sqrt(u))
			_aim.draw_rect(Rect2((q - Vector2(4, 4) * a).round(), Vector2(8, 8) * a), Color(CHALK, a))
	if _ring_now.is_empty():
		return
	var r := _ring_now
	var c := _ring_middle()
	var n: int = r.knocks
	var busy: bool = r.busy
	var full := Color(0.56, 0.54, 0.50) if r.grey else CARROT
	var line := 0.5 if busy and not touch else 1.0
	wide += 5.0 * _ring_hop
	var gap := 5.0 / wide if n > 1 else 0.0
	_aim.draw_arc(c, wide, 0, TAU, 64, Color(INK, 0.40), 14.0 * lerpf(1.0, line, 0.8))
	for i in n:
		var from := TAU * i / n - PI * 0.5 + gap * 0.5
		var long := TAU / n - gap
		var part := clampf(r.part * n - i, 0.0, 1.0)
		if n > 1 and n * r.part - i < 0.999:                   # a piece comes as a whole. How far the next one is one sees faintly
			_aim.draw_arc(c, wide, from, from + long, 24, Color(CHALK, 0.30), 4.0)
			if part > 0.0 and busy:
				_aim.draw_arc(c, wide, from, from + long * part, 24, Color(CHALK, 0.75), 4.0)
			continue
		if n == 1:
			_aim.draw_arc(c, wide, 0, TAU, 64, Color(CHALK, 0.30), 4.0)
		if part > 0.0:
			var pop: float = _ring_pops.get(i, 0.0)
			_aim.draw_arc(c, wide + 6.0 * pop, from, from + long * part, 64 if n == 1 else 24, Color(full.lerp(Color.WHITE, pop), lerpf(0.8, 1.0, line)), 8.0 * lerpf(1.0, line, 0.7) + 8.0 * pop * line)
	if r.has("beat"):                                        # a second one closes round it: press when they meet
		var far: float = r.beat
		var hot := smoothstep(0.26, 0.0, absf(far))
		_aim.draw_arc(c, wide * (1.0 + 1.5 * far), 0, TAU, 64, INK, 8.0)
		_aim.draw_arc(c, wide * (1.0 + 1.5 * far), 0, TAU, 64, Color(CHALK, 0.9).lerp(CARROT, hot), 4.0 + 3.0 * hot)
	if busy and not r.grey or r.word == "":
		return
	var w := FONT.get_string_size(r.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
	var y := c.y + wide + 46.0 if not touch else c.y - wide - 40.0
	var x := c.x - w * 0.5
	if _ring_done < TAUGHT and not r.grey and not touch:
		if PadInput.on:
			PadMarks.draw(_aim, "right", Vector2(x - 16.0, y - 9.0))
		else:
			_inked_on(_aim, "mouse", Vector2(x - 6.0, y - 9.0), 3.0)
		x += 20.0
	_aim.draw_string_outline(FONT, Vector2(x, y), r.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, EDGE, INK)
	_aim.draw_string(FONT, Vector2(x, y), r.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, CHALK if not r.grey else Color(0.72, 0.69, 0.63))


## the steps until the camp stands, see ui/steps.gd: {of, stamp, steps}, or {}
func row(r: Dictionary) -> void:
	var before: Dictionary = _row_was.get(r.get("of", ""), {})
	var open := false
	for s: Dictionary in r.get("steps", []):
		open = open or s.part < 1.0
		if s.part >= 1.0 and before.get(s.mark, 1.0) < 1.0:
			_row_pops[s.mark] = 1.0
	if r and not open and before.values().any(func(p: float) -> bool: return p < 1.0):
		_stamp = r.stamp
		_stamp_t = 0.0
		Sfx.buzz(60)
	for of: String in _row_was.keys():                       # what is no longer there begins anew the next time
		if of != r.get("of", ""):
			_row_was.erase(of)
	if r:
		var is_ := {}
		for s: Dictionary in r.steps:
			is_[s.mark] = float(s.part)
		_row_was[r.of] = is_
	var told := str(r.steps.map(func(s: Dictionary) -> bool: return s.part >= 1.0)) if open else ""
	if told != _row_told:
		_row_told = told
		_row_t = ROW
	_row_now = r if open else {}
	_toast.offset_top = 92.0 if _row_now and _row_a > 0.0 else 26.0
	_row.queue_redraw()


const CHIP := 24.0
const ROW := 3.5                 # seconds it stays after each step: then one is alone with the camp again
var _row_told := ""
const STAMPED := 2.6             # seconds

func _draw_row() -> void:
	var y := _safe.position.y + 48.0
	if _row_now and _row_a > 0.0:
		var f := _row_a
		var all: Array = _row_now.steps
		var step := CHIP * 2.0 + 22.0
		var x := size.x * 0.5 - step * (all.size() - 1) * 0.5
		var next := true
		for i in all.size():
			var s: Dictionary = all[i]
			var c := Vector2(x + i * step, y).round()
			var done: bool = s.part >= 1.0
			var pop: float = _row_pops.get(s.mark, 0.0)
			var big := CHIP * (1.0 + 0.35 * sin(PI * pop))
			if i:                                            # two dots lead on to it
				for k in 2:
					_row.draw_rect(Rect2((c + Vector2(-step * 0.5 - 6.0 + 9.0 * k, -2.0)).round(), Vector2(4, 4)), Color(CHALK, 0.6 * f))
			_row.draw_circle(c, big + 3.0, Color(INK, 0.80 * f))
			_row.draw_circle(c, big, Color(CARROT, f) if done else Color(0.16, 0.13, 0.11, 0.85 * f))
			if not done:
				var here := next
				next = false
				_row.draw_arc(c, big - 2.0, 0, TAU, 40, Color(CHALK, (0.75 if here else 0.28) * f), 2.5)
				if s.part > 0.0:
					_row.draw_arc(c, big - 2.0, -PI * 0.5, -PI * 0.5 + TAU * s.part, 40, Color(CARROT, f), 5.0)
				Marks.draw(_row, s.mark, c, 3.0, Color(CHALK, (1.0 if here or s.part > 0.0 else 0.45) * f))
			else:
				Marks.draw(_row, s.mark, c, 3.0, Color(INK, f))
	if _stamp:
		var u := clampf(_stamp_t / 0.14, 0.0, 1.0)
		var a := minf(u, 1.0) * clampf((STAMPED - _stamp_t) / 0.35, 0.0, 1.0)
		var k := lerpf(2.1, 1.0, u * u) + 0.05 * sin(clampf((_stamp_t - 0.14) / 0.2, 0.0, 1.0) * PI)
		_row.draw_set_transform(Vector2(size.x * 0.5, y + 84.0), -0.07, Vector2(k, k))
		var w := NAME.get_string_size(_stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		var r := Rect2(-w * 0.5 - 26.0, -42.0, w + 52.0, 84.0)
		_row.draw_rect(r.grow(5.0), Color(INK, a))
		_row.draw_rect(r, Color(CARROT, a))
		_row.draw_rect(r.grow(-7.0), Color(INK, a), false, 3.0)
		_row.draw_string(NAME, Vector2(-w * 0.5, 21.0), _stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(INK, a))
		_row.draw_set_transform(Vector2.ZERO)


func _ring_time(dt: float) -> void:
	for of: Dictionary in [_ring_pops, _row_pops]:
		for i: Variant in of.keys():
			of[i] -= dt / 0.22
			if of[i] <= 0.0:
				of.erase(i)
	_ring_hop = maxf(0.0, _ring_hop - dt / 0.16)
	_ring_small = move_toward(_ring_small, float(_ring_now.get("busy", false)), dt / 0.18)
	if _ring_end:
		_ring_end.t += dt
		if _ring_end.t > 0.45:
			_ring_end = {}
		_aim.queue_redraw()
	_row_t -= dt
	_row_a = move_toward(_row_a, float(_row_t > 0.0), dt / 0.35)
	if _stamp:
		_stamp_t += dt
		if _stamp_t > STAMPED:
			_stamp = ""
		_row.queue_redraw()


## in the corner at the top; with all the slips before one's eyes under those
func _place_fame() -> void:
	fame.held = orders.on
	fame.away = not _aim.visible
	fame.position = (Vector2(_safe.position.x + 18.0, _safe.position.y + 14.0) if not orders.visible else Vector2((size.x - FameBar.SIZE.x) * 0.5, orders.bottom() + 10.0)).round()


# ------------------------------------------------------------ messages

## `light`: the slate tells it better, so it isn't written across it
func toast(t: String, seconds := 3.5, light := false) -> void:
	_toast.text = t
	_toast_light = light
	_toast_t = seconds


## In the corner hangs the guide's paper: a line too long to stand beside it in the middle makes room, and is broken before the buttons on the other side
func _toast_aside(dt: float) -> void:
	var paper := guide.ends()
	var wide := _toast.get_theme_font("font").get_string_size(_toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _toast.get_theme_font_size("font_size")).x
	var to := Vector2.ZERO
	if paper > 0.0 and (size.x - wide) * 0.5 < paper + 24.0:
		to = Vector2(paper + 24.0, -(size.x - (show_at() if can_show() else orders_at()).x + MENU * _size() + 24.0) if touch else -24.0)
	_toast_off = _toast_off.lerp(to, 1.0 - exp(-dt * 12.0)) if _toast_off.distance_to(to) > 0.5 else to
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _toast_off != Vector2.ZERO or wide > size.x - 48.0 else TextServer.AUTOWRAP_OFF
	_toast.offset_left = _toast_off.x
	_toast.offset_right = _toast_off.y


var _burnt := false              # a sign was there in the last frame


func speed(t: String) -> void:
	_speed.visible = t != ""
	_speed.text = t


func _process(dt: float) -> void:
	if _throw_t > 0.0 or _away_t > 0.0 or _order_t > 0.0 or _show_t > 0.0:
		_show_t -= dt
		_throw_t -= dt
		_away_t -= dt
		_order_t -= dt
		_glass.queue_redraw()
	_ring_time(dt)
	_place_fame()
	if _taps:
		for t: Array in _taps:
			t[1] += dt
		_taps = _taps.filter(func(t: Array) -> bool: return t[1] < 0.28)
		_aim.queue_redraw()
	if _lesson:
		_lesson_t += dt
		_aim.queue_redraw()
	if _word and _word_t < RESTS + 0.2:
		_word_t += dt
		_aim.queue_redraw()
	if _burns.visible and smell and (smell.found or _burnt):
		_burnt = not smell.found.is_empty()
		_burns.queue_redraw()
	if _aim.visible:
		for w: Array in _tell if not touch else [_thumb_word()] if _thumb_word() else []:
			_told[w[0]] = float(_told.get(w[0], 0.0)) + dt
			if touch:
				_glass.queue_redraw()                        # it glows
				if not _thumb_word().has(w[0]):              # and now the next one
					_aim.queue_redraw()
	if _jump_t > 0.0 or _menu_t > 0.0 or (_stick_t > 0.0 and _stick_to == Vector2.ZERO):
		_jump_t -= dt
		_menu_t -= dt
		if _stick_to == Vector2.ZERO:
			_stick_t = maxf(_stick_t - dt * 2.0, 0.0)
		_glass.queue_redraw()
	_calling(dt)
	if _toast_t > 0.0:
		if not orders.on:                                                # all orders hang where it is written: it waits
			_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t * 2.0, 0, 1) if not (_toast_light and board.open() or orders.on) else 0.0
		_toast_aside(dt)
	if _note_t > 0.0:
		_note_t -= dt
		_note.modulate.a = clampf(_note_t, 0, 1)
	if _aim.visible and _aim_new:
		_hinted[_aim_what] = _hinted.get(_aim_what, 0.0) + dt
	if not _met.is_empty() and _on:
		for who: int in _met:
			_met[who] += dt
		_names.queue_redraw()
