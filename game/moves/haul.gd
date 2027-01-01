class_name Haul
extends Item
## What both hands hold of a station that is carried: nobody sees it, and its place is the station's place, zero on the ground (see moves.gd). Being a
## thing, it is held, shown to friends and let go like any other, and what stands on the station travels as its cargo.
## The station comes round before its cook, square to them, a hand's width over the ground, and slides along whatever is in its way.

const HANDS := 0.25              # radians it turns before the hands take hold a bit further on
const BEFORE := 0.36             # so far from the cook's middle to its nearest edge, metres
const UP := 0.075                # so high it is lifted
const WHILE := 0.35              # seconds until it is up and has come round
const APART := 0.27              # each hand so far from the middle
const OFF := 0.045               # the middle of a fist from the wood
const LAGS := 0.6                # so far it stays behind when its end hits something while you turn, radians
const LOOK := 0.12               # so often it is looked whether it may stand here, seconds

var station := ""
var moves: Moves
var letting := 0.0               # 0..1 how far it is let down again
var fits := ""                   # "" it may stand here, or why not
var spin := 0.0                  # radians its cook turns it now, from the wheel or a second finger
var _dir := 0.0                  # the way its cook looks, a little later
var _turn := 0.0                 # how it is turned, seen from its cook: a quarter turn or whatever they made of it
var _rim := PackedVector2Array() # its outline, seen from it
var _gripped := 0.0              # and how it was when the hands took hold
var _still := 0.0                # seconds since the last turn
var _grip_t := 0.0               # seconds since they took hold somewhere else
var _turned := 0.0               # and how far on its way there
var _far := 0.0                  # its middle from its cook, ahead,
var _side := 0.0                 # and to their right: it comes to the middle
var _t := 0.0
var _look := 0.0
var _seen := Transform3D()
var _whole := false              # that was the whole look, not only the quick one
var _carried := false
var _down := Transform3D()       # where it was set down
var _said := false               # somebody said so
var _stood := {}                 # Item -> its place on the station, of what has just been cargo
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


## not here, or not like this
func no() -> void:
	if _mark:
		_mark.no()
	Sfx.play("wood_knock", global_position + Vector3.UP * 0.5, 0.35, 1.3)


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
	_rim = moves.hull_of(station)
	_gripped = _turn
	_far = -from.origin.z
	_side = from.origin.x


## Where a hand holds it, seen from it: at the edge that looks to its cook once it has come round. A ray looks for the wood there
func grip_of(c: Cook, side: float, turned := INF) -> Transform3D:
	turned = _turn if turned == INF else turned
	var e := Transform3D(Basis(Vector3.UP, turned), Vector3(-_aside(turned), UP, -BEFORE - _deep(turned)))      # its place, seen from its cook
	var to_it := e.affine_inverse()
	var world := global_transform * to_it
	var space := kitchen.get_world_3d().direct_space_state
	var high: float = Moves.ALL[station].holds + UP
	var apart: float = Moves.ALL[station].get("apart", APART)
	var at := Vector3(side * apart, high, -BEFORE)
	var best := INF
	for lower: float in [0.0, 0.05, 0.10, 0.16, 0.24, 0.32]:
		var from := Vector3(side * apart, high - lower, 0.05)
		var q := PhysicsRayQueryParameters3D.create(world * from, world * (from + Vector3.FORWARD * (BEFORE + 0.55)), 1 | Item.LAYER)
		var hit := space.intersect_ray(q)
		if hit and (hit.collider is StaticBody3D or hit.collider.card.has("hangs")) and moves.which(Vector2(hit.position.x, hit.position.z), Moves.NEAR, station) == station:
			var p: Vector3 = world.affine_inverse() * hit.position
			if -p.z + lower * 0.5 < best:
				best = -p.z + lower * 0.5
				at = p
	at.z += OFF
	var inv := Transform3D(Basis(Vector3.UP, c.yaw), Vector3(c.place.x, 0, c.place.y)).affine_inverse()
	return to_it * Grips.round_it(at, Vector3.RIGHT, 0.022, (inv * c.shoulder(side) + Vector3(side * 0.10, -0.10, 0.10) - at).normalized(), side)


func settle() -> void:
	var led := not holders.is_empty()
	shelved = not led
	if led and not _carried:
		_carried = true
		_said = false
		_stood.clear()
		letting = 0.0
		_t = 0.0
		_look = 0.0
		fits = "wait"
		if not mine():
			global_transform = _is_at()
			_goal = global_transform
		_up()
		if mine() and is_instance_valid(cook()) and cook().local:
			_mark = _line()
			_mark.hull = _hull()
			kitchen.add_child(_mark)
		Sfx.play("wood_knock", global_position + Vector3.UP * 0.4, 0.6, 0.6)
	elif not led and _carried:
		_carried = false
		if _mark:
			_mark.queue_free()
			_mark = null
		_down_now(_down if _said else _was())                # let go without a word, its cook has left the game: back it goes
		_lands()
	super()


# what a piece on the cart's table does otherwise, see shift.gd

func _up() -> void:
	moves.lift(station)


func _down_now(to: Transform3D) -> void:
	moves.put(station, to, _stood)


## where it stood before
func _was() -> Transform3D:
	return moves.up[station].base


func _is_at() -> Transform3D:
	return moves.stands(station)


func _line() -> Mark:
	return Mark.new()


func _hull() -> PackedVector2Array:
	return moves.up[station].hull


func _has_room(on: Transform3D) -> String:
	return moves.has_room(station, on)


func _set_now(to: Transform3D) -> void:
	moves.pose(station, to)


## Let go: what stood on it stands on it, wherever the station goes now
func empty_out() -> void:
	for o in cargo:
		_stood[o] = o.seat
	super()


## the same with a friend's: when their cook leaves the game nobody else says where it all stands
func unload() -> void:
	for o in train:
		_stood[o] = o.seat
	super()


## the press that sets it down: how long to wait until it goes down
func goes_down() -> float:
	return 0.0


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
func _deep(turned: float) -> float:
	var most := 0.0
	for e in _rim:
		most = maxf(most, (Basis(Vector3.UP, turned) * Vector3(e.x, 0, e.y)).z)
	return most


## and where its middle is then, to the right
func _aside(turned: float) -> float:
	var a := INF
	var b := -INF
	for e in _rim:
		var x := (Basis(Vector3.UP, turned) * Vector3(e.x, 0, e.y)).x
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
	if spin != 0.0:
		_turn += spin
		spin = 0.0
		_still = 0.0
	_still += dt
	_grip_t += dt
	if _grip_t > 0.08 and (absf(_turned - _gripped) > HANDS or _still > 0.22 and absf(_turn - _gripped) > 0.12):      # the hands go along its edge while it turns
		_grip_t = 0.0
		_gripped = _turned + clampf(_turn - _turned, -HANDS, HANDS)
		for h in c.hands:
			if h.held == self:
				kitchen.shift(h, grip_of(c, h.side, _gripped), 0.10)
	_turned = lerp_angle(_turned, _turn, soon * smoothstep(0.0, 0.30, _t))
	var comes := soon * smoothstep(0.0, 0.30, _t)            # it starts softly, or it would come into the hands that have only just closed
	_far = lerpf(_far, BEFORE + _deep(_turned), comes)
	_side = lerpf(_side, -_aside(_turned), comes)
	var was := _dir
	var off := wrapf(c.yaw - _dir, -PI, PI)
	_dir = wrapf(_dir + clampf(off * (1.0 - exp(-14.0 * dt)), -4.0 * dt, 4.0 * dt), -PI, PI)      # heavy: it comes round after you
	var to := _wanted(c)
	_near_by(to, dt)
	if absf(off) < LAGS and _pushed(to).length() > 0.004 and c.stride.v.length() < 0.3:      # you only look round and its end hits something: there it stays
		_dir = was
		to = _wanted(c)
	_give_way(c, to, dt)
	to = _wanted(c)
	to.origin.y = UP * smoothstep(0.0, WHILE, _t) * (1.0 - letting) + 0.006 * sin(_t * 7.0) * clampf(c.stride.v.length() * 0.4, 0.0, 1.0)
	global_transform = to
	moves.pose(station, to)
	for o in cargo:
		o.global_transform = (to * o.seat).orthonormalized()
		_carried_too(o)
	for h in c.hands:
		if h.held == self:
			h.aim = to * h.grip
	_looks(to, dt)


func _near_by(to: Transform3D, dt: float) -> void:
	var mid := Vector2(to.origin.x, to.origin.z)
	_look -= dt
	if _look <= 0.0 or _tables.is_empty():
		_tables = moves.near_tables(mid, station)
		_blocks = moves.near_blocks(mid)


## how far it has to go from there so that nothing is in its way
func _pushed(to: Transform3D) -> Vector2:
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
	return shift


## what lies in a pan on it doesn't slide
func _carried_too(o: Item) -> void:
	for p in kitchen.who("carried"):
		p.carried(o)


## something is in its way: it slides along, and its cook with it
func _give_way(c: Cook, to: Transform3D, dt: float) -> void:
	var shift := _pushed(to)
	if shift.length() < 0.004:
		return
	shift = shift.limit_length(maxf(6.0 * dt * smoothstep(0.0, 0.5, _t), 0.004))      # what leans on a tree comes away from it softly
	c.place = kitchen.room_for(c.place, c.place + shift, c.stride.feet, true)
	var n := shift.normalized()
	c.stride.v -= n * minf(0.0, c.stride.v.dot(n))


func _looks(to: Transform3D, dt: float) -> void:
	if _look <= 0.0:
		_look = LOOK
		var on := on_ground(to)
		if on.origin.distance_to(_seen.origin) > 0.004 or on.basis.x.distance_to(_seen.basis.x) > 0.004:
			_seen = on
			_whole = false
			fits = _has_room(on)
		elif not _whole and fits in ["", "wait"]:            # it holds still: now the long look, whether it shuts anybody off
			look_now()
	if _mark:
		_mark.shows(on_ground(to), fits == "", dt)


## may it really stand right here?
func look_now() -> void:
	_whole = true
	_seen = on_ground(global_transform)
	fits = moves.may_stand(station, _seen)


## Where it would stand. Close to where it was in the beginning it goes right back there
func on_ground(to: Transform3D) -> Transform3D:
	var on := Transform3D(Basis(Vector3.UP, to.basis.get_euler().y), Vector3(to.origin.x, 0, to.origin.z))
	var first := Moves.first(station)
	return first if on.origin.distance_to(first.origin) < 0.22 and absf(wrapf(on.basis.get_euler().y - first.basis.get_euler().y, -PI, PI)) < 0.22 else on


## a friend carries it
func _physics_process(dt: float) -> void:
	if not _carried:
		return
	super(dt)
	if not mine():
		_set_now(_down if _said else global_transform)


func hear(at: Transform3D, v: Vector3) -> void:
	if _carried:
		super(at, v)
