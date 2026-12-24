class_name FlatHands
extends RefCounted
## Turns a point on a flat screen into a hand in the kitchen. Mouse and touch both come through here.
## It only ever sets where the hands are and how hard they close, so nothing else knows it isn't VR.

const REACH := 0.98
const HOVER := 0.052

## what the device says, refreshed every frame
var at := Vector2(320, 250)      # on the small picture
var grip := false
var tilting := false
var tilt := Vector2.ZERO         # radians: x sideways, y away and back
var lift := 0.0                  # metres pulled towards the eye
var walk := Vector2.ZERO
var look := Vector2.ZERO         # radians this frame, only while standing
var edge_turn := true
var fat := 0.026                 # how far around the point it looks for something to take: more for a finger

var cook: Cook
var active := 0                  # which hand the pointer moves
var view_size := Vector2(640, 360)
var over: Item                   # what the hand is about to take

enum { FREE, TAKING, PRESSING, HOLDING }
var state := FREE
var _was := false
var _since := 0.0
var _target: Item
var _parked: Array = [null, null]   # where the other hand stays, in the cook's own space
var _tilt := Vector2.ZERO
var _yaw_of := 0.0
var _speed := 0.0
var _last_point := Vector3.ZERO
var _swing := 0.0
var _press_floor := 1.0
var _press_food: Item


func hand() -> Hand:
	return cook.hands[active]


func other() -> Hand:
	return cook.hands[1 - active]


func swap() -> void:
	if state == TAKING or state == PRESSING:
		state = FREE
	var h := hand()
	h.reach_to = null
	h.mood = "rest"
	h.push = 0.0
	if h.held:
		_parked[active] = cook.global_frame().affine_inverse() * h.aim
	else:
		_parked[active] = null
		h.squeeze = 0.0
	active = 1 - active
	_parked[active] = null
	state = HOLDING if hand().held else FREE
	_was = grip
	_tilt = Vector2.ZERO
	_swing = 0.0
	if hand().held:
		_yaw_of = _yaw_now(hand())


func frame(dt: float) -> void:
	_body(dt)
	_park(dt)
	var h := hand()
	if h.held == null and state == HOLDING:              # somebody took it, or it slipped away
		state = FREE
	if not cook.leaning:
		_standing(dt)
		return
	var down := grip and not _was
	var up := _was and not grip
	_was = grip
	_since += dt
	match state:
		FREE:
			_hover(dt)
			if down:
				_begin()
		TAKING:
			_take(dt)
		PRESSING:
			_press(dt)
			if up:
				state = FREE
				h.push = 0.0
				h.mood = "rest"
				cook.kitchen.press_end(_press_food)
				_press_food = null
		HOLDING:
			_carry(dt)
			if up:
				_drop()


func _body(dt: float) -> void:
	var c := cook
	if c.leaning and edge_turn:
		var e := at / view_size * 2.0 - Vector2.ONE
		var ex := signf(e.x) * pow(clampf((absf(e.x) - 0.84) / 0.16, 0, 1), 1.4)
		var ey := signf(e.y) * pow(clampf((absf(e.y) - 0.84) / 0.16, 0, 1), 1.4)
		var straight := c.table_yaw()
		var off := clampf(angle_difference(straight, c.yaw - ex * 1.2 * dt), -0.95, 0.95)
		c.yaw = straight + off
		c.pitch = clampf(c.pitch - ey * 0.9 * dt, -1.12, -0.32)
	elif not c.leaning:
		c.yaw -= look.x
		c.pitch = clampf(c.pitch - look.y, -1.25, 0.9)
	if walk != Vector2.ZERO:
		var f := c.facing()
		var go := f * Vector3(walk.x, 0, walk.y).limit_length(1.0) * (0.85 if c.leaning else 1.7) * dt
		c.place = c.kitchen.room_for(c.place, c.place + Vector2(go.x, go.z))
		if c.leaning and walk.y > 0.5 and c.kitchen.table_gap(c.place) > 0.62:
			c.leaning = false
	look = Vector2.ZERO


func _park(dt: float) -> void:
	var o := other()
	if o.held == null:
		var t := cook.rest_place(o.number)
		t.origin += _make_room(t * Vector3(0, 0, -0.03)) * cook.lean
		o.aim = o.aim.interpolate_with(t, 1.0 - exp(-9.0 * dt))
		o.mood = "rest"
		o.squeeze = 0.0
	elif o.held == hand().held:
		pass                                            # both hands on one thing: _carry moves them together
	elif _parked[1 - active] != null:
		o.aim = cook.global_frame() * (_parked[1 - active] as Transform3D)


## the resting hand moves aside for whatever comes to stand there
func _make_room(p: Vector3) -> Vector3:
	var push := 0.0
	for it in cook.kitchen.items:
		var d := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.wide()
		push = maxf(push, 1.0 - smoothstep(0.03, 0.10, d))
	var h := hand().aim * Vector3(0, 0, 0.02)
	push = maxf(push, 1.0 - smoothstep(0.08, 0.17, Vector2(h.x - p.x, h.z - p.z).length()))
	return cook.facing() * Vector3(other().side * 0.10, -0.10, 0.20) * push


func _standing(_dt: float) -> void:
	var h := hand()
	if state == TAKING or state == PRESSING:
		state = FREE
	h.mood = "rest"
	h.push = 0.0
	if h.held:
		var t := cook.rest_place(active)
		t.origin = cook.head + cook.facing() * Vector3(h.side * 0.24, -0.42, -0.40)
		var b := _carry_basis(h, t.origin, 0.0)
		h.aim = Transform3D(b, t.origin) * Transform3D(Basis(), -h.held.tip()) * h.grip
		_was = grip
	else:
		h.aim = cook.rest_place(active)
		h.squeeze = 0.0
		_was = grip


# ---------------------------------------------------------------- looking for things

func _ray() -> Array:
	var cam := cook.camera
	return [cam.project_ray_origin(at), cam.project_ray_normal(at)]


func _space() -> PhysicsDirectSpaceState3D:
	return cook.get_world_3d().direct_space_state


func _find() -> Dictionary:
	var r := _ray()
	var q := PhysicsRayQueryParameters3D.create(r[0], r[0] + r[1] * 3.2, 1 | Item.LAYER)
	var hit := _space().intersect_ray(q)
	if hit and hit.collider is Item and not hit.collider.card.has("tray"):
		return hit
	# a fingertip is wider than a point: look a little around it
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = fat
	s.shape = ball
	s.collision_mask = Item.LAYER
	if hit and hit.collider is Item:                       # on a board: first whatever lies on it
		s.exclude = [hit.collider.get_rid()]
	s.transform = Transform3D(Basis(), r[0] + r[1] * 0.2)
	s.motion = r[1] * (2.6 if hit.is_empty() else (hit.position as Vector3).distance_to(r[0]) - 0.2)
	var f := _space().cast_motion(s)
	if f[1] < 1.0:
		s.transform.origin += s.motion * f[1]
		s.motion = Vector3.ZERO
		var i := _space().get_rest_info(s)
		if i:
			var o := instance_from_id(i.collider_id)
			if o is Item:
				return {collider = o, position = i.point, normal = i.normal}
	return hit


func _reachable(p: Vector3) -> Vector3:
	var s := cook.shoulder(hand().side)
	var d := p - s
	return p if d.length() < REACH else s + d.normalized() * REACH


func _arm_from(p: Vector3) -> Vector3:
	var a := cook.shoulder(hand().side) - p
	var near := 1.0 - smoothstep(0.22, 0.60, Vector2(cook.head.x - p.x, cook.head.z - p.z).length())
	return a + cook.facing() * Vector3(hand().side * lerpf(0.10, 0.50, near), 0, 0.12)   # close to you the elbow goes out, so the hand stays out of your face


func _hover(dt: float) -> void:
	var h := hand()
	var hit := _find()
	var r := _ray()
	var p: Vector3 = hit.position if hit else r[0] + r[1] * 1.1
	p = _reachable(p)
	h.squeeze = 0.0
	h.push = 0.0
	over = null
	var it: Item = hit.collider if hit and hit.collider is Item else null
	if it and it.global_position.distance_to(cook.shoulder(h.side)) > REACH + 0.18:
		it = null
	var goal: Transform3D
	if it and not (it is Dough and it.press_here(p)):
		over = it
		var inv := it.global_transform.affine_inverse()
		h.grip = it.grip_for(h.side, inv * p, inv.basis * _arm_from(p))
		goal = it.global_transform * h.grip
		var c := goal.origin
		goal.origin += goal.basis.y * 0.012 + Vector3.UP * 0.030 + (p - c).limit_length(0.05) * 0.12
		h.reach_to = it
		h.mood = "reach"
	else:
		h.reach_to = null
		h.mood = "rest"
		goal = _flat_hand(p, HOVER if not (it is Dough) else HOVER * 0.8)
	h.aim = h.aim.interpolate_with(goal, 1.0 - exp(-(24.0 if over else 40.0) * dt))


## palm down, fingertips just past the point
func _flat_hand(p: Vector3, height: float) -> Transform3D:
	var arm := _arm_from(p)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.10).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.055 + Vector3.UP * height)


# ---------------------------------------------------------------- closing the hand

func _begin() -> void:
	var h := hand()
	_since = 0.0
	if over:
		state = TAKING
		_target = over
		return
	state = PRESSING
	h.push = 0.0
	var hit := _find()
	_press_food = hit.collider if hit and hit.collider is Item else null
	_press_floor = hit.position.y if hit else 1.0


func _take(dt: float) -> void:
	var h := hand()
	if not is_instance_valid(_target):
		state = FREE
		return
	var goal := _target.global_transform * h.grip
	h.aim = h.aim.interpolate_with(goal, 1.0 - exp(-34.0 * dt))
	h.squeeze = minf(1.0, _since / 0.12)
	if h.aim.origin.distance_to(goal.origin) < 0.014 or _since > 0.16:
		cook.kitchen.grab(h, _target, h.grip)
		state = HOLDING
		_tilt = Vector2.ZERO
		_swing = 0.0
		_yaw_of = _yaw_now(h)
		_last_point = _target.global_transform * _target.tip()


func _drop() -> void:
	var h := hand()
	cook.kitchen.release(h)
	h.squeeze = 0.0
	state = FREE
	tilt = Vector2.ZERO
	lift = 0.0


# ---------------------------------------------------------------- pressing

func _press(dt: float) -> void:
	var h := hand()
	h.push = minf(1.0, h.push + dt * 3.2)
	h.squeeze = 0.0
	h.mood = "press"
	h.reach_to = null
	var r := _ray()
	# while it leans on the table the hand stays down there, and sweeps things along
	var dir: Vector3 = r[1]
	var y := _press_floor
	var soft := _press_food as Dough
	if soft:
		y = soft.top_at(h.aim * Vector3(0, 0, -0.02))
	var p: Vector3 = r[0] + dir * 1.0
	if dir.y < -0.02:
		p = r[0] + dir * ((y - r[0].y) / dir.y)
	p = _reachable(p)
	p.y = y
	var goal := _flat_hand(p, lerpf(HOVER * 0.7, 0.0165, minf(1.0, _since / 0.10)))
	if soft:
		goal.origin.y -= 0.006 + 0.014 * h.push                 # weight goes into the food; how far it gives is the food's business
		goal.origin.y = maxf(goal.origin.y, soft.floor_y() + 0.0185)
	h.aim = h.aim.interpolate_with(goal, 1.0 - exp(-26.0 * dt))


# ---------------------------------------------------------------- carrying

func _yaw_now(h: Hand) -> float:
	var z := h.held.global_basis.z
	return atan2(z.x, z.z)


## upright (or as its card says), turned so that the wrist lies the way your arm comes
func _carry_basis(h: Hand, p: Vector3, dt: float) -> Basis:
	var it := h.held
	var deg: Vector3 = it.card.get("carry", Vector3.ZERO)
	var own := Basis.from_euler(deg * PI / 180.0)
	var wrist := own * h.grip.basis.z
	var arm := _arm_from(p)
	var close := 1.0 - smoothstep(0.25, 0.62, Vector2(cook.head.x - p.x, cook.head.z - p.z).length())
	arm += cook.facing().x * h.side * close * 5.0 * (h.grip.origin - it.tip()).length()     # long tools lie sideways when they are near you
	var both := other().held == it
	if both or Vector2(wrist.x, wrist.z).length() > 0.25:
		var want := atan2(arm.x, arm.z) - atan2(wrist.x, wrist.z)
		if both:                                             # held with both hands it stays square to you
			var line := own * (cook.hands[0].grip.origin - cook.hands[1].grip.origin)
			var across := cook.facing().x
			want = atan2(across.x, across.z) - atan2(line.x, line.z)
		var off := angle_difference(_yaw_of, want)
		var slack: float = it.card.get("slack", 0.15)                # a wrist can bend a little, so not everything turns with you
		off = signf(off) * maxf(0.0, absf(off) - slack)
		_swing = minf(1.0, _swing + dt * 2.5)
		var most := clampf(1.8 / it.mass + 1.2, 1.5, 8.0) * dt        # heavy things turn slowly, or what lies on them would fly off
		_yaw_of += clampf(off * (1.0 - exp(-11.0 * _swing * dt)), -most, most) if dt > 0.0 else off
	return Basis(Vector3.UP, _yaw_of) * own


func _carry(dt: float) -> void:
	var h := hand()
	var it := h.held
	h.squeeze = 1.0
	h.reach_to = null
	over = null
	var r := _ray()
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = it.room()
	s.shape = ball
	s.collision_mask = 1 | Item.LAYER
	s.exclude = _not_mine(it)
	s.transform = Transform3D(Basis(), r[0] + r[1] * (0.34 + ball.radius))
	s.motion = r[1] * 3.0
	var f := _space().cast_motion(s)
	var p: Vector3 = s.transform.origin + s.motion * f[0]
	var sh := cook.shoulder(h.side)
	if p.distance_to(sh) > REACH:                        # as far as the arm goes, still under the pointer
		var oc: Vector3 = r[0] - sh
		var b := oc.dot(r[1])
		var disc := b * b - oc.length_squared() + REACH * REACH
		p = r[0] + r[1] * (-b + sqrt(disc)) if disc > 0.0 else _reachable(p)
	p = _on_top(it, p, r)
	p -= r[1] * lift
	_speed = lerpf(_speed, p.distance_to(_last_point) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	_last_point = p
	# it rides a little higher while it moves and settles down when you slow down
	p.y += -ball.radius + lerpf(0.003, 0.040, smoothstep(0.03, 0.45, _speed))
	var goal_tilt := tilt if tilting else Vector2.ZERO
	_tilt = _tilt.lerp(goal_tilt, 1.0 - exp(-(20.0 if tilting else 9.0) * dt))
	if not tilting:
		tilt = tilt.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * dt))
	var lean_b := Basis(cook.facing().z, -_tilt.x) * Basis(cook.facing().x, -_tilt.y)
	p.y += (sin(minf(absf(_tilt.x), 1.5)) + sin(minf(absf(_tilt.y), 1.5))) * minf(0.12, it.room() * 1.7)
	var b := lean_b * _carry_basis(h, p, dt)
	var goal := Transform3D(b, p - b * it.tip())
	if it.card.solid[0].has("wall"):                       # to pour, it has to be above the rim of what you pour into
		var into := cook.kitchen.vessel_at(goal.origin, it, 0.05)
		if into:
			goal.origin.y += maxf(0.0, cook.kitchen.rim_of(into) + 0.035 - goal.origin.y) * smoothstep(0.15, 0.7, _tilt.length())
	goal.origin = _over_rims(it, _out_of(it, goal))
	var under := p.y + 0.030 - (goal * h.grip).origin.y       # a turned wrist needs room above the table
	goal.origin.y += clampf(under, 0.0, 0.30) * smoothstep(0.1, 0.5, _tilt.length())
	h.aim = goal * h.grip
	var o := other()
	if o.held == it:
		o.aim = goal * o.grip


## a thing leaves a pot over the rim, never through its side
func _out_of(it: Item, goal: Transform3D) -> Vector3:
	var now := it.global_transform * it.tip()
	var v := cook.kitchen.vessel_at(now, it)
	if v == null:
		return goal.origin
	var rim := cook.kitchen.rim_of(v)
	var want := goal * it.tip()
	var mid := v.global_position
	var r: float = maxf(0.02, float(v.card.solid[0].wall[-1][0]) - it.room())
	var out := Vector2(want.x - mid.x, want.z - mid.z)
	if now.y > rim + 0.004 or out.length() < r:
		return goal.origin
	out = out.limit_length(r)
	return goal.origin + Vector3(mid.x + out.x, rim + 0.03, mid.z + out.y) - want


## what is too big to go in lies down on the rim, and near the middle it finds the middle: a lid
func _on_top(it: Item, p: Vector3, r: Array) -> Vector3:
	var mine := _round(it)
	for o in cook.kitchen.items:
		if o == it or o.holders or not o.is_vessel():
			continue
		var wide: float = o.card.solid[0].wall[-1][0]
		var rim := cook.kitchen.rim_of(o)
		if mine < wide or r[1].y > -0.05 or r[0].y < rim + 0.05:
			continue
		var q: Vector3 = r[0] + r[1] * ((rim - r[0].y) / r[1].y)
		var mid := Vector3(o.global_position.x, rim, o.global_position.z)
		var off := q - mid
		if off.length() < wide:
			return mid + off * smoothstep(0.04, 0.12, off.length()) + Vector3.UP * it.room()
	return p


func _with_handles(o: Item, wide: float) -> float:
	var out := wide
	for s: Dictionary in o.card.solid:
		if s.has("bar"):
			for p: Vector3 in [s.bar, s.to]:
				out = maxf(out, Vector2(p.x, p.z).length() + float(s.r))
	return minf(out, wide + 0.07)                          # a pan's long handle is no reason to stay away


## how wide its round part is
func _round(it: Item) -> float:
	var first: Dictionary = it.card.solid[0]
	return first.wall[-1][0] if first.has("wall") else first.get("r", it.room())


## and it goes into one, or past one, over the rim too, so a full bowl never shoves the pot away
func _over_rims(it: Item, to: Vector3) -> Vector3:
	var low := it.global_transform * it.tip()              # its lowest point
	var want := to + low - it.global_position
	var mine := _round(it)
	var riding := cook.kitchen.riders(it)
	for o in cook.kitchen.items:
		if o == it or o.holders or not o.is_vessel() or o in riding:
			continue
		var wide: float = o.card.solid[0].wall[-1][0]
		var rim := cook.kitchen.rim_of(o)
		var mid := Vector2(o.global_position.x, o.global_position.z)
		var a := Vector2(low.x, low.z)
		var b := Vector2(want.x, want.z)
		var far := a.distance_to(mid)
		var clear := _with_handles(o, wide) + mine + 0.015
		if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > clear:
			continue
		if far < wide and low.y < rim - 0.004:                # already in there
			continue
		if far < maxf(0.02, wide - mine) and b.distance_to(mid) < wide:   # above the opening, on its way in
			continue
		# it starts to rise a little before it gets there
		to.y += maxf(0.0, rim + (0.022 if mine < wide or far > 0.03 else 0.003) - want.y) * (1.0 - smoothstep(clear + 0.02, clear + 0.16, far))
		if low.y < rim and far > wide:                       # first up, then across
			var stop := mid + (a - mid).normalized() * maxf(clear, minf(far, b.distance_to(mid)))
			to.x += stop.x - want.x
			to.z += stop.y - want.z
		want = to + low - it.global_position
	return to


func _not_mine(it: Item) -> Array[RID]:
	var out: Array[RID] = [it.get_rid()]
	for i in cook.kitchen.items:                         # nor what it carries along, or what flies about
		if i != it and not i.resting() and (i.mass < 0.6 or i.holders or i.linear_velocity.length() > 0.6):
			out.append(i.get_rid())
	for i in cook.kitchen.riders(it):
		out.append(i.get_rid())
	return out
