class_name Little
extends Traveler
## A traveler's child. It eats, thinks and shows it like a grown-up; what is different is only what comes from being small: it goes down
## the road at its parent's hand, pulls itself up to see over the counter, its legs hang down from the log, and it can't sit still.
## What a parent does with it is in traveler.gd, who brings one in guests.gd.

const FAST := 4.2                          # keeps up with anybody
const UP := 0.36                           # so high it hangs at the counter,
const OVER := 0.50                         # and so high when it has to lie on it to reach something
const LIES := 0.56                         # a bit higher still to pay: its coins go over its slip, not through it
const NEAR := 0.44                         # which begins so far from where it hangs
const SEAT := 0.31                         # its back is so far behind its feet when it sits

var _free := true                          # doesn't hold its parent's hand


func dress(figure: Skeleton3D, kind_: String) -> void:
	super(figure, kind_)
	dangles = true
	behind = SEAT
	hurry = 1.7


## its seat is made for it, see Paths.small_seat()
func belongs_on(number_: int, seat_: Dictionary) -> void:
	seat_no = number_
	seat_spot = seat_.duplicate()
	log_under = seat_spot.get("log", {})


func new_run() -> int:
	if not _free:
		_lets_go()
	swings = 1.0
	return super()


func _process(dt: float) -> void:
	if climb > 0.0 and state not in ["ordering", "at_counter", "giving", "paying", "tasting"]:
		climb = 0.0                                                  # something else came in between
		shift = Vector3.ZERO
	super(dt)


func _with_parent(what: String) -> bool:
	return is_instance_valid(big) and big.state == what


# ------------------------------------------------------------ on the road

func arrive(points: Array, slip := Callable(), sheet := Callable()) -> void:
	var run := new_run()
	state = "coming"
	if is_instance_valid(big) and not big.visible:                     # somebody still stands where they come from
		visible = false
		if not await _until(func() -> bool: return not is_instance_valid(big) or big.visible, run): return
	visible = true
	if points and _with_parent("together") and big.spot.distance_to(spot) < 1.5:
		state = "together"
		_goes_along()
		if not await _until(func() -> bool: return not _with_parent("together"), run): return
		_lets_go()
		points = [] if is_instance_valid(big) else points
		state = "coming"
	if slip.is_valid():
		if not await _order(points, slip, sheet, run): return
		points = []
	see(func() -> Variant: return cook.call() if left_to_go() < 5.5 and cook.is_valid() else null)
	walk(points + Paths.way(points[-1] if points else spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	await _take_seat(run)


## so far beside its parent: neither goes through the other's cloak, and their hands still meet
func apart() -> float:
	return clampf(Berth.side(big) + Berth.side(self) - 0.09, 0.50, 0.62) if is_instance_valid(big) else 0.56


## Beside its parent whatever that one does: where it turns, this one swings round it like the end of a line
func _travel(dt: float) -> void:
	if _free or not is_instance_valid(big):
		super(dt)
		return
	if dt <= 0.0:
		return
	var was := spot                                                    # (its parent has made its step of this picture already)
	var now := will_be(dt)
	spot = Vector3(now.origin.x, 0, now.origin.z)
	_goes = _goes.lerp((spot - was) / dt, 1.0 - exp(-12.0 * dt))
	speed = _goes.length()
	want_yaw = big.yaw                                                 # both look the same way, or their hands slip apart
	yaw = now.basis.get_euler().y
	_way = big._way if big._way else _way if speed > 0.12 else null      # (so that its feet walk)
	_gone = big._gone
	_turn_speed = big._turn_speed
	_high = now.origin.y


## where it is at the end of this picture, when its parent has made its step already
func will_be(dt: float) -> Transform3D:
	var off := apart() - 0.045 * minf(1.0, absf(big._turn_speed) / 1.3)      # in a quick bend their arms are stretched
	var side := Vector3(cos(big.yaw), 0, -sin(big.yaw)) * Puppet.SIGN[hand]
	var p := spot.move_toward(big.spot + side * off, FAST * dt)
	var now := spot - big.spot
	if now.length() > 0.25 and now.length() < 1.2:                            # round that one, not through it
		now = now.rotated(Vector3.UP, clampf(now.signed_angle_to(side, Vector3.UP), -FAST * dt / off, FAST * dt / off))
		p = big.spot + now.normalized() * move_toward(now.length(), off, FAST * dt)
	return Transform3D(Basis(Vector3.UP, lerp_angle(yaw, big.yaw, 1.0 - exp(-30.0 * dt))), Vector3(p.x, _ground(p), p.z))


var _goes := Vector3.ZERO                  # metres a second


func holds_hands() -> bool:
	return not _free


func _foot_goes(far: float) -> Array:
	return super(far) if _free else [spot + _goes.normalized() * far, yaw]


func _goes_along() -> void:
	_free = false
	hands[1 - hand].go(_in_its_hand, 0.35)
	if hand == 1:
		close.x = 0.75
	else:
		close.y = 0.75
	see(null)


func _lets_go() -> void:
	if not _free:
		_way = null
		if speed > 0.12:                                             # runs out, until it has a way of its own
			var out := Curve3D.new()
			out.add_point(spot)
			out.add_point(spot + dir(yaw) * (0.45 * speed * speed + 0.1))
			_way = out
			_gone = 0.0
	_free = true
	hands_free(0.3)
	if is_instance_valid(big):
		big.hands[hand].go(big.hang.bind(hand), 0.4)
		if hand == 0:
			big.close.x = 0.35
		else:
			big.close.y = 0.35


func _in_its_hand() -> Transform3D:
	var s := 1 - hand
	if not is_instance_valid(big) or big.met[hand] == Vector3.INF:
		return hang(s)
	return grip(s, global_transform.affine_inverse() * big.met[hand] - up() * ITS_PALM, up(), Vector3(Puppet.SIGN[s] * 0.2, 0.1, -1))


## this way its fingers point, up to its parent's
func up() -> Vector3:
	return Vector3(Puppet.SIGN[1 - hand] * 0.35, 1.0, -0.15).normalized()


## home again. With its parent, when that one goes too
func leave(way: Array) -> void:
	var run := new_run()
	state = "leaving"
	breath = 1.0
	lean = Vector3.ZERO
	if goes_on and not await _wish_away(run): return
	if eats == "bounce" and why and sitting == 0.0 and not await Moods.hop(self, run): return
	if is_down() and not await _get_up(run): return
	if _with_parent("leaving"):
		var a := yaw_to(way[1] - way[0])
		var there: Vector3 = way[0] + Vector3(cos(a), 0, -sin(a)) * Puppet.SIGN[hand] * apart()
		walk(_to(there), a)
		if not await _arrived(run): return
		_dark()
		see(func() -> Variant: return big.global_transform * big.puppet.joint("head") if _with_parent("leaving") else null)
		if not await _until(func() -> bool: return not _with_parent("leaving") or big.sets_off, run): return
		see(null)
		if _with_parent("leaving") and spot.distance_to(big.spot) < 1.2:       # (else it came too late, and goes by itself)
			_goes_along()
			if not await rest(1.2, run): return
			if cook.is_valid():                                          # looks back once more
				see(cook)
			if not await rest(1.6, run): return
			see(null)
		else:
			walk(way)
	else:
		walk(_to(way[0]) + way.slice(1))
	if not await _until(func() -> bool: return not walking() and (_free or not _with_parent("leaving")), run): return
	_lets_go()
	visible = false
	state = "away"
	gone.emit()


# ------------------------------------------------------------ at the counter

func _edge(s: int) -> Transform3D:
	var p := global_transform.affine_inverse() * Vector3(global_position.x, COUNTER, Kitchen.TABLE.y)
	return grip(s, p + Vector3(Puppet.SIGN[s] * 0.125, 0.026, 0.030), Vector3(-Puppet.SIGN[s] * 0.10, -0.12, -1), Vector3(0, -1, 0.1))


## what it holds goes over the edge first
func _bowl_up() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(), c + Vector3(0, 0.19, -0.23))


func _paper_up() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(Vector3.RIGHT, 0.95) * _flat_sheet().basis, c + Vector3(0.18, 0.24, -0.13))


## it tastes up there, where the cook sees its face: what it holds stays above the counter
func _before_chest() -> Transform3D:
	var t := super()
	t.origin.y = lerpf(t.origin.y, maxf(t.origin.y, COUNTER + 0.045 - global_position.y), smoothstep(0.10, 0.30, raised))
	return t


func _up_to(place: Vector3, run: int) -> bool:
	var both := not _holding and not is_instance_valid(_sheet) and state != "paying"
	if _holding:
		if is_instance_valid(_saucer):
			_plate.go(func() -> Transform3D: return _bowl_up() * Transform3D(Basis(), Vector3(0, -0.02, 0)), 0.35)
		else:
			_bowl_way.go(_bowl_up, 0.35)
	elif is_instance_valid(_sheet):
		_sheet_way.go(_paper_up, 0.35)
	shift = Vector3(0, -0.07, 0)                                     # into its knees,
	tilt = Vector3(0.25, 0, 0)
	if not await rest(0.32, run): return false
	shift = Vector3.ZERO
	var far := maxf(0.0, BEFORE - NEARER - place.z - NEAR)
	climb = LIES if state == "paying" else OVER if far > 0.0 else UP # and up, by its arms
	if not _holding:
		hands[1].go(_edge.bind(1), 0.26)
		if both:
			hands[0].go(_edge.bind(0), 0.26)
		close = Vector2(0.55 if both else close.x, 0.55)
	_hear("leather", puppet.joint("chest"), 0.7)
	if not await rest(0.50, run): return false
	tilt = Vector3.ZERO
	shift = Vector3(0, 0, -minf(far, 0.22))
	see(cook if cook.is_valid() and not _holding else look)          # aha!
	return await rest(0.35, run)


func _down_from(run: int) -> bool:
	if climb == 0.0:
		return true
	if _holding:
		if is_instance_valid(_saucer):
			_plate.go(func() -> Transform3D: return _bowl_up() * Transform3D(Basis(), Vector3(0, -0.02, 0)), 0.35)
			_bowl_way.go(_carry, 0.35)
		else:
			_bowl_way.go(_bowl_up, 0.35)
		reaching = false
		lean = Vector3.ZERO
		if not await rest(0.40, run): return false
	shift = Vector3.ZERO
	climb = 0.0
	return await rest(0.45, run)


# ------------------------------------------------------------ on the log

func sit(high: float, _secs := 0.0) -> void:
	super(high, 0.60)


func rise(_secs := 0.0) -> void:
	super(0.50)


## which side its parent sits on: 1 its right, -1 its left, 0 there is nobody
func _parent_side() -> float:
	if not is_instance_valid(big) or big.sitting < 0.9 or big.spot.distance_to(spot) > 0.9:
		return 0.0
	return signf((global_transform.affine_inverse() * big.global_position).x)


func patted() -> void:
	tilt = Vector3(-0.14, 0, 0.05 * _parent_side())
	shrug = Vector2(0.05, 0.05)
	await get_tree().create_timer(0.16).timeout
	if state in ["waiting", "resting"]:
		tilt = Vector3(0.08, 0, 0)
		shrug = Vector2.ZERO


## it can't sit still
func _pass_time(run: int) -> void:
	while await rest(_luck.randf_range(0.7, 1.8), run):
		breath = 1.0
		if waited > float(Figure.of(kind, "sleepy")) * LATE and state == "waiting":
			await _doze(run)
			return
		var by := _parent_side()
		match _luck.randi_range(0, 5):
			0:                                                          # kicks its legs as high as they go
				swings = 1.9
				see(null)
				tilt = Vector3(0.10, 0, 0.10)
				if not await rest(1.6, run): return
				tilt.z = -0.10
				if not await rest(1.4, run): return
				tilt = Vector3.ZERO
			1:                                                          # is it ready? is it ready now?
				see(cook if cook.is_valid() else null)
				lean = Vector3(0.12, 0, 0.16)
				shrug = Vector2(0.04, 0.04)
				if not await rest(1.1, run): return
				lean.z = -0.16
				if not await rest(1.1, run): return
				shrug = Vector2.ZERO
				lean = Vector3.ZERO
			2:                                                          # leans against its parent, and looks up at it
				if by == 0.0:
					continue
				see(func() -> Variant: return big.global_transform * big.puppet.joint("head") if is_instance_valid(big) else null)
				lean = Vector3(0, 0, 0.20 * by)
				swings = 0.5
				if not await rest(_luck.randf_range(2.0, 3.2), run): return
				lean = Vector3.ZERO
				see(null)
			3:                                                          # warms its hands like the big ones
				see(fire)
				lean = Vector3(0.16, 0, 0)
				swings = 0.3
				for s in 2:
					hands[s].go(_to_fire.bind(s), 0.7, Vector3(0, 0.04, 0), 0.08 * s)
				close = Vector2(0.0, 0.0)
				if not await rest(_luck.randf_range(1.8, 2.8), run): return
				lean = Vector3.ZERO
				hands_free(0.7)
			4:                                                          # there! over there! No, nothing
				see(null)
				var side := 1.0 if _luck.randf() < 0.5 else -1.0
				tilt = Vector3(0.22, 0.9 * side, 0)
				if not await rest(0.9, run): return
				tilt = Vector3(0.05, -0.5 * side, 0)
				if not await rest(0.7, run): return
				tilt = Vector3.ZERO
			5:                                                          # tugs at its parent's cloak
				if by == 0.0:
					continue
				var s := 0 if by > 0.0 else 1
				hands[s].go(_at_sleeve.bind(s), 0.4)
				close = Vector2(0.8, close.y) if s == 0 else Vector2(close.x, 0.8)
				see(func() -> Variant: return big.global_transform * big.puppet.joint("head") if is_instance_valid(big) else null)
				if not await rest(0.45, run): return
				for i in 3:
					pat = 0.05
					if not await rest(0.12, run): return
					pat = 0.0
					if not await rest(0.14, run): return
				hands_free(0.5)
				if not await rest(0.6, run): return
				see(null)
		swings = 1.0


func _at_sleeve(s: int) -> Transform3D:
	if not is_instance_valid(big):
		return on_knee(s)
	var k: float = Puppet.SIGN[s]
	var e := global_transform.affine_inverse() * (big.global_transform * big.puppet.joint("elbow_" + Puppet.SIDES[1 - s]))
	return grip(s, e + Vector3(-k * (0.085 + pat), -0.03 - pat * 0.6, -0.02), Vector3(k, 0.15, -0.35), Vector3(0, -0.4, -1))


## fast asleep, against its parent if that sits there
func _doze(run: int) -> void:
	var by := _parent_side()
	var side := by if by != 0.0 else 1.0
	see(null)
	hands_free(0.8)
	swings = 0.4
	tilt = Vector3(0.24, 0, 0)                                           # one big yawn
	shrug = Vector2(0.06, 0.06)
	if not await rest(1.1, run): return
	shrug = Vector2.ZERO
	tilt = Vector3(-0.30, 0, 0.10 * side)
	if not await rest(1.2, run): return
	tilt = Vector3(0.05, 0, 0)
	if not await rest(0.6, run): return
	lean = Vector3(0.04, 0, (0.34 if by != 0.0 else 0.10) * side)
	tilt = Vector3(-0.30, 0, 0.30 * side)
	swings = 0.0
	if not await rest(1.0, run): return
	asleep = true
	face.say("asleep")
	breath = 0.0
	while run == _run:
		_hear("snore", puppet.joint("head"), 0.45)
		tilt.x = -0.26
		shrug = Vector2(0.02, 0.02)
		if not await rest(1.5, run): return
		tilt.x = -0.32
		shrug = Vector2(-0.018, -0.018)
		if not await rest(1.9, run): return


func _show(what: String) -> void:
	super(what)
	swings = {delighted = 2.2, pleased = 1.4, disgusted = 0.2, bitter = 0.2, burnt = 0.1, asleep = 0.0}.get(what, 0.7)
