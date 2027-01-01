extends "res://tests/moving.gd"
## Everything with a controller alone, as a thumb does it: no test looks or takes by itself here, the sticks and the buttons do.
##   godot --headless --fixed-fps 60 res://tests/pad.tscn [-- _walking _both_hands ... journey]
## `human()` aims like somebody with a stick, a fifth of a second late: tests/thumb.gd. Riding and the camp: tests/pad_ride.tscn, a whole dish: tests/pad_dish.tscn

var h := Thumb.new()
var _pictures := 0


func _what_is_there() -> void:
	for it in k.items:
		if it.inside == null and it.global_position.y > 0.6 and absf(it.global_position.x) < 2.5 and absf(it.global_position.z) < 1.2:
			print("   ", it.kind, " ", it.global_position, " shelved" if it.shelved else "")


func tests() -> Array[Callable]:
	return [_what_is_there, _takes_over, _walking, _looking, _each_hand, _a_long_press, _two_tools, _quick_hands, _throws, _turns, _put_back, _pouring, _stirring, _kneading, _cutting, _station, _orders, _slate, _a_number, _fine_things, _more_fine_things]


func _process(dt: float) -> void:
	super(dt)
	_pictures += 1


func old_table() -> bool:
	return false


func _early() -> void:
	add_child(h)


func axis(a: JoyAxis, v: float) -> void:
	h.axis(a, v)


func btn(b: JoyButton, down: bool) -> void:
	h.btn(b, down)


func tap(b: JoyButton, secs := 0.06) -> void:
	await h.tap(b, secs)


func left(v: Vector2) -> void:
	h.left(v)


func right(v: Vector2) -> void:
	h.right(v)


## 0 the right trigger, 1 the left one
func pull(n: int, down: bool) -> void:
	h.pull(n, down)


func squeeze(n := 0, secs := 0.12) -> void:
	await h.squeeze(n, secs)


func frame() -> void:
	await get_tree().process_frame


func off(p: Vector3) -> Vector2:
	return h.off(p)


func human(p: Callable, there: Callable, most := 6.0) -> float:
	h.c = c
	return await h.human(p, there, most)


func at_it(it: Item) -> bool:
	return f.over == it and f.job == "take"


class Plain extends SoftAim:
	func slowed(_flat: FlatHands, look: Vector2, _dt: float) -> Vector2:
		return look


## before the counter on the cooks' side, looking along it
func before(it: Item) -> void:
	await stand(it.global_position.x, Kitchen.TABLE.y * -0.5 - 0.62 if it.global_position.z < 1.0 else it.global_position.z - 0.9, it.global_position + Vector3(0.25, 0.10, 0.1))


func takes(n: int, it: Item) -> bool:
	var t := await human(func() -> Vector3: return it.global_transform * it.shapes_middle(), at_it.bind(it))
	if t < 0.0:
		print("       can't aim at the %s: %s, %s, %s off" % [it.kind, f.job, f.over, off(it.global_position)])
		return false
	await squeeze(n)
	await wait(0.6)
	return c.hands[n].held == it


## on the free part of the table, as if somebody had just put it down there
func lay(kind: String, x: float, z := -0.24) -> Item:
	var it := thing(kind)
	for o in k.items:
		if o.kind == kind and o.inside == null and o.holders.is_empty():
			it = o
	it.shelved = false
	it.home = Transform3D(Basis(Vector3.UP, 1.3), Vector3(x, Kitchen.TOP + 0.03, z))
	k.go_home(it)
	it.settle()
	await wait(0.4)
	return it


func nearest(kind: String) -> Item:
	var best: Item = null
	for it in k.items:
		if it.kind == kind and it.inside == null and it.holders.is_empty() and (best == null or it.global_position.distance_to(Vector3(0, 1, 0)) < best.global_position.distance_to(Vector3(0, 1, 0))):
			best = it
	return best


# ------------------------------------------------------------ 

func _takes_over() -> void:
	check("nobody has touched a controller", not PadInput.on)
	axis(JOY_AXIS_LEFT_X, 0.1)
	await wait(0.1)
	check("a stick that is not quite in its middle is nobody", not PadInput.on and f.walk == Vector2.ZERO)
	await tap(JOY_BUTTON_Y)
	check("a button, and it is a controller's turn", PadInput.on and f.sides)
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(3, 1)
	e.screen_relative = e.relative
	Input.parse_input_event(e)
	await wait(0.1)
	check("a knock against the desk changes nothing", PadInput.on)
	for i in 6:
		e = InputEventMouseMotion.new()
		e.relative = Vector2(20, 4)
		e.screen_relative = e.relative
		Input.parse_input_event(e)
		await frame()
	check("the mouse moves, and it is the mouse's turn", not PadInput.on and not f.sides)
	await squeeze(0)
	check("and back again", PadInput.on)


func _walking() -> void:
	await stand(-4.0, 1.5, Vector3(4.0, 1.6, 1.5))
	left(Vector2(0, -1))
	await wait(0.7)
	check("runs", absf(c.stride.v.length() - Stride.RUN) < 0.1, c.stride.v.length())
	await tap(JOY_BUTTON_LEFT_STICK)
	await wait(0.5)
	check("pressed in it sprints", c.stride.v.length() > Stride.SPRINT - 0.3, c.stride.v.length())
	left(Vector2.ZERO)
	await wait(0.6)
	check("stands when it is let go", c.stride.v.length() < 0.01, c.stride.v.length())
	await stand(-4.0, 1.5, Vector3(4.0, 1.6, 1.5))
	left(Vector2(0, -0.5))
	await wait(0.6)
	check("half the way out is slower, and no sprint is left over", c.stride.v.length() > 0.8 and c.stride.v.length() < Stride.RUN * 0.7, c.stride.v.length())
	left(Vector2.ZERO)
	await wait(0.4)
	btn(JOY_BUTTON_A, true)
	var top := 0.0
	for i in 40:
		await frame()
		top = maxf(top, c.air)
	btn(JOY_BUTTON_A, false)
	check("jumps", top > Stride.JUMP * 0.8, top)


func _looking() -> void:
	await stand(-4.0, 1.5, Vector3(-4.0, 1.6, -6.0))
	var was := c.yaw
	right(Vector2(1, 0))
	await wait(1.0)
	right(Vector2.ZERO)
	check("turns to the right, more than half round in a second", was - c.yaw > PI * 0.8 and was - c.yaw < PI * 1.9, rad_to_deg(was - c.yaw))
	was = c.yaw
	await wait(0.3)
	check("and stays there", c.yaw == was)
	right(Vector2(0.35, 0))
	await wait(0.5)
	right(Vector2.ZERO)
	check("a little push is a little turn", was - c.yaw > 0.02 and was - c.yaw < 0.25, rad_to_deg(was - c.yaw))
	was = c.pitch
	right(Vector2(0, 1))
	await wait(0.3)
	right(Vector2.ZERO)
	check("down is down", c.pitch < was - 0.2, c.pitch - was)
	Settings.put("flip", true)
	was = c.pitch
	right(Vector2(0, 1))
	await wait(0.2)
	right(Vector2.ZERO)
	check("or up, for those who like that", c.pitch > was + 0.1, c.pitch - was)
	Settings.put("flip", false)


func _each_hand() -> void:
	var a := await lay("carrot", 0.38)
	var b := await lay("onion", 0.56)
	await before(a)
	check("the left trigger takes it with the left hand", await takes(1, a) and c.hands[0].held == null, [c.hands[0].held, c.hands[1].held])
	check("the right trigger takes the next one with the right hand", await takes(0, b) and c.hands[1].held == a, [c.hands[0].held, c.hands[1].held])
	check("the right one leads again", f.lead == 0, f.lead)
	await tap(JOY_BUTTON_Y)
	await wait(0.6)
	check("they change places", c.hands[0].held == a and c.hands[1].held == b, [c.hands[0].held, c.hands[1].held])
	f.look_to(Vector3(c.place.x + 0.25, Kitchen.TOP, 0.05))
	await wait(0.2)
	await squeeze(1)
	await wait(0.8)
	check("the left trigger puts down what the left hand has", c.hands[1].held == null and c.hands[0].held == a and b.global_position.y > 0.5, [c.hands[0].held, c.hands[1].held, b.global_position])
	f.look_to(Vector3(c.place.x - 0.35, Kitchen.TOP, 0.05))
	await wait(0.2)
	await squeeze(1)
	await wait(0.5)
	check("an empty left hand puts nothing down", c.hands[0].held == a)
	await squeeze(0)
	await wait(0.8)
	check("and the right one what the right hand has", c.hands[0].held == null and a.global_position.y > 0.5, [c.hands[0].held, a.global_position])


## puts one down where nothing stands before it, and aims at it
func _seen(kind: String) -> Item:
	for x: float in [0.38, 0.56, 0.24, 0.10]:
		var a := await lay(kind, x)
		await before(a)
		if await human(func() -> Vector3: return a.global_transform * a.shapes_middle(), at_it.bind(a), 3.0) >= 0.0:
			return a
	return null


## a trigger comes up late: meanwhile one already looks somewhere else
func _a_long_press() -> void:
	var a := await _seen("carrot")
	pull(0, true)
	await wait(0.30)
	right(Vector2(0.8, -0.3))
	await wait(0.18)
	pull(0, false)
	right(Vector2.ZERO)
	await wait(0.6)
	check("it stays in the hand although one looks away before the trigger is up", c.hands[0].held == a, c.hands[0].held)
	await squeeze(0)
	await wait(0.8)
	a = await _seen("carrot")
	pull(0, true)
	await wait(0.5)
	f.look_to(Vector3(0.56, Kitchen.TOP, -0.12))
	await wait(0.5)
	pull(0, false)
	await wait(0.8)
	check("held all the way, it is put down where one lets go", c.hands[0].held == null, c.hands[0].held)


## before the counter, looking at a place where one can only put something down
func _free_place() -> void:
	for x: float in [0.9, 0.6, 0.3, 0.1, -0.2, -0.5, -0.8]:
		for z: float in [-0.3, -0.15, 0.0]:
			await stand(x - 0.1, Kitchen.TABLE.y * -0.5 - 0.62, Vector3(x, Kitchen.TOP, z))
			await wait(0.1)
			if f.job == "put" and f.over == null:
				return


## a tool in each hand: each trigger puts down its own
func _two_tools() -> void:
	var two: Array[Item] = []
	for it in k.items:
		if it.kind == "knife" and it.global_position.y > 0.7 and absf(it.global_position.x) < 1.6 and absf(it.global_position.z) < 0.7:
			two.append(it)
	for n in 2:
		await before(two[n])
		check("the %s into the %s hand" % [two[n].kind, ["right", "left"][n]], await takes(n, two[n]), [c.hands[0].held, c.hands[1].held])
	await _free_place()
	await squeeze(1)
	await wait(1.0)
	check("the left trigger lays down what the left hand has", c.hands[1].held == null and c.hands[0].held == two[0], [c.hands[0].held, c.hands[1].held])
	await _free_place()
	await squeeze(0)
	await wait(1.0)
	check("the right one its own", c.hands[0].held == null, [c.hands[0].held, c.hands[1].held])


## both triggers, one right after the other
func _quick_hands() -> void:
	var a := await lay("carrot", 0.38)
	var b := await lay("onion", 0.56)
	await before(a)
	var t := await human(func() -> Vector3: return a.global_transform * a.shapes_middle(), at_it.bind(a))
	pull(1, true)
	await wait(0.10)
	f.look_to(b.global_transform * b.shapes_middle())
	await wait(0.10)
	pull(0, true)
	await wait(0.10)
	pull(1, false)
	pull(0, false)
	await wait(0.9)
	check("both hands take, one right after the other", c.hands[1].held == a and c.hands[0].held == b, [t, c.hands[0].held, c.hands[1].held])


func _throws() -> void:
	var a := await lay("onion", 0.5)
	await before(a)
	check("has an onion", await takes(0, a))
	f.look_to(c.head + Vector3(0, 0.1, -6.0))
	btn(JOY_BUTTON_RIGHT_SHOULDER, true)
	await wait(0.5)
	check("the arm waits drawn back", f.state == FlatHands.HURL and c.hands[0].held == a, f.state)
	btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(1.2)
	check("and it flies", c.hands[0].held == null and Vector2(a.global_position.x - c.place.x, a.global_position.z - c.place.y).length() > 2.0, a.global_position)


func _turns() -> void:
	var a := await lay("carrot", 0.38)
	await before(a)
	check("has a carrot", await takes(0, a), c.hands[0].held)
	f.look_to(Vector3(0.66, Kitchen.TOP, 0.12))
	await wait(0.3)
	check("it can be turned", f.laying.can_turn(), [f.job, f.over, f._spot, f._job])
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.2)
	check("one arrow is one step", f.laying.is_turned())
	var was := f.laying._yaw(f.laying.lie)
	btn(JOY_BUTTON_LEFT_SHOULDER, true)
	right(Vector2(1, 0))
	await wait(0.5)
	right(Vector2.ZERO)
	btn(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.1)
	var by := wrapf(f.laying._yaw(f.laying.lie) - was, -PI, PI)
	check("the button and the stick turn it to the right", by < -0.3, rad_to_deg(by))
	was = f.laying._yaw(f.laying.lie)
	await tap(JOY_BUTTON_LEFT_SHOULDER, 0.1)
	await wait(0.1)
	check("the button alone is a step too", absf(wrapf(f.laying._yaw(f.laying.lie) - was, -PI, PI)) > 0.2)


func _put_back() -> void:
	var a := nearest("knife")
	var home := a.global_position
	await before(a)
	check("has a knife", await takes(0, a), c.hands[0].held)
	c.yaw += 2.0
	await wait(0.2)
	await tap(JOY_BUTTON_B)
	await wait(2.5)
	check("it is back in its place", c.hands[0].held == null and a.global_position.distance_to(home) < 0.15, a.global_position.distance_to(home))


func the_pot() -> Item:
	var best: Item = null
	for it in k.items:
		if it.kind == "pot" and it.global_position.length() < 3.0:
			best = it
	return best


func at_job(what: String) -> bool:
	return f.job == what


## A glass and something that pours, one in each hand
func _pouring() -> void:
	var jug := nearest("jug")
	await before(jug)
	check("has the jug", await takes(0, jug), c.hands[0].held)
	var pot := the_pot()
	check("there is a pot", pot != null)
	if pot == null:
		return
	var t := await human(func() -> Vector3: return Vector3(pot.global_position.x, k.rim_of(pot), pot.global_position.z), func() -> bool: return f._job != null or f.job == "pour")
	check("over the pot it can be poured", t > 0.0, [f.job, t])
	pull(0, true)
	await wait(0.3)
	check("at work", f.working(), [f.state, f.job])
	var was := jug.global_basis.y.y
	right(Vector2(0, 1))
	await wait(0.8)
	check("the stick tips it", jug.global_basis.y.y < was - 0.4, [was, jug.global_basis.y.y])
	right(Vector2.ZERO)
	await wait(0.3)
	pull(0, false)
	await wait(0.8)
	check("and it is upright again", not f.working() and jug.global_basis.y.y > 0.9, [f.state, jug.global_basis.y.y])


func round_and_round(secs: float, turns := 1.2) -> void:
	for i in int(secs * 60):
		right(Vector2.from_angle(TAU * turns * i / 60.0))
		await frame()
	right(Vector2.ZERO)


func _stirring() -> void:
	var ladle := nearest("ladle")
	if ladle == null:
		ladle = thing("ladle")
	k.grab(c.hands[0], ladle, Grips.best(ladle.card, 1.0, Vector3(0.12, 0.1, 0), Vector3(0, 0, 1)))
	var pot := the_pot()
	await stand(pot.global_position.x + 0.05, Kitchen.TABLE.y * -0.5 - 0.5, pot.global_position + Vector3.UP * 0.2)
	await wait(0.5)
	var t := await human(func() -> Vector3: return pot.global_position + Vector3.UP * 0.10, at_job.bind("stir"))
	check("the ladle over the pot", t > 0.0, [f.job, f.hand().held])
	pull(0, true)
	await wait(0.3)
	var way := 0.0
	var last := ladle.global_position
	for i in 120:
		right(Vector2.from_angle(TAU * 1.2 * i / 60.0))
		await frame()
		way += ladle.global_position.distance_to(last)
		last = ladle.global_position
	right(Vector2.ZERO)
	check("round and round", f.state == FlatHands.STIR and way > 0.5, [f.state, way])
	pull(0, false)
	await wait(0.6)
	check("and out", not f.working())


func _kneading() -> void:
	var d := thing("dough")
	await stand(d.global_position.x - 0.72, d.global_position.z, d.global_position + Vector3.UP * 0.05)
	var t := await human(func() -> Vector3: return d.global_position, at_job.bind("knead"))
	check("sees the dough", t >= 0.0, f.job)
	pull(0, true)
	await wait(0.2)
	check("kneads", f.state == FlatHands.WORK and f.job == "knead", [f.state, f.job])
	left(Vector2(0.4, 0.3))
	await wait(0.4)
	check("a thumb on the left stick doesn't break it off", f.state == FlatHands.WORK, f.state)
	left(Vector2(1, 0))
	await wait(0.4)
	check("walking away does", f.state == FlatHands.FREE, f.state)
	left(Vector2.ZERO)
	pull(0, false)
	await wait(0.2)
	Settings.put("works_on", true)
	await stand(d.global_position.x - 0.72, d.global_position.z, d.global_position + Vector3.UP * 0.05)
	await human(func() -> Vector3: return d.global_position, at_job.bind("knead"))
	await squeeze(0, 0.9)
	await wait(0.5)
	check("whoever wants that can let go, and the hand works on", f.state == FlatHands.WORK, f.state)
	await squeeze(0)
	await wait(0.4)
	check("until the next press", f.state == FlatHands.FREE, f.state)
	Settings.put("works_on", false)


func _cutting() -> void:
	var board := thing("board")
	var o: Item = null
	for it in k.items:
		if it is Food and it.global_position.distance_to(board.global_position) < 0.12:
			o = it
	check("a carrot lies on the board", o != null)
	var knife := nearest("knife")
	await before(knife)
	check("a knife", await takes(0, knife), c.hands[0].held)
	await stand(board.global_position.x, Kitchen.TABLE.y * -0.5 - 0.55, board.global_position)
	var t := await human(func() -> Vector3: return o.global_transform * o.shapes_middle(), func() -> bool: return f._job != null and f.over != null)
	check("the knife over it", t >= 0.0, [f.job, f.over])
	var title := f.job
	var cuts: Node = k.get_node("Cuts")
	var many := k.items.filter(func(i: Item) -> bool: return i is Food and i.global_position.distance_to(board.global_position) < 0.4).size()
	pull(0, true)
	await wait(0.2)
	for i in 6:
		right(Vector2(0, 1))
		await wait(0.16)
		right(Vector2(0, -1))
		await wait(0.16)
	right(Vector2.ZERO)
	pull(0, false)
	await wait(1.0)
	var now := k.items.filter(func(i: Item) -> bool: return i is Food and i.global_position.distance_to(board.global_position) < 0.4).size()
	check("the stick cuts it", now > many, [title, many, now, cuts])
	if now > many:
		var piece: Item = null
		for it in k.items:
			if it is Food and it.holders.is_empty() and it.global_position.distance_to(board.global_position) < 0.3:
				piece = it
		t = await human(func() -> Vector3: return piece.global_transform * piece.shapes_middle(), func() -> bool: return f.over == piece)
		await squeeze(1)
		await wait(0.7)
		check("the left trigger takes a piece while the right hand keeps the knife", c.hands[1].held != null and c.hands[0].held == knife, [t, f.job, c.hands[0].held, c.hands[1].held])


## a station: hold the trigger, both hands lift it, the arrows turn it, and a press sets it down
func _station() -> void:
	var m := Moves.at(k)
	var s := "mortar"
	var by := m._cook_at(s)
	var mid := m.stands(s).origin
	await stand(by.x, by.y, Vector3(mid.x, 0.5, mid.z))
	var t := -1.0
	for high: float in [0.45, 0.3, 0.6]:
		t = await human(func() -> Vector3: return Vector3(mid.x, high, mid.z).lerp(Vector3(by.x, high, by.y), 0.3), at_job.bind("lift"), 2.5)
		if t >= 0.0:
			break
	check("a station can be lifted", t >= 0.0, [f.job, f.over])
	pull(0, true)
	await wait(1.0)
	pull(0, false)
	await wait(0.8)
	check("it is in both hands", c.hands[0].held is Haul and c.hands[1].held == c.hands[0].held, c.hands[0].held)
	if not c.hands[0].held is Haul:
		return
	var haul := c.hands[0].held as Haul
	var yaw := func() -> float: return wrapf(m.stands(s).basis.get_euler().y - c.yaw, -PI, PI)
	var was: float = yaw.call()
	await tap(JOY_BUTTON_DPAD_LEFT)
	await wait(0.5)
	check("an arrow turns it", absf(wrapf(yaw.call() - was, -PI, PI)) > 0.2, yaw.call() - was)
	was = yaw.call()
	btn(JOY_BUTTON_LEFT_SHOULDER, true)
	right(Vector2(1, 0))
	await wait(0.4)
	right(Vector2.ZERO)
	btn(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.4)
	check("and the stick, as far as one likes", absf(wrapf(yaw.call() - was, -PI, PI)) > 0.5, yaw.call() - was)
	left(Vector2(0, 1))
	await wait(0.4)
	left(Vector2.ZERO)
	await wait(0.4)
	await squeeze(0)
	await wait(1.2)
	check("and it stands somewhere else", c.hands[0].held == null and m.stands(s).origin.distance_to(mid) > 0.2, [c.hands[0].held, haul.fits, m.stands(s).origin, mid])


func _orders() -> void:
	var o := main.hud.orders
	btn(JOY_BUTTON_BACK, true)
	await wait(0.4)
	check("held, all orders are there", o.on)
	btn(JOY_BUTTON_BACK, false)
	await wait(0.1)
	check("and gone again", not o.on)
	await tap(JOY_BUTTON_DPAD_UP)
	check("tapped, they stay", o.on)
	await tap(JOY_BUTTON_DPAD_UP)
	check("until the next tap", not o.on)


## the slate in the middle of cooking, its pages, and everything there is to set
func _slate() -> void:
	var b := main.hud.board
	var on := func() -> String:
		var w := get_viewport().gui_get_focus_owner()
		return w.text if w is Chalk else str(w)
	left(Vector2(0, -1))
	await wait(0.2)
	await tap(JOY_BUTTON_START)
	await wait(0.4)
	check("the slate comes up, and the cook stands", b.page == "pause" and f.walk == Vector2.ZERO, [b.page, f.walk])
	left(Vector2.ZERO)
	await wait(0.1)
	if on.call() != "Cook on":
		print("       ", on.call())
	check("its first line is meant", on.call() == "Cook on" or b.called, on.call())
	await tap(JOY_BUTTON_DPAD_DOWN)
	check("one further", on.call() == "Tidy the table", on.call())
	left(Vector2(0, 1))
	await wait(0.2)
	check("a push of the stick is one line", on.call() == "Controls", on.call())
	left(Vector2.ZERO)
	await wait(0.1)
	await tap(JOY_BUTTON_A)
	await wait(0.3)
	check("its controls", b.page == "controls", b.page)
	await tap(JOY_BUTTON_B)
	await wait(0.3)
	check("and back", b.page == "pause", b.page)
	b.point_first()
	for i in 3:
		await tap(JOY_BUTTON_DPAD_DOWN)
	check("settings", on.call() == "Settings", on.call())
	await tap(JOY_BUTTON_A)
	await wait(0.3)
	check("the page", b.page == "settings" and on.call() == "Sound", [b.page, on.call()])
	var was: float = Settings.now.sound
	await tap(JOY_BUTTON_DPAD_LEFT)
	check("to the left is less", Settings.now.sound == was - 1.0, [was, Settings.now.sound])
	left(Vector2(-1, 0))
	await wait(0.9)
	left(Vector2.ZERO)
	check("held it goes on", Settings.now.sound <= was - 4.0, Settings.now.sound)
	Settings.put("sound", was)
	await wait(0.1)
	for i in 2:
		await tap(JOY_BUTTON_DPAD_DOWN)
	was = Settings.now.thumb
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("the speed is that of the stick", on.call() == "Look speed" and Settings.now.thumb == was + 1.0, [on.call(), Settings.now.thumb])
	Settings.put("thumb", was)
	for i in 20:
		if on.call() == "Comfort":
			break
		await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	await wait(0.3)
	check("comfort", b.page == "comfort", b.page)
	for i in 20:
		if on.call() == "Rumble":
			break
		await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	check("no rumble", on.call() == "Rumble" and not Settings.now.rumble, [on.call(), Settings.now.rumble])
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_B)
	await wait(0.2)
	var line: LineEdit = null
	for l in b._lines:
		if l is LineEdit:
			line = l
	for i in 20:
		if get_viewport().gui_get_focus_owner() == line:
			break
		await tap(JOY_BUTTON_DPAD_DOWN)
	check("the name is a line too, and nobody writes yet", line and line.has_focus() and not main.pad.keys.open(), line)
	await tap(JOY_BUTTON_A)
	await wait(0.3)
	check("the letters come, and the slate makes room", main.pad.keys.open() and line.get_global_rect().end.y < main.hud.size.y - PadKeys.high(0) + 1.0, [main.pad.keys.open(), line.get_global_rect().end.y, main.hud.size.y - PadKeys.high(0)])
	while line.text:
		await tap(JOY_BUTTON_X)
	await letters("Abu Z")
	check("one writes a name", line.text == "Abu Z" and Settings.now.name == "Abu Z", [line.text, Settings.now.name])
	await tap(JOY_BUTTON_START)
	await wait(0.2)
	check("done: the letters go, the slate stays", not main.pad.keys.open() and b.page == "settings", b.page)
	Settings.put("name", "")
	await tap(JOY_BUTTON_START)
	await wait(0.5)
	check("the small button puts the slate away", not b.open())


## goes to each letter with the arrows
func letters(t: String) -> void:
	var keys := main.pad.keys
	for ch in t:
		if ch == " ":
			await tap(JOY_BUTTON_Y)
			continue
		var to := Vector2i(-1, -1)
		for y in keys._rows.size():
			var x := (keys._rows[y] as String).find(ch.to_lower())
			if x >= 0:
				to = Vector2i(x, y)
		if (ch != ch.to_lower()) != keys._big and ch.to_lower() != ch.to_upper():
			await tap(JOY_BUTTON_RIGHT_SHOULDER)
		for i in 20:
			if keys._at == to:
				break
			await tap(JOY_BUTTON_DPAD_RIGHT if keys._at.x != to.x else JOY_BUTTON_DPAD_DOWN, 0.03)
		await tap(JOY_BUTTON_A)


## a friend's number
func _a_number() -> void:
	var b := main.hud.board
	var got := []
	b.go.connect(func(w: String) -> void: got.append(w))
	for to: Callable in main.hud.go.get_connections().map(func(x: Dictionary) -> Callable: return x.callable):
		main.hud.go.disconnect(to)
	b.show_page("join", c.camera)
	await wait(0.4)
	var line: LineEdit = b._lines.filter(func(l: Control) -> bool: return l is LineEdit)[0]
	for i in 8:
		if line.has_focus():
			break
		await tap(JOY_BUTTON_DPAD_DOWN)
	check("the number is where one is", line.has_focus())
	await tap(JOY_BUTTON_A)
	await wait(0.2)
	await letters("407")
	check("digits, and nothing else", b._typed.begins_with("407"), b._typed)
	await letters("125")
	await wait(0.3)
	check("with the sixth it knocks", got == ["407 125"] and not main.pad.keys.open(), [got, b._typed])
	b.put_away()


## How long somebody needs for small things, and how often they end on something else. Half of them in each part
func _fine_things() -> void:
	await _aims(0)


func _more_fine_things() -> void:
	await _aims(1)


func _aims(half: int) -> void:
	if "plain" in OS.get_cmdline_user_args():                # without any help, to compare
		main.pad._soft = Plain.new()
	if "clumsy" in OS.get_cmdline_user_args():               # late, and always in a hurry
		h.LATE = 15
		h.hasty = 5.5
	var times := []
	var missed := []
	var all := k.items.filter(func(it: Item) -> bool: return it.inside == null and it.holders.is_empty() and not it.card.has("fixed") and not it.card.has("hangs") and not it.card.has("two") \
		and absf(it.global_position.x) < Kitchen.TABLE.x + 0.1 and absf(it.global_position.z) < Kitchen.TABLE.y + 0.1 and it.global_position.y > 0.7)
	for i in range(half, all.size(), 2):
		var it: Item = all[i]
		await before(it)
		f.look_to(it.global_transform * it.shapes_middle())
		await wait(0.1)
		if f.over == null or f.over.kind != it.kind:         # something else lies over it: nobody means its middle
			continue
		c.yaw += 0.5 * (1.0 if it.id % 2 else -1.0)
		c.pitch += 0.15
		await wait(0.1)
		var t := await human(func() -> Vector3: return it.global_transform * it.shapes_middle(), func() -> bool: return is_instance_valid(f.over) and f.over.kind == it.kind, 3.0)
		if t < 0.0:
			missed.append([it.kind, f.job, f.over.kind if is_instance_valid(f.over) else ""])
		else:
			times.append(t)
	times.sort()
	check("small things on the table can be aimed at", missed.size() <= times.size() / 12, missed)
	check("quickly", times.size() > 8 and times[times.size() / 2] < 1.3, [times.size(), times[times.size() / 2], times[-1]])
