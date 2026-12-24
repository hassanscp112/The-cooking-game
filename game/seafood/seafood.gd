class_name Seafood
extends Node3D
## Fish and shrimp: what the fire does to them, the stakes beside the camp fire, and what the players tell each other about it.
## A piece of the kitchen, see PARTS in core/kitchen.gd.
##
## Playing together: whoever opens, presses, turns or seasons a fish tells the others what they did. Everybody counts out the cooking
## alike, and every few seconds the host sends each fish that is at a fire as it really is.

const TICK := 0.25                           # so often the fire is asked, seconds
const TRUTH := 4.0                           # and so often the host tells how every hot fish is
const TELL := 0.08

## Three places beside the camp fire, at the cook's left. Degrees round the fire, 0 is towards the cart. Two stakes each
const PLACES: Array[float] = [70.0, 99.0, 128.0]
const NEAR := 0.74                           # how close to the middle of the fire it can stand, and how far away, metres
const FAR := 1.24
const STAND := 0.98
const TALL := 0.37                           # how high the middle of the fish is
const LEAN := 0.16                           # it leans back a little, radians

var kitchen: Kitchen
var stands: Array[Stand] = []
var _t := 0.0
var _truth := 0.0
var _told := {}                              # when I last told about what: a name -> seconds


## one pair of stakes and what is on it
class Stand:
	var angle := 0.0
	var fish: Carp                           # or null
	var id := -1                             # its number
	var far := STAND                         # metres from the middle of the fire
	var turn := 0.0                          # how it is turned, radians: 0 its tail to the right as the fire sees it, PI upside down
	var shown_far := STAND
	var shown_turn := 0.0

	func out() -> Vector3:
		return Vector3(sin(angle), 0, -cos(angle))

	## where the fish is. Its inside looks at the fire
	func place(r: float, about: float) -> Transform3D:
		var o := out()
		var y := (-o * cos(LEAN) + Vector3.UP * sin(LEAN)).normalized()
		var z := Vector3.UP.cross(y).normalized().rotated(y, about)
		var p := Clearing.FIRE + o * r
		p.y = Clearing.high(Vector2(p.x, p.z)) + TALL
		var b := Basis(y.cross(z), y, z)
		return Transform3D(b, p + b.z * 0.045)            # its weight is in front of its middle


func _ready() -> void:
	for a in PLACES:
		var s := Stand.new()
		s.angle = deg_to_rad(a)
		stands.append(s)


func _process(dt: float) -> void:
	for s in stands:
		_keep(s, dt)
	_t += dt
	if _t >= TICK:
		_warm(_t)
		_t = 0.0
	_truth += dt
	if _truth > TRUTH and kitchen.host():
		_truth = 0.0
		if _friends():
			for it in kitchen.items:
				if it is Carp and it.opened() and it.hot > 0.05:
					_say_fish.rpc(it.id, it.pack())


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _carp(id: int) -> Carp:
	return kitchen.thing(id) as Carp


## true if this may be told again: not more often than TELL
func _again(what: String) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_told.get(what, -9.0)) < TELL:
		return false
	_told[what] = now
	return true


# ------------------------------------------------------------ opening and pressing

func open_to(c: Carp, much: float) -> void:
	c.open_to(much)
	if _friends() and _again("slit"):
		_say_slit.rpc(c.id, much)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_slit(id: int, much: float) -> void:
	if _carp(id) and not _carp(id).opened():
		_carp(id).open_to(clampf(much, 0.0, Carp.OPEN))


func press_to(c: Carp, much: float, surely := false) -> void:
	c.pressed = clampf(maxf(c.pressed, much), 0.0, 1.0)
	if not _friends():
		return
	if surely:
		_say_pressed.rpc(c.id, c.pressed)
	elif _again("press"):
		_say_press.rpc(c.id, c.pressed)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_press(id: int, much: float) -> void:
	if _carp(id):
		_carp(id).pressed = clampf(maxf(_carp(id).pressed, much), 0.0, 1.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_pressed(id: int, much: float) -> void:
	_say_press(id, much)


# ------------------------------------------------------------ on the stakes

## the free stakes nearest to a place on the ground, or null
func free_stand(p: Vector3, reach := 0.55) -> Stand:
	var best: Stand = null
	for s in stands:
		if s.fish == null:
			var q := Clearing.FIRE + s.out() * clampf(Vector2(p.x - Clearing.FIRE.x, p.z - Clearing.FIRE.z).length(), NEAR, FAR)
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < reach:
				reach = d
				best = s
	return best


func stand_of(c: Item) -> Stand:
	for s in stands:
		if s.fish == c and c != null:
			return s
	return null


## it slides onto its stakes
func put_on(c: Carp, s: Stand, far: float, turn: float) -> void:
	_put_on(c, s, far, turn)
	if _friends():
		_say_on.rpc(stands.find(s), c.id, far, turn)


func _put_on(c: Carp, s: Stand, far: float, turn: float) -> void:
	s.fish = c
	s.id = c.id
	s.far = clampf(far, NEAR, FAR)
	s.turn = turn
	s.shown_far = s.far
	s.shown_turn = turn
	c.shelve(true)
	_keep(s, 0.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_on(n: int, id: int, far: float, turn: float) -> void:
	if n < 0 or n >= stands.size() or _carp(id) == null or not is_finite(far + turn):
		return
	_on_later(n, id, far, turn)


## the news that it was let go of may come a moment later than this
func _on_later(n: int, id: int, far: float, turn: float) -> void:
	for i in 40:
		var c := _carp(id)
		if c == null:
			return
		if c.holders.is_empty():
			_put_on(c, stands[n], far, turn)
			return
		await get_tree().process_frame


## closer, farther, or turned about
func tend(s: Stand, far: float, turn: float, surely := false) -> void:
	s.far = clampf(far, NEAR, FAR)
	s.turn = turn
	if not _friends():
		return
	if surely:
		_say_tended.rpc(stands.find(s), s.far, s.turn)
	elif _again("tend"):
		_say_tend.rpc(stands.find(s), s.far, s.turn)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_tend(n: int, far: float, turn: float) -> void:
	if n >= 0 and n < stands.size() and is_finite(far + turn):
		stands[n].far = clampf(far, NEAR, FAR)
		stands[n].turn = turn


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_tended(n: int, far: float, turn: float) -> void:
	_say_tend(n, far, turn)


func _keep(s: Stand, dt: float) -> void:
	if s.fish == null:
		return
	if not is_instance_valid(s.fish) or not s.fish.shelved or kitchen.thing(s.id) != s.fish:      # somebody took it
		s.fish = null
		s.id = -1
		return
	var k := 1.0 - exp(-14.0 * dt)
	var far := lerpf(s.shown_far, s.far, k)
	var turn := lerpf(s.shown_turn, s.turn, k)
	if dt > 0.0 and absf(far - s.shown_far) < 0.00002 and absf(turn - s.shown_turn) < 0.0001:
		return
	s.shown_far = far
	s.shown_turn = turn
	s.fish.global_transform = s.place(far, turn)
	s.fish.reset_physics_interpolation()
	s.fish.down = _down(s.fish)


## which way fat runs over its inside, on its picture: u along the fish, v across
func _down(c: Carp) -> Vector2:
	var d := c.global_basis.inverse() * Vector3.DOWN
	var v := Vector2(d.z, d.x)
	return v.normalized() if v.length() > 0.05 else Vector2(0, 1)


# ------------------------------------------------------------ the fire

func _warm(dt: float) -> void:
	for it in kitchen.items:
		if it is Carp and (it.opened()):
			var p: Vector3 = it.global_position
			var up: Vector3 = it.global_basis.y
			if maxf(Heat.at(kitchen, p, up), Heat.at(kitchen, p, -up)) > 0.02:
				it.cook(dt, func(q: Vector3, way: Vector3) -> float: return Heat.at(kitchen, q, way))
				it.down = _down(it)
			elif it.hot > 0.0:
				it.hot = move_toward(it.hot, 0.0, dt * 0.3)


@rpc("authority", "reliable", "call_remote", 4)
func _say_fish(id: int, data: PackedByteArray) -> void:
	if _carp(id):
		_carp(id).unpack(data)


# ------------------------------------------------------------ seasoning

func strew(c: Carp, what: String, at: Vector3, much: float, r: float) -> void:
	c.strew(what, at, much, r)
	if _friends():
		_say_strew.rpc(c.id, what, c.global_transform.affine_inverse() * at, much, r)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_strew(id: int, what: String, at: Vector3, much: float, r: float) -> void:
	if _carp(id) and what in ["turmeric", "tamarind", "salt", "herbs"] and at.is_finite() and is_finite(much + r):
		_carp(id).strew(what, _carp(id).global_transform * at, clampf(much, 0.0, 1.0), clampf(r, 0.005, 0.2))


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Array:
	return stands.map(func(s: Stand) -> Array: return [s.id if s.fish else -1, s.far, s.turn])


func unpack(w: Array) -> void:
	for n in mini(w.size(), stands.size()):
		stands[n].fish = null
		stands[n].id = -1
		if int(w[n][0]) >= 0:
			_on_later(n, int(w[n][0]), float(w[n][1]), float(w[n][2]))


func tidy() -> void:
	for s in stands:
		if s.fish and is_instance_valid(s.fish):
			s.fish.shelve(false)
		s.fish = null
		s.id = -1
