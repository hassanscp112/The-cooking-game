extends HandJob
## A flat dough goes into the tannour without the cushion too: held in the hand, look at a place on its wall and press. The hand slaps it on.
## The cushion makes it wider and thinner and keeps the hand out of the heat, but nobody has to know that: a dough never lands on the jar's rim.

const MOST := 430.0              # grams: more than this is no bread, it would fall off the wall
const GOOD := 0.72               # so well it sticks, 0..1: the cushion can do better
const BEFORE := 0.09

enum { IN, HIT }

var _it: Item
var _place := [0.0, 0.5]
var _from := Transform3D()
var _part := IN
var _t := 0.0
var _busy := false


func _tannour() -> Tannour:
	return Tannour.at(f.cook.kitchen)


func title() -> String:
	return "slap"


func either() -> bool:
	return false


## is this a raw one that can hang on a wall?
static func hangs(it: Item) -> bool:
	if it is Dough:
		return not it.taken() and it.grams() <= MOST
	var b := it as Flatbread
	return b != null and not b.mix.is_empty() and b.how == "flat" and b.filling.is_empty() and b.baking != null and b.baking.mean(b.baking.done, 1) < 0.15


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy and is_instance_valid(_it):
		return _it
	_busy = false
	var t := _tannour()
	if held == null or t == null or not t.meant(hit) or not hangs(held):
		return null
	if Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > 1.7:
		return null
	var to := t.pointed(hit, f.cook.head)
	to = t.free_at(to if to else [0.0, 0.5], minf(0.15, held.radius if held is Dough else (held as Flatbread).half.x))
	if to.is_empty():
		return null
	_place = to
	_it = held
	return held


## the dough when it is `k` of the way from over the mouth to the wall there, `off` away from it. The hand is on its upper side
func _pose(k: float, off: float) -> Transform3D:
	var t := _tannour()
	var on := t.global_transform * Tannour.on_wall(_place[0], _place[1], 0.0, off)
	var b := on.basis.orthonormalized()
	var up := b.inverse() * Vector3.UP
	var g := f.hand().use.origin
	b = b * Basis(Vector3.UP, atan2(up.x, up.z) - atan2(g.x, g.z))
	var over := t.global_transform * Vector3(0, Tannour.TOP + 0.22, 0.05)
	var e := smoothstep(0.0, 1.0, k)
	return Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), smoothstep(0.0, 0.8, k))),
		_from.origin.lerp(over, minf(1.0, e * 2.0)) if e < 0.5 else over.lerp(on.origin, e * 2.0 - 1.0))


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = IN
	_t = 0.0
	_from = _it.global_transform.orthonormalized()
	f._let_go_left()


func work_at() -> Vector3:
	return _tannour().global_transform * (Tannour.on_wall(_place[0], _place[1]).origin * Vector3(0.7, 1.0, 0.7)) if _tannour() else f._spot


func near() -> float:
	return 0.80


func pace() -> float:
	return 0.05 if _busy and _part == HIT else 0.09


func busy() -> bool:
	return _busy


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_it) or h.held != _it or _tannour() == null:
		_busy = false
		return h.aim
	if _part == IN:
		if _t > 0.46:
			_part = HIT
			_t = 0.0
			Sfx.play("whoosh", _it.global_position, 0.35, 1.0)
		return _pose(smoothstep(0.0, 0.42, _t), BEFORE)
	if _t > 0.09:
		_busy = false
		_stick.call_deferred(_it, f.cook.kitchen, _place)
		Sfx.buzz(30)
	return _pose(1.0, lerpf(0.018, BEFORE, smoothstep(0.08, 0.0, _t)))      # not into the clay: it is round, the dough is still flat


func _stick(it: Item, k: Kitchen, place: Array) -> void:
	if f.hand().held != it:
		return
	f.hand().mood = "rest"
	k.release(f.hand())
	Tannour.at(k).by_hand(it, place[0], place[1], GOOD)
