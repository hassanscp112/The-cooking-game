extends HandJob
## A narrow iron in your hand over shrimps or cut pieces: hold, and your left hand pushes one after the other on to it. Move, and it takes
## those you move to, so a skewer gets just what you want on it and in your order. A click takes one.

const REACH := 0.15              # seconds until the left hand has the next one
const EVERY := Threads.FLIES + 0.03
const AROUND := 0.17             # metres round the pointer
const HIGH := 0.17

var _iron: ThinSkewer
var _spot := Vector3.ZERO
var _went := 0.0                 # so far the pointer has moved
var _off := Vector2.ZERO
var _next: Item
var _t := 0.0                    # since the left hand set off
var _pushed := false
var _done := false
var _l := Transform3D()
var _all := 0.0


func title() -> String:
	return "thread"


func _threads() -> Threads:
	var s := f.cook.kitchen.get_node_or_null("Seafood") as Seafood
	return s.threads if s else null


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is ThinSkewer or hit.is_empty() or _threads() == null:
		return null
	var it: Item = hit.collider as Item
	if hit.collider is Pantry.Crate:
		it = hit.collider.gives(hit.position)
	return it if it and _threads().takes(held, it) else null


func begin(_on: Item, at: Vector3) -> void:
	_iron = f.hand().held
	_spot = at
	_off = Vector2.ZERO
	_went = 0.0
	_done = false
	_all = 0.0
	_look_for_next()


func _at() -> Vector3:
	return _spot + f.cook.facing() * Vector3(_off.x, 0, _off.y)


func _look_for_next() -> void:
	_next = null
	_t = 0.0
	_pushed = false
	var best := AROUND
	for o in f.cook.kitchen.items:
		if o is Food and o.inside == null and o.global_position.distance_squared_to(_at()) < AROUND * AROUND:
			var d: float = (o.global_transform * o.heart()).distance_to(_at())
			if d < best and _threads().takes(_iron, o):
				best = d
				_next = o


## The iron lies across in front of you, its tip to the left, over what it takes up
func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_all += dt
	_went += drag.length()
	var under: Variant = under_finger(Plane(Vector3.UP, _spot)) if _went > 0.02 else null
	if under:
		var o: Vector3 = f.cook.facing().inverse() * (under - _spot)
		_off = Vector2(o.x, o.z).limit_length(0.30)
	else:
		_off = (_off + drag * 0.6).limit_length(0.30)
	var to := f.cook.facing()
	var iron := (to * Vector3(-0.96, -0.05, 0.16)).normalized()
	var y := (Vector3.UP * 0.85 + to * Vector3(0, 0, 0.5))
	y = (y - iron * y.dot(iron)).normalized()
	var b := Basis(y.cross(-iron), y, -iron)
	var out := Transform3D(b, _at() + Vector3.UP * HIGH - iron * 0.27 + to * Vector3(0, 0, 0.03))
	if not is_instance_valid(_next) and not _pushed:
		if not _done and _t > 0.1:
			_look_for_next()
	elif not _pushed and _t > (REACH if _all > 0.4 else 0.32):
		if _threads().takes(_iron, _next):
			_threads().push(_iron, _next)
			Sfx.buzz(8)
			_pushed = true
			_t = 0.0
		else:
			_look_for_next()
	elif _pushed and _t > EVERY:
		Sfx.play("squish", _iron.global_transform * Vector3(0, 0, -0.44), 0.22, 1.5)
		if _done:
			_next = null
		else:
			_look_for_next()
	return out


## the left hand: down to the next one, and with it to the tip
func left(_dt: float) -> Variant:
	var o := f.cook.hands[1]
	o.mood = "squeeze"
	var tip := _iron.global_transform * Vector3(0, 0, -0.44)
	var p := tip + Vector3.DOWN * 0.03
	o.push = 0.2
	if is_instance_valid(_next):
		p = _next.global_transform * (_next as Food).heart()
		o.push = 0.7 if _pushed else 0.35
	var arm := f._arm(p, -1.0)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + Vector3.UP * 0.55).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return [Transform3D(b, p - b * Vector3(0, -0.045, -0.100)), 0.10]


func work_at() -> Vector3:
	return _at() + Vector3.UP * 0.08


func near() -> float:
	return 0.56


func low() -> float:
	return clampf(0.75 - _spot.y, 0.0, 0.6)


func end(_moved: float, _seconds: float) -> void:
	_done = true
	f.done["thread"] = true


func busy() -> bool:
	return is_instance_valid(_next) and _t < 0.5 and f.hand().held == _iron
