class_name Raker
extends Neighbour
## Rakes the leaves behind the grocery. It is made of leaves itself, and loses more than it rakes. When everything lies on one neat heap it is so
## proud that it has to sneeze.

const POLE := 0.30                         # its hands are so far apart on the pole
const TIP := 1.13                          # from the lower hand to the ground the rake touches
const FOOT := 0.525                        # from the lower hand to the pole's other end
const LEAVES := 26                         # so many lie about, the oldest ones go first

var heap := Vector3.ZERO                   # where the heap is
var _stroke := 0.0                         # 0 far ahead .. 1 near its feet
var _lifted := 0.0                             # the rake is lifted so far
var _slant := 0.0
var _slant_to := 0.0
var _stands := 0.0                         # 1: the pole stands on the ground beside it
var _stands_to := 0.0
var _ahead := 0.0                          # which way it works, off from straight ahead
var _leaves: MultiMeshInstance3D
var _at: Array[Vector3] = []               # each leaf, in the world,
var _turned: Array[Vector3] = []           # how it lies,
var _airy: Array[float] = []              # and how high it still is above the ground, -1: it isn't there
var _spin: Array[float] = []
var _next := 0
var _sheds := 3.0


func rakes_at(place: Vector3, facing: float) -> void:
	lives_at(place, facing)
	heap = place + Basis(Vector3.UP, facing) * Vector3(-0.95, 0, -0.55)
	heap.y = Clearing.high(Vector2(heap.x, heap.z))
	has("fan", VillageThings.part("Fan"), LEFT)
	leaves_out("heap", VillageThings.part("Heap"), Transform3D(Basis(), heap))
	var one := VillageThings.part("Leaf")
	_leaves = MultiMeshInstance3D.new()
	_leaves.multimesh = MultiMesh.new()
	_leaves.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_leaves.multimesh.mesh = one.mesh
	_leaves.multimesh.instance_count = LEAVES
	_leaves.material_override = VillageThings.paint()
	_leaves.custom_aabb = AABB(place - Vector3(90, 10, 90), Vector3(180, 20, 180))      # it loses them on its way, too
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_out_there(_leaves)
	one.free()
	for i in LEAVES:
		_at.append(Vector3.ZERO)
		_turned.append(Vector3.ZERO)
		_airy.append(-1.0)
		_spin.append(0.0)
		_lays(i)
	for i in LEAVES / 2:
		_loses(true)


# ------------------------------------------------------------ leaves

## one comes off its hood or its cloak
func _loses(lies := false) -> void:
	var a := _luck.randf_range(-2.0, 2.0)
	var far := _luck.randf_range(0.25, 0.55) if not lies else _luck.randf_range(0.7, 1.6)
	var p := global_position + Basis(Vector3.UP, yaw + a) * Vector3(0, 0, -far)
	_at[_next] = Vector3(p.x, Clearing.high(Vector2(p.x, p.z)) + 0.012, p.z)
	_turned[_next] = Vector3(_luck.randf_range(-0.25, 0.25), _luck.randf_range(0, TAU), _luck.randf_range(-0.25, 0.25))
	_airy[_next] = 0.0 if lies else _luck.randf_range(1.0, 1.75)
	_spin[_next] = _luck.randf_range(-2.0, 2.0)
	_lays(_next)
	_next = (_next + 1) % LEAVES


func _lays(i: int) -> void:
	if _airy[i] < 0.0:
		_leaves.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), heap))
		return
	var f := _airy[i]
	var rocks := minf(f * 4.0, 1.0)
	var t := beat * 3.1 + i
	_leaves.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(_turned[i] + Vector3(sin(t) * 0.7, 0, cos(t * 0.8) * 0.7) * rocks), _at[i] + Vector3(sin(t) * 0.09 * rocks, f, cos(t * 0.7) * 0.06 * rocks)))


func _process(dt: float) -> void:
	_slant = move_toward(_slant, _slant_to, dt * 2.6)
	_stands = move_toward(_stands, _stands_to, dt * 1.8)
	things.fan.at = _across()
	super(dt)
	if not visible:
		return
	for i in LEAVES:
		if _airy[i] > 0.0:
			_airy[i] = maxf(0.0, _airy[i] - dt * 0.62)
			_turned[i].y += _spin[i] * dt
			_lays(i)
	if walking() or _raking:
		_sheds -= dt
		if _sheds <= 0.0:
			_sheds = _luck.randf_range(1.2, 3.6)
			_loses()
			_hear("leaf_fall", puppet.joint("head"), 0.25)


## what lies under the rake goes along with it
func _drags(from: Vector3, to: Vector3) -> void:
	for i in LEAVES:
		if _airy[i] == 0.0 and Vector2(_at[i].x - from.x, _at[i].z - from.z).length() < 0.24:
			_at[i] += Vector3(to.x - from.x, 0, to.z - from.z)
			_at[i].y = Clearing.high(Vector2(_at[i].x, _at[i].z)) + 0.012
			_turned[i].y += (to - from).length() * 3.0
			_lays(i)


# ------------------------------------------------------------ the rake

## the upper hand, and from there the pole goes down to the ground ahead
func _pole() -> Transform3D:
	var turned_ := Basis(Vector3.UP, _ahead)
	var top_ := Vector3(0.13, puppet.arm_length() * 0.30 + 0.62 * puppet.tall_leg / 0.80 + 0.12, 0) + turned_ * Vector3(0, 0, lerpf(-0.24, 0.05, _stroke))
	var long := TIP + POLE
	var low := 0.03 + _lifted
	var flat_ := sqrt(maxf(0.1, long * long - (top_.y - low) * (top_.y - low)))
	var tip := top_ + turned_ * Vector3(-0.10, 0, -1).normalized() * flat_
	tip.y = low + _ground(global_transform * tip) - position.y
	var y := (tip - top_).normalized()
	return lying(top_ + y * POLE, y, Vector3(0, -1, 0))


func _on_pole(s: int, back_ := 0.0) -> Transform3D:
	return fist(s, _pole() * Transform3D(Basis(), Vector3(0, -back_, 0)) * _across().affine_inverse())


## the pole lies slanting in its fists while it rakes, or its wrists would have to break
func _across() -> Transform3D:
	var b := Basis(Vector3.RIGHT, -0.85 * smoothstep(0.0, 1.0, _slant))
	return Transform3D(b, b * Vector3(0, (FOOT - _hand_high()) * smoothstep(0.0, 1.0, _stands), 0))


func _tip_now() -> Vector3:
	return things.fan.node.global_transform * Vector3(0, TIP, -0.03)


var _raking := false
var leans := false


func new_run() -> int:
	_raking = false
	leans = false
	busy = false
	_stands_to = 0.0
	return super()


func _takes_hold(secs: float) -> void:
	close = Vector2(0.92, 0.92)
	_slant_to = 1.0
	_stands_to = 0.0
	hands[LEFT].go(_on_pole.bind(LEFT), secs)
	hands[RIGHT].go(_on_pole.bind(RIGHT, POLE), secs)


## upright beside it, when it walks and when it rests
func _beside_me() -> Transform3D:
	_slant_to = 0.0
	return fist(LEFT, _upright() * _across().affine_inverse())


func _upright() -> Transform3D:
	return lying(Vector3(-0.40, lerpf(_hand_high(), FOOT, smoothstep(0.0, 1.0, _stands)), -0.14), Vector3(-0.04, 1, -0.03), Vector3(0, 0, -1))


func _hand_high() -> float:
	return lerpf(0.97, 0.82, sitting)


# ------------------------------------------------------------ enough for today: out there is more to look at

const RESTS_AT := Vector2(16.0, 18.3)      # hours
var bench := Vector3.INF                   # where it stands before it sits down there,
var bench_yaw := 0.0
var bench_high := 0.45


func rests_on(seat_: Vector3, facing: float, high: float) -> void:
	bench = seat_ + Body.dir(facing) * (behind + 0.02)
	bench_yaw = facing
	bench_high = high


func _has_enough() -> bool:
	return bench != Vector3.INF and Day.hour >= RESTS_AT.x and Day.hour < RESTS_AT.y


func _is_there_already() -> void:
	if not _has_enough():
		super()
		return
	stand_at(bench, bench_yaw)
	sit(bench_high)
	sitting = 0.999


func _looks_out(run: int) -> void:
	hands[LEFT].go(_beside_me, 0.6)
	close = Vector2(0.35, 0.92)
	hangs(RIGHT)
	if sitting < 1.0:
		if spot.distance_to(Vector3(bench.x, 0, bench.z)) > 0.1 or absf(angle_difference(yaw, bench_yaw)) > 0.1:
			walk(way_to(bench), bench_yaw)
			if not await _arrived(run): return
		if _sit_way <= 0.0:
			sit(bench_high)
		if not await _until(func() -> bool: return sitting >= 1.0, run): return
	hands[RIGHT].go(on_thigh.bind(RIGHT), 0.7)
	_stands_to = 1.0
	breath = 2.0
	if not await rest(1.0, run): return
	breath = 1.2
	while _has_enough() and _is_day():
		var a := _luck.randf_range(-0.5, 0.5)
		see(func() -> Vector3: return bench + Vector3(0, 1.0, 0) + Body.dir(bench_yaw + a) * 40.0)       # far out
		if not await rest(_luck.randf_range(5.0, 11.0), run): return
		match _luck.randi() % 3:
			0:                                                           # there goes one. It looks after it all the way down
				_loses()
				_hear("leaf_fall", puppet.joint("head"), 0.25)
				var i := (_next - 1 + LEAVES) % LEAVES
				see(func() -> Vector3: return _at[i] + Vector3(0, maxf(_airy[i], 0.0), 0))
				if not await rest(3.2, run): return
				shrug = Vector2(0.05, 0.05)
				if not await rest(0.4, run): return
				shrug = Vector2.ZERO
			1:
				breath = 2.6
				lean = Vector3(-0.10, 0, 0)
				_show("pleased")
				if not await rest(2.4, run): return
				_dark()
				lean = Vector3.ZERO
				breath = 1.2
			2:
				tilt = Vector3(0, 0, 0.16)
				if not await rest(2.0, run): return
				tilt = Vector3.ZERO
	see(null)
	breath = 1.0
	hangs(RIGHT)
	_stands_to = 0.0
	rise()
	await _until(func() -> bool: return not is_down(), run)


func _day(run: int) -> void:
	if _has_enough():
		await _looks_out(run)
		return
	if is_down():
		rise()
		if not await _until(func() -> bool: return not is_down(), run): return
	hands[LEFT].go(_beside_me, 0.6)
	close = Vector2(0.35, 0.92)
	if spot.distance_to(Vector3(home.x, 0, home.z)) > 0.3:
		hangs(RIGHT)
		walk(way_to(home), home_yaw)
		if not await _arrived(run): return
	# from three sides towards the heap
	for side: float in [0.75, 0.05, -0.55]:
		want_yaw = home_yaw + side
		if not await _arrived(run): return
		if not await _rakes(_luck.randi_range(4, 6), run): return
		if not _is_day() or _has_enough(): return
		if _luck.randf() < 0.45:
			if not await _leans(run): return
	want_yaw = home_yaw + 0.9
	if not await _arrived(run): return
	await _is_proud(run)


func _rakes(times: int, run: int) -> bool:
	_takes_hold(0.6)
	_stroke = 1.0
	_lifted = 0.12
	see(_tip_now)
	if not await rest(0.6, run): return false
	_raking = true
	for i in times:
		_ahead = _luck.randf_range(-0.28, 0.28)
		if not await _moves(0.0, 0.14, 0.42, run): return false              # out, through the air
		if not await _moves(0.0, 0.0, 0.12, run): return false
		_hear("rustle", mine(_tip_now()), 0.35)
		lean = Vector3(0.05, 0, 0)
		if not await _moves(1.0, 0.0, 0.75, run): return false              # and back to its feet
	lean = Vector3.ZERO
	_raking = false
	return true


func _moves(stroke: float, up: float, secs: float, run: int) -> bool:
	var from := Vector2(_stroke, _lifted)
	lean = Vector3(lerpf(0.24, 0.02, stroke), 0, 0)
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
		var was := _tip_now()
		t = minf(1.0, t + get_process_delta_time() / secs)
		var e := t * t * (3.0 - 2.0 * t)
		_stroke = lerpf(from.x, stroke, e)
		_lifted = lerpf(from.y, up, e)
		if up == 0.0 and stroke > 0.5:
			_drags(was, _tip_now())
	return true


## a break: leans on the pole, a hand on its hip
func _leans(run: int) -> bool:
	hands[LEFT].go(_beside_me, 0.7)
	_stands_to = 1.0
	hands[RIGHT].go(_on_hip.bind(RIGHT), 0.7)
	close = Vector2(0.4, 0.92)
	see(null)
	leans = true
	if not await rest(0.6, run): return false
	lean = Vector3(-0.04, 0, -0.13)
	shift = Vector3(0.05, 0, 0)
	tilt = Vector3(-0.05, 0, -0.14)
	breath = 2.2
	if not await rest(_luck.randf_range(3.0, 5.0), run): return false
	tilt = Vector3(0.10, -0.5, 0)                                        # there, one comes sailing down
	if not await rest(1.4, run): return false
	_loses()
	tilt = Vector3.ZERO
	lean = Vector3.ZERO
	shift = Vector3.ZERO
	breath = 1.0
	leans = false
	return true


## done! Not one leaf
func _is_proud(run: int) -> void:
	hands[LEFT].go(_beside_me, 0.6)
	hangs(RIGHT)
	close = Vector2(0.35, 0.92)
	busy = true
	_stands_to = 1.0
	see(heap + Vector3(0, 0.15, 0))
	for i in LEAVES:                                                     # what it raked lies on the heap now
		if _airy[i] == 0.0:
			_airy[i] = -1.0
			_lays(i)
	things.heap.at = Transform3D(Basis(Vector3.UP, _luck.randf() * TAU).scaled(Vector3(1.05, 1.25, 1.05)), heap)
	_hear("rustle", mine(heap), 0.5)
	if not await rest(0.9, run): return
	_show("delighted")
	lean = Vector3(-0.10, 0, 0)
	hands[RIGHT].go(_on_hip.bind(RIGHT), 0.6)
	if not await rest(1.7, run): return
	_dark()
	for i in 3:                                                          # oh no
		tilt = Vector3(0.10 + 0.12 * i, 0, 0)
		shrug = Vector2(0.03, 0.03) * (i + 1)
		if i == 1:
			_show("hard")
		if not await rest(0.42, run): return
	tilt = Vector3(-0.50, 0, 0)
	lean = Vector3(0.36, 0, 0)
	shrug = Vector2.ZERO
	(_head as Soft).speed += Vector3(-9.0, 0, 0)
	_hear("puff", puppet.joint("head"), 1.4)
	_hear("leaves_shake", puppet.joint("chest"), 0.9)
	for i in 19:
		_loses()
	things.heap.at = Transform3D(Basis(Vector3.UP, _luck.randf() * TAU).scaled(Vector3(1.0, 0.75, 1.0)), heap)
	if not await rest(0.5, run): return
	_dark()
	hangs(RIGHT)
	tilt = Vector3.ZERO
	lean = Vector3.ZERO
	if not await rest(1.6, run): return
	for a: float in [0.5, -0.5, 0.0]:                                    # everywhere
		see(global_position + Basis(Vector3.UP, yaw + a) * Vector3(0, 0, -0.9))
		if not await rest(0.6, run): return
	_show("unsure")
	see(cook_near(8.0))
	if not await rest(1.4, run): return
	shrug = Vector2(0.07, 0.07)
	if not await rest(0.45, run): return
	shrug = Vector2(-0.02, -0.02)
	if not await rest(0.6, run): return
	shrug = Vector2.ZERO
	_dark()
	busy = false
