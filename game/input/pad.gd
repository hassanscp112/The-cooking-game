class_name PadInput
extends Node
## A controller, whichever. The left stick walks, pressed in it runs. The right one looks, and while the hands work it is the hand.
## Each trigger is a hand. The right one does all that the left button of a mouse does, so nobody needs more than that one; the left one is for the left
## hand alone, see FlatHands.side. The button over the right trigger throws, the one over the left one turns what you hold, and so do the left and the
## right arrow. On the right: below jumps, to the right puts it back to its place, to the left does what the right trigger does, above lets the things in
## your hands change places. The small ones: all orders, and the slate.
##
## In the menus it only says "up", "down", "yes" and "back", in the words everything there understands already (ui_up, ui_accept ...).
## Like the mouse and the fingers it knows nothing of the game: FlatHands hears where the hands are to go.
## Mouse, fingers and a controller may take turns at any moment; `on` says whether this one was the last. All pictures go by that, see ui/pad_marks.gd.

signal turned                    # on, or off, or another kind

const REST := 0.17               # no stick is exactly in its middle when nobody touches it
const FULL := 0.95
const DOWN := 0.35               # a trigger counts as pressed from here
const UP := 0.20                 # and as let go from there
const TURN := Vector2(2.7, 1.8)  # radians a second with the stick all the way out
const RUSH := 0.8                # and so much more when it stays out there: to what is behind you
const HAND := 0.92               # the working hand, heights of the picture a second
const JERK := 0.12               # and with the stick itself: a jerk of the thumb is a jerk of the hand
const SPIN := 1.3                # radians a second, in the measure of FlatHands.turn
const AWAY := 0.75               # so far out the left stick has to be to walk away from some work: a thumb rests on it
const QUICK := 0.6               # seconds: shorter than this and a press only took the thing. A trigger comes up later than a finger from a mouse
const WAITS := 0.6               # so long a press waits for a hand that is still on its way

static var on := false
static var kind := "box"         # which letters stand on it: box, play, nin
static var _dev := -1            # the one that was used last

var mouse: MouseInput            # it knows what a button pressed and let go means
var hud: Hud
var menu: Menu
var keys := PadKeys.new()        # writing without a keyboard
var flat: FlatHands:
	get: return mouse.flat if mouse else null
var _here := true                # our window is in front
var _was_touch := false          # there were buttons on the glass before
var _pulled := [false, false]    # the triggers, as in FlatHands: 0 is the right one
var _holds := -1                 # whose press this is
var _next := -1                  # the other trigger went down meanwhile: its turn comes
var _next_t := 0.0
var _since := 0.0                # seconds since the press
var _run := false
var _walked := false
var _hand := Vector2.ZERO        # where the working stick was
var _rush := 0.0
var _soft := SoftAim.new()       # help for a thumb, on glass as on a stick
var _way := Vector2i.ZERO        # in a menu
var _way_t := 0.0
var _place := ""                 # where() a moment ago
var _pushed := false             # the stick is still out from before, for walking: that is no step in a menu
var _arrow := Vector2i.ZERO      # the arrow that is held
var _arrow_t := 0.0
var _shoved := 0.0               # how far the mouse has moved lately, dots
var _quiet := 0.0                # seconds in which that is only the pointer being put somewhere


func _ready() -> void:
	process_priority = -10                                   # before the hands move
	Input.joy_connection_changed.connect(_plugged)
	add_child(keys)


func _exit_tree() -> void:
	on = false
	_dev = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_here = false
		forget()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_here = true


## The batteries are empty, or somebody fell over the cable: the cook stands still, and the slate comes up
func _plugged(dev: int, there: bool) -> void:
	if there or dev != _dev:
		return
	var was := on
	_dev = -1
	forget()
	_put_on(false)
	if was and where() == "cook":
		hud.pressed_button.emit("menu")


func where() -> String:
	if keys.open():
		return "keys"
	if hud.board.open() or menu.title.on:
		return "menu"
	return "cook" if flat and hud.is_cooking() else ""


# ------------------------------------------------------------ whose turn it is

func _put_on(to: bool, dev := _dev) -> void:
	var same := on == to and dev == _dev
	on = to
	_dev = dev
	if flat:
		flat.sides = on
	if same:
		return
	if on:
		kind = _kind(dev)
		_was_touch = _was_touch or hud.touch
		hud.touch = false
	elif keys.open():
		keys.shut()
	turned.emit()


static func _kind(dev: int) -> String:
	var n := Input.get_joy_name(dev).to_lower()
	var of := int(Input.get_joy_info(dev).get("vendor_id", 0))
	if of == 0x054c or ["ps3", "ps4", "ps5", "playstation", "dualsense", "dualshock", "sony"].any(func(w: String) -> bool: return w in n):
		return "play"
	if of == 0x057e or ["nintendo", "switch", "joy-con", "joycon"].any(func(w: String) -> bool: return w in n):
		return "nin"
	return "box"


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()                # from here on it is in the words of the game
		if not _here:
			return
		if e is InputEventJoypadButton and e.pressed or e is InputEventJoypadMotion and absf(e.axis_value) > DOWN:
			_put_on(true, e.device)
		if e.device != _dev:
			return
		if e is InputEventJoypadButton:
			_button(e.button_index, e.pressed)
		elif e.axis == JOY_AXIS_TRIGGER_RIGHT or e.axis == JOY_AXIS_TRIGGER_LEFT:
			var n := 0 if e.axis == JOY_AXIS_TRIGGER_RIGHT else 1
			var down: bool = e.axis_value > (UP if _pulled[n] else DOWN)
			if down != _pulled[n]:
				_pulled[n] = down
				if where() == "cook":
					_trigger(n, down)
	elif not on:
		return
	elif e is InputEventMouseMotion:                         # a knock against the desk is no hand on the mouse
		_shoved += e.screen_relative.length() if _quiet <= 0.0 else 0.0
		if _shoved > 24.0:
			_put_on(false)
	elif e is InputEventScreenTouch and e.pressed:
		_put_on(false)
		if _was_touch:                                       # a phone: its buttons are there again
			_was_touch = false
			hud.touch = true
			if hud.is_cooking():
				hud.cooking(true)
	elif (e is InputEventMouseButton or e is InputEventKey) and e.pressed:
		_put_on(false)


# ------------------------------------------------------------ the buttons

func _button(b: JoyButton, down: bool) -> void:
	for a: Array in [[JOY_BUTTON_DPAD_UP, Vector2i.UP], [JOY_BUTTON_DPAD_DOWN, Vector2i.DOWN], [JOY_BUTTON_DPAD_LEFT, Vector2i.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2i.RIGHT]]:
		if b == a[0]:
			_arrow = a[1] if down else Vector2i.ZERO if _arrow == a[1] else _arrow
			_arrow_t = 0.0
	match where():
		"cook":
			_cook(b, down)
		"menu" when down:
			_menu(b)
		"keys" when down:
			if b in [_yes(), _no(), JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
				keys.press("yes" if b == _yes() else "no" if b == _no() else {JOY_BUTTON_X: "rub", JOY_BUTTON_Y: "gap", JOY_BUTTON_START: "done"}.get(b, "shift"))
			elif _arrow != Vector2i.ZERO:
				_way = _arrow
				_way_t = 0.0
				keys.step(_way)


## the button that says yes lies below, only on Nintendo's it is the one to the right
static func _yes() -> JoyButton:
	return JOY_BUTTON_B if kind == "nin" else JOY_BUTTON_A


static func _no() -> JoyButton:
	return JOY_BUTTON_A if kind == "nin" else JOY_BUTTON_B


func _cook(b: JoyButton, down: bool) -> void:
	var f := flat
	match b:
		JOY_BUTTON_A when down:
			f.hop = true
		JOY_BUTTON_B when down:
			f.back = true
		JOY_BUTTON_X:
			_trigger(0, down)
		JOY_BUTTON_Y when down:
			f.swap = true
		JOY_BUTTON_RIGHT_SHOULDER:
			f.hurl = down
		JOY_BUTTON_LEFT_SHOULDER when not down:
			f.turning = false
		JOY_BUTTON_LEFT_STICK when down:
			_run = not _run
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_RIGHT_STICK when down:
			f.shows = true
		JOY_BUTTON_START when down:
			hud.pressed_button.emit("menu")
		JOY_BUTTON_BACK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_TOUCHPAD:
			hud.orders.key(down)


func _menu(b: JoyButton) -> void:
	if b == _yes():
		if not _writes():
			_say("ui_accept")
	elif b == _no():
		_say("ui_cancel")
	elif b == JOY_BUTTON_START:
		if hud.paused():                                     # the same button puts the slate away again
			hud.board.put_away()
		elif not hud.board.open():                           # at the pot with the words
			_say("ui_accept")
	elif b == JOY_BUTTON_LEFT_SHOULDER or b == JOY_BUTTON_RIGHT_SHOULDER:
		if hud.board.book:
			_say("ui_left" if b == JOY_BUTTON_LEFT_SHOULDER else "ui_right")
	elif _arrow != Vector2i.ZERO:
		_way = _arrow
		_way_t = 0.0
		_go(_way)


func _say(what: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = what
		e.pressed = down
		Input.parse_input_event(e)


## One step in a menu. Nothing is pointed at yet: the first line there is
func _go(way: Vector2i) -> void:
	var b := hud.board
	if b.open() and way.y and not _on_it():
		b.point_first()
		return
	_say({Vector2i.UP: "ui_up", Vector2i.DOWN: "ui_down", Vector2i.LEFT: "ui_left"}.get(way, "ui_right"))


func _on_it() -> Control:
	var c := get_viewport().gui_get_focus_owner()
	return c if c and hud.board.is_ancestor_of(c) else null


## "Yes" on a line one writes on, or anywhere in the book: the letters come
func _writes() -> bool:
	if not hud.board.open():
		return false
	var c: Control = _on_it()
	if c == null and hud.board.book:
		c = hud.board.book.line()
	if not c is LineEdit:
		return false
	keys.write(c, hud)
	return true


# ------------------------------------------------------------ the triggers

func _trigger(n: int, down: bool) -> void:
	if down:
		if _holds >= 0 and _holds != n:
			if flat.working():                               # both hands are at it
				return
			flat.keep()                                      # what this one has just taken stays in it
			_let_go()
		_next = n
		_next_t = 0.0
		_try()
	elif _holds == n:
		if flat.state == FlatHands.OUT and flat._fresh and _since < QUICK:
			flat.keep()
		_let_go()


func _let_go() -> void:
	_holds = -1
	mouse._hand(false)


## The press waits for a hand that is just taking something or putting it down: with two triggers one is quicker than the hands
func _try() -> void:
	if flat._was and not mouse._on or flat.state in [FlatHands.TAKING, FlatHands.PUTTING]:      # between two presses there has to be one frame without any
		return
	var n := _next
	_next = -1
	_holds = n
	_since = 0.0
	flat.side = n
	mouse._hand(true)
	if not _pulled[n] and not (n == 0 and Input.is_joy_button_pressed(_dev, JOY_BUTTON_X)):      # let go again in the meantime
		_let_go()


# ------------------------------------------------------------ the sticks

## 0 at rest and in all directions alike, 1 a little before the edge
static func stick(side: int) -> Vector2:
	if _dev < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_dev, JOY_AXIS_RIGHT_X if side == 0 else JOY_AXIS_LEFT_X), Input.get_joy_axis(_dev, JOY_AXIS_RIGHT_Y if side == 0 else JOY_AXIS_LEFT_Y))
	var far := v.length()
	return v / far * clampf((far - REST) / (FULL - REST), 0.0, 1.0) if far > REST else Vector2.ZERO


func _process(dt: float) -> void:
	_shoved = move_toward(_shoved, 0.0, dt * 60.0)
	_quiet = maxf(0.0, _quiet - dt)
	var at := where()
	if at != _place:
		_place = at
		_pushed = stick(1).length() > 0.35
	if _dev < 0 or not _here:
		return
	if at != "cook":
		if _holds >= 0 or _walked or _hand != Vector2.ZERO:
			forget()
		if at != "":
			_steps(dt)
		return
	var f := flat
	f.sides = on
	if on:
		f.by_finger = false
		f.hover = true
		f.fat = SoftAim.FAT
	_since += dt
	if _next >= 0:
		_next_t += dt
		_try()
		if _next_t > WAITS:
			_next = -1
	_walk(stick(1))
	var b := stick(0)
	if Input.is_joy_button_pressed(_dev, JOY_BUTTON_LEFT_SHOULDER):
		f.turning = b == Vector2.ZERO
		f.turn -= b.x * SPIN * dt
		_hand = Vector2.ZERO
	else:
		_arrows(dt)
		if f.working():
			_work(b, dt)
		else:
			_hand = Vector2.ZERO
			_look(b, dt)


func _walk(a: Vector2) -> void:
	var f := flat
	if a == Vector2.ZERO:
		_run = false
		if _walked:                                          # the keys may have it again
			_walked = false
			f.walk = Vector2.ZERO
			f.sprint = false
		return
	_walked = true
	f.walk = a if not f.working() or a.length() > AWAY else Vector2.ZERO
	f.sprint = _run and a.length() > 0.5


func _look(b: Vector2, dt: float) -> void:
	var far := b.length()
	_rush = move_toward(_rush, 1.0, dt / 0.4) if absf(b.x) > 0.9 else 0.0
	flat.look += _soft.slowed(flat, b * pow(far, 0.9) * TURN * Vector2(1.0 + RUSH * _rush, 1.0) * dt * Settings.way() * Settings.thumb(), dt)


func _work(b: Vector2, dt: float) -> void:
	var by := b - _hand
	if b.length() < _hand.length():                          # it springs back to its middle by itself: nobody meant that
		var out := _hand.normalized()
		by -= out * by.dot(out)
	_hand = b
	flat.drag += b * pow(b.length(), 0.3) * HAND * dt + by * JERK


## the left and the right one: a step, and held step after step
func _arrows(dt: float) -> void:
	if _arrow.x == 0:
		return
	var was := _arrow_t
	_arrow_t += dt
	if was == 0.0 or was > Laying.AGAIN.x:
		flat.turn -= Laying.NOTCH * _arrow.x
		if was > Laying.AGAIN.x:
			_arrow_t -= Laying.AGAIN.y


## the stick in a menu: one push is one step, held it goes on. Not in the book: there every push is a page
func _steps(dt: float) -> void:
	var a := stick(1)
	_pushed = _pushed and a.length() > 0.35
	if _pushed:
		a = Vector2.ZERO
	if _arrow == Vector2i.ZERO:
		var way := _way
		if maxf(absf(a.x), absf(a.y)) > 0.55:
			way = Vector2i(int(signf(a.x)), 0) if absf(a.x) > absf(a.y) else Vector2i(0, int(signf(a.y)))
		elif a.length() < 0.35:
			way = Vector2i.ZERO
		if way != _way:
			_way = way
			_way_t = 0.0
			_step()
			return
	if _way == Vector2i.ZERO:
		return
	_way_t += dt
	if _way_t > 0.42 and not (hud.board.book and not keys.open()):
		_way_t -= 0.11
		_step()


func _step() -> void:
	if _way == Vector2i.ZERO:
		return
	if keys.open():
		keys.step(_way)
	else:
		_go(_way)


## the slate is up, or the window is not in front: open the hand, stand still
func forget() -> void:
	_holds = -1
	_next = -1
	_hand = Vector2.ZERO
	_run = false
	_walked = false
	_arrow = Vector2i.ZERO
	_way = Vector2i.ZERO
	if mouse:
		mouse.forget()
	if flat:
		flat.sprint = false


## the pointer is put somewhere now, nobody moved the mouse
func quiet() -> void:
	_quiet = 0.3


# ------------------------------------------------------------ what it lets the hands feel

## the same knocks that a phone gives. Its motors need a moment to turn at all
static func buzz(ms: int) -> void:
	if on and _dev >= 0 and Settings.now.rumble:
		Input.start_joy_vibration(_dev, clampf(0.18 + ms / 90.0, 0.0, 0.8), 0.45 if ms >= 30 else 0.0, clampf(0.04 + ms * 0.0022, 0.05, 0.25))
