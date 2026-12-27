class_name Knitter
extends Neighbour
## Sits by the bread oven and crochets a scarf that nobody has a neck for. It took the cosy off its own teapot to have a hood. The oven makes it
## sleepy, but it would never admit that: when it wakes up it goes on twice as fast.

const STITCH := 1.5                        # stitches a second

var seat_at := Vector3.ZERO                # the middle of its seat, seat_high above the ground
var seat_high := 0.45
var basket: Node3D
var _fast := 0.0                           # 0 its hands rest .. 1 .. 2 in a hurry
var _fast_to := 0.0
var _loops := 0.0
var _wool: Array[MeshInstance3D] = []


func sits_at(seat_: Vector3, facing: float, high: float) -> void:
	seat_at = seat_
	seat_high = high
	lives_at(seat_ + Body.dir(facing) * (behind + 0.02), facing)
	has("work", VillageThings.part("Work"), LEFT, Transform3D(Basis.from_scale(Vector3(1.0, 1.25, 1.35)), Vector3(0.0, -0.01, 0.0)))
	has("hook", VillageThings.part("Hook"), RIGHT)
	var side := Basis(Vector3.UP, facing) * Vector3(0.50, 0, -0.06)
	var on := seat_ + side
	basket = leaves_out("basket", VillageThings.part("Basket"), Transform3D(Basis(Vector3.UP, facing - 0.35), Vector3(on.x, Clearing.high(Vector2(on.x, on.z)), on.z)))
	for i in 2:
		var w := MeshInstance3D.new()
		w.mesh = _strand()
		w.top_level = true
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
		_wool.append(w)
	_puts_away(true)


static func _strand() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0045
	c.bottom_radius = 0.0045
	c.height = 1.0
	c.radial_segments = 4
	c.rings = 0
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("83402c")
	m.roughness = 1.0
	m.metallic_specular = 0.0
	c.material = m
	return c


func _is_there_already() -> void:
	super()
	sit(seat_high)
	sitting = 0.999


## the work and the hook are in the pocket of its apron as long as it walks
func _puts_away(away: bool) -> void:
	pockets("work", away)
	pockets("hook", away)
	for w in _wool:
		w.visible = not away


func _process(dt: float) -> void:
	_fast = move_toward(_fast, _fast_to, dt * 3.0)
	_loops += dt * STITCH * _fast
	super(dt)
	if visible and _wool[0].visible:
		var a := mine(basket.global_transform * Vector3(-0.064, 0.175, 0.05))
		var b: Vector3 = mine(things.work.node.global_transform * Vector3(0.0, 0.10, 0.0))
		var low := (a + b) * 0.5 - Vector3(0, 0.07 - 0.05 * minf(_fast, 1.0), 0)
		_span(_wool[0], a, low)
		_span(_wool[1], low, b)


# ------------------------------------------------------------ crocheting

func _holds_work() -> Transform3D:
	return fist(LEFT, at_chest(Vector3(-0.095, -0.055 - belly, -0.34), Vector3(1, 0.10, 0.10), Vector3(0.05, -1, -0.25)))


## the hook goes in, takes the wool, turns, and comes out with it
func _hooks() -> Transform3D:
	var a := fposmod(_loops, 1.0) * TAU
	var much := minf(_fast, 1.0)
	var out := 0.034 * (0.5 - 0.5 * cos(a)) * much
	var b := puppet.turn[puppet.at.chest]
	var t := at_chest(Vector3(0.150 + out, -0.035 - belly + 0.016 * sin(a) * much, -0.355 + 0.012 * sin(a * 2.0) * much), Vector3(-1, 0.10 - 0.16 * sin(a) * much, -0.12), Vector3(-0.05, -1, -0.35))
	return fist(RIGHT, Transform3D(Basis(b * Vector3(1, 0, 0), -0.7 * sin(a) * much) * t.basis, t.origin))


func _at_work() -> Vector3:
	return things.work.node.global_position


func _begins(run: int) -> bool:
	if sitting < 1.0:
		if spot.distance_to(Vector3(home.x, 0, home.z)) > 0.1 or not turned() or absf(angle_difference(yaw, home_yaw)) > 0.1:
			walk(way_to(home), home_yaw)
			if not await _arrived(run): return false
		if _sit_way <= 0.0:
			sit(seat_high)
		if not await _until(func() -> bool: return sitting >= 1.0, run): return false
	if not things.work.node.visible:
		for s in 2:
			hands[s].go(_from_apron.bind(s), 0.5)
		if not await rest(0.55, run): return false
		_puts_away(false)
	close = Vector2(0.80, 0.62)
	hands[LEFT].go(_holds_work, 0.6, Vector3(0, 0.03, -0.05))
	hands[RIGHT].go(_hooks, 0.6, Vector3(0, 0.03, -0.05))
	see(_at_work)
	return await rest(0.7, run)


func _from_apron(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	return grip(s, by_chest(Vector3(k * 0.09, -0.24, -0.22 - belly)), Vector3(-k * 0.6, -1, -0.1), Vector3(0, 0.1, 1))


func _day(run: int) -> void:
	if not await _begins(run): return
	while _is_day():
		_fast_to = 1.0
		see(_at_work)
		if not await rest(_luck.randf_range(9.0, 18.0), run): return
		_fast_to = 0.0
		match _luck.randi() % 4:
			0: await _shows_it(run)
			1: await _tugs(run)
			2: await _counts(run)
			_: await _nods_off(run)
		if run != _run or not is_inside_tree(): return
	await _packs_up(run)


## holds it up and is pleased with it
func _shows_it(run: int) -> void:
	hands[LEFT].go(func() -> Transform3D: return fist(LEFT, at_chest(Vector3(-0.10, 0.10, -0.40), Vector3(1, 0.05, 0), Vector3(0, -1, -0.12))), 0.7)
	hands[RIGHT].go(func() -> Transform3D: return fist(RIGHT, at_chest(Vector3(0.135, 0.10, -0.40), Vector3(-1, 0.25, 0), Vector3(0, -1, -0.12))), 0.7)
	see(func() -> Vector3: return things.work.node.global_transform * Vector3(0, 0.06, -0.08))
	if not await rest(1.1, run): return
	tilt = Vector3(0, 0, 0.18)
	if not await rest(0.9, run): return
	tilt = Vector3(0, 0, -0.16)
	_show("pleased")
	if not await rest(1.5, run): return
	tilt = Vector3.ZERO
	_dark()
	_back_to_it(0.7)
	await rest(0.8, run)


func _back_to_it(secs: float) -> void:
	hands[LEFT].go(_holds_work, secs)
	hands[RIGHT].go(_hooks, secs)
	see(_at_work)


## the wool is stuck again: a tug, and a ball jumps in the basket
func _tugs(run: int) -> void:
	see(func() -> Vector3: return basket.global_position + Vector3(0, 0.15, 0))
	if not await rest(0.6, run): return
	for i in 2:
		shrug = Vector2(0.03, 0.07)
		hands[LEFT].go(func() -> Transform3D: return fist(LEFT, at_chest(Vector3(-0.06, 0.02, -0.33), Vector3(1, 0.2, 0.1), Vector3(0.05, -1, -0.25))), 0.22)
		if not await rest(0.24, run): return
		var t := create_tween()
		var stands: Transform3D = things.basket.at
		t.tween_method(func(x: float) -> void: things.basket.at = stands * Transform3D(Basis(Vector3.RIGHT, 0.10 * sin(PI * x)), Vector3(0, 0.03 * sin(PI * x), 0)), 0.0, 1.0, 0.22)
		_hear("wicker", mine(basket.global_position), 0.35)
		shrug = Vector2.ZERO
		hands[LEFT].go(_holds_work, 0.3)
		if not await rest(0.42, run): return
	await rest(0.4, run)


## how many were that? It lost count
func _counts(run: int) -> void:
	for i in 5:
		tilt = Vector3(0.05 if i % 2 else -0.05, 0.10 - 0.05 * i, 0)
		if not await rest(0.32, run): return
	see(null)
	_show("waiting")
	tilt = Vector3(0.22, 0.25, 0.10)
	if not await rest(1.5, run): return
	tilt = Vector3.ZERO
	_dark()
	hiccup(0.5)                                                          # never mind
	await rest(0.4, run)


## the oven is so warm
func _nods_off(run: int) -> void:
	see(null)
	busy = true
	_fast_to = 0.35
	tilt = Vector3(-0.28, 0, 0.08)
	if not await rest(1.4, run): return
	tilt = Vector3(0.05, 0, 0)
	_fast_to = 0.8
	if not await rest(1.0, run): return
	_fast_to = 0.0
	tilt = Vector3(-0.46, 0.05, 0.16)
	lean = Vector3(0.08, 0, 0.05)
	for s in 2:
		hands[s].go(_in_lap.bind(s), 1.4)
	if not await rest(1.4, run): return
	asleep = true
	face.say("asleep")
	breath = 0.0
	for i in _luck.randi_range(3, 7):
		_hear("snore", puppet.joint("head"), 0.6)
		tilt.x = -0.38
		shrug = Vector2(0.020, 0.020)
		if not await rest(2.0, run): return
		tilt.x = -0.48
		shrug = Vector2(-0.018, -0.018)
		if not await rest(2.6, run): return
		if cook_near(1.7) != null and i > 0:
			break
	asleep = false
	if not await _startle(run): return
	_show("hard")                                                        # asleep? Who?
	see(cook_near(6.0))
	if not await rest(0.7, run): return
	_dark()
	_back_to_it(0.35)
	_fast_to = 2.4
	nod(0.3)
	if not await rest(5.0, run): return
	_fast_to = 1.0
	busy = false


func _in_lap(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var p := puppet.joint("knee_" + Puppet.SIDES[s]).lerp(puppet.joint("thigh_" + Puppet.SIDES[s]), 0.42) + Vector3(-k * 0.01, lap + 0.035, 0)
	return fist(s, lying(p, Vector3(-k, 0.05, 0.05), Vector3(0, -0.45, -1)))


func new_run() -> int:
	busy = false
	return super()


func _packs_up(run: int) -> void:
	for s in 2:
		hands[s].go(_from_apron.bind(s), 0.6)
	if not await rest(0.65, run): return
	_puts_away(true)
	for s in 2:
		hands[s].go(hang.bind(s), 1.0, Vector3(0, 0, -0.08))
	close = Vector2(0.35, 0.35)
	see(null)
	rise()
	await _until(func() -> bool: return not is_down(), run)
