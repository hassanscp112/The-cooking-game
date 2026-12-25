extends HandJob
## A piece of dough in your hand goes back into a dough on the table: leaven, or what was pulled off. A click presses it in, and it is a bump that
## the next pushes spread.

const DOWN := 0.34

var _on: Dough
var _spot := Vector3.ZERO        # in its own space
var _t := 0.0
var _in := false


func title() -> String:
	return "press in"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Dough or hit.is_empty() or not hit.collider is Dough or f.cook.kitchen.get_node_or_null("Bakery") == null:
		return null
	var d: Dough = hit.collider
	return d if d.lies() and not d.taken() and (held as Dough).grams() < d.grams() * 1.05 and d.tall > 0.012 else null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_t = 0.0
	_in = false
	var q := _on.global_transform.affine_inverse() * at
	var p := Vector2(q.x, q.z).limit_length(_on.radius * 0.55)
	_spot = Vector3(p.x, 0, p.y)
	f.cook.kitchen.claim(_on)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_on):
		return h.aim
	var p := _on.global_transform * _spot
	p.y = _on.top_at(p)
	if _t > DOWN and not _in:
		_in = true
		var small := h.held as Dough
		if small:
			f.cook.kitchen.release(h)
			small.global_transform = Transform3D(small.global_basis.orthonormalized(), p)
			(f.cook.kitchen.get_node("Bakery") as Bakery).press_in(small, _on)
			Sfx.buzz(16)
	if _in:
		return Transform3D(h.aim.basis, p + Vector3.UP * lerpf(0.03, 0.12, smoothstep(DOWN + 0.08, DOWN + 0.4, _t)))
	return Transform3D(f._turned(p, true), p + Vector3.UP * lerpf(0.10, 0.0, smoothstep(0.08, DOWN, _t)))


func work_at() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.52


func busy() -> bool:
	return _t < DOWN + 0.3
