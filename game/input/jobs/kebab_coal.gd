extends HandJob
## The charcoal basket over the manqal: hold, and it tips, and lumps roll out as long as you hold. Move along to spread them.

const FAR := Manqal.HALF.x - 0.07

var _m: Manqal
var _x := 0.0
var _from := 0.0
var _z := 0.0
var _tip := 0.0
var _t := 0.0
var _owed := 0.0
var _done := false


func title() -> String:
	return "coal"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "charcoal":
		return null
	_m = f.cook.kitchen.get_node_or_null("Manqal")            # a cart that only has soup so far has none
	if _m == null:
		return null
	return held if _m.spot(hit) != Vector3.INF else null


func before(it: Item) -> bool:
	return _m != null and _m.slot_of(it.id) >= 0


func begin(_on: Item, at: Vector3) -> void:
	_x = clampf(_m.to_local(at).x, -FAR, FAR)
	_from = _x
	_t = 0.0
	_owed = 0.0
	_done = false


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var right := f.cook.camera.global_basis.x.dot(_m.global_basis.x)
	_x = clampf(_x + drag.x * right * 1.25, -FAR, FAR)
	_tip = move_toward(_tip, 0.0 if _done else 1.0, dt * (4.0 if _done else 2.6))
	if _tip > 0.75:
		_owed += dt
		var st := f.cook.kitchen.get_node_or_null("Stock") as Stock
		var it := f.hand().held
		if _owed > 0.10 and st and it and Stock.runs_out(it) and st.left(it) <= 0.0:
			_owed = 0.0                                      # the basket is empty
		elif _owed > 0.10:
			var kg := _owed * 2.9
			if st and it and Stock.runs_out(it):
				kg = minf(kg, st.left(it))
				st.strewed(it, kg)
			_owed = 0.0
			var z := randf_range(-0.13, 0.13)
			_m.tip(_x, z * 0.5, kg)
			for i in 4:
				_m.coals.speck(2, Vector3(_x + randf_range(-0.05, 0.05), 0.28, z * 0.4 - 0.02), Vector3(randf_range(-0.2, 0.2), -0.4, randf_range(-0.1, 0.7)), 1.0, randf_range(0.030, 0.044))
	# it stands on your right and tips over to the left, so you see the lumps roll out
	var side := f.cook.facing().x
	var b := Basis(f.cook.facing().z, 1.75 * smoothstep(0.0, 1.0, _tip) + 0.05 * sin(_t * 23.0) * _tip) * f.cook.facing()
	return Transform3D(b, _m.to_global(Vector3(_x, 0.33 + 0.04 * _tip, -0.06)) + side * lerpf(0.05, 0.13, _tip) - b * Vector3(0, 0.06, 0))


func work_at() -> Vector3:
	return _m.to_global(Vector3(lerpf(_from, _x, 0.6), 0.14, 0.0))


func near() -> float:
	return 0.80


func end(_moved: float, _seconds: float) -> void:
	_done = true


func busy() -> bool:
	return _tip > 0.05
