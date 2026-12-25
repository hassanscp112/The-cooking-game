extends HandJob
## Many pieces onto the noodles, out of your hand or off the knife. A click lays one where you point, or a pinch of small ones.
## Keep pressing and move, and they come down one after the other along the way.

const Top := preload("res://input/jobs/noodle_top.gd")
const Sweep := preload("res://input/jobs/sweep.gd")
const MOUSE := 0.50
const EVERY := 0.12              # seconds between two
const PINCH := 6.0e-6            # cubic metres that come down at once

var _v: Item
var _p := Vector2.ZERO
var _t := 0.0
var _next := 0.0
var _laid := 0
var _done := false
var _lean := 0.0
var _rng := RandomNumberGenerator.new()


func title() -> String:
	return "lay"


func motion() -> String:
	return "side"


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not f.cook.kitchen.has_node("Cuts") or not _heap().loaded(held):
		return null
	_v = Top.bowl_at(f.cook.kitchen, held, hit)
	if _v:
		_p = Top.spot(f, _v)
	return _v


func _middle() -> Vector3:
	var b := Noodles.at(f.cook.kitchen).in_it(_v)
	return _v.global_transform * Vector3(_p.x, b.crest(_p.length()) if b else 0.05, _p.y)


func _pose() -> Transform3D:
	var it := f.hand().held
	var c := _middle()
	if it.kind == "knife":
		var blade := (f.cook.facing() * Vector3(-0.90, 0, -0.45)).normalized()
		var z := -(blade * cos(0.12) + Vector3.DOWN * sin(0.12))
		var up := (Vector3.UP - z * z.y).normalized().rotated(-z, _lean)
		var b := Basis(up, z.cross(up), z)
		return Transform3D(b, c + Vector3.UP * 0.085 - blade.cross(Vector3.UP) * 0.045 - b * (it.card.solid[0].box as Vector3))
	var p := c + Vector3.UP * 0.105 + f.cook.facing().x * 0.055
	var level := f._turned(p, false)
	var axis := level * f.hand().use.basis.z
	return Transform3D(Basis(Vector3(axis.x, 0, axis.z).normalized(), _lean) * level, p)


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_v):
		return null
	_lean = 0.0
	return _pose()


func begin(on: Item, _at: Vector3) -> void:
	_v = on
	_t = 0.0
	_next = 0.16
	_laid = 0
	_done = false
	_lean = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	if it == null or not is_instance_valid(_v) or Noodles.at(f.cook.kitchen).in_it(_v) == null:
		_done = true
		_laid = maxi(_laid, 1)
		return f.hand().aim if it == null else it.global_transform
	var by := _v.global_basis.inverse() * (f.cook.facing() * Vector3(drag.x, 0, drag.y)) * MOUSE
	_p = (_p + Vector2(by.x, by.z)).limit_length(_v.round_part() * 0.88)
	_lean = move_toward(_lean, 0.0 if _done and _laid else 0.42, dt * 5.0)
	if _t > _next and not (_done and _laid) and it.cargo:
		_next = _t + EVERY
		_pinch(it)
	return _pose()


## the ones on top first
func _pinch(it: Item) -> void:
	var tops := Noodles.at(f.cook.kitchen).toppings
	var much := 0.0
	while it.cargo and (much == 0.0 or much < PINCH):
		var o: Item = it.cargo[-1]
		for q in it.cargo:
			if q.seat.origin.dot(it.global_basis.inverse() * Vector3.UP) > o.seat.origin.dot(it.global_basis.inverse() * Vector3.UP) + 0.004:
				o = q
		var size: float = o.volume() if o is Food else 2.0e-5
		if much > 0.0 and much + size > PINCH * 1.5:
			break
		much += size
		o.global_transform = (it.global_transform * o.seat).orthonormalized()
		_heap().drop(o, Vector3.ZERO, _v)
		if not tops.fits(_v, o):
			continue
		var half: Vector3 = Toppings.box_of(o)[0]
		var off := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * (0.012 if size < PINCH else 0.0)
		var p := (_p + off).limit_length(_v.round_part() * 0.9)
		var yaw := _rng.randf() * TAU if size < PINCH else atan2(p.x, p.y) + PI * 0.5 - 0.40
		Noodles.at(f.cook.kitchen).say("top", [o.id, _v.id, tops.place_for(_v, o, p, yaw, half)])
	_laid += 1
	Sfx.buzz(5)


func work_at() -> Vector3:
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v), _v.global_position.z) if is_instance_valid(_v) else f.hand().aim.origin


func near() -> float:
	return 0.48


func end(_moved: float, _seconds: float) -> void:
	_done = true


func busy() -> bool:
	return f.hand().held != null and not (_done and _laid > 0 and _t > _next - EVERY + 0.10)
