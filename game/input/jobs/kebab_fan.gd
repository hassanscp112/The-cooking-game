extends HandJob
## The fan over the manqal, as the kebab man does it: his fist round the stick, thumb towards the leaf, the leaf out over the coals in front of
## his knuckles, and the wrist flaps it. Down it goes hard, that is what blows; up again it comes softer.
## Hold, and it waves by itself. Wave with your hand, up and down or from side to side, and it follows you and the coals flare.

const DOWN := -0.50              # radians the leaf hangs under level at the end of a stroke
const UP := 0.72
const PACE := 13.0               # radians a second, by itself: two strokes in a second
const LAZY := 0.62               # and so much of the whole stroke
const FAR := Manqal.HALF.x - 0.10
const REACH := 6.5               # a movement of a seventh of the picture is a whole stroke

var _m: Manqal
var _x := 0.0
var _from := 0.0                 # where you began: your head stays there, more or less
var _turn := 0.0                 # 1: the leaf is up, -1: down
var _v := 0.0
var _mine := 0.0                 # where your movement has it
var _waves := 0.0                # 0: it waves by itself .. 1: you wave it
var _phase := 0.0
var _t := 0.0
var _tell := 0.0
var _wind := 0.0


func title() -> String:
	return "fan"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "fan":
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
	_turn = 0.4
	_v = 0.0
	_mine = 0.0
	_waves = 0.0
	_phase = PI / 2                                               # it begins with a stroke down
	_t = 0.0
	_tell = 0.0
	_wind = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var right := f.cook.camera.global_basis.x.dot(_m.global_basis.x)
	_x = clampf(_x + drag.x * right * 0.40, -FAR, FAR)
	var by := -drag.y if absf(drag.y) > absf(drag.x) * 0.8 else drag.x
	var fast := absf(by) / maxf(dt, 0.001)
	_waves = maxf(_waves * exp(-dt * 3.0), smoothstep(0.15, 0.9, fast))
	_mine = clampf(_mine * exp(-dt * 1.5) + by * REACH, -1.0, 1.0)
	_phase += PACE * dt
	var goal := lerpf(LAZY * sin(_phase + 0.40 * cos(_phase)) - 0.12, _mine, _waves)
	var was := _turn
	var e := Glide.ease_to(_turn, _v, goal, 0.07, dt)
	_turn = e.x
	_v = e.y
	_wind += maxf(0.0, was - _turn) * 0.42                        # only the stroke down pushes air on to the coals
	_tell += dt
	if _tell > 0.10:
		_tell = 0.0
		if _wind > 0.03:
			_m.blow(_x, minf(_wind, 1.0))
			_wind = 0.0
	return pose(_turn)


## `turn`: 1 the leaf is up .. -1 it is down over the coals
func pose(turn: float) -> Transform3D:
	var cook := f.cook.facing()
	var leaf := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)                  # the stick lies across in front of you, its leaf away from you
	var flap := lerpf(DOWN, UP, turn * 0.5 + 0.5)
	var b := cook * Basis(Vector3.UP, -0.30 - turn * 0.05) * Basis(Vector3.BACK, 0.10 + turn * 0.05) * leaf * Basis(Vector3.BACK, flap)
	var at := _m.to_global(Vector3(_x, 0.345 + turn * 0.042, 0.0)) + cook * Vector3(0.185, 0.0, 0.180 + turn * 0.030)      # the arm goes with it
	return Transform3D(b, at)


func work_at() -> Vector3:
	return _m.to_global(Vector3(lerpf(_from, _x, 0.5), 0.16, 0.0))


func near() -> float:
	return 0.76
