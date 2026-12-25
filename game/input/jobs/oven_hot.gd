extends HandJob
## Bare hands don't reach into a hot oven for bread: the hand goes near, feels it and jerks back. The peel is for that. Pots and pans: oven_pot.gd

const FROM := 0.35               # as hot as this, 0..1

var _o: Oven
var _at := Vector3.ZERO
var _t := 0.0
var _busy := false
var _felt := false


func title() -> String:
	return "hot"


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return _o.peel
	if held or hit.is_empty() or not hit.collider is Item or not (Peel.carries(hit.collider) or hit.collider.inside is Dough):
		return null
	_o = f.cook.kitchen.get_node_or_null("Oven") as Oven
	if _o == null or _o.hot < FROM or not _o.inside(hit.position) or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > 1.7:
		return null
	return hit.collider as Item


func begin(_on: Item, _p: Vector3) -> void:
	_busy = true
	_felt = false
	_t = 0.0
	_at = _o.room.to_global(Vector3(0.0, 0.16, 0.74))


func work_at() -> Vector3:
	return _o.room.to_global(Vector3(0.0, 0.10, 0.2))


func near() -> float:
	return 1.15


func low() -> float:
	return Oven.LOOK


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var v := f.cook.facing()
	if _t > 0.26 and not _felt:
		_felt = true
		Sfx.play("hiss", _at, 0.35, 1.3)
		Sfx.buzz(35)
	var back := smoothstep(0.26, 0.40, _t)
	var shake := v.x * sin(_t * 46.0) * 0.022 * back * smoothstep(0.85, 0.5, _t)          # it waves the heat off
	if _t > 0.9:
		_busy = false
	return Transform3D(Basis(v.x, 0.5) * v, _at.lerp(f.cook.head + v * Vector3(0.20, -0.20, -0.36), back) + shake)


func busy() -> bool:
	return _busy
