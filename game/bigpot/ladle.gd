class_name BigLadle
extends Item
## The long ladle in the big pot. It has a weight of its own: hands pull at it, the soup holds it back, and once the soup turns it takes the ladle along.
## One cook gets it going slowly, friends at the same shaft get it going fast. Let go, and it leans on the rim and sways in the soup, which turns on alone.
##
## Everybody works this out alone from who pulls where. That is all that is told; whoever has pulled longest also says how it really stands.

const ROOM := 0.36               # so far the bowl gets from the middle, metres
const NEARER := 0.07             # and less on the side of the cook: the shaft would have to stand up straight there to clear the rim
const RIM := 0.774
const EDGE := 0.520              # the inner edge of the rim, which the shaft leans on
const RESTS := 0.380             # how high its bowl is over the ground when it lies on the bottom
const ASIDE := 0.55              # let go, it leans so much farther to the side, radians: out of the way of bowls and buckets
const HIGH := 0.44               # held, the shaft goes through a place so high over the rim, before your chest,
const UPRIGHT := 0.25            # and so far from the middle: it stands steep, you stir from above
const BESIDE := 0.72             # to your right by so much, radians: beside your hood, and you see past it into the pot
const PUSH := 1.9                # what one cook can do, metres a second in a second
const SOUP := 2.8                # how hard the soup holds on to it
const LEAD := 0.22               # pulled as hard as one can when the hands are this far ahead
const TELL := 0.08
const OLD := 0.8                 # seconds after which a friend who says nothing any more has let go

const WAY := Vector3(0, 0.45399, 0.89101)      # the shaft, in its own space, and where it begins
const FROM := Vector3(0, 0.020, 0.085)
const THICK := 0.0180

class Pull:
	var to := Vector2.ZERO       # where these hands want the bowl, from the middle of the pot
	var round := 0.0             # or how strongly they take it round, -1..1
	var age := 0.0
	var since := 0.0

var pot: BigPot                  # it stands in there
var p := Vector2.ZERO            # its bowl, metres from the middle (x and z in the world)
var u := Vector2.ZERO            # and how fast that moves
var lean := Vector2(0, 1)        # which way the shaft leans, 1 long: all the way out to one cook
var held := 0.0                  # 0 it lies on the rim, 1 it is in somebody's hands
var pulls := {}                  # cook -> Pull
var _over := Vector2(0, 1)       # where it lies on the rim
var _rest := Vector2(0, 1)       # and where it will, once everybody has let go
var _yaw := 0.0
var _deep := 0.45                # how high the bowl is held
var _tell := 0.0
var _hush := 1.0
var _was_held := 0.0


func _init() -> void:
	process_priority = -10                               # before the hands: they are where the shaft is


func stand_in(v: BigPot) -> void:
	pot = v
	inside = v
	settle()
	calm()


func calm() -> void:
	u = Vector2.ZERO
	var g := Places.ground("big_pot")
	var c := g.cook - g.at as Vector2
	_over = c.normalized().rotated(-0.36 - ASIDE)
	_rest = _over
	lean = _over
	p = _over * -0.17
	held = 0.0
	pulls.clear()
	if pot:
		_stand(0.0)
		home = global_transform


## nobody else moves it as long as it is in there
func hear(at: Transform3D, v: Vector3) -> void:
	if pot == null:
		super(at, v)


func ride(v: Item) -> void:
	if pot == null:
		super(v)


func _physics_process(dt: float) -> void:
	if pot:
		quiet = 9.0
	else:
		super(dt)


# ---------------------------------------------------------------- the hands at it

## one's own hands. `to`: where one pulls the bowl, `round`: how strongly one takes it round, -1..1
func pull(to: Vector2, round: float) -> void:
	_pulled(kitchen.me(), to, round)


func let_go() -> void:
	_gone(kitchen.me())
	if kitchen.linked() and multiplayer.get_peers():
		_hear_go.rpc()


func _pulled(who: int, to: Vector2, round: float) -> void:
	if not pulls.has(who):
		pulls[who] = Pull.new()
		_tell = 9.0
	var a: Pull = pulls[who]
	a.to = to.limit_length(ROOM)
	a.round = clampf(round, -1.0, 1.0)
	a.age = 0.0


func _gone(who: int) -> void:
	pulls.erase(who)
	var c: Cook = kitchen.cooks.get(who)
	if c:
		for h in c.hands:
			h.untie(self)


## who says how it really stands: whoever has held it longest
func _first() -> int:
	var best := 0
	for who: int in pulls:
		if best == 0 or pulls[who].since > pulls[best].since + 0.3 or absf(pulls[who].since - pulls[best].since) <= 0.3 and who < best:
			best = who
	return best


@rpc("any_peer", "unreliable_ordered", "call_remote", 6)
func _hear_pull(to: Vector2, round: float, now: PackedFloat32Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if pot == null or not kitchen.cooks.has(who) or not to.is_finite() or not is_finite(round):
		return
	_pulled(who, to, round)
	if _first() == who:
		_come_near(now, 0.25)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_go() -> void:
	_gone(multiplayer.get_remote_sender_id())


func _come_near(now: PackedFloat32Array, much: float) -> void:
	if now.size() != 5 or not Array(now).all(func(x: float) -> bool: return is_finite(x)):
		return
	var v := Vector2(now[2], now[3]).limit_length(4.0)
	p = p.lerp((Vector2(now[0], now[1]) + v * 0.04).limit_length(ROOM), much)
	u = u.lerp(v, much)
	var f := _soup()
	if f:
		f.turn = lerpf(f.turn, clampf(now[4], -9.0, 9.0), maxf(much * 0.6, much * 2.0 - 1.0))


func _now() -> PackedFloat32Array:
	var f := _soup()
	return PackedFloat32Array([p.x, p.y, u.x, u.y, f.turn if f else 0.0])


## for a friend who comes later
func state() -> Array:
	return [_now(), _rest]


func take_state(w: Array) -> void:
	_come_near(w[0], 1.0)
	_rest = w[1]
	_over = _rest
	lean = _rest


# ---------------------------------------------------------------- every frame

func _liquids() -> Liquids:
	return kitchen.get_node_or_null("Liquids") as Liquids


func _soup() -> Flow:
	var l := _liquids()
	return l.flows.get(pot.id) if l and pot and l.tops.has(pot.id) and l.tops[pot.id].visible else null


func _process(dt: float) -> void:
	if pot == null:
		return
	dt = minf(dt, 0.1)
	for who: int in pulls.keys():
		var a: Pull = pulls[who]
		a.age += dt
		a.since += dt
		if a.age > OLD or not kitchen.cooks.has(who):
			_gone(who)
	_hush -= dt
	if pulls and _was_held == 0.0:                           # it gives a creak when somebody leans on it, and a knock when it falls back on the rim
		Sfx.play("creak", pot.global_position + Vector3(_over.x, 0.9, _over.y), 0.30, 0.8)
	elif held < 0.12 and _was_held >= 0.12:
		_hush = 0.0
		_bump(0.45, Vector3(_over.x * EDGE, 0.32, _over.y * EDGE))
	_was_held = held
	var f := _soup()
	var wide := _liquids().tops[pot.id].wide as float if f else 0.5
	var steps := maxi(1, ceili(dt * 90.0))
	for i in steps:
		_move(dt / steps, f, wide)
	_stand(dt)
	for who: int in pulls:
		var c: Cook = kitchen.cooks[who]
		if not c.local:
			for h in c.hands:
				h.tie(self, hand_at(c, h.side), hand_on(h.side))
	_tell += dt
	if pulls.has(kitchen.me()) and _tell > TELL and kitchen.linked() and multiplayer.get_peers():
		_tell = 0.0
		_hear_pull.rpc(pulls[kitchen.me()].to, pulls[kitchen.me()].round, _now())


func _move(h: float, f: Flow, wide: float) -> void:
	var a := Vector2.ZERO
	for who: int in pulls:
		var w: Pull = pulls[who]
		var turns := absf(w.round)
		a += (w.to - p) / LEAD * (1.0 - turns) if (w.to - p).length() < LEAD else (w.to - p).normalized() * (1.0 - turns)
		var out := p.normalized() if p.length() > 0.02 else -_over
		a += Vector2(out.y, -out.x) * w.round + out * clampf((0.33 - p.length()) * 6.0, -1.0, 1.0) * turns
	a *= PUSH / pow(maxf(pulls.size(), 1.0), 0.3)              # four are stronger than one, but not four times
	var thick := f.thick if f else 0.0
	var with := f.at(p / wide, false, 0.3) * wide if f else Vector2.ZERO
	a -= (u - with) * SOUP * (1.0 + thick)
	a += ((_over * -0.17 - p) * 14.0 - u * 1.5) * (1.0 - held)      # let go: it sinks down across from where it leans, and the soup only sways it. The shaft never swings round into a face
	u += a * h
	p += u * h
	var out := p.normalized()
	var room := ROOM - NEARER * maxf(0.0, out.dot(lean)) * held
	if p.length() > room:                                    # along the wall
		_bump(u.dot(out), Vector3(p.x, 0.10, p.y))
		p = out * room
		u -= out * maxf(0.0, u.dot(out))


## wood against copper. Always the same few cuts of real recordings, see assets/sound/SOURCES.md
func _bump(hard: float, at: Vector3) -> void:
	if hard > 0.22 and _hush <= 0.0:
		_hush = 0.45
		Sfx.hit("wood", "copper", pot.global_position + at + Vector3.UP * 0.45, clampf(hard * 0.7, 0.1, 0.6), 3.0)


## the shaft goes from the bowl to the hands, or over the rim
func _stand(dt: float) -> void:
	var at := pot.global_position
	var sum := Vector2.ZERO
	for who: int in pulls:
		sum += _side_of(kitchen.cooks[who]) / pulls.size()
	var swings := 0.0                                        # it comes from another side: they pull it upright first, so that it doesn't sweep through a face
	if pulls and sum.length() > 0.05:
		var to := sum.normalized()
		swings = smoothstep(0.10, 0.45, absf(_over.angle_to(to)))
		_over = _turned(_over, to, 1.0 - exp(-7.0 * dt * held * (1.0 - swings * 0.6)))
		_rest = _over.rotated(-ASIDE)
	else:
		_over = _turned(_over, _rest, 1.0 - exp(-3.0 * dt))
	held = move_toward(held, 1.0 if pulls else 0.0, dt / (0.30 if pulls else 0.45))
	var e := smoothstep(0.0, 1.0, held)
	var out := minf(sum.length(), 1.0) * (1.0 - swings) if pulls else 1.0
	lean = lean.lerp(_over * out, 1.0 - exp(-(7.0 + 8.0 * swings) * dt)) if dt > 0.0 else _over
	var l := _liquids()
	var want := 0.46
	if l and l.tops.has(pot.id) and l.tops[pot.id].visible:
		want = clampf(l.tops[pot.id].high - at.y - 0.12, RESTS + 0.01, 0.47)      # a little soup: down to the bottom
	want += 0.05 * maxf(0.0, p.dot(lean)) / ROOM
	_deep = lerpf(_deep, lerpf(RESTS, want, e), 1.0 - exp(-9.0 * dt)) if dt > 0.0 else RESTS
	var bowl := Vector3(p.x, _deep, p.y)
	var lies := Vector3(_over.x * EDGE, RIM + THICK, _over.y * EDGE)
	var hold := lean * UPRIGHT + p * 0.50
	var q := lies.lerp(Vector3(hold.x, RIM + HIGH, hold.y), e)
	q = _over_the_rim(bowl, q)
	var flat := Vector2(q.x - bowl.x, q.z - bowl.z)
	if flat.length() > 0.03:
		_yaw = lerp_angle(_yaw, atan2(flat.x, flat.y), 1.0 - exp(-20.0 * dt * minf(flat.length() * 5.0, 1.0)) if dt > 0.0 else 1.0)
	var level := Basis(Vector3.UP, _yaw)
	var b := level
	for i in 4:                                              # the shaft does not start in the middle of the bowl
		b = Basis(Quaternion(level * WAY, (q - (bowl + b * FROM)).normalized())) * level
	global_transform = Transform3D(b, at + bowl)


## a line from the bowl through `q` must not cut through the pot's wall
func _over_the_rim(bowl: Vector3, q: Vector3) -> Vector3:
	var a := Vector2(bowl.x, bowl.z)
	var d := Vector2(q.x, q.z) - a
	var far := d.length()
	if far < 0.01:
		return q
	d /= far
	var along := a.dot(d)
	var t := -along + sqrt(maxf(along * along - a.length_squared() + EDGE * EDGE, 0.0))
	var least := RIM
	for i in 2:                                              # the steeper it stands, the higher its middle has to pass over the edge
		least = RIM + 0.003 + THICK * sqrt(1.0 + pow((least - bowl.y) / maxf(t, 0.05), 2.0))
	var y := bowl.y + (q.y - bowl.y) * t / far
	return Vector3(a.x + d.x * t, least, a.y + d.y * t) if y < least and t > 0.01 else q


static func _turned(from: Vector2, to: Vector2, much: float) -> Vector2:
	return from.rotated(from.angle_to(to) * much).normalized()


## the side of the pot where this cook holds it, to the right of the cook
func _side_of(c: Cook) -> Vector2:
	var d := Vector2(c.place.x - pot.global_position.x, c.place.y - pot.global_position.z).normalized()
	return d.rotated(-BESIDE) if d != Vector2.ZERO else _over


# ---------------------------------------------------------------- where the hands sit on the shaft

## how far up the shaft, metres from its bowl. The right hand is the upper one. More cooks share it from the bottom to the top
func _along(who: int, side: float) -> float:
	var all := pulls.keys()
	all.sort()
	var n := maxi(all.size(), 1)
	var i := maxi(all.find(who), 0)
	if n == 1:
		return 0.87 if side > 0.0 else 0.57
	if n == 2:
		return 0.52 + 0.16 * i + (0.32 if side > 0.0 else 0.0)
	return 0.50 + 0.105 * i + (0.105 * n if side > 0.0 else 0.0)


## a hand on the shaft, in the world: the back of it away from the middle of the cook, the thumb towards the end of the shaft
func hand_at(c: Cook, side: float) -> Transform3D:
	return _sits(global_transform * (FROM + WAY * _along(c.peer, side)), (global_basis * WAY).normalized(), c.facing().x, side)


## the same in its own space, always at the same spot: enough to know how the fingers close
func hand_on(side: float) -> Transform3D:
	return _sits(FROM + WAY * 0.8, WAY, Vector3.RIGHT, side)


static func _sits(at: Vector3, up: Vector3, right: Vector3, side: float) -> Transform3D:
	var y := right * side + Vector3.UP * 0.35
	y = (y - up * y.dot(up)).normalized()
	var v := y.cross(up)
	const SLANT := 0.32
	var b := Basis(-side * cos(SLANT) * up - sin(SLANT) * v, y, -sin(SLANT) * up + side * cos(SLANT) * v)
	return Grips._at(b, at, Vector3(-0.004 * side, -0.0165 - THICK, -0.016))
