extends HandJob
## A stone, dry leaves, a stick or a log goes into the first fire: look at a gap, click, and the hands lay it in there. They hold it until it lies.
## The bundle with the cart's roof is thrown onto the cart the same way. See journey/campfire.gd and journey/roof.gd

const OVER := 0.34               # seconds until it is over its gap
const DOWN := 0.68               # and until it lies

var _j: Journey
var _t := 0.0
var _done := false
var _at := Vector3.ZERO
var _roof := false
var _slot := -1
var _from := Transform3D()
var _wide := 1.0
var _stand := Vector2.ZERO


func title() -> String:
	return "lay"


func motion() -> String:
	return "hold" if not _roof else "up"


func either() -> bool:
	return true


func before(_it: Item) -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if not Journey.on or hit.is_empty() or not (held is FirePiece or held is JourneyKit):
		return null
	_j = f.cook.kitchen.get_node("Journey")
	_roof = held is JourneyKit
	if _roof:
		_at = Vector3(hit.position.x, 1.3, clampf(hit.position.z, -0.6, 0.3))
		return held if _j.roof == Journey.NONE and Journey.at_cart(hit.position) and Vector2(hit.position.x, hit.position.z).distance_to(f.cook.place) < FlatHands.REACH + 0.7 else null      # it is thrown, that goes from further off
	if _j.fire.complete() or not _j.fire.here(hit.position, 0.35):
		return null
	var i := _j.fire.gap(held.what(), hit.position, f.cook.place)
	if i < 0:
		return null
	var o := _j.fire.to_global(_j.fire.slot_place(i).origin)
	if not f._near(o + ((Vector3(f.cook.place.x, 0, f.cook.place.y) - o) * Vector3(1, 0, 1)).limit_length(0.8)):      # one step closer you do by yourself, see stands()
		return null
	_slot = i
	_j.fire.aim(i)
	return held


func begin(_o: Item, _p: Vector3) -> void:
	_t = 0.0
	_done = false
	if _roof:
		return
	var it := f.hand().held as FirePiece
	_from = it.global_transform
	_at = _j.fire.to_global(_j.fire.slot_place(_slot).origin)
	_wide = CampFire.widen(_slot) if it.what() == "stone" else 1.0
	var mid := Vector2(_j.fire.global_position.x, _j.fire.global_position.z)
	var out := (Vector2(_at.x, _at.z) - mid).normalized()
	var me := f.cook.place - mid
	if it.what() != "stone":                                 # wood and leaves go in from where you are
		out = me.normalized()
	var off := clampf(out.angle_to(me), -0.50, 0.50)
	_stand = mid + out.rotated(off) * clampf(me.length(), 1.10, 1.44)


func stands() -> Variant:
	return null if _roof else _stand


func lost() -> bool:
	if _roof or f.hand().held != null:
		return false
	return true


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 1.35 if _roof else 0.95


func low() -> float:
	return 0.0 if _roof else 0.42


func sure() -> bool:
	return true


func pace() -> float:
	return 0.28 if _roof else 0.12


func knows_its_way() -> bool:
	return not _roof


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _roof:
		return _throw()
	var it := f.hand().held as FirePiece
	_j.fire.aim(_slot, _t > OVER)
	var to := _j.fire.global_transform * _j.fire.slot_place(_slot)
	if it.what() in ["stick", "log"]:                        # wood is as good turned round its own length: the wrist stays as it is
		var y := to.basis.y
		var x := _from.basis.x - y * _from.basis.x.dot(y)
		if x.length() > 0.2:
			x = x.normalized()
			to.basis = Basis(x, y, x.cross(y))
	var a := smoothstep(0.0, OVER, _t)
	var b := smoothstep(OVER * 0.85, DOWN, _t)
	var up := 0.15 * (1.0 - b)
	var q := _from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), a)
	it.widen(lerpf(1.0, _wide, b))
	if _t > DOWN + 0.10 and not _done:
		_done = true
		_j.lay(it.id, _slot)
	elif _done and _t > DOWN + 1.2:                          # somebody else was quicker: you still have it
		it.widen(1.0)
	return Transform3D(Basis(q), _from.origin.lerp(to.origin, a) + Vector3.UP * (up * a + 0.05 * sin(PI * a)))


## a swing back, and then everything flies
func _throw() -> Transform3D:
	var it := f.hand().held
	var c := f.cook
	var way := ((_at - Vector3(c.place.x, 0, c.place.y)) * Vector3(1, 0, 1)).normalized()
	var k := smoothstep(0.10, 0.26, _t)
	if it and _t > 0.22 and not _done:
		_done = true
		_j.act("hoops", [it.id])
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way) * Basis(Vector3.RIGHT, lerpf(0.10, -0.40, k)), Vector3(c.place.x, c.head.y - lerpf(0.80, 0.55, k), c.place.y) + way * lerpf(0.42, 0.66, k))


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return not _done and _t < 0.8 if _roof else f.hand().held != null and _t < DOWN + 1.25
