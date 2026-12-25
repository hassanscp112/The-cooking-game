extends HandJob
## Wood for the fire: your arms full, aim at a fire and press. The pieces go in one after the other and lean together like a tent.
## A click gives it as many as burn at once, or three more; keep pressing and it gets all there is room for.

const EVERY := 0.17

var _on: Hearth
var _t := 0.0
var _wait := 0.0
var _got := 0
var _left := false
var _over := true


func title() -> String:
	return "feed"


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or not held is Armful or held.parts.is_empty() or not f._near(hit.position):
		return null
	var fire := f.cook.kitchen.get_node_or_null("Fire") as Fire
	_on = fire.meant(hit.position) if fire else null
	return held if _on and _on.takes(held.parts[-1]) else null


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_wait = 0.0
	_got = 0
	_left = false
	_over = false


func work_at() -> Vector3:
	if _on.housed:
		return _on.to_global(_on.mouth + Vector3(0, 0, -0.25))
	return _on.global_position + Vector3.UP * (0.12 if _on.small else 0.30)


func near() -> float:
	return 1.25 if _on.housed else 0.75 if _on.small else 1.15


func low() -> float:
	return Oven.LOOK if _on.title == "oven" else 0.24 if _on.housed else 0.0                       # you look in there


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var a := f.hand().held as Armful
	if a == null or _over or not is_instance_valid(_on):
		_over = true
		return f.hand().aim
	var c := f.cook
	var way := _on.global_position - Vector3(c.place.x, 0, c.place.y)
	way.y = 0.0
	way = way.normalized()
	var p := Vector3(c.place.x, 0, c.place.y) + way * 0.50
	p.y = maxf(_on.global_position.y + 0.34, c.head.y - 0.60)
	if _on.housed:                                           # low before its mouth, so that you see the fire over the wood
		p = _on.to_global(_on.mouth * Vector3(1, 0, 1) + Vector3(0.10, -0.16, 0.34))
	var goal := Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), p)
	_wait -= dt
	if _t > 0.14 and _wait <= 0.0:
		_wait = EVERY
		if a.parts.is_empty() or not _on.takes(a.parts[-1]) or _left and _on.wood.size() >= Hearth.AT_ONCE and _got > 2:
			_over = true
			return goal
		var fire := c.kitchen.get_node("Fire") as Fire
		_got += 1
		_over = a.parts.size() == 1
		fire.act("feed", [_on.number, a.id])
	return goal


func end(_moved: float, _seconds: float) -> void:
	_left = true


func busy() -> bool:
	return not _over and _t < 2.6
