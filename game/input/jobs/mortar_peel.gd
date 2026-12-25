extends HandJob
## An aubergine that is black from the fire comes out of its skin: press on a table with it in your hand. Your other hand takes the skin at its
## round end and pulls it towards you, strip after strip, and last the hat. Pull along, or click once and the hands do it alone.
## See mortar/peeling.gd

const COMES := 0.24
const LONG := 0.24               # so far one strip is pulled, in heights of the picture
const NEXT := 0.17               # seconds until the hand has the next strip
const ITSELF := 0.42             # seconds a strip takes by itself
const HIGH := 0.17               # over the table, close to the eyes: both hands are on it
const STEM := [Vector3(0.0115, 0.0320, 0.080), Vector3(0.0140, 0.0400, 0.102)]
const CLOSE := 0.47              # and no further away than this

var _at := Vector3.ZERO
var _t := 0.0
var _far := 0.0
var _wait := 0.0
var _self := false
var _over := true
var _roll := 0.0
var _food: Food
var _by_stem := false
var _fingers := HoldOn.new()


func title() -> String:
	return "peel"


func motion() -> String:
	return "down"


func _peeling() -> Peeling:
	return f.cook.kitchen.get_node_or_null("Mortars/Peeling") as Peeling


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not held is Food or _peeling() == null:
		return null
	if f.working() and held == _food:
		return held
	if hit.is_empty() or not _peeling().can(held):
		return null
	var it := hit.collider as Item
	if it and (it.is_vessel() or it.inside) or f.cook.kitchen.vessel_at(hit.position, held) or (hit.normal as Vector3).y < 0.6 \
			or f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) > 0.0:
		return null
	return held


func begin(on: Item, at: Vector3) -> void:
	_food = on as Food
	var me := Vector3(f.cook.place.x, at.y, f.cook.place.y)
	_at = me + (at - me).limit_length(CLOSE)
	_t = 0.0
	_far = _peeling().far_of(on)
	_wait = NEXT
	_self = false
	_over = false
	_fingers = HoldOn.new()
	_peeling().view_of(_food)
	_roll = _turn(int(_far))
	var t := _pose()                                         # by its stem, so that one sees what comes off
	var p := t * ((STEM[0] + STEM[1]) * 0.5 as Vector3)
	var h := f.hand()
	if _far < Peeling.STRIPS:
		_by_stem = true
		f.cook.kitchen.shift(h, t.affine_inverse() * Grips.round_it(p, t.basis * (STEM[1] - STEM[0]), 0.0080, f._arm(p, h.side), h.side), COMES)


func work_at() -> Vector3:
	return _at + Vector3.UP * HIGH


func near() -> float:
	return 0.32


func pace() -> float:
	return 0.12


## how far it is turned round itself, so that this strip looks up and at you
func _turn(k: int) -> float:
	if k >= Peeling.STRIPS or not is_instance_valid(_food):
		return _roll
	var v: Peeling.View = _peeling().view_of(_food)
	var b := _lies()
	var to := f.cook.facing() * Vector3(-f.hand().side * 0.15, 0.80, 0.55)
	return atan2(b.y.dot(to), b.x.dot(to)) - atan2(v.out[k].y, v.out[k].x)


## its hat to the hand that holds it, its round end to the other one
func _lies() -> Basis:
	var z := (f.cook.facing() * Vector3(f.hand().side * 0.88, 0.14, 0.46)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func _pose() -> Transform3D:
	var b := _lies()
	return Transform3D(b, _at + Vector3.UP * HIGH - b * _food.heart())


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_food) or f.hand().held != _food or not _food.traits.has("peels"):
		_over = true
		return f.hand().aim
	var k := int(_far)
	_roll = lerp_angle(_roll, _turn(k) if k < Peeling.STRIPS else 0.0, 1.0 - exp(-dt * 14.0))
	_peeling().view_of(_food).roll = _roll
	if k >= Peeling.STRIPS and _by_stem:                     # the last one is the hat: the other hand has to get at it
		_by_stem = false
		var h := f.hand()
		f.cook.kitchen.shift(h, _food.use_grip(h.side, h.use, _pose().basis.inverse() * f._arm(_at, h.side)), 0.24)
		_wait = 0.26
	if _t < COMES:
		return _pose()
	_wait -= dt
	if _wait > 0.0:
		return _pose()
	var pull := maxf(0.0, drag.y) + absf(drag.x) * 0.6 + maxf(0.0, -drag.y) * 0.3
	var more := pull / LONG
	if _self:
		more += dt / ITSELF
	if more > 0.0:
		Sfx.hold("peel", "peeling", _food.global_position, clampf(more / dt * 0.12, 0.0, 0.4))
	var now := minf(_far + more, k + 1.0)
	if now >= k + 1.0:
		_wait = NEXT
		Sfx.buzz(12)
	_far = now
	_over = _far >= Peeling.WHOLE
	_peeling().show_off(_food, _far, _roll)
	return _pose()


## the other hand has the end of the strip between its fingers
func left(_dt: float) -> Variant:
	if _over or not is_instance_valid(_food) or f.other().held or not _food.traits.has("peels"):
		return null
	var v: Peeling.View = _peeling().view_of(_food)
	var k := int(_far)
	var h := f.other()
	var t := _food.drawn() * v.transform
	var fresh := _fingers.fresh(k)
	var soon := maxf(0.045, maxf(0.0, COMES - _t) + maxf(0.0, _wait))       # it goes to the next strip, and is there when that comes off
	if k >= Peeling.STRIPS:
		return [_fingers.at(h, t * (Vector3(0.0125, 0.036, 0.092) + v.hat.position), t.basis.z, 0.008), soon, fresh]
	var e := t * v.end_of(k)
	return [_fingers.at(h, e.origin, e.basis.x, 0.007), soon, fresh]


func end(moved: float, _seconds: float) -> void:
	_self = moved < 0.05 or _far > Peeling.WHOLE - 1.6


func busy() -> bool:
	return not _over and _self
