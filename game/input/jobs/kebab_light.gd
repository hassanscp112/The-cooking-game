extends HandJob
## A burning stick held to the charcoal: hold it there until the coals catch.

const FAR := Manqal.HALF.x - 0.06

var _m: Manqal
var _p := Vector2.ZERO
var _from := 0.0
var _t := 0.0
var _tell := 0.0


func title() -> String:
	return "light"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Brand:
		return null
	_m = f.cook.kitchen.get_node_or_null("Manqal")            # a cart that only has soup so far has none
	if _m == null:
		return null
	return held if _m.spot(hit) != Vector3.INF else null


func before(it: Item) -> bool:
	return _m != null and _m.slot_of(it.id) >= 0


func begin(_on: Item, at: Vector3) -> void:
	var p := _m.to_local(at)
	_p = Vector2(clampf(p.x, -FAR, FAR), clampf(p.z, -0.12, 0.12))
	_from = _p.x
	_t = 0.0
	_tell = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var cam := f.cook.camera.global_basis
	var x := _m.global_basis.x
	var z := _m.global_basis.z
	_p.x = clampf(_p.x + drag.x * cam.x.dot(x) * 0.6, -FAR, FAR)
	_p.y = clampf(_p.y - drag.y * signf(-cam.z.dot(z)) * 0.6, -0.15, 0.15)
	_tell += dt
	if _t > 0.30 and _tell > 0.12:
		_m.light(_p.x, _p.y, _tell)
		_tell = 0.0
	var b := f.cook.facing() * Basis(Vector3.UP, 0.95) * Basis(Vector3.RIGHT, -0.50 + 0.03 * sin(_t * 2.1))
	var tip := _m.to_global(Vector3(_p.x, _m.coals.top(_p.x, _p.y) + 0.012, _p.y))
	return Transform3D(b, tip - b * Brand.TIP)


func work_at() -> Vector3:
	return _m.to_global(Vector3(lerpf(_from, _p.x, 0.7), 0.12, _p.y))


func near() -> float:
	return 0.60
