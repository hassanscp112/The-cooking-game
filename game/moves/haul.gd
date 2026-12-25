class_name Haul
extends Item
## What both hands hold of a station that is carried: nobody sees it, and its place is the station's place, zero on the ground (see moves.gd). Being a
## thing, it is held, shown to friends and let go like any other, and what stands on the station travels as its cargo.
## The station comes round before its cook, square to them, a hand's width over the ground, and slides along whatever is in its way.

const BEFORE := 0.36             # so far from the cook's middle to its nearest edge, metres
const UP := 0.075                # so high it is lifted
const WHILE := 0.35              # seconds until it is up and has come round
const APART := 0.27              # each hand so far from the middle
const LOOK := 0.12               # so often it is looked whether it may stand here, seconds

var station := ""
var moves: Moves
var letting := 0.0               # 0..1 how far it is let down again
var fits := ""                   # "" it may stand here, or why not
var spin := 0.0                  # radians its cook turns it now, from the wheel or a second finger
var _dir := 0.0                  # the way its cook looks, a little later
var _turn := 0.0                 # how it is turned, seen from its cook: a quarter turn or whatever they made of it
var _turned := 0.0               # and how far on its way there
var _far := 0.0                  # its middle from its cook, ahead,
var _side := 0.0                 # and to their right: it comes to the middle
var _t := 0.0
var _look := 0.0
var _seen := Transform3D()
var _carried := false
var _down := Transform3D()       # where it was set down
var _said := false               # somebody said so
var _tables := []
var _blocks := []
var _mark: Mark


func _dress() -> void:
	card = Cards.all[kind]
	skin = MeshInstance3D.new()
	add_child(skin)


func one_of_many() -> bool:
	return false


func _dozes() -> bool:
	return true


func cook() -> Cook:
	return holders[0].cook if holders else null


## what goes along on it, see Kitchen.riders()
func load_up() -> Array[Item]:
	return moves.loose(station)


# ---------------------------------------------------------------- taken and let go, on every device

## it is about to be taken: from now on it is where its station is
func ready_for(c: Cook) -> void:
	global_transform = moves.stands(station)
	_goal = global_transform
	reset_physics_interpolation()
	var inv := Transform3D(Basis(Vector3.UP, c.yaw), Vector3(c.place.x, 0, c.place.y)).affine_inverse()
	var from := inv * global_transform
	_dir = c.yaw
	_turned = from.basis.get_euler().y
	_turn = snappedf(_turned, PI / 2)
	_far = -from.origin.z
	_side = from.origin.x


## where a hand holds it: at the edge that is nearest to its cook
func grip_of(c: Cook, side: float) -> Transform3D:
	var f := Basis(Vector3.UP, c.yaw)
	var at := Vector3(c.place.x, 0, c.place.y) + f * Vector3(side * APART, 0, -BEFORE - 0.02)
	at.y = c.stride.feet + float(Moves.ALL[station].holds)
	var h := Grips.round_it(at, f.x, 0.022, (c.shoulder(side) + f * Vector3(side * 0.10, -0.10, 0.10) - at).normalized(), side)
	return _wanted(c).affine_inverse() * h


func settle() -> void:
	var led := not holders.is_empty()
	shelved = not led
	if led and not _carried:
		_carried = true
		_said = false
		letting = 0.0
		_t = 0.0
		_look = 0.0
		fits = "wait"
		if not mine():
			global_transform = moves.stands(station)
			_goal = global_transform
		moves.lift(station)
		if mine() and is_instance_valid(cook()) and cook().local:
			_mark = Mark.new()
			_mark.hull = moves.up[station].hull
			kitchen.add_child(_mark)
		Sfx.play("wood_knock", global_position + Vector3.UP * 0.4, 0.6, 0.6)
	elif not led and _carried:
		_carried = false
		if _mark:
			_mark.queue_free()
			_mark = null
		moves.put(station, _down if _said else moves.up[station].base)      # let go without a word, its cook has left the game: back it goes
		_lands()
	super()


## it is set down for good. Whoever carries it says so before they let go
func lands(to: Transform3D) -> void:
	_down = to
	_said = true


func _lands() -> void:
	Sfx.play("wood_knock", global_position + Vector3.UP * 0.2, 1.0, 0.45)
	if kitchen.my_cook() and kitchen.my_cook().place.distance_to(Vector2(global_position.x, global_position.z)) < 2.0:
		Sfx.buzz(40)


# ---------------------------------------------------------------- carried

func wanted() -> Transform3D:
	return global_transform


## where it would be before its cook if nothing were in its way
func _wanted(c: Cook) -> Transform3D:
	var f := Transform3D(Basis(Vector3.UP, _dir), Vector3(c.place.x, 0, c.place.y))
	return f * Transform3D(Basis(Vector3.UP, _turned), Vector3(_side, 0, -_far))


## how far it reaches from its zero towards its cook when it is turned like this
func _deep() -> float:
	var most := 0.0
	for e in moves.up[station].hull as PackedVector2Array:
		most = maxf(most, (Basis(Vector3.UP, _turned) * Vector3(e.x, 0, e.y)).z)
	return most


## and where its middle is then, to the right
func _aside() -> float:
	var a := INF
	var b := -INF
	for e in moves.up[station].hull as PackedVector2Array:
		var x := (Basis(Vector3.UP, _turned) * Vector3(e.x, 0, e.y)).x
		a = minf(a, x)
		b = maxf(b, x)
	return (a + b) * 0.5


## one drawn frame in your own hands
func follow(dt: float) -> void:
	var c := cook()
	if c == null or dt <= 0.0 or not moves.up.has(station):
		return
	dt = minf(dt, 0.05)
	_t += dt
	var soon := 1.0 - exp(-9.0 * dt)
	_turn += spin
	spin = 0.0
	_turned = lerp_angle(_turned, _turn, soon)
	_far = lerpf(_far, BEFORE + _deep(), soon)
	_side = lerpf(_side, -_aside(), soon)
	_dir = wrapf(_dir + clampf(wrapf(c.yaw - _dir, -PI, PI) * (1.0 - exp(-14.0 * dt)), -4.0 * dt, 4.0 * dt), -PI, PI)      # heavy: it comes round after you
	var to := _wanted(c)
	_give_way(c, to, dt)
	to = _wanted(c)
	to.origin.y = UP * smoothstep(0.0, WHILE, _t) * (1.0 - letting) + 0.006 * sin(_t * 7.0) * clampf(c.stride.v.length() * 0.4, 0.0, 1.0)
	global_transform = to
	moves.pose(station, to)
	for o in cargo:
		o.global_transform = (to * o.seat).orthonormalized()
	for h in c.hands:
		if h.held == self:
			h.aim = to * h.grip
	_looks(to, dt)


## something is in its way: it slides along, and its cook with it
func _give_way(c: Cook, to: Transform3D, dt: float) -> void:
	var mid := Vector2(to.origin.x, to.origin.z)
	_look -= dt
	if _look <= 0.0 or _tables.is_empty():
		_tables = moves.near_tables(mid, station)
		_blocks = moves.near_blocks(mid)
	var shift := Vector2.ZERO
	for i in 4:
		var most := Vector2.ZERO
		for e in moves.up[station].edge as PackedVector2Array:
			var p3 := to * Vector3(e.x, 0, e.y)
			var p := Vector2(p3.x, p3.z) + shift
			var out := moves.out_of(p, _tables, _blocks) - p
			if out.length_squared() > most.length_squared():
				most = out
		if most.length() < 0.004:
			break
		shift += most
	if shift.length() < 0.004:
		return
	shift = shift.limit_length(maxf(6.0 * dt, 0.01))
	c.place = kitchen.room_for(c.place, c.place + shift, c.stride.feet, true)
	var n := shift.normalized()
	c.stride.v -= n * minf(0.0, c.stride.v.dot(n))


func _looks(to: Transform3D, dt: float) -> void:
	if _look <= 0.0:
		_look = LOOK
		var on := on_ground(to)
		if not on.is_equal_approx(_seen):
			_seen = on
			fits = moves.may_stand(station, on)
	if _mark:
		_mark.shows(on_ground(to), fits == "", dt)


## Where it would stand. Close to where it was in the beginning it goes right back there
func on_ground(to: Transform3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, to.basis.get_euler().y), Vector3(to.origin.x, 0, to.origin.z))


## a friend carries it
func _physics_process(dt: float) -> void:
	if not _carried:
		return
	super(dt)
	if not mine():
		moves.pose(station, _down if _said else global_transform)


func hear(at: Transform3D, v: Vector3) -> void:
	if _carried:
		super(at, v)
