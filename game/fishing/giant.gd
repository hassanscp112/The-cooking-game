class_name Giant
extends Catch
## The giant of the Tigris, longer than a cook is tall. It once put its head into a copper kettle, as fish do with the hoods, and never got it out again:
## so nobody has ever seen its face, and nobody will. Under its scales it is the "mangar" of the animals part.
##
## On the line it is for as many friends as there are, see rod.gd. On the grass it throws itself about, and whoever stands beside it lands on their backside,
## until it is tired or somebody lies down on it. Then one takes it by the bow of its kettle or by its tail and drags it to the camp; two carry it.
## Where it is while somebody has it comes out of where they hold it: everybody works that out alike, nobody has to tell.
## The kettle comes off when enough hands pull at it.

const FRONT := 0.64              # from its middle to where the kettle sits
const HOLDS: Array[float] = [-0.905, 0.470]      # where one takes hold of it, along itself: at the bow, at its tail
const LONG := 1.375              # from one to the other
const THICK := 0.088             # half of it, when it lies on its side
const CALM := 0.35               # with so little strength left it only lies there

var ends: Array[GiantEnd] = []
var pulling := {}                # who pulls at its kettle -> how hard, 0..1
var lying := {}                  # who lies on it
var stuck := 0.0                 # metres: so far its trailing end can't follow, something is in its way
var _trails := Vector3.ZERO         # where the end is that nobody holds
var _roll := 0.0                 # how far it still is from lying on its side, radians
var _face := 1.0                 # which side of it is up
var _hauled := -1                # in this frame
var _next := 0.9                 # seconds until it throws itself about again
var _slides := 0.0


func _dress() -> void:
	super()
	_m.set_shader_parameter("body_long", 1.36)
	_hm.set_shader_parameter("along", -FRONT)
	_hm.set_shader_parameter("body_long", 1.36)
	skin.extra_cull_margin = 0.4
	_wide = 0.35


## its two ends, with the same numbers everywhere
func make_ends(ids: Array) -> void:
	for i in mini(ids.size(), 2):
		var e := kitchen.thing(ids[i]) as GiantEnd
		if e == null:
			e = kitchen.make("giant_front" if i == 0 else "giant_tail", ids[i], global_transform * _spot(i))
		ends.append(e)
	for i in ends.size():
		ends[i].belong(self, i)


func _spot(i: int) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, 0, HOLDS[i]))


func middle() -> Vector3:
	return global_transform * Vector3(0, 0, -0.1)


func one_of_many() -> bool:
	return false


func hauled() -> bool:
	return ends.any(func(e: GiantEnd) -> bool: return is_instance_valid(e) and not e.holders.is_empty())


## the ends go with it
func gone() -> void:
	for e in ends:
		if is_instance_valid(e):
			kitchen.remove_item(e.id)
	ends.clear()


# ---------------------------------------------------------------- on the grass

func calm() -> bool:
	return life <= CALM


## somebody lies down on it, or gets up
func hugged(who: int, on: bool) -> void:
	if on and kitchen.cooks.has(who):
		lying[who] = true
	else:
		lying.erase(who)


## In the water it is gone, on the grass it works its way back there. Only whoever moves it asks this
func _loose(dt: float) -> void:
	var p := global_position
	var level := fishing.water_at(p)
	if level > -INF and p.y < level + 0.10 and linear_velocity.y < 0.3:
		fishing.swam_off(self)
		return
	if calm():
		return
	for who: int in lying.keys():
		if not kitchen.cooks.has(who):                       # somebody went home in the middle of it
			lying.erase(who)
	life = maxf(0.0, life - dt * 0.055 * lying.size())
	_next -= dt
	if _next > 0.0 or linear_velocity.length() > 0.8:
		return
	_next = randf_range(0.75, 1.25) / maxf(life, 0.5)
	var thrown := []
	for who: int in lying:                                   # one alone doesn't stay on it for long
		if randf() < (0.45 if lying.size() == 1 else 0.15) * life:
			thrown.append(who)
	var near := lying.size() - thrown.size()
	for c: Cook in kitchen.cooks.values():                   # and it sweeps away whoever stands beside it
		if not lying.has(c.peer) and not c.sits.is_valid() and absf(c.head.y - 1.4 - p.y) < 1.0 and _beside(c.place) < 0.62 and randf() < life:
			thrown.append(c.peer)
	fishing.tell("flop", [id, maxf(0.0, life - 0.05), thrown])
	var way := fishing.to_water(p)
	if way == Vector3.ZERO:
		way = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var free := 1.0 if near == 0 else 0.25                    # with somebody on its back it only trembles
	sleeping = false
	quiet = 0.0
	linear_velocity = (way.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(0.7, 1.2) + Vector3.UP * randf_range(1.5, 2.2)) * free * sqrt(life)
	angular_velocity = Vector3(randf_range(-1.2, 1.2), randf_range(-2.2, 2.2), randf_range(-1.2, 1.2)) * free * life


## how far a place on the ground is from its body
func _beside(q: Vector2) -> float:
	var a := global_transform * Vector3(0, 0, -0.75)
	var b := global_transform * Vector3(0, 0, 0.60)
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)))


func on_flop(left: float, thrown: Array) -> void:
	life = left
	_burst = 0.6
	Sfx.play("flop", global_position, 1.5, 0.55)
	Sfx.play("soft", global_position, 0.8, 0.5)
	for who: int in thrown:
		lying.erase(who)
		var c: Cook = kitchen.cooks.get(who)
		if c == null:
			continue
		var a := global_position
		var away := (c.place - Vector2(a.x, a.z)).normalized()
		c.sit(1.1)
		Sfx.play("slap", global_position, 1.0, 0.7)
		if c.local:
			c.stride.v += away * 3.2


# ---------------------------------------------------------------- dragged and carried

## somebody took one of its ends, or let it go
func ends_changed(e: GiantEnd) -> void:
	var on := hauled()
	if on and not afloat:
		var z := global_basis.z
		var up := (Vector3.UP - z * z.y).normalized()
		_face = 1.0 if global_basis.x.dot(up) >= 0.0 else -1.0
		_roll = (up * _face).signed_angle_to(global_basis.x, z)
	if on:
		_trails = global_transform * _spot(1 if ends[0].holders else 0).origin
	var was := afloat
	afloat = on
	if was and not on:
		set_boss(e.boss)
		stuck = 0.0
		reset_physics_interpolation()
		if mine():
			fly(Vector3.DOWN * 0.3, Vector3.ZERO)
	settle()


func settle() -> void:
	super()
	if afloat:                                               # moved by whoever holds it, and it bumps into nothing on the way
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_layer = CARRIED
		collision_mask = 0
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## once in every frame: from its ends to where it lies
func haul(dt: float) -> void:
	if _hauled == Engine.get_process_frames() or ends.size() < 2:
		return
	_hauled = Engine.get_process_frames()
	var a := ends[0].held_place()
	var b := ends[1].held_place()
	stuck = 0.0
	if ends[1].holders.is_empty():
		b = _drag(a, _trails, dt)
	elif ends[0].holders.is_empty():
		a = _drag(b, _trails, dt)
	var z := (b - a).normalized()
	var up := (Vector3.UP - z * z.y).normalized() * _face
	_roll = move_toward(_roll, 0.0, dt * 3.5)
	var x := up.rotated(z, _roll)
	var mid := (a + b) * 0.5
	var c := Transform3D(Basis(x, z.cross(x), z).orthonormalized(), mid - z * (HOLDS[0] + HOLDS[1]) * 0.5)
	global_transform = c
	for i in 2:
		ends[i].global_transform = c * _spot(i)


## The end nobody holds trails after the other one, over the ground, over logs, and through water it swims
func _drag(from: Vector3, was: Vector3, dt: float) -> Vector3:
	var on := Vector2(was.x, was.z)
	var by := Vector2(from.x, from.z)
	var y := was.y
	for i in 2:
		var ground := maxf(kitchen.ground_for(on, y), fishing.water_at(Vector3(on.x, 0, on.y)) - THICK) + THICK
		y = ground if i > 0 else lerpf(was.y, ground, 1.0 - exp(-12.0 * dt))
		var flat := sqrt(maxf(0.04, LONG * LONG - (from.y - y) * (from.y - y)))
		var way := (on - by).normalized() if on.distance_to(by) > 0.05 else Vector2.DOWN
		var to := by + way * flat
		on = kitchen.way_for(on, to, y)
		stuck = maxf(0.0, on.distance_to(by) - flat)
	var went := Vector2(was.x - on.x, was.z - on.y).length()
	_slides = lerpf(_slides, went / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	if _slides > 0.15:
		Sfx.hold("giant%d" % id, "fish_drag", Vector3(on.x, y, on.y), clampf(_slides * 0.3, 0.1, 0.6))
	_trails = Vector3(on.x, lerpf(was.y, y, 1.0 - exp(-12.0 * dt)), on.y)
	return _trails


func _process(dt: float) -> void:
	super(dt)
	if ends.is_empty():
		return
	if hauled():
		haul(dt)
	else:
		var t := drawn()
		for i in 2:
			ends[i].global_transform = t * _spot(i)
	if not pulling.is_empty():
		_show_pull(dt)


# ---------------------------------------------------------------- the kettle

var _shown := 0.0


## so hard somebody pulls at it now. Under 0: they have let go
func pulls(who: int, much: float) -> void:
	if much < 0.0:
		pulling[who] = 0.0
	else:
		pulling[who] = much


func pulled() -> float:
	return pulling.values().reduce(func(sum: float, x: float) -> float: return sum + x, 0.0)


## the one of them who says when it is off, so that it doesn't come off twice
func leads(who: int) -> bool:
	return pulling.keys().filter(func(o: int) -> bool: return pulling[o] > 0.05 and kitchen.cooks.has(o)).min() == who


## it comes off a little and slips back, again and again
func _show_pull(dt: float) -> void:
	_shown = lerpf(_shown, minf(pulled(), 1.0), 1.0 - exp(-14.0 * dt))
	hood.transform = Transform3D(Basis(Vector3.BACK, 0.05 * sin(_shown * 9.0)), Vector3(0, 0, -FRONT - 0.075 * _shown))


## what a late friend must know
func pack() -> PackedByteArray:
	var out := super()
	var at := out.size()
	out.resize(at + 5)
	for i in 2:
		out.encode_u16(at + i * 2, ends[i].id if i < ends.size() else 65535)
	out.encode_u8(at + 4, 1 if _face > 0.0 else 0)
	return out


func unpack(data: PackedByteArray) -> void:
	super(data)
	var at := data.size() - 5
	if ends.is_empty():
		make_ends([data.decode_u16(at), data.decode_u16(at + 2)])
	_face = 1.0 if data.decode_u8(at + 4) else -1.0
