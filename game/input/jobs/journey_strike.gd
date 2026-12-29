extends HandJob
## Fire out of two flints, one in each hand: strike them over the leaves, to and fro, until a spark stays: three times or so, and the leaves do the rest.
## Every strike counts, a click is one, and nothing ever goes out again. See journey/campfire.gd

const FAR := 0.15                # between two strikes the stones are so far apart

var _j: Journey
var _open := 1.0                 # 1: apart, 0: they meet
var _back := true                # it goes apart
var _fast := 0.0
var _t := 0.0
var _clicked := false
var _hits := 0


func title() -> String:
	return "strike"


func motion() -> String:
	return "fro"


func either() -> bool:
	return true


func before(_it: Item) -> bool:
	return true


static func flint(it: Item) -> bool:
	return it is FirePiece and it.what() == "flint"


func fits(held: Item, hit: Dictionary) -> Item:
	if not Journey.on or hit.is_empty() or not flint(held) or not flint(f.other().held):
		return null
	_j = f.cook.kitchen.get_node("Journey")
	var me := Vector3(f.cook.place.x, 0, f.cook.place.y) - _j.fire.global_position
	return held if _j.fire.can_strike() and _j.fire.glow < 1.0 and _j.fire.here(hit.position) and f._near(_j.fire.global_position + me.limit_length(0.5)) else null


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_open = 1.0
	_back = false
	_fast = 0.0
	_hits = 0
	_clicked = false


func lost() -> bool:
	return not (_j.fire and _j.fire.can_strike() and _j.fire.glow < 1.0 and flint(f.hand().held) and flint(f.other().held))


func work_at() -> Vector3:
	return _j.fire.global_position + Vector3.UP * 0.16


func near() -> float:
	return 0.95


func low() -> float:
	return 0.70


## from the fire to you
func _to_me() -> Vector3:
	return ((Vector3(f.cook.place.x, 0, f.cook.place.y) - _j.fire.global_position) * Vector3(1, 0, 1)).normalized()


func _mid() -> Vector3:
	return _j.fire.global_position + _to_me() * 0.10 + Vector3.UP * 0.30


## how the flint in this hand is, `far` from where they meet. The hands come from the sides, a little from above
func _flint(h: Hand, far: float) -> Transform3D:
	var me := _to_me()
	var right := Vector3.UP.cross(me).normalized()
	var z := (me * 0.62 + right * h.side * 0.70 + Vector3.UP * 0.30).normalized()      # towards the elbow
	var y := Vector3.UP + right * h.side * 0.55
	y = (y - z * y.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z) * h.leads().basis.inverse()
	var c := _mid() + right * h.side * (0.040 + far) + Vector3.UP * far * 0.5
	return Transform3D(b, c - b * h.held.shapes_middle())


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	var v := drag.length() / maxf(dt, 0.001)
	_fast = maxf(_fast * exp(-6.0 * dt), v)
	if _t > 0.22:
		var step := drag.length() * 7.0
		if _clicked:
			step = dt * 7.0
		if _back:
			_open = minf(1.0, _open + step)
			_back = _open < 1.0
		else:
			_open = maxf(0.0, _open - step)
			if _open <= 0.0:
				_back = true
				_hits += 1
				_j.act("strike", [0.7 if _clicked else clampf(_fast / 3.0, 0.25, 1.0), _mid()])
				Sfx.buzz(15)
				_fast = 0.0
	return _flint(h, FAR * _open * 0.7)


func second(_dt: float) -> Variant:
	return [_flint(f.other(), FAR * _open * 0.3), 0.22 - _t]


func pace() -> float:
	return 0.05 if _t > 0.25 else 0.2


func sure() -> bool:
	return true


func knows_its_way() -> bool:
	return true


## a click is one strike
func end(moved: float, seconds: float) -> void:
	_clicked = moved < 0.04 and seconds < 0.35 and _hits == 0


func busy() -> bool:
	return _clicked and _hits == 0 and _t < 0.9
