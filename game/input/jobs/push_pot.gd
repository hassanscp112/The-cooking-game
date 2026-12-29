extends HandJob
## An empty hand on the rim of the hanging pot: it swings where you push it, and on by itself when you let go.

var _on: Hung
var _off := Vector2.ZERO         # how far the hand has gone, metres
var _takes := false               # a click on a journey: both hands take it off its hook
var _grip := Transform3D()       # where it holds the rim, in the pot's own space


func title() -> String:
	return "push"


func motion() -> String:
	return "side"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Hung or hit.collider.where != "chain":
		return null
	return hit.collider if (hit.collider.global_transform.affine_inverse() * (hit.position as Vector3)).y <= 0.40 else null      # by its handle it goes up and down: lift_pot.gd


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_off = _on.lean * Hung.LONG
	_takes = false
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


func frame(_dt: float, drag: Vector2) -> Transform3D:
	var see := f.cook.facing()
	var way := see * Vector3(drag.x, 0, drag.y) * 0.42
	_off = (_off + Vector2(way.x, way.z)).limit_length(Hung.FAR * Hung.LONG)
	var h := f.hand()
	var there := _on.global_transform * _grip
	var close := smoothstep(0.10, 0.02, h.aim.origin.distance_to(there.origin))
	h.reach_to = _on
	h.mood = "steady"
	h.near = close
	if close > 0.3:
		_on.held_out(_off)
	return there


func work_at() -> Vector3:
	return _on.top + Vector3(0, 0.27 - _on.long(), 0)


func end(moved: float, seconds: float) -> void:
	_takes = moved < 0.03 and seconds < 0.3 and Travel.comes_off(f, _on)
	_on.held_out(Vector2.INF)
	f.hand().reach_to = null
	f.hand().mood = "rest"


func grabs() -> Item:
	return _on if _takes and is_instance_valid(_on) and _on.where == "chain" else null
