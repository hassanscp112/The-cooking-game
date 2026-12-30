extends EasyJob
## In a shop with both hands full and no basket that has room: the ring is grey and says so, and a press does nothing. So nobody drops the eggs by reaching for
## the oil. Is asked after a_market_take.gd.

const Take := preload("res://input/jobs/a_market_take.gd")

var _take: Take
var _basket := false


func title() -> String:
	return "full"


func glass() -> String:
	return "look"


func in_passing() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if _take == null:
		_take = Take.new()
	_take.f = f
	if not _take.is_full(held, hit):
		return false
	_basket = _take.has_basket()
	return true


func word() -> String:
	return why_not()


func why_not() -> String:
	return "No more room" if _basket else "Take a basket first"


func begin(_it: Item, _p: Vector3) -> void:
	t = 0.0
	Sfx.play("soft", f.cook.head + f.cook.gaze() * Vector3.FORWARD * 0.6, 0.25)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	t += dt
	return f._in_hand(dt, f.hand()) if f.hand().held else f.cook.rest_place(f.hand().number)


func left(dt: float) -> Variant:
	return [f._in_hand(dt, f.other()) if f.other().held else f.cook.rest_place(f.other().number), 0.25]


func stands() -> Variant:
	return null


func lost() -> bool:
	return t > 0.12


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return false


func forget() -> void:
	pass
