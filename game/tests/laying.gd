extends "res://tests/moving.gd"
## The outline that shows where the thing in the hand will lie, and turning it (input/laying.gd):
##   godot --headless --fixed-fps 60 --path . res://tests/laying.tscn [-- _board]


func old_table() -> bool:
	return false


func tests() -> Array[Callable]:
	return [_board, _tray, _pot, _ground, _small, _keys, _button, _not_there, _past_things]


func mark() -> Mark:
	return f.laying._mark if is_instance_valid(f.laying._mark) else null


func seen() -> bool:
	return mark() != null and mark().visible and mark().clear > 0.9


func wheel(n: int) -> void:
	for i in absi(n):
		f.turn += Laying.NOTCH * signf(n)
		await get_tree().process_frame
	await wait(0.35)


func yaw(b: Basis) -> float:
	return rad_to_deg(Laying._yaw(b))


func off(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))


## how far this hand is on its own side of the cook
func own_side(h: Hand) -> float:
	return (c.facing().inverse() * (h.shown.origin - c.head)).x * h.side


func look(p: Vector3) -> void:
	f.look_to(p)
	await wait(0.5)


func get_it(it: Item, aim: Vector3, from: Vector2) -> void:
	await stand(from.x, from.y, aim)
	await wait(0.3)
	await click()
	await wait(0.9)
	check("the %s is in the hands" % it.kind, f.hand().held == it, [f.hand().held, f.job, f.over])


## a click, and then it must lie where the line was. `both`: the hands stay on their own sides
func lands(it: Item, both := false) -> void:
	var line := mark().global_position if mark() else Vector3.INF
	var was := f._place
	var rolls := 0.03 if it is Food else 0.012
	check("the line is at its place", seen() and Vector2(line.x - was.origin.x, line.z - was.origin.z).length() < 0.01, [line, was.origin, mark().clear if mark() else -1.0])
	await click()
	var least := INF
	for i in 50:
		await get_tree().process_frame
		if both and c.hands.all(func(h: Hand) -> bool: return h.held == it):
			least = minf(least, own_side(c.hands[0]) + own_side(c.hands[1]))      # it may lie beside its cook, then both go there
		if i % 6 == 0 and OS.get_environment("SAY"):
			print("   ", i, " ", it.global_position, " ", it.holders.size(), " ", it.freeze, " ", it.linear_velocity)
	await wait(0.4)
	check("it lies exactly there", it.holders.is_empty() and Vector2(it.global_position.x - was.origin.x, it.global_position.z - was.origin.z).length() < rolls and off(yaw(it.global_basis), yaw(was.basis)) < (6.0 if it is Food else 2.0), [it.global_position, was.origin, yaw(it.global_basis), yaw(was.basis)])
	check("the line is gone", mark() == null or not mark().visible or f.hand().held != null)
	if both:
		check("no arm reaches across the other", least > 0.08, least)


func _board() -> void:
	for n: int in [0, 1, 6, 12, -4]:
		print(" the board, turned by ", n)
		var it := thing("board")
		await get_it(it, it.global_position + Vector3(0, 0.03, -0.20), Vector2(0.9, -1.25))
		await look(Vector3(0.9, 1.0, -0.42))
		var was := yaw(f._place.basis)
		check("the line is there before one clicks", seen())
		check("it can be turned, and that is said", f.laying.can_turn() and (main.hud._tell.any(func(w: Array) -> bool: return w[0] == "wheel") or f.done.has("wheel")), main.hud._tell)
		await wheel(n)
		if n:
			check("so many steps of 15 degrees", off(yaw(f.laying.lie), was + n * 15.0) < 1.5 or off(yaw(f._place.basis), was + n * 15.0) < 7.6, [was, yaw(f._place.basis)])
			check("the line has turned with it", off(yaw(f._place.basis), yaw(f.laying.lie)) < 7.6, [yaw(f._place.basis), yaw(f.laying.lie), f._place.origin])
			check("and isn't far from where one looks", f._place.origin.distance_to(f._spot) < 0.85, [f._place.origin, f._spot])
			check("along the sides of the counter", absf(fposmod(yaw(f._place.basis) + 7.5, 15.0) - 7.5) < 0.5, yaw(f._place.basis))
			check("it turned in the hands too", off(yaw(it.global_basis), yaw(f.laying.lie)) < 4.0, [yaw(it.global_basis), yaw(f.laying.lie)])
		await lands(it, true)
		k.tidy()
		await wait(0.7)


func _tray() -> void:
	for n: int in [0, 6, 2]:
		print(" the tray, turned by ", n)
		var it: Item = k.get_node("Trays").near(Places.on_counter("tray_2").origin)
		var at := Places.stand("cutting")
		await get_it(it, it.global_transform * Vector3(0.05, 0.01, 0), Vector2(at.x + 0.1, it.global_position.z))
		await _bare()
		var was := yaw(f._place.basis)
		check("the line is there before one clicks", seen(), [f.job, f._place_ok])
		await wheel(n)
		if n:
			check("it turned", off(yaw(f._place.basis), was + n * 15.0) < 7.6, [was, yaw(f._place.basis)])
		await lands(it)
		k.tidy()
		await wait(0.7)


## empty ground behind the counter
func _bare() -> void:
	await stand(3.0, -3.1, Vector3(3.0, 0.0, -4.0))
	await look(Vector3(3.0, 0.0, -4.0))


func _pot() -> void:
	for n: int in [0, 2, 6, -6]:
		print(" the pot, turned by ", n)
		var it := thing("pot")
		await get_it(it, it.global_position + Vector3(0.0, 0.05, -0.19), Vector2(it.global_position.x, -1.15))
		await look(Vector3(-0.9, 1.0, -0.35))
		var was := yaw(f._place.basis)
		await wheel(n)
		check("only as far as two arms can", off(yaw(f._place.basis), was + clampf(n * 15.0, -45.0, 45.0)) < 2.0, [was, yaw(f._place.basis)])
		await lands(it, true)
		k.tidy()
		await wait(0.7)


func _ground() -> void:
	for kind: String in ["basket", "board"]:
		print(" on the ground: ", kind)
		var it := thing(kind)
		await get_it(it, it.global_position + Vector3(0, 0.03, -0.20 if kind == "board" else -0.1), Vector2(it.global_position.x, -1.25))
		await _bare()
		check("the line is on the ground", seen() and mark().global_position.y < 0.25, [f.job, mark().global_position if mark() else null])
		if kind == "board":
			var was := yaw(f._place.basis)
			await wheel(4)
			check("there it turns too", off(yaw(f._place.basis), was + 60.0) < 2.0, [was, yaw(f._place.basis)])
		await lands(it)
		k.tidy()
		await wait(0.7)


## one hand: a ladle, and food has no line until it is turned
func _small() -> void:
	var at := Places.stand("cutting")
	var food: Item = k.of("carrot").filter(func(o: Item) -> bool: return o.global_position.x > 4.0 and o.holders.is_empty())[0]
	await get_it(food, food.global_position, Vector2(at.x + 0.05, food.global_position.z))
	await look(Places.on_table("cutting", 0.0, -0.1, 1.0))
	check("a carrot has no line", not seen())
	var was := yaw(f._place.basis)
	await wheel(3)
	check("until one turns it", seen() and f.laying.is_turned(), [f.job, was])
	await lands(food)
	k.tidy()
	await wait(0.7)


func _keys() -> void:
	var it := thing("board")
	await get_it(it, it.global_position + Vector3(0, 0.03, -0.20), Vector2(0.9, -1.25))
	await _bare()
	var was := yaw(f._place.basis)
	f.turning = true
	await wait(0.05)
	f.turning = false
	await wait(0.3)
	check("F once is one step", off(yaw(f.laying.lie), was + 15.0) < 2.0, [was, yaw(f.laying.lie)])
	was = yaw(f.laying.lie)
	f.turning = true
	await wait(0.34 + 0.35)
	f.turning = false
	await wait(0.2)
	var by := wrapf(yaw(f.laying.lie) - was, -180.0, 180.0)
	check("held down it goes on", by > 50.0 and by < 80.0, by)
	was = yaw(f.laying.lie)
	c.yaw += 0.6
	await wait(0.4)
	check("you look round, and it stays as you turned it", off(yaw(f.laying.lie), was) < 0.1)
	await click()
	await wait(0.9)
	await stand(0.9, -1.25, Vector3(0.9, 1.0, -0.4))
	check("empty hands turn nothing", not f.laying.is_turned() and not f.laying.can_turn())


func _button() -> void:
	var t := main.hud
	check("no button for it with empty hands", not t.can_turn())
	t.touch = true
	var it := thing("board")
	await get_it(it, it.global_position + Vector3(0, 0.03, -0.20), Vector2(0.9, -1.25))
	await _bare()
	check("the button is there", t.can_turn())
	for far: Vector2 in [t.throw_at(), t.jump_at(), t.away_at()]:
		check("  beside the others", t.turn_at().distance_to(far) > t.jump_wide() * 2.0, [t.turn_at(), far])
	check("  on the screen", Rect2(Vector2.ZERO, t.size).has_point(t.turn_at()), [t.turn_at(), t.size])
	var before: Variant = f.laying.lie
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = t.turn_at()
	e.pressed = true
	main.touch._input(e) if main.touch.has_method("_input") else main.touch._unhandled_input(e)
	await wait(0.06)
	e = e.duplicate()
	e.pressed = false
	main.touch._input(e) if main.touch.has_method("_input") else main.touch._unhandled_input(e)
	await wait(0.3)
	check("a finger on it turns it", before == null and f.laying.lie != null and not f.turning, [before, f.laying.lie])
	t.touch = false
	main.touch.used = false                                  # nobody has a mouse here that would take over again
	f.hover = true


## no line where nothing is put down
func _not_there() -> void:
	check("empty hands: no line", mark() == null or not mark().visible)
	var it := thing("board")
	await get_it(it, it.global_position + Vector3(0, 0.03, -0.20), Vector2(0.9, -1.25))
	await stand(3.0, -3.1, Vector3(3.0, 6.0, -9.0))
	c.pitch = 0.9
	await wait(0.8)
	await lands(it)                                          # a click lays it at your feet, also while you look up at the trees: so says the line


## Hassan: "when I try to place the bowl and I'm aiming above something like the cream jar, it doesn't place where I am aiming. It places the nearest place
## to the jar". What stands in the way of the look doesn't count: the line comes to the table behind it, or as near to that as there is room
func _past_things() -> void:
	for kind: String in ["bowl", "board"]:
		var it := thing(kind, 1 if kind == "bowl" else 0)
		for o in k.riders(it):                                   # food on a board goes into the bowl one looks at
			o.global_position = Vector3(8.5, 0.5, 4)
		await get_it(it, it.global_position + Vector3(0, 0.03, 0 if kind == "bowl" else -0.2), Vector2(it.global_position.x, -1.25))
		if kind == "bowl":                                       # with a free hand one would take the jug
			var knife := k.items.filter(func(o: Item) -> bool: return o.kind.contains("knife") and absf(o.global_position.z) < 0.7 and o.global_position.x > 0.0 and o.global_position.x < 1.7)[0] as Item
			await get_it(knife, knife.global_position, Vector2(knife.global_position.x, -1.25))
			f.lead = f.cook.hands.find(f.cook.hands.filter(func(h: Hand) -> bool: return h.held == it)[0])
			await wait(0.3)
		await _past(it)
		await stand(0.1, -1.25, Vector3(0.1, 1.0, 0.1))
		await look(Vector3(0.3, 1.0, 0.1))
		await lands(it)
		if f.hand().held == null:
			f.lead = 1 - f.lead
		if f.hand().held:                                        # the knife
			await stand(1.1, -1.25, Vector3(1.1, 1.0, 0.1))
			await look(Vector3(1.1, 1.0, 0.1))
			await click()
			await wait(0.9)
		k.tidy()
		await wait(0.7)


func _past(it: Item) -> void:
	var n := 0
	for o: Item in k.items.duplicate():
		if o == it or not o.holders.is_empty() or not o.kind in ["jug", "pot", "basket", "kettle", "bowl", "salt_cellar", "iron_jar"] or o.global_position.y < Kitchen.TOP - 0.05 or absf(o.global_position.z) > 0.7 or absf(o.global_position.x) > 1.7:
			continue
		var foot := o.global_position
		await stand(clampf(foot.x + 0.1, -1.5, 1.5), -1.25, foot)
		for high: float in [0.04, 0.10, 0.16, 0.22]:
			await look(Vector3(foot.x, Kitchen.TOP + high, foot.z))
			if f._hit.get("collider") != o or f.job != "put" or f.empty.to != null or it.kind == "board" and o.kind == "kettle":      # its own place is another matter, see tests/put_back.gd. And a whole board finds no room between kettle, tins and jar
				continue
			var eye := c.camera.project_ray_origin(f.at)
			var way := c.camera.project_ray_normal(f.at)
			var meant := eye + way * ((Kitchen.TOP - eye.y) / way.y)
			if absf(meant.z) > 0.5 or not f._near(meant):
				continue
			var there := f._place * it.shapes_middle()
			var by := Vector2(there.x - meant.x, there.z - meant.z).length()
			var was := f._place.origin
			f._spot = meant                                      # as if the one in the way wasn't there
			f._place_for = Vector3.INF
			f._find_place(true)
			var free := Vector2(f._place.origin.x - was.x, f._place.origin.z - was.z).length()
			if OS.get_environment("SAY"):
				print("   %s past %s %d, %.2f high: meant %s, lies %.2f from it, %.2f from the best place" % [it.kind, o.kind, o.id, high, Vector2(meant.x, meant.z), by, free])
			n += 1                                               # a pot and a kettle stand on a fire, and that is what one looks at behind them
			check("the %s goes where one looks past the %s" % [it.kind, o.kind], free < (0.12 if o.kind in ["pot", "kettle"] else 0.02), [high, meant, there])
	check("there was something to look past", n > 4, n)
