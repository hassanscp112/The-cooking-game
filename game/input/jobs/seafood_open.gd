extends HandJob
## Opening the carp. Aim the knife at its back: press, and the fish is set on its belly with its tail to your left, the knife in its back.
## Pull to the right: the blade runs along the back to the front, and behind it the fish falls open like a book. Your arm hides none of that.
## Let go halfway, and the hand finishes the stroke by itself.

const PULL := 1.55               # how much of the back a movement as high as the picture opens
const FINGER := 2.1
const QUICK := 1.25              # backs a second, at most
const ROLL := 0.28               # seconds until it stands on its belly

var _fish: Carp
var _from := Transform3D()       # how it lay
var _to := Transform3D()         # and how it stands
var _floor := 1.0
var _t := 0.0
var _way := 0.0                  # 0 at the tail .. 1 at the front
var _want := 0.0
var _blade := Vector3.FORWARD    # heel to tip, flat
var _rip := 0.0
var _state := 0                  # 0 nothing, 1 the knife waits, 2 it cuts, 3 it finishes by itself
var _last_on := 0


func title() -> String:
	return "open"


func needs_room() -> bool:
	return true


func motion() -> String:
	return "side"


func alone(_t: float) -> Vector2:
	return Vector2(0.34, 0)


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or held.cargo or hit.is_empty() or _cuts() == null or _sea() == null:
		return null
	var c := hit.collider as Carp
	if c == null:
		c = _beside(hit.position)
	if c == null or c.opened() or not _cuts().along_back(c, hit.position):
		return null
	return c


func _beside(p: Vector3) -> Carp:
	for it in f.cook.kitchen.items:
		if it is Carp and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(p) - it.reach() < 0.05 and it.beside(p) < 0.05:
			return it
	return null


## how the fish will stand, and how the knife lies along it
func _choose(c: Carp) -> void:
	_fish = c
	_from = c.global_transform
	var tail := (f.cook.facing() * Vector3(-0.92, 0, -0.39)).normalized()     # its tail to the left and a little away: you see it open
	var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.global_position, c.global_position + Vector3.DOWN * 0.3, 1 | Item.LAYER, _foods()))
	_floor = hit.position.y if hit else Kitchen.TOP
	_to = Transform3D(Basis(Vector3.UP.cross(tail), Vector3.UP, tail), Vector3(c.global_position.x, _floor + Carp.MIDDLE + 0.001, c.global_position.z))
	_blade = tail


func _foods() -> Array[RID]:
	var out: Array[RID] = []
	for it in f.cook.kitchen.items:
		if it is Food or it.holders:
			out.append(it.get_rid())
	return out


## the knife, its edge `deep` metres in the back, `way` along it
func _pose(way: float, deep: float) -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var t := 1.0 - way
	var p := _to * Vector3(0, Carp.along(Carp.HIGH, t) + _low(t) - Carp.MIDDLE - deep, Carp.FRONT + t * Carp.LONG)
	var nod := 0.30
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	return Transform3D(b, p - b * (e[0] as Vector3).lerp(e[1], 0.80))


## the belly line, metres over the lowest place
static func _low(t: float) -> float:
	return 0.049 * smoothstep(0.35, 1.0, t)


func hover(_dt: float) -> Variant:
	if not f.over is Carp:
		return null
	if _fish != f.over or _state == 0 or Engine.get_process_frames() - _last_on > 2:
		_choose(f.over)
	_state = 1
	_last_on = Engine.get_process_frames()
	return _pose(0.02, -0.055)


func begin(on: Item, _at: Vector3) -> void:
	_choose(on)
	f.cook.kitchen.claim(_fish)
	_state = 2
	_t = 0.0
	_way = 0.0
	_want = 0.0
	_rip = 0.0


func work_at() -> Vector3:
	return _to * Vector3(0, -0.02, Carp.FRONT + (0.70 - 0.25 * _way) * Carp.LONG)


func near() -> float:
	return 0.62


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_fish) or _fish.holders or _fish.opened():
		_state = 0
		return f.hand().held.global_transform
	_t += dt
	_fish.keep_still()
	_fish.leave_alone()
	_fish.quiet = 0.0
	var up := smoothstep(0.0, 1.0, _t / ROLL)
	if _t < ROLL + 0.1:
		_fish.global_transform = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), up)),
				_from.origin.lerp(_to.origin, up) + Vector3.UP * 0.05 * sin(PI * up))
		_fish.reset_physics_interpolation()
	# any movement pulls, only back towards the tail doesn't
	var on := -(_to.basis.z * f.cook.facing())
	var pull := drag.dot(Vector2(on.x, on.z).normalized())
	_want = clampf(_want + maxf(pull, 0.6 * drag.length() if pull > -0.2 * drag.length() else 0.0) * (FINGER if f.by_finger else PULL), 0.0, 1.0)
	if _state == 3:
		_want = 1.0
	if _t > ROLL:
		var was := _way
		_way = minf(_want, minf(_way + QUICK * dt, lerpf(_way, _want, 1.0 - exp(-16.0 * dt)) + 0.002 if _want > _way else _way))
		_hear(_way - was, dt)
	var slit := _way * 0.75
	if _way > 0.995:                                         # through: the front falls open by itself
		slit = minf(Carp.OPEN, _fish.slit + dt * 1.5)
	if slit > _fish.slit:
		_sea().open_to(_fish, slit)
	if _fish.slit >= Carp.OPEN - 0.001:
		_done()
	return _pose(maxf(_way, 0.02), lerpf(-0.055, 0.030, smoothstep(ROLL * 0.6, ROLL + 0.12, _t)) if _way < 0.995 else -0.06)


func _done() -> void:
	_state = 0
	_cuts().turn_into(_fish, "carp_open")
	_fish.keep_still()
	Sfx.play("soft", _fish.global_position, 0.8, 0.8)
	Sfx.buzz(20)


## it tears scale by scale
func _hear(by: float, _dt: float) -> void:
	_rip += by
	if _rip > 0.075:
		_rip = 0.0
		Sfx.play("knife_saw", _fish.global_position, 0.6, 1.1)
		Sfx.buzz(7)


func end(_moved: float, _seconds: float) -> void:
	if _state == 2:
		_state = 3


func busy() -> bool:
	return _state == 3
