extends HandJob
## Pieces on to the iron: a skewer in your hand, aim at a tomato or a piece of onion and press. The tip goes down through it and it slides up the iron.
## Keep pressing, and it goes on to the next piece by itself, until nothing lies near any more or the iron is full. Nobody has to do them one by one.

const DOWN := 0.13               # seconds until the tip is over it
const THRUST := 0.085
const UP := 0.13
const NEXT := 0.20               # so far away the next one may lie
const NEAR := 0.045              # and so near the pointer means it

enum { OVER, THROUGH, OUT, OVER_IT }

var _on: Food
var _state := OVER
var _t := 0.0
var _place := Vector3.ZERO       # the middle of the piece
var _low := 0.0                  # and the ground under it
var _held := true                # the button is still down
var _got := 0


func title() -> String:
	return "spear"


func _irons() -> Irons:
	return f.cook.kitchen.get_node("Manqal").irons


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Skewer or hit.is_empty() or not f.cook.kitchen.has_node("Manqal"):
		return null
	var o := hit.collider as Food
	if o == null:
		o = _nearest(held, hit.position, NEAR)
	return o if o and _loose(o) and _irons().seat_on(held, o) else null


func _loose(o: Food) -> bool:
	return o.holders.is_empty() and o.inside == null and o.carrier == null and not o.shelved and not o.afloat and not Item.near_ground(o.global_position, 0.5)


func _nearest(sk: Skewer, p: Vector3, far: float, but: Food = null) -> Food:
	var best: Food = null
	for it in f.cook.kitchen.items:
		if it is Food and it != but and absf(it.global_position.y - p.y) < 0.10:
			var d := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - minf(it.wide(), 0.03) * 0.5
			if d < far and _loose(it) and _irons().seat_on(sk, it):
				far = d
				best = it
	return best


func begin(on: Item, _at: Vector3) -> void:
	_held = true
	_got = 0
	_aim(on)


func _aim(on: Food) -> void:
	_on = on
	_state = OVER
	_t = 0.0
	_place = on.global_transform * on.heart()
	_low = _place.y
	for q in on._pts:
		_low = minf(_low, (on.global_transform * q).y)


## the way the tip goes: down and away from you
func _iron() -> Vector3:
	return (f.cook.facing() * Vector3(-0.16, -0.80, -0.62)).normalized()


## the skewer with its tip here
func _pose(tip: Vector3) -> Transform3D:
	var d := _iron()
	var y := f.cook.facing() * Vector3(0, 0.62, -0.80) * -1.0           # its broad side looks at you
	y = (y - d * y.dot(d)).normalized()
	var b := Basis(y.cross(-d), y, -d)
	return Transform3D(b, tip - d * 0.462)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var sk := f.hand().held as Skewer
	if sk == null:
		_state = OVER_IT
		return f.hand().aim
	_t += dt
	var d := _iron()
	var over := _place - d * 0.075
	var under := _place + d * maxf(0.004, (_place.y - _low - 0.003) / -d.y)       # down to the board, not into it
	match _state:
		OVER:
			if not is_instance_valid(_on) or not _loose(_on):
				_state = OVER_IT
			elif _t > DOWN + (0.10 if _got == 0 else 0.0):
				_state = THROUGH
				_t = 0.0
			return _pose(over)
		THROUGH:
			if _t > THRUST:
				if is_instance_valid(_on) and _irons().thread(sk, _on):
					_got += 1
					Sfx.buzz(16)
				_state = OUT
				_t = 0.0
			return _pose(under)
		OUT:
			if _t > UP:
				_go_on(sk)
			return _pose(over + Vector3.UP * 0.03)
	return _pose(over + Vector3.UP * 0.05)


func _go_on(sk: Skewer) -> void:
	var next := _nearest(sk, _place, NEXT, _on) if _held else null
	if next:
		_aim(next)
	else:
		_state = OVER_IT


func work_at() -> Vector3:
	return _place


func near() -> float:
	return 0.56


func end(_moved: float, _seconds: float) -> void:
	_held = false


func busy() -> bool:
	return _state != OVER_IT
