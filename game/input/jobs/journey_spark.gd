extends EasyJob
## The spark for the first fire. All of it lies there: hold the button, and you take the two flints from beside the ring and strike them over the leaves, again
## and again; three times are enough. A second ring closes with every stroke: whoever lets go just then gets one big spark, and it burns at once. Too early or
## too late is no mistake, it is an ordinary stroke. Then the hands put the flints back. See journey/campfire.gd

const TAKES := 0.52              # seconds until both flints are in the hands
const UP := 0.94                 # and until they are over the leaves
const BEAT := 0.78               # from one stroke to the next
const JUST := 0.15               # so many seconds before and after it is the right moment
const APART := 0.16              # metres between them when they are farthest apart
const STAND := 1.28

var _j: Journey
var _s := 0.0
var _has := false
var _hits := 0
var _wins := false               # let go in the right moment
var _was_here := [Transform3D(), Transform3D()]


func word() -> String:
	return "Strike a spark"


func knocks() -> int:
	return 3


func _fire() -> CampFire:
	return (f.cook.kitchen.get_node("Journey") as Journey).fire


func part() -> float:
	return _fire().glow if not _fire().burns else 1.0


func why_not() -> String:
	return "A friend has the flints" if _fire().striker not in [0, f.cook.peer] else ""


func means(hit: Dictionary) -> bool:
	var fire := _fire()
	if not fire.can_strike() or fire.glow >= 1.0:
		return false
	return not hit.is_empty() and fire.here(hit.position, 0.35) or off(fire.global_position, fire.global_position + Vector3.UP * 0.3) < 0.75


func starts() -> void:
	_j = f.cook.kitchen.get_node("Journey")
	_s = 0.0
	_has = false
	_hits = 0
	_wins = false


func _mid() -> Vector3:
	return _fire().global_position


## from the fire to you, where you kneel: behind the flints
func _me() -> Vector3:
	var a := _fire().flint_lies(0).origin.lerp(_fire().flint_lies(1).origin, 0.5) - _mid()
	return (a * Vector3(1, 0, 1)).normalized()


func spot() -> Variant:
	return Vector2(_mid().x, _mid().z) + Vector2(_me().x, _me().z) * STAND


func stands() -> Variant:
	return _about(Vector2(_mid().x, _mid().z), 1.34, spot()) if on else null


func there() -> bool:
	return f.cook.place.distance_to(spot()) < (0.45 if at_it else 0.30)


## 0..1: how far this stroke is
func _k() -> float:
	return clampf(fposmod(_s - UP, BEAT) / BEAT, 0.0, 1.0) if _s > UP else 0.0


func works(dt: float) -> void:
	var was := _s
	_s += dt
	if not _has and _s >= TAKES:
		_has = true
		_j.act("flints", [true])
	if was > UP and floorf((_s - UP) / BEAT) > floorf((was - UP) / BEAT):
		_hits += 1
		_j.act("strike", [1.0 if _wins else 0.5, _over()])
		Sfx.buzz(45 if _wins else 18)


func also() -> Dictionary:
	return {beat = 1.0 - _k()} if on and _s > UP else {}


## in the right moment: just before the stroke, then it will be the big one; or just after it, then there is another spark at once
func end(moved: float, seconds: float) -> void:
	if on and _s > UP:
		var k := _k() * BEAT
		if BEAT - k < JUST:
			_wins = true
			_to = part() + 0.01
			return
		if _hits > 0 and k < JUST:
			_j.act("strike", [1.0, _over()])
			Sfx.buzz(45)
			return
		_to = part() + 0.01                                       # this one stroke is still made
		return
	super(moved, seconds)
	if on:
		_to = part() + 0.01


## where they meet: over the leaves, a little towards you
func _over() -> Vector3:
	return _mid() + _me() * 0.36 + Vector3.UP * 0.25


## how the hand with its flint is, `far` from where they meet. The hands come from the sides, a little from above
func _strikes(h: Hand, far: float) -> Transform3D:
	var me := _me()
	var right := Vector3.UP.cross(me).normalized()
	var z := (me * 0.88 + right * h.side * 0.44 + Vector3.UP * 0.10).normalized()      # towards the elbow
	var y := Vector3.UP + right * h.side * 0.55
	y = (y - z * y.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	var c := _over() + right * h.side * (0.036 + far) + Vector3.UP * far * 0.5
	return Transform3D(b, c - b * Fingers.hollow(0.026))


## the hand over its flint on the ground
func _takes(h: Hand) -> Transform3D:
	var me := _me()
	var right := Vector3.UP.cross(me).normalized()
	var z := (me * 0.80 + right * h.side * 0.25 + Vector3.UP * 0.55).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	var fl := _fire().flint_lies(h.number) * _fire()._flints[h.number].mesh.get_aabb().get_center()
	return Transform3D(b, fl - b * Fingers.hollow(0.026))


func _fist(h: Hand) -> void:
	h.mood = "steady"
	h.reach_to = null
	h.push = 0.26


func holds(h: Hand) -> Variant:
	if not at_it:
		return null
	_fist(h)
	var a := _takes(h)
	if _s < TAKES:
		return a.translated(Vector3.UP * 0.10 * (1.0 - smoothstep(0.0, TAKES, _s)))
	var k := _k()
	var far := APART * sin(PI * clampf(k * 1.02, 0.0, 1.0)) if k < 0.62 else APART * sin(PI * 0.62 * 1.02) * (1.0 - pow((k - 0.62) / 0.38, 2.0))
	var b := _strikes(h, far)
	return a.interpolate_with(b, smoothstep(TAKES, UP, _s))


func after() -> float:
	return 0.34 if _has else 0.0


func leaves(h: Hand, k: float) -> Variant:
	_fist(h)
	return _strikes(h, 0.03).interpolate_with(_takes(h), smoothstep(0.0, 1.0, k))


func gone() -> void:
	_has = false
	_j.act("flints", [false])


## first at the flints, as you take them
func looks() -> Vector3:
	var a := _fire().flint_lies(0).origin.lerp(_fire().flint_lies(1).origin, 0.5) - _me() * 0.16
	return a.lerp(_mid() + Vector3.UP * 0.16, smoothstep(TAKES * 0.8, UP, _s)) if on else _mid() + Vector3.UP * 0.16


func near() -> float:
	return 0.85


func low() -> float:
	return 0.55 if on else 0.35


func pace() -> float:
	return 0.05 if at_it and t > 0.4 or not on else 0.16


## you lean over the leaves all the time, also while you look at the flints
func work_at() -> Vector3:
	return _mid() + _me() * 0.20 + Vector3.UP * 0.16
