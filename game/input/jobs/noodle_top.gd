extends HandJob
## One thing onto the noodles in a bowl: it floats over the very place where it will lie, turned as it will lie. Press, and it lies there.
## Keep pressing to move it about first; the wheel or a second finger turns it.

const MOUSE := 0.50              # metres for a movement as high as the picture
const HIGH := 0.020              # so high over its place it waits

var _v: Item
var _p := Vector2.ZERO           # where, in the bowl's own space
var _yaw := 0.0
var _by := 0.0                   # turned by the player
var _place := Transform3D()      # of its box, in the bowl
var _own := Transform3D()
var _half := Vector3.ONE * 0.02
var _for := -1
var _down := false
var _t := 0.0
var _over := true
var _gripped := 0.0


func title() -> String:
	return "lay"


func _tops() -> Toppings:
	return Noodles.at(f.cook.kitchen).toppings


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


## the bowl with noodles you point at, also when you point at what lies in it already
static func bowl_at(k: Kitchen, held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or Noodles.at(k) == null:              # the cart may not have this station yet
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else it.inside if it and it.afloat else k.vessel_at(hit.position, held)
	return v if v and v != held and Noodles.at(k).toppings.takes(v) else null


## where you point, on the noodles, in the bowl's own space
static func spot(f: FlatHands, v: Item) -> Vector2:
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var y := v.global_position.y + Noodles.at(f.cook.kitchen).in_it(v).crest(0.03)
	if n.y > -0.05:
		return Vector2.ZERO
	var p := v.global_transform.affine_inverse() * (a + n * ((y - a.y) / n.y))
	return Vector2(p.x, p.z).limit_length(v.round_part() * 0.88)


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held is NoodleSticks or _heap().loaded(held):
		return null
	var v := bowl_at(f.cook.kitchen, held, hit)
	if v == null or not _tops().fits(v, held):
		return null
	_v = v
	_p = spot(f, v)
	return v


func _start(held: Item) -> void:
	if _for == held.id:
		return
	_for = held.id
	var b := Toppings.box_of(held)
	_half = b[0]
	_own = b[1]
	_by = 0.0
	_gripped = -9.0
	_yaw = _natural()


## Its long side goes round the bowl, a little inwards, so that slices laid side by side come out like a fan
func _natural() -> float:
	return atan2(_p.x, _p.y) + PI * 0.5 - 0.40


func _aim(held: Item, dt: float) -> void:
	_start(held)
	_by += f.turn
	var to := _natural() + _by
	to = _yaw + wrapf(to - _yaw, -PI * 0.5, PI * 0.5)         # both ways round are the same to it
	if _p.length() > 0.018:
		_yaw = lerp_angle(_yaw, to, 1.0 - exp(-10.0 * dt))
	else:
		_yaw += f.turn
	_place = _tops().place_for(_v, held, _p, _yaw, _half)


## the thing itself, so far over its place
func _world(up: float) -> Transform3D:
	var t := _v.global_transform * _place * _own
	t.origin.y += up
	return t.orthonormalized()


func hover(dt: float) -> Variant:
	var held := f.hand().held
	if held == null or not is_instance_valid(_v) or Noodles.at(f.cook.kitchen).in_it(_v) == null:
		return null
	_aim(held, dt)
	_hold_on_top(dt)
	return _world(HIGH)


## The fingers have it from above. When it turns by itself they take hold anew, so that the wrist never bends over backwards
func _hold_on_top(dt: float) -> void:
	_gripped += dt
	if _gripped < 0.0 or _gripped > 0.10 and absf(f.turn) < 0.001 and absf(angle_difference(_yaw, _held_yaw)) > 0.25:
		var at := _world(0.0)
		for h in f.cook.hands:
			if h.held == f.hand().held:
				f.cook.kitchen.shift(h, _from_above(h, at), 0.16)
		_gripped = 0.0
		_held_yaw = _yaw


## a cut piece lies on its side: its own top is not where the hand comes from
func _from_above(h: Hand, at: Transform3D) -> Transform3D:
	var g: Dictionary = h.held.card.grips[0]
	var arm := f._arm(at.origin, h.side)
	if not g.has("ball"):
		return h.held.easy_grip(h.side, h.use.origin, at.basis.inverse() * arm, at)
	var ball := {ball = at * (g.ball as Vector3), r = clampf(_half.y, 0.006, 0.040)}
	return at.affine_inverse() * Grips.best({grips = [ball]}, h.side, at.origin, arm)


var _held_yaw := 0.0


func begin(on: Item, _at: Vector3) -> void:
	_v = on
	_t = 0.0
	_down = false
	_over = false


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var held := f.hand().held
	if _over or held == null or not is_instance_valid(_v) or Noodles.at(f.cook.kitchen).in_it(_v) == null:
		_over = true
		return f.hand().aim if held == null else held.global_transform
	var by := _v.global_basis.inverse() * (f.cook.facing() * Vector3(drag.x, 0, drag.y)) * MOUSE
	_p = (_p + Vector2(by.x, by.z)).limit_length(_v.round_part() * 0.88)
	_aim(held, dt)
	_hold_on_top(dt)
	var to := _world(0.001 if _down else 0.009)
	if _down and (held.global_position.distance_to(to.origin) < 0.010 or _t > 0.45):
		_over = true
		f._bare = true
		_for = -1
		Noodles.at(f.cook.kitchen).say("top", [held.id, _v.id, _place])
		Sfx.buzz(8)
		return to * f.hand().grip
	return to


func pace() -> float:
	return 0.14


func work_at() -> Vector3:
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v), _v.global_position.z) if is_instance_valid(_v) else f.hand().aim.origin


func near() -> float:
	return 0.46


func end(_moved: float, _seconds: float) -> void:
	_down = true
	_t = 0.0


func busy() -> bool:
	return not _over
