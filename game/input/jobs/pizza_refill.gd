extends HandJob
## Back into the tub with what is left of a handful, and out again with a full one. Out of another tub: what was left goes back where it belongs.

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
	_tub = p.tub_of(c) if p else null
	if _tub == null:
		return null
	return f.cook.kitchen.thing(_tub.id)


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_from = f.hand().aim


func work_at() -> Vector3:
	return _tub.global_position + Vector3.UP * 0.08 if is_instance_valid(_tub) else f._spot


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var was := _t
	_t += dt / SECS
	var h := f.hand().held as Handful
	if h and was < 0.5 and _t >= 0.5:
		var p := f.cook.kitchen.get_node("Pizzas") as Pizzas
		if h.fresh():
			p._gives(h.kind, -h.left / h.full())                 # its rest goes back, also where nothing else is in that tub any more
		var there := p._of(_tub) + (h.left / h.full() if h.kind == _tub.kind else 0.0)
		h.become(_tub.kind, minf(there, 1.0) * float(Strewn.KINDS[_tub.kind].full))
		p._gives(_tub.kind, minf(there, 1.0))
		p.say_handful(h)
		Sfx.play("soft", h.global_position, 0.4, 0.9)
		Sfx.buzz(8)
	var at := _tub.global_position + Vector3.UP * (0.085 + 0.11 * absf(cos(PI * clampf(_t, 0.0, 1.0))))
	return Transform3D(f._turned(at, false), at)


func busy() -> bool:
	return _t < 1.0
