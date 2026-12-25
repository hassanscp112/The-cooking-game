class_name Shift
extends Haul
## What both hands hold of a fire, a rest or the salt tray while it is moved on the cart's table, see on_cart.gd: nobody sees it, and its place is the
## place of that piece. It goes where its cook looks, never off the table, and as high as needed over what stands there.

const LOW := 0.035                           # so high it is over the wood where nothing is in its way,
const OVER := 0.045                          # and over whatever is, the hands under its rim too,
const HIGHEST := 0.30                        # but nobody lifts a pot over their head
const REACH := 1.30                          # so far from its cook it goes, metres: arms are only so long
const RIM := 0.010                           # the fist closes so far under the upper edge
const INTO := 0.006                          # and has so much of it inside
const LEFT := 1.75                           # further away than this nobody carries it: it goes back down where it last fitted

var cart: OnCart
var _apart := Vector2()                      # from where one looked to its zero, when it was taken
var _to := Vector2()
var _high := 0.0
var _way := 0.0                              # how it is turned
var _base := Vector3()
var _regrip := 0.0                           # the way its cook looked when the hands took hold
var _fitted := Transform3D()                 # where it could have stood last


func load_up() -> Array[Item]:
	return cart.loose(station)


func ready_for(c: Cook) -> void:
	var l := cart.line(station)
	global_transform = l.at
	_goal = global_transform
	reset_physics_interpolation()
	_base = global_position
	_to = Vector2(_base.x, _base.z)
	_apart = _to - _aim(c)
	_way = 0.0
	_high = 0.0
	_fitted = global_transform


func _up() -> void:
	cart.lift(station)


func _down_now(to: Transform3D) -> void:
	cart.put(station, to, _stood)


func _was() -> Transform3D:
	return cart.up[station].base if cart.up.has(station) else cart.line(station).at


func _is_at() -> Transform3D:
	return cart.up[station].now if cart.up.has(station) else cart.line(station).at


func _hull() -> PackedVector2Array:
	return OnCart.outline(cart.line(station))


func _line() -> Mark:
	var m := Mark.new()
	m.out = 0.022
	m.wide = 0.026
	m.over = 0.012                                       # the table is even: whatever stands on it hides the line
	return m


## A hand round its rim on each side, seen from its cook: of a long thing at the ends that look sideways. A ray looks for the iron or the wood there
func grip_of(c: Cook, side: float) -> Transform3D:
	_regrip = c.yaw
	var l := cart.line(station)
	var right := Basis(Vector3.UP, c.yaw).x * side
	var out := right
	var far := 0.0
	if l.has("round"):
		far = l.round
	else:
		var x := global_basis.x * signf(global_basis.x.dot(right))
		var z := global_basis.z * signf(global_basis.z.dot(right))
		var ends: bool = absf(x.dot(right)) * float(l.half.x) > absf(z.dot(right)) * float(l.half.y)
		out = x if ends else z
		far = l.half.x if ends else l.half.y
	var off: Vector2 = l.get("off", Vector2.ZERO)
	var mid := global_transform * Vector3(off.x, 0, off.y)
	mid.y = global_position.y + maxf(float(l.high) - RIM, float(l.high) * 0.5)
	var at := mid + out * far
	var q := PhysicsRayQueryParameters3D.create(mid + out * 0.6, mid, 1)
	for i in 6:
		var hit := kitchen.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		if hit.collider == l.body:
			at = hit.position
			break
		q.exclude += [hit.rid]
	at -= out * INTO
	return global_transform.affine_inverse() * Grips.round_it(at, out.cross(Vector3.UP) * side, 0.020, (c.shoulder(side) + out * 0.42 - at).normalized(), side)       # the arm comes from outside, not across the pan


## where on the table its cook looks
func _aim(c: Cook) -> Vector2:
	var eye := c.head
	var d := c.gaze() * Vector3.FORWARD
	var t := 2.0 if d.y > -0.05 else clampf((Kitchen.TOP + 0.04 - eye.y) / d.y, 0.0, 2.0)
	return Vector2(eye.x + d.x * t, eye.z + d.z * t)


func follow(dt: float) -> void:
	var c := cook()
	if c == null or dt <= 0.0 or not cart.up.has(station):
		return
	dt = minf(dt, 0.05)
	_t += dt
	_look -= dt
	_turn += spin
	spin = 0.0
	_way = lerp_angle(_way, _turn, 1.0 - exp(-9.0 * dt))
	var turned := Basis(Vector3.UP, _way) * _was().basis
	# where the look wants it, on the table and within reach
	var want := _aim(c) + _apart
	want = c.place + (want - c.place).limit_length(REACH)
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	for p in _hull():
		var q := turned * Vector3(p.x, 0, p.y)
		box = box.expand(Vector2(q.x, q.z))
	want = _round_sticks(want, turned)
	want = want.clamp(OnCart.TABLE.position - box.position + Vector2.ONE * 0.002, OnCart.TABLE.end - box.end - Vector2.ONE * 0.002)
	var step := (want - _to) * (1.0 - exp(-11.0 * dt))
	_to += step.limit_length(2.4 * dt)
	_high = lerpf(_high, _over(turned), 1.0 - exp(-14.0 * dt))
	global_transform = Transform3D(turned, Vector3(_to.x, _base.y + _high * smoothstep(0.0, WHILE, _t) * (1.0 - letting), _to.y))
	cart.pose(station, global_transform)
	for o in cargo:
		o.global_transform = (global_transform * o.seat).orthonormalized()
		_carried_too(o)
	if absf(wrapf(c.yaw - _regrip, -PI, PI)) > 0.45 or spin == 0.0 and absf(_turn - _gripped) > 0.3 and absf(_way - _turn) < 0.08:
		_gripped = _turn
		for h in c.hands:
			if h.held == self:
				kitchen.shift(h, grip_of(c, h.side), 0.20)
	for h in c.hands:
		if h.held == self:
			h.aim = global_transform * h.grip
	_looks(global_transform, dt)
	if fits == "":
		_fitted = _seen
	if c.place.distance_to(_to) > LEFT and letting == 0.0:
		global_transform = _fitted
		cart.set_down(self)
		kitchen.flat._let_go_left()
		kitchen.release(c.hands[0])


## a ladle leans out of its pot higher than anybody lifts: past it one goes at its side, not through its stick
func _round_sticks(want: Vector2, turned: Basis) -> Vector2:
	var l := cart.line(station)
	var off: Vector2 = l.get("off", Vector2.ZERO)
	var o := turned * Vector3(off.x, 0, off.y)
	var low := global_position.y
	var top := low + float(l.high) + 0.10
	for it in kitchen.items:
		if not it.card.get("dips") or it in cargo or it.global_position.distance_squared_to(global_position) > 1.0:
			continue
		for s: Dictionary in it.card.solid:
			if not s.has("bar"):
				continue
			var a: Vector3 = it.global_transform * s.bar
			var b: Vector3 = it.global_transform * s.to
			if maxf(a.y, b.y) < low or minf(a.y, b.y) > top:
				continue
			var p := a.lerp(b, clampf((low - a.y) / (b.y - a.y), 0.0, 1.0)) if absf(b.y - a.y) > 0.01 else a
			var q := a.lerp(b, clampf((top - a.y) / (b.y - a.y), 0.0, 1.0)) if absf(b.y - a.y) > 0.01 else b
			var mid := want + Vector2(o.x, o.z)
			var stick := Geometry2D.get_closest_point_to_segment(mid, Vector2(p.x, p.z), Vector2(q.x, q.z))
			var d := mid - stick
			d = d.normalized() if d.length() > 0.004 else Vector2(1, 0)
			var wide: float = l.round if l.has("round") else absf(turned.x.x * d.x + turned.x.z * d.y) * float(l.half.x) + absf(turned.z.x * d.x + turned.z.z * d.y) * float(l.half.y)
			var short: float = wide + float(s.r) + 0.015 - mid.distance_to(stick)
			if short > 0.0:
				want += d * short
	return want


## so high it has to be there to go over everything
func _over(turned: Basis) -> float:
	var at := Transform3D(turned, Vector3(_to.x, _base.y, _to.y))
	var top := 0.0
	for b in cart._touches(station, at, 1 | LAYER, -0.05):
		var it := b as Item
		if it and (it in cargo or it is Haul):
			continue
		top = maxf(top, 0.03)
		if it and not it.kind in ["ladle", "bigladle"]:
			top = maxf(top, (it.global_transform * it.skin.get_aabb()).end.y - Kitchen.TOP)
	return LOW + (minf(top, HIGHEST) + OVER if top > 0.0 else 0.0)


func _has_room(on: Transform3D) -> String:
	return cart.may_stand(station, on)


func look_now() -> void:
	_whole = true
	_seen = on_ground(global_transform)
	fits = cart.may_stand(station, _seen)


func on_ground(to: Transform3D) -> Transform3D:
	var on := Transform3D(to.basis, Vector3(to.origin.x, _base.y, to.origin.z))
	var was := cart.first(station)
	return was if on.origin.distance_to(was.origin) < 0.07 and on.basis.x.distance_to(was.basis.x) < 0.2 else on


func _set_now(to: Transform3D) -> void:
	cart.pose(station, to)
