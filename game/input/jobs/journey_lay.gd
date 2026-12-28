extends HandJob
## What you carry in both arms goes where its outline is, with one press: all you have run together flies into the fire place, and the roof for the
## cart onto the cart. See journey/campfire.gd and journey/roof.gd

var _j: Journey
var _t := 0.0
var _done := false
var _at := Vector3.ZERO
var _what := ""


func title() -> String:
	return "lay"


func motion() -> String:
	return "up"


func before(_it: Item) -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if not Journey.on or hit.is_empty() or not (held is JourneyLoad or held is Armful or held is JourneyKit):
		return null
	_j = f.cook.kitchen.get_node("Journey")
	if held is JourneyKit:
		_what = "hoops"
		_at = Vector3(hit.position.x, 1.3, clampf(hit.position.z, -0.6, 0.3))
		return held if _j.roof == Journey.NONE and Journey.at_cart(hit.position) and f._near(hit.position) else null
	_what = "wood" if held is Armful else "lay"
	_at = _j.fire.global_position + Vector3.UP * 0.1
	if _what == "wood":
		var kind := "stick" if (held as Armful).parts.is_empty() or (held as Armful).parts[-1].twig else "log"
		if _j.fire.missing(kind) == 0:
			return null
	return held if not _j.fire.complete() and _j.fire.here(hit.position, 0.6) and f._near(_at + (Vector3(f.cook.place.x, 0, f.cook.place.y) - _at).limit_length(0.9)) else null


func begin(_o: Item, _p: Vector3) -> void:
	_t = 0.0
	_done = false


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 1.35


## a swing back, and then everything flies
func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var c := f.cook
	var way := ((_at - Vector3(c.place.x, 0, c.place.y)) * Vector3(1, 0, 1)).normalized()
	var k := smoothstep(0.10, 0.26, _t)
	if it and _t > 0.22 and not _done:
		_done = true
		if _what == "hoops":
			_j.act(_what, [it.id])
		else:
			_j.throw_in(_what, it.id)
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way) * Basis(Vector3.RIGHT, lerpf(0.10, -0.40, k)), Vector3(c.place.x, c.head.y - lerpf(0.80, 0.55, k), c.place.y) + way * lerpf(0.42, 0.66, k))


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return not _done and _t < 0.8
