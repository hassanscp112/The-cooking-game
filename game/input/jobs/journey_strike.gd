extends HandJob
## Fire out of two stones: strike them over the leaves, to and fro, until a spark stays. Then stay on it and blow until it burns.
## Every strike counts, a click is one, and nothing ever goes out again. See journey/campfire.gd

const FAR := 0.13                # between two strikes the stones are so far apart

var _j: Journey
var _open := 1.0                 # 1: apart, 0: they meet
var _back := true                # it goes apart
var _fast := 0.0
var _t := 0.0
var _breath := 0.0
var _said := 0.0
var _clicked := false
var _hits := 0


func title() -> String:
	return "blow" if _j and _j.fire and _j.fire.glow >= 1.0 else "strike"


func motion() -> String:
	return "hold" if title() == "blow" else "fro"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty() or f.other().held:
		return false
	_j = f.cook.kitchen.get_node("Journey")
	return _j.fire.can_strike() and _j.fire.here(hit.position) and f._near(_j.fire.global_position + (Vector3(f.cook.place.x, 0, f.cook.place.y) - _j.fire.global_position).limit_length(0.5))


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_open = 1.0
	_back = false
	_fast = 0.0
	_breath = 0.0
	_said = 0.0
	_hits = 0
	_clicked = false


func lost() -> bool:
	return _j.fire == null or not _j.fire.can_strike()


func work_at() -> Vector3:
	return _j.fire.global_position + Vector3.UP * 0.16


func near() -> float:
	return 0.62 if title() == "blow" else 0.80


func low() -> float:
	return 0.70


## from the fire to you
func _to_me() -> Vector3:
	return ((Vector3(f.cook.place.x, 0, f.cook.place.y) - _j.fire.global_position) * Vector3(1, 0, 1)).normalized()


func _mid() -> Vector3:
	return _j.fire.global_position + _to_me() * 0.10 + Vector3.UP * 0.30


func _hand(side: float, far: float) -> Transform3D:
	var me := _to_me()
	var right := Vector3.UP.cross(me).normalized()
	var z := (me * 0.75 + right * side * 0.75 + Vector3.UP * 0.35).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), _mid() + right * side * (0.045 + far) + z * 0.075)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.reach_to = null
	h.mood = "press"
	h.squeeze = 0.8
	if title() == "blow":
		_j.fire.flints.visible = false
		h.squeeze = 0.0
		if _breath == 0.0:
			Sfx.play("breath", f.cook.head, 0.7, 0.9)
		_breath += dt
		_said += dt
		if _said > 0.15:
			_j.act("blow", [_said / CampFire.BLOW])
			_said = 0.0
		if _breath > 1.15:
			_breath = 0.0
		return _hand(h.side, 0.16)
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
	_stones()
	return _hand(h.side, FAR * _open * 0.7)


func _stones() -> void:
	var n := _j.fire.flints
	n.visible = true
	for s in 2:
		var side := f.hand().side * (1.0 if s == 0 else -1.0)
		var me := _to_me()
		(n.get_child(s) as Node3D).global_position = _mid() + Vector3.UP.cross(me).normalized() * side * (0.036 + FAR * _open * (0.7 if s == 0 else 0.3))


func left(_dt: float) -> Variant:
	var o := f.other()
	o.mood = "press"
	o.squeeze = 0.0 if title() == "blow" else 0.8
	return [_hand(o.side, 0.16 if title() == "blow" else FAR * _open * 0.3), 0.10]


func pace() -> float:
	return 0.05 if _t > 0.25 else 0.2


## a click is one strike
func end(moved: float, seconds: float) -> void:
	_clicked = moved < 0.04 and seconds < 0.35 and title() == "strike" and _hits == 0
	if not _clicked:
		_over()


func _over() -> void:
	if _j and _j.fire:
		_j.fire.flints.visible = false
	for h in [f.hand(), f.other()]:
		h.squeeze = 0.0
		h.mood = "rest"


func busy() -> bool:
	if _clicked and _hits == 0 and _t < 0.9:
		return true
	if _clicked:
		_over()
		_clicked = false
	return false
