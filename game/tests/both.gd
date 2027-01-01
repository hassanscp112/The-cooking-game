extends "res://tests/camp.gd"
## Both carts on the road by one hold each: lets the kitchen's roof down, packs, harnesses two horses, drives out, brings the food cart to the hook, drives on, comes
## home, and puts everything back. Says what is wrong. The kitchen has to stand:
##   KITCHEN=1 godot --headless --fixed-fps 60 res://tests/both.tscn -- whole journey


func r_() -> Train:
	return t.train


func edge_() -> Vector3:
	var side := signf(c.place.y)
	return Vector3(clampf(c.place.x, -1.3, 1.3), 1.35 + KitchenComes.raised(r_().cart().high), side * 1.03)


func say_(name_: String) -> void:
	print("%s: %s job %s cook %s | roof %.2f pole %.2f bars %s tied %s/%s reins %s/%s strap %s hung %s here %s/%s gaps %.2f %.2f | hooked %s s %.2f u %.2f roll %s" % [name_, how(), job_(), c.place.snapped(Vector2.ONE * 0.01), r_().cart().high, r_().pole, r_().bars, t.hitched, r_().tied,
		t.reins, r_().reins, r_().strap, r_().hung, t.harnessed(), r_()._here, t._gap, r_()._gap, r_().hooked, t.s, r_().u, [r_().roll.on, r_().roll.none, r_().roll.plan != null] if r_().roll else []])


func roof_(down := true, from := Vector2(0.4, 1.9)) -> void:
	await turn_(down)
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(c.place)
	await secs(0.3)
	await see(edge_())
	await frames(4)
	check("the ring is there for the roof", job_() == "a_travel_roof.gd", [job_(), how(), r_().roof_goes(), r_().roof_waits()])
	var secs_ := await hold(edge_(), func() -> bool: return r_().cart().high == (0.0 if down else 1.0), 9.0)
	check("the roof is %s in one hold" % ("down" if down else "up"), secs_ > 0.0 and secs_ < 5.0, [snappedf(secs_, 0.1), r_().cart().high])
	check("and nothing jumped", smooth(), fastest)
	await secs(0.4)


func pair_() -> void:
	await turn_(true)
	var n := 0
	while not (r_()._here and t.harnessed()) and n < 40 * fps():
		n += 1
		await get_tree().process_frame
	check("both horses are there", r_()._here and t.harnessed(), "%.1f s later" % (n / fps()))
	say_("PAIR")
	_eyes_too = true
	_seen_from = [INF]
	var secs_ := await hold(t.cart.on_shaft(1.6, signf(from_cart(c.head).z)), func() -> bool: return t.ready_to_go(), 24.0)
	_eyes_too = false
	check("my eyes stay out of the horses", _seen_from[0] > 0.10, _seen_from)
	check("both are harnessed in one hold", secs_ > 0.0 and secs_ < 15.5, [snappedf(secs_, 0.1), how()])
	say_("PAIRED")
	check("and nothing jumped", smooth(), fastest)
	await secs(0.5)


func sit_() -> void:
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.6 * signf(from_cart(c.head).z), t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	check("I sit on the bench and can go", t.seats.get(1, -1) == 0 and t.ready_to_go(), [t.seats, t.holds_us()])


func down_() -> void:
	await keys(0, 0, 1.5)
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.2)
	check("down again", t.seats.is_empty(), t.seats)


func hook_() -> void:
	await turn_(true)
	var n := 0
	while r_().roll.plan == null and not r_().roll.none and n < 900:
		n += 1
		await get_tree().process_frame
	check("there is a way to the hook", r_().roll.plan != null, [n, r_().roll.goal(), r_().roll.plan.long() if r_().roll.plan else 0.0])
	say_("HOOK")
	if r_().roll.plan == null:
		return
	print("way ", r_().roll.plan.long(), " to ", r_().roll.there().origin, " from ", r_().roll.here().origin)
	var secs_ := await hold(r_().roll.here() * Vector3(1.2, 0.7, 0), func() -> bool: return r_().hooked, 26.0)
	check("I go with it", _goes_with[0] < 0.22, [_goes_with, _bent])
	_goes_with = [0.0]
	_bent = [INF]
	check("the food cart hangs on the hook in one hold", secs_ > 0.0, [snappedf(secs_, 0.1), how(), r_().roll.l])
	check("and nothing jumped", smooth(), fastest)
	say_("HOOKED")
	none_left()
	await secs(0.5)


func _over_it(p: Vector3) -> bool:
	return p.y > 0.5 and p.y < 2.0 and absf(p.x) < 2.7 and absf(p.z) < 1.2


## Nothing may be left hanging in the air where the counter was
func none_left() -> void:
	if r_().cart().cart.global_position.distance_to(KitchenComes.NEW.origin) < 2.5:
		return
	var left := k.items.filter(func(it: Item) -> bool: return is_instance_valid(it) and it.visible and it.holders.is_empty() and not it is Shift and _over_it(it.global_position)).map(func(it: Item) -> String: return "%s %s on the road %s" % [it.kind, it.global_position.snapped(Vector3.ONE * 0.01), it.on_the_road])
	for g: GeometryInstance3D in main.world.find_children("*", "GeometryInstance3D", true, false):
		if g.is_visible_in_tree() and not g.get_parent() is Shift and _over_it((g.global_transform * g.get_aabb()).get_center()) and not c.is_ancestor_of(g):
			left.append("%s (%s)" % [main.world.get_path_to(g), g.global_position.snapped(Vector3.ONE * 0.01)])
	var cat := t.journey.kitten()
	check("nothing is left in the air", left.is_empty(), [left, cat.rides, cat.position, cat.kit.position, t.journey._rides.size(), r_()._rides.size(), r_()._table_at])


func packs() -> void:
	check("the kitchen stands", r_().there() and not r_().two() and t.home(), [r_().there(), t._pose.origin])
	await pack_()
	await roof_()
	await pair_()


func whole() -> void:
	await packs()
	await sit_()
	await keys(0, -1, 2.6)
	await down_()
	say_("OUT")
	await hook_()


# ------------------------------------------------------------ driving with both

func _packed(at: float) -> void:
	super(at)
	if _alone:
		return
	var r := r_()
	r.cart().high = 0.0
	r._sinks = false
	r.pole = 1.0
	r._beside = 1.0
	r._free = true
	r.tied = true
	r.reins = true
	r.strap = true
	r.hung = true
	r.bars.assign([1.0, 1.0])
	t.shaft = 0.0
	r._make()
	r._stands_here(true)


var _alone := false


## stands on the lane or wherever with both carts, hooked together
func at_place(from: Vector2, to: Vector2) -> void:
	_packed(40.0)
	t.way = TravelWay.straight(from, to, 38.0, Travel.HORSE + 3.0, 40.0)
	t.coach.way = null
	t._changed()
	t._harness(true)
	r_()._stands_here(true)
	r_()._do_hook(1)
	r_().strap = true
	r_().hung = true
	r_()._mix = 0.0
	r_()._fresh = false
	t.harness.jump()
	r_().couple.jump()
	await _on_seat(0)
	check("both carts are ready", t.ready_to_go(), [t.holds_us(), r_().two(), r_().pole, r_().tied, r_().reins, t.hitched, t.reins, r_().strap, r_().hung, r_().second_ready(), t.ready_for_it(), r_()._beside, r_()._gap, t._gap, r_()._here])
	if not t.ready_to_go():
		get_tree().quit(1)


func _horses() -> Array[Horse]:
	return [t.horse, r_().horse()]


var _strap := [INF, 0.0]                                    # shortest and longest the way between the two rings was, metres
var _under := [0.0, 0.0]                                    # and how long the rope is drawn, round the end of the pole
var _side := [INF]
var _middle := [0.0, 0.0, 0.0, 0.0]                                   # how far the middle of all horses is from the middle of the cart's pole

func _pair_too() -> void:
	var far := r_().couple.ring(0).distance_to(r_().couple.ring(1))
	_strap = [minf(_strap[0], far), maxf(_strap[1], far)]
	var pole := r_().couple.shafts()                          # seen from above: on the side of a hill the cart leans, and the root of the pole with it. What is left: they turn their necks into a bend, and the end of the pole goes along
	var mid := (t.horse.global_position + r_().horse().global_position) * 0.5 - pole.origin
	var off := absf(Vector2(mid.x, mid.z).dot(Vector2(pole.basis.x.x, pole.basis.x.z).normalized().orthogonal()))
	_middle[2] += off
	_middle[3] += 1.0
	if off > _middle[0]:
		_middle[0] = off
		_middle[1] = t.s
	var p: PackedVector3Array = r_().couple.line
	var long := 0.0
	for i in p.size() - 1:
		long += p[i].distance_to(p[i + 1])
	if long > _under[0]:
		_under = [long, t.s, r_().couple.shafts().affine_inverse() * r_().couple.middle()]


## do the ropes a horse pulls with run through its flanks?
func _flank(bones: Skeleton3D, what: String, v: Vector3, w: Vector3) -> void:
	for one in r_().traces:
		if one.horse().bones.bones != bones:
			continue
		var back := one.horse().global_transform.affine_inverse()
		var q := back * w
		for p: PackedVector3Array in one.lines:
			for i in Traces.PIECES:
				var a := back * p[i]
				var b := back * p[i + 1]
				if a.x * q.x < 0.0 or q.z < a.z or q.z > b.z:
					continue
				var on := a.lerp(b, (q.z - a.z) / maxf(0.001, b.z - a.z))
				var room := absf(on.x) - absf(q.x) - 0.011
				if absf(on.y - q.y) < 0.02 and room < _side[0]:
					_side = [room, t.s, one.n, what, v]


func touch() -> void:
	await super()
	check("the rope between the horses is long enough everywhere", _strap[1] < Couple.LONG - 0.03 and _strap[0] > 0.3, _strap)
	check("the middle of the two horses is always the middle of the cart", _middle[0] < 0.06 and _middle[2] / _middle[3] < 0.025, "at most %.3f m at %.1f m, usually %.3f" % [_middle[0], _middle[1], _middle[2] / _middle[3]])
	for of in [1, 2, 3]:
		var sum := 0.0
		for i in of:
			sum += Train.side(i, of)
		check("with %d horses too" % of, absf(sum) < 0.001, sum)
	check("and never drawn longer than it is", _under[0] < Couple.LONG + 0.01, _under)
	check("the ropes of the bars lie beside the horses, not in them", _side[0] > -0.004, _side)


func _rolls() -> Array:
	var a := super()
	var half := KitchenComes.wide() + 0.05
	var at := r_().cart().cart.global_transform
	a.append(["food cart", at, Rect2(-2.05, -half, 4.1, half * 2.0)])
	a.append(["rope and shafts", at, Rect2(2.05, -0.4, 1.3, 0.8)])
	a.append(["second horse", r_().horse().global_transform, Rect2(-0.32, -1.15, 0.64, 2.3)])
	return a


const CELL := 0.08
var _crossed := {}


## the two halves of the pulling rope, as whoever pulls it sees them and from above
func _no_cross() -> void:
	if r_()._wound > 0.02 or r_().hooked:
		return
	var at := r_().cart().cart.global_transform
	var a := at * Vector3(Train.TIP.x, Train.TIP.y, -Train.TIP.z)
	var b := at * Train.TIP
	var m: Array = [at * (r_()._apex[0] as Vector3), at * (r_()._apex[1] as Vector3)]
	var flat := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
	var view := Transform3D(c.gaze(), c.head)
	var seen := func(p: Vector3) -> Vector2:
		var q := view.affine_inverse() * p
		return Vector2(q.x, q.y) / maxf(0.05, -q.z)
	for way: Array in [["above", flat], ["eyes", seen]]:
		var f: Callable = way[1]
		var x: Variant = Geometry2D.segment_intersects_segment(f.call(a), f.call(m[0]), f.call(b), f.call(m[1]))
		if x != null and (f.call(m[0]) as Vector2).distance_to(x) > 0.02:
			var n: Array = _crossed.get(way[0], [0, "%.2f" % r_().roll.l, 0.0])
			_crossed[way[0]] = [n[0] + 1, n[1], maxf(n[2], (f.call(m[0]) as Vector2).distance_to(x))]


## points on every triangle of these meshes that is at `ok(point in the world)`, not further apart than `each`
func _points(m: MeshInstance3D, each: float, to: Transform3D, ok := Callable()) -> PackedVector3Array:
	var all := PackedVector3Array()
	if m.mesh == null:
		return all
	for i in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(i)
		_spread(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(), to, each, ok, all)
	return all


func _spread(v: PackedVector3Array, ix: PackedInt32Array, to: Transform3D, each: float, ok: Callable, all: PackedVector3Array) -> void:
	var many := ix.size() if ix else v.size()
	for q in range(0, many, 3):
		var a := to * v[ix[q] if ix else q]
		var b := to * v[ix[q + 1] if ix else q + 1]
		var c_ := to * v[ix[q + 2] if ix else q + 2]
		if ok.is_valid() and not ok.call((a + b + c_) / 3.0) and not ok.call(a) and not ok.call(b) and not ok.call(c_):
			continue
		var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c_), c_.distance_to(a))) / each), 1, 40)
		for i in n + 1:
			for k_ in n + 1 - i:
				all.append(a + (b - a) * (i / float(n)) + (c_ - a) * (k_ / float(n)))


## what it looks like from the side and from above: how far it reaches to both sides, and up, in every cell of 8 cm
func _shape(meshes: Array, back: Transform3D) -> Dictionary:
	var side := {}
	var up_ := {}
	for m: MeshInstance3D in meshes:
		if not m.is_visible_in_tree():
			continue
		for p in _points(m, 0.05, back * m.global_transform):
			var a := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
			var z: Vector2 = side.get(a, Vector2(INF, -INF))
			side[a] = Vector2(minf(z.x, p.z), maxf(z.y, p.z))
			var b := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			up_[b] = maxf(up_.get(b, -INF), p.y)
	return {side = side, up = up_}


## how far this point is beside it, or over it; less than nothing: it is in it
func _room(shape: Dictionary, p: Vector3) -> float:
	var z: Variant = shape.side.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
	if z == null:
		var top: Variant = shape.up.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)))
		return p.y - top if top != null and p.y > top else INF
	return maxf(z.x - p.z, p.z - z.y)


## Drives both carts over the bridge, round the bread oven and back, and measures on the real shapes how near they come to each other and to everything that
## stands beside the way:   -- far journey      (PART=n only until that part of it, SKIP=2 begins at the oven)
func far() -> void:
	var o: Array = VillageLand.info().oven_at.at
	var oven := Vector2(o[0], o[2])
	var there := lane(24.0, 150.0)
	var back := there.duplicate()
	back.reverse()
	var ring := []
	for a in range(60, 60 - 361, -30):
		ring.append(oven + Vector2.from_angle(deg_to_rad(a)) * 5.7)      # between the oven and the trough
	var parts := [["to the bridge and over it", there.slice(2).filter(func(p: Vector2) -> bool: return p.x < 84.0), false],
		["up the street", there.filter(func(p: Vector2) -> bool: return p.x >= 84.0 and p.x < oven.x - 9.0), false],
		["round the oven", ring, true],
		["back down the street", back.filter(func(p: Vector2) -> bool: return p.x < 111.0 and p.x > 72.0), false],
		["over the bridge again", back.filter(func(p: Vector2) -> bool: return p.x <= 72.0 and p.x > 40.0), false]]
	if OS.has_environment("SKIP"):                            # begins right before that part
		there = lane(82.0, 150.0) if OS.get_environment("SKIP") == "2" else back.filter(func(p: Vector2) -> bool: return p.x < 116.0) if OS.get_environment("SKIP") == "3" else there
	await at_place(there[0], there[1] - there[0])
	await secs(0.5)
	_shapes()
	for i in parts.size():
		var part: Array = parts[i]
		if OS.has_environment("PART") and i > int(OS.get_environment("PART")):
			break
		if OS.has_environment("SKIP") and i < int(OS.get_environment("SKIP")):
			continue
		_stands_beside(part[1])
		_least = {}
		_last = -9.0
		tight_ = INF
		jolt = 0.0
		var from := t.s
		_measures = true
		var secs_ := await follow(part[1], OS.has_environment("FAST"), 3.0, 90.0, part[2])
		_measures = false
		print("%s: %.0f m in %.0f s, tightest %.2f, jolt %.1f" % [part[0], t.s - from, secs_, tight_, jolt])
		check(part[0], secs_ > 0.0, what())
		for key: String in _least:
			check("%s | %s" % [part[0], key], _least[key][0] > 0.02, _least[key])
		if i == 0:                                              # the village is only drawn when one comes near
			await secs(1.0)
	print("   the two carts turn %s, the back comes near %s" % [_bends, _tail_near])


var _measures := false
var _last := -9.0
var _least := {}
var _bends := [0.0, 0.0]
var _tail_near := [INF]
var _arms := {}
var _first := {}
var _second := {}
var _tail := PackedVector3Array()                                # the back of the first cart, with all that hangs there
var _whose: Array[String] = []
var _near := {}                                                 # square of a metre -> {what: its points}


var _eyes_too := false
var _seen_from := [INF]                                          # how near your eyes came to a horse


## Do your eyes ever go through a horse, its hood, or what it wears?
func _eyes() -> void:
	for h: Horse in [t.horse, r_().horse()]:
		if h.global_position.distance_to(c.head) > 3.2:
			continue
		for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree() or m.skin == null:
				continue
			for p in ClipShapes._bent(m):
				var d := p.distance_to(c.head)
				if d < _seen_from[0]:
					_seen_from = [d, m.name, "head", c.head, "cart", t.cart.global_position, "bone", h.bones.carried("head", Horse.MOUTH), h.global_transform * h.bones.carried("head", Horse.MOUTH), h.yaw, p, "first" if h == t.horse else "second", from_cart(c.head), h._aim.now, job_(), c.place, h.position, (f._job.get("_do") if f._job else -1), t.rolls.l, t.rolls.on]


var _goes_with := [0.0]                                          # how far you were from where one has the cart, while it rolled
var _bent := [INF]                                               # and how low your eyes were
var _tips := [INF]                                               # and how near the shafts' ends came to something


## Do you stay between the shafts, or before the rope, while a cart rolls?
func _with_it() -> void:
	var j := f._job as RoadJob
	var r: RolledCart = r_().roll if r_().roll and r_().roll.on else t.rolls if t.rolls.on else null
	if r == null or r.who != c.peer or j == null or absf(r.v) < 0.05:
		return
	var off := c.place.distance_to(j.spot())
	if off > _goes_with[0]:
		_goes_with = [off, r.name, r.l, r.path.long(), r.v, r.path.way(r.l)]
	var high := c.head.y - Clearing.high(c.place)
	if high < _bent[0]:
		_bent = [high, r.name, r.l, c.pitch]
	if r == t.rolls:                                          # and the two ends of the shafts: between trees, not into them
		for side: float in [-1.0, 1.0]:
			var tip := t.cart.on_shaft(3.1, side)
			var room := Coachman.land(Vector2(tip.x, tip.z))
			if room < _tips[0]:
				_tips = [room, side, Vector2(tip.x, tip.z), r.l, c.place]


func _process(_dt: float) -> void:
	_goes_along()
	if t and r_() and t.rolls:
		_with_it()
	if _eyes_too and Engine.get_process_frames() % 3 == 0:
		_eyes()


func _mind() -> void:
	super()
	if _measures and absf(t.s - _last) > 0.4:
		_last = t.s
		_measure()
	if r_().roll and r_().roll.on or r_().rope_of:
		_no_cross()


func _shapes() -> void:
	var kc := r_().cart()
	var shafts := t.cart.get_node("Shafts") as Node3D
	_arms = _shape(shafts.find_children("*", "MeshInstance3D", true, false), shafts.global_transform.affine_inverse())
	_first = _shape(t.cart.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return not shafts.is_ancestor_of(m)) + t.journey.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return t.journey._roof and t.journey._roof.is_ancestor_of(m)), t.cart.global_transform.affine_inverse())
	_second = _shape(kc.cart.find_children("*", "MeshInstance3D", true, false), kc.cart.global_transform.affine_inverse())
	for m: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.skin or kc.cart.is_ancestor_of(m) or r_().is_ancestor_of(m) or c.is_ancestor_of(m):
			continue
		var back := t.cart.global_transform.affine_inverse() * m.global_transform
		var box := back * m.mesh.get_aabb() if m.mesh else AABB(Vector3(99, 0, 0), Vector3.ZERO)
		if box.position.x < -1.2 and box.end.x > -3.2 and box.size.length() < 6.0 and absf(box.get_center().z) < 1.3 and box.end.y > 0.1:
			for p in _points(m, 0.04, back):
				if p.x < -1.2 and p.x > -3.4 and p.y > 0.15:
					_tail.append(p)
					_whose.append("%s/%s" % [m.get_parent().name, m.name])
	print("   %d points at the back of the first cart" % _tail.size())


func _says(what_: String, room: float, who: String, where_ := Vector3.INF) -> void:
	var key := "%s | %s" % [what_, who]
	if room < 0.30 and (not _least.has(key) or room < _least[key][0]):
		_least[key] = [snappedf(room, 0.001), snappedf(t.s, 0.1), where_.snapped(Vector3.ONE * 0.01), snappedf(where_.y - Clearing.high(Vector2(where_.x, where_.z)), 0.01) if where_ != Vector3.INF else 0.0]


func _measure() -> void:
	var kc := r_().cart()
	var shafts := (t.cart.get_node("Shafts") as Node3D).global_transform.affine_inverse()
	var a := t.cart.global_transform.affine_inverse()
	var b := kc.cart.global_transform.affine_inverse()
	var to := b * t.cart.global_transform
	var turned := absf(rad_to_deg(to.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.UP)))
	if turned > _bends[0]:
		_bends = [turned, t.s]
	for i in _tail.size():
		var q := to * _tail[i]
		if q.x > 3.0:
			continue
		if _room(_second, q) < 0.0:
			_says("food cart in", _room(_second, q), _whose[i], _tail[i])
		for w: float in [0.05, 0.10, 0.15, 0.20]:              # and how much nearer it could be
			if _room(_second, q - Vector3(w, 0, 0)) < 0.0:
				if w < _tail_near[0]:
					_tail_near = [w, t.s, _whose[i], _tail[i]]
				break
	var mid := t.cart.global_position.lerp(kc.cart.global_position, 0.5)
	for x in range(-8, 9):
		for z in range(-8, 9):
			var cell := Vector2i(floori(mid.x) + x, floori(mid.z) + z)
			if not _near.has(cell):
				continue
			var at := Vector3(cell.x + 0.5, mid.y, cell.y + 0.5)
			var in_first := absf((a * at).z) < 2.0 and absf((a * at).x) < 6.6
			var in_second := absf((b * at).z) < 2.2 and absf((b * at).x) < 3.6
			if not in_first and not in_second:
				continue
			for o: Node in _near[cell]:
				for p: Vector3 in _near[cell][o]:
					var q := a * p
					if in_first and q.y > 0.22:
						_says("its shafts", _room(_arms, shafts * p), _path(o), p)
						_says("first cart", _room(_first, q), _path(o), p)
						for h: Array in [["first horse", t.horse], ["second horse", r_().horse()]]:
							var g: Vector3 = (h[1] as Node3D).global_transform.affine_inverse() * p
							if absf(g.z) < 1.15 and g.y > 0.05 and g.y < 2.3 - 0.8 * float(g.z > -0.3):
								_says(h[0], absf(g.x) - 0.33, _path(o), p)
					q = b * p
					if in_second and q.y > 0.22:
						_says("food cart", _room(_second, q), _path(o), p)


func _path(n: Node) -> String:
	var up_ := str(main.get_path_to(n)).split("/")
	return "/".join(up_.slice(maxi(0, up_.size() - 3)))


func _on_a_cart(p: Vector3) -> bool:
	for a: Transform3D in [t.cart.global_transform, r_().cart().cart.global_transform]:
		var q := a.affine_inverse() * p
		if absf(q.x) < 3.2 and absf(q.z) < 1.3 and q.y > 0.15 and q.y < 2.8:
			return true
	return p.is_zero_approx()


## what stands beside these places and over them
func _stands_beside(all_: Array) -> void:
	_near.clear()
	var near := {}
	var was: Vector2 = all_[0]
	for to: Vector2 in all_:
		for i in ceili(was.distance_to(to)) + 1:
			var p := was.move_toward(to, i)
			for x in range(-7, 8):
				for z in range(-7, 8):
					if Vector2(x, z).length() < 7.0:
						near[Vector2i(roundi(p.x * 2.0) + x, roundi(p.y * 2.0) + z)] = true
		was = to
	var ok := func(p: Vector3) -> bool:
		if not near.has(Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))):
			return false
		var y := p.y - Clearing.high(Vector2(p.x, p.z))
		return y > 0.45 and y < 2.7                           # flowers and kerbs go under them
	var mine: Array[Node] = [t.journey, t, t.horse, r_().horse(), t.cart, r_().cart().cart, r_(), k.get_node("Stable")]
	for n in main.find_children("*", "GeometryInstance3D", true, false):
		var o := n as GeometryInstance3D
		if not o.is_visible_in_tree() or mine.any(func(x: Node) -> bool: return x == o or x.is_ancestor_of(o)):
			continue
		if o is MeshInstance3D and (o as MeshInstance3D).mesh is QuadMesh or String(o.name).begins_with("Low_") or String(o.get_path()).contains("/Villagers/") or String(o.name).begins_with("Gate_"):
			continue                                             # light round a lantern, the land from far away, and the leaves that swing open
		var up_ := o.get_parent()
		var moves := false
		while up_ and up_ != main:
			moves = moves or up_.name == "Kitchen" and _on_a_cart(o.global_position) or up_ is Item or up_ is Cook or up_ is Skeleton3D
			up_ = up_.get_parent()
		if moves or o is GPUParticles3D or o is CPUParticles3D:
			continue
		var all := PackedVector3Array()
		if o is MeshInstance3D and (o as MeshInstance3D).skin == null:
			var box := o.global_transform * (o as MeshInstance3D).get_aabb()
			var hits := false
			for x in range(int(box.position.x * 2.0) - 1, int(box.end.x * 2.0) + 2):
				for z in range(int(box.position.z * 2.0) - 1, int(box.end.z * 2.0) + 2):
					hits = hits or near.has(Vector2i(x, z))
			if hits:
				all = _points(o, 0.12, o.global_transform, ok)
		elif o is MultiMeshInstance3D and (o as MultiMeshInstance3D).multimesh and (o as MultiMeshInstance3D).multimesh.mesh:
			var mm := (o as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var at := o.global_transform * mm.get_instance_transform(i)
				var box := at * mm.mesh.get_aabb()
				var hits := false
				for x in range(int(box.position.x * 2.0), int(box.end.x * 2.0) + 2):
					for z in range(int(box.position.z * 2.0), int(box.end.z * 2.0) + 2):
						hits = hits or near.has(Vector2i(x, z))
				if hits:
					for q in mm.mesh.get_surface_count():
						var a := mm.mesh.surface_get_arrays(q)
						_spread(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(), at, 0.12, ok, all)
		for p in all:
			if ok.call(p):
				var cell := Vector2i(floori(p.x), floori(p.z))
				if not _near.has(cell):
					_near[cell] = {}
				if not _near[cell].has(o):
					_near[cell][o] = {}
				_near[cell][o][p.snapped(Vector3.ONE * 0.06)] = true
	var many := 0
	for cell: Vector2i in _near:
		for o: Node in _near[cell]:
			_near[cell][o] = PackedVector3Array(_near[cell][o].keys())
			many += _near[cell][o].size()
	print("   %d points beside the way" % many)


## both carts and both horses ready, the first cart so far along its way
func ready_(at := Travel.START) -> void:
	_packed(at)
	await secs(0.4)


## From how far out the food cart finds to the hook, straight on from the camp:   ways_out
func ways_out() -> void:
	c.place = Vector2(3.0, 3.0)
	await ready_()
	check("ready", t.ready_to_go(), t.holds_us())
	for out: float in [4.0, 5.0, 5.5, 6.0, 6.5, 7.0, 7.5, 8.0, 9.0, 10.0, 11.0, 12.0]:
		t.s = Travel.START + out
		await frames(4)
		var n := 0
		var r := r_().roll
		while r.plan == null and not r.none and n < 900:
			n += 1
			await get_tree().process_frame
		var to := r.there().origin
		var d := r.there().basis.x
		print("OUT %.1f goal %d to %s looks %s: %s %.1f m after %d frames, room %s" % [out, r.goal(), Vector2(to.x, to.z).snapped(Vector2.ONE * 0.01), Vector2(d.x, d.z).snapped(Vector2.ONE * 0.01), "yes" if r.plan else "NO", r.plan.long() if r.plan else -1.0, n, [-1.4, -0.5, 0.5, 1.4].map(func(e: float) -> float: return snappedf(r._eyes.room(Vector2(to.x + d.x * e, to.z + d.z * e)), 0.01))])


## Both horses are harnessed, and then you rather stay
## only the harnessing, from one side and from the other:   pairs
func pairs() -> void:
	for from: Vector2 in [Vector2(2.6, -2.4), Vector2(2.6, 2.4), Vector2(6.5, 0.6)]:
		_packed(Travel.START)
		t.hitched = false
		t.reins = false
		r_().let_out()
		r_().cart().high = 0.0
		var b := t.cart.global_transform * Vector3(from.x, 0, from.y)
		c.place = Vector2(b.x, b.z)
		await secs(0.5)
		await see(t.cart.on_shaft(1.6, signf(from.y)))
		print("FROM ", from)
		await pair_()


func stays_here() -> void:
	await pack_()
	await roof_()
	await go_to(2.6, -2.4, t.cart.on_shaft(1.6, -1.0))
	await pair_()
	await turn_(false)
	var end := r_().traces[0].grip(0.3 * r_().traces[0].outer())       # its middle is behind the sign
	await go_to(2.3, -1.7, end)
	await see(end)
	await secs(0.2)
	check("they can be let out again", job_() == "a_travel_undo.gd", [job_(), how()])
	var out := await hold(end, func() -> bool: return not r_().tied and not t.hitched, 5.0)
	check("both are out in one short hold", out > 0.0 and out < 3.0, out)
	check("and nothing jumped", smooth(), fastest)
	say_("OUT")
	await secs(1.0)
	await roof_(false)
	await secs(0.5)
	var n := 0
	while (t._calls != 0 or r_()._calls != 0) and n < 1500:
		n += 1
		await get_tree().process_frame
	check("the kitchen is the camp's again", not r_().two() and not r_()._shown, [r_().two(), t._calls, r_()._calls])
	check("the sign says CAMP: both horses are at their places", not t.harnessed() and t.horse.position.distance_to(Places.at("horse").origin) < 0.05 and r_().horse().position.distance_to(KitchenComes.STALL) < 0.05, [n, t.horse.position, r_().horse().position])


## Home again with both: the kitchen first, then the first cart, the roof up, poles and pot
func home2_() -> void:
	await turn_(false)
	var n := 0
	while r_().roll.plan == null and not r_().roll.none and n < 900:
		n += 1
		await get_tree().process_frame
	check("there is a way home for the kitchen", r_().roll.plan != null and r_().roll.goal() < 0, [n, r_().roll.goal(), r_().roll.plan.long() if r_().roll.plan else 0.0, r_().roll.here().origin])
	say_("BACK")
	if r_().roll.plan == null:
		return
	_eyes_too = true
	_seen_from = [INF]
	var secs_ := await hold(r_().roll.here() * Vector3(1.2, 0.7, 0), func() -> bool: return not r_().rolled(), 26.0)
	check("my eyes stay out of the horses", _seen_from[0] > 0.10, _seen_from)
	_seen_from = [INF]
	check("I go with it", _goes_with[0] < 0.22, [_goes_with, _bent])
	_goes_with = [0.0]
	_bent = [INF]
	check("the kitchen is at its place in one hold", secs_ > 0.0, [snappedf(secs_, 0.1), how(), r_().roll.l])
	check("and nothing jumped", smooth(), fastest)
	say_("KITCHEN HOME")
	await secs(0.6)
	await rolls_home_()


func rolls_home_() -> void:
	await turn_(false)
	var n := 0
	while t.rolls.plan == null and not t.rolls.none and n < 900:
		n += 1
		await get_tree().process_frame
	check("there is a way home for the first cart", t.rolls.plan != null, [n, t.rolls.plan.long() if t.rolls.plan else 0.0, t._pose.origin])
	if t.rolls.plan == null:
		return
	_eyes_too = true
	var secs_ := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 20.0)
	_eyes_too = false
	check("my eyes stay out of the horses", _seen_from[0] > 0.10, _seen_from)
	_seen_from = [INF]
	check("I stay between its shafts", _goes_with[0] < 0.22, [_goes_with, _bent])
	check("and their ends stay out of the trees", _tips[0] > -0.65, _tips)              # a whole cart needs 0.80 to 1.08 more than one shaft
	_goes_with = [0.0]
	_bent = [INF]
	check("the first cart is home in one hold", secs_ > 0.0, [snappedf(secs_, 0.1), how(), t.rolls.l, t.rolls.on])
	check("and nothing jumped", smooth(), fastest)
	say_("CART HOME")
	await secs(1.0)
	check("it stands exactly where it stood", t.cart.global_transform.is_equal_approx(t.base()) and t.shaft == 0.0, [t.cart.global_transform, t.base(), t.shaft])
	await roof_(false, Vector2(0.4, 1.9))
	check("the kitchen is the camp's again", not r_().two() and not r_()._shown and k.tables[0].at == Vector2.ZERO, [r_().two(), k.tables[0].at])
	n = 0
	while (t._calls != 0 or r_()._calls != 0) and n < 1500:
		n += 1
		await get_tree().process_frame
	check("both horses are at their places", t.horse.position.distance_to(Places.at("horse").origin) < 0.05 and r_().horse().position.distance_to(KitchenComes.STALL) < 0.05, [n, t.horse.position, r_().horse().position])
	await go_to(1.0, -1.7, t.poles.global_transform * Vector3(0, 1.1, 0))
	await sets_up_()
	check("over the fire again", t.home() and t.stands() and t.pot.where == "chain", how())


## only the way back:   back2
func back2() -> void:
	await at_place(Vector2(3.0, 3.6), Vector2(-1, 0))
	await down_()
	r_().hooked_at = t.s - 5.0                                # as if they had been away
	none_left()
	await home2_()


## From which places in and round the camp both can be brought home: only looked for, not gone
func ways_back2() -> void:
	t._around(Vector2(-3, 6))
	for z in range(-12, 24):
		var row := ""
		for x in range(-36, 40):
			var r := t.coach.room(Vector2(x * 0.5, z))
			row += "." if r > 0.1 else "+" if r > -0.05 else "#"
		print("MAP %4d %s" % [z, row])
	for at: Array in [[Vector2(-5.1, 7.6), Vector2(0, -1)], [Vector2(-5.0, 5.5), Vector2(0, -1)], [Vector2(-1.0, 3.6), Vector2(-1, 0)], [Vector2(3.0, 3.6), Vector2(-1, 0)], [Vector2(-5.6, 7.0), Vector2(0, 1)], [Vector2(-5.6, 12.0), Vector2(0, 1)],
			[Vector2(-9.5, 3.8), Vector2(1, 0)], [Vector2(-2.0, 3.8), Vector2(1, 0)], [Vector2(4.0, 3.8), Vector2(1, 0)], [Vector2(-3.0, -5.0), Vector2(-1, 0)], [Vector2(5.0, 9.0), Vector2(-1, 0)], [Vector2(-2.0, 9.0), Vector2(-1, 0)], [Vector2(6.0, 12.0), Vector2(-0.7, -0.7)]]:
		if OS.has_environment("AT") and str(at[0]) != str(_ats(OS.get_environment("AT"))):
			continue
		await at_place(at[0], at[1])
		await turn_(false)
		await down_()
		r_().hooked_at = t.s - 5.0
		var n := 0
		while r_().roll.plan == null and not r_().roll.none and n < 900:
			n += 1
			await get_tree().process_frame
		var h := r_().roll.here().origin
		if r_().roll.plan and OS.has_environment("ALSO"):     # and the first one after it
			var took := await hold(r_().roll.here() * Vector3(1.2, 0.7, 0), func() -> bool: return not r_().rolled(), 26.0)
			print("BACK   kitchen %.1f s, now %s, roll on %s who %d l %.1f of %.1f, %s, %s" % [took, how(), r_().roll.on, r_().roll.who, r_().roll.l, r_().roll.path.long() if r_().roll.path else -1.0, r_().roll.here().origin, smooth()])
			await secs(1.0)
			n = 0
			while t.rolls.plan == null and not t.rolls.none and n < 900:
				n += 1
				await get_tree().process_frame
			print("BACK   and the first one: %s %.1f m, %d frames, away %.1f" % ["yes" if t.rolls.plan else "NO", t.rolls.plan.long() if t.rolls.plan else -1.0, n, t._pose.origin.distance_to(t.base().origin)])
		print("BACK first at %s to %s, kitchen at %s: %s goal %d, %.1f m, %d frames" % [at[0], at[1], Vector2(h.x, h.z).snapped(Vector2.ONE * 0.1), "yes" if r_().roll.plan else "NO", r_().roll.goal(), r_().roll.plan.long() if r_().roll.plan else -1.0, n])


func _ats(w: String) -> Vector2:
	return Vector2(w.get_slice(",", 0).to_float(), w.get_slice(",", 1).to_float())


# ------------------------------------------------------------ pictures

## through your own eyes, all in one: pack, roof, both horses, up, out, down, hook on:   film own
func film_own() -> void:
	c.place = Vector2(1.6, -3.0)
	await see(leg_(), 0.8)
	roll(true)
	await secs(0.5)
	await pack_()
	await go_to(0.4, 1.9 if c.place.y > 0.0 else -1.9, edge_())
	await see(edge_(), 0.4)
	await hold(edge_(), func() -> bool: return r_().cart().high == 0.0, 9.0)
	await secs(0.3)
	await go_to(2.6, -2.4, t.cart.on_shaft(1.6, -1.0))
	await pair_()
	await sit_()
	await keys(0, -1, 2.6)
	await down_()
	await hook_()
	await secs(0.6)
	roll(false)


## the same from beside, at every step from where its hands can be seen:   film beside
func film_beside() -> void:
	c.place = Vector2(0.4, 1.9)
	await ready_()
	r_().cart().high = 1.0
	await secs(0.5)
	_outside()
	cam.fov = 45
	_from(Vector3(1.9, 1.9, 4.2), Vector3(0.3, 1.2, 1.4))
	roll(true)
	await see(edge_())
	await hold(edge_(), func() -> bool: return r_().cart().high == 0.0, 9.0)
	await secs(0.3)
	var g := t.cart.global_transform
	_from(g * Vector3(4.9, 2.1, -3.1), g * Vector3(2.7, 0.8, -0.2))
	var by := g * Vector3(2.6, 0, -2.4)
	c.place = Vector2(by.x, by.z)
	await see(t.cart.on_shaft(1.6, -1.0))
	await pair_()
	await sit_()
	await keys(0, -1, 2.6)
	await down_()
	var h := t.cart.global_transform
	_from(h * Vector3(-3.4, 2.6, 5.2), h * Vector3(-3.6, 0.6, 0))
	await hook_()
	await secs(0.6)
	roll(false)


func _from(at: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(at, to)


## home again with both, own eyes:   film home
func film_home() -> void:
	await at_place(Vector2(3.0, 3.6), Vector2(-1, 0))
	await down_()
	r_().hooked_at = t.s - 5.0
	roll(true)
	await home2_()
	await secs(1.0)
	roll(false)


## the same from high up:   film home_high
func film_home_high() -> void:
	await at_place(Vector2(3.0, 3.6), Vector2(-1, 0))
	await down_()
	r_().hooked_at = t.s - 5.0
	_outside()
	cam.fov = 60
	_from(Vector3(3.5, 6.5, 8.5), Vector3(-3.0, 0.3, 0.6))
	roll(true)
	await home2_()
	await secs(1.0)
	roll(false)


## what is left where the kitchen stood:   film left   (LEFT=1: put there, not driven)
func film_left() -> void:
	if OS.has_environment("LEFT"):
		await at_place(Vector2(3.0, 3.6), Vector2(-1, 0))
		await down_()
	else:
		await packs()
		await sit_()
		await keys(0, -1, 2.6)
		await down_()
		await hook_()
	c.place = Vector2(0.5, -3.2)
	await secs(0.3)
	none_left()
	await see(Vector3(0, 0.9, 0))
	roll(true)
	await secs(1.0)
	roll(false)



## over the bridge into the village with both, as the driver sees it:   film drive   (FROM metres of the lane, SECS)
func film_drive() -> void:
	var from := float(OS.get_environment("FROM")) if OS.has_environment("FROM") else 30.0
	var there := lane(from, from + 90.0)
	await at_place(there[0], there[1] - there[0])
	await secs(1.0)
	roll(true)
	await follow(there.slice(2), false, 3.0, float(OS.get_environment("SECS")) if OS.has_environment("SECS") else 14.0, false)
	roll(false)


## the same drive, seen from beside the lane: both carts go by, and into the street:   film drive_out
func film_drive_out() -> void:
	var from := float(OS.get_environment("FROM")) if OS.has_environment("FROM") else 30.0
	var there := lane(from, from + 90.0)
	await at_place(there[0], there[1] - there[0])
	c._dress_up()                                             # from out here one sees who drives, and two friends with them
	for n in 2:
		k.add_cook(70 + n, n + 1, "")
		k.cooks[70 + n].place = c.place
		t._do_sit(70 + n, n + 1)
		k.cooks[70 + n].yaw = t.seat_at(n + 1).basis.get_euler().y
	_outside()
	cam.fov = 50
	_beside_them = 1.0
	await secs(1.0)
	roll(true)
	await follow(there.slice(2), false, 3.0, float(OS.get_environment("SECS")) if OS.has_environment("SECS") else 14.0, false)
	roll(false)


var _beside_them := 0.0


## the camera goes along, a little behind them and to the side, higher than the roofs
func _goes_along() -> void:
	if _beside_them == 0.0:
		return
	var mid := (t.cart.global_position + r_().cart().cart.global_position) * 0.5
	var from := r_().cart().cart.global_position
	var to := (t.cart.global_position - from).slide(Vector3.UP).normalized()
	_goes_to = to if _goes_to == Vector3.ZERO else _goes_to.lerp(to, 1.0 - exp(-1.6 * get_process_delta_time())).normalized()
	var side := _goes_to.cross(Vector3.UP)
	if OS.has_environment("AHEAD"):                            # from before them
		cam.look_at_from_position(mid + _goes_to * 9.6 + side * -5.0 + Vector3.UP * 2.5, mid + _goes_to * 3.4 + Vector3.UP * 1.0)
	else:
		cam.look_at_from_position(mid - _goes_to * 7.5 + side * -4.4 + Vector3.UP * 4.4, mid + _goes_to * 2.4 + Vector3.UP * 0.8)
	c.runner.follow(get_process_delta_time())                  # a figure of one's own does not move by itself


var _goes_to := Vector3.ZERO


## only the first cart rolled home, own eyes; the kitchen has stayed there:   film rolls
func film_rolls() -> void:
	await pack_()
	await roof_()
	await go_to(2.6, -2.4, t.cart.on_shaft(1.6, -1.0))
	await pair_()
	await sit_()
	await follow([Vector2(4, 3), Vector2(1, 4), Vector2(-3, 4)], false, 2.5, 20.0)
	await down_()
	print("SEE ", how())
	roll(true)
	await rolls_home_()
	roll(false)


## The sign beside the harnessed horses, from several places: OUT=folder
func looks_sign() -> void:
	var dir := OS.get_environment("OUT")
	await pack_()
	await roof_()
	await go_to(2.6, -2.4, t.cart.on_shaft(1.6, -1.0))
	await pair_()
	await turn_(false)
	main.hud.visible = true
	hour(16.0)
	for z: float in [-1.0, 1.0]:
		var bar := r_().traces[0 if z < 0.0 else 1]
		await go_to(2.3, 1.7 * z, bar.grip(0.0))
		for x: float in [-0.3, 0.0, 0.3]:
			await see(bar.grip(x))
			await secs(0.2)
			print("LOOKS z %.0f bar %.1f -> %s  bar at %s, sign at %s" % [z, x, job_(), t.cart.to_local(bar.grip(x)), CampSign.AT])
			await _snap(dir + "/bar_%s_%d.png" % ["near" if z < 0.0 else "far", roundi(x * 10.0)], Vector3.INF, Vector3.ZERO)
	c.place = Vector2(0, 12)
	_outside()
	cam.make_current()
	main.view.use_camera(cam)
	for shot: Array in [["out1", Vector3(3.4, 1.9, -2.6), Vector3(2.0, 0.9, -0.5)], ["out2", Vector3(2.1, 2.9, -1.0), Vector3(2.1, 0.9, -0.3)], ["out3", Vector3(2.1, 0.7, -2.2), Vector3(2.1, 0.9, 0)]]:
		await _snap(dir + "/%s.png" % shot[0], shot[1], shot[2])
