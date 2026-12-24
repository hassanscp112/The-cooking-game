class_name Witch
extends Traveler
## Too tall for the roof. Two long hands come down out of the dark, and they have very good manners.

const T := 0
const I := 1
const M := 2
const R := 3
const P := 4

# fan, lift, curl for thumb, index, middle, ring, pinky
const LIMP := [[0.05, 0.25, 0.25], [0.0, 0.42, 0.34], [0.0, 0.52, 0.40], [0.0, 0.60, 0.46], [0.02, 0.70, 0.52]]
const SPIDER := [[0.10, 0.15, 0.35], [-0.10, 0.1, 0.62], [-0.02, 0.0, 0.66], [0.05, 0.0, 0.66], [0.14, 0.1, 0.60]]
const FLAT := [[0.10, 0.05, 0.10], [-0.07, 0.0, 0.16], [-0.01, 0.0, 0.16], [0.05, 0.0, 0.18], [0.12, 0.0, 0.20]]
const POINT := [[-0.10, 0.75, 0.9], [0.0, -0.10, 0.06], [0.0, 1.05, 1.15], [0.0, 1.15, 1.25], [0.0, 1.2, 1.25]]
const HOOK := [[0.0, 0.2, 0.5], [-0.05, 0.75, 0.95], [0.0, 0.75, 0.95], [0.03, 0.75, 0.95], [0.06, 0.75, 0.95]]
const FIST := [[0.0, 0.8, 0.9], [0.0, 1.35, 1.55], [0.0, 1.35, 1.55], [0.0, 1.35, 1.55], [0.0, 1.35, 1.55]]
const OPEN := [[0.28, -0.25, 0.05], [-0.22, -0.15, 0.06], [-0.06, -0.18, 0.06], [0.10, -0.16, 0.08], [0.26, -0.15, 0.10]]
const SPOT := Vector3(0, TOP, -0.46)      # where the bowl stands

var r := WitchHand.new()
var l := WitchHand.new()
var _skin: ShaderMaterial
var _rim := []                            # the grip on a bowl: worked out once from the real finger lengths
var _held := false
var _grip := Transform3D()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://travelers/figure.gdshader")
	_skin.set_shader_parameter("paint", load("res://assets/travelers/witch.png"))
	_skin.set_shader_parameter("dark_from", 2.35)
	_skin.set_shader_parameter("dark_to", 3.9)
	_skin.set_shader_parameter("glow_at", global_transform * Vector3(0, 0.96, -1.45))
	_skin.set_shader_parameter("glow_power", 1.9)
	_skin.set_shader_parameter("glow_reach", 1.25)
	for h in [r, l]:
		add_child(h)
	r.setup(1.0, _skin)
	l.setup(-1.0, _skin)
	# thumb on the near side of the rim, index and middle on the far side; ring and pinky have nothing to do and show it
	var c := Vector3(-0.03, -0.33, -0.24)                          # middle of the rim in hand space
	_rim = [r.reach(T, c + Vector3(-0.045, 0.004, 0.072)), r.reach(I, c + Vector3(-0.035, 0.004, -0.078)), r.reach(M, c + Vector3(0.03, 0.004, -0.080)),
		Vector3(0.10, -0.05, 0.42), Vector3(0.30, -0.62, 0.10)]
	_grip = Transform3D(Basis(), c + Vector3(0, -0.0735, 0)).affine_inverse()      # where the palm is, seen from the bowl
	_away()


func lamps(strength: float) -> void:
	_skin.set_shader_parameter("glow_power", 1.9 * strength)


func _away() -> void:
	visible = false
	here = false
	r.palm = Transform3D(_turned(-1.35, 0, 0), Vector3(0.36, 3.7, 0.95))
	l.palm = Transform3D(_turned(-1.35, 0, 0), Vector3(-0.42, 3.9, 0.95))
	for h in [r, l]:
		h.pose(LIMP)
		h.jump()


## down is how far the fingers point to the ground, in is towards the other hand, over rolls the palm open
func _turned(down: float, in_: float, over: float, side := 1.0) -> Basis:
	return Basis(Vector3.UP, in_ * side) * Basis(Vector3.RIGHT, down) * Basis(Vector3.BACK, over * side)


func _process(dt: float) -> void:
	if not visible:
		return
	r.frame(dt)
	l.frame(dt)
	if _held and bowl:
		bowl.transform = Transform3D(r.shown.basis * _tilt, r.shown * (_grip.affine_inverse().origin)) * Transform3D()


var _tilt := Basis()


# ------------------------------------------------------------ moving a hand from here to there, in a curve
func go(h: WitchHand, to: Transform3D, secs: float, high := 0.0, ease_in := 0.5) -> void:
	var from := h.palm
	var qa := from.basis.get_rotation_quaternion()
	var qb := to.basis.get_rotation_quaternion()
	var run := _run
	var t := 0.0
	while t < 1.0 and run == _run and is_inside_tree():
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / secs)
		var e := _ease(t, ease_in)
		var tw := _ease(clampf(t * 1.12, 0.0, 1.0), ease_in)          # the wrist leads the way
		h.palm = Transform3D(Basis(qa.slerp(qb, tw)), from.origin.lerp(to.origin, e) + Vector3.UP * high * sin(PI * e))


## 0.5 is even; lower starts slowly and arrives quickly, higher the other way round
func _ease(t: float, where: float) -> float:
	var s := t * t * t * (t * (6.0 * t - 15.0) + 10.0)
	return pow(s, lerpf(1.7, 0.6, where) if where != 0.5 else 1.0)


func _at(x: float, y: float, z: float, down := 0.0, in_ := 0.0, over := 0.0, side := 1.0) -> Transform3D:
	return Transform3D(_turned(down, in_, over, side), Vector3(x * side, y, z))


func _set_down(h: WitchHand, p: Array, gap := 0.07) -> void:
	h.pose(p)
	for n in [P, R, M, I, T]:
		h.stands[n] = 1.0
		_tap(h, n)
		if not await rest(gap, _run):
			return


func _tap(_h: WitchHand, _n: int) -> void:
	pass                                                               # the sound of a nail on wood goes here


# ------------------------------------------------------------ what she does
func arrive() -> void:
	var run := new_run()
	busy = true
	visible = true
	here = true
	omen.emit(0.75)
	# four nails come over the edge of the roof, one after the other
	r.palm = _at(0.26, 2.50, 0.56, -1.40, 0.0)
	r.pose(FIST)
	r.jump()
	if not await rest(1.2, run): return
	for n in [P, R, M, I]:
		r.finger(n, Vector3(LIMP[n][0], 0.02, 0.08))
		_tap(r, n)
		if not await rest(0.24 if n != M else 0.55, run): return
	if not await rest(0.5, run): return
	for n in [P, R, M, I]:                                              # is anybody home?
		r.lift[n] = -0.35
		if not await rest(0.08, run): return
	for n in [P, R, M, I]:
		r.lift[n] = 0.12
		if not await rest(0.06, run): return
	if not await rest(0.8, run): return
	# then the whole hand sinks down like a spider on a thread, and has a look round
	r.pose(LIMP)
	await go(r, _at(0.24, 1.98, 0.62, -1.20, 0.0), 1.6, 0.0, 0.35)
	if run != _run: return
	omen.emit(0.25)
	await go(r, _at(0.20, 1.66, -0.10, -0.75, 0.55, 0.1), 0.9)
	if run != _run: return
	if not await rest(0.35, run): return
	await go(r, _at(0.16, 1.70, -0.14, -0.55, -0.45, -0.25), 0.7)
	if run != _run: return
	if not await rest(0.5, run): return
	await go(r, _at(0.20, 1.72, -0.18, -0.15, 0.05, 0.0), 0.6)        # straight at you
	if run != _run: return
	if not await rest(0.7, run): return
	r.pose(SPIDER)
	go(r, _home(r), 0.8, 0.05, 0.4)
	if not await rest(0.5, run): return
	_set_down(r, SPIDER)
	# the other one was already late
	l.palm = _at(0.42, 3.2, 0.95, -1.3, 0.0, 0.0, -1.0)
	l.jump()
	l.pose(LIMP)
	await go(l, _at(0.34, 1.75, 0.50, -1.0, 0.1, 0.0, -1.0), 0.8, 0.0, 0.3)
	if run != _run: return
	l.pose(SPIDER)
	go(l, _home(l), 0.55, 0.0, 0.5)
	if not await rest(0.38, run): return
	await _set_down(l, SPIDER, 0.05)
	if run != _run: return
	omen.emit(0.0)
	arrived.emit()
	busy = false
	_wait(run)


## already here, for tests and for a player who joins late
func stand() -> void:
	var run := new_run()
	visible = true
	here = true
	for h in [r, l]:
		h.pose(SPIDER, 1.0)
		h.palm = _home(h)
		h.jump()
	_wait(run)


func _home(h: WitchHand) -> Transform3D:
	return _at(0.42, TOP + 0.31, -0.12, -0.10, 0.22, 0.0, h.side)


func _wait(run: int) -> void:
	var last := -1
	while run == _run:
		if not await rest(randf_range(0.9, 2.2), run): return
		var k := randi() % 4
		if k == last:
			k = (k + 1) % 4
		last = k
		match k:
			0: await _drum(r, run)
			1: await _here_please(run)
			2: await _look_at_nails(run)
			3: await _wipe(run)


## the four fingers one after the other, three times, the last one a little late
func _drum(h: WitchHand, run: int) -> void:
	for again in 3:
		for n in [P, R, M, I]:
			h.stands[n] = 0.0
			h.lift[n] = -0.45
		if not await rest(0.13, run): return
		for n in [P, R, M, I]:
			h.stands[n] = 1.0
			_tap(h, n)
			if not await rest(0.085 if again < 2 or n != M else 0.30, run): return
		if not await rest(0.16, run): return


## one finger on the empty place in front of her: here. The food. Please.
func _here_please(run: int) -> void:
	for n in 5:
		l.stands[n] = 0.0
	l.pose(POINT)
	var v := Vector3(POINT[I][0], POINT[I][1], POINT[I][2])
	var way := _turned(-0.85, 0.25, 0.0, -1.0)
	var on := func(high: float) -> Transform3D: return l.touching(I, v, way, SPOT + Vector3(0, high, 0.02))
	await go(l, on.call(0.12), 0.7, 0.06)
	for k in 2:
		if run != _run: return
		await go(l, on.call(0.0), 0.16, 0.0, 0.3)
		if run != _run: return
		_tap(l, I)
		await go(l, on.call(0.09), 0.24)
	if not await rest(0.5, run): return
	l.pose(SPIDER)
	go(l, _home(l), 0.6, 0.05)
	if not await rest(0.42, run): return
	await _set_down(l, SPIDER, 0.04)


## turns the hand over and looks along her own nails. Hm.
func _look_at_nails(run: int) -> void:
	for n in 5:
		r.stands[n] = 0.0
	r.pose([[0.15, 0.1, 0.3], [-0.10, 0.12, 0.10], [-0.02, 0.10, 0.10], [0.05, 0.12, 0.10], [0.14, 0.16, 0.12]])
	await go(r, _at(0.34, 1.36, -0.22, 0.85, 0.30, 0.0), 0.9, 0.05)
	if run != _run or not await rest(0.5, run): return
	for n in [I, M, R, P]:
		r.curl[n] = 0.75
		if not await rest(0.10, run): return
	if not await rest(0.6, run): return
	r.pose(SPIDER)
	go(r, _home(r), 0.7, 0.03)
	if not await rest(0.5, run): return
	await _set_down(r, SPIDER, 0.05)


## a finger along the counter, then a look at the dust on it
func _wipe(run: int) -> void:
	for n in 5:
		l.stands[n] = 0.0
	l.pose(POINT)
	l.curl[I] = 0.35
	var v := Vector3(POINT[I][0], POINT[I][1], 0.35)
	var way := _turned(-0.70, 0.10, 0.0, -1.0)
	await go(l, l.touching(I, v, way, Vector3(-0.44, TOP, -0.50)), 0.6, 0.05)
	if run != _run: return
	l.stands[I] = 1.0
	await go(l, l.touching(I, v, way, Vector3(-0.10, TOP, -0.44)), 1.1)
	if run != _run: return
	l.stands[I] = 0.0
	l.finger(T, Vector3(-0.1, 0.55, 0.5))
	l.finger(I, Vector3(0.05, 0.35, 0.75))
	await go(l, _at(0.30, 1.38, -0.20, 0.10, 0.45, -1.15, -1.0), 0.7)
	for k in 5:                                                       # rubs it off
		if run != _run: return
		l.finger(I, Vector3(0.05, 0.35, 0.95 if k % 2 else 0.70))
		l.finger(T, Vector3(-0.1, 0.55, 0.35 if k % 2 else 0.6))
		if not await rest(0.13, run): return
	l.pose(SPIDER)
	go(l, _home(l), 0.6, 0.04)
	if not await rest(0.42, run): return
	await _set_down(l, SPIDER, 0.05)


func _over_bowl(spot: Vector3, down := 0.0) -> Transform3D:
	return Transform3D(Basis(), spot) * _grip * Transform3D(Basis(Vector3.RIGHT, down), Vector3.ZERO)


func eat(good: bool) -> void:
	var run := new_run()
	busy = true
	if bowl == null:
		bowl = Traveler.soup_bowl()
		add_child(bowl)
		bowl.position = SPOT
	var soup: Node3D = bowl.get_node_or_null("Soup")
	# the left hand makes room; the right one comes over the bowl with three fingers, and a pinky for good manners
	for n in 5:
		r.stands[n] = 0.0
	l.pose(SPIDER, 1.0)
	go(l, _home(l), 0.5)
	r.pose([[0.2, -0.1, 0.35], [-0.1, -0.15, 0.4], [0.0, -0.15, 0.4], [0.1, -0.1, 0.42], [0.30, -0.62, 0.10]])
	var over := _over_bowl(bowl.position)
	await go(r, Transform3D(over.basis, over.origin + Vector3(0, 0.13, 0.03)), 0.9, 0.04)
	if run != _run or not await rest(0.25, run): return
	await go(r, over, 0.55, 0.0, 0.4)
	if run != _run: return
	_pinch()
	if not await rest(0.45, run): return
	_held = true
	# up, out under the edge of the roof, and away into the dark
	await go(r, Transform3D(Basis(), over.origin + Vector3(0, 0.10, 0.02)), 0.7)
	if run != _run: return
	await go(r, _at(0.16, 1.62, 0.72, -0.05, 0.1), 1.0, 0.0, 0.45)
	if run != _run: return
	await go(r, _at(0.26, 3.35, 1.0, 0.1, 0.1), 1.3, 0.0, 0.3)
	if run != _run: return
	# the left hand waits with you
	if not await rest(0.8, run): return
	for n in 5:                                                       # first sip
		l.stands[n] = 0.0
	l.pose(OPEN)
	if not await rest(0.75, run): return
	if good:
		await _set_down(l, FLAT, 0.10)
		if run != _run or not await rest(0.4, run): return
		for k in 2:                                                    # it melts: a wave runs through the fingers and back
			for n in [I, M, R, P]:
				l.stands[n] = 0.0
				l.lift[n] = -0.30
				if not await rest(0.09, run): return
			for n in [I, M, R, P]:
				l.stands[n] = 1.0
				if not await rest(0.09, run): return
	else:
		if not await rest(0.6, run): return                            # stays like that, stiff
		l.pose([[0.0, 0.3, 0.9], [0, 0.5, 1.1], [0, 0.55, 1.15], [0, 0.6, 1.2], [0, 0.65, 1.2]])
		go(l, _at(0.40, 1.13, -0.10, -0.1, 0.15, 0.0, -1.0), 1.0)
		if not await rest(1.1, run): return
	if soup:
		soup.visible = not good
	await go(r, _at(0.16, 1.62, 0.72, -0.05, 0.1), 1.2, 0.0, 0.7)
	if run != _run: return
	var down := _over_bowl(SPOT)
	await go(r, Transform3D(down.basis, down.origin + Vector3(0, 0.10, 0)), 0.9)
	if run != _run: return
	await go(r, down, 0.5 if good else 1.1)
	if run != _run: return
	_held = false
	bowl.transform = Transform3D(Basis(), SPOT)
	r.pose([[0.2, -0.1, 0.35], [-0.1, -0.15, 0.4], [0.0, -0.15, 0.4], [0.1, -0.1, 0.42], [0.20, -0.2, 0.3]])
	if not await rest(0.2, run): return
	await go(r, Transform3D(down.basis, down.origin + Vector3(0.05, 0.14, 0.04)), 0.4)
	if run != _run: return
	if good:
		await _last_drop(run)
		if run != _run: return
		await _thank_you(run)
	else:
		await _no(run)
	if run != _run: return
	busy = false
	finished.emit(good)
	_wait(run)


## one finger goes round the inside of the bowl, and up into the dark with it. Nobody sees where
func _last_drop(run: int) -> void:
	r.pose(POINT)
	var v := Vector3(0.0, 0.10, 0.55)
	r.finger(I, v)
	var way := _turned(-0.95, 0.0, 0.0)
	var on := func(a: float, high: float) -> Transform3D:
		return r.touching(I, v, way, SPOT + Vector3(sin(a) * 0.036, 0.028 + high, cos(a) * 0.036))
	await go(r, on.call(0.0, 0.10), 0.7, 0.03)
	if run != _run: return
	await go(r, on.call(0.0, 0.0), 0.3)
	var t := 0.0
	while t < 1.0 and run == _run:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / 1.5)
		r.palm = on.call(_ease(t, 0.5) * TAU * 1.25, 0.0)
	if run != _run: return
	await go(r, on.call(0.0, 0.16), 0.45)
	if run != _run: return
	await go(r, _at(0.16, 1.62, 0.70, -0.4, 0.1), 0.6, 0.0, 0.4)
	if run != _run: return
	await go(r, _at(0.22, 3.0, 1.0, 0.1, 0.1), 0.7, 0.0, 0.4)
	if run != _run or not await rest(0.7, run): return
	for n in [I, M, R, P]:                                            # the other hand knows how good it was
		l.stands[n] = 0.0
		l.lift[n] = -0.35
		if not await rest(0.07, run): return
	for n in [I, M, R, P]:
		l.stands[n] = 1.0
		if not await rest(0.07, run): return
	if not await rest(0.3, run): return
	await go(r, _at(0.20, 1.62, 0.66, -0.7, 0.1), 0.8, 0.0, 0.6)


func _pinch() -> void:
	for n in 5:
		r.finger(n, _rim[n])


## claps with her fingertips, very politely, and then you get a pat on the head
func _thank_you(run: int) -> void:
	for n in 5:
		l.stands[n] = 0.0
	var clap := [[0.05, 0.1, 0.15], [0.0, 0.10, 0.12], [0.0, 0.10, 0.12], [0.0, 0.10, 0.12], [0.02, 0.12, 0.14]]
	r.pose(clap)
	l.pose(clap)
	var v := Vector3(clap[M][0], clap[M][1], clap[M][2])
	var meet := func(h: WitchHand, gap: float, in_: float) -> Transform3D:
		return h.touching(M, v, _turned(0.12, in_, -1.30, h.side), Vector3(0.13 + h.side * gap, 1.36, -0.44))
	go(r, meet.call(r, 0.10, 0.85), 0.6, 0.05)
	await go(l, meet.call(l, 0.10, 0.85), 0.6, 0.05)
	for k in 6:
		if run != _run: return
		go(r, meet.call(r, 0.012, 1.0), 0.10, 0.0, 0.3)
		await go(l, meet.call(l, 0.012, 1.0), 0.10, 0.0, 0.3)
		if run != _run: return
		go(r, meet.call(r, 0.085, 0.88), 0.15)
		await go(l, meet.call(l, 0.085, 0.88), 0.15)
	if run != _run: return
	l.pose(SPIDER)
	go(l, _home(l), 0.7, 0.04)
	if not await rest(0.5, run): return
	_set_down(l, SPIDER, 0.05)
	await _nose(run)
	if run != _run: return
	r.pose(SPIDER)
	go(r, _home(r), 0.9)
	if not await rest(0.7, run): return
	await _set_down(r, SPIDER, 0.06)


## one long finger comes over the counter, slowly, right at your eyes, stops, and taps you on the nose. Twice
func _nose(run: int) -> void:
	r.pose(POINT)
	var v := Vector3(0.0, -0.12, 0.0)
	r.finger(I, v)
	var eye := Vector3(0, 1.64, -1.86)
	if eyes.is_valid():
		eye = to_local(eyes.call())
	var nose := Vector3(clampf(eye.x, -0.8, 0.8), eye.y - 0.02, maxf(eye.z + 0.25, -1.66))
	var from := Vector3(0.50, 1.50, 0.0)
	var aim := atan2(nose.x - from.x, from.z - nose.z)
	var way := Basis(Vector3.UP, -aim) * Basis(Vector3.RIGHT, 0.66)
	var at := func(back: float) -> Transform3D: return r.touching(I, v, way, nose + Vector3(back * 0.25, -0.10 * back, back))
	await go(r, at.call(0.75), 0.9, 0.02)
	if run != _run or not await rest(0.25, run): return
	await go(r, at.call(0.16), 1.5, 0.0, 0.5)
	if run != _run or not await rest(0.55, run): return
	for k in 2:
		await go(r, at.call(0.0), 0.11, 0.0, 0.2)
		if run != _run: return
		bump.emit(1.0 if k else 0.7)
		await go(r, at.call(0.12), 0.30)
		if run != _run or not await rest(0.12, run): return
	await go(r, at.call(0.8), 0.9)


## no. She doesn't throw it. She pushes it, slowly, over the edge, and looks at you while she does
func _no(run: int) -> void:
	r.pose(POINT)
	r.curl[I] = 0.18
	var wag := func(a: float) -> Transform3D:
		return Transform3D(Basis(Vector3.BACK, a * 0.7) * Basis(Vector3.UP, a * 0.6) * Basis(Vector3.RIGHT, 0.80), Vector3(0.12, 1.24, -0.62))
	await go(r, wag.call(0.0), 0.7, 0.03)
	for k in 3:                                                       # the finger says it first
		if run != _run: return
		await go(r, wag.call(0.42), 0.22)
		if run != _run: return
		await go(r, wag.call(-0.36), 0.26)
	await go(r, wag.call(0.0), 0.2)
	if run != _run or not await rest(0.4, run): return
	r.curl[I] = 0.30
	var v := Vector3(POINT[I][0], POINT[I][1], 0.30)
	var behind := func(z: float) -> Transform3D: return r.touching(I, v, _turned(-0.42, -0.10, 0.0), Vector3(0.0, TOP + 0.045, z + 0.088))
	await go(r, behind.call(SPOT.z), 0.8, 0.04)
	if run != _run or not await rest(0.5, run): return
	var edge := -1.36
	var stops := [[-0.78, 1.2], [-1.10, 1.1], [edge, 0.9]]
	for s in stops:
		await _push(s[0], s[1], behind, run)
		if run != _run or not await rest(0.55, run): return
	# at the edge she waits. You can see her enjoy it
	l.stands[I] = 0.0
	l.lift[I] = -0.4
	if not await rest(0.9, run): return
	await _push(edge - 0.22, 0.28, behind, run)
	if run != _run: return
	_fall(run)
	l.stands[I] = 1.0
	if not await rest(0.6, run): return
	r.pose(SPIDER)
	await go(r, _at(0.25, 1.45, -0.3, -0.2, 0.1), 0.7)
	if run != _run: return
	go(r, _home(r), 0.6)
	if not await rest(0.45, run): return
	await _set_down(r, SPIDER, 0.06)


func _push(to: float, secs: float, behind: Callable, run: int) -> void:
	var from := bowl.position.z
	var t := 0.0
	while t < 1.0 and run == _run:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / secs)
		var z := lerpf(from, to, smoothstep(0.0, 1.0, t))
		r.palm = behind.call(z)
		bowl.position.z = z


func _fall(run: int) -> void:
	var v := Vector3(0, 0, -0.7)
	var b := bowl
	while run == _run and b and b.position.y > -0.3:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		v.y -= 9.8 * dt
		b.position += v * dt
		b.rotate_x(-5.0 * dt)
	if b == bowl and b:
		b.queue_free()
		bowl = null


func leave() -> void:
	var run := new_run()
	busy = true
	if bowl and not _held:
		bowl.queue_free()
		bowl = null
	for h in [r, l]:
		for n in 5:
			h.stands[n] = 0.0
	l.pose(LIMP)
	go(l, _at(0.34, 1.80, 0.62, -1.1, 0.0, 0.0, -1.0), 0.8, 0.02)
	r.pose(OPEN)
	await go(r, _at(0.24, 1.38, -0.28, 1.05, 0.1), 0.8, 0.04)
	if run != _run: return
	go(l, _at(0.42, 3.9, 0.95, -1.3, 0.0, 0.0, -1.0), 1.1, 0.0, 0.3)
	for k in 3:                                                       # bye: only the fingers wave
		for n in [I, M, R, P]:
			r.lift[n] = 0.55
			r.curl[n] = 0.7
			if not await rest(0.07, run): return
		for n in [I, M, R, P]:
			r.finger(n, Vector3(OPEN[n][0], OPEN[n][1], OPEN[n][2]))
			if not await rest(0.05, run): return
	if not await rest(0.2, run): return
	r.pose(LIMP)
	await go(r, _at(0.24, 1.72, 0.66, -1.15, 0.0), 0.9)
	if run != _run: return
	await go(r, _at(0.30, 3.9, 0.95, -1.3, 0.0), 1.3, 0.0, 0.3)
	if run != _run: return
	_away()
	busy = false
	gone.emit()
