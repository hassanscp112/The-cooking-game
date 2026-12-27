extends HandJob
## On the purse on the counter, or on the bowl it is meant for: one press, and the hand takes the purse and lets coins run into the bowl until it is paid.
## Whoever has the clay jar in the hand tips that one instead. How it is held shows stall.gd, on every device.

const FAST := [14.0, 95.0]       # coins a second, for little and for much
const LONG := 1.3                # seconds that even much takes

var _m: Market
var _s: Stall
var _jar: Item
var _t := 0.0
var _k := 0.0
var _run := 0.0
var _speed := 14.0
var _after := 0.0
var _none := false


func title() -> String:
	return "pay"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held and held.kind != "jar" or hit.is_empty() or not f._near(hit.position):
		return false
	_m = f.cook.kitchen.get_node_or_null("Market") as Market
	_s = _m.stall_of(hit) if _m else null
	_jar = held
	return _s != null and _s.to_pay(hit) and _s.payer in [0, f.cook.kitchen.me()] and _m.owing(_s) > 0


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_k = 0.0
	_run = 0.0
	_after = 0.0
	_none = _m.purse() == 0
	_speed = clampf(_m.owing(_s) / LONG, FAST[0], FAST[1])
	if not _jar:
		_m.lift(_s, true, _none)
	elif _none:
		_s.tell("short")


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var done := _m.owing(_s) == 0 or _m.purse() == 0
	if done and (not _none or _t > 1.1):
		if _after == 0.0 and not _jar:
			_m.lift(_s, false)
		_after += dt
	_k = move_toward(_k, 1.0 if _after == 0.0 else 0.0, dt * 3.0)
	if not done and (_s.runs() if not _jar else _k > 0.8):
		_run += dt * _speed
		var n := mini(int(_run), mini(_m.owing(_s), _m.purse()))
		if n > 0:
			_run -= int(_run)
			_m.pay(_s, n)
			Sfx.buzz(8)
	if _jar:
		return _s.over_it(f.cook, Purse.MOUTH, smoothstep(0.0, 1.0, _k))
	var n := _s.neck()
	return f.hand().clasp(n[0], n[1], Stall.THICK)


func work_at() -> Vector3:
	return _s.bowl_at() + Vector3.UP * 0.05


func near() -> float:
	return 0.72


func pace() -> float:
	return 0.28 if _jar else 0.10


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	if _after > 0.35 or _t > 4.0:
		if not _jar and _s.payer == f.cook.kitchen.me():
			_m.lift(_s, false)
		return false
	return true
