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
const TELL := 0.10               # seconds between two pieces of news
const ROUND := [0.04, 0.09, 0.16, 0.25, 0.36, 0.50]      # so much sharper or wider it tries to get round something, one through metres
const SADDLE := Vector3(0, 1.455, 0.10)          # where one sits, in the skeleton at rest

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


func _ready() -> void:
	process_priority = -9                                    # after the cart, before cooks and hands: these sit on it and hold on to it
	eyes.wide = SHOULDERS - Coachman.LOW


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
	return horse != null


func _undress() -> void:
	if out and is_instance_valid(horse):
		_home()
	_down_from_it()
	if is_instance_valid(horse) and horse.stepped.is_connected(_hoof):
		horse.stepped.disconnect(_hoof)
	_unblock()
	horse = null
	out = false


func _exit_tree() -> void:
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
	c.sits = seat
	c.rides = self
	c.gets_out = Callable()
	c.steers = true
	_under(c)


## what is under a cook, for the cloak that hangs over it
func _under(c: Cook) -> void:
	var t := seat()
	var a := t * Vector3(0, -0.05, -0.3)
	var b := t * Vector3(0, -0.05, 0.3)
	c.on_log = {a = [a.x, a.y, a.z], b = [b.x, b.y, b.z], r = 0.05}


## where one sits, in the world. The way up goes round over its back, from the side where one stood
func seat() -> Transform3D:
	var to := Transform3D(Basis(Vector3.UP, horse.yaw), horse.global_transform * Vector3(SADDLE.x, SADDLE.y, SADDLE.z) + Vector3.UP * (_seat_y.now as float))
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
	if not _look_up() or not out:
		return
	_look_after(dt)
	if out:
		horse.frame(dt)
		if _going_home and not horse.walking():
			_home()
	if out:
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
	var on := b.carried("body", SADDLE).lerp(b.carried("front", SADDLE), 0.5)
	_seat_y.follow(clampf((on.y - SADDLE.y) * 0.45, -0.06, 0.06), dt)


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
