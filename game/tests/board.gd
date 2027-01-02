extends Node
## A full cutting board: several foods at once, and one from a whole carrot to the finest chop.   godot --headless --fixed-fps 60 res://tests/board.tscn -- [_which ..]
## Nothing may leave the board, and nothing may move unless a hand, a knife or a falling slice touches it.

var main := Main.new()
var k: Kitchen
var f: FlatHands
var board: Item
var bad := 0
var good := 0
var mine: Array[int] = []                  # the roots of what this check laid there
var _was := {}                             # number -> where it was a frame ago
var _born := {}
var alone := {}                            # number -> how far it has moved by itself, metres
var _watch := false
var say := false
var _watch_arms := true
var _arms := {}                 # job and hand -> [wrist, reaching round, cm in the wood, .., where that was]
var _sunk := {}                 # number -> how deep a piece was in the wood, or below it, metres
var _gone := {}
const BONES := ["bone", "chicken_bone", "pomegranate_rind"]      # not for this knife, and what is bigger than a board


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	await wait(0.8)
	say = OS.has_environment("SAY")
	for it: Item in k.items.duplicate():
		if it.kind == "board" and (board == null or it.id < board.id):
			board = it
	var only := OS.get_cmdline_user_args()
	for t: Callable in [_four, _four_back, _to_dust, _quick, _full, _at_the_edge, _loose_ends, _by_finger, _eaten, _each]:
		if only and String(t.get_method()) not in only:
			continue
		clear()
		await wait(0.3)
		print("-- ", t.get_method())
		if say:
			print("   there: ", k.items.filter(func(o: Item) -> bool: return o is Food and on(o, 0.2)).map(func(o: Food) -> Array: return [o.id, o.kind, o.global_position]))
		await t.call()
		check("nothing sinks into the wood or under it", _sunk.is_empty(), _sunk)
		_sunk.clear()
		for w in _arms:
			print("   ARM %-22s wrist %3.0f  round %3.0f  %4.1f cm in the wood  at %.2v" % [w, _arms[w][0], _arms[w][1], _arms[w][2], _arms[w][5]])
		check("no wrist bends too far, no arm reaches round or lies in the wood", _arms.values().all(func(w: Array) -> bool: return w[0] <= 70.0 and w[1] <= 110.0 and w[2] < 1.5))
		_arms.clear()
		f.grip = false
		await wait(0.5)
		if f.hand().held:
			k.release(f.hand())
		await wait(0.3)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func clear() -> void:
	_watch = false
	for it: Item in k.items.duplicate():
		if it is Food and it.root in mine:
			k.vanish(it)
		elif it is Food and on(it, 0.05):                         # what lies there every morning would only come back
			it.global_position += Vector3(0, 0, 9)
			it.home = it.global_transform
	mine.clear()
	alone.clear()
	_was.clear()
	_born.clear()
	_jumps.clear()
	_far.clear()
	_rest.clear()
	_deep.clear()
	k.tidy()
	k.my_cook().place = Vector2(0.9, -1.25)
	k.my_cook().yaw = k.my_cook().table_yaw()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


## x to the right as the cook sees it, z away from the cook, from the middle of the board
func there(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(board.global_position.x - x, board.global_position.y + 0.036 + y, board.global_position.z + z)


func put(kind: String, x: float, z: float, yaw: float) -> Food:
	var it := k.make(kind, k.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), there(x, z, 0.036))) as Food
	it.home = it.global_transform
	mine.append(it.root)
	return it


func on(it: Item, more := 0.0) -> bool:
	var q := board.global_transform.affine_inverse() * it.global_position
	return absf(q.x) < board.card.tray.x + more and absf(q.z) < board.card.tray.z + more and q.y > 0.0 and q.y < 0.25


func all() -> Array:
	return k.items.filter(func(o: Item) -> bool: return o is Food and o.root in mine)


## how far the outermost point of anything is beyond the edge of the board, metres
func beyond() -> float:
	var most := -INF
	for o: Food in all():
		if o.inside or o.holders:
			continue
		for q: Vector3 in o._pts:
			var p := board.global_transform.affine_inverse() * (o.global_transform * q)
			most = maxf(most, maxf(absf(p.x) - board.card.tray.x, absf(p.z) - board.card.tray.z))
	return most


## and how far the middle of a piece is: a slice may look over the edge, but not lie beside the board
func outside() -> float:
	var most := -INF
	for o: Food in all():
		if o.inside or o.holders:
			continue
		var p := board.global_transform.affine_inverse() * (o.global_transform * o.heart())
		most = maxf(most, maxf(absf(p.x) - board.card.tray.x, absf(p.z) - board.card.tray.z))
	return most


## the patch all of it lies on: as wide and as deep as the cook sees it, and how high
func patch() -> Vector3:
	var a := AABB()
	for o: Food in all():
		for q: Vector3 in o._pts:
			var p := o.global_transform * q
			a = a.expand(p) if a.size != Vector3.ZERO else AABB(p, Vector3.ONE * 0.0001)
	return Vector3(a.size.x, a.end.y - board.global_position.y - 0.035, a.size.z)


## how far the wrists bend, how far a hand reaches round the far side and how deep an arm is in the wood, as in tests/hands_sheet.gd: per job the worst
func _look_at_arms(dt: float) -> void:
	var c := k.my_cook() if k else null
	if c == null or not _watch_arms or f._job == null or f.state != FlatHands.WORK:
		return
	var what: String = f._job.get_script().resource_path.get_file().get_basename()
	for h: Hand in c.hands:
		if h.held == null and h.mood in ["rest", "reach"]:
			continue
		var w: Array = _arms.get_or_add(what + (" right" if h == f.hand() else " left"), [0.0, 0.0, 0.0, 0.0, 0.0, Vector3.ZERO])
		var bend := rad_to_deg(h.shown.basis.z.angle_to(c.facing() * h._go))
		var over := rad_to_deg(h.shown.basis.z.angle_to(c.shoulder(h.side) - h.shown * Hand.WRIST))
		w[3] = w[3] + dt if bend > 70.0 else 0.0
		w[4] = w[4] + dt if over > 110.0 else 0.0
		if say and bend > 72.0:
			print("   BEND %s %s %.0f round %.0f hand %.2v arm %.2v wrist %.2v from the head %.2v low %.2f tight %s dodge %.2v" % [what, "right" if h == f.hand() else "left", bend, over, board.to_local(h.shown.origin), c.facing() * h._go, h.shown.basis.z, c.facing().inverse() * (h.shown.origin - c.head), h._low, h._tight, h._dodge])
		if (bend <= 70.0 or w[3] > 0.3) and bend > w[0]:
			w[0] = bend
			w[5] = board.to_local(h.shown.origin)
		if over <= 110.0 or w[4] > 0.12:
			w[1] = maxf(w[1], over)
		w[2] = maxf(w[2], HandShots.sunk(h, k) * 100.0)


func _process(dt: float) -> void:
	_look_at_arms(dt)
	if not _watch:
		return
	var hands: Array[Vector3] = []
	for h: Hand in k.my_cook().hands:
		hands.append(h.aim.origin)
		hands.append(h.aim * Vector3(0, -0.03, -0.09))
		if h.held:
			for z: float in [-0.06, -0.10, -0.14, -0.18, -0.22, -0.26]:
				hands.append(h.held.global_transform * Vector3(0, 0, z))
	for o: Food in all():
		if not _born.has(o.id):
			_born[o.id] = Engine.get_process_frames()
		var c := o.global_transform * o.heart()
		if o.holders.is_empty() and o.inside == null:
			var q := board.global_transform.affine_inverse() * c
			var wood: float = board.card.tray.y if absf(q.x) < board.card.tray.x - 0.003 and absf(q.z) < board.card.tray.z - 0.003 else 0.0
			var deep := maxf(wood - q.y, wood - 0.008 - (o.low() - board.global_position.y) if wood > 0.0 and absf(q.x) + o.reach() < board.card.tray.x else 0.0)
			_deep[o.id] = _deep.get(o.id, 0.0) + dt if deep > 0.001 and q.y > -0.6 and (o.cuts > 0 or o.root != o.id) and (wood > 0.0 or k.table_gap(Vector2(c.x, c.z)) < -0.01) else 0.0
			if _deep[o.id] > 0.3 and deep > _sunk.get(o.id, 0.0):      # what was cut while it lay in there has a moment to come up
				if say and not _sunk.has(o.id):
					print("   SUNK %d %s %.0f ml heart %s low %.3f frozen %s lies %s v %s by %s %s" % [o.id, o.kind, o.volume() * 1e6, q, o.low() - board.global_position.y, o.freeze, o.lies, o.linear_velocity, f._job.get_script().resource_path.get_file() if f._job else "-", f._job.get("_doing") if f._job else ""])
				_sunk[o.id] = deep
		if f._job and "_doing" in f._job and f._job._doing == 0:            # both hands push all of them together
			_rest.erase(o.id)
		elif _was.has(o.id) and _was[o.id][1] == o.cuts + o.ops.size() and Engine.get_process_frames() - _born[o.id] > 45:
			var by: float = (_was[o.id][0] as Vector3).distance_to(c)
			if by > 0.0004:
				var near := INF
				for p in hands:
					near = minf(near, Vector2(p.x - c.x, p.z - c.z).length() - o.reach())
				if near <= 0.05:
					_rest.erase(o.id)
				else:
					alone[o.id] = maxf(alone.get(o.id, 0.0), c.distance_to(_rest.get_or_add(o.id, _was[o.id][0])))
					if say and alone[o.id] > 0.05 and not _far.has(o.id):
						_far[o.id] = true
						print("   FAR %d %s %.0f ml from %s to %s v %s job %s %s frozen %s lies %s" % [o.id, o.kind, o.volume() * 1e6, _rest[o.id] - board.global_position, c - board.global_position, o.linear_velocity, f._job.get_script().resource_path.get_file() if f._job else "-", f._job.get("_doing") if f._job else "", o.freeze, o.lies])
					if o.volume() > 2e-6 and by > 0.010 + o.linear_velocity.length() * 2.0 * get_process_delta_time():
						_jumps[o.id] = maxf(by, _jumps.get(o.id, 0.0))
						if say:
							print("   JUMP %d %.0f ml %s to %s by %s %s frozen %s lies %s v %s carrier %s" % [o.id, o.volume() * 1e6, _was[o.id][0] - board.global_position, c - board.global_position, f._job.get_script().resource_path.get_file() if f._job else "-", f._job.get("_doing") if f._job else "", o.freeze, o.lies, o.linear_velocity, o.carrier])
					if say and by > 0.0015:
						print("   ALONE %d %s %.0f ml by %.4f job %s %s v %s w %s %s lies %s" % [o.id, o.kind, o.volume() * 1e6, by, f._job.get_script().resource_path.get_file() if f._job else "-", f._job.get("_doing") if f._job else "", o.linear_velocity, o.angular_velocity.length(), "frozen" if o.freeze else "free", o.lies])
		if _was.get(o.id, [c, -1])[1] != o.cuts + o.ops.size():
			_rest.erase(o.id)
		_was[o.id] = [c, o.cuts + o.ops.size()]
		if say and not _gone.has(o.id) and not on(o, 0.02) and o.inside == null and o.holders.is_empty():
			_gone[o.id] = true
			print("   OFF %d %s %s by %s doing %s state %s lies %s v %s frozen %s at %s" % [o.id, o.kind, o.volume() * 1e6, f._job.get_script().resource_path.get_file() if f._job else "-", f._job.get("_doing") if f._job else "", f._job.get("_state") if f._job else "", o.lies, o.linear_velocity, o.freeze, c - board.global_position])


var _deep := {}                     # number -> seconds it has been in the wood
var _rest := {}                     # number -> where it was when the hands left it
var _far := {}
var _jumps := {}                    # number -> metres in one picture, far more than it was going

func by_itself() -> float:
	return alone.values().max() if alone else 0.0


func look(p: Vector3) -> void:
	for i in 14:
		f.look_to(p)
		await get_tree().process_frame


## the button is down and the hand goes this far, in heights of the picture. To the right is +
func swipe(far: float, secs: float, away := 0.0) -> void:
	var t := 0.0
	while t < secs:
		var dt := get_process_delta_time()
		f.drag += Vector2(far, -away) * dt / secs
		t += dt
		await get_tree().process_frame
		if say and Engine.get_process_frames() % 12 == 0:
			print("   %s over %s held %s at %s | %.2f beyond %.3f patch %s alone %.3f n %d" % [f._job.get_script().resource_path.get_file() if f._job else "-", f.over.kind if f.over else "-", f.hand().held.kind if f.hand().held else "-", f.hand().aim.origin, t, beyond(), patch(), by_itself(), all().size()])


func uncut() -> Array:
	return all().filter(func(o: Food) -> bool: return o.root == o.id and o.cuts == 0).map(func(o: Food) -> String: return o.kind)


func thickest() -> float:
	return all().reduce(func(m: float, o: Food) -> float: return maxf(m, o.thin() if o.ops.size() < 2 else 0.0), 0.0)


func lay_four() -> void:
	put("carrot", 0.10, -0.08, 75)
	put("carrot", 0.12, 0.00, 95)
	put("onion", -0.03, 0.07, 20)
	put("meat", -0.13, -0.03, 10)
	await wait(1.2)


## two carrots, an onion and a piece of meat. One press, one way over the board
func _four() -> void:
	await lay_four()
	check("they lie on the board", beyond() < 0.03, beyond())
	_watch = true
	await look(there(0.20, -0.04))
	f.grip = true
	await wait(0.7)
	await swipe(-1.15, 4.5)
	await wait(0.5)
	f.grip = false
	await wait(1.2)
	check("one press cuts all four of them", uncut().is_empty(), uncut())
	check("and nothing is off the board", outside() < 0.0 and beyond() < 0.06, "%.3f %.3f" % [outside(), beyond()])
	check("nothing moves by itself", by_itself() < 0.05, "%.3f" % by_itself())


func _four_back() -> void:
	await lay_four()
	_watch = true
	await look(there(-0.19, -0.03))
	f.grip = true
	await wait(0.7)
	await swipe(1.15, 4.5)
	await wait(0.5)
	check("from the other side as well", uncut().is_empty(), uncut())
	await swipe(-0.9, 2.0)
	await swipe(0.9, 2.0)
	f.grip = false
	await wait(1.2)
	check("nothing is off the board", outside() < 0.0 and beyond() < 0.06, "%.3f %.3f" % [outside(), beyond()])
	check("nothing moves by itself", by_itself() < 0.05, "%.3f" % by_itself())


## one carrot, whole, slices, sticks, cubes, as fine as it gets
func _to_dust() -> void:
	put("carrot", 0.02, 0.0, 85)
	await wait(1.0)
	_watch = true
	await look(there(0.10, 0.0))
	f.grip = true
	await wait(0.7)
	await swipe(-0.8, 2.6)
	var first := patch()
	for i in 10:
		await swipe(0.5 if i % 2 == 0 else -0.5, 0.9)
	f.grip = false
	await wait(0.2)
	var last := patch()
	await wait(1.5)
	check("fine chopped it lies on a smaller patch than in slices", maxf(last.x, last.z) < maxf(first.x, first.z) and maxf(last.x, last.z) < 0.16, "%s %s" % [first, last])
	check("as a heap and not as a tower", last.y < 0.058 and last.y > 0.012, last.y)
	check("let go, and it stays as it is", (patch() - last).length() < 0.012, "%s" % patch())
	check("nothing is off the board", beyond() < 0.0, "%.3f" % beyond())
	check("nothing moves by itself", by_itself() < 0.05, "%.3f" % by_itself())


## the same with quick strokes to and fro, as one does who is in a hurry
func _quick() -> void:
	put("carrot", 0.02, 0.0, 85)
	put("carrot", 0.03, 0.06, 95)
	await wait(1.0)
	_watch = true
	await look(there(0.10, 0.0))
	f.grip = true
	await wait(0.6)
	for i in 44:
		await swipe(-0.6 if i % 2 == 0 else 0.6, 0.45)
	f.grip = false
	await wait(1.5)
	check("both are cut", uncut().is_empty(), uncut())
	check("small", thickest() < 0.03, "%.3f" % thickest())
	if say:
		for o: Food in all():
			print("   %d%s %.0f ml thin %.3f ops %d cuts %d lies %s at %.3f %.3f" % [o.id, "*" if o.root == o.id else "", o.volume() * 1e6, o.thin(), o.ops.size(), o.cuts, o.lies, o.global_position.x - board.global_position.x, o.global_position.z - board.global_position.z])
	check("nothing is off the board", beyond() < 0.0, "%.3f" % beyond())
	check("nothing moves by itself", by_itself() < 0.05, "%.3f" % by_itself())
	print("   patch ", patch(), " pieces ", all().size())


## as much as fits on there, chopped fine together
func _full() -> void:
	await lay_four()
	put("onion", -0.16, 0.10, 0)
	put("mushroom", -0.03, -0.10, 0)
	put("mushroom", 0.04, 0.09, 0)
	await wait(1.0)
	_watch = true
	await look(there(0.19, -0.02))
	f.grip = true
	await wait(0.7)
	await swipe(-1.2, 5.0)
	check("one way over the board cuts most of them", uncut().size() <= 2, uncut())
	for i in 16:
		await swipe(1.0 if i % 2 == 0 else -1.0, 1.6)
	f.grip = false
	await wait(1.5)
	var left := all().filter(func(o: Food) -> bool: return o.root == o.id and o.cuts == 0 and absf((o.global_transform * o.heart()).z - there(0.0, -0.02).z) < 0.10)      # the blade never was over what lies further back
	check("and the next ones the rest", left.is_empty(), uncut())
	check("nothing is off the board", outside() < 0.0 and beyond() < 0.06, "%.3f %.3f" % [outside(), beyond()])
	check("nothing moves by itself", by_itself() < 0.05, "%.3f" % by_itself())      # a slice that leans on the next one tips over when that is gone
	check("nothing jumps", _jumps.is_empty(), _jumps)
	print("   patch ", patch(), " pieces ", all().size(), " uncut ", uncut())


## it lies half over the edge: your hand draws it onto the wood first
func _at_the_edge() -> void:
	put("carrot", 0.20, 0.02, 85)
	await wait(1.0)
	_watch = true
	await look(there(0.235, 0.02))
	f.grip = true
	await wait(0.9)
	await swipe(-0.9, 2.6)
	f.grip = false
	await wait(1.2)
	check("cut", all().size() > 5, all().size())
	check("nothing is off the board", beyond() < 0.01, "%.3f" % beyond())


## pieces that lie about all over the board are brought together and chopped as one
func _loose_ends() -> void:
	put("carrot", 0.02, 0.05, 85)
	put("onion", -0.10, -0.06, 0)
	await wait(1.0)
	await look(there(0.11, 0.05))
	f.grip = true
	await wait(0.6)
	await swipe(-1.0, 3.5)
	_watch = true
	for i in 16:
		await swipe(0.8 if i % 2 == 0 else -0.8, 1.2)
	f.grip = false
	await wait(1.5)
	var p := patch()
	for kind: String in ["carrot", "onion"]:
		var rough := 0.0                                         # so much of it has hardly been cut
		var sum := 0.0
		for o: Food in all():
			if o.kind == kind:
				sum += o.volume()
				rough += o.volume() if o.ops.size() < 2 else 0.0
		check("the %s is chopped, one heap after the other" % kind, rough < 0.35 * sum, "%.2f of it is rough, %s" % [rough / sum, p])
	check("nothing is off the board", beyond() < 0.0, "%.3f" % beyond())


## Somebody eats it while you cut it, chop it, sweep it up or lay it ready. Look for SCRIPT ERROR in what this prints: on a phone that is a crash
func _eaten() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var went := 0
	var laid := 0
	for i in 16:                                                 # you let go while the left hand is laying the next one ready, and that is eaten
		clear()
		put("carrot", 0.11, -0.04, 88)
		put("carrot", 0.00, 0.02, 5)
		put("carrot", -0.10, -0.02, 20)
		await wait(0.8)
		await look(there(0.18, -0.04))
		f.grip = true
		await swipe(-0.10, 0.15 + i * 0.06)
		f.grip = false
		await wait(0.1)
		for o: Variant in [f._job.get("_lay").get("food") if f._job and "_lay" in f._job else null]:
			if is_instance_valid(o) and o != f.hand().held:
				k.vanish(o)
				went += 1
				laid += 1
				await wait(0.1)
	check("some of them in the left hand", laid >= 3, laid)
	for i in 12:
		clear()
		await lay_four()
		await look(there(0.20, -0.04))
		f.grip = true
		await wait(0.1)
		for n in 26:
			await swipe(-0.06 if n < 18 or i % 3 == 0 else 0.10 if n < 22 else -0.10, rng.randf_range(0.03, 0.20))
			if n % 2 == 0:
				continue
			var mine := all().filter(func(o: Variant) -> bool: return is_instance_valid(o) and o is Food)
			var near: Variant = f._job.help() if f._job and n % 4 == 1 else null
			var o: Variant = near if near in mine else mine[rng.randi() % mine.size()] if mine else null
			if o:
				k.vanish(o)
				went += 1
			if n == 15:                                           # let go and press again
				f.grip = false
				await wait(0.1)
				f.grip = true
		f.grip = false
		await wait(0.4)
	check("foods may vanish at any moment", went > 50, went)


func _finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	main.touch._unhandled_input(e)


func _by_finger() -> void:
	await lay_four()
	_watch = true
	await look(there(0.05, 0.0))
	var at: Vector2 = k.my_cook().camera.unproject_position(there(0.19, -0.03)) / Vector2(main.view.view.size) * main.view.size
	_finger(at, true)
	await wait(0.9)
	var t := 0.0
	while t < 4.5:
		var dt := get_process_delta_time()
		var e := InputEventScreenDrag.new()
		e.relative = Vector2(-0.75 * main.view.size.y * dt / 4.5, 0)
		at += e.relative
		e.position = at
		main.touch._unhandled_input(e)
		t += dt
		await get_tree().process_frame
	await wait(0.5)
	_finger(at, false)
	await wait(1.2)
	check("one finger, one way over the board cuts all four", uncut().is_empty(), uncut())
	check("nothing is off the board", outside() < 0.0 and beyond() < 0.06, "%.3f %.3f" % [outside(), beyond()])


## every food the kitchen knife cuts, alone: one way over it, then to and fro. KIND=onion,potato only these
func _each() -> void:
	var some := OS.get_environment("KIND").split(",", false)
	for kind: String in Foods.ALL:
		var t: Dictionary = Foods.ALL[kind]
		if some and kind not in some or not some and (t.get("never") or kind in BONES or kind.contains("_ribs")):
			continue
		clear()
		_sunk.clear()
		await wait(0.2)
		var it := put(kind, 0.0, 0.0, 85)
		await wait(0.9)
		if not k.get_node("Cuts") or not f.jobs.any(func(j: HandJob) -> bool: return j.has_method("go_on") and j.has_method("takes") and j.takes(it)):
			print("   %s: nothing for this knife" % kind)
			continue
		_watch = true
		var half := absf(it.span(Vector3.RIGHT).y - it.span(Vector3.RIGHT).x) * 0.5
		await look(there(half * 0.6, 0.0))
		f.grip = true
		await wait(0.7)
		await swipe(-maxf(0.4, half * 7.0), 2.6)
		await wait(0.3)
		var slices := all().size()
		var ends := outside()
		var title: String = f._job.get_script().resource_path.get_file() if f._job else "-"
		for i in (int(OS.get_environment("TIMES")) if OS.has_environment("TIMES") else 6):
			await swipe(0.5 if i % 2 == 0 else -0.5, 1.0)
		f.grip = false
		await wait(1.0)
		var chips := all().reduce(func(n: int, o: Food) -> int: return n + (o.dice.chips.size() if o.dice else 1), 0) as int
		var rough: float = all().reduce(func(sum: float, o: Food) -> float: return sum + (o.volume() if o.volume() > 40e-6 and o.ops.size() < 2 else 0.0), 0.0) / maxf(1e-9, all().reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0))
		if say:
			for o: Food in all():
				if o.volume() > 40e-6 and o.ops.size() < 2:
					print("   rough %d%s %.0f ml thin %.3f ops %d cuts %d slice %s at %.2f %.2f low %.3f" % [o.id, "*" if o.root == o.id else "", o.volume() * 1e6, o.thin(), o.ops.size(), o.cuts, k.get_node("Cuts").heap.slice(o), o.global_position.x - board.global_position.x, o.global_position.z - board.global_position.z, o.low() - board.global_position.y])
		var long: bool = half > board.card.tray.z                    # a fish longer than the board looks over both ends
		check(kind, slices > 2 and outside() < (0.05 if long else 0.0) and beyond() < (0.15 if long else 0.04) and by_itself() < 0.08 and _jumps.is_empty() and _sunk.is_empty(), "%s: %d slices of %.0f ml %.0f mm wide, %d pieces after that, %.2f of it rough, over the edge %.3f %.3f %.3f, by itself %.3f, sunk %s, patch %s" % [title, slices, it.volume() * 1e6, half * 2000.0, chips, rough, ends, outside(), beyond(), by_itself(), _sunk, patch()])
