extends HandJob
## The rope at the cart's roof: pull it down, and the sail over the fire rolls up onto the cart; pull again, and it runs out. A click is one long pull.
## See travel/travel.gd

const LONG := 0.30               # how far you pull for all of it, 1 = the height of the picture

var _far := 0.0                  # 0 to 1
var _out := false                # it runs out
var _over := false
var _self := false
var _told := 0.0
var _t := 0.0


func title() -> String:
	return "sail"


func motion() -> String:
	return "down"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _travel()
	if t == null or held or f.cook.sits.is_valid() or not t._may_sail(f.cook.peer, 0.5):
		return false
	var top := t.rope_at(0.0)
	var end := t.rope_at(1.0)
	if Vector2(end.x - f.cook.place.x, end.z - f.cook.place.y).length() > 1.5:
		return false
	var least := INF
	for i in 6:
		least = minf(least, load("res://input/jobs/travel_wedge.gd").off(f, top.lerp(end, i / 5.0)))
	_out = t.sail_to < 0.5
	return least < 0.12


func begin(_on: Item, _at: Vector3) -> void:
	_far = 0.0
	_over = false
	_self = false
	_told = 0.0
	_t = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_told += dt
	var t := _travel()
	if not _over:
		_far = clampf(_far + drag.y / LONG + (dt / 0.9 if _self else 0.0), 0.0, 1.0)
		if _far >= 1.0:
			_over = true
			_t = 0.0
			Sfx.buzz(20)
			t.act("sail", [float(_out)])
		elif _told > 0.08:
			_told = 0.0
			t.act("sail", [_far if _out else 1.0 - _far])
	t.tug = _far if not _over else maxf(0.0, 1.0 - _t / 0.25)
	return _on_rope(f.hand(), 0.0)


func left(_dt: float) -> Variant:
	return [_on_rope(f.other(), 0.16), 0.10]


## one hand over the other
func _on_rope(h: Hand, higher: float) -> Transform3D:
	return h.clasp(_travel().rope_at(1.0) + Vector3.UP * (0.10 + higher), Vector3.UP, 0.014)


func work_at() -> Vector3:
	return _travel().rope_at(1.0)


func near() -> float:
	return 0.55


func end(moved: float, _seconds: float) -> void:
	if _over:
		return
	if moved < 0.03 or _far > 0.45:
		_self = true
	else:                                                    # not far enough: it runs back
		_travel().act("sail", [float(not _out)])
		_travel().tug = 0.0


func lost() -> bool:
	return _travel() == null or not _travel().journey.roofed()


func busy() -> bool:
	return _self and not _over or _over and _t < 0.25
