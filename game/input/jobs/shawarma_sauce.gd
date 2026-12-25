extends "res://input/jobs/seafood_dress.gd"
## Sauce off the spoon on to the meat in an open bread: it lies there, or your other hand holds it. Keep pressing, and your movement is the stroke.
## Dipping the spoon in is the job this one comes from. See shawarma/topping.gd

var _bread: Flatbread
var _w: Shawarma


func title() -> String:
	return "brush"


func motion() -> String:
	return "side"


func _open(it: Item) -> Flatbread:
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	return _w.topping.bread_of(it) if _w and it else null


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is SauceTool or hit.is_empty() or not hit.collider is Item:
		return null
	var b := _open(hit.collider)
	return b if b and b.holders.is_empty() and b.inside == null else null


func into(held: Item, v: Item, ever: bool) -> bool:
	return held is SauceTool and v is Flatbread and _open(v) != null and (ever or (held as SauceTool).ml > 0.2)


func begin(on: Item, at: Vector3) -> void:
	_bowl = null
	_fish = null
	_stand = null
	_bread = on as Flatbread
	_t = 0.0
	_down = 0.0
	_lean = Vector3.ZERO
	_went = 0.0
	_over = false
	var p := _bread.global_transform.affine_inverse() * at
	_want = _inside(Vector2(p.x, p.z))
	if not _bread.holders.is_empty():                        # the other hand holds it: from the middle of what is open
		Topping.before_you(f)
		_want = Vector2(0, -0.035)
	_at = _want
	_last = _want


func _inside(p: Vector2) -> Vector2:
	return p.clamp(-Topping.ROOM, Vector2(Topping.ROOM.x, Topping.open_to(_bread)))


## that place on top of the meat
func _on_it(p: Vector2) -> Vector3:
	return _bread.drawn() * (_bread.over_it(Vector3(0, 0, p.y)) * Vector3(p.x, _w.bundle_of(_bread).top(p) + 0.003, 0))


func work_at() -> Vector3:
	return _bread.global_position if is_instance_valid(_bread) else f.cook.head + f.cook.facing() * Vector3(0, -0.4, -0.5)


func near() -> float:
	return 0.36


func low() -> float:
	return 0.0


func help() -> Item:
	return null


func left(_dt: float) -> Variant:
	return null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as SauceTool
	if it == null or not is_instance_valid(_bread) or _w == null:
		return f.hand().aim
	if not f.met():
		_t = minf(_t, 0.1)
	var g := _bread.drawn()
	var n := g.basis.y.normalized()
	var cam := f.cook.camera.global_basis
	var ex := (cam.x - n * cam.x.dot(n)).normalized()
	var ey := (cam.y - n * cam.y.dot(n)).normalized()
	var by := g.basis.inverse() * (ex * drag.x - ey * drag.y) * MOUSE
	_went += drag.length()
	var under: Variant = under_finger(Plane(n, _on_it(_at))) if _went > 0.02 and _bread.holders.is_empty() else null
	var want := _want + Vector2(by.x, by.z)
	if under:
		var q := g.affine_inverse() * (under as Vector3)
		want = Vector2(q.x, q.z)
	_want = _inside(want)
	var before := _at
	_at = _at.lerp(_want, 1.0 - exp(-20.0 * dt))
	_down = smoothstep(0.10, 0.24, _t)
	if _down >= 1.0:
		if _at.distance_to(_last) > 0.005:
			_hiss -= _at.distance_to(_last)
			_w.topping.stroke(it, _bread, _last, _at)
			_last = _at
			if _hiss <= 0.0 and _sea():
				_hiss = 0.05
				_sea().hear_stroke(_on_it(_at), it.ml > 0.2)
	else:
		_last = _at
	var v := (_at - before) / maxf(dt, 0.001)
	_lean = _lean.lerp(g.basis * Vector3(v.x, 0, v.y).limit_length(0.7), 1.0 - exp(-12.0 * dt))
	return _pose(it, _on_it(_at), n, 0.045 * (1.0 - _down) + 0.001)


func end(_moved: float, _seconds: float) -> void:
	_over = true


func busy() -> bool:
	return false
