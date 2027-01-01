extends HandJob
## Shaking freshly cut noodles up: both hands go into the strips and lift them to and fro, and they come loose, until all of them are one heap.

const MOUSE := 0.42
const MUCH := 1.6               # so much looser for a movement as high as the picture
const TELL := 0.10

var _s: Ribbons
var _at := Vector2.ZERO          # along the strips, across them
var _soft := Vector2.ZERO
var _v := Vector2.ZERO
var _went := 0.0
var _tell := 0.0
var _t := 0.0
var _heard := 0.0
var _left := Transform3D()
var _late := 0


func title() -> String:
	return "shake up"


func motion() -> String:
	return "fro"


func alone(t: float) -> Vector2:
	return away_and_back(t, 0.45)


func fits(held: Item, hit: Dictionary) -> Item:
	if held or f.other().held or hit.is_empty():
		return null
	var s := hit.collider as Ribbons
	return s if s and s.dough_id == 0 and s.cuts.size() > 0 else null


func begin(on: Item, at: Vector3) -> void:
	_s = on as Ribbons
	_late = 0
	var q := _s.global_transform.affine_inverse() * at
	_at = Vector2(q.x, q.z)
	_soft = _at
	_v = Vector2.ZERO
	_went = 0.0
	_tell = 0.0
	_t = 0.0
	_heard = 0.0


func _bounds() -> Array:
	var b: Dictionary = _s.card.solid[0]
	return [b.box, b.half]


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.reach_to = null
	if not is_instance_valid(_s):
		h.mood = "steady"
		h.push = 0.0
		return h.aim
	var by := _s.global_basis.inverse() * (f.cook.facing() * Vector3(drag.x, 0, drag.y)) * MOUSE
	var b := _bounds()
	_at += Vector2(by.x, by.z)
	_at.x = clampf(_at.x, b[0].x - b[1].x, b[0].x + b[1].x)
	_at.y = clampf(_at.y, b[0].z - b[1].z - 0.02, b[0].z + b[1].z + 0.02)
	var e := Glide.ease_to(_soft.x, _v.x, _at.x, 0.14, dt)
	var g := Glide.ease_to(_soft.y, _v.y, _at.y, 0.14, dt)
	_soft = Vector2(e.x, g.x)
	_v = Vector2(e.y, g.y)
	_went += drag.length()
	_tell += dt
	if _tell > TELL and _went > 0.004 and _t > 0.15:
		var much := _went * MUCH
		NoodleCuts.at(f.cook.kitchen).toss(_s, _soft.x, minf(much, 0.25))
		_heard += _went
		_went = 0.0
		_tell = 0.0
		if _heard > 0.22:
			_heard = 0.0
			Noodles.at(f.cook.kitchen).slap(_middle(), 0.12, 0.45 * _s.floury, f.cook.facing().x)
	h.mood = "reach"
	h.push = 0.0
	_left = _pose(-1.0)
	return _pose(1.0)


func _middle() -> Vector3:
	return _s.global_transform * Vector3(_soft.x, 0.01, _soft.y)


## hollow hands on both sides of where you are, one up while the other is down
func _pose(side: float) -> Transform3D:
	var c := f.cook.facing()
	var p := _middle()
	var beat := sin(_t * 8.0 + (0.0 if side > 0.0 else PI)) * smoothstep(0.03, 0.30, _v.length())
	p += c.x * side * 0.052 + Vector3.UP * (0.032 + 0.024 * beat)
	var arm := f._arm(p, side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + c.x * side * 0.25).normalized()
	var y := (Vector3.UP * 0.9 + c.x * side * 0.35 - z * 0.45).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.055)


func left(_dt: float) -> Variant:
	if f._t < 0.12 or not is_instance_valid(_s):
		return null
	var o := f.other()
	o.mood = "reach"
	o.push = 0.0
	o.reach_to = null
	return _left


func work_at() -> Vector3:
	return _middle() if is_instance_valid(_s) else f.hand().aim.origin


func near() -> float:
	return 0.48


func end(moved: float, _seconds: float) -> void:
	f.hand().push = 0.0
	if is_instance_valid(_s) and moved < 0.03:               # a click shakes them once
		NoodleCuts.at(f.cook.kitchen).toss(_s, _soft.x, 0.35)


func busy() -> bool:                                         # the last ones still fall into place. Then NoodleCuts makes the bundle
	if is_instance_valid(_s) and _s.looseness() >= Ribbons.LET:
		_late += 1
		return _late < 90
	return false
