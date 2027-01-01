extends HandJob
## Taking the bone out of a leg with the kitchen knife. Press on the leg and pull: it is set down with its thin end to your left,
## where your other hand holds it, the knife runs along the bone, and behind the blade the meat rolls open to both sides.
## Let go halfway, and the hand finishes the stroke by itself. Then two pieces of meat lie there to be sliced, and the bare bone.

const PULL := 1.7                # how much of the leg a movement as high as the picture opens
const FINGER := 2.3
const QUICK := 1.5               # legs a second, at most
const TURN := 0.24               # seconds until it lies right
const BEGUN := 0.12              # let go before this much of it, and the knife just lifts again
const NEAR := 0.05               # aimed this close beside it still means it

var _leg: Food
var _from := Transform3D()       # how it lay
var _to := Transform3D()         # and how it has to
var _t := 0.0
var _way := 0.0                  # 0 at the thin end .. 1 all of it
var _want := 0.0
var _heard := 0.0
var _state := 0                  # 0 nothing, 1 the knife waits, 2 it cuts, 3 it finishes by itself, 4 done, but the button is still down
var _last_on := 0


func title() -> String:
	return "bone"


func needs_room() -> bool:
	return true


func motion() -> String:
	return "side"


func alone(_t: float) -> Vector2:
	return Vector2(0.32, 0)


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func _boning() -> Boning:
	return _cuts().boning


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or held.cargo or _cuts() == null:
		return null
	if _state >= 2 and is_instance_valid(_leg) and _leg.holders.is_empty() and (_state == 4 or _boning().can(_leg)):
		return _leg
	if hit.is_empty():
		return null
	var food := hit.collider as Food
	if food == null:
		food = _beside(hit.position)
	if food == null or not _boning().can(food) or food.holders or food.inside or food.carrier or f.cook.kitchen.vessel_at(food.global_position, food):
		return null
	return food


func _beside(p: Vector3) -> Food:
	for it in f.cook.kitchen.items:
		if it is Food and _boning().can(it) and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(p) - it.reach() < NEAR and it.beside(p) < NEAR:
			return it
	return null


## how the leg will lie: its thin end to the left and a little away, so that your arm hides nothing of what opens
func _choose(food: Food) -> void:
	_leg = food
	_from = food.global_transform
	var thin := (f.cook.facing() * Vector3(-1.0, 0, -0.12)).normalized()
	var c := food.global_transform * food.heart()
	var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 0.3, 1 | Item.LAYER, _foods()))
	var b := Basis(Vector3.UP.cross(thin), Vector3.UP, thin)
	var floor_: float = hit.position.y if hit else f.cook.kitchen.top_at(Vector2(c.x, c.z))
	var o := c - b * food.heart()
	_to = Transform3D(b, Vector3(o.x, floor_ + 0.0005, o.z))


func _foods() -> Array[RID]:
	var out: Array[RID] = []
	for it in f.cook.kitchen.items:
		if it is Food or it.holders:
			out.append(it.get_rid())
	return out


## the knife, its edge `over` metres above the bone, `way` along it
func _pose(way: float, over: float) -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var p := _to * (Boning.blade_at(_leg.kind, way) + Vector3.UP * over)
	var nod := 0.24
	var z := -(_to.basis.z * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	return Transform3D(b, p - b * (e[0] as Vector3).lerp(e[1], 0.93))


func hover(_dt: float) -> Variant:
	var food := f.over as Food
	if food == null or not _boning().can(food):
		return null
	if _leg != food or _state == 0 or Engine.get_process_frames() - _last_on > 2:
		_choose(food)
	_state = 1
	_last_on = Engine.get_process_frames()
	return _pose(0.0, 0.055)


func begin(on: Item, _at: Vector3) -> void:
	if _state != 1 or _leg != on or Engine.get_process_frames() - _last_on > 2:      # the knife waits there already
		_choose(on)
	f.cook.kitchen.claim(_leg)
	_state = 2
	_t = 0.0
	_way = _boning().way_of(_leg)
	_want = _way
	_heard = _way


## the other hand holds the thin end, from above and from your left
func left(_dt: float) -> Variant:
	if _state < 2 or f.other().held or not is_instance_valid(_leg):
		return null
	var o := f.other()
	o.mood = "steady"
	o.reach_to = _leg
	o.push = 0.0
	var line: Array = Foods.ALL[_leg.kind].bone
	var end_ := _to * ((line[1] as Vector3) + Vector3(0, 0.010, 0.006))
	var back := (_to.basis.z + f.cook.facing() * Vector3(-0.15, 0, 0.75)).normalized()      # that way the arm goes, from the fingertips
	var up := (Vector3.UP - back * 0.35).normalized()
	var z := (back - up * back.dot(up)).normalized()
	var b := Basis(up.cross(z), up, z)
	var at := Transform3D(b, end_ + z * 0.080 + up * 0.030)
	o.grip = _to.affine_inverse() * at
	return [at, TURN + 0.04 - _t]


func work_at() -> Vector3:
	return _to * Vector3(0, 0.03, 0.02 - 0.04 * _way)


func near() -> float:
	return 0.54


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _state == 4 and is_instance_valid(_leg):
		return _pose(1.0, 0.07)
	if not _boning().can(_leg) or _leg.holders:
		_state = 0
		return f.hand().held.global_transform
	_t += dt
	_leg.keep_still()
	_leg.leave_alone()
	_leg.quiet = 0.0
	var up := smoothstep(0.0, 1.0, _t / TURN)
	if _t < TURN + 0.1:
		_leg.global_transform = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), up)),
				_from.origin.lerp(_to.origin, up) + Vector3.UP * 0.03 * sin(PI * up))
		_leg.reset_physics_interpolation()
	# any movement pulls, only back to the thin end doesn't
	var on := -(_to.basis.z * f.cook.facing())
	var pull := drag.dot(Vector2(on.x, on.z).normalized())
	_want = clampf(_want + maxf(pull, 0.6 * drag.length() if pull > -0.2 * drag.length() else 0.0) * (FINGER if f.by_finger else PULL), 0.0, 1.0)
	if _state == 3:
		_want = 1.0
	if _t > TURN:
		var was := _way
		_way = minf(_want, minf(_way + QUICK * dt, lerpf(_way, _want, 1.0 - exp(-16.0 * dt)) + 0.002 if _want > _way else _way))
		if _way > 0.0:
			_boning().open(_leg, _way)
		if _way > was:
			_hear()
	if _way >= 0.999:
		_done()
		return _pose(1.0, 0.07)
	return _pose(_way, lerpf(0.055, 0.010, smoothstep(TURN * 0.6, TURN + 0.12, _t)))


func _done() -> void:
	_state = 4 if _state == 2 else 0
	if _state == 0:
		f._r.turn_to.call_deferred()
	_boning().finish(_leg)
	Sfx.play("soft", _to.origin, 0.8, 0.85)
	Sfx.buzz(20)


## it comes off the bone bit by bit
func _hear() -> void:
	if _way - _heard > 0.12:
		_heard = _way
		Sfx.play("knife_wet" if int(_way * 8.0) % 2 else "knife_saw", _to * Boning.blade_at(_leg.kind, _way), 0.5, 1.05)
		Sfx.buzz(7)


func end(_moved: float, _seconds: float) -> void:
	_state = 3 if _state == 2 and _want > BEGUN else 0
	if _state == 0:
		f._r.turn_to()                                         # what comes next holds the knife another way


func busy() -> bool:
	return _state == 3
