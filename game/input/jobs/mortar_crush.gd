extends HandJob
## The pestle in the mortar. A click is one hard hit. Keep pressing and it goes on pounding, and by itself it looks for what is still whole.
## Move while you press and it stays down and grinds: pull circles, and everything becomes powder or paste.
## The left hand holds the mortar still.

enum { OVER, RISE, FALL, REST, GRIND }

const MOUSE := 0.34              # metres of pestle for a movement as high as the picture
const FINGER := 0.52
const WAIT := 0.055              # it waits this high over the rim
const STAYS := 0.7               # seconds: so long after the last hit. Then it goes back to its place low in the picture, and you see into the mortar
const COMES := 0.17              # and from there it comes in this time
const HIGH := 0.062              # how far it is lifted between two hits
const FIRST := 0.105             # and for the first one
const GRAB := 9.0                # metres a second in a second, going up
const FALLS := 24.0              # and down: your arm helps
const RUB := 0.055               # metres a second: from here on it grinds
const STEP := 0.005              # one rub is this long

var _v: Item
var _at := Vector2.ZERO          # its foot, in the vessel's own space
var _want := Vector2.ZERO
var _state := OVER
var _high := 0.2                 # its foot over the vessel's zero
var _speed := 0.0
var _up := 0.1                   # how high it goes this time
var _force := 1.0
var _t := 0.0                    # in this state
var _pace := 0.0                 # how fast you move it, smoothed
var _calm := 9.0                 # seconds since you moved it
var _from := Vector2.ZERO        # where the last rub ended
var _let := false                # let go: the hit that has begun is still finished
var _hits := 0
var _twist := 0.0
var _idle := 9.0                 # seconds since the last hit
var _hand := Transform3D()       # where it was when you pressed
var _here := 1.0                 # how far it has come from there, 0 to 1


func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "crush"


func motion() -> String:
	return "round"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "stone_pestle" or hit.is_empty() or _part() == null:
		return null
	var it := hit.collider as Item
	var v := it if it and it.kind == "stone_mortar" else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v.kind != "stone_mortar" or v.holders or v.inside or v.global_basis.y.y < 0.9:
		return null
	_v = v
	if _state == OVER:                                       # it waits over the place you look at
		var q := v.global_transform.affine_inverse() * (hit.position as Vector3)
		_want = _inside(Vector2(q.x, q.z))
	return v


func _inside(q: Vector2) -> Vector2:
	return q.limit_length(_part().bed(_v).reach - 0.044)


## another cook crushes in the same mortar: the two feet don't stand in each other
func _beside_friends(q: Vector2) -> Vector2:
	for it in f.cook.kitchen.items:
		if it.kind == "stone_pestle" and it != f.hand().held and it.global_position.distance_to(_v.global_position) < 0.2:
			var p := _v.global_transform.affine_inverse() * it.global_position
			var off := q - Vector2(p.x, p.z)
			if p.y < 0.16 and off.length() < 0.054:
				q = _inside(Vector2(p.x, p.z) + (off.normalized() if off.length() > 0.002 else Vector2.RIGHT) * 0.054)
	return q


# ---------------------------------------------------------------- how it stands in there

## its top leans towards your arm, but never against the rim
func _pose() -> Transform3D:
	var up := Vector3.UP
	var arm := f._arm(_v.global_position, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var inv := _v.global_basis.inverse()
	var a := inv * arm
	var lean := Vector2(a.x, a.z) * 0.30
	var brim := _part().bed(_v)._brim
	var foot := _high
	if foot < brim:
		var over := (_at + lean * (brim - foot)).limit_length(_part().bed(_v).reach - 0.024)
		lean = (over - _at) / maxf(brim - foot, 0.02)
	lean = lean.limit_length(0.62)
	up = (_v.global_basis * Vector3(lean.x, 1.0, lean.y)).normalized()
	var x := f.cook.facing().x.rotated(Vector3.UP, _twist)
	x = (x - up * x.dot(up)).normalized()
	return Transform3D(Basis(x, up.cross(x), up), _v.global_transform * Vector3(_at.x, _high, _at.y))


func hover(dt: float) -> Variant:
	if _v == null or not is_instance_valid(_v):
		return null
	_state = OVER
	_idle += dt
	if _idle > STAYS:
		return null
	_at = _at.lerp(_want, 1.0 - exp(-14.0 * dt)) if _at.distance_to(_want) < 0.2 else _want
	_high = _part().bed(_v)._brim + WAIT
	_speed = 0.0
	return _pose()


func help() -> Item:
	return _v


func work_at() -> Vector3:
	return _v.global_position + Vector3.UP * 0.075 if is_instance_valid(_v) else f._spot


func near() -> float:
	return 0.28


func low() -> float:
	return 0.31


# ---------------------------------------------------------------- crushing

func begin(on: Item, _p: Vector3) -> void:
	_v = on
	_let = false
	_hits = 0
	_pace = 0.0
	_calm = 9.0
	_hand = f.hand().aim
	_here = 0.0
	if _idle > STAYS:
		_at = _want
		_high = _part().bed(_v)._brim + WAIT
		_speed = 0.0
	_idle = 0.0
	_up = _part().bed(_v)._brim + WAIT + 0.01
	_force = 1.25
	_go(RISE)


func _go(to: int) -> void:
	_state = to
	_t = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	dt = minf(dt, 0.04)
	if not is_instance_valid(_v) or _part().bed(_v) == null:
		return f.hand().aim
	var m := _part().bed(_v)
	_t += dt
	var see := f.cook.facing()
	var by := drag * (FINGER if f.by_finger else MOUSE)
	if _let:
		by = Vector2.ZERO
	var way := _v.global_basis.inverse() * (see * Vector3(by.x, 0, by.y))
	_want = _beside_friends(_inside(_want + Vector2(way.x, way.z)))
	_pace = lerpf(_pace, by.length() / dt, 1.0 - exp(-10.0 * dt))
	_calm = 0.0 if by.length() > 0.0006 else _calm + dt
	_at = _at.lerp(_want, 1.0 - exp(-22.0 * dt))
	var floor_ := m.foot_at(_at.x, _at.y)
	match _state:
		RISE when _here < 0.7:
			pass                                             # still on its way
		RISE:
			var goal := _up if _hits == 0 else floor_ + _up
			_speed = minf(_speed + GRAB * dt, sqrt(2.0 * GRAB * maxf(0.0, goal - _high)) + 0.02)
			_high = minf(_high + _speed * dt, maxf(goal, _high))
			if _high >= goal - 0.002 or _t > 0.35:
				_speed = 0.0
				_go(FALL)
		FALL:
			_speed -= FALLS * dt
			_high += _speed * dt
			if _high <= floor_ + 0.0005:
				_high = floor_
				_hit()
		REST:
			_high = move_toward(_high, floor_, dt * 0.4)
			if _let:
				_go(OVER)
			elif _pace > RUB:
				_from = _at
				_go(GRIND)
			elif _t > 0.055:
				_up = HIGH
				_force = 0.8
				_next(m)
				_speed = 0.0
				_go(RISE)
		GRIND:
			var low := m.foot_at(_at.x, _at.y, 0.7)
			_high = lerpf(_high, low, 1.0 - exp(-30.0 * dt))
			while _from.distance_to(_at) > STEP:
				var to := _from.move_toward(_at, minf(0.012, _from.distance_to(_at)))
				_part().rub(_v, _from, to, 1.0)
				_from = to
			if _calm > 0.16 or _let:
				_go(REST)
		OVER:                                                 # done: it goes up again
			_high = move_toward(_high, m._brim + WAIT, dt * 0.9)
	_twist = lerpf(_twist, 0.25 * sin(_t * 9.0) if _state == GRIND else 0.0, 1.0 - exp(-8.0 * dt))
	_here = minf(_here + dt / COMES, 1.0)
	return _pose() if _here >= 1.0 else _hand.interpolate_with(_pose(), smoothstep(0.0, 1.0, _here))


func _hit() -> void:
	_part().strike(_v, _at, _force * clampf(-_speed / 1.5, 0.6, 1.3))
	Sfx.buzz(14)
	_speed = 0.0
	_hits += 1
	_go(REST)


## where the next hit goes, while you don't say: to what is still whole
func _next(m: Mash) -> void:
	if _calm < 0.25:
		return
	_want = _beside_friends(_inside(m.whole_one(_at)))


func end(_moved: float, _seconds: float) -> void:
	_let = true


func busy() -> bool:
	return _let and (_state in [RISE, FALL] and _hits == 0 or _state == FALL or _state == REST and _t < 0.05)
