extends HandJob
## The wooden spoon in the mortar, the mixing bowl or on a plate. A click takes a spoonful, or drops the one you have, right where you point.
## Keep pressing and move: in a bowl it stirs and folds, on a plate its back spreads what lies there, with a valley and a ridge.

enum { OVER, WORK, SCOOP, GIVE }

const MOUSE := 0.34
const FINGER := 0.52
const STEP := 0.006
const WAIT := 0.045              # its bowl waits so high over the rim
const DIG := 0.42                # seconds for a scoop
const TILT := 0.40               # and for tipping it off
const STAYS := 0.9               # an empty spoon stays over it so long, seconds. Then it goes out of your sight, see mortar_crush.gd
const COMES := 0.17

var _v: Item
var _at := Vector2.ZERO          # its bowl, in the vessel's own space
var _want := Vector2.ZERO
var _from := Vector2.ZERO
var _state := OVER
var _t := 0.0
var _moved := 0.0
var _high := 0.2
var _done := false               # scooped or dropped already
var _then := false               # after dropping it, the movement goes on as stirring
var _let := false
var _idle := 9.0
var _hand := Transform3D()
var _here := 1.0
var _lies := 0.0                 # how high the top of something without a rim is, over its own zero


func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "spread" if _v and _v.kind in Mortars.FLAT else "mix"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.35)


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "mixing_spoon" or hit.is_empty() or _part() == null:
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	var full := _part().loads.has(held)
	if v == null and full and _flat(it) and it.holders.is_empty() and _part().loads.sticky(held, it):      # a filling, onto dough or a board
		_v = it
		_lies = (hit.position as Vector3).y - it.global_position.y
		if _state == OVER:
			var q := it.global_transform.affine_inverse() * (hit.position as Vector3)
			_want = _inside(Vector2(q.x, q.z))
		return it
	if v == null or v == held or v.holders or v.inside or v.global_basis.y.y < 0.9:
		return null
	if not _part().beds.has(v.id):                             # a pot, a soup bowl: only to drop it in
		if not full or v.round_part() < 0.05:
			return null
	elif not full and _part().bed(v).empty() and v.cargo.is_empty() and f.cook.kitchen.riders(v).is_empty():
		return null
	_v = v
	if _state == OVER:
		var q := v.global_transform.affine_inverse() * (hit.position as Vector3)
		_want = _inside(Vector2(q.x, q.z))
	return v


## what has no rim and a spoon can put something on
static func _flat(it: Item) -> bool:
	return it != null and it.global_basis.y.y > 0.9 and (it is Dough and (it as Dough).lies() or it.kind == "board")


func _inside(q: Vector2) -> Vector2:
	if not _v.is_vessel():
		return q.limit_length(maxf(0.0, (_v as Dough).radius - 0.014) if _v is Dough else 0.16)
	var m := _part().bed(_v)
	return q.limit_length((m.reach if m else _v.round_part()) - 0.030)


func _brim() -> float:
	if not _v.is_vessel():
		return _lies
	return f.cook.kitchen.rim_of(_v) - _v.global_position.y


## The bowl of the spoon is here, its handle comes up over the rim towards your arm. roll: turned over to that side
func _pose(roll := 0.0, dip := 0.0) -> Transform3D:
	var arm := f._arm(_v.global_position, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var inv := _v.global_basis.inverse()
	var a := inv * arm
	var brim := _brim()
	var lean := Vector2(a.x, a.z) * 1.7
	if _high < brim:                                         # as flat as the rim lets it
		var r := _part().bed(_v).reach if _part().bed(_v) else _v.round_part()
		var way := Vector2(a.x, a.z).normalized()
		var on := _at.dot(way)
		var side := absf(_at.dot(way.orthogonal()))
		var room := sqrt(maxf(0.0, r * r - side * side)) - on
		lean = way * clampf((room - 0.012) / maxf(brim + 0.012 - _high, 0.012), 0.35, 1.7)
	var z := (_v.global_basis * Vector3(lean.x, 1.0, lean.y)).normalized()
	z = (z + Vector3.UP * dip).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(z, roll) * Basis(x, z.cross(x), z)
	return Transform3D(b, _v.global_transform * Vector3(_at.x, _high, _at.y))


func hover(dt: float) -> Variant:
	if _v == null or not is_instance_valid(_v):
		return null
	_state = OVER
	_idle = 0.0 if _part().loads.has(f.hand().held) else _idle + dt
	if _idle > STAYS:
		return null
	_at = _at.lerp(_want, 1.0 - exp(-14.0 * dt)) if _at.distance_to(_want) < 0.25 else _want
	_high = _brim() + WAIT
	return _pose()


func help() -> Item:
	return _v if _part().beds.has(_v.id) else null


func work_at() -> Vector3:
	return _v.global_position + Vector3.UP * minf(0.07, _brim() * 0.7) if is_instance_valid(_v) else f._spot


func near() -> float:
	return 0.32


func low() -> float:
	return 0.28


func begin(on: Item, _p: Vector3) -> void:
	_v = on
	_let = false
	_then = false
	_moved = 0.0
	_hand = f.hand().aim
	_here = 0.0
	if _idle > STAYS:
		_at = _want
		_high = _brim() + WAIT
	_idle = 0.0
	_go(OVER)


func _go(to: int) -> void:
	_state = to
	_t = 0.0
	_done = false
	_from = _at


func frame(dt: float, drag: Vector2) -> Transform3D:
	dt = minf(dt, 0.04)
	var to := _stir(dt, drag)
	_here = minf(_here + dt / COMES, 1.0)                      # from where it waited
	return to if _here >= 1.0 else _hand.interpolate_with(to, smoothstep(0.0, 1.0, _here))


func _stir(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null or not is_instance_valid(_v):
		return f.hand().aim
	_t += dt
	var m := _part().bed(_v)
	var by := Vector2.ZERO if _let else drag * (FINGER if f.by_finger else MOUSE)
	_moved += by.length()
	var way := _v.global_basis.inverse() * (f.cook.facing() * Vector3(by.x, 0, by.y))
	_want = _inside(_want + Vector2(way.x, way.z))
	_at = _at.lerp(_want, 1.0 - exp(-20.0 * dt))
	var top := m.top_at(_at.x, _at.y) if m else _brim() - 0.03
	var floor_ := m.floor_at(_at.x, _at.y) if m else top
	match _state:
		OVER:
			_high = lerpf(_high, _brim() + WAIT * 0.6, 1.0 - exp(-8.0 * dt))
			if _here < 0.75:
				pass
			elif _let and _moved < 0.012:
				_go(GIVE if _part().loads.has(it) else SCOOP)
			elif _moved > 0.012 and m:
				if _part().loads.has(it):
					_then = true
					_go(GIVE)
				else:
					_go(WORK)
		WORK:
			var plate := _v.kind in Mortars.FLAT
			var goal := lerpf(floor_, top, 0.45 if plate else 0.35) + 0.0045
			_high = lerpf(_high, goal, 1.0 - exp(-16.0 * dt))
			if _high < top + 0.012:
				while _from.distance_to(_at) > STEP:
					var to := _from.move_toward(_at, minf(0.012, _from.distance_to(_at)))
					_part().draw(_v, _from, to, Mortars.SPREAD if plate else Mortars.FOLD)
					_from = to
			else:
				_from = _at
			return _pose(0.0, -0.25 if plate else 0.0)
		SCOOP:                                               # in at the far side, along the ground, and up again level
			var q := _t / DIG
			var low := maxf(floor_ + 0.004, top - 0.014)
			_high = lerpf(_high, low, 1.0 - exp(-22.0 * dt)) if q < 0.55 else lerpf(_high, _brim() + WAIT, 1.0 - exp(-11.0 * dt))
			if q >= 0.5 and not _done:
				_done = true
				if _part().loads.scoop(it, _v, _at):
					Sfx.play("paste", it.global_position, 0.35)
			if q >= 1.0:
				_go(OVER)
				_let = false
				return _pose()
			return _pose(0.0, -0.9 * sin(PI * clampf(q / 0.6, 0.0, 1.0)))
		GIVE:
			var q := _t / TILT
			_high = lerpf(_high, maxf(_brim(), top) + 0.030, 1.0 - exp(-14.0 * dt))
			if q >= 0.55 and not _done:
				_done = true
				_part().loads.let_go(it, _v, _v.global_transform * Vector3(_at.x, top, _at.y))
			if q >= 1.0:
				_go(WORK if _then and not _let else OVER)
				_let = _let and _state == WORK
				return _pose()
			return _pose(-1.9 * smoothstep(0.0, 0.55, q) * smoothstep(1.0, 0.75, q))
	return _pose()


func end(_m: float, _seconds: float) -> void:
	_let = true
	if _state == WORK:
		_go(OVER)
		_let = false


func busy() -> bool:
	return _let and _state != WORK
