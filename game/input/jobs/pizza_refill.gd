extends HandJob
## Back into the tub with what is left of a handful of cheese, and out again with a full one.

const SECS := 0.55

var _tub: Pizzas.Tub
var _t := 9.0
var _from := Transform3D()


func title() -> String:
	return "take"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Handful or hit.is_empty():
		return null
	var c := hit.collider as Node
	var p := f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas
	if p == null or c != p.tub and not (c is Handful and (c as Handful).id == p.tub.id):
		return null
	_tub = p.tub
	return f.cook.kitchen.thing(_tub.id)


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_from = f.hand().aim


func work_at() -> Vector3:
	return _tub.global_position + Vector3.UP * 0.08


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var was := _t
	_t += dt / SECS
	var h := f.hand().held as Handful
	if h and was < 0.5 and _t >= 0.5:
		h.left = Handful.FULL
		h.show_left()
		Sfx.play("soft", h.global_position, 0.4, 0.9)
		Sfx.buzz(8)
	var p := _tub.global_position + Vector3.UP * (0.085 + 0.11 * absf(cos(PI * clampf(_t, 0.0, 1.0))))
	return Transform3D(f._turned(p, false), p)


func busy() -> bool:
	return _t < 1.0
