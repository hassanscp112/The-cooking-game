extends HandJob
## A bit of dough: take a thick lump by its side and pull. It stretches, its neck gets thinner and thinner, and off it comes, into your hand.
## Let go before, and it creeps back.

const MOUSE := 0.50              # metres for a movement as high as the picture
const SIDE := 0.70               # further out than this share of the way to its edge you hold its side
const DoughRoll := preload("res://input/jobs/dough_roll.gd")
const LEAST := 0.016             # thinner than this it is a sheet and nothing to pull at

var _d: Dough
var _got: Dough                  # what has come off
var _at := Vector2.ZERO          # the bit's middle, in the dough's own space
var _r := 0.03
var _way := Vector2.ZERO         # out, in the world, seen from above
var _went := Vector2.ZERO        # how far the player has moved, in the world
var _soft := Vector2.ZERO
var _soft_v := Vector2.ZERO
var _t := 0.0
var _told := 0.0
var _creak := 0.0
var _hold := Transform3D()       # the hand on the bit


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func title() -> String:
	return "pull off"


func motion() -> String:
	return "out"


func alone(_t: float) -> Vector2:
	return toward(Vector3(_way.x, 0, _way.y)) * 0.24 if is_instance_valid(_d) and _got == null else Vector2.ZERO


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Dough or _bakery() == null:
		return null
	var d: Dough = hit.collider
	if not d.lies() or d.taken() or d.tall < LEAST or d.amount() < 60e-6 or DoughRoll.small(d):      # a small one is rolled between the hands
		return null
	var q := d.global_transform.affine_inverse() * (hit.position as Vector3)
	var p := Vector2(q.x, q.z)
	return d if p.length() > 0.01 and p.length() > d.edge_at(p.normalized()) * SIDE else null


func begin(on: Item, at: Vector3) -> void:
	_d = on
	_got = null
	var q := _d.global_transform.affine_inverse() * at
	var p := Vector2(q.x, q.z)
	var u := p.normalized()
	var edge := _d.edge_at(u)
	_r = minf(clampf(edge - p.length() + 0.024, 0.026, 0.046), edge * 0.52)
	_at = u * (edge - _r * 0.85)
	var w := _d.global_basis * Vector3(u.x, 0, u.y)
	_way = Vector2(w.x, w.z).normalized()
	_went = Vector2.ZERO
	_soft = Vector2.ZERO
	_soft_v = Vector2.ZERO
	_t = 0.0
	_told = 0.0
	_creak = 0.0
	f.cook.kitchen.claim(_d)


func near() -> float:
	return 0.50


func work_at() -> Vector3:
	return _d.global_position if is_instance_valid(_d) else f._spot


func help() -> Item:                                          # the other hand holds the rest
	return _d if is_instance_valid(_d) and _got == null and f._t > 0.15 else null


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if _got:                                                 # it is in the hand: up a little, and wherever you go
		var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
		_hold.origin += by
		_hold.origin.y = lerpf(_hold.origin.y, _d.global_position.y + 0.085, 1.0 - exp(-4.0 * dt)) if is_instance_valid(_d) else _hold.origin.y
		return _hold
	if not is_instance_valid(_d) or not _d.lies():
		return h.aim
	_t += dt
	h.reach_to = null
	h.mood = "squeeze"
	h.push = smoothstep(0.0, 0.2, _t)
	if _t > 0.10 and _d.pull.is_empty():
		_bakery().act(_d, "bit", [snappedf(_at.x, 0.0005), snappedf(_at.y, 0.0005), snappedf(_r, 0.0005)])
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_went += Vector2(by.x, by.z)
	var out := maxf(_went.dot(_way), 0.0)                    # it only comes outwards, and a little to the sides
	var aside := _went - _way * _went.dot(_way)
	_went = _way * maxf(_went.dot(_way), -0.01) + aside.limit_length(0.02 + out * 0.6)
	var a := Glide.ease_to(_soft.x, _soft_v.x, _went.x, 0.10, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, _went.y, 0.10, dt)
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)
	var far := maxf(_soft.dot(_way), 0.0)
	var most := _d.stretches(_r)
	var by3 := Vector3(_soft.x, minf(far * 0.32, 0.05), _soft.y)
	if _d.pull:
		_d.pull_to(_d.global_basis.inverse() * by3)
		_told += dt
		if _told > 0.08:
			_told = 0.0
			var w: Vector3 = _d.pull.by
			_bakery().tell(_d, "out", [snappedf(w.x, 0.0005), snappedf(w.y, 0.0005), snappedf(w.z, 0.0005)])
		_creak += _soft_v.length() * dt
		if _creak > 0.035:
			_creak = 0.0
			Sfx.play("dough_pull", _d.global_position, clampf(0.25 + far / most * 0.4, 0.2, 0.6))
			Sfx.buzz(5)
	var p: Vector3 = _d.global_transform * _d.bit_at() if _d.pull else _d.global_transform * Vector3(_at.x, _d.height(_at.x, _at.y) * 0.8, _at.y)
	_hold = _grip(p, smoothstep(0.0, 0.15, _t))
	if far > most and _d.pull:
		_off()
	return _hold


func _off() -> void:
	_got = _bakery().tear(_d)
	if _got == null:
		return
	Sfx.buzz(20)
	f.cook.kitchen.grab(f.hand(), _got, _got.global_transform.affine_inverse() * f.hand().aim)
	_hold = _got.global_transform


## the hand round the bit, from above and outside
func _grip(p: Vector3, down: float) -> Transform3D:
	var arm := f._arm(p, 1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.45).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.052 + y * lerpf(0.050, 0.016, down))


func end(moved: float, seconds: float) -> void:
	var h := f.hand()
	h.push = 0.0
	if _got == null:
		h.mood = "rest"
		if is_instance_valid(_d):
			if _d.pull:
				_bakery().act(_d, "off", [])
			_bakery().done(_d)
			if seconds < 0.22 and moved < 0.03:              # a click: the whole of it is in your hand
				f._start_take.call_deferred(_d)
	elif is_instance_valid(_d):
		_bakery().done(_d)
