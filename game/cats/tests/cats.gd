extends "res://tests/moving.gd"
## The cats round the camp:   godot --headless --fixed-fps 60 res://cats/tests/cats.tscn
## (the hands and the walking come from tests/moving.gd)

var all: Cats
var _wrong := {}                 # cat -> seconds it was where no cat should be
var _far := {}                   # cat -> how far it has walked
var _was := {}
var _plans := {}
var _jumps := 0.0                # the longest step in one frame
var _in := {}                    # cat -> seconds a part of its body was inside something
var _where := {}                 # and in what


## the meat on the counter, where it lay in 0.11: this is about cats, not about the pantry
func old_table() -> bool:
	return true


func tests() -> Array[Callable]:
	all = k.get_node("Cats")
	return [_there, _lies_free, _petted, _begs, _fed, _crumb, _aside, _up_and_down, _plays, _plays_by_logs, _lives, _late_friend]


func _process(dt: float) -> void:
	super(dt)
	if all == null:
		return
	for c in all.cats:
		var p := c.kit.at()
		var was: Vector3 = _was.get(c.name, c.kit.position)
		_far[c.name] = _far.get(c.name, 0.0) + Vector2(was.x, was.z).distance_to(p)
		if _was.has(c.name):
			_jumps = maxf(_jumps, was.distance_to(c.kit.position) if c.kit._hop.is_empty() else 0.0)
		_was[c.name] = c.kit.position
		_plans[c.plan] = _plans.get(c.plan, 0.0) + dt
		if not c.aloft and c.kit._hop.is_empty() and all.ways.grid.is_point_solid(all.ways.cell(p)) and all.ways._built(p) or Clearing.water_at(p) > -INF:
			_wrong[c.name] = _wrong.get(c.name, 0.0) + dt

		var where := _stuck_in(c) if Engine.get_process_frames() % 15 == 0 else ""
		if where:
			_in[c.name] = _in.get(c.name, 0.0) + dt * 15.0
			_where[where] = _where.get(where, 0.0) + dt * 15.0


## does a part of its back or its head lie inside a log, a trunk or a station? Only while it rests
func _stuck_in(c: CampCat) -> String:
	if not c.kit.settled() or c.kit.pose not in ["sit", "loaf", "sleep"]:
		return ""
	var q := PhysicsShapeQueryParameters3D.new()
	var thick := SphereShape3D.new()
	thick.radius = 0.025 if c.who.body == "kitten" else 0.05
	q.shape = thick
	q.collision_mask = 1
	for t: float in [-1.0, 0.0, 0.25, 0.5, 0.75, 1.0, 2.0]:
		var p := c.kit.head().origin if t < 0.0 else c.kit.back(minf(t, 1.0)).origin
		if t > 1.0:                                          # its rump
			p += c.kit.back(1.0).basis.z * 0.05 * c.kit.size * (0.4 if c.who.body == "kitten" else 1.0)
		p.y = maxf(p.y - 0.04, c._ground(Vector2(p.x, p.z)) + thick.radius + 0.03)
		q.transform.origin = p
		for hit: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q, 4):
			if hit.collider is StaticBody3D and not c.aloft:
				return "%s %s at %.2f %s in %s" % [c.name, c.kit.pose, t, p.snappedf(0.01), hit.collider.name]
	return ""


func cat(n: String) -> CampCat:
	return all.cat(n)


## it stays where it is until the test is done with it
func hold(c: CampCat, at: Vector2, look: float, like := "sit") -> void:
	c.starts(at, look, like)
	c._on = Callable()
	c._then = Callable()
	c.stays = 60.0
	c._patience = 60.0
	c.full = 60.0


func _there() -> void:
	check("six cats", all.cats.size() == 6)
	for c in all.cats:
		var p := c.kit.at()
		check("%s stands on something free" % c.name, c.aloft or all.ways.clear(p), [p, c.kit.position.y])
	await wait(1.0)
	var stuck := all.cats.map(_stuck_in).filter(func(x: String) -> bool: return x != "")
	check("nobody lies inside a log", stuck.is_empty(), stuck)
	check("one is up on the log", cat("Sesame").aloft and cat("Sesame").kit.position.y > 0.35, cat("Sesame").kit.position)
	check("all of them show a black face with white lines", all.cats.all(func(c: CampCat) -> bool: return c.kit.face != null and c.kit.face.shown in KittenFace.FACES))


## wherever one lies down, and however it would like to look: nothing of it is inside a log or a station
func _lies_free() -> void:
	await wait(3.0)                                          # the net knows every station
	var c := Clearing.camp()
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var bad := []
	var tried := 0
	for n: String in ["Smoke", "Cumin", "Ash"]:
		var x := cat(n)
		for i in 90:
			var b: Dictionary = c.bars[i % 2]                # half of them close to the two logs, the others anywhere
			var p := Vector2(b.a[0], b.a[2]).lerp(Vector2(b.b[0], b.b[2]), luck.randf()) + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(0.35, 0.6)
			if i % 4 > 1:
				p = Vector2(luck.randf_range(-6.0, 6.0), luck.randf_range(-4.0, 9.0))
			var look := x._turned(p, luck.randf() * TAU, NAN)
			if not all.ways.clear(p) or is_nan(look):
				continue
			tried += 1
			hold(x, p, look, ["sit", "loaf", "sleep"][i % 3])
			for f in 3:
				await get_tree().process_frame
			var why := _stuck_in(x)
			if why:
				bad.append(why)
	check("nothing of a cat lies in a log or a station, at %d places" % tried, bad.is_empty(), bad)
	all._say_home()


func _petted() -> void:
	var c_ := cat("Smoke")
	hold(c_, Vector2(1.0, 8.2), 0.0)
	await stand(1.0, 7.35, c_.kit.back(0.4).origin)
	await wait(0.6)
	f.look_to(c_.kit.back(0.3).origin)
	await wait(0.3)
	check("an empty hand on it means: pet", f.job == "pet", [f.job, f._hit.get("collider"), f._hit.get("position"), c_.kit.position, c_.kit.back(0.3).origin, c_.body.get_child(0).global_position, c_.body.collision_layer])
	await click()
	var near := 9.0
	for i in 80:
		await get_tree().process_frame
		near = minf(near, minf(c.hands[0].shown.origin.distance_to(c_.kit.back(0.3).origin), c.hands[0].shown.origin.distance_to(c_.kit.head().origin) - c_.kit.round_))
	check("the hand reaches it down there", near < 0.09, near)
	check("it likes that", c_._purr > 0.0 and c_.fond == k.me(), c_._purr)
	await wait(1.0)


func _bit() -> Food:
	var whole := thing("meat") as Food
	var cuts := k.get_node("Cuts")
	return cuts._split(whole, Vector3(0, 0, 1), whole.lump.along(Vector3(0, 0, 1)).y - 0.02, k.new_id(), false, 1)


func _begs() -> void:
	for c_ in all.cats:
		hold(c_, Vector2(-6.0 + all.cats.find(c_), 9.6), 0.0)
	var c_ := cat("Pepper")
	hold(c_, Vector2(-0.6, 8.0), 0.0)                      # not where a log lies
	c_.full = 0.0
	c_.stays = 0.0
	await stand(0.0, -1.10, Vector3(0, 1, -0.3))
	await take(_bit())
	check("a bit of beef in the hand", f.hand().held != null)
	await stand(1.0, 7.6, Vector3(0, 0.3, 8.6))
	await wait(6.0)
	check("comes to whoever carries meat", c_.plan == "beg" and c_.kit.at().distance_to(c.place) < 2.3, [c_.plan, c_.kit.position, c.place])
	check("and looks at it", c_.kit.face.shown in ["begs", "hunts", "blinks"], c_.kit.face.shown)


func _fed() -> void:
	var c_ := cat("Pepper")
	await stand(0.0, -1.10, Vector3(0, 1, -0.3))
	await take(_bit())
	var it: Item = f.hand().held
	if it == null:
		check("a bit of beef in the hand", false)
		return
	hold(c_, Vector2(1.0, 8.3), 0.0)
	await stand(1.0, 7.5, c_.kit.head().origin)
	f.look_to(c_.kit.head().origin)
	await wait(0.4)
	check("with meat in the hand you feed it", f.job == "feed", [f.job, f._hit.get("collider")])
	var id := it.id
	await click()
	await wait(2.0)
	check("and it is eaten", k.thing(id) == null and f.hand().held == null, [f.hand().held])
	await wait(1.5)
	check("and it is happy", c_._purr > 0.0)


func _crumb() -> void:
	var it := _bit()
	await wait(0.2)
	it.global_position = Vector3(-1.0, Clearing.high(Vector2(-1.0, 8.6)) + 0.08, 8.6)
	it.linear_velocity = Vector3.ZERO
	var c_ := cat("Cumin")
	hold(c_, Vector2(-2.6, 8.8), 0.0)
	c_.full = 0.0
	await stand(3.0, 8.0, Vector3(0, 0.3, 8.6))
	var id := it.id
	for i in 26:
		await wait(1.0)
		if k.thing(id) == null:
			break
	check("what has been dropped gets eaten", k.thing(id) == null, [c_.plan, c_.kit.position, it.quiet if is_instance_valid(it) else 0.0])


func _aside() -> void:
	var c_ := cat("Smoke")
	hold(c_, Vector2(1.0, 8.8), 0.0, "loaf")
	await stand(1.0, 7.0, Vector3(1.0, 0.5, 9.0))
	await wait(0.5)
	var near := 9.0
	c.place = Vector2(1.0, 7.4)
	for i in 110:
		c.place += Vector2(0, 0.022)
		await get_tree().process_frame
		near = minf(near, c.place.distance_to(c_.kit.at()))
	await wait(1.5)
	check("it jumps aside when feet come", c_.kit.at().distance_to(Vector2(1.0, 8.8)) > 0.35 and near > 0.22, [c_.kit.position, near])


func _up_and_down() -> void:
	var c_ := cat("Sesame")
	hold(c_, Vector2(3.0, 6.4), 0.0)
	c_.stays = 0.0
	check("finds a way onto a log", c_._goes_log())
	for i in 90:                                             # the farthest one is a walk of half a minute round the fire
		await wait(0.5)
		if c_.aloft and c_.kit.settled():
			break
	check("sits up there", c_.aloft and c_.kit.position.y > 0.35 and c_.kit.settled(), [c_.kit.position, c_.kit.pose, c_.plan])
	check("and comes down again", c_._goes_roam() or c_._goes_nap())
	await wait(5.0)
	check("on the ground", not c_.aloft and absf(c_.kit.position.y - Clearing.high(c_.kit.at())) < 0.05, c_.kit.position)


func _plays() -> void:
	for n: String in ["Saffron", "Ash"]:
		hold(cat(n), Vector2(-1.5 if n == "Ash" else -0.9, 7.5), 0.0)
	for i in 10:                                             # one of them may be yawning just now
		all._next_game = 0.0
		await wait(1.0)
		if all._play.size() > 0:
			break
	check("the kittens play", all._play.size() > 0 and cat("Ash").plan == "play", [cat("Ash").plan, all._play])
	var leaps := 0
	var was := false
	for i in 1500:
		await get_tree().process_frame
		var now := not cat("Ash").kit._hop.is_empty() or not cat("Saffron").kit._hop.is_empty()
		leaps += int(now and not was)
		was = now
		if all._play.is_empty():
			break
	check("one leaps at the other", leaps >= 2 and all._play.is_empty(), leaps)


## the two play right beside a log: neither leaps into it, and neither ends up half in it
func _plays_by_logs() -> void:
	await wait(3.0)
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var a := cat("Ash")
	var b := cat("Saffron")
	for n: String in ["Smoke", "Pepper", "Sesame", "Cumin"]:
		hold(cat(n), Vector2(-6.0 + 0.8 * n.length(), 9.0), 0.0)
	var bad := []
	var tried := 0
	for i in 200:
		var l: Dictionary = Clearing.camp().bars[i % 4]
		var p := Vector2(l.a[0], l.a[2]).lerp(Vector2(l.b[0], l.b[2]), roundf(luck.randf())) + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(0.28, 0.5)
		var q := p + Vector2.from_angle(luck.randf() * TAU) * 0.6
		if tried == 24 or not all.ways.clear(p) or not all.ways.clear(q):
			continue
		tried += 1
		hold(b, p, luck.randf() * TAU)
		hold(a, q, luck.randf() * TAU)
		a.plan = "play"
		b.plan = "play"
		all._play = {hunter = a, prey = b, left = 1, step = "leaps", t = 0.0}
		await wait(4.0)
		for x: CampCat in [a, b]:
			var why := _stuck_in(x)
			if why or not x.kit.walking() and not all.ways.clear(x.kit.at()):
				bad.append(why if why else "%s at %s" % [x.name, x.kit.at()])
	check("they play beside the logs, not in them", tried == 24 and bad.is_empty(), [tried, bad])


## some minutes of their life: MINUTES=10 before the command for more
func _lives() -> void:
	for c_ in all.cats:
		c_.full = 0.0
		c_.stays = 0.0
		c_._patience = 1.0
	_far = {}
	_wrong = {}
	_in = {}
	_where = {}
	_plans = {}
	_jumps = 0.0
	await stand(0.0, -1.10, Vector3(0, 1, 0.3))
	var g := k.get_node("Guests")
	for i in 3:
		g.call_one()
	await wait(minutes() * 60.0)
	var sum := 0.0
	for n: String in _far:
		sum += _far[n]
		print("    %s walked %.1f m, ended %s %s %s" % [n, _far[n], cat(n).plan, cat(n).kit.pose, cat(n).kit.position.snapped(Vector3.ONE * 0.1)])
	for p: String in _plans:
		_plans[p] = roundi(_plans[p])
	print("    seconds of each: ", _plans)
	check("they get about", _far.values().all(func(m: float) -> bool: return m > 1.5), _far)
	check("never through a station, never in the water", _wrong.values().all(func(s: float) -> bool: return s < 1.0), _wrong)
	check("no part of one lies inside something", _in.values().all(func(s: float) -> bool: return s < 5.0), _where)
	check("without jumping about", _jumps < 0.05, _jumps)
	check("and do different things", _plans.size() >= 5, _plans.keys())


func minutes() -> float:
	var m := OS.get_environment("MINUTES")
	return float(m) if m else 4.0


func _late_friend() -> void:
	var was: Array = all.pack()
	var places := all.cats.map(func(c_: CampCat) -> Vector2: return c_.kit.goal())
	all._say_home()
	all.unpack(bytes_to_var(var_to_bytes(was)))
	check("a friend who comes later finds them where they are", range(6).all(func(i: int) -> bool: return all.cats[i].kit.at().distance_to(places[i]) < 0.02))
