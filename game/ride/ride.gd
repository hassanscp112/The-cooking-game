class_name Ride
extends Acts
## Our own horse without the cart. An empty hand on its back, and you sit on it. The keys ride it: W trots, with Shift it gallops, A and D turn it, S stops it.
## A jump, and you are down beside it, and there it waits. The camp, the fires and the friends stay where they are.
##
## Who rides moves it for everybody. A piece of the kitchen, see part.gd. While the cart is packed or on its way, it belongs to travel/travel.gd.

const TROT := 5.4                # metres a second: a cook runs 3.9 and sprints 5.6
const GALLOP := 10.5
const BACKS := 1.4
const TURN := 2.1                # so quickly it turns on the spot, radians a second,
const ASIDE := 9.0               # and at speed it goes round in bends: metres a second squared to the side, at most
const PUSH := 4.6                # how fast it gets faster at most,
const STOP := 3.4                # slower when nobody holds a key,
const BRAKE := 7.5               # and when they pull the reins
const EAGER := 4.5               # and how quickly it makes up its mind
const NIMBLE := 7.0              # the same for turning
const SHOULDERS := 0.65          # half of what it needs between walls, with a basket at each side
const UP := 0.95                 # seconds until you sit on it
const REACH := 2.3               # so near one has to stand
const NEAR_HOME := 3.6           # left no further than this from its place, it takes the last steps by itself
const SLOW := 2.4                # at this speed one jumps off. Faster, and it stops first
const LIES := 0.08               # seconds until the reins on a standing horse are drawn again: it only breathes
const TELL := 0.10               # seconds between two pieces of news
const ROUND := [0.04, 0.09, 0.16, 0.25, 0.36, 0.50]      # so much sharper or wider it tries to get round something, one through metres
const SADDLE := Vector3(0, 1.425, 0.10)          # where one sits, in the skeleton at rest,
const BLANKET := 1.385                           # and so high without a saddle
const LEATHER := "res://assets/horse/saddle."    # tools/horse/saddle.py makes it
const STAND := Vector3(0.305, 0.697, -0.060)     # where a foot stands in the stirrup,
const HOOK := Vector3(0.428, 1.381, 0.188)       # and where a hook of the kind in gather/gather.gd would be for its basket to hang on the bent ash
const POMMEL := Vector3(0.055, 1.485, -0.185)    # there the reins lie when nobody has them,
const WITHERS := Vector3(0.060, 1.462, -0.215)   # and there without a saddle

var horse: Horse
var rider := 0                   # who sits on it
var out := false                 # it is not at its place: somebody rides it, or left it somewhere
var v := 0.0
var turning := 0.0               # radians a second, to its left
var eyes := Coachman.new()       # what it sees of the land
var dust: Dust
var _push := 0.0
var _up := {}                    # how you got up: t, from, side
var _whoa := false               # you want to get down, and it stops first
var _going_home := false
var _told := 0.0
var _off := Vector3.ZERO         # how far what the news say is from here,
var _off_yaw := 0.0              # and how far it is turned
var _blocks: Array[Vector3] = []
var _blocked_at := Transform3D()
var _wait := 0.0
var _was_yaw := 0.0
var _seat_y := Soft.new(0.0, 2.2, 1.0)
var _rode := 0.0
var _free := INF
var saddled := false             # it wears its saddle: a traveler brings it, see evening/worth.gd
var _leather: Array[MeshInstance3D] = []
var _reins := Cords.new()
var _held := 0.0                 # 1: the rider has the reins, 0: they lie on its back
var _lie := 0.0                  # seconds since the reins were drawn,
var _lay_at := Vector3.INF       # and where the horse was then
var _pulls := [0.0, 0.0]         # how far each hand is at the belly, right and left
var _v_then := 0.0
var _bob := 0.0
var _swing := [Soft.new(Vector2.ZERO, 1.25, 0.22), Soft.new(Vector2.ZERO, 1.35, 0.22)]      # how the two baskets swing on their hooks: outwards, to the front
var _hook_was := [Vector3.INF, Vector3.INF]
var _hook_v := [Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	process_priority = -9                                    # after the cart, before cooks and hands: these sit on it and hold on to it
	eyes.wide = SHOULDERS - Coachman.LOW
	_reins.visible = false
	add_child(_reins)
	var late := Late.new()
	late.what = _after
	add_child(late)


## what hangs on the horse and on the rider's hands, when both have moved
class Late extends Node:
	var what: Callable

	func _init() -> void:
		process_priority = 99

	func _process(dt: float) -> void:
		what.call(minf(dt, 0.05))


func _travel() -> Travel:
	var t := kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func _stable() -> Stable:
	return kitchen.get_node_or_null("Stable") as Stable


## the journey begins and ends without asking us
func _look_up() -> bool:
	if not Journey.on:
		if horse:
			_undress()
		return false
	if horse == null and _stable():
		horse = _stable().ours
		horse.stepped.connect(_hoof)
		if dust == null:
			var land := kitchen.get_parent().get_children().filter(func(n: Node) -> bool: return n is Clearing)
			dust = Dust.new(land[0].night if land else null)
			add_child(dust)
		if not self in Neighbour.carts:
			Neighbour.carts.append(self)
	return horse != null


func _undress() -> void:
	if out and is_instance_valid(horse):
		_home()
	_down_from_it()
	if is_instance_valid(horse) and horse.stepped.is_connected(_hoof):
		horse.stepped.disconnect(_hoof)
	_unblock()
	_asks_nobody()
	_wears(false)
	_reins.visible = false
	horse = null
	out = false


## the saddle is on, and its two hooks are there for a basket each
func _wears(yes: bool) -> void:
	saddled = yes
	if yes and _leather.is_empty() and ResourceLoader.exists(LEATHER + "glb"):
		_leather = Horse.also(horse.bones.bones, LEATHER + "glb", LEATHER + "png")
	for m in _leather:
		if is_instance_valid(m):
			m.visible = yes
	if not yes:
		_leather = _leather.filter(func(m: MeshInstance3D) -> bool: return is_instance_valid(m))
	var g := kitchen.get_node_or_null("Gather") as Gather
	for i in Gather.SADDLE.size() if g else 0:
		var h := g.hooks[Gather.FIXED + i]
		h.collision_layer = 1 if yes else 0
		if not yes:
			h.position = Vector3(0, -30, 0)
	var t := _travel()
	if t and t.harness:
		t.harness.saddled = yes


func _has_saddle() -> bool:
	var e := kitchen.get_node_or_null("Evening")
	return e != null and "saddle" in e.gifts.owned


func _asks_nobody() -> void:
	Neighbour.carts.erase(self)


func _exit_tree() -> void:
	_asks_nobody()
	_down_from_it()
	if is_instance_valid(horse):
		horse.led = Callable()
		horse.set_process(true)


# ------------------------------------------------------------ may one?

## It belongs to nobody else: not to the cart that is packed or stands somewhere on the way
func is_free() -> bool:
	var t := _travel()
	if t == null or horse == null or rider != 0:
		return false
	return out or not t.packing and t.home() and not t.hitched and not t.train.two() and t._calls == 0 and not t.harnessed()


## it is not at its place, so nobody can pack
func away() -> bool:
	return out


# ------------------------------------------------------------ up and down

func _may_up(who: int, _side: float) -> bool:
	return is_free() and kitchen.cooks.has(who)


func _do_up(who: int, side: float) -> void:
	var c: Cook = kitchen.cooks.get(who)
	if horse == null or c == null or not is_free():
		return
	_going_home = false
	if not out:
		_stable().goes(horse)
	_takes_it()
	rider = who
	_whoa = false
	_rode = 0.0
	_up = {t = 0.0, from = c.head - Vector3(0, Cook.SITS + Cook.ON_LOG, 0), side = signf(side), sat = false}
	_off = Vector3.ZERO
	_off_yaw = 0.0
	_seat(c)
	horse.quiet = 0.0
	_sound("leather", 0.7, 0.9)


## from now on we say where it is
func _takes_it() -> void:
	out = true
	v = 0.0
	turning = 0.0
	_push = 0.0
	horse.walk([])
	horse.led = _lead
	horse.reined = true
	horse.set_process(false)                                 # we do that, in time for whoever sits on it
	_was_yaw = horse.yaw


func _seat(c: Cook) -> void:
	c.sits = seat_at
	c.rides = self
	c.gets_out = Callable()
	c.steers = true
	c.lap = rein_place
	_under(c)


## what is under a cook, for the cloak that hangs over it
func _under(c: Cook) -> void:
	var t := seat_at()
	var a := t * Vector3(0, -0.05, -0.3)
	var b := t * Vector3(0, -0.05, 0.3)
	c.on_log = {a = [a.x, a.y, a.z], b = [b.x, b.y, b.z], r = 0.05}


## where one sits, in the world. The way up goes round over its back, from the side where one stood
func seat_at() -> Transform3D:
	var to := Transform3D(Basis(Vector3.UP, horse.yaw), horse.global_transform * Vector3(SADDLE.x, SADDLE.y if saddled else BLANKET, SADDLE.z) + Vector3.UP * (_seat_y.now as float))
	if _up.is_empty() or _up.t >= UP:
		return to
	var e := smoothstep(0.0, 1.0, _up.t / UP)
	var high := smoothstep(0.0, 0.72, _up.t / UP)            # first up in the stirrup, then over it, and down into the saddle
	var from: Vector3 = _up.from
	to.origin = Vector3(lerpf(from.x, to.origin.x, e), lerpf(from.y, to.origin.y, high) + 0.16 * sin(PI * smoothstep(0.35, 1.0, _up.t / UP)), lerpf(from.z, to.origin.z, e))
	return to


func _may_down(who: int, _p: Vector3, _yaw: float) -> bool:
	return who == rider


## and it stands here now
func _do_down(who: int, p: Vector3, yaw: float) -> void:
	if horse == null or who != rider:
		return
	_stands_here(p, yaw)
	var c: Cook = kitchen.cooks.get(who)
	rider = 0
	if c and _mine(c):
		_lets_go(c)
		if c.local:
			_beside(c)
	_sound("leather", 0.5, 1.1)
	_rests()


func _stands_here(p: Vector3, yaw: float) -> void:
	_off = p - horse.position
	_off.y = 0.0
	_off_yaw = angle_difference(horse.yaw, yaw)
	if _off.length() < 0.02 and absf(_off_yaw) < 0.01 or _off.length() > 4.0:
		if _off.length() > 4.0:
			horse.stand_at(p, yaw)
		_off = Vector3.ZERO
		_off_yaw = 0.0
	v = 0.0
	turning = 0.0
	_push = 0.0


func _lets_go(c: Cook) -> void:
	c.sits = Callable()
	c.rides = null
	c.gets_out = Callable()
	c.steers = false
	c.lap = Callable()
	c.on_log = {}


## Down beside it, on the side where they look, or where there is room. The eyes come from where they are
func _beside(c: Cook) -> void:
	var was := c.head
	var here := Vector2(horse.position.x, horse.position.z)
	var right := Vector2(cos(horse.yaw), -sin(horse.yaw))
	var looks := signf(angle_difference(c.yaw, horse.yaw))
	var best := Vector2.ZERO
	var least := INF
	for side: float in [looks if looks != 0.0 else -1.0, -looks if looks != 0.0 else 1.0]:
		var to := here + right * side * 0.95 - _ahead() * 0.05
		var got := kitchen.room_for(to, to, Clearing.high(to))
		var cost := got.distance_to(to) + (1.0 if absf((got - here).dot(right)) < 0.5 else 0.0)
		if cost < least - 0.05:
			least = cost
			best = got
	c.place = best
	c.stride.feet = Clearing.high(c.place)
	c.stride.standing = true
	c.stride.v = _ahead() * v
	c._bend = was - Vector3(c.place.x, Cook.TALL + c.stride.feet, c.place.y)
	c._bend_v = Vector3.ZERO
	if kitchen.flat:
		kitchen.flat._bend_was = c._bend


func _ahead() -> Vector2:
	return Vector2(-sin(horse.yaw), -cos(horse.yaw))


## Nobody sits on it any more. Near its place it goes there, anywhere else it waits
func _rests() -> void:
	var at := Places.at("horse")
	var to := Vector2(at.origin.x - horse.position.x - _off.x, at.origin.z - horse.position.z - _off.z)
	_going_home = to.length() < NEAR_HOME
	if _going_home:
		horse.led = Callable()
		horse.pace = 1.25
		horse.brisk = 0.7
		horse.walk([at.origin], at.basis.get_euler().y)


## it has come to its place, and is a horse in the camp like before
func _home() -> void:
	var at := Places.at("horse")
	_going_home = false
	out = false
	_unblock()
	horse.led = Callable()
	horse.reined = false
	horse.set_process(true)
	horse.stand_at(at.origin, at.basis.get_euler().y)
	_stable().goes(horse)
	_stable().stays(horse)


func _mine(c: Cook) -> bool:
	return c.sits.is_valid() and c.sits.get_object() == self


func _down_from_it() -> void:
	var c: Cook = kitchen.cooks.get(rider) if kitchen else null
	if is_instance_valid(c) and _mine(c):
		_lets_go(c)
	rider = 0


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if not _look_up():
		return
	if saddled != _has_saddle():
		_wears(not saddled)
	if not out:
		return
	_look_after(dt)
	if out:
		horse.frame(dt)
		if _going_home and not horse.walking():
			_home()
	if out:
		_pulls_reins(dt)
		_bobs(dt)
		_turns_along()
		_stand_in_the_way()


## who sits on it, and whether they still do
func _look_after(dt: float) -> void:
	if rider == 0:
		return
	var c: Cook = kitchen.cooks.get(rider)
	if c == null:                                            # gone home in the middle of the way: it stops and waits there
		rider = 0
		v = 0.0
		if kitchen.host() and kitchen.linked() and multiplayer.get_peers():
			_stands.rpc(horse.position, horse.yaw)
		_rests()
		return
	if not c.sits.is_valid():
		_seat(c)
	elif not _mine(c):                                       # somebody carries them off in a barrow
		if c.local:
			act("down", [horse.position, horse.yaw])
		return
	_under(c)
	_up.t += dt
	if not _up.sat and _up.t > UP * 0.86:
		_up.sat = true
		_seat_y.speed = -0.35
		_sound("leather", 0.8, 0.8)
		if c.local:
			horse.nod()
	if c.local:
		if _up.t < UP + 0.1:                                   # the look turns to where it looks
			var was := smoothstep(0.1, 1.0, (_up.t - dt) / UP)
			c.yaw = lerp_angle(c.yaw, horse.yaw, (smoothstep(0.1, 1.0, _up.t / UP) - was) / maxf(1.0 - was, 0.001))
			c.pitch = lerpf(c.pitch, -0.20, 1.0 - exp(-3.0 * dt))
		elif not c.gets_out.is_valid():
			c.gets_out = func() -> void: _whoa = true
		if _whoa and absf(v) < SLOW:
			_whoa = false
			act("down", [horse.position, horse.yaw])


## the back goes up and down under you. The look does that only a little, and softly
func _bobs(dt: float) -> void:
	var b := horse.bones
	var back := b.carried("body", SADDLE).lerp(b.carried("front", SADDLE), 0.5)
	_bob = clampf(back.y - SADDLE.y, -0.12, 0.12)
	_seat_y.follow(clampf(_bob * 0.45, -0.06, 0.06), dt)


## whoever sits on it turns with it
func _turns_along() -> void:
	var by := angle_difference(_was_yaw, horse.yaw)
	_was_yaw = horse.yaw
	var c: Cook = kitchen.cooks.get(rider)
	if c and c.local and _mine(c) and _up.t > UP * 0.5:
		c.yaw += by


## the horse asks where it is
func _lead(dt: float) -> void:
	if rider == kitchen.me():
		_rides(dt)
	else:
		_follows(dt)
	horse.speed = v
	horse._turning = turning
	horse.supple = 0.14


func _keys() -> Vector2:
	if _whoa or _up.get("t", 0.0) < UP or kitchen.flat == null:
		return Vector2.ZERO
	return kitchen.flat.walk


func _rides(dt: float) -> void:
	var keys := _keys()
	var fast := kitchen.flat != null and kitchen.flat.sprint
	var want := 0.0
	var brake := STOP
	if keys.y < -0.3:
		want = GALLOP if fast else TROT * minf(1.0, -keys.y * 1.1)
	elif keys.y > 0.3:
		if v < 0.05:
			want = -BACKS
		brake = BRAKE
	elif _whoa:
		brake = BRAKE
	# round whatever stands there, as near to where you steer as it can
	var most := minf(TURN, ASIDE / maxf(absf(v), 0.1))
	var turn := -keys.x * most
	_free = INF
	if want > 0.0 or v > 0.3:
		_look_around()
		var got := _way_round(turn, most)
		turn = got[0]
		if got[1] < want:
			want = got[1]
			brake = clampf(v * v / maxf(0.15, 2.0 * _free), BRAKE, 16.0)
		var who := _someone_ahead()
		if who < INF and _wait < 5.0:                          # it waits until they are out of its way
			want = minf(want, 0.0)
			brake = maxf(brake, clampf(v * v / maxf(0.3, 2.0 * (who - 1.5)), STOP, 16.0))
			_wait += dt
		else:
			_wait = maxf(0.0, _wait - dt * 0.5)
	turning += (turn - turning) * (1.0 - exp(-NIMBLE * dt))
	if absf(turning) < 0.01 and turn == 0.0:
		turning = 0.0
	var was := v
	_push += ((want - v) * EAGER * EAGER - 2.0 * EAGER * _push) * minf(dt, 0.05)
	_push = clampf(_push, -brake, PUSH if want >= 0.0 else 1.5)
	v += _push * dt
	if was * v < 0.0 or want == 0.0 and absf(v) < 0.06:
		v = 0.0
		_push = 0.0
	_goes(dt)
	if v > 1.0:
		_rode += dt
		if _rode > 3.0:
			kitchen.flat.done["reins"] = true
	_told += dt
	if kitchen.linked() and multiplayer.get_peers():
		if (v != 0.0 or turning != 0.0) and _told > TELL:
			_told = 0.0
			_where.rpc(horse.position, horse.yaw, v, turning)
		elif v == 0.0 and turning == 0.0 and _told < INF:         # it stands: here, for everybody
			_told = INF
			_stands.rpc(horse.position, horse.yaw)
	if v != 0.0 or turning != 0.0:
		_told = minf(_told, TELL * 2.0)


## one step, and nothing of it goes into a wall, a tree or a deep pond: it is pushed along it
func _goes(dt: float) -> void:
	var p := horse.position
	var was := horse.yaw
	horse.yaw = wrapf(was + turning * dt, -PI, PI)
	var d := Horse.dir(horse.yaw)
	horse.position += d * v * dt
	if v == 0.0 and turning == 0.0:
		return
	if absf(v) < 0.3:
		_look_around()
	var before := _tight(p, was)
	var now := _tight(horse.position, horse.yaw)
	if now < 0.0:
		for n in 3:
			for z: float in [-0.80, 0.0, 0.70]:
				var q3 := horse.position + Basis(Vector3.UP, horse.yaw) * Vector3(0, 0, z)
				var q := Vector2(q3.x, q3.z)
				var r := eyes.room(q)
				if r < 0.0:
					var out_ := Vector2(eyes.room(q + Vector2(0.06, 0)) - eyes.room(q - Vector2(0.06, 0)), eyes.room(q + Vector2(0, 0.06)) - eyes.room(q - Vector2(0, 0.06)))
					if out_.length() > 0.001:
						out_ = out_.normalized() * minf(-r, (absf(v) * 0.6 + 1.0) * dt)
						horse.position += Vector3(out_.x, 0, out_.y)
		now = _tight(horse.position, horse.yaw)
		var went := horse.position - p
		went.y = 0.0
		if absf(v) > 0.3:                                      # so much is left of its speed along the wall
			v = signf(v) * minf(absf(v), maxf(0.0, went.dot(d) * signf(v)) / dt + 0.2)
	var rise := Clearing.high(Vector2(horse.position.x, horse.position.z)) - Clearing.high(Vector2(p.x, p.z))
	if now < -0.05 and now < before - 0.0001 or absf(rise) > 1.1 * Vector2(horse.position.x - p.x, horse.position.z - p.z).length() + 0.02:
		horse.position = p
		horse.yaw = was
		v = 0.0
		turning = 0.0
		_push = 0.0


## so much more room there is round it than it needs, less than 0: too little
func _tight(p: Vector3, yaw: float) -> float:
	var r := INF
	for z: float in [-0.80, 0.0, 0.70]:
		var q := p + Basis(Vector3.UP, yaw) * Vector3(0, 0, z)
		r = minf(r, eyes.room(Vector2(q.x, q.z)))
	return r


## What stands around and isn't of the land: stations, crates, whoever stands beside the way
func _look_around() -> void:
	var here := Vector2(horse.position.x, horse.position.z)
	eyes.others.clear()
	for b in kitchen.blocks:
		if not b in _blocks and here.distance_squared_to(Vector2(b.x, b.y)) < 260.0:
			eyes.others.append(b)
	for o in Villager.everybody:
		if o.visible and o.speed < 0.15 and here.distance_squared_to(Vector2(o.spot.x, o.spot.z)) < 260.0:
			eyes.others.append(Vector3(o.spot.x, o.spot.z, 0.34))
	eyes.tables.clear()
	for t in kitchen.tables:
		if here.distance_squared_to(t.at) < 260.0:
			eyes.tables.append(t)


## [how it turns, how fast it may go]
func _way_round(turn: float, most: float) -> Array:
	var d := _ahead()
	var fast := maxf(absf(v), 1.2)
	eyes.p = Vector2(horse.position.x, horse.position.z) + d * 0.80
	eyes.h = d.angle()
	eyes.k = -turning / fast
	var far := clampf(v * v / (2.0 * BRAKE) + 1.6, 1.8, 11.0)
	var k := -turn / fast
	_free = eyes._reach(k, far)
	if _free >= far:
		return [turn, INF]
	var best := _free
	var to := k
	var cost := far - _free
	var hold_ := lerpf(3.0, 9.0, clampf((fast - 1.2) / 4.0, 0.0, 1.0))
	for e: float in ROUND:
		for side: float in [1.0, -1.0]:
			var t := clampf(k + e * side, -1.4 * most / fast, 1.4 * most / fast)
			var r := eyes._reach(t, far)
			var c := far - r + absf(t - k) * hold_
			if c < cost - 0.01:
				cost = c
				best = r
				to = t
		if best >= far:
			break
	_free = best
	return [-to * fast, sqrt(2.0 * BRAKE * maxf(0.0, best - 0.2)) if best < far else INF]


## how far before its chest a cook on foot, a traveler, or one of the village is. INF: nobody
func _someone_ahead() -> float:
	var p := Vector2(horse.position.x, horse.position.z)
	var d := _ahead()
	var there: Array[Vector2] = []
	for c: Cook in kitchen.cooks.values():
		if c.peer != rider:
			there.append(c.place)
	for o in Villager.everybody:
		if o.visible and o.is_inside_tree():
			var q := Vector2(o.global_position.x, o.global_position.z)
			var goes := Vector2(-sin(o.yaw), -cos(o.yaw)) * o.speed
			there.append_array([q, q + goes * 0.4, q + goes * 0.8])
	for n: Node3D in get_tree().get_nodes_in_group("passes"):
		if n != horse:
			there.append(Vector2(n.global_position.x, n.global_position.z))
	var least := INF
	for q in there:
		var far := (q - p).dot(d)
		if far > 0.5 and far < 2.6 + maxf(v, 0.0) * 0.9 and absf((q - p).cross(d)) < 0.72:
			least = minf(least, far)
	return least


# ------------------------------------------------------------ the people of the village

## how far beside the way right before the horse a place is, a good second of it
func _beside_way(p: Vector2) -> float:
	var here := Vector2(horse.position.x, horse.position.z)
	var d := _ahead()
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, here - d * 0.9, here + d * (1.6 + absf(v) * 1.5)))


func _comes_near(who: Neighbour) -> bool:
	return out and rider != 0 and absf(v) > 0.6 and who._way != null and who.spot.distance_squared_to(horse.position) < 300.0


## who would walk into its way waits at the edge
func lets_by_for(who: Neighbour) -> bool:
	if not _comes_near(who):
		return false
	var here := _beside_way(Vector2(who.spot.x, who.spot.z))
	if here < 0.95:                                            # right before it: rather quickly on
		return false
	var least := minf(1.15, here - 0.04)
	var d := who._gone
	var far := minf(d + 1.0 + who.speed * who.speed * 0.2, who._way.get_baked_length())
	while d < far:
		d = minf(d + 0.3, far)
		var p := who._way.sample_baked(d)
		if _beside_way(Vector2(p.x, p.z)) < least:
			return true
	return false


## and who walks along before it steps to the side, metres to its right
func steps_off_for(who: Neighbour) -> float:
	if not _comes_near(who):
		return 0.0
	var at := minf(who._gone + Neighbour.STEP, who._way.get_baked_length())
	var p := who._way.sample_baked(at)
	var q := Vector2(p.x, p.z)
	if _beside_way(q) > 1.1:
		return 0.0
	var d := _ahead()
	var h := who._heading(at)
	if absf(Vector2(-sin(h), -cos(h)).dot(d)) < 0.6:            # who only crosses walks on, and the horse waits
		return 0.0
	var left := Vector2(d.y, -d.x)
	var beside := (q - Vector2(horse.position.x, horse.position.z)).dot(left)
	for side: float in [1.0, -1.0] if beside >= 0.0 else [-1.0, 1.0]:
		var by := side * 1.25 - beside
		if Clearing.room_at(q + left * by) > 0.15:
			return by * signf(left.dot(Vector2(cos(h), -sin(h))))
	return 0.0


# ------------------------------------------------------------ what hangs on it

## a place on it as it moves now; `soft`: so much it goes with the chest and not with the trunk
func on(p: Vector3, soft := 0.38) -> Vector3:
	return horse.global_transform * horse.bones.carried("body", p).lerp(horse.bones.carried("front", p), soft)


func _turned(soft := 0.38) -> Basis:
	var b := horse.bones
	return horse.global_basis * Basis(b.turn[b.at.body].get_rotation_quaternion().slerp(b.turn[b.at.front].get_rotation_quaternion(), soft))


## and one on its collar, like in travel/harness.gd
func _collar(p: Vector3) -> Vector3:
	return horse.global_transform * horse.bones.carried("neck_a", p).lerp(horse.bones.carried("front", p), 0.28)


## the basket on its hook at this side, null: there is none. `i`: 0 right, 1 left
func basket(i: int) -> Trug:
	var g := kitchen.get_node("Gather") as Gather
	return g.on_hook(g.hooks[Gather.FIXED + i])


## the hook of a basket for whoever points at this side of its loins, -1: none is free there
func hook_near(p: Vector3) -> int:
	if horse == null or not saddled:
		return -1
	var at := horse.global_transform.affine_inverse() * p
	var i := Gather.FIXED + (0 if at.x > 0.0 else 1)
	return i if at.z > 0.22 and at.z < 1.1 and (kitchen.get_node("Gather") as Gather).free_hook(i) else -1


func _after(dt: float) -> void:
	if horse == null or horse.bones == null or not is_instance_valid(horse):
		return
	if saddled:
		_baskets(dt)
	_draw_reins(dt)


## They hang on the bent ash and swing: out as it goes round a bend, to the front as it stops, and a little with every step
func _baskets(dt: float) -> void:
	var g := kitchen.get_node_or_null("Gather") as Gather
	if g == null:
		return
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var h := g.hooks[Gather.FIXED + i]
		var b := _turned()
		h.global_transform = Transform3D(b, on(HOOK * Vector3(side, 1, 1)))
		var p := h.global_position
		if _hook_was[i] == Vector3.INF or dt <= 0.0 or p.distance_to(_hook_was[i]) > 1.0:
			_hook_was[i] = p
			_hook_v[i] = Vector3.ZERO
			_swing[i].jump(Vector2.ZERO)
		var v_: Vector3 = (p - _hook_was[i]) / maxf(dt, 0.001)
		var a: Vector3 = (b.inverse() * (v_ - _hook_v[i]) / maxf(dt, 0.001)).limit_length(12.0)
		_hook_was[i] = p
		_hook_v[i] = v_
		var t := g.on_hook(h)
		if t == null:
			_swing[i].jump(Vector2.ZERO)
			continue
		var heavy := 1.0 + minf(t.things.size() * 0.03, 0.8)
		var s: Vector2 = _swing[i].follow(Vector2(clampf(-a.x * side * 0.05 + absf(a.y) * 0.006, 0.0, 0.34), clampf(a.z * 0.035, -0.22, 0.22)) / heavy, dt)
		if s.x < 0.0:                                          # inwards there is the horse
			_swing[i].now = Vector2(0.0, s.y)
			_swing[i].speed = Vector2(absf(_swing[i].speed.x) * 0.3, _swing[i].speed.y)
			s.x = 0.0
		var at := g.hung(Gather.FIXED + i)
		t.home = at
		if t._t < 9.0:                                         # a hand is just hanging it up
			continue
		var up_ := Vector3(0, Trug.HANDLE, 0)
		var tilt := b * Basis(Vector3.BACK, side * s.x) * Basis(Vector3.RIGHT, s.y)
		t.global_transform = Transform3D(tilt, at * up_ - tilt * up_)


## Two reins, from under its hood through the rings on its collar: to the hands, each to the one at its own side. Or they lie on its back
func _draw_reins(dt: float) -> void:
	var t := _travel()
	var eye := get_viewport().get_camera_3d()
	_reins.visible = eye != null and eye.global_position.distance_to(horse.position) < 34.0 and (t == null or not t.harnessed() and not t.reins and t._calls == 0)
	if not _reins.visible:
		return
	var c: Cook = kitchen.cooks.get(rider)
	_held = move_toward(_held, 1.0 if c and _up.get("t", 0.0) > UP * 0.9 else 0.0, dt / 0.35)
	_lie += dt
	if _held == 0.0 and horse.position == _lay_at and _lie < LIES:
		return
	_lie = 0.0
	_lay_at = horse.position
	var lines: Array = []
	var ends: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var m := Vector3(side, 1, 1)
		var lies := on((POMMEL if saddled else WITHERS) * m, 0.5)
		var end := lies
		if c and _held > 0.0:
			var h := c.hands[0 if side > 0.0 else 1]
			if h.held == null:
				end = lies.lerp(h.shown * Vector3(0, -0.026, -0.060), smoothstep(0.0, 1.0, _held))      # through its fist
		ends.append(end)
		var bit := _collar(Harness.UNDER * m)
		var hame := _collar(Harness.HAME * m)
		var line := PackedVector3Array()
		for k in 4:
			line.append(bit.lerp(hame, k / 4.0) + horse.global_basis.x * side * 0.02 * sin(PI * k / 4.0))
		line.append_array(Cords.bow(hame, end, hame.distance_to(end) * lerpf(1.06, 1.01, _held), 8, _on_its_back))
		lines.append(line)
	lines.append(Cords.bow(ends[0], ends[1], ends[0].distance_to(ends[1]) + lerpf(0.10, 0.34, _held), 12, _on_its_back))
	_reins.show_ropes(horse.position, lines, Harness.THIN)


## how high its back is at this place in the world, for a rope that lies on it
func _on_its_back(p: Vector3) -> float:
	var q := _turned(0.5)
	var at := q.inverse() * (p - on(Vector3.ZERO, 0.5))
	var high := Harness.over(at, saddled)
	return (on(Vector3(at.x, high, at.z), 0.5)).y if high > -10.0 else -INF


## Where the rider has the reins, in the world. The hand of the side it turns to comes back, and both do when it stops. `side`: 1 right
func rein_place(side: float) -> Transform3D:
	var pull: float = _pulls[0 if side > 0.0 else 1]
	var turned_ := Basis(Vector3.UP, side * 0.30) * Basis(Vector3.RIGHT, -0.10) * Basis(Vector3.BACK, -side * 1.05)
	return seat_at() * Transform3D(turned_, Vector3(side * (0.115 + 0.05 * pull), 0.325 + 0.05 * pull, -0.40 + 0.14 * pull))


## where a foot stands, in the world. `side`: 1 right
func stirrup(side: float) -> Transform3D:
	return Transform3D(_turned(0.4), on(STAND * Vector3(side, 1, 1), 0.4))


## how far its back is above where it is when it stands, metres
func back_moves() -> float:
	return _bob


func sat() -> bool:
	return _up.get("t", 0.0) >= UP


func _pulls_reins(dt: float) -> void:
	var slows := clampf((_v_then - absf(v)) / maxf(dt, 0.001) / BRAKE, 0.0, 1.0)
	_v_then = absf(v)
	for n in 2:
		var to := clampf(maxf(slows * 0.9, turning * (-1.0 if n == 0 else 1.0) * 0.55), 0.0, 1.0)
		_pulls[n] = lerpf(_pulls[n], to, 1.0 - exp(-7.0 * dt))


# ------------------------------------------------------------ for everybody else

## on every other machine it goes where the rider's news say, softly
func _follows(dt: float) -> void:
	var e := 1.0 - exp(-7.0 * dt)
	horse.yaw = wrapf(horse.yaw + turning * dt + _off_yaw * e, -PI, PI)
	_off_yaw -= _off_yaw * e
	horse.position += Horse.dir(horse.yaw) * v * dt + _off * e
	_off -= _off * e


@rpc("any_peer", "unreliable_ordered")
func _where(p: Vector3, yaw: float, fast: float, turns: float) -> void:
	if horse == null or not out or multiplayer.get_remote_sender_id() != rider or not p.is_finite() or not is_finite(yaw) or not is_finite(fast) or not is_finite(turns):
		return
	v = clampf(fast, -3.0, GALLOP * 1.2)
	turning = clampf(turns, -4.0, 4.0)
	_heard(p + Horse.dir(yaw) * v * 0.05, yaw)


@rpc("any_peer", "reliable")
func _stands(p: Vector3, yaw: float) -> void:
	if horse == null or not out or not multiplayer.get_remote_sender_id() in [rider, 1] or not p.is_finite() or not is_finite(yaw):
		return
	v = 0.0
	turning = 0.0
	_heard(p, yaw)


func _heard(p: Vector3, yaw: float) -> void:
	_off = p - horse.position
	_off.y = 0.0
	_off_yaw = angle_difference(horse.yaw, yaw)
	if _off.length() > 6.0:
		horse.stand_at(p, yaw)
		_off = Vector3.ZERO
		_off_yaw = 0.0


# ------------------------------------------------------------ room for it

## nobody walks through it, and as it comes it pushes you aside
func _stand_in_the_way() -> void:
	var at := Transform3D(Basis(Vector3.UP, horse.yaw), horse.position)
	if _blocks and _blocked_at.origin.distance_squared_to(at.origin) < 0.02 and absf(angle_difference(_blocked_at.basis.get_euler().y, horse.yaw)) < 0.12:
		return                                                 # (whoever looks for a way asks whether something has changed)
	_unblock()
	_blocked_at = at
	for z: float in [-0.50, 0.06, 0.60]:
		var p := at * Vector3(0, 0, z)
		_blocks.append(Vector3(p.x, p.z, 0.46 + 0.0001 * (_blocks.size() + 7)))      # each its own number, so that nobody else's is taken away
	kitchen.blocks.append_array(_blocks)


func _unblock() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()


# ------------------------------------------------------------ dust and sounds

func _hoof(foot: int, _hard: float) -> void:
	if not out or absf(v) < 1.8:
		return
	var p := horse.global_transform * horse.bones.sole[foot].origin
	var q := Vector2(p.x, p.z)
	if Clearing.wet(q, Clearing.high(q)) > 0.0:
		return
	p.y = Clearing.high(q) + 0.02
	var stones := Stable.on_stones(q)
	dust.puff(p, (0.10 + 0.030 * absf(v)) * (0.75 if stones else 1.0), minf(0.75, 0.10 * absf(v)) * (0.40 if stones else 1.0))


func _sound(what: String, loud: float, high := 1.0) -> void:
	var ears := get_viewport().get_camera_3d()
	if ears and ears.global_position.distance_to(horse.position) < 14.0:
		Sfx.play(what, horse.global_position + Vector3.UP * 1.3, loud, high)


# ------------------------------------------------------------ for a friend who comes later

func pack() -> Dictionary:
	if horse == null or not out:
		return {}
	return {rider = rider, at = horse.position + _off, yaw = horse.yaw + _off_yaw, v = v, turning = turning, home = _going_home}


func unpack(w: Dictionary) -> void:
	if not _look_up():
		return
	if rider != 0 and w.get("rider", 0) != rider:
		var c: Cook = kitchen.cooks.get(rider)
		rider = 0
		if c and _mine(c):
			_lets_go(c)
			if c.local:
				_beside(c)
	if w.is_empty():
		if out:
			_home()
		return
	if not out:
		_stable().goes(horse)
	_takes_it()
	horse.stand_at(w.at, w.yaw)
	_was_yaw = horse.yaw
	_off = Vector3.ZERO
	_off_yaw = 0.0
	v = w.v
	turning = w.turning
	if rider == 0 and w.rider != 0:
		rider = w.rider
		_up = {t = UP, from = horse.position, side = -1.0, sat = true}
		if kitchen.cooks.has(rider):
			_seat(kitchen.cooks[rider])
	if rider == 0:
		_rests()
