class_name Stride
extends RefCounted
## How a cook gets around: fast, never tired, and it stops where you mean to. The view itself stays steady; what is funny happens to bodies.
## Hassan about the first numbers: "a bit too much funky". Since then it hardly slides, and the hands sway a third as much.
## Everything that can be tuned stands here at the top.

const RUN := 3.9                 # metres a second
const SPRINT := 5.6
const AT_WORK := 2.7             # along the table and around the pots, so you stop where you mean to
const GRIP := 42.0               # how hard feet push off and brake, metres a second, every second
const SLIPPERY := 34.0           # the same at full sprint: about half a metre until you stand
const IN_AIR := 18.0             # and what you can still change in the air
const JUMP := 0.58               # metres: high enough for a log
const FALL := 15.0               # how fast you come down again. The world's own 9.8 feels like floating
const WIDE := 0.27               # half a cook: two of them don't fit into one place
const BUMP := 2.4                # from this speed on, running into a friend sends them off
const SHOVE := 4.6               # how fast they go when you shove them on purpose
const HOP := 1.5                 # and how fast up
const ROUND := 3.6               # metres one goes round what is in the way by oneself: the bay between two things, a fire
const AFAR := -0.42              # looking further down than this you are at work, not on your way
const FEEL := 0.06               # metres: so far the feet feel ahead

# how much the hands feel of it: they lag behind when you start, and swing on when you stop
const SWAY := 0.17
const SPRING := 16.0
const SETTLE := 1.35             # how soon the swinging dies out: 2 is no swinging at all, 1 goes on for a while
const MOST := 0.045              # metres, never further
const LEAN := 3.4                # radians for a metre of sway: a brimful bowl slops a little
const BOB := 0.005               # metres, up and down with the steps

var v := Vector2.ZERO            # over the ground, metres a second, x and z
var up := 0.0                    # and upwards
var feet := 0.0                  # how high the feet are
var standing := true
var slip := 0.0                  # 0..1 how much you slide right now
var sway := Vector3.ZERO         # how far the hands are off, seen from the body
var _sway_v := Vector3.ZERO
var _steps := 0.0
var _jump := 0.0                 # pressed a moment ago, seconds left
var _ledge := 0.0                # stood on something a moment ago, the same
var _side := 0                   # caught, and going round it now: 1 turns one way, -1 the other
var _pace := 0.0                 # metres a second you really get, whatever you want
var _turn := 0.0                 # and how far it has turned away from where you want to go
var _went := 0.0                 # so far already
var _clear := 0.0                # and so far straight ahead since
var _still := 0.0                # seconds that something has been in the way
var _no := Vector2.ZERO          # there was no way round in this direction: not asked again until you turn or have moved
var _no_at := Vector2.INF
var _hit := {}                   # friends just bumped into: seconds until it counts again


func jump() -> void:
	_jump = 0.12


## a friend's push, metres a second
func shoved(push: Vector2) -> void:
	v += push
	if standing:
		up = maxf(up, HOP)
		standing = false


var led := false                 # a job takes you to the place where you stand for it: a friend who only stands there makes room


## with my own feet, not only pushed aside
func walks() -> bool:
	return led or v.length() > 0.4


## one drawn frame. `way`: where you want to go, seen from your body, length 0..1
func frame(c: Cook, way: Vector2, sprint: bool, dt: float) -> void:
	if dt <= 0.0:
		return
	var k := c.kitchen
	var speed := (SPRINT if sprint and way.y < 0.3 else AT_WORK if k.by_work(c.place, 0.45) else RUN) * Clearing.pace(c.place, feet)      # water and logs slow you down
	var f := c.facing() * Vector3(way.x, 0, way.y)
	var want := _round(c, Vector2(f.x, f.z).limit_length(1.0) * speed, dt)
	var was := Vector3(v.x, up, v.y)
	var fast := smoothstep(RUN + 0.2, SPRINT, v.length())
	var ahead := v.normalized().dot(want.normalized()) if want != Vector2.ZERO else 0.0
	var hold := lerpf(GRIP, SLIPPERY, fast * (1.0 - clampf(ahead, 0.0, 1.0) * 0.5)) if standing else IN_AIR
	v += (want - v).limit_length(hold * dt)
	slip = clampf((want - v).length() / 4.0, 0.0, 1.0) * fast if standing else 0.0
	_go(c, dt)
	_rise(c, dt)
	_feel(c, Vector3(v.x, up, v.y) - was, dt)


## Things that stand close together hold you in the bay between them, although each alone would let you slide past. Then the feet find the way round
## by themselves, along the edge, as long as you want to go on. Whoever looks down at their work or stands at the counter stays there
func _round(c: Cook, want: Vector2, dt: float) -> Vector2:
	if want.length() < 0.5 or not standing or c.pitch < AFAR:
		_side = 0
		_still = 0.0
		return want
	var dir := want.normalized()
	if _side == 0:
		_still = _still + dt if _pace < want.length() * 0.15 else 0.0
		if _still < 0.08 or _no.dot(dir) > 0.985 and _no_at.distance_to(c.place) < 0.10:
			return want
		_still = 0.0
		_side = _shorter(c, dir)
		_went = 0.0
		_clear = 0.0
		_turn = 0.0
		_no = dir
		_no_at = c.place
		if _side == 0:
			return want
	var turned := _no.dot(dir) < 0.7                         # you want to go somewhere else. Slowly, as one keeps looking at the same thing, is no matter
	_no = _no.lerp(dir, 1.0 - exp(-6.0 * dt)).normalized()
	_turn = _feel_way(c, c.place, dir, _side, _turn, want.length() * dt)
	_went += _pace * dt
	_clear = _clear + _pace * dt if _turn == 0.0 else 0.0
	if is_inf(_turn) or _went > ROUND * 1.3 or _clear > 0.5 or turned:
		_side = 0
		return want
	return want.rotated(_turn * _side)


## which side is the shorter way round. 0: you stand at the counter, or both ways are too long
func _shorter(c: Cook, dir: Vector2) -> int:
	var cart := c.kitchen.tables[0]                          # there one also looks at the travelers and not only down at one's hands
	if cart.gap(c.place) < 0.42 and absf(cart.mine(c.place).x) < cart.half.x:
		return 0
	var best := 0
	var least := ROUND
	for side: int in [1, -1]:
		var p := c.place
		var far := 0.0
		var free := 0
		var turn := 0.0
		while far < ROUND and free < 9:
			turn = _feel_way(c, p, dir, side, turn, FEEL)
			if is_inf(turn):
				break
			free = free + 1 if turn == 0.0 else 0
			p = _goes(c, p, p + dir.rotated(turn * side) * FEEL)
			far += FEEL
		if free < 9:
			continue
		if far < least:
			best = side
			least = far
	return best


## where one gets to who wants to go from here to there. In VR one gets closer to things: vr/cook.gd
func _goes(c: Cook, from: Vector2, to: Vector2) -> Vector2:
	return c.kitchen.way_for(from, to, feet)


## Along the edge of what is in the way: how far one has to turn to this side to get on. `last`: how far it was a moment ago
func _feel_way(c: Cook, p: Vector2, dir: Vector2, side: int, last: float, step: float) -> float:
	var turn := maxf(0.0, last - 0.8)
	while turn < 3.6:
		var way := dir.rotated(turn * side)
		if (_goes(c, p, p + way * step) - p).dot(way) > step * 0.8:
			return turn
		turn += 0.2
	return INF


func _go(c: Cook, dt: float) -> void:
	if v.length() < 0.01:
		v = Vector2.ZERO
	var on := c.place + v * dt
	var to := _friends(c, c.kitchen.way_for(c.place, on, feet), dt)
	to = on + (to - on).limit_length(9.0 * dt)                # off a log you slip, you don't jump
	var real := (to - c.place) / dt
	c.place = to
	_pace = real.length()
	if real.length() < v.length():                            # along the wall, not into it
		v = v.lerp(real, 1.0 - exp(-30.0 * dt))


## friends are not air: you push each other aside, and at speed one of you flies
func _friends(c: Cook, to: Vector2, dt: float) -> Vector2:
	for who: int in _hit.keys():
		_hit[who] -= dt
		if _hit[who] <= 0.0:
			_hit.erase(who)
	for o: Cook in c.kitchen.cooks.values():
		if o == c or absf(o.head.y - c.head.y) > 1.2:
			continue
		var d := to - o.place
		var far := d.length()
		if far >= WIDE * 2.0:
			continue
		if not walks() and not o.news.get("walks", false) and c.peer < o.peer:        # both only stand: one of them stays. Each sees the other a moment late, and if both gave way they could run off together
			continue
		if led and not o.news.get("walks", false) and Hand.MOODS.find("busy") not in o.news.get("mood", []):      # you go on, and it gives way on its own machine, or both would stop where they touch
			continue
		var away := d / far if far > 0.01 else Vector2.from_angle(float(c.seat) * 2.0)
		var closing := -v.dot(away)
		to = to.lerp(o.place + away * WIDE * 2.0, 1.0 - exp(-18.0 * dt))
		if closing > BUMP and not _hit.has(o.peer):
			_hit[o.peer] = 0.5
			c.kitchen.shove(o, -away * closing * 0.6)
			v += away * closing * 1.1
		elif closing > 0.0:
			v += away * closing * minf(1.0, dt * 12.0)
	for part: Node in c.kitchen.who("people"):                 # nobody walks through a traveler either, or into a horse's hood: you go round them
		for p: Vector4 in part.people():
			var d := to - Vector2(p.x, p.y)
			var far := d.length()
			if far < p.z and far > 0.01:
				to = to.lerp(Vector2(p.x, p.y) + d / far * p.z, 1.0 - exp(-18.0 * dt))
				v += d / far * maxf(0.0, -v.dot(d / far))
	return c.kitchen.way_for(c.place, to, feet)


func _rise(c: Cook, dt: float) -> void:
	var floor_y := c.kitchen.ground_for(c.place, feet)
	_jump = maxf(0.0, _jump - dt)
	_ledge = 0.1 if standing else maxf(0.0, _ledge - dt)
	if _jump > 0.0 and _ledge > 0.0:
		_jump = 0.0
		_ledge = 0.0
		up = sqrt(2.0 * FALL * JUMP)
		standing = false
		Sfx.play("step", Vector3(c.place.x, feet, c.place.y), 1.0, 1.15)
	if standing:
		if floor_y < feet - (0.30 if VillageLand.deck(c.place, feet) > -INF else 0.14):      # stepped off a log. Down a stair the feet are a little behind, and stay on it
			standing = false
			up = 0.0
		else:
			feet = lerpf(feet, floor_y, 1.0 - exp(-22.0 * dt))
	if not standing:
		up -= FALL * dt
		feet += up * dt
		if feet <= floor_y and up <= 0.0:
			Sfx.play("plank" if VillageBridges.underfoot(c.place) else "step", Vector3(c.place.x, feet, c.place.y), clampf(-up * 0.35, 0.5, 1.6), 0.85)
			feet = floor_y
			up = 0.0
			standing = true


## the hands are heavy: they come along a moment later
func _feel(c: Cook, push: Vector3, dt: float) -> void:
	var h := minf(dt, 0.033)
	_sway_v -= c.facing().inverse() * push.limit_length(6.0) * SWAY
	_sway_v += (-sway * SPRING * SPRING - _sway_v * SPRING * SETTLE) * h
	sway = (sway + _sway_v * h).limit_length(MOST)
	if standing:
		_steps = fposmod(_steps + v.length() * h / 1.5, 1.0)


## how far off a hand is: x and z against the push, y with the steps
func off(side: float) -> Vector3:
	var much := clampf(v.length() / RUN, 0.0, 1.5) * float(standing)
	var s := _steps * TAU
	return sway + Vector3(sin(s) * 0.7, absf(cos(s + side)) - 0.6, 0.0) * BOB * much


## and how it leans
func tilt() -> Basis:
	var level := Vector3(sway.x, 0, sway.z)
	var l := level.length()
	return Basis(Vector3.UP.cross(level / l), minf(l * LEAN, 0.42)) if l > 0.001 else Basis()
