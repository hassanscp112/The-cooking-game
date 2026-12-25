extends HandJob
## Shaved meat into a flatbread. With the bread in your hand press at the pan: the other hand goes in, comes out full and lets it fall into the bread,
## and again as long as you hold. A handful you have already goes into a bread that lies there, or that your other hand holds.

enum { IN, SHUT, OVER, OPEN, DONE }
const IN_T := 0.24
const SHUT_T := 0.13
const OVER_T := 0.42             # at the latest it is there after this
const OPEN_T := 0.16

var _w: Shawarma
var _seat: Shawarma.Seat         # null: the handful is in a hand already
var _bread: Flatbread
var _got: Shavings
var _at := Vector3.ZERO
var _state := DONE
var _t := 0.0
var _under := false
var _across := 0.0               # 0 to 1: so far the bread is turned, see _beside
var _since := 0.0
var _flat := Basis()             # how it lay before
var _no_more := false            # the bread is full, or the pan empty: nothing happens, and above all nobody throws the bread on to the coals
var _on := false                 # still pressed


func title() -> String:
	return "full" if _no_more else "fill"


func motion() -> String:
	return ""


func _here() -> bool:
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	return _w != null


static func lying(o: Object) -> Flatbread:
	var it := o as Item
	if it and it.inside is Flatbread:
		it = it.inside
	var b := it as Flatbread
	return b if b and b.holders.is_empty() and b.inside == null and not b.shelved else null


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not _here():
		return null
	_no_more = false
	if held is Shavings:
		var b := lying(hit.collider)
		return b if b and _w.room_in(b, held.grams()) else null
	if held is Flatbread and f.one_free():
		var s := _w.pan_at(hit)
		_no_more = s != null and not (s.pile.grams > 12.0 and _w.room_in(held, Shavings.HANDFUL))
		return s.on.wheel if s else null
	return null


func into(held: Item, v: Item, _ever: bool) -> bool:
	return held is Shavings and v is Flatbread and _here() and _w.room_in(v, held.grams())


func begin(on: Item, at: Vector3) -> void:
	_on = true
	_t = 0.0
	if _no_more:
		_state = DONE
		_bread = null
		return
	_got = f.hand().held as Shavings
	if _got:
		_seat = null
		_bread = on as Flatbread
		_state = OVER
	else:
		_seat = _w.pan_at(f._hit)
		_bread = f.hand().held as Flatbread
		_at = _w.best_in(_seat, at)
		_state = IN
		_under = _w.high_in(_bread) > 0.0
		_since = 1.0
		_across = float(_under)


func _next(to: int) -> void:
	_state = to
	_t = 0.0


## a handful over the bread, its zero is its underside. It is turned as the arm comes, however it lay in the pan
func _above() -> Transform3D:
	var top: float = _w.high_in(_bread)
	var p := _bread.drawn().origin + Vector3.UP * (top + (0.045 if _state == OVER else 0.030))
	var h := f.hand() if _seat == null else f.other()
	return Transform3D(f._turned(p, true, h) if h.held is Shavings else Basis(Vector3.UP, f.cook.yaw), p)


## The bread is held on its hand's own side of that place: the arm that reaches in goes past it, not over it. Flat it lies on the
## hand as you came with it; with meat in it it is held by its end, across, so that you see what is in it
func _beside() -> Transform3D:
	var to_you := f.cook.head - _at
	to_you.y = 0.0
	to_you = to_you.normalized()
	var p := _at + to_you * 0.13 + Vector3.UP * 0.17 + f.cook.facing().x * 0.17 * f.hand().side
	if not _under:
		_flat = f._turned(p, true)
	return Transform3D(Basis(_flat.get_rotation_quaternion().slerp(_on_its_side().get_rotation_quaternion(), smoothstep(0.0, 1.0, _across))), p)


func _on_its_side() -> Basis:
	return f.cook.facing() * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, 1.05 * f.hand().side)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _seat and not _under and is_instance_valid(_bread) and _w.high_in(_bread) > 0.0 and _bread.card.grips[0].has("bar"):
		_under = true                                          # with meat in it, a fist holds it by its end
		_since = 0.0
		var h := f.hand()
		f.cook.kitchen.shift(h, _bread.use_grip(h.side, h.use, _on_its_side().inverse() * f._arm(_bread.global_position, h.side)), 0.18)
	if _under:                                                 # first the hand goes to its end, then it turns
		_since += dt
		if _since > 0.14:
			_across = minf(1.0, _across + dt / 0.28)
	if not is_instance_valid(_bread):
		_state = DONE
		return f.hand().held.global_transform if f.hand().held else f.hand().aim
	match _state:
		SHUT:
			if _t > SHUT_T:
				_got = _w.scoop_up(_seat, _at)
				if _got:
					var o := f.other()
					var inv := _got.global_transform.affine_inverse()
					f.cook.kitchen.grab(o, _got, _got.easy_grip(o.side, Vector3.ZERO, inv.basis * f._arm(_at, o.side)))
				_next(OVER if _got else DONE)
		OVER:
			if not is_instance_valid(_got):
				_next(DONE)
			elif _t > 0.12 and (_t > OVER_T or _got.global_position.distance_to(_above().origin) < 0.022):
				_w.fill(_got, _bread)
				_got = null
				_next(OPEN)
		OPEN:
			if _t > OPEN_T:
				if _on and _seat and _seat.pile.grams > 12.0 and _w.room_in(_bread, Shavings.HANDFUL):
					_at = _w.best_in(_seat, _at)
					_next(IN)
				else:
					_next(DONE)
	if _seat == null:                                          # the hand itself is over the bread
		return _above()
	f._meet = _above() if _state == OVER else null
	return _beside()


func left(_dt: float) -> Variant:
	if _seat == null or _state == DONE:
		return null
	if _state == IN and _t > IN_T:
		_next(SHUT)
	var o := f.other()
	o.reach_to = null
	o.mood = "reach" if _state in [IN, OPEN] else "squeeze"
	o.push = smoothstep(0.0, SHUT_T, _t) if _state == SHUT else 0.0
	var goal := _at + Vector3.UP * 0.030 if _state in [IN, SHUT] else _above().origin + Vector3.UP * 0.03
	var arm := f._arm(goal, o.side)
	var z := (Vector3(arm.x, 0.0, arm.z).normalized() + Vector3.UP * 0.55).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return [Transform3D(b, goal - b * Hand.PALM), maxf(IN_T - _t, 0.04) if _state == IN else 0.10]


func pace() -> float:
	return 0.16 if _seat == null else 0.22


func work_at() -> Vector3:
	if not is_instance_valid(_bread):
		return f.cook.head + f.cook.camera.global_basis.z * -0.8
	return _bread.global_position if _seat == null else _at


func near() -> float:
	return 0.62


func low() -> float:
	return 0.42 if _seat else 0.0


func end(_moved: float, _seconds: float) -> void:
	_on = false


func busy() -> bool:
	return _state != DONE
