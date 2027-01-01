extends Node
## How a cook gets around, throws, catches and shoves:   godot --headless --fixed-fps 60 res://tests/moving.tscn

var main := Main.new()
var k: Kitchen
var f: FlatHands
var c: Cook
var bad := 0
var good := 0
var _gap := 0.0                  # the most a hand was ever away from what it holds, as drawn
var _slip := 0.0                 # the most it ever moved on what it holds from one picture to the next: a fist may wander along a handle, slowly
var _seat := Vector3.INF


## last of all in a frame, when everything stands where it will be drawn
func _process(_dt: float) -> void:
	if c and f.hand().held:
		_gap = maxf(_gap, f.hand().shown.origin.distance_to(f.hand().held.global_transform * f.hand().grip.origin))
		var seat := f.hand().held.global_transform.affine_inverse() * f.hand().shown.origin
		_slip = maxf(_slip, seat.distance_to(_seat) if _seat != Vector3.INF else 0.0)
		_seat = seat
	else:
		_seat = Vector3.INF


func _ready() -> void:
	process_priority = 1000
	if old_table():
		OnTable.before()
	_early()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.big_soup(k)
	if old_table():
		OnTable.loose(k)
	f = k.flat
	c = k.my_cook()
	await wait(0.5)
	var only := OS.get_cmdline_user_args()
	for t: Callable in tests():
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		f.walk = Vector2.ZERO
		f.sprint = false
		f.grip = false
		await wait(0.4)
		if f.hand().held:
			k.release(f.other()) if f.other().held else null
			k.release(f.hand())
		k.tidy()
		await wait(0.6)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## The checks in this file were written for the counter of 0.11. Those that build on it have the real one, unless they say so
func old_table() -> bool:
	return (get_script() as Script).resource_path.ends_with("/moving.gd")


func tests() -> Array[Callable]:
	return [_running, _jumping, _over_a_log, _on_a_log, _through_the_pool, _through_the_pond, _off_the_jetty, _walking_off, _with_a_bowl, _throwing, _hurling, _on_the_ground, _catching, _shoving, _by_finger, _coming_back]


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func thing(kind: String, nth := 0) -> Item:
	for it in k.items:
		if it.kind == kind:
			if nth == 0:
				return it
			nth -= 1
	return null


## stands somewhere, still, looking at a point
func stand(x: float, z: float, at: Vector3) -> void:
	c.stride = Stride.new()
	c.place = Vector2(x, z)
	c.stride.feet = Clearing.high(c.place)
	c._bend = Vector3.ZERO
	await wait(0.05)
	f.look_to(at)
	await wait(0.1)


func click() -> void:
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.02)


func take(it: Item) -> void:
	await stand(it.global_position.x, -1.10, it.global_position)
	f.look_to(it.global_position)
	await wait(0.1)
	await click()
	await wait(0.6)


func _running() -> void:
	await stand(-4.0, 1.5, Vector3(4.0, 1.6, 1.5))
	f.walk = Vector2(0, -1)
	var t := 0.0
	while c.stride.v.length() < Stride.RUN * 0.9 and t < 1.0:
		await get_tree().process_frame
		t += 1.0 / 60
	check("up to speed at once", t < 0.14, t)
	await wait(0.5)
	check("runs", absf(c.stride.v.length() - Stride.RUN) < 0.1, c.stride.v.length())
	var at := c.place
	f.walk = Vector2.ZERO
	await wait(0.5)
	check("and stops where you mean to", c.place.distance_to(at) < 0.32 and c.stride.v == Vector2.ZERO, c.place.distance_to(at))
	await stand(-5.0, 1.5, Vector3(4.0, 1.6, 1.5))
	f.walk = Vector2(0, -1)
	f.sprint = true
	await wait(0.8)
	check("sprints", c.stride.v.length() > Stride.SPRINT - 0.2, c.stride.v.length())
	at = c.place
	f.walk = Vector2.ZERO
	await wait(0.8)
	var slid := c.place.distance_to(at)
	check("and stands within a step", slid > 0.2 and slid < 0.65, slid)


func _jumping() -> void:
	await stand(-3.5, 1.5, Vector3(4.0, 1.6, 1.5))
	f.hop = true
	var top := 0.0
	var t := 0.0
	for i in 60:
		await get_tree().process_frame
		top = maxf(top, c.air)
		t += 1.0 / 60 if c.air > 0.01 else 0.0
	check("jumps", absf(top - Stride.JUMP) < 0.06, "%.2f m, %.2f s" % [top, t])
	check("and lands", c.stride.standing and c.air == 0.0)


## Hassan: "i should walk over anything". `most`: how fast the eyes went up or down at the worst, metres a second
func _cross(from: Vector2, to: Vector2, secs: float) -> Dictionary:
	await stand(from.x, from.y, Vector3(to.x, 1.4, to.y))
	c.yaw = atan2(from.x - to.x, from.y - to.y)
	c.pitch = -0.2
	await wait(0.7)
	var way := (to - from).normalized()
	var out := {high = -INF, low = INF, dry = INF, still = 0.0}
	_gap = 0.0
	_slip = 0.0
	f.walk = Vector2(0, -1)
	var t := 0.0
	while t < secs and (c.place - from).dot(way) < from.distance_to(to):
		var was := c.place
		await get_tree().process_frame
		t += 1.0 / 60
		out.high = maxf(out.high, c.stride.feet)
		out.low = minf(out.low, c.stride.feet)
		out.still += 1.0 / 60 if c.place.distance_to(was) < 0.004 else 0.0
		for h: Hand in c.hands:
			var y := Clearing.water_at(Vector2(h.shown.origin.x, h.shown.origin.z))
			out.dry = minf(out.dry, h.shown.origin.y - y)
			if h.held:
				out.dry = minf(out.dry, h.held.global_position.y - y)
	f.walk = Vector2.ZERO
	await wait(0.5)
	out.there = (c.place - from).dot(way) >= from.distance_to(to) - 0.1
	out.secs = t
	return out


func _over_a_log() -> void:
	for b: Dictionary in Clearing.camp().bars:
		var mid := Vector2(b.a[0] + b.b[0], b.a[2] + b.b[2]) * 0.5
		var out: Vector2 = Vector2(b.b[2] - b.a[2], b.a[0] - b.b[0]).normalized() * (b.r + 0.95)
		var free := true                                       # some lie so close to a station or a trunk that nobody comes from there
		for q: Vector2 in [mid + out, mid - out]:
			free = free and k.way_for(q, q, Clearing.bed(q)).distance_to(q) < 0.02 and not k.by_work(q, 0.3)
		if not free or b.r < 0.2:
			continue
		for side: float in [1.0, -1.0]:
			var ground := Clearing.bed(mid + out * side)
			var r := await _cross(mid + out * side, mid - out * side, 3.0)
			check("walks over the log at %.1f %.1f, %.2f m high" % [mid.x, mid.y, (b.a[1] + b.b[1]) * 0.5 + b.r - ground], r.there and c.stride.standing and r.still < 0.2, r)
	for s: Array in Clearing.camp().circles:
		if s.size() > 3 and k.way_for(Vector2.ZERO, Vector2(s[0], s[1]), s[3]).distance_to(Vector2(s[0], s[1])) < 0.02:
			var at := Vector2(s[0], s[1])
			for i in 4:
				var out: Vector2 = Vector2.from_angle(i * PI / 4) * (s[2] + 0.75)
				if k.way_for(at, at + out, Clearing.bed(at + out)).distance_to(at + out) < 0.02 and k.way_for(at, at - out, Clearing.bed(at - out)).distance_to(at - out) < 0.02:
					var r := await _cross(at + out, at - out, 3.0)
					check("walks over the stone or stump at %.1f %.1f" % [at.x, at.y], r.there and r.high > s[3] - 0.12 and c.stride.standing, r)
					break


## with a full pot, there and back
func _through_the_pool() -> void:
	var l: Liquids = k.get_node("Liquids")
	var pot := thing("pot")
	l.brews[pot.id] = Brew.new({water = Hollow.of(pot).room * 0.8}, 40.0)
	k.grab(f.hand(), pot, Grips.best(pot.card, f.hand().side, Vector3(0.12, 0.1, 0), Vector3(0, 0, 1)))
	await wait(0.6)
	check("has the pot", f.hand().held == pot, f.hand().held)
	var pool: Array = Clearing.camp().water.pool
	var a := Vector2(pool[0] - 0.75, pool[1] + 1.75)
	var b := Vector2(pool[0] + 0.75, pool[1] - 1.75)
	var full: float = l.brews[pot.id].amount()
	await _cross(Vector2(-4.0, 1.9), Vector2(0.4, 1.9), 3.0)
	var lost_dry: float = full - l.brews[pot.id].amount()
	for way: Array in [[a, b], [b, a]]:
		full = l.brews[pot.id].amount()
		var r := await _cross(way[0], way[1], 4.0)
		check("walks through the pool behind the cart", r.there and r.low < float(Clearing.camp().water.level) - 0.15, r)
		check("the hands and the pot stay above the water", r.dry > 0.12, r.dry)
		check("the hand stays on the pot's handle", _gap < 0.07 and _slip < 0.006, [_gap, _slip])
		check("and no more slops out than on dry ground", full - l.brews[pot.id].amount() < lost_dry + 5.0, [full - l.brews[pot.id].amount(), lost_dry])
	await stand(pool[0], pool[1], Vector3(0, 1, 0))
	await wait(0.4)
	check("one can stand in the middle of it", c.place.distance_to(Vector2(pool[0], pool[1])) < 0.02 and c.stride.standing and c.stride.feet < float(Clearing.camp().water.level) - 0.2, [c.place, c.stride.feet])


func _through_the_pond() -> void:
	var level: float = Clearing.camp().pond.level
	var r := await _cross(Vector2(-17.0, 0.5), Vector2(-31.0, -4.0), 14.0)
	check("wades out to the island", r.there and r.low > level - Clearing.WAIST - 0.02 and r.low < level - Clearing.WAIST + 0.1, r)
	check("in to the waist, and the hands stay dry", r.dry > 0.05, r.dry)
	r = await _cross(Vector2(-39.5, -4.5), Vector2(-52.6, -4.5), 14.0)
	check("and on to the far shore", r.there and c.stride.feet > level - 0.3, [r, c.stride.feet])


## walks off the side of the jetty and gets out again
func _off_the_jetty() -> void:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var e := Vector2(j.to[0], j.to[1])
	var way := (e - a).normalized()
	var on := a.lerp(e, 0.7)
	var r := await _cross(on, on + way.orthogonal() * 3.0, 4.0)
	check("steps off the jetty into the pond", r.there and c.stride.standing and c.stride.feet < float(Clearing.camp().pond.level) - 0.1, [r, c.stride.feet])
	r = await _cross(c.place, a - way * 1.5, 8.0)
	check("and wades out again", r.there and c.stride.feet > float(Clearing.camp().pond.level), [r, c.stride.feet])


func _on_a_log() -> void:
	var b: Dictionary = Clearing.camp().bars[0]
	var mid := Vector3((b.a[0] + b.b[0]) / 2, 1.2, (b.a[2] + b.b[2]) / 2)
	await stand(mid.x - 1.35, mid.z - 0.9, mid)
	f.walk = Vector2(0, -1)
	await wait(0.12)
	f.hop = true
	await wait(0.13)
	f.hop = false
	var up := false
	for i in 40:
		await get_tree().process_frame
		if Vector2(mid.x, mid.z).distance_to(c.place) < 0.28:
			f.walk = Vector2.ZERO
			up = true
	await wait(0.5)
	check("you can jump on it", up and c.stride.standing and c.stride.feet > 0.35, [up, c.stride.feet, c.place, mid])
	f.walk = Vector2(0, -1)
	await wait(0.8)
	check("and off again", c.stride.feet < 0.2 and c.stride.standing, c.stride.feet)


func _walking_off() -> void:
	var d := thing("dough")
	await stand(d.global_position.x - 0.72, d.global_position.z, d.global_position + Vector3.UP * 0.05)      # it lies on the table at the cart's end
	f.grip = true
	await wait(0.5)
	check("kneads", f.state == FlatHands.WORK and f.job == "knead", [f.state, f.job])
	var at := c.place
	f.walk = Vector2(1, 0)
	await wait(0.4)
	check("walking away ends it", f.state == FlatHands.FREE and c.place.distance_to(at) > 0.4, [f.state, c.place.distance_to(at)])
	f.walk = Vector2.ZERO
	f.grip = false


func _with_a_bowl() -> void:
	var b := thing("bowl")
	await stand(b.global_position.x - 0.1, 1.05, b.global_position + Vector3(0, 0.05, 0))          # from the travelers' side: the manqal stands on the other
	await click()
	await wait(0.6)
	check("has the bowl", f.hand().held == b)
	var full := b.cargo.size()
	c.yaw = PI / 2
	c.pitch = -0.4
	f.walk = Vector2(0, -1)
	await wait(0.5)
	f.walk = Vector2.ZERO
	await wait(0.6)
	check("a run keeps the nuts in the bowl", b.cargo.size() == full, "%d of %d" % [b.cargo.size(), full])
	var most := 0.0
	_gap = 0.0
	await stand(-1.0, 1.9, Vector3(4.0, 1.4, 1.9))
	f.walk = Vector2(0, -1)
	f.sprint = true
	for i in 90:
		await get_tree().process_frame
		if i == 45:
			f.walk = Vector2.ZERO
		most = maxf(most, b.global_basis.y.angle_to(Vector3.UP))
	check("the hand stays on it at full speed", _gap < 0.002, _gap)
	check("a sprint makes it lean, only a little", most > 0.03 and most < 0.16, most)
	f.look_to(Vector3(12, 3, 1.9))
	await wait(0.1)
	check("a mere click does not throw a full bowl", f.job in ["put", "eat"], f.job)
	await click()
	await wait(1.0)
	check("it is put down before you, upright and full", f.hand().held == null and b.global_basis.y.y > 0.95 and k.riders(b).size() == full, [f.hand().held, b.global_position, k.riders(b).size(), full])


func _throwing() -> void:
	var pot := thing("cauldron")
	for n in 3:
		var it := thing(["carrot", "onion", "mushroom"][n], 1)
		await take(it)
		if f.hand().held != it:
			check("takes the " + it.kind, false, f.hand().held)
			continue
		await stand([0.0, 2.4, -2.2][n], Clearing.FIRE.z + [4.4, 2.6, 2.4][n], pot.global_position + Vector3.UP * 0.2)
		check("aims at the pot", f.job == "throw" and f.sure, [f.job, f.sure])
		await click()
		check("lets it fly", f.hand().held == null and it.pace().length() > 3.0, it.pace())
		await wait(1.6)
		var by := Vector2(it.global_position.x - pot.global_position.x, it.global_position.z - pot.global_position.z).length() if is_instance_valid(it) else 0.0
		check("the %s lands in the pot" % it.kind, by < pot.round_part(), [by, it.global_position, pot.global_position])
	var o := thing("carrot", 2)
	await take(o)
	await stand(0, 1.4, Vector3(-2.3, 0.0, 2.3))          # past the stand of the trays
	await click()
	await wait(1.0)
	check("on the ground where you aimed", Vector2(o.global_position.x + 2.3, o.global_position.z - 2.3).length() < 2.2 and o.global_position.y < 0.3, o.global_position)
	await wait(6.0)
	check("and there it stays", o.global_position.y < 0.3, o.global_position)
	await stand(o.global_position.x, o.global_position.z - 1.0, o.global_position)
	await click()
	await wait(0.6)
	check("one can pick it up again", f.hand().held == o, f.hand().held)
	await stand(0, 1.4, Vector3(-2.3, 0.0, 2.3))          # past the stand of the trays
	await click()
	await wait(1.5)
	o._lost = o.stays() - 0.2
	await wait(0.8)
	check("forgotten there it comes home", o.global_position.y > 0.9, o.global_position)


func fling(secs := 0.05) -> void:
	f.hurl = true
	await wait(secs)
	f.hurl = false


## the throwing button: everything flies, from everywhere, also what a click only puts down
func _hurling() -> void:
	var b := thing("bowl")
	await stand(b.global_position.x - 0.1, 1.05, b.global_position + Vector3(0, 0.05, 0))
	await click()
	await wait(0.6)
	var full := b.cargo.duplicate()
	check("has the full bowl", f.hand().held == b and full.size() > 0, [f.hand().held, full.size()])
	await stand(-1.0, 1.9, Vector3(4.0, 0.2, 5.0))
	await fling(0.6)
	check("it waits as long as the button is down", f.state == FlatHands.HURL and f.hand().held == b, f.state)
	await wait(0.10)
	check("and then it flies", f.hand().held == null and b.pace().length() > 3.0, b.pace())
	check("with all that was in it", full.all(func(o: Item) -> bool: return o.pace().length() > 2.0), full.map(func(o: Item) -> float: return o.pace().length()))
	await wait(1.5)
	check("about to where you looked", Vector2(b.global_position.x - 4.0, b.global_position.z - 5.0).length() < 2.6, b.global_position)
	var pot := thing("pot")
	await stand(pot.global_position.x, -1.10, pot.global_transform * Vector3(0.198, 0.13, 0))
	f.look_to(pot.global_transform * Vector3(0.198, 0.13, 0))
	await wait(0.1)
	await click()
	await wait(0.7)
	check("both hands have the pot", f.hand().held == pot and f.other().held == pot, [f.hand().held, f.other().held])
	await stand(-1.0, 1.9, Vector3(6.0, 0.2, 5.0))
	await fling()
	await wait(0.5)
	check("the pot flies too, but not far", f.hand().held == null and f.other().held == null, [f.hand().held, f.other().held])
	await wait(1.5)
	var far := Vector2(pot.global_position.x + 1.0, pot.global_position.z - 1.9).length()
	check("heavy things land near", far > 1.0 and far < 7.5, far)
	var o := thing("carrot", 1)
	await take(o)
	await fling()
	await wait(0.4)
	check("over the table as well", f.hand().held == null, f.hand().held)
	await fling()
	await wait(0.4)
	check("empty hands do nothing with it", f.state == FlatHands.FREE, f.state)
	var back := func() -> void:                              # it comes flying at your chest
		var fwd := -f.cook.facing().z
		o.global_position = f.cook.head + Vector3(fwd.x, 0, fwd.z).normalized() * 2.0 - Vector3.UP * 0.2
		o.fly(Vector3(-fwd.x * 6.0, 1.2, -fwd.z * 6.0), Vector3.ZERO)
	await stand(-3.0, 1.9, Vector3(0, 1.4, 1.9))
	back.call()
	await wait(0.6)
	check("what you threw away and bounces back doesn't end in your hand", f.hand().held == null, f.hand().held)
	await wait(2.6)
	back.call()
	await wait(0.6)
	check("later it can be caught like anything else", f.hand().held == o, f.hand().held)


## a click before your feet, and where nothing at all is
func _on_the_ground() -> void:
	var o := thing("carrot", 1)
	await take(o)
	await stand(1.6, 8.2, Vector3(2.7, 0.0, 8.2))
	check("on the ground a click puts it down", f.job in ["put", "eat"], f.job)
	await click()
	await wait(1.0)
	check("right there", f.hand().held == null and Vector2(o.global_position.x - 2.7, o.global_position.z - 8.2).length() < 0.2, o.global_position)
	o._lost = 500.0
	await wait(0.4)
	check("what you put down stays", o.global_position.y < 0.3, o.global_position)
	await stand(1.6, 8.2, o.global_position)
	await click()
	await wait(0.6)
	check("and comes up again", f.hand().held == o, f.hand().held)
	o._lost = 0.0
	var knife := thing("knife")
	k.release(f.hand())
	await wait(0.2)
	await take(knife)
	if f.hand().held != knife:
		knife.shelve(false)
		f.hand().grip = knife.easy_grip(1.0, Vector3.ZERO, Vector3.BACK)
		k.grab(f.hand(), knife, f.hand().grip)
		await wait(0.3)
	await stand(1.6, 8.2, Vector3(9.0, 1.5, 8.2))
	check("a tool never flies from a click", f.job == "put", f.job)
	await click()
	await wait(1.0)
	check("it goes down before you", f.hand().held == null and knife.global_position.distance_to(Vector3(1.6, 0, 8.2)) < 1.3, knife.global_position)


func _catching() -> void:
	var o := thing("onion", 0)
	await stand(-3.0, 1.9, Vector3(0, 1.4, 1.9))
	o.global_position = Vector3(0.5, 1.2, 1.9)
	o.fly(Vector3(-6.0, 2.6, 0.0), Vector3(0, 0, 5))
	await wait(1.0)
	check("an empty hand catches it", f.hand().held == o, [f.hand().held, o.global_position])
	var n := thing("onion", 1)
	await stand(-3.0, 1.9, Vector3(0, 1.4, 1.9))
	n.global_position = Vector3(0.5, 1.3, 1.9)
	n.fly(Vector3(-6.0, 2.6, 0.0), Vector3(0, 0, 5))
	await wait(1.0)
	check("the other one catches the next", [f.hand().held, f.other().held].has(o) and [f.hand().held, f.other().held].has(n), [f.hand().held, f.other().held])
	var m := thing("carrot", 1)
	var full: Array = [f.hand().held, f.other().held]
	await stand(-3.0, 1.9, Vector3(0, 1.4, 1.9))
	m.global_position = Vector3(0.5, 1.3, 1.9)
	m.fly(Vector3(-6.0, 2.6, 0.0), Vector3(0, 0, 5))
	for i in 42:
		await get_tree().process_frame
	check("two full ones let it bounce off", full == [f.hand().held, f.other().held] and m.global_position.x > -3.2, m.global_position)


func _shoving() -> void:
	var o := k.add_cook(77, 1, "Friend")
	o.place = Vector2(-1.0, 1.9)
	o.head = Vector3(-1.0, 1.64, 1.9)
	await stand(-2.2, 1.9, Vector3(-1.0, 1.4, 1.9))
	check("a friend in reach can be shoved", f.job == "shove", f.job)
	await click()
	check("and it counts once", f._again > 0.2, f._again)
	f.walk = Vector2(0, -1)
	await wait(0.8)
	check("you don't walk through each other", c.place.x < -1.0 - Stride.WIDE, c.place)
	f.walk = Vector2.ZERO
	await wait(0.2)
	var at := c.place
	k._feel_shove(1, Vector2(-Stride.SHOVE, 0))
	var top := 0.0
	for i in 40:
		await get_tree().process_frame
		top = maxf(top, c.air)
	check("a shove sends you off", c.place.distance_to(at) > 0.5 and top > 0.05, [c.place.distance_to(at), top])
	k.drop_cook(77)


func _finger(i: int, p: Vector2, down: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down > 0
	main.touch._unhandled_input(e)


func _drag(i: int, from: Vector2, to: Vector2, s: float) -> void:
	var n := int(s * 60)
	for j in n:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = from.lerp(to, (j + 1.0) / n)
		e.relative = (to - from) / n
		main.touch._unhandled_input(e)
		await get_tree().process_frame


func _on_glass(p: Vector3) -> Vector2:
	return c.camera.unproject_position(p) / Vector2(main.view.view.size) * main.view.size


func _by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var s := main.hud.stick_at()
	await stand(-1.6, 1.5, Vector3(4.0, 1.6, 1.5))
	_finger(0, s, 1)
	await _drag(0, s, s + Vector2(0, -main.hud.STICK), 0.1)
	await wait(0.4)
	check("the stick runs", absf(c.stride.v.length() - Stride.RUN) < 0.2, c.stride.v.length())
	await _drag(0, s + Vector2(0, -main.hud.STICK), s + Vector2(0, -main.hud.STICK * 1.5), 0.1)
	await wait(0.4)
	check("out over the ring it sprints", c.stride.v.length() > Stride.SPRINT - 0.3, c.stride.v.length())
	_finger(1, main.hud.jump_at(), 1)
	await wait(0.15)
	check("the arrow jumps, while the other thumb runs", c.air > 0.3 and c.stride.v.length() > 4.0, [c.air, c.stride.v.length()])
	_finger(1, main.hud.jump_at(), -1)
	_finger(0, s, -1)
	await wait(1.0)
	check("letting go stops you", c.stride.v == Vector2.ZERO, c.stride.v)
	var o := thing("carrot", 1)
	await stand(o.global_position.x, -1.10, o.global_position)
	var p := _on_glass(o.global_position)
	_finger(0, p, 1)
	await wait(0.08)
	_finger(0, p, -1)
	await wait(0.6)
	check("a tap takes a carrot", f.hand().held == o, f.hand().held)
	var pot := thing("cauldron")
	await stand(0.0, -1.10, pot.global_position + Vector3.UP * 0.2)
	p = _on_glass(pot.global_position + Vector3.UP * 0.25)
	_finger(0, p, 1)
	await wait(0.08)
	_finger(0, p, -1)
	await wait(1.6)
	var by := Vector2(o.global_position.x - pot.global_position.x, o.global_position.z - pot.global_position.z).length()
	check("a tap on the far pot throws it in", f.hand().held == null and by < pot.round_part(), [f.hand().held, by])
	var n := thing("onion", 1)
	await take(n)
	check("with something in the hand the throwing button is there", main.hud.can_throw())
	await stand(-1.0, 1.9, Vector3(4.0, 0.2, 5.0))
	_finger(0, main.hud.throw_at(), 1)
	await wait(0.08)
	_finger(0, main.hud.throw_at(), -1)
	await wait(0.4)
	check("and throws", f.hand().held == null and n.pace().length() > 2.0, [f.hand().held, n.pace()])
	check("then it is gone", not main.hud.can_throw())
	var g := thing("mushroom", 1)
	await take(g)
	await stand(0.6, 8.2, Vector3(2.7, 0.0, 8.2))
	p = _on_glass(Vector3(2.7, 0.0, 8.2))
	_finger(0, p, 1)
	for i in 10:                                             # a finger that isn't still, as fingers are
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.relative = Vector2(7, 3) * (1 if i % 2 else -1)
		e.position = p + e.relative
		main.touch._unhandled_input(e)
		await get_tree().process_frame
	_finger(0, p, -1)
	await wait(1.0)
	check("a wobbly tap on the ground is a tap: you go there, and keep what you hold", f.hand().held == g and c.place.distance_to(Vector2(2.7, 8.2)) < 0.4, [f.hand().held, c.place])
	await stand(2.7, 8.2, Vector3(3.5, 0.0, 8.2))
	p = _on_glass(Vector3(3.5, 0.0, 8.2))
	_finger(0, p, 1)
	await wait(0.5)
	check("a finger that stays eats it, a tap never does", f.working() and f.job == "eat", [f.state, f.job])
	_finger(0, p, -1)
	await wait(1.5)
	if f.hand().held:
		k.release(f.hand())
	await wait(0.3)
	var mate := k.add_cook(77, 1, "Friend")
	mate.place = Vector2(-1.0, 1.9)
	mate.head = Vector3(-1.0, 1.64, 1.9)
	await stand(-2.2, 1.9, Vector3(-1.0, 1.4, 1.9))
	var mid := main.view.size * 0.5
	_finger(0, mid, 1)
	await _drag(0, mid, mid + Vector2(200, 0), 0.3)
	_finger(0, mid + Vector2(200, 0), -1)
	await wait(0.1)
	check("looking around over a friend does not shove", f._again <= 0.0, f._again)
	await stand(-2.2, 1.9, Vector3(-1.0, 1.4, 1.9))
	_finger(0, mid, 1)
	await wait(0.08)
	_finger(0, mid, -1)
	await wait(0.1)
	check("a tap on a friend shoves", f._again > 0.2, f._again)
	k.drop_cook(77)
	main.touch.forget()
	main.touch.used = false
	main.hud.touch = false
	main.hud.cooking(true)


## The line broke, you are back already, and only now the host notices that the old line is dead and says so: your old cook must not go
## before the new one is there, the camera and the ink outline hang on it.
func _coming_back() -> void:
	var whole := k.whole()
	k._gone(k.me())
	await wait(0.2)
	check("your own old line going dead doesn't take you away", k.my_cook() != null and is_instance_valid(main.view.ink))
	main._joined(whole)
	await wait(0.2)
	c = k.my_cook()
	f = k.flat
	var ink: Variant = main.view.ink
	check("back again you see out of the new cook's eyes, outlines and all", is_instance_valid(ink) and ink.get_parent() == c.camera and c.camera.current)
	check("and it has hands to work with", f != null and f.cook == c and main.mouse.flat == f)


## before the kitchen is built
func _early() -> void:
	pass
