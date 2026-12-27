extends Node
## Splitting wood, armfuls and stacks:   godot --headless --fixed-fps 60 res://tests/wood.tscn

var main := Main.new()
var k: Kitchen
var f: FlatHands
var w: Woods
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	w = k.get_node("Woods")
	await wait(0.8)
	var only := OS.get_cmdline_user_args()
	for t: Callable in _tests():
		if only and String(t.get_method()) not in only:
			continue
		print("-- ", t.get_method())
		await t.call()
		f.grip = false
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _tests() -> Array[Callable]:
	return [_shapes, _packed, _take_axe, _hook, _strike, _again_and_again, _gather, _stack, _unstack, _spill, _thrown, _put_axe, _late_friend, _sounds]


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func look(p: Vector3) -> void:
	for i in 16:                                          # the head bends while it turns
		f.look_to(p)
		await get_tree().process_frame


func press(secs := 0.06) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false


func calm() -> void:
	for i in 240:
		await get_tree().process_frame
		if f.state in [FlatHands.FREE, FlatHands.CARRY] and w._air.is_empty():
			break
	await wait(0.15)


func stand(at: Vector3, far := 1.0, way := Vector2(0, 1)) -> void:
	k.my_cook().place = k.room_for(k.my_cook().place, Vector2(at.x, at.z) + way.normalized() * far)
	await look(at)


func drop_all() -> void:
	f.grip = false
	for h in k.my_cook().hands:
		if h.held:
			k.release(h)
	await wait(0.3)


func go(p: Vector2) -> void:
	k.my_cook().place = p
	await wait(0.1)


func all_wood() -> float:
	var kg := 0.0
	for p in w.pieces():
		kg += p.shape.weight()
	for s in w.stacks:
		for t in s.parts:
			kg += t.weight()
	for it in k.items:
		if it is Armful:
			kg += it.load_now()
	return kg


# ----------------------------------------------------------------

func _shapes() -> void:
	seed(5)
	var worst := 0.0
	var slivers := 0
	for i in 200:
		var t := Timber.whole(i, randf_range(0.07, 0.11), 0.32)
		var side := Vector2.from_angle(randf() * TAU)
		var s := t.span(side)
		var p := t.split(side, lerpf(s.x, s.y, randf()), 7000 + i)
		if p.is_empty():
			slivers += 1
			continue
		worst = maxf(worst, absf(p[0].weight() + p[1].weight() - t.weight()) / t.weight())
		var q := p[0].split(side.orthogonal(), p[0].middle().dot(side.orthogonal()), 9000 + i)
		if q.size() == 2:
			worst = maxf(worst, absf(q[0].weight() + q[1].weight() - p[0].weight()) / p[0].weight())
	check("nothing is lost when a log is split", worst < 0.02, worst)
	check("a line too far out gives nothing", slivers > 0 and slivers < 60, slivers)


func _packed() -> void:
	var t := Timber.whole(3, 0.09, 0.32).split(Vector2.RIGHT, 0.01, 7001)[0]
	var b := StreamPeerBuffer.new()
	t.pack(b)
	b.seek(0)
	var u := Timber.unpack(b)
	check("a friend gets the same shape", absf(u.weight() - t.weight()) < 0.0001 and u.how == t.how and u.cuts.size() == t.cuts.size(), b.get_size())


func _take_axe() -> void:
	var axe := k.thing(Woods.AXE)
	check("the axe sticks in the block", axe != null and axe.stuck and w.on_block(axe.global_position + Vector3(0, 0, 0)), axe.global_position if axe else null)
	await stand(w.block_top.origin, 1.05)
	await look(axe.global_transform * Vector3(0, 0, 0.45))
	check("it can be taken", f.job == "take" and f.over == axe, [f.job, f.over])
	await press()
	await calm()
	check("and is in the hand", f.hand().held == axe and not axe.stuck)


func _hook() -> void:
	var n := w.stacks[0].parts.size()
	await look(w.stacks[0].global_position + Vector3.UP * 0.15)
	check("aiming at the pile", f.job == "take", [f.job, f._hit.get("collider")])
	await press()
	await wait(0.8)
	check("a log hopped onto the block", w.standing().size() == 1 and w.stacks[0].parts.size() == n - 1, w.standing().size())
	if w.standing():
		var p := w.standing()[0]
		check("and stands upright on it", absf(p.global_position.y - p.shape.half - w.block_top.origin.y) < 0.002 and p.global_basis.y.y > 0.999)


func _strike() -> void:
	var kg := all_wood()
	await look(w.block_top.origin + Vector3.UP * 0.30)
	check("the axe is ready over the log", f.job == "split" and f._posing, [f.job, f._posing])
	var log_at := w.block_top.origin + Vector3.UP * 0.30
	var hands := k.my_cook().hands
	var thumbs := hands.map(func(h: Hand) -> float: return h._thumb)
	var clear := INF
	var turned := false
	f.grip = true
	for i in 60:
		await get_tree().process_frame
		for h: Hand in hands:
			turned = turned or h._thumb != thumbs[h.number]
			if i > 18:                                        # it is on its way up: from here on the log is to be seen
				for arm: Array in [[h.shown.origin, h.elbow], [h.elbow, h.cook.shoulder(h.side)]]:
					var q := Geometry3D.get_closest_points_between_segments(h.cook.head, log_at, arm[0], arm[1])
					clear = minf(clear, q[0].distance_to(q[1]) - Hand.THICK)
	f.grip = false
	check("no sleeve hangs in front of the log while the axe is up", clear > 0.0, clear)
	check("nobody turns their hands round on the handle in a stroke", not turned)
	await wait(0.6)
	check("one full stroke makes two", w.pieces().size() == 2, w.pieces().size())
	check("both halves stand again", w.standing().size() == 2, w.standing().size())
	check("no wood is lost", absf(all_wood() - kg) / kg < 0.02, [kg, all_wood()])


func _again_and_again() -> void:
	for i in 8:
		var s := w.standing()
		if s.is_empty():
			break
		await look(s[0].global_position + Vector3.UP * 0.14)
		await press(0.6)
		await wait(0.7)
	check("some strokes later the block is empty", w.standing().is_empty(), w.standing().size())
	check("and there are at least four pieces", w.pieces().size() >= 4, w.pieces().size())
	await wait(1.5)
	var low := true
	for p in w.pieces():
		low = low and p.global_position.y < 0.6 and p.global_position.distance_to(w.block_top.origin) < 2.5
	check("they lie round the block", low, w.pieces().map(func(p: WoodPiece) -> Vector3: return p.global_position.snappedf(0.01)))


func _put_axe() -> void:
	var axe := k.thing(Woods.AXE)
	if f.hand().held != axe:
		await stand(axe.global_position, 0.9)
		await look(axe.global_transform * Vector3(0, 0, 0.4))
		await press()
		await calm()
	check("axe in the hand", f.hand().held == axe)
	await stand(w.block_top.origin, 1.0)
	await look(w.block_top.origin)
	check("the empty block takes it", f.job == "put", f.job)
	await press()
	await calm()
	check("it sticks in the block again", f.hand().held == null and axe.stuck, f.hand().held)


func _gather() -> void:
	await _drop_axe()
	var n := w.pieces().size()
	if n == 0:
		return
	var p := w.pieces()[0]
	await stand(p.global_position, 0.8)
	await look(p.global_position)
	check("wood on the ground can be gathered", f.job == "take" and f._job.get_script().resource_path.ends_with("wood_gather.gd"), f.job)
	await press(1.2)
	await calm()
	var a := f.hand().held as Armful
	check("an armful, in both hands", a != null and f.other().held == a, f.hand().held)
	if a:
		check("with more than one piece in it", a.parts.size() > 1, [a.parts.size(), n])
		check("nothing lies there twice", a.parts.size() + w.pieces().size() == n, [a.parts.size(), w.pieces().size(), n])


func _drop_axe() -> void:
	if f.hand().held == null or f.hand().held.kind != "axe":
		return
	await look(Vector3(w.block_top.origin.x + 0.9, 0, w.block_top.origin.z + 0.9))
	check("the axe may lie on the ground", f.job == "put", f.job)
	await press()
	await calm()
	check("it does", f.hand().held == null)
	await wait(0.8)
	var axe := k.thing(Woods.AXE)
	check("and stays there", axe.global_position.y < 0.3 and axe.global_position.distance_to(w.block_top.origin) < 2.5, axe.global_position)


func _stack() -> void:
	var a := f.hand().held as Armful
	if a == null:
		check("there is an armful for the stack", false)
		return
	var s := w.stacks[1]
	var n := s.parts.size() + a.parts.size()
	await stand(s.global_position, 0.95)
	await look(s.global_position + Vector3.UP * 0.1)
	check("the stack takes it", f.job == "put", f.job)
	await press()
	await calm()
	check("all of it with one click", s.parts.size() == n and f.hand().held == null, [s.parts.size(), n, f.hand().held])


func _unstack() -> void:
	var s := w.stacks[1]
	var n := s.parts.size()
	await look(s.global_position + Vector3.UP * 0.1)
	await press()
	await calm()
	var a := f.hand().held as Armful
	check("a click takes four from it", a != null and a.parts.size() == 4 and s.parts.size() == n - 4, [a.parts.size() if a else 0, s.parts.size(), n])
	await look(s.global_position + Vector3.UP * 0.1)


func _spill() -> void:
	var a := f.hand().held as Armful
	if a == null:
		check("there is an armful to lay down", false)
		return
	var n := a.parts.size()
	var was := w.pieces().size()
	var p := Vector2(3.3, 1.0)                                 # open ground beside the cart
	k.my_cook().place = p
	await look(Vector3(p.x - 0.7, 0, p.y + 0.3))
	check("the ground takes it", f.job == "put", f.job)
	await press()
	await calm()
	check("the pieces lie there", w.pieces().size() == was + n and f.hand().held == null, [w.pieces().size(), was, n])
	await wait(2.5)
	var ok := true
	for q in w.pieces():
		ok = ok and q.global_position.y > -0.3 and q.global_position.y < 0.5
	check("and stay there", ok and w.pieces().size() == was + n)


## the throwing button: it flies as one thing and falls apart where it lands
func _thrown() -> void:
	await stand(w.stacks[1].global_position, 0.95)
	await look(w.stacks[1].global_position + Vector3.UP * 0.1)
	await press()
	await calm()
	var a := f.hand().held as Armful
	if a == null:
		check("there is an armful to throw", false, f.job)
		return
	var n := a.parts.size()
	var was := w.pieces().size()
	var p := k.my_cook().place
	await look(Vector3(p.x - 0.5, 0.3, p.y + 4.0))
	f.hurl = true
	await wait(0.1)
	f.hurl = false
	await wait(2.5)
	check("thrown wood falls apart where it lands", w.pieces().size() == was + n and f.hand().held == null, [w.pieces().size(), was, n])


func _late_friend() -> void:
	var before := w.pack()
	var kg := all_wood()
	w.unpack(before)
	await wait(0.1)
	check("late friends get the same stacks", absf(all_wood() - kg) < 0.01)
	k.tidy()
	await wait(0.3)
	check("starting over leaves no wood on the ground", w.pieces().is_empty(), w.pieces().size())


## a name without a recording is simply not heard, so nobody would notice
func _sounds() -> void:
	var name_ := RegEx.create_from_string("Sfx\\.(?:play|hold)\\((.*)")
	var word := RegEx.create_from_string("(?<!has\\()\"([a-z_]+)\"")
	var missing := []
	for dir in ["res://wood/", "res://fire/", "res://gather/", "res://input/jobs/"]:
		for file in ResourceLoader.list_directory(dir):
			if not file.ends_with(".gd") or dir.ends_with("jobs/") and not file.get_slice("_", 0) in ["wood", "gather", "ember"]:
				continue
			for m in name_.search_all(FileAccess.get_file_as_string(dir + file)):
				var said := m.get_string(1).get_slice(", ", 1 if m.get_string().contains("hold(") else 0)
				for one in word.search_all(said):
					if not Sfx._kept.has(one.get_string(1)):
						missing.append(one.get_string(1))
	check("every sound of the forest has a recording", missing.is_empty(), missing)
