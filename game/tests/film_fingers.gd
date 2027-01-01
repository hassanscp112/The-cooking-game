extends "res://tests/thumbs.gd"
## Films the phone version being played: every finger leaves a mark on the glass, and everything that happens, happens through real touches.
##   PHONE=1 xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --write-movie OUT.avi --fixed-fps 30 --resolution 1600x720 res://tests/film_fingers.tscn -- cook
## Parts: cook (one whole soup, from the first look to the traveler). Without a screen (--headless, no --write-movie) it only says whether it still works.

var marks := Marking.new()
var _cap := ""


## what a finger does, drawn over everything
class Marking extends Control:
	const FONT := preload("res://assets/ui/chalk.ttf")
	var down := {}               # finger -> place
	var gone := []               # [place, seconds]
	var trail := []              # [place, seconds]
	var word := ""
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		for a: Array in [gone, trail]:
			for g: Array in a:
				g[1] += dt
		gone = gone.filter(func(g: Array) -> bool: return g[1] < 0.35)
		trail = trail.filter(func(g: Array) -> bool: return g[1] < 0.45)
		for p: Vector2 in down.values():
			trail.append([p, 0.0])
		queue_redraw()

	func _draw() -> void:
		for g: Array in trail:
			draw_circle(g[0], 20.0 * (1.0 - g[1] / 0.45), Color(0.35, 0.75, 1.0, 0.16))
		for g: Array in gone:
			draw_arc(g[0], 34.0 + 60.0 * g[1], 0, TAU, 40, Color(0.35, 0.75, 1.0, 0.8 * (1.0 - g[1] / 0.35)), 5.0)
		for p: Vector2 in down.values():
			draw_circle(p, 34.0, Color(0.35, 0.75, 1.0, 0.45))
			draw_arc(p, 34.0, 0, TAU, 40, Color(0.9, 0.97, 1.0, 0.95), 4.0)
		if word:
			var w := FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			var at := Vector2((size.x - w) * 0.5, 64.0)
			draw_string_outline(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 12, Color(0.03, 0.05, 0.08))
			draw_string(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.62, 0.86, 1.0))


func tests() -> Array[Callable]:
	return []


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # needs --fixed-fps, which --write-movie comes with
	_early()
	Settings.keep = false
	Settings.now.seen = ""
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	await wait(0.8)
	_on()
	var top := CanvasLayer.new()
	top.layer = 120
	add_child(top)
	top.add_child(marks)
	marks.size = Vector2(1600, 720)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for what in OS.get_cmdline_user_args():
		await call("_" + what)
	await wait(0.5)
	print("FILM to picture ", Engine.get_process_frames())
	get_tree().quit()


func begin() -> void:
	await wait(0.2)
	RenderingServer.render_loop_enabled = true
	print("FILM from picture ", Engine.get_process_frames())


func _finger(i: int, p: Vector2, down: int) -> void:
	if down > 0:
		marks.down[i] = p
	elif marks.down.has(i):
		marks.gone.append([marks.down[i], 0.0])
		marks.down.erase(i)
	super(i, p, down)


## like a thumb: it starts and ends softly
func _drag(i: int, from: Vector2, to: Vector2, s: float) -> void:
	var t := 0.0
	var was := from
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()
		var now := from.lerp(to, smoothstep(0.0, 1.0, minf(1.0, t / s)))
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = now
		e.relative = now - was
		was = now
		marks.down[i] = now
		main.touch._unhandled_input(e)


func say(w: String) -> void:
	marks.word = w


func tell(what: String) -> void:
	print("STEP ", what, ": in the pot ", _in_pot(), ", ", f.hand().held.kind if f.hand().held else "-", ", ", f.state, " ", f.job, ", stands ", c.place.snapped(Vector2(0.01, 0.01)), " at ", "%.1f" % (Engine.get_process_frames() / 30.0))


## looks there as a player does: short swipes of the right thumb until it is where it should be
func look_by_thumb(p: Vector3, where := Vector2(800, 380), close := 60.0) -> void:
	for i in 6:
		var off := at(p) - where if not c.camera.is_position_behind(p) else Vector2(700, 0)
		if off.length() < close:
			return
		var by := (off * 0.62).limit_length(330.0)
		var from := Vector2(1060, 330) - by * 0.5
		_finger(1, from, 1)
		await _drag(1, from, from + by, 0.32 + by.length() / 1400.0)
		_finger(1, from + by, -1)
		await wait(0.28)


func _on_board() -> Item:
	var board := thing("board")
	for it in k.items:
		if it.kind == "carrot" and it.global_position.distance_to(board.global_position) < 0.25:
			return it
	return null


## a tap, and then until this is so
func _press(p: Vector2, so := Callable(), most := 2.5) -> void:
	await tap(p, 0.09)
	await wait(0.2)
	await _arrives()
	var t := 0.0
	while so.is_valid() and not so.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
	await wait(0.35)


func _holds(kind: String) -> Callable:
	return func() -> bool: return (f.hand().held.kind if f.hand().held else "") == kind and f.state in [FlatHands.FREE, FlatHands.CARRY]


func _in_pot() -> int:
	return k.items.filter(func(i: Item) -> bool: return i is Food and i.inside == thing("pot")).size()


func _guest() -> Traveler:
	var g: Guests = k.get_node("Guests")
	g.coming = false
	g.next_kind = "door"
	var t: Traveler = g.who[g.call_one()]
	t.new_run()
	t.skip_to(t.spot, t.yaw, true, "")
	t.wait_here()
	return t


func _cook() -> void:
	var t := _guest()
	var board := thing("board")
	var pot := thing("pot")
	await begin()
	await wait(2.4)
	say("Swipe: look around")
	await look_by_thumb(_on_board().global_position, Vector2(830, 400))
	await wait(0.4)
	tell("looked")
	say("Hold on the food: the knife comes")
	var p := at(_on_board().global_position + Vector3(-0.05, 0.01, 0.0))
	_finger(0, p, 1)
	await wait(1.1)
	tell("knife")
	say("Up and down: cut")
	for i in 11:
		await _drag(0, marks.down[0], p + Vector2(4 * i, 62), 0.17)
		await _drag(0, marks.down[0], p + Vector2(4 * i, -52), 0.17)
	_finger(0, marks.down[0], -1)
	await wait(0.8)
	tell("cut")
	say("Put the knife away")
	await wait(0.3)
	await _press(main.hud.away_at(), _holds(""))
	tell("away")
	say("Tap the board, tap the pot")
	await _press(at(board.global_transform * Vector3(0.12, 0.02, 0.07)), _holds("board"))
	tell("board")
	await look_by_thumb(pot.global_position + Vector3.UP * 0.15, Vector2(900, 400), 150.0)
	await _press(at(pot.global_position + Vector3(0, 0.10, -0.03)), func() -> bool: return _in_pot() > 6)
	await wait(0.5)
	tell("tipped")
	await _press(main.hud.away_at(), _holds(""))
	say("Tap the ladle, then stir with a circle")
	var ladle := pots_ladle()
	await _press(at(ladle.global_transform * ladle.grip_middle() if ladle.has_method("grip_middle") else ladle.global_position), _holds("ladle"))
	tell("ladle")
	var mid := at(pot.global_position + Vector3(0, 0.10, -0.03))
	_finger(0, mid, 1)
	for i in 36:
		await _drag(0, marks.down[0], mid + Vector2.from_angle(i * 0.5) * Vector2(95, 60), 0.07)
	_finger(0, marks.down[0], -1)
	await wait(0.6)
	tell("stirred")
	say("Tap a bowl, tap the pot")
	await _press(main.hud.away_at(), _holds(""))
	var bowl := _bowl()
	await look_by_thumb(bowl.global_position, Vector2(700, 420), 190.0)
	await _press(at(bowl.global_position + Vector3.UP * 0.04), _holds("bowl"))
	tell("bowl")
	await look_by_thumb(pot.global_position + Vector3.UP * 0.15, Vector2(900, 400), 150.0)
	await _press(at(pot.global_position + Vector3(0, 0.10, -0.03)), func() -> bool: return (k.get_node("Liquids") as Liquids).brews.has(bowl.id) and f.state == FlatHands.CARRY)
	await wait(0.6)
	tell("filled")
	var chest := t.global_transform * t.puppet.joint("chest")
	await look_by_thumb(chest, Vector2(800, 330), 200.0)
	say("Tap who is hungry: you walk there")
	await wait(0.4)
	await tap(at(t.global_transform * t.puppet.joint("chest")))
	await _arrives(10.0)
	tell("served")
	await wait(1.6)
	say("Left thumb: walk. Right thumb: look")
	_finger(0, Vector2(260, 470), 1)
	await _drag(0, Vector2(260, 470), Vector2(262, 560), 0.25)
	await wait(0.5)
	_finger(1, Vector2(1000, 300), 1)
	await _drag(1, Vector2(1000, 300), Vector2(1330, 300), 0.7)
	_finger(1, Vector2(1330, 300), -1)
	await _drag(0, Vector2(262, 560), Vector2(290, 380), 0.3)
	await wait(0.3)
	_finger(1, Vector2(1000, 300), 1)
	await _drag(1, Vector2(1000, 300), Vector2(1250, 310), 0.6)
	_finger(1, Vector2(1250, 310), -1)
	await wait(1.2)
	_finger(1, main.hud.jump_at(), 1)
	await wait(0.1)
	_finger(1, main.hud.jump_at(), -1)
	await wait(0.9)
	_finger(0, Vector2(290, 380), -1)
	await wait(0.6)
	tell("walked")
	say("")
	await wait(0.6)


func _bowl() -> Item:
	var all: Array = k.items.filter(func(i: Item) -> bool: return i.kind == "bowl" and i.holders.is_empty())
	all.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_to(Vector3(0.5, 1.05, 0.3)) < b.global_position.distance_to(Vector3(0.5, 1.05, 0.3)))
	return all[0]


func pots_ladle() -> Item:
	var all: Array = k.items.filter(func(i: Item) -> bool: return i.kind == "ladle")
	var from: Vector3 = thing("pot").global_position
	all.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	return all[0]
