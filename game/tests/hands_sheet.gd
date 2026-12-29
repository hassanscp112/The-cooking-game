extends "res://tests/play.gd"
## Takes every tool there is into the hand and makes pictures of it: carried, and in the middle of every motion it finds something for.
##   godot res://tests/hands_sheet.tscn -- OUT_DIR                  every tool with a handle
##   godot res://tests/hands_sheet.tscn -- OUT_DIR ladle fan        only these
##   godot res://tests/hands_sheet.tscn -- OUT_DIR all              also bowls, food and whatever else one can hold
##   ... left                                                      carried in the left hand
##   ... walk                                                      while you run with it, and while you set it down for a traveler
##   godot res://tests/hands_sheet.tscn -- check ...                no pictures, but every frame is looked at: how far the wrist bends, whether an
##                                                                 arm goes through a table, whether the hand jumps. The game ends with the number of faults
##   ... eat                                                       food, or a bowl or plate with something in it, on its way to the mouth
##   ... trace                                                     with `check`: also where the hand is whenever a wrist bends too far
## tests/hands_sheet.sh puts them together on sheets, with their names.

## what has to lie ready for a tool that finds nothing to do otherwise: [what, on what]
const NEEDS := {smasher = ["patty", "iron_plate"]}
const TRY := 1.05                # metres it stands away from what it tries

const LEANS_ON := {knead = 85.0}      # both palms flat on the dough and the arms straight above them: there it bends as far as a wrist does
const BENDS := 70.0              # degrees a wrist may bend. The sleeve follows for 66
const DEEP := 0.012              # metres of a sleeve that may touch a table
const ROUND := 110.0             # degrees a hand may be turned away from the way to its shoulder: further round, it takes hold of a thing from its far side
const JUMP := 1200.0             # degrees a second that one frame turns the hand further than the frames beside it

var check := false
var _behind := -Kitchen.TABLE.y - 0.38      # z where the cook stands to work at the counter
var bare := false                   # look at the wrists of empty hands too, while they do something
# further round in these, and it looks right in large pictures: the arm goes out to the side there, or up to your own mouth
const SEEN := {feed = 135.0, throw_out = 120.0, grain_turn = 130.0, dip_out = 122.0, taste_spoon = 132.0}
const OPEN := {barrow = Vector2(-3.0, 8.0)}      # longer than the way behind the counter: looked at where there is room to turn round with it
var trace := false
var _home: Variant = null         # where it was before it was taken
var _now := ""                    # what is being looked at
var _worst := {}                  # hand -> [wrist, deep, jump]
var _before := {}
var _item_was := {}
var _faults := 0


func _process(dt: float) -> void:
	super(dt)
	if _now == "" or main == null or main.kitchen.my_cook() == null:
		return
	var c := main.kitchen.my_cook()
	for h in c.hands:
		var w: Array = _worst.get_or_add(h, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
		var q: Quaternion = (c.facing().inverse() * h.shown.basis).get_rotation_quaternion()
		if _before.has(h):
			var fast := rad_to_deg(q.angle_to(_before[h])) / maxf(dt, 0.001)
			w[2] = maxf(w[2], w[4] - maxf(w[5], fast))
			if trace and fast > JUMP:
				var i: Basis = c.facing().inverse() * h.held.drawn().basis if h.held else Basis()
				print("TRACE %s %s: turns %.0f deg/s, what it holds %.0f, state %d %s at %.2f of %.2f, on it for %.2f s, regrip %.2f" % [_now, h.name, fast, rad_to_deg(i.get_rotation_quaternion().angle_to(_item_was.get(h, i.get_rotation_quaternion()))) / maxf(dt, 0.001), main.kitchen.flat.state if main.kitchen.flat else -1, main.kitchen.flat.job if main.kitchen.flat else "", main.kitchen.flat._t if main.kitchen.flat else 0.0, main.kitchen.flat._long if main.kitchen.flat else 0.0, h._t, h._grab])
			if h.held:
				_item_was[h] = (c.facing().inverse() * h.held.drawn().basis).get_rotation_quaternion()
			w[5] = w[4]
			w[4] = fast
		_before[h] = q
		w[1] = maxf(w[1], HandShots.sunk(h, main.kitchen))
		var bend := rad_to_deg(h.shown.basis.z.angle_to(c.facing() * h._go)) if h.held or bare and f_works() else 0.0
		w[3] = w[3] + dt if bend > BENDS else 0.0
		if trace and bend > BENDS:
			print("TRACE %s %s: %.0f deg, hand %.2v from the head, held at %.2v, wrist %.2v, forearm %.2v" % [_now, h.name, bend, c.facing().inverse() * (h.shown.origin - c.head), h.held.drawn().affine_inverse() * h.shown.origin if h.held else Vector3.ZERO, c.facing().inverse() * h.shown.basis.z, h._go])
		var over := rad_to_deg(h.shown.basis.z.angle_to(c.shoulder(h.side) - h.shown * Hand.WRIST)) if (h.held or h.mood not in ["rest", "reach"]) and h.shown.origin.distance_to(c.head) > 0.34 and (c.facing().inverse() * (h.shown.origin - c.head)).z < 0.0 else 0.0        # how it reaches: tests/taking.gd. At the mouth the elbow is in front, and a long pole drawn back past the hip has it behind
		var most: float = SEEN.get(_now.get_slice(" ", 1), ROUND)
		w[6] = w[6] + dt if over > most else 0.0
		if over <= most or w[6] > 0.12:
			w[7] = maxf(w[7], over)
		if trace and over > most:
			print("TRACE %s %s with %s: %.0f deg round, hand %.2v from the head, held at %.2v, wrist %.2v, forearm %.2v, %s" % [_now, h.name, h.held.kind if h.held else "nothing", over, c.facing().inverse() * (h.shown.origin - c.head), h.held.drawn().affine_inverse() * h.shown.origin if h.held else Vector3.ZERO, c.facing().inverse() * h.shown.basis.z, h._go, h.mood])
		if w[3] > 0.3 or bend <= BENDS:                             # it may on the way from one hold to another, that takes 0.28 s
			w[0] = maxf(w[0], bend)


func f_works() -> bool:
	return main.kitchen.flat != null and main.kitchen.flat._job != null and main.kitchen.flat.state == FlatHands.WORK


func _begin(what: String) -> void:
	_now = what
	_worst.clear()
	_before.clear()


func _done() -> void:
	var most: float = SEEN.get(_now.get_slice(" ", 1), ROUND)
	for h: Hand in _worst:
		var w: Array = _worst[h]
		var bad := []
		if w[0] > LEANS_ON.get(_now, BENDS):
			bad.append("the wrist bends %.0f degrees" % w[0])
		if w[1] > DEEP:
			bad.append("the arm is %.1f cm in the table" % (w[1] * 100.0))
		if w[7] > most:
			bad.append("the hand reaches round, %.0f degrees" % w[7])
		if w[2] > JUMP:
			bad.append("the hand jumps, %.0f degrees a second" % w[2])
		if bad:
			_faults += 1
			print("FAULT %s, %s hand: %s" % [_now, h.name, ", ".join(bad)])
	print("WORST %-28s %s" % [_now, " | ".join(_worst.keys().map(func(h: Hand) -> String: return "%s %3.0f deg %4.1f cm %5.0f deg/s %3.0f round" % [h.name, _worst[h][0], _worst[h][1] * 100.0, _worst[h][2], _worst[h][7]]))])
	_now = ""


## held in the left hand, just as the right one would, seen in a mirror
func _left(k: String) -> void:
	await _stand(Vector2(0.0, _behind), PI, -0.62)
	if not await _hold(k):
		return
	var c := main.kitchen.my_cook()
	var f := main.kitchen.flat
	var it := f.hand().held
	var eye := c.global_frame()
	var at := eye.affine_inverse() * it.global_transform
	var flip := Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK)
	at = Transform3D(flip * at.basis * flip, flip * at.origin)
	f._let_go_left()
	main.kitchen.release(f.hand())
	main.kitchen.flat = null                                       # nobody else moves the hands now
	var h := c.hands[1]
	var g := it.easy_grip(-1.0, Vector3(-it.wide(), 0.05, 0), (eye * at).basis.inverse() * Vector3(0, 0.3, -1).normalized(), eye * at)
	h.aim = eye * at * g
	main.kitchen._hold(main.kitchen.me(), 1, it.id, g)
	for i in 50:
		h.aim = eye * at * h.grip
		h.squeeze = 1.0
		await get_tree().process_frame
	if not check:
		await HandShots.take(main, out.path_join("%s-left.png" % k), ["eyes", "left", "right"], 1)
	_say(k, "left")
	main.kitchen.release(h)
	main.kitchen.flat = f
	main.kitchen.vanish(it)


## running with it, looking somebody in the face with it, and setting it down on the fire's side of the counter
func _walk(k: String) -> void:
	await _stand(Vector2(2.2, 1.9), PI * 0.5, -0.30)
	_begin(k + " running")
	if not await _hold(k):
		return
	var f := main.kitchen.flat
	f.walk = Vector2(0, -1)
	await get_tree().create_timer(0.55).timeout
	if not check:
		await HandShots.take(main, out.path_join("%s-running.png" % k))
	await get_tree().create_timer(0.3).timeout
	f.walk = Vector2.ZERO
	await get_tree().create_timer(0.5).timeout
	_done()
	await _stand(Vector2(0.35, 1.45), 0.0, 0.0)
	_begin(k + " shown to somebody")
	await get_tree().create_timer(0.4).timeout
	if not check:
		await HandShots.take(main, out.path_join("%s-shown.png" % k))
	_done()
	_begin(k + " served")
	f.look_to(Vector3(0.30, main.kitchen.top_at(Vector2(0.30, 0.36)), 0.36))
	for i in 20:
		await get_tree().process_frame
	f.grip = true
	await get_tree().create_timer(0.10).timeout
	if not check:
		await HandShots.take(main, out.path_join("%s-served.png" % k))
	await get_tree().create_timer(0.05).timeout
	f.grip = false
	await get_tree().create_timer(0.6).timeout
	_done()
	await _away()


## up from the table with it, and bite after bite. See yum/yum.gd
func _eat(k: String) -> void:
	await _stand(Vector2(0.6, 2.2), 0.0, -0.1)
	var f := main.kitchen.flat
	if not await _hold(k):
		return
	var it := f.hand().held
	if it.card.solid[0].has("wall") and k != "flat_plate":
		main.kitchen.get_node("Liquids").brews[it.id] = Brew.new({"water": 60.0 if k == "glass" else 150.0, "~salt": 1.5}, 55.0)
	elif it.card.has("tray") or it.card.solid[0].has("wall"):
		var on: Array[Item] = []
		for i in 5:
			var o := main.kitchen.make("falafel", main.kitchen.new_id(), it.global_transform * Transform3D(Basis(), Vector3(0.04 * cos(i * 1.256), 0.02, 0.04 * sin(i * 1.256))))
			o.set_boss(main.kitchen.me())
			on.append(o)
		it.fill(on)
	await get_tree().create_timer(0.6).timeout
	if f.job != "eat":
		print("HANDS %s can't be eaten: %s" % [k, f.job])
	_begin(k + " eaten")
	f.grip = true
	for i in 4:
		await get_tree().create_timer([0.28, 0.25, 0.3, 0.3][i]).timeout
		if not check:
			await HandShots.take(main, out.path_join("%s-eat%d.png" % [k, i]))
	if check:
		await get_tree().create_timer(1.6).timeout
	f.grip = false
	await get_tree().create_timer(0.8).timeout
	_done()
	await _away()


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	check = out == "check"
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	await get_tree().create_timer(1.0).timeout
	var kinds := Array(a.slice(1))
	var left := "left" in kinds
	kinds.erase("left")
	var walk := "walk" in kinds
	kinds.erase("walk")
	var eat := "eat" in kinds
	kinds.erase("eat")
	trace = "trace" in kinds
	kinds.erase("trace")
	print("TOOLS ", " ".join(Cards.all.keys().filter(func(k: String) -> bool: return not Cards.all[k].get("food", false) and Cards.all[k].has("grips") and not Cards.all[k].has("hangs"))))
	var every := kinds == ["all"]
	if kinds.is_empty() or every:
		kinds = Cards.all.keys().filter(func(k: String) -> bool: return every or _tool(Cards.all[k]))
	for k: String in kinds:
		if Cards.all[k].has("hangs") or not Cards.all[k].has("grips"):
			continue
		if left:
			await _left(k)
		elif walk:
			await _walk(k)
		elif eat:
			await _eat(k)
		else:
			await _sheet(k)
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _tool(card: Dictionary) -> bool:
	return not card.get("food", false) and card.has("grips") and card.grips[0].has("bar")


func _lay_ready(k: String) -> void:
	var on := main.kitchen.items.filter(func(o: Item) -> bool: return o.kind == NEEDS[k][1])
	if on:
		var it := main.kitchen.make(NEEDS[k][0], main.kitchen.new_id(), Transform3D(Basis(), on[0].global_position + Vector3.UP * 0.05))
		it.set_boss(main.kitchen.me())
		await get_tree().create_timer(0.8).timeout


func _sheet(k: String) -> void:
	if NEEDS.has(k):
		await _lay_ready(k)
	var here: Vector2 = OPEN.get(k, Vector2(0.0, _behind))
	await _stand(here, PI, -0.62)
	if not OPEN.has(k):                                        # that one isn't lifted from a table: its own job takes it
		_begin(k + " carried")
	if not await _hold(k):
		print("HANDS %s could not be taken" % k)
		return
	if OPEN.has(k):
		await get_tree().create_timer(1.0).timeout
		_begin(k + " carried")
	if k == "aubergine":                                         # black and soft from the embers, or there is nothing to peel
		var o := main.kitchen.flat.hand().held as Food
		main.kitchen.get_node("Mortars").cinders.sear(o).brown.fill(1.05)
		o.set_brown(main.kitchen.get_node("Mortars").cinders.sear(o).brown)
		Morsels.at(main.kitchen).tell(o, {done = 1.1, brown = 1.05, black = 1.0})
	if check:                                                    # look up and down and walk about with it
		var c := main.kitchen.my_cook()
		for i in 100:
			c.pitch = -0.62 + 0.75 * sin(i * 0.063)
			c.yaw = PI + 1.3 * sin(i * 0.063)
			c.place = here + Vector2(0.9, -0.35) * sin(i * 0.063)
			await get_tree().process_frame
		await _stand(here, PI, -0.62)
	else:
		await HandShots.take(main, out.path_join("%s.png" % k))
		_say(k, "carry")
	_done()
	var f := main.kitchen.flat
	var seen := {}
	var n := 0
	for t in _targets():
		if not is_instance_valid(t) or not t.is_inside_tree():
			continue
		if f.hand().held == null or f.hand().held.kind != k:
			if not await _hold(k):
				return
		if t == f.hand().held:
			continue
		var p := _middle(t)
		await _near_to(p)
		f.look_to(p)
		for i in 3:
			await get_tree().process_frame
		var what: String = f._job.get_script().resource_path.get_file().get_basename() if f._job else f.job if f.job in ["stir", "pour"] else ""
		if what == "" or seen.has(what):
			continue
		seen[what] = true
		f.look_to(p)
		await get_tree().process_frame
		var move: String = f._job.motion() if f._job and f._job.has_method("motion") else "round" if what == "stir" else "down"
		_begin("%s %s" % [k, what])
		f.grip = true
		await _drive(move, 1.8 if check else 0.9)
		if not check:
			await HandShots.take(main, out.path_join("%s-%s.png" % [k, what]))
			_say(k, what)
			await _drive(move, 0.25)
		f.grip = false
		await get_tree().create_timer(0.8).timeout
		_done()
		n += 1
		if n > 5:
			break
	await _away()


func _stand(at: Vector2, yaw: float, pitch: float) -> void:
	var c := main.kitchen.my_cook()
	c.place = at
	c.yaw = yaw
	c.pitch = pitch
	c.lean_to = Vector3.INF
	await get_tree().create_timer(0.5).timeout


func _hold(k: String) -> bool:
	var f := main.kitchen.flat
	await _away()
	var c := main.kitchen.my_cook()
	var p := Vector2(c.place.x, c.place.y) + Vector2(-sin(c.yaw), -cos(c.yaw)) * 0.75
	var at := Transform3D(Basis(Vector3.UP, c.yaw), Vector3(p.x, maxf(1.35, main.kitchen.top_at(p) + 0.35), p.y))
	var it: Item = null
	for o in main.kitchen.items:                                 # the real one, if it stands about
		if o.kind == k and o.holders.is_empty() and o.inside == null and o.carrier == null:
			it = o
	_home = it.global_transform if it else null
	if it:
		it.global_transform = at
	else:
		it = main.kitchen.make(k, main.kitchen.new_id(), at)
	it.freeze = true
	for i in 4:                                                  # so that it stands still when the hand goes there
		await get_tree().physics_frame
	if is_instance_valid(it) and it.global_position.distance_to(at.origin) > 0.1 and _home != null:      # its station keeps it where it belongs, behind the cook
		it.freeze = false
		_home = null
		it = main.kitchen.make(k, main.kitchen.new_id(), at)
		it.freeze = true
		for i in 4:
			await get_tree().physics_frame
	f._start_take(it)
	await get_tree().create_timer(1.6).timeout
	return is_instance_valid(it) and f.hand().held == it


func _away() -> void:
	var f := main.kitchen.flat
	f.grip = false
	var it := f.hand().held
	if it:
		f._let_go_left()
		main.kitchen.release(f.hand())
		f._go(FlatHands.FREE)
		await get_tree().process_frame
		if _home != null:
			it.global_transform = _home
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
			it.freeze = false
		else:
			main.kitchen.vanish(it)
	for i in 3:
		await get_tree().process_frame


## one of every sort of thing that lies about or stands there
func _targets() -> Array:
	var out_ := []
	var had := {}
	for b: Node in main.kitchen.find_children("*", "CollisionObject3D", true, false):
		var key: String = b.kind if b is Item else str(b.name) + b.get_class()
		if had.has(key) or not b.is_inside_tree() or b.get("collision_layer") == 0:
			continue
		had[key] = true
		out_.append(b)
	return out_


func _middle(b: Node3D) -> Vector3:
	if b is Item and b.skin and b.skin.mesh:
		return b.global_transform * b.shapes_middle()
	for c in b.get_children():
		if c is CollisionShape3D:
			return c.global_position
	return b.global_position


func _near_to(p: Vector3) -> void:
	var c := main.kitchen.my_cook()
	var q := Vector2(p.x, p.z)
	if q.distance_to(c.place) < 1.3:
		return
	var from := Vector2(q.x * 0.9, _behind) if absf(q.x) < 1.8 and absf(q.y) < Kitchen.TABLE.y + 0.16 else q + (Vector2(0, 0) - q).normalized() * TRY
	c.place = from
	await get_tree().process_frame


func _drive(move: String, secs: float) -> void:
	var f := main.kitchen.flat
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var d := Vector2.ZERO
		match move:
			"down": d = Vector2(0, 0.30)
			"up": d = Vector2(0, -0.30)
			"side", "out": d = Vector2(0.45 * cos(t * 9.0), 0)
			"fro": d = Vector2(0, 0.5 * cos(t * 7.0))
			"round": d = Vector2.from_angle(t * 7.0) * 0.8
			_: d = Vector2(0.10, 0.12)
		f.drag += d * dt


## how the wrist and the arm feel in this moment, in numbers
func _say(k: String, what: String) -> void:
	var c := main.kitchen.my_cook()
	for h in c.hands:
		if h.held or HandShots.sunk(h, main.kitchen) > 0.0:
			var b := h.shown.basis.inverse() * (c.facing() * h._go if "_go" in h else (c.shoulder(h.side) - h.shown * Vector3(0, 0, 0.054)).normalized())
			print("HANDS %-14s %-14s %s wrist %3.0f, up/down %4.0f, sideways %4.0f, back of the hand up %.2f" % [k, what, h.name, rad_to_deg(b.angle_to(Vector3.BACK)), rad_to_deg(atan2(b.y, b.z)), rad_to_deg(atan2(b.x * h.side, b.z)), h.shown.basis.y.y])
			var deep := HandShots.sunk(h, main.kitchen)
			if deep > 0.0:
				print("  ARM %s %s is %.1f cm in the table" % [k, what, deep * 100.0])
