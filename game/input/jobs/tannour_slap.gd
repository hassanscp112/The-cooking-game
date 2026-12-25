extends HandJob
## A bread on the cushion, into the tannour. Look at a place on its wall and press: the cushion goes in and waits before the clay. Moving sideways goes
## round the wall, a quick push up slaps it on, and so does letting go. The faster the push, the better it sticks. A click is a good slap.

const BEFORE := 0.075            # so far from the clay it waits
const FAST := 1.5                # picture heights a second: as good as it gets
const STARTS := 0.75             # and from this speed on a push is a slap

enum { IN, WAIT, HIT, OUT }

var _place := [0.0, 0.5]
var _part := IN
var _t := 0.0
var _k := 0.0                    # 0 over the mouth, 1 before the wall
var _speed := 0.0                # of the push, smoothed
var _best := 0.0
var _good := 0.0
var _off := BEFORE
var _busy := false
var _click := false


func _tannour() -> Tannour:
	return Tannour.at(f.cook.kitchen)


func title() -> String:
	return "slap"


func motion() -> String:
	return "up"


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return held if held is TannourCushion else null
	var c := held as TannourCushion
	var t := _tannour()
	if c == null or t == null or c.bread == null or not is_instance_valid(c.bread) or not t.meant(hit):
		return null
	var to := t.pointed(hit, f.cook.head)
	to = t.free_at(to if to else [0.0, 0.5], c.bread.half.x)
	if to.is_empty():
		return null
	_place = to
	return held


## the cushion when it is `k` of the way from over the mouth to the wall there, `off` away from it
func _pose(k: float, off: float) -> Transform3D:
	var t := _tannour()
	var on := Tannour.on_wall(_place[0], _place[1], 0.0, off + TannourCushion.FACE + 0.004)
	var lean := on.basis.get_rotation_quaternion()
	var over := Transform3D(Basis(Quaternion(Vector3.UP, -_place[0])) * Basis(Vector3.RIGHT, 0.55), Vector3(sin(_place[0]) * 0.02, Tannour.TOP + 0.20, 0.06 - cos(_place[0]) * 0.02))
	var e := smoothstep(0.0, 1.0, k)
	var b := Basis(over.basis.get_rotation_quaternion().slerp(lean, smoothstep(0.1, 0.9, k)))
	var p := over.origin.lerp(on.origin, e)
	return (t.global_transform * Transform3D(b, p)).orthonormalized()


func hover(_dt: float) -> Variant:
	return _pose(0.0, BEFORE)


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = IN
	_t = 0.0
	_k = 0.0
	_speed = 0.0
	_best = 0.0
	_off = BEFORE
	_click = false


func work_at() -> Vector3:
	return _tannour().global_transform * (Tannour.on_wall(_place[0], _place[1]).origin * Vector3(0.7, 1.0, 0.7))


func near() -> float:
	return 0.80


func pace() -> float:
	return 0.05 if _busy and _part == HIT else 0.10 if _busy else 0.24


func sure() -> bool:
	return true


func frame(dt: float, drag: Vector2) -> Transform3D:
	var c := f.hand().held as TannourCushion
	var t := _tannour()
	if c == null or t == null or _part < HIT and c.bread == null:
		_stop()
		return f.hand().aim
	_t += dt
	_speed = lerpf(_speed, maxf(0.0, -drag.y) / maxf(dt, 0.001), 1.0 - exp(-dt * 30.0))
	match _part:
		IN:
			_k = move_toward(_k, 1.0, dt / 0.26)
			_best = maxf(_best, _speed)
			if _k >= 1.0:
				_part = WAIT
				_t = 0.0
		WAIT:
			if absf(drag.x) > 0.0002:
				var side := signf(t.global_basis.x.dot(f.cook.facing().x))
				var to := t.free_at([_place[0] + drag.x * 2.6 * side, _place[1]], c.bread.half.x)
				if to:
					_place = to
			_best = maxf(_best * exp(-dt * 3.0), _speed)
			_off = BEFORE - 0.03 * smoothstep(0.0, STARTS, _speed)
			if _speed > STARTS:
				_hit(clampf(_speed / FAST, 0.45, 1.0))
			elif _click:
				_hit(0.85)
			elif not f.grip:
				_hit(clampf(_best / FAST, 0.22, 1.0))
		HIT:
			_off = lerpf(_off, 0.0, 1.0 - exp(-dt * 45.0))
			_good = maxf(_good, clampf(_speed / FAST, 0.0, 1.0))      # a push grows while it lasts
			if _t > (0.05 if _good > 0.5 else 0.12):
				_land(c, t)
		OUT:
			_off = BEFORE * smoothstep(0.10, 0.22, _t)
			_k = 1.0 - smoothstep(0.16, 0.50, _t)
			if _t > 0.52:
				_stop()
	return _pose(_k, _off)


func _hit(good: float) -> void:
	_good = good
	_part = HIT
	_t = 0.0
	Sfx.play("whoosh", _tannour().global_position + Vector3.UP * 0.6, 0.15 + 0.3 * good, 1.0)


func _land(c: TannourCushion, t: Tannour) -> void:
	_part = OUT
	_t = 0.0
	if c.bread:
		var tilt := 0.0 if _good > 0.5 else (0.5 - _good) * 1.3 * (1.0 if randf() < 0.5 else -1.0)
		t.slap(c, _place[0], _place[1], tilt, _good)
	Sfx.buzz(int(12 + 26 * _good))


func _stop() -> void:
	_busy = false


func end(moved: float, seconds: float) -> void:
	if seconds < 0.30 and moved < 0.06:
		_click = true


func busy() -> bool:
	return _busy
