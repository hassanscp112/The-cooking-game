extends HandJob
## The falafel maker. Over the mix: press and hold, it goes in and comes out with a heap, the longer the more.
## Over a pan or a plate: press, and the thumb lets one falafel go where you point. Keep pressing and move, and they fall one after the other.

const HIGH := 0.075              # metres its mouth waits over the bottom of the pan
const EACH := 0.17               # seconds for one more falafel in the mix
const APART := 0.047             # and so far from each other they fall
const PUSH := 0.09               # seconds the thumb needs
const MOUSE := 0.42

enum { SCOOPS, DROPS }

var _v: Item
var _state := DROPS
var _t := 0.0
var _at := Vector3.ZERO          # over this place, seen from the vessel's middle, in the world
var _want := Vector3.ZERO
var _last := Vector3.INF         # where the last one fell
var _next := 0.0                 # seconds until the thumb is ready again
var _push := -1.0                # seconds since the thumb began to push
var _down := 0.0
var _got := 0
var _over := true


func _frying() -> Frying:
	return f.cook.kitchen.get_node_or_null("Frying") as Frying


func title() -> String:
	return "press" if _state == SCOOPS else "drop"


func motion() -> String:
	return "round" if _state == DROPS else "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Mould or hit.is_empty() or _frying() == null:
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.round_part() < 0.045 or v.card.has("points") or v.basis.y.y < 0.8:
		return null
	if f.working():
		return v
	var mixed := not _frying().falafels.mix_in(v).is_empty()
	if mixed and held.count < Mould.FULL:
		_state = SCOOPS
	elif held.count > 0 and not mixed:
		_state = DROPS
	else:
		return null
	_aim(v, hit.position)
	return v


func _room() -> float:
	return maxf(0.0, _v.round_part() - (0.046 if _state == DROPS else 0.036))


func _aim(v: Item, p: Vector3) -> void:
	_v = v
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var y := v.global_position.y + 0.02
	if _state == DROPS and n.y < -0.05:
		p = from + n * ((y - from.y) / n.y)
	_want = Vector3(p.x - v.global_position.x, 0, p.z - v.global_position.z).limit_length(_room())


func pace() -> float:
	return 0.07


func near() -> float:
	return 0.34


func work_at() -> Vector3:
	return _v.global_position + _at * 0.6 + Vector3.UP * 0.03 if is_instance_valid(_v) else f._spot


## Its handle leans to the side of your arm, so that you see over your fist what comes out of the cup
func _pose(p: Vector3, high: float, lean := 1.0) -> Transform3D:
	var back := (f.cook.facing() * Vector3(1.0, 0, 0.12)).normalized()
	var y := (Vector3.UP + back * lean).normalized()
	var x := y.cross(back).normalized() * -1.0
	return Transform3D(Basis(x, y, x.cross(y)), Vector3(_v.global_position.x + p.x, high, _v.global_position.z + p.z))


func _bottom() -> float:
	return _v.global_position.y + float(_v.card.solid[0].get("floor", 0.01))


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_v):
		return null
	_at = _want
	return _pose(_at, _over_it())


func _over_it() -> float:
	var held := f.hand().held as Mould
	return maxf(f.cook.kitchen.rim_of(_v) + 0.022, _v.global_position.y + HIGH) + (held.hangs() if held else 0.0)


func begin(on: Item, at: Vector3) -> void:
	_aim(on, at)
	_at = _want
	_t = 0.0
	_last = Vector3.INF
	_next = 0.0
	_push = -1.0
	_down = 0.0
	_got = 0
	_over = false


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as Mould
	if it == null or not is_instance_valid(_v):
		_over = true
		return f.hand().aim
	var way := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want = (_want + way).limit_length(_room())
	_at = _at.lerp(_want, 1.0 - exp(-dt * 22.0))
	return _scoop(it, dt) if _state == SCOOPS else _drop(it, dt)


func _scoop(it: Mould, dt: float) -> Transform3D:
	var top := _frying().falafels.top(_v, _at)
	var deep := maxf(_bottom() + 0.004, top - 0.022)
	var in_ := not _over and _t < 2.5
	_down = move_toward(_down, 1.0 if in_ else 0.0, dt / 0.16)
	if in_ and _t > 0.16 + EACH * _got and it.count < Mould.FULL:
		_got += 1
		if _frying().falafels.load_up(it, _v, _at, _got == 1):
			Sfx.buzz(12)
		else:
			_got = 99
	var work := 0.006 * sin(_t * 19.0) * _down                       # it is worked in, not just dipped
	return _pose(_at + Vector3(work, 0, 0), lerpf(_over_it(), deep + 0.004 * absf(sin(_t * 19.0)), smoothstep(0.0, 1.0, _down)), 1.0 - 0.5 * _down)


func _drop(it: Mould, dt: float) -> Transform3D:
	_next -= dt
	if _push >= 0.0:
		_push += dt
		it.thumb = maxf(it.thumb, minf(1.0, _push / PUSH))
		if _push >= PUSH:
			_push = -1.0
			_next = 0.05
			_last = _at
			_frying().falafels.let_go(it, Vector3(_v.global_position.x + _at.x, _over_it() - 0.020, _v.global_position.z + _at.z))
			Sfx.buzz(16)
	elif not _over and _next <= 0.0 and it.count > 0 and (_last == Vector3.INF or _last.distance_to(_at) > APART):
		_push = 0.0
	return _pose(_at, _over_it() - 0.012 * maxf(it.thumb, 0.0))


func end(_m: float, _seconds: float) -> void:
	_over = true
	if _state == DROPS and _last == Vector3.INF and _push < 0.0:      # a short click: one falls all the same
		_push = 0.0


func busy() -> bool:
	return is_instance_valid(_v) and (_state == DROPS and _push >= 0.0 or _state == SCOOPS and (_down > 0.05 or _t < 0.2 and _got == 0)) and _t < 4.0
