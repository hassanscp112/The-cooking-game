extends HandJob
## The iron door before the clay stove's mouth: slide it up and the fire gets air, slide it down and it only glows.

const MOUSE := 0.42              # metres for a movement as high as the picture

var _d: DolmaStation
var _y := 0.0
var _t := 0.0
var _said := 0.0
var _go := -1.0


func title() -> String:
	return "stove door"


func motion() -> String:
	return "up"


func fits(held: Item, hit: Dictionary) -> Item:
	return _d.pot_on_stove() if fits_place(held, hit) else null


## the same with nothing on the stove
func fits_place(held: Item, hit: Dictionary) -> bool:
	_d = DolmaStation.at(f.cook.kitchen)
	return held == null and _d != null and not hit.is_empty() and not hit.collider is Item and hit.collider.has_meta("stove")


func lights() -> bool:
	return false


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_y = _d.fire
	_go = -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _go >= 0.0:                                           # a click: open, or nearly shut
		_y = move_toward(_y, _go, dt * 3.5)
	else:
		_y = clampf(_y - drag.y * MOUSE / DolmaStation.SLIDES, 0.0, 1.0)
	_said -= dt
	if absf(_y - _d.goal) > 0.004 and _said <= 0.0:
		_said = 0.07
		_d.draft(_y)
	_d.goal = _y
	var h := f.hand()
	h.mood = "fist"
	h.push = 0.5
	var g := _d.handle()
	var see := f.cook.facing()
	return Transform3D(see * Basis(Vector3.RIGHT, -0.35), g + see * Vector3(0, 0.012, 0.055))


func work_at() -> Vector3:
	return _d.handle() + Vector3.UP * 0.10


func near() -> float:
	return 0.66


func low() -> float:
	return 0.34


func end(moved: float, seconds: float) -> void:
	if moved < 0.03 and seconds < 0.30:
		_go = 0.12 if _d.fire > 0.5 else 1.0
	else:
		_d.draft(_y)
		_rest()


func busy() -> bool:
	if _go >= 0.0 and absf(_y - _go) > 0.01:
		return true
	if _go >= 0.0:
		_d.draft(_go)
		_rest()
	return false


func _rest() -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
