class_name VrSolid
extends RefCounted
## Your own hands go through everything, for there is no table in your room. This keeps what you see of them out of things: a hand, its forearm and what it
## holds are one solid body that goes after the real hand as far as there is room, slides along what is in the way, and pushes away what is loose and light.
## It only ever gets from one free place to another, so nothing can end up inside anything.

const HANDS := 16                # the layer the two hands meet each other on
const GUARD := 32                # and the one on which things meet them that fall or roll by themselves, see vr/kitchen.gd
const FAR := 0.12                # metres in one go: straight on, nothing is jumped over
const ARC := 0.030               # but while it turns, a thin thing could be: so far its far end may swing in one go,
const FINE := 0.012              # and so far if it is a blade itself
const TRIES := 5                 # so often it slides on in one go
const EASY := 0.30               # kilos: up to this a thing flies ahead of a hand,
const HEAVY := 3.5               # and from this on it doesn't stir
const ROW := 4                   # so many things in a row give way together
const WEDGED := 0.005            # metres: a thing that is deeper in another one than that when it is taken comes out of there first
const PARTING := 0.25            # seconds: so long what one has just let go of isn't touched by that hand again, or it would knock down its own throw
const COVERED := 0.012           # metres: so deep in something that isn't light no fist closes
const PATIENCE := 4000           # microseconds: a headset waits for nobody. After that nothing more is pushed this time, and the hand stops at it
const DEEP := 0.004              # metres: less than this is only a touch
const LOOKS := 0.10              # seconds: so often it looks whether something has come into it while it was still

var number := 0
var at := Transform3D()          # where it has got to
var free: Array[RID] = []        # what it was in when this began: it has to come out of that first
var touched := []                # what it has met this frame: {what, body, by, theirs, n, at, fast}
var sunk := 0.0                  # metres: so deep it is in something after all
var took := 0                    # microseconds, for the test
var _gave: Array[RID] = []       # what it has just let go of,
var _since := 0.0                # and how long ago
var thin := false                # it is a blade
var _hit := false                # it touched something on its last way. The physics is silent about what a shape is in already as long as it doesn't go deeper: so after every touch look
var _looked := 0.0
var _space: PhysicsDirectSpaceState3D
var _mover: RID                  # what is tried out
var _wall: RID                   # what the other hand meets: hand and arm,
var _held: RID                   # and what is in that hand
var _parts := []                 # [shape, place, what], see OWN
var _walls := [[], []]
var _far := 0.2
var _p := PhysicsTestMotionParameters3D.new()
var _r := PhysicsTestMotionResult3D.new()
var _q := PhysicsTestMotionParameters3D.new()
var _s := PhysicsTestMotionResult3D.new()
var _spent := {}                 # how far a thing was pushed this frame already
var _stuck := {}                 # and which way it doesn't go any further
var _dt := 0.011
var _began := 0
var _way := [Transform3D(), Transform3D(), 0.011]      # its last way: from where, to where, in how many seconds

enum {HAND, ARM, THING}


func _init(n: int, world: World3D) -> void:
	number = n
	_space = world.direct_space_state
	_mover = PhysicsServer3D.body_create()
	_wall = PhysicsServer3D.body_create()
	_held = PhysicsServer3D.body_create()
	for b: RID in [_mover, _wall, _held]:
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_space(b, world.space)
		PhysicsServer3D.body_set_collision_mask(b, 0)
	PhysicsServer3D.body_set_collision_layer(_mover, 0)
	PhysicsServer3D.body_set_collision_layer(_wall, HANDS | GUARD)
	PhysicsServer3D.body_set_collision_layer(_held, HANDS)
	_p.max_collisions = 6
	_p.margin = 0.002
	_p.recovery_as_collision = true
	_q.margin = 0.001
	_q.exclude_bodies = [_wall]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		PhysicsServer3D.free_rid(_mover)
		PhysicsServer3D.free_rid(_wall)
		PhysicsServer3D.free_rid(_held)


## what the other hand meets: [hand and arm, what is in the hand]
func walls() -> Array[RID]:
	return [_wall, _held]


## Things that lie about give way to this hand, or it goes in among them, to gather pieces
func gathers(yes: bool) -> void:
	PhysicsServer3D.body_set_collision_layer(_wall, HANDS if yes else HANDS | GUARD)


# ---------------------------------------------------------------- what it is made of

## `parts`: [shape, place, HAND, ARM or THING], first the hand, then the thing. `thing`: what the other hand meets of that, if it is finer
func dress(parts: Array, thing := [], more := []) -> void:
	_far = 0.05
	var own := parts.filter(func(q: Array) -> bool: return q[2] != THING) + more
	var held := thing if thing else parts.filter(func(q: Array) -> bool: return q[2] == THING)
	_put(_mover, _parts, parts)
	_put(_wall, _walls[0], own)
	_put(_held, _walls[1], held)
	_parts = parts
	_walls = [own, held]
	for q: Array in parts:
		_far = maxf(_far, (q[1] as Transform3D).origin.length() + _size(q[0]))


## only what the other hand meets of the thing in this one is another now
func holds(parts: Array) -> void:
	_put(_held, _walls[1], parts)
	_walls[1] = parts


static func _put(body: RID, was: Array, now: Array) -> void:
	var same := was.size() == now.size()
	for i in now.size():
		same = same and was[i][0] == now[i][0]
	if not same:
		PhysicsServer3D.body_clear_shapes(body)
		for q: Array in now:
			PhysicsServer3D.body_add_shape(body, (q[0] as Shape3D).get_rid(), q[1])
		return
	for i in now.size():
		if not (was[i][1] as Transform3D).is_equal_approx(now[i][1]):
			PhysicsServer3D.body_set_shape_transform(body, i, now[i][1])


static func _size(s: Shape3D) -> float:
	if s is SphereShape3D:
		return s.radius
	if s is CapsuleShape3D or s is CylinderShape3D:
		return maxf(s.height * 0.5, s.radius)
	if s is BoxShape3D:
		return s.size.length() * 0.5
	var far := 0.0
	for q: Vector3 in (s as ConvexPolygonShape3D).points:
		far = maxf(far, q.length())
	return far


## it is somewhere else, without having gone there
func jump(to: Transform3D) -> void:
	at = to
	_way = [at, at, 0.011]
	_stand()


## something about it has changed: look how deep it is in things
func touches() -> void:
	_hit = true


func _stand() -> void:
	PhysicsServer3D.body_set_state(_wall, PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	PhysicsServer3D.body_set_state(_held, PhysicsServer3D.BODY_STATE_TRANSFORM, at)


# ---------------------------------------------------------------- going

## goes there as far as there is room. `skip`: bodies that are not in its way. Gives back where it is then
func go(to: Transform3D, skip: Array[RID], dt: float, push := 1.0) -> Transform3D:
	_began = Time.get_ticks_usec()
	_dt = maxf(dt, 0.001)
	touched.clear()
	_spent.clear()
	_stuck.clear()
	PhysicsServer3D.body_set_collision_mask(_mover, 1 | Item.LAYER | HANDS)
	var but := skip.duplicate()
	but.append(_wall)
	but.append(_held)
	but.append_array(free)
	_p.exclude_bodies = but
	var was := at
	_looked += dt
	if _looked > LOOKS:
		_looked = 0.0
		_hit = true
	var deep := _depth(at) if _hit else 0.0
	_hit = deep > 0.0
	var a := at.basis.get_rotation_quaternion()
	var b := to.basis.get_rotation_quaternion()
	var n := clampi(ceili(maxf(a.angle_to(b) * _far / (FINE if thin else ARC), at.origin.distance_to(to.origin) / FAR)), 1, 9)
	for i in n:
		var k := 1.0 / (n - i)
		var q := Transform3D(Basis(at.basis.get_rotation_quaternion().slerp(b, k)), at.origin)
		at = _slide(q, at.origin.lerp(to.origin, k) - at.origin, to, push)
	var now := _depth(at) if _hit else 0.0
	for i in 5:
		if now < DEEP:
			break
		if not _makes_way(push):
			at.origin += _r.get_travel()                          # out of it again, a little more each time
		now = _depth(at)
	sunk = now
	if now > maxf(DEEP, deep):                                  # no room to turn like that: then only going there, and wedged in between two things it stays where it was
		at = was
		if a.angle_to(b) > 0.01:
			at = _slide(was, (to.origin - was.origin).limit_length(FAR), to, push)
			if _depth(at) > maxf(DEEP, deep):
				at = was
		sunk = _depth(at)
	PhysicsServer3D.body_set_collision_mask(_mover, 0)
	_stand()
	_come_free()
	_way = [was, at, _dt]
	took = Time.get_ticks_usec() - _began
	return at


## how deep it is in something here, metres
func _depth(here: Transform3D) -> float:
	_p.from = here
	_p.motion = Vector3.ZERO
	if not PhysicsServer3D.body_test_motion(_mover, _p, _r):
		return 0.0
	var d := 0.0
	for c in _r.get_collision_count():
		d = maxf(d, _r.get_collision_depth(c) - _p.margin)
	return maxf(d, _r.get_travel().length() - _p.margin)


## what is loose and lies on it or against it goes out of it first: a board on a tray that is lifted
func _makes_way(push: float) -> bool:
	var gave := false
	for c in _r.get_collision_count():
		var it := _r.get_collider(c) as Item
		var d := _r.get_collision_depth(c) - _p.margin
		if it and d >= DEEP and _shove(it, -_r.get_collision_normal(c), d, push, Vector3.ZERO):
			gave = true
	return gave


func _slide(q: Transform3D, way: Vector3, to: Transform3D, push: float) -> Transform3D:
	var rest := way
	for i in TRIES:
		_p.from = q
		_p.motion = rest
		var hit := PhysicsServer3D.body_test_motion(_mover, _p, _r)
		_hit = _hit or hit
		q.origin += _r.get_travel()
		if not hit:
			break
		rest = _r.get_remainder()
		var gave := false
		var sides: Array[Vector3] = []
		for c in _r.get_collision_count():
			var normal := _r.get_collision_normal(c)
			var into := -rest.dot(normal)
			var on := _r.get_collision_point(c)
			var what := _r.get_collider(c)
			if normal.y > 0.25 and _parts[_r.get_collision_local_shape(c)][2] == ARM:      # a sleeve on the edge of a table is only lifted: it doesn't take the hand along down that edge
				into = -rest.y
				normal = Vector3.UP
			_note(what, _r.get_collider_rid(c), c, normal, on, q, to)
			if into <= 0.00005:
				continue
			if what is Item and _shove(what, -normal, into, push, _speed(q.affine_inverse() * on)):
				gave = true
			else:
				sides.append(normal)
		if sides.is_empty():
			if gave:
				continue
			break
		for s in sides:
			rest -= s * minf(0.0, rest.dot(s))
		for s in sides:                                           # into a corner: along neither
			if rest.dot(s) < -0.00001:
				rest = rest.project(s.cross(sides[0]).normalized()) if absf(s.dot(sides[0])) < 0.99 else Vector3.ZERO
		if rest.length() < 0.0002:
			break
	return q


func _note(what: Object, body: RID, c: int, normal: Vector3, on: Vector3, q: Transform3D, to: Transform3D) -> void:
	var by: int = _parts[clampi(_r.get_collision_local_shape(c), 0, _parts.size() - 1)][2]
	var own := q.affine_inverse() * on
	var fast := -((to * own) - on).dot(normal) / _dt
	for t: Dictionary in touched:
		if t.body == body and t.by == by:
			t.fast = maxf(t.fast, fast)
			return
	touched.append({what = what, body = body, by = by, theirs = _r.get_collider_shape(c), n = normal, at = on, fast = fast})


## how quick this place of it was a moment ago, metres a second
func _speed(own: Vector3) -> Vector3:
	return ((_way[1] as Transform3D) * own - (_way[0] as Transform3D) * own) / float(_way[2])


## A loose thing makes way, if there is room behind it, and what lies behind it does so first: slices in a row. The heavier, the slower
func _shove(it: Item, way: Vector3, far: float, push: float, speed: Vector3, row := 0) -> bool:
	if it.freeze or not it.mine() or it.mass >= HEAVY or push <= 0.0 or Time.get_ticks_usec() - _began > PATIENCE:
		return false
	var d := way
	if d.y < 0.0:                                              # it stands on something: only sideways
		d.y = 0.0
	if d.length() < 0.35:
		return false
	far /= maxf(0.35, d.length())
	d = d.normalized()
	if d.dot(_stuck.get(it.id, Vector3.ZERO)) > 0.9:
		return false
	var most := lerpf(4.0, 0.25, smoothstep(EASY, HEAVY, it.mass)) * push * _dt - float(_spent.get(it.id, 0.0))
	far = minf(far + 0.0005, most)
	if far < 0.0002:
		return false
	_q.from = it.global_transform
	_q.motion = d * far
	if PhysicsServer3D.body_test_motion(it.get_rid(), _q, _s) and row < ROW:
		var next := _s.get_collider() as Item
		var left := far - _s.get_travel().dot(d)
		if next and left > 0.0002 and _shove(next, d, left, push, speed, row + 1):
			_q.from = it.global_transform
			_q.motion = d * far
			PhysicsServer3D.body_test_motion(it.get_rid(), _q, _s)
	var go_ := _s.get_travel()
	if go_.dot(d) < 0.0002:
		_stuck[it.id] = d
		return false
	_spent[it.id] = float(_spent.get(it.id, 0.0)) + go_.length()
	it.global_transform.origin += go_
	it.force_update_transform()                                # the physics hears of it now and not only after this frame: what comes next meets it where it is
	it.reset_physics_interpolation()
	it.sleeping = false
	it.quiet = 0.0
	var v := minf(float(_spent[it.id]) / _dt, clampf(speed.dot(d) + 0.10, 0.10, 1.6))      # no faster than it came: two halves only make room for the blade between them
	var has := it.linear_velocity.dot(d)
	if has < v:
		it.linear_velocity += d * (v - has)
	return true


# ---------------------------------------------------------------- what it is in from the beginning

## From here on everything counts that it is in right now only once it has come out of it: a carrot between carrots, a handle one has just let go of.
## Only the other hand always counts: `theirs` is what that one holds
func begin(bodies: Array[RID], theirs: RID, racked: bool) -> void:
	for b in free:
		_meets(b, true)
	free.assign(bodies)
	_gave.assign(bodies)
	_since = 0.0
	for i in _parts.size():                                    # what it only lies on goes on counting, and lifts fingers that closed round a board on a table. The rack a knife sticks in (`racked`) doesn't
		PhysicsServer3D.body_set_shape_disabled(_mover, i, _parts[i][2] != THING)
	for i in 5:
		fits(at, free)
		var more := false
		for c in _r.get_collision_count():
			var b := _r.get_collider_rid(c)
			if _r.get_collision_depth(c) > WEDGED and b not in free and (b == theirs or racked or _r.get_collider(c) is Item) and not (_is_hand(b) and b != theirs):
				free.append(b)
				more = true
		if not more:
			break
	for i in _parts.size():
		PhysicsServer3D.body_set_shape_disabled(_mover, i, false)
	for b in free:
		_meets(b, false)
	_hit = true


static func _is_hand(b: RID) -> bool:
	return PhysicsServer3D.body_get_collision_layer(b) & HANDS != 0


func _come_free() -> void:
	_since += _dt
	if free.is_empty():
		return
	var still := _in(1 | Item.LAYER | HANDS)
	for b in free.duplicate():
		if not still.has(b) and (_since > PARTING or b not in _gave):
			free.erase(b)
			_meets(b, true)


## does this loose thing bounce off the hand by itself?
func _meets(b: RID, yes: bool) -> void:
	if yes:
		PhysicsServer3D.body_remove_collision_exception(b, _wall)
	else:
		PhysicsServer3D.body_add_collision_exception(b, _wall)


## the bodies it is in right now
func _in(mask: int) -> Dictionary:
	var out := {}
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = mask
	q.exclude = [_wall, _held]
	for s: Array in _parts:
		q.shape = s[0]
		q.transform = at * (s[1] as Transform3D)
		for hit: Dictionary in _space.intersect_shape(q, 24):
			out[hit.rid] = true
	return out


## would the hand itself be in something there that doesn't just roll away, or in the other hand? Knives in their rack stand close together: they don't count
func covered(here: Transform3D, skip: Array[RID]) -> bool:
	for i in _parts.size():
		PhysicsServer3D.body_set_shape_disabled(_mover, i, _parts[i][2] != HAND)
	fits(here, skip + free)
	for i in _parts.size():
		PhysicsServer3D.body_set_shape_disabled(_mover, i, false)
	for c in _r.get_collision_count():
		var it := _r.get_collider(c) as Item
		if _r.get_collision_depth(c) > COVERED and (it.mass > EASY and not it.shelved if it else _is_hand(_r.get_collider_rid(c))):
			return true
	return false


var deepest := ""

## for the test: how deep it is in something right now
func deep_here(skip: Array[RID]) -> float:
	fits(at, skip + free)
	var d := 0.0
	for c in _r.get_collision_count():
		if _r.get_collision_depth(c) - _p.margin > d:
			d = _r.get_collision_depth(c) - _p.margin
			var o := _r.get_collider(c)
			deepest = "%s with its %s" % [o.name if o else "the other hand", ["hand", "arm", "thing"][_parts[_r.get_collision_local_shape(c)][2]]]
	return d


## is there room for it?
func fits(here: Transform3D, skip: Array[RID]) -> bool:
	PhysicsServer3D.body_set_collision_mask(_mover, 1 | Item.LAYER | HANDS)
	var but := skip.duplicate()
	but.append(_wall)
	but.append(_held)
	_p.exclude_bodies = but
	var d := _depth(here)
	PhysicsServer3D.body_set_collision_mask(_mover, 0)
	return d < DEEP
