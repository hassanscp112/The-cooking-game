extends HandJob
## An empty hand on the rim of the hanging pot: it swings where you push it, and on by itself when you let go.
## Hold on to it without moving, and a ring fills: then it tips over, away from you, and what is in it runs out beside the fire. Let go, and it swings back
## with what is left. Whoever pushes first only pushes, so nobody throws a good soup away by accident.
## It never comes off its hook from here, also on a journey: a click at the soup is meant for the soup. That is done at its handle, see lift_pot.gd

const STILL := 0.35              # seconds until the ring comes up,
const FULL := 1.30               # and until it is full
const MOVES := 0.05              # heights of the picture: more, and it is a push

var _on: Hung
var _off := Vector2.ZERO         # how far the hand has gone, metres
var _grip := Transform3D()       # where it holds the rim, in the pot's own space
var _t := 0.0                    # seconds on the rim
var _went := 0.0
var _can := false
var _away := 1.0                 # to which side it tips, see Hung.tip
var _over := 0.0                 # how far, radians. 0: not yet


func title() -> String:
	return "push"


func motion() -> String:
	return "hold" if ring() or _over > 0.0 and f.state == FlatHands.WORK else "side"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Hung or hit.collider.where != "chain":
		return null
	_looks = hit.collider
	return hit.collider if (hit.collider.global_transform.affine_inverse() * (hit.position as Vector3)).y <= 0.40 else null      # by its handle it goes up and down: lift_pot.gd


## what one can't know by looking at it
func more() -> String:
	return "Hold still to tip it out" if is_instance_valid(_looks) and _looks.may_tip() and _looks.has_something() else ""


var _looks: Variant


func ring() -> Dictionary:
	if not _can or _t < STILL or _over > 0.15:
		return {}
	return {what = "tip out", word = "Tip it out", part = clampf((_t - STILL) / FULL, 0.0, 1.0), knocks = 1, grey = false, busy = false}


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_t = 0.0
	_went = 0.0
	_over = 0.0
	_can = _on.may_tip() and _on.has_something()
	_off = _on.lean * Hung.LONG
	var inv := on.global_transform.affine_inverse()
	var see := f.cook.facing()
	var p := inv * at
	# on the side where the cook stands, wherever they pointed; and not on the ladle's handle
	var to_me := inv.basis * see.z
	var a := clampf(see.x.dot(on.global_basis * p) / 0.3, -0.8, 0.6) * 0.9
	for o in on.cargo:
		var stick := o.seat.basis * Vector3(0, 0, 1)
		var gap := angle_difference(atan2(stick.x, stick.z), atan2(to_me.x, to_me.z) + a)
		if absf(gap) < 0.38:
			a += (0.38 - absf(gap)) * (1.0 if gap > 0.0 else -1.0)
	var way := Vector3(to_me.x, 0, to_me.z).normalized().rotated(Vector3.UP, a)
	# the palm lies on the rim from above, the wrist on this side
	var y := (Vector3.UP * 0.9 + way * 0.45).normalized()
	var z := inv.basis * f._arm(at, 1.0)
	z = Vector3(z.x, 0, z.z).normalized() + way * 0.6
	z = (z - y * z.dot(y)).normalized()
	var c := way * 0.292 + Vector3.UP * 0.366
	_grip = Grips._at(Basis(y.cross(z), y, z), c, Vector3(-0.004, -0.0185, -0.052))


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var there := _on.global_transform * _grip if _on.tip == 0.0 else _palm()
	var close := smoothstep(0.10, 0.02, h.aim.origin.distance_to(there.origin))
	h.reach_to = _on
	h.mood = "steady"
	h.near = close
	var see := f.cook.facing()
	if _over > 0.0:                                          # it goes over by itself. Pushing makes it quicker, pulling holds it back
		_over = clampf(_over + dt * 1.15 - drag.y * 3.0, 0.02, Hung.OVER)
		_on.tipped(_over * _away)
		var out := _on.hanging(Vector2.ZERO).basis.z * _away * Hung.FAR * Hung.LONG * smoothstep(0.0, 0.8, _over)
		_off = _off.lerp(Vector2(out.x, out.z), 1.0 - exp(-6.0 * dt))
		_on.held_out(_off)
		return there
	_went += drag.length()
	if _went > MOVES:
		_can = false
	if close > 0.3:
		_t += dt
		if _can and _t > STILL + FULL:
			var me := _on.hanging(Vector2.ZERO).affine_inverse() * f.cook.head
			_away = -1.0 if me.z > 0.0 else 1.0
			_over = 0.02
	if _went > MOVES or _t < STILL:                          # a hand that shakes a little holds it still
		var way := see * Vector3(drag.x, 0, drag.y) * 0.42
		_off = (_off + Vector2(way.x, way.z)).limit_length(Hung.FAR * Hung.LONG)
	if close > 0.3:
		_on.held_out(_off)
	return there


const SIDE := [[0.0, 0.0], [0.144, 0.014], [0.252, 0.092], [0.294, 0.190], [0.270, 0.306], [0.302, 0.364]]      # the pot from outside: [radius, height]

## The hand stays where it is, on your side of the pot, and the pot rolls along under it: from its rim over its belly to its bottom. In the world
func _palm() -> Transform3D:
	var base := _on.hanging(_on.lean)
	var over := absf(_on.tip)
	var beside := clampf((_grip * Vector3(-0.004, -0.0185, -0.052)).x, -0.13, 0.13)
	var spot := Vector2.ZERO
	var out := Vector2.ZERO
	for i in 5:                                              # so it doesn't jump where the belly begins
		var hit := _skin_at(0.28 - over + (i - 2) * 0.12, beside)
		out += Vector2(hit.z, hit.w)
		if i == 2:
			spot = Vector2(hit.x, hit.y)
	out = out.normalized()
	# from the upright pot's half plane (towards you, up from its ears) to the world
	var turn := func(v: Vector2) -> Vector2: return v.rotated(over)
	spot = turn.call(spot)
	out = turn.call(out)
	var at := base * Vector3(beside, Hung.EARS + spot.y, -_away * spot.x)
	var y := (base.basis * Vector3(0, out.y, -_away * out.x)).normalized()
	var z := f._arm(at, 1.0).normalized() + Vector3.DOWN * 0.3
	z = (z - y * z.dot(y)).normalized()
	var flat := Grips._at(Basis(y.cross(z), y, z), at + y * 0.004, Vector3(-0.004, -0.0185, -0.052))
	return (_on.global_transform * _grip).interpolate_with(flat, smoothstep(0.0, 0.5, over))


## what a ray from between the ears meets in that direction, in the half plane on your side, `beside` its middle: [out, up, and the same of how it looks there]
static func _skin_at(a: float, beside: float) -> Vector4:
	var d := Vector2.from_angle(a) * 2.0
	var line: Array[Vector2] = []
	for p: Array in SIDE:
		line.append(Vector2(sqrt(maxf(0.0, p[0] * p[0] - beside * beside)), p[1] - Hung.EARS))
	line[0].x = 0.0
	line.push_front(line[0] * Vector2(1, 1) + Vector2(-0.5, 0.0))      # past the middle of its bottom
	for i in line.size() - 1:
		var x: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, d, line[i], line[i + 1])
		if x != null:
			var n := (line[i + 1] - line[i]).orthogonal().normalized()
			n = n if n.dot(d) > 0.0 else -n
			return Vector4(x.x, x.y, n.x, n.y)
	return Vector4(line[-1].x, line[-1].y, 0.6, 0.8)


func work_at() -> Vector3:
	return _on.top + Vector3(0, 0.27 - _on.long(), 0)


func end(_moved: float, _seconds: float) -> void:
	_on.tipped(0.0)
	_on.held_out(Vector2.INF)
	f.hand().reach_to = null
	f.hand().mood = "rest"
