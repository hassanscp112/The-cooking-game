class_name Villager
extends Traveler
## Somebody who lives in the village. Everything a traveler's body can do, but with a place of its own, something to do there all day long, and
## things in its hands. The shopkeepers are in keeper.gd, the others in knitter.gd, raker.gd, carrier.gd and chase.gd.
##
## Every device plays them for itself. What they do depends only on the hour of the day, so friends see (nearly) the same.

const HIDES := 46.0                        # metres from the eyes: not drawn, and not moved
const CALMER := 13.0                       # from here on they move in every other picture
const GREETS := 3.4                        # so near a cook is looked at
const HANDLE := 0.070                      # what it holds lies so far from the wrist,
const DEEP := 0.022                        # and so far in the palm

enum {PUT = -1, RIGHT, LEFT, HEAD, CHEST}   # where a thing is: put down, in a hand, on its head, before its chest

static var everybody: Array[Villager] = []   # who is there, keepers too
var kitchen: Kitchen                       # may be missing: then nobody comes and nothing drips
var home := Vector3.ZERO                   # where it belongs, on the ground
var home_yaw := 0.0
var things := {}                           # name -> {node, on, at}
var arms_go := 0.0                         # its elbows go out so much, 0..1
var beat := 0.0                            # goes on with the time; what its hands repeat hangs on it
var _hold: Array[Transform3D] = []         # how a thing lies in each hand, seen from the wrist
var _greeted := 0.0
var _far := false
var _near := true                            # somebody could see it from where they stand


func dress(figure: Skeleton3D, kind_: String) -> void:
	super(figure, kind_)
	top_level = true
	for s in 2:
		var d: Dictionary = puppet._side[s]
		var along: Vector3 = d.along
		var thumb: Vector3 = (d.curl as Vector3) * Puppet.SIGN[s]
		var palm := (d.curl as Vector3).cross(along)
		_hold.append(Transform3D(Basis(thumb.cross(-along), thumb, -along), (along * HANDLE + palm * DEEP) * puppet.small))
	state = "living"


## here it lives, looking along `yaw`
func lives_at(place: Vector3, facing: float) -> void:
	home = place
	home_yaw = facing
	stand_at(place, facing)


## out in the open one sees further than in the forest
static func sight() -> float:
	return HIDES * (1.0 + Night.open)


func _enter_tree() -> void:
	everybody.append(self)


func _exit_tree() -> void:
	everybody.erase(self)


func _process(dt: float) -> void:
	if puppet == null:
		return
	var eyes := get_viewport().get_camera_3d()
	var off := eyes.global_position.distance_to(global_position) if eyes else 0.0
	_near = off < sight()
	visible = _near and not _hides()
	_far = off > CALMER
	if not visible:
		return
	beat += dt
	super(dt)
	_carry_things()


## at home behind its door: not drawn, and not moved either
func _hides() -> bool:
	return false


func _spares() -> bool:
	return super() or _far and _since < 0.08 and (Engine.get_process_frames() + number) % 2 == 0


func _move_bowl(dt: float) -> void:
	super(dt)
	if arms_go > 0.0:
		for s in 2:
			puppet.elbow[s] = puppet.elbow[s].lerp(Vector3(Puppet.SIGN[s] * 1.05, -0.45, 0.10), arms_go)


# ------------------------------------------------------------ what it holds

## from now on this is in its hand, on its head ..., see above. `at`: how it sits there, seen from there; put down: in the world
func has(name_: String, node: Node3D, on: int, at := Transform3D()) -> Node3D:
	if things.has(name_) and things[name_].node != node:
		things[name_].node.queue_free()
	if node.get_parent() == null:
		add_child(node)
		node.top_level = true
	things[name_] = {node = node, on = on, at = at}
	return node


## it goes from one place to another: from the hand onto the head, or down on a table
func puts(name_: String, on: int, at := Transform3D()) -> void:
	things[name_].on = on
	things[name_].at = at


func pockets(name_: String, away: bool) -> void:
	things[name_].node.visible = not away


func _carry_things() -> void:
	for w: Dictionary in things.values():
		if w.on == RIGHT or w.on == LEFT:
			w.node.global_transform = global_transform * wrist(w.on) * _hold[w.on] * (w.at as Transform3D)
		elif w.on != PUT:
			w.node.global_transform = global_transform * Transform3D(puppet.turn[puppet.at["head" if w.on == HEAD else "chest"]], puppet.joint("head" if w.on == HEAD else "chest")) * (w.at as Transform3D)
		else:
			w.node.global_transform = w.at


## where a hand is right now, in its own space
func wrist(s: int) -> Transform3D:
	var i: int = puppet.at["hand_" + Puppet.SIDES[s]]
	return Transform3D(puppet.turn[i], puppet.place[i])


## the hand for a thing that shall be at `t`
func fist(s: int, t: Transform3D) -> Transform3D:
	return t * _hold[s].affine_inverse()


## a thing whose thumb end points `up` and whose knuckle side looks to `front`
static func lying(at: Vector3, up: Vector3, front: Vector3) -> Transform3D:
	var y := up.normalized()
	var z := -(front - y * front.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)


## a place seen from its chest, which goes along when it bends and turns
func by_chest(p: Vector3) -> Vector3:
	return puppet.joint("chest") + puppet.turn[puppet.at.chest] * p


## the same for a thing in front of the chest
func at_chest(p: Vector3, up: Vector3, front: Vector3) -> Transform3D:
	var b := puppet.turn[puppet.at.chest]
	return lying(by_chest(p), b * up, b * front)


## a place in the world, in its own space
func mine(p: Vector3) -> Vector3:
	return global_transform.affine_inverse() * p


## a flat hand on top of something `high` above the ground, `x` to its right, `z` in front
func flat(s: int, x: float, high: float, z: float) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	return grip(s, Vector3(x, high + 0.034, -z), Vector3(-k * 0.35, -0.22, -1), Vector3(0, -1, 0.1))


func hangs(s: int, secs := 0.6) -> void:
	hands[s].go(hang.bind(s), secs)


# ------------------------------------------------------------ small movements on top of all others

## a nod: the head gets a push and swings back by itself
func nod(much := 1.0) -> void:
	(_head as Soft).speed += Vector3(-3.4 * much, 0, 0)


func hiccup(much := 1.0) -> void:
	(_shrug as Soft).speed += Vector2(0.55, 0.55) * much
	(_head as Soft).speed += Vector3(1.6 * much, 0, 0)


# ------------------------------------------------------------ who is near

## the nearest cook's eyes, not farther than `far`; null: nobody
func cook_near(far := GREETS) -> Variant:
	var best: Variant = null
	if kitchen:
		for c: Cook in kitchen.cooks.values():
			var d := c.head.distance_to(global_position + Vector3(0, 1.4, 0))
			if d < far:
				far = d
				best = c.head
	return best


## seconds of the game's clock since the first morning: the same on every device
static func clock() -> float:
	var secs := 0.0
	var h := fposmod(Day.hour - Day.PARTS.morning[0], 24.0)
	var whole := 0.0
	for p: Array in Day.PARTS.values():
		var began := fposmod(p[0] - Day.PARTS.morning[0], 24.0)
		if h >= began:
			secs = whole + (h - began) / Day.pace_at(p[0])
		whole += p[1] * 60.0
	return secs + (Day.number - 1) * whole


## which round of so many seconds it is now, and how far it is, 0..1
static func round_of(long: float, shift := 0.0) -> Vector2:
	var t := clock() / long + shift
	return Vector2(floorf(t), t - floorf(t))


## a few drops out of something it holds
func drips(at: Vector3, v: Vector3, size := 0.004) -> void:
	var l: Node = kitchen.get_node_or_null("Liquids") if kitchen else null
	if l:
		l.drops.drop(at, v, size, WATER)


const WATER := Color(0.42, 0.52, 0.55)
