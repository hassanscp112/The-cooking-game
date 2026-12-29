extends "res://tests/hands_sheet.gd"
## Does a hand take hold of a thing as a person would, from where the cook stands? Lays everything one can hold on the counter, turned eight ways, takes it
## with the right hand and with the left, and looks at every frame until it is carried: whether the hand goes round the thing to its far side, how far
## it turns on the way, and whether it goes round the thing once it has it.
##   godot --headless --fixed-fps 60 res://tests/taking.tscn -- check                  the tools
##   godot --headless --fixed-fps 60 res://tests/taking.tscn -- check all              everything there is
##   godot --headless --fixed-fps 60 res://tests/taking.tscn -- check pot jug knife    only these
##   godot res://tests/taking.tscn -- OUT_DIR pot jug                                  also pictures: one row for each way it lay, from the first moment to the last
##   ... =3        only the way it lies when it is turned by 3 x 45 degrees        ... left, right      only with this hand        ... say      one line for each        ... trace      every frame
##   ... down      the pictures show how it is put down
## The game ends with the number of faults

const PLACES := [Vector2(0.05, 0.22), Vector2(0.38, 0.24), Vector2(-0.33, 0.24), Vector2(0.05, 0.50)]      # on the counter: x, and how far from the edge where the cook stands. Near, to both sides, further off
const FACES := 0.50              # so much of the palm may look at you while it holds a thing by its side
const TWIST := 0.70              # and so much away from you, to the outside: no arm likes to turn that far
const TURNS := 200.0             # degrees a hand turns altogether on its way
const HUNG := 60.0              # the left hand hangs at your side first, and turns so much more
const FAST := 1500.0             # degrees a second
const AFTER := 180.0             # and how much of that once it has the thing: from palm down on the table to a fist that stands
const AROUND := 0.80             # so far behind the middle of a thing may it take hold, 1: its far edge

var _ways := []
var _sides := [0, 1]
var _say_all := false
var _down := false                  # pictures of how it is put down, not of how it is taken
var _row: Array[Image] = []
var _rows: Array[Image] = []


func _ready() -> void:
	process_priority = 100
	var a := Array(OS.get_cmdline_user_args())
	out = a.pop_front()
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
	_say_all = "say" in a
	trace = "trace" in a
	a.erase("trace")
	_down = "down" in a
	a.erase("down")
	a.erase("say")
	if "left" in a:
		_sides = [1]
	if "right" in a:
		_sides = [0]
	a.erase("left")
	a.erase("right")
	for w: String in a.duplicate():
		if w.begins_with("="):
			_ways.append(int(w.substr(1)))
			a.erase(w)
	if _ways.is_empty():
		_ways = range(8)
	var kinds := a
	if a.is_empty() or a == ["all"]:
		kinds = Cards.all.keys().filter(func(k: String) -> bool: return a == ["all"] or _tool(Cards.all[k]))
	print("KINDS ", " ".join(kinds))
	if "names" in a:
		print("ALL ", " ".join(Cards.all.keys().filter(func(k: String) -> bool: return Cards.all[k].has("grips") and not Cards.all[k].has("hangs") and not Cards.all[k].grips.is_empty())))
		get_tree().quit()
		return
	var k := main.kitchen
	for it: Item in k.items.duplicate():                         # an empty counter
		if it.holders.is_empty() and not it.card.has("hangs") and k.table_gap(Vector2(it.global_position.x, it.global_position.z)) < 0.05 and absf(it.global_position.x) < 1.6 and absf(it.global_position.z) < 0.9:
			k.vanish(it)
	await get_tree().create_timer(0.3).timeout
	for kind: String in kinds:
		if not Cards.all.has(kind):
			print("TAKING could not find ", kind)
			_faults += 1
			continue
		if Cards.all[kind].has("hangs") or not Cards.all[kind].has("grips") or Cards.all[kind].grips.is_empty():
			continue
		await _kind(kind)
	if not check:
		_sheets()
	print("TAKING CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _kind(kind: String) -> void:
	var worst := {}
	var bad := {}
	var n := 0
	for way: int in _ways:
		for side: int in _sides:
			if side == 1 and Cards.all[kind].has("two") or side == 0 and Cards.all[kind].has("left"):      # those have their hand
				continue
			var got := await _one(kind, way, side, PLACES[(way + side * 2) % 4] - Vector2(0, Kitchen.TABLE.y))
			if got.is_empty():
				print("TAKING %s could not be taken, %d %d" % [kind, way, side])
				continue
			n += 1
			for what: String in got:
				worst[what] = maxf(worst.get(what, -INF), got[what])
			var why := []
			if got.faces > FACES:
				why.append("the palm looks at you %.2f" % got.faces)
			if got.twist > TWIST:
				why.append("the thumb points down, the palm away %.2f" % got.twist)
			if got.behind > AROUND:
				why.append("from behind %.2f" % got.behind)
			var food: float = 80.0 if got.palm > 0.0 else 0.0        # food lies on the palm in the end: that turns over once
			if got.turns > TURNS + food + (HUNG if side == 1 else 0.0):
				why.append("turns %.0f" % got.turns)
			if got.fast > FAST:
				why.append("%.0f a second" % got.fast)
			if got.over > ROUND:
				why.append("the hand reaches round it %.0f" % got.over)
			if got.passed > TURNS + food:
				why.append("turns %.0f when it is passed over" % got.passed)
			if got.put > TURNS + food:
				why.append("turns %.0f to put it down" % got.put)
			if got.put_faces > FACES or got.put_twist > TWIST or got.put_over > ROUND:
				why.append("puts it down with a twisted arm %.2f %.2f %.0f" % [got.put_faces, got.put_twist, got.put_over])
			if got.put_behind > AROUND:
				why.append("puts it down from behind %.2f" % got.put_behind)
			if got.after > AFTER + food * 0.25 + (15.0 if Cards.all[kind].has("left") else 0.0):      # from its rim to under it: round the edge
				why.append("goes round with it %.0f" % got.after)
			if got.bend > BENDS:
				why.append("bends %.0f" % got.bend)
			if why:
				_faults += 1
				bad["%d%s" % [way, "RL"[side]]] = ", ".join(why)
			if _say_all:
				print("  %s %d%s %s %s" % [kind, way, "RL"[side], got, ", ".join(why)])
	print("TAKES %-18s %2d of %2d bad | %s" % [kind, bad.size(), n, " ".join(worst.keys().filter(func(w: String) -> bool: return w != "palm").map(func(w: String) -> String: return "%s %.2f" % [w, worst[w]] if absf(worst[w]) < 10.0 else "%s %.0f" % [w, worst[w]]))])
	for w: String in bad:
		print("    %s: %s" % [w, bad[w]])


func _one(kind: String, way: int, side: int, at: Vector2) -> Dictionary:
	var k := main.kitchen
	var f := k.flat
	var c := k.my_cook()
	await _stand(Vector2(0.05, _behind), PI, -0.62)
	var it := k.make(kind, k.new_id(), Transform3D(Basis(Vector3.UP, way * PI / 4.0), Vector3(at.x, k.top_at(at) + 0.003, at.y)))
	it.set_boss(k.me())
	for i in 14:                                                 # it lies down as it likes to
		await get_tree().physics_frame
	if not is_instance_valid(it):
		return {}
	it.freeze = true
	var lay := it.global_transform
	var mid := lay * it.shapes_middle()
	f.look_to(mid)
	for i in 12:
		await get_tree().process_frame
	var h := c.hands[side]
	var space := c.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(c.head, c.head + (mid - c.head) * 1.3, 2)
	var hit := space.intersect_ray(q)
	f._spot = hit.position if hit and hit.collider == it else mid
	f._lead_with(side)
	f._start_take(it)
	var got := {faces = -1.0, twist = -1.0, behind = -1.0, turns = 0.0, fast = 0.0, after = 0.0, bend = 0.0, over = 0.0, passed = 0.0, put = 0.0, put_faces = -1.0, put_twist = -1.0, put_behind = -1.0, put_over = 0.0, palm = 1.0 if it.card.has("palm") else 0.0}
	var was := (c.facing().inverse() * h.shown.basis).get_rotation_quaternion()
	var t := 0.0
	var since := -1.0
	var shots := [0.0, 0.34, 0.67, 1.0]
	var held := [0.06, 0.16, 0.30, 0.6]
	_row.clear()
	while since < 0.75 and t < 1.6:
		if not check:
			var due: bool = shots and since < 0.0 and t >= float(shots[0]) * f._long - 0.02 or held and since >= float(held[0])
			if due:
				if since < 0.0:
					shots.pop_front()
				else:
					held.pop_front()
				_snap()
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if not is_instance_valid(it):
			return {}
		var now := (c.facing().inverse() * h.shown.basis).get_rotation_quaternion()
		var step := rad_to_deg(now.angle_to(was))
		was = now
		got.turns += step
		got.fast = maxf(got.fast, step / maxf(dt, 0.001))
		if trace:
			print("    %.2f %s state %d turned %.0f, fingers %.2v, back of the hand %.2v, at %.2v%s" % [t, "has it" if h.held == it else "", f.state, step, c.facing().inverse() * -h.shown.basis.z, c.facing().inverse() * h.shown.basis.y, c.facing().inverse() * (h.shown.origin - c.head), " roll %.2v lean %.2f thumb %.0f grab %.2f turning %s" % [h._w, h._lean, h._thumb, h._grab, h.turning()] if h._bar else ""])
		if h.held == it:
			if since < 0.0:
				since = 0.0
				got.merge(_hold_is(h, it, mid), true)
			else:
				since += dt
				got.after += step
			if since > 0.3 and h.shown.basis.y.y < -0.6:                # it lies in the open hand
				got.palm = 1.0
			if since > 0.3:
				got.bend = maxf(got.bend, rad_to_deg(h.shown.basis.z.angle_to(c.facing() * h._go)))
	if not check and not _down:
		_shelve("%s %d%s" % [kind, way, "RL"[side]])
	_row.clear()
	if h.held != it:
		k.vanish(it)
		return {}
	if not it.card.has("two"):                                   # and over into the other hand
		f._pass()
		var to := c.hands[1 - side]
		was = (c.facing().inverse() * to.shown.basis).get_rotation_quaternion()
		t = 0.0
		while t < 0.6:
			await get_tree().process_frame
			t += get_process_delta_time()
			var now := (c.facing().inverse() * to.shown.basis).get_rotation_quaternion()
			var step := rad_to_deg(now.angle_to(was))
			was = now
			got.passed += step
			if trace:
				print("    pass %.2f turned %.0f, fingers %.2v, back of the hand %.2v, at %.2v, forearm %.2v%s" % [t, step, c.facing().inverse() * -to.shown.basis.z, c.facing().inverse() * to.shown.basis.y, c.facing().inverse() * (to.shown.origin - c.head), to._go, " roll %.2v lean %.2f thumb %.0f grab %.2f turning %s" % [to._w, to._lean, to._thumb, to._grab, to.turning()] if to._bar else ""])
			got.fast = maxf(got.fast, step / get_process_delta_time())
			if t > 0.12:
				got.over = maxf(got.over, rad_to_deg(to.shown.basis.z.angle_to(c.shoulder(to.side) - to.shown * Hand.WRIST)))
	var last := f.hand()                                        # and back to where it lay, the way it lay there: that is where its own place is for many things
	if last.held == it:
		was = (c.facing().inverse() * last.shown.basis).get_rotation_quaternion()
		t = 0.0
		var drags := way % 2 == 1                                 # or held out over the table for a while, and put where you point
		if drags:
			f._fresh = false
			f._go(FlatHands.OUT)
		else:
			f._place = lay
			f._place_ok = true
			f._start_put()
		var was_so := last.shown
		var due := 0.40 if drags else 0.0
		while last.held == it and t < 1.0:
			if _down and t >= due and _row.size() < 8:
				_snap()
				due += 0.06
			was_so = last.shown
			if drags and t > 0.5 and f.state == FlatHands.OUT:
				if f.job != "put":
					break
				f._let_down()
				mid = f._place * it.shapes_middle()
			await get_tree().process_frame
			t += get_process_delta_time()
			var now := (c.facing().inverse() * last.shown.basis).get_rotation_quaternion()
			var step := rad_to_deg(now.angle_to(was))
			was = now
			if last.held == it:
				got.put += step
				got.fast = maxf(got.fast, step / get_process_delta_time())
			if trace:
				print("    put %.2f state %d turned %.0f, fingers %.2v, back of the hand %.2v, at %.2v, the thing is %.0f mm off, thumb %.0f grab %.2f turning %s" % [t, f.state, step, c.facing().inverse() * -last.shown.basis.z, c.facing().inverse() * last.shown.basis.y, c.facing().inverse() * (last.shown.origin - c.head), it.drawn().origin.distance_to(lay.origin) * 1000.0, last._thumb, last._grab, last.turning()])
		if _down:
			_shelve("%s %d%s put down" % [kind, way, "RL"[side]])
		var at_end := _hold_is(last, it, mid, was_so)
		got.put_faces = at_end.faces
		got.put_twist = at_end.twist
		got.put_behind = at_end.behind
		got.put_over = at_end.over
	_home = null
	f._let_go_left()
	for o in c.hands:
		if o.held:
			k.release(o)
	f._go(FlatHands.FREE)
	await get_tree().process_frame
	k.vanish(it)
	return got


## in the moment the hand closes, seen from the shoulder: does the palm look back at you, and how far behind the middle of the thing is it
func _hold_is(h: Hand, it: Item, mid: Vector3, g := h.shown) -> Dictionary:
	var c := h.cook
	var to := c.shoulder(h.side) - mid
	to.y = 0.0
	to = to.normalized()
	var palm := g * Vector3(0, -0.02, -0.03)
	var half := maxf(0.03, ShapeMath.far(it.card.solid, it.global_basis.inverse() * -to) - (it.global_transform.affine_inverse() * mid).dot(it.global_basis.inverse() * -to)) if it.card.has("solid") else 0.05
	return {faces = -g.basis.y.dot(to), twist = -g.basis.y.dot(c.facing().x) * h.side, behind = (palm - mid).dot(-to) / half, over = rad_to_deg(g.basis.z.angle_to((c.shoulder(h.side) - g * Hand.WRIST).normalized()))}


func _snap() -> void:
	RenderingServer.force_draw(false)
	var got := get_viewport().get_texture().get_image()
	got.convert(Image.FORMAT_RGB8)
	var s := got.get_size()
	got = got.get_region(Rect2i(s.x / 6, s.y / 6, s.x * 2 / 3, s.y * 5 / 6))
	got.resize(320, 225, Image.INTERPOLATE_BILINEAR)
	_row.append(got)


func _shelve(what: String) -> void:
	var strip := Image.create(320 * 8, 225, false, Image.FORMAT_RGB8)
	for i in _row.size():
		strip.blit_rect(_row[i], Rect2i(0, 0, 320, 225), Vector2i(320 * i, 0))
	print("ROW %d %s" % [_rows.size(), what])
	_rows.append(strip)


func _sheets() -> void:
	for page in ceili(_rows.size() / 8.0):
		var sheet := Image.create(320 * 8, 225 * mini(8, _rows.size() - page * 8), false, Image.FORMAT_RGB8)
		for i in mini(8, _rows.size() - page * 8):
			sheet.blit_rect(_rows[page * 8 + i], Rect2i(0, 0, 2560, 225), Vector2i(0, 225 * i))
		sheet.save_jpg(out.path_join("taking-%d.jpg" % page), 0.88)
