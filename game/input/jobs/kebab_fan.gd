extends HandJob
## The fan over the manqal: hold, and it waves by itself, gently. Wave with your hand, up and down or from side to side, and the coals flare.

var _m: Manqal
var _x := 0.0
var _swing := 0.0                # -1 .. 1, where the leaf is
var _sv := 0.0
var _push := 0.0
var _t := 0.0
var _tell := 0.0
var _wind := 0.0


func title() -> String:
	return "fan"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "fan":
		return null
	_m = f.cook.kitchen.get_node("Manqal")
	return held if _m.spot(hit) != Vector3.INF else null


func begin(_on: Item, at: Vector3) -> void:
	_x = clampf(_m.to_local(at).x, -0.32, 0.32)
	_swing = 0.0
	_sv = 0.0
	_push = 0.0
	_t = 0.0
	_tell = 0.0
	_wind = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var right := f.cook.camera.global_basis.x.dot(_m.global_basis.x)
	_x = clampf(_x + drag.x * right * 0.55, -0.32, 0.32)
	_push = clampf(_push + (drag.y - absf(drag.x) * signf(sin(_t * 14.0)) * 0.35) * 5.0, -1.0, 1.0) * exp(-dt * 5.0)
	var goal := clampf(0.55 * sin(_t * 8.5) * (1.0 - minf(absf(_push) * 2.0, 1.0)) + _push * 1.6, -1.0, 1.0)
	var was := _swing
	var e := Glide.ease_to(_swing, _sv, goal, 0.13, dt)
	_swing = e.x
	_sv = e.y
	_wind += maxf(0.0, _swing - was) * 0.55                       # only the stroke down pushes air on to the coals
	_tell += dt
	if _tell > 0.10:
		_tell = 0.0
		if _wind > 0.03:
			_m.blow(_x, minf(_wind, 1.0))
			Sfx.play("whoosh", _m.to_global(Vector3(_x, 0.25, -0.1)), clampf(_wind * 0.9, 0.08, 0.5), 0.85 + 0.3 * _wind)
			_wind = 0.0
	var b := f.cook.facing() * Basis(Vector3.UP, 0.42) * Basis(Vector3.RIGHT, 0.20 - _swing * 0.50) * Basis(Vector3.BACK, PI)      # its leaf to the left of the hand
	return Transform3D(b, _m.to_global(Vector3(_x - 0.10, 0.385 - _swing * 0.035, -0.30)))


func work_at() -> Vector3:
	return _m.to_global(Vector3(_x * 0.5, 0.15, 0.0))


func near() -> float:
	return 0.72
