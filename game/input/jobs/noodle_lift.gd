extends HandJob
## Noodles out of the water: the sticks go in, and pull up as you do, until they hang free over the pot, dripping and steaming.
## A short click does all of it.

const PORTION := 150.0           # grams of dough: one bowl
const MOUSE := 0.55              # metres up for a movement as high as the picture
const UP := 0.25                 # so far over the rim they are free

var _v: Item
var _t := 0.0
var _want := 0.0
var _y := 0.0
var _y_v := 0.0
var _got := false
var _self := false
var _over := true
var _x := Vector2.ZERO


func title() -> String:
	return "lift"


func motion() -> String:
	return "up"


func alone(_t: float) -> Vector2:
	return Vector2(0, -0.28)


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is NoodleSticks or hit.is_empty() or held.load_():
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	_v = v if v and v != held and Noodles.at(f.cook.kitchen).in_it(v) else null
	return _v


## the sticks with their tips at p, coming in from your right, so that your arm isn't in front of it
static func hold(f: FlatHands, p: Vector3, steep: float) -> Transform3D:
	var out := (f.cook.facing().x * 0.90 + f.cook.facing().z * 0.44).normalized()
	var z := (out * cos(steep) + Vector3.UP * sin(steep)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), p)


func _water() -> float:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if l and l.wet(_v) and l.tops.has(_v.id):
		return l.tops[_v.id].high
	var b := Noodles.at(f.cook.kitchen).in_it(_v)
	return _v.global_position.y + (b._was_high if b else 0.05)


func _place(high: float) -> Transform3D:
	var c := _v.global_position
	return hold(f, Vector3(c.x + _x.x, high, c.z + _x.y), 0.38)


func hover(_dt: float) -> Variant:
	if _v == null or not is_instance_valid(_v):
		return null
	_x = Vector2.ZERO
	return _place(f.cook.kitchen.rim_of(_v) + 0.07)


func begin(on: Item, _at: Vector3) -> void:
	_v = on
	_t = 0.0
	_want = 0.0
	_y = -1.0
	_y_v = 0.0
	_got = false
	_self = false
	_over = false


## the point stays on the pot: so they go on hanging over it afterwards, and don't sink back in
func work_at() -> Vector3:
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v) + 0.01, _v.global_position.z) if is_instance_valid(_v) else f.hand().aim.origin


func near() -> float:
	return 0.74


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_v):
		_over = true
		return f.hand().held.global_transform
	var low := maxf(_water() - 0.035, _v.global_position.y + 0.02)
	var top := f.cook.kitchen.rim_of(_v) + UP
	if _t < 0.34:                                            # down into them, a little turn, and they are on it
		_x = Vector2(sin(_t * 18.0), cos(_t * 18.0)) * 0.012
		_y = low
		_want = maxf(_want - drag.y * MOUSE, 0.0)
		return _place(low)
	if not _got:
		_got = true
		var n := Noodles.at(f.cook.kitchen)
		var b := n.in_it(_v)
		if b == null:
			_over = true
			return _place(low)
		n.say("lift", [b.id, f.cook.kitchen.new_id(), f.hand().held.id, minf(PORTION, b.grams)])
		Sfx.play("squish", _place(low).origin, 0.4)
	_want = clampf(_want - drag.y * MOUSE, 0.0, top - low)
	if _self:
		_want = minf(_want + dt * 0.62, top - low)
	var e := Glide.ease_to(_y, _y_v, low + _want, 0.22, dt)
	_y = e.x
	_y_v = e.y
	_x = _x.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * dt))
	if _self and _y > top - 0.02:
		_over = true
	return _place(_y)


## let go halfway: they come up the rest of the way by themselves
func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return not _over
