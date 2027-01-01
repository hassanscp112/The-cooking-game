extends HandJob
## Pulling noodles, the way it is really done, with one motion: apart and back, whichever way you move.
## First the lump is rolled under both palms into a thick rope. Then an end in each hand: they go apart, the rope swings down, slaps the
## floured table and springs back. Turn back, and the right hand gives its end to the left one, reaches down for the loop that hangs there
## and pulls that: two ropes now. And so on, 4, 8, 16 ... Let go when they are as you like them.

const MOUSE := 1.9               # metres apart for a movement as high as the picture
const ROLLING := 1.15            # metres of moving until the lump is a rope
const SHUT := 0.15               # the hands side by side
const TOUCH := 0.092             # fist against fist: there one gives its end to the other
const OPEN := 0.94               # and as far as arms go
const ENOUGH := 0.62             # shorter than this nobody can lay it double
const HIGH := 0.33               # over the table
const ASIDE := 0.11              # they meet a little at your left, so that you see the loop
const WHIP := 0.50               # this far apart they swing it down
const WHIPS := 0.54              # seconds that takes
const DOWN := 0.26               # metres
const FINEST := 0.0011           # thinner than this they snap

enum { WAIT, LAY, ROLL, LIFT, PULL, MEET, CATCH, OVER }

var _d: Item                     # a lump of dough, or a bundle that was pulled before
var _b: NoodleBundle
var _state := WAIT
var _t := 0.0
var _at := Vector3.ZERO          # in the middle between the hands, on the table
var _want := Vector2.ZERO        # how far the player has moved since the last fold
var _peak := 0.0
var _more := 0.0                 # they were this far apart already when it began
var _sep := SHUT
var _sep_v := 0.0
var _y := HIGH
var _y_v := 0.0
var _work := 0.0                 # how much was rolled, metres
var _soft := 0.0
var _soft_v := 0.0
var _heard := 0
var _whip := 9.0                 # seconds since it was swung down
var _hard := 1.0
var _off := Vector3.ZERO         # the right hand comes from the loop to where it should be
var _from := Transform3D()
var _from_left := Transform3D()
var _left := Transform3D()
var _bye := false
var _spot := Vector3.ZERO


func title() -> String:
	return "pull"


func motion() -> String:
	return "out"


func alone(t: float) -> Vector2:
	return side_to_side(t, 0.26, 2.8)


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or hit.collider is Item or (hit.normal as Vector3).y < 0.6:
		return null
	if not (held is Dough or held is NoodleBundle and held.wet < 0.1 and held.wide_ < 1.3):
		return null
	return held if f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) <= 0.0 and Noodles.at(f.cook.kitchen) else null


func begin(on: Item, at: Vector3) -> void:
	_d = on
	_b = null
	_state = WAIT
	_t = 0.0
	_want = Vector2.ZERO
	_peak = 0.0
	_more = 0.0
	_sep = SHUT
	_sep_v = 0.0
	_y = HIGH
	_y_v = 0.0
	_work = 0.0
	_soft = 0.0
	_soft_v = 0.0
	_heard = 0
	_whip = 9.0
	_off = Vector3.ZERO
	_bye = false
	_spot = at
	var c := f.cook
	var way := Vector3(at.x - c.place.x, 0, at.z - c.place.y)
	way = way.normalized() * clampf(way.length(), 0.52, 0.66)
	_at = Vector3(c.place.x + way.x, c.kitchen.top_at(Vector2(at.x, at.z)), c.place.y + way.z)
	_at += c.facing().x * _aside()
	_left = _pose(-1.0)


## A rope needs a metre of table: a little more to the right or to the left, so that it doesn't come down on a trough
func _aside() -> float:
	var x := f.cook.facing().x
	var z := f.cook.facing().z
	var k := f.cook.kitchen
	var there := []                                          # what stands about: from, to along the rope, and how much in the way
	for it in k.items:
		if it == _d or it.inside or it.holders or it.card.has("tray") or absf(it.global_position.y - _at.y) > 0.12 or it.global_position.distance_to(_at) > 1.2:
			continue
		var b := it.global_transform * it.skin.transform * it.skin.mesh.get_aabb() if it.skin else AABB(it.global_position, Vector3.ZERO)
		var from := Vector2.INF
		var to := -Vector2.INF
		for i in 8:
			var q := b.get_endpoint(i) - _at
			var u := Vector2(q.dot(x), q.dot(z))
			from = from.min(u)
			to = to.max(u)
		var deep := minf(to.y, 0.13) - maxf(from.y, -0.13)
		if deep > 0.0:
			there.append([from.x, to.x, minf(deep * 10.0, 1.0)])
	var best := INF
	var out := 0.0
	for n in 21:
		var d := (n - 10) * 0.045
		var cost := absf(d) * 0.35
		for e: float in [-0.30, 0.0, 0.30]:
			var p := _at + x * (d + e)
			cost += minf(k.table_gap(Vector2(p.x, p.z)), 0.3) * 4.0
		for t: Array in there:
			cost += maxf(minf(t[1], d + 0.40) - maxf(t[0], d - 0.40), 0.0) * t[2] * 2.0
		if cost < best:
			best = cost
			out = d
	return out


func near() -> float:
	return 0.58 if _state <= ROLL else 0.68


func work_at() -> Vector3:
	return _at + Vector3.UP * (0.06 if _state <= ROLL else 0.16)


func _go(to: int) -> void:
	_state = to
	_t = 0.0


## one hand like on a bar, the noodles go through it from thumb to little finger
func _pose(side: float) -> Transform3D:
	var across := f.cook.facing().x
	var back := f.cook.facing().z
	var swing := smoothstep(0.0, 0.32, _whip / WHIPS) * (1.0 - smoothstep(0.55, 1.0, _whip / WHIPS))      # down fast, up again
	var p := _at + across * (side * _sep * 0.5 - ASIDE * (1.0 - smoothstep(0.16, 0.52, _sep)))
	p.y += _y - DOWN * _hard * swing
	p -= back * 0.07 * _hard * sin(clampf(_whip / WHIPS, 0.0, 1.0) * TAU)      # out, and back in: like a skipping rope
	var out := smoothstep(0.3, 0.9, _sep)                    # far apart the arms come in from the side
	var y := (Vector3.UP + back * 0.12).normalized()
	var x := (across + back * side * 0.30 * out).normalized()
	x = (x - y * x.dot(y)).normalized()
	var arm := f._arm(p, side)                               # the fist looks along its arm, so that neither wrist nor elbow has to bend
	x = x.rotated(y, x.cross(y).signed_angle_to(arm - y * arm.dot(y), y) * 0.85)
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, p - b * NoodleBundle.HAND)


## a flat hand on the rope
func _palm(side: float, apart: float, fro: float, high: float) -> Transform3D:
	var across := f.cook.facing().x
	var back := f.cook.facing().z
	var q := _at + across * side * apart * 0.5 - back * fro
	var arm := f._arm(q, side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + across * side * 0.15).normalized()
	var y := (Vector3.UP + z * 0.12).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), q + Vector3.UP * (high + 0.010) + z * 0.012)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_want += drag * MOUSE
	var h := f.hand()
	h.reach_to = null
	h.push = 0.0
	if _state == WAIT:
		return _wait()
	if _state != LAY and (_b == null or not is_instance_valid(_b)):
		_state = OVER
		return h.aim
	match _state:
		LAY:
			return _lay()
		ROLL:
			return _roll(dt, drag, h)
		LIFT:
			return _lift(dt, h)
		CATCH:
			return _catch(dt, h)
	h.mood = "fist"
	return _pull(dt)


# ---------------------------------------------------------------- the lump becomes a rope

## it is still in the right hand, the left comes to it
func _wait() -> Transform3D:
	var across := f.cook.facing().x
	if (_want.length() > 0.05 or _bye) and _t > 0.10:
		_want = Vector2.ZERO
		if _d is NoodleBundle:
			_again()
			return _pose(1.0)
		_from = f.hand().held.global_transform if f.hand().held else f.hand().aim
		_go(LAY)
		return _lay()
	var grip := f.hand().leads()
	var b := _pose(1.0).basis * grip.basis.inverse()
	_left = _pose(-1.0)
	_left.origin -= across * 0.06
	return Transform3D(b, _at + Vector3.UP * (HIGH - 0.06) + across * 0.04 - b * grip.origin)


## down onto the flour, and the left hand on it
func _lay() -> Transform3D:
	var e := smoothstep(0.0, 0.24, _t)
	var to := Transform3D(Basis(Vector3.UP, f.cook.yaw), _at + Vector3.UP * 0.004)
	var o := f.other()
	o.push = 0.0
	_left = _palm(-1.0, 0.16, 0.0, lerpf(0.16, 0.075, e))
	if _t < 0.25:
		return _from.interpolate_with(to, e)
	_start()
	return _roll(0.0, Vector2.ZERO, f.hand())


func _start() -> void:
	var k := f.cook.kitchen
	var n := Noodles.at(k)
	var id := k.new_id()
	var d := _d as Dough
	var salt: float = d.mix.get("~salt", 0.0)
	f._bare = true                                           # the lump is gone from the hand, and the work goes on
	n.say("pull", [id, d.id, [1, 0.17, d.grams(), salt, clampf(d.floury * 0.5 + 0.15, 0.0, 1.0), 1.0, 0.0, 0.0, k.me(), 0, NoodleBundle.ROLLED]])
	_b = k.thing(id)
	f.over = _b
	_d = null
	_go(ROLL)
	n.strew(_at, f.cook.facing().x, 0.55)
	Sfx.play("flop", _at, 0.5, 0.8)
	Sfx.buzz(12)


## under both palms, to and fro, and they go outwards: the more you move, the longer it gets
func _roll(dt: float, drag: Vector2, h: Hand) -> Transform3D:
	_work += drag.length() * MOUSE
	if _bye:                                                 # let go early: it is finished anyway
		_work += dt * 2.6
	var e := Glide.ease_to(_soft, _soft_v, minf(_work, ROLLING), 0.16, dt)
	_soft = e.x
	_soft_v = e.y
	var done := _soft / ROLLING
	var apart := lerpf(_b.lump(), NoodleBundle.ROPE, done) * NoodleBundle.PALMS
	var fro := 0.052 * sin(done * TAU * 2.0)
	var press := smoothstep(0.0, 0.10, _t)
	h.mood = "press"
	h.push = press * 0.7
	var high := 2.0 * _b.rope_r()
	_sep = NoodleBundle.ROPE * 0.96
	_sep_v = 0.0
	_left = _palm(-1.0, apart, fro, high)
	if int(done * 4.0) > _heard:
		_heard = int(done * 4.0)
		Sfx.play("knead", _at, 0.45, 1.05)
		Sfx.buzz(6)
	if done > 0.985:
		_from = _palm(1.0, apart, fro, high)
		_from_left = _left
		_want = Vector2.ZERO
		_go(LIFT)
		return _from
	return _palm(1.0, apart, fro, high)


## the hands go to its ends, close, and it comes up
func _lift(dt: float, h: Hand) -> Transform3D:
	var up := smoothstep(0.16, 0.42, _t)
	_y = lerpf(_b.rope_r() + 0.045, HIGH - 0.02, up) if _b.stage == NoodleBundle.ROLLED or up < 1.0 else HIGH - 0.02
	_y_v = 0.0
	var to := smoothstep(0.0, 0.16, _t)
	h.mood = "squeeze" if _t < 0.12 else "fist"
	h.push = to
	if _t > 0.15 and _b.stage == NoodleBundle.ROLLED:
		Noodles.at(f.cook.kitchen).say("up", [_b.id, snappedf(_b.long, 0.001)])
		Sfx.play("dough_pull", _at, 0.35)
	_left = _from_left.interpolate_with(_pose(-1.0), to)
	if _t > 0.42:
		_more = _sep - SHUT
		var want := _want                                    # who is quick is ahead of it
		_begin_pull()
		_want = want
	return _from.interpolate_with(_pose(1.0), to)


## a bundle from before: it hangs between both hands again
func _again() -> void:
	f._bare = true
	_b = _d as NoodleBundle
	_d = null
	Noodles.at(f.cook.kitchen).say("again", [_b.id])
	f.over = _b
	_begin_pull()


# ---------------------------------------------------------------- pulling

func _begin_pull() -> void:
	_want = Vector2.ZERO
	_peak = 0.0
	_whip = 9.0
	_go(PULL)


func _pull(dt: float) -> Transform3D:
	var far := _want.length()
	var goal := SHUT
	if _state == PULL:
		_peak = maxf(_peak, far)
		goal = SHUT + minf(_more + far, OPEN - SHUT)
		if _bye or far < _peak * 0.6 and _peak > 0.12:
			_go(MEET)
			_more = 0.0
	if _state == MEET:
		goal = TOUCH - 0.02
	var stiff := lerpf(0.62, 0.34, clampf(log(_b.count) / log(2.0) / 4.0, 0.0, 1.0))      # a thick rope of dough takes its time
	var was := _sep
	var e := Glide.ease_to(_sep, _sep_v, goal, stiff if goal > _sep else 0.32, dt)
	_sep = e.x
	_sep_v = e.y
	if was < WHIP and _sep >= WHIP and _state == PULL and _whip > WHIPS:      # now: down with it
		_whip = 0.0
		_hard = clampf(_sep_v / 1.1, 0.55, 1.0)
		Sfx.play("dough_pull", _at + Vector3.UP * HIGH, 0.35)
	_whip += dt
	var up := HIGH + 0.05 * smoothstep(0.24, 0.46, _sep) - 0.05 * smoothstep(0.6, 0.9, _sep)
	var u := Glide.ease_to(_y, _y_v, up, 0.20, dt)
	_y = u.x
	_y_v = u.y
	_off *= exp(-8.0 * dt)
	if _state == MEET and _sep < TOUCH + 0.012:
		_together()
	_left = _pose(-1.0)
	var r := _pose(1.0)
	r.origin += _off
	return r


## the hands meet: the left one takes both ends
func _together() -> void:
	if _bye:
		_finish()
		return
	_want = Vector2.ZERO
	if _b.long > ENOUGH:
		Noodles.at(f.cook.kitchen).say("give", [_b.id])
		_from = _pose(1.0)
		_go(CATCH)
	else:
		_begin_pull()


## the right one goes down for the loop and closes round it
func _catch(dt: float, h: Hand) -> Transform3D:
	var u := Glide.ease_to(_y, _y_v, HIGH + 0.03, 0.20, dt)
	_y = u.x
	_y_v = u.y
	_left = _pose(-1.0)
	var s := _b.strands
	var loop := Vector3.ZERO
	for g in s.live:
		loop += s.p[g * Strands.N + Strands.N / 2]
	loop /= s.live
	loop.y = maxf(loop.y, _at.y + 0.042)
	var e := smoothstep(0.02, 0.26, _t)
	h.mood = "rest" if _t < 0.20 else "fist"
	h.push = 0.0
	var pose := _pose(1.0)
	var to := pose
	to.origin = loop - pose.basis * NoodleBundle.HAND + f.cook.facing().x * 0.012
	var now := _from.interpolate_with(to, e)
	now.origin += f.cook.facing().x * 0.05 * sin(e * PI)     # round the noodles, not through them
	if _t > 0.30:
		_sep = maxf(absf((loop - _pose(-1.0) * NoodleBundle.HAND).dot(f.cook.facing().x)), TOUCH)
		_sep_v = 0.0
		_off = now.origin - _pose(1.0).origin
		var want := _want
		Noodles.at(f.cook.kitchen).say("fold", [_b.id, _b.count * 2, snappedf(_b.long * 0.5, 0.001)])
		_begin_pull()
		_want = want
		_more = 0.0
	return now


func left(_dt: float) -> Variant:
	var o := f.other()
	o.reach_to = null
	o.mood = "rest" if _state == WAIT else "press" if _state in [LAY, ROLL] else f.hand().mood if _state == LIFT else "fist"
	o.push = f.hand().push if _state in [ROLL, LIFT] else 0.0
	return _left


func end(moved: float, _seconds: float) -> void:
	if _state == WAIT:
		_state = OVER
		if moved < 0.05 and is_instance_valid(_d):           # a click: it is put down here
			f._spot = _spot
			f._place_for = Vector3.INF
			f._find_place()
			if f._place_ok:
				f._start_put.call_deferred()
		return
	_bye = true


func _finish() -> void:
	_state = OVER
	if not is_instance_valid(_b):
		return
	var k := f.cook.kitchen
	var h := f.hand()
	Noodles.at(k).say("hold", [_b.id, _b.count, snappedf(_b.long, 0.001)])
	_b.global_transform = Transform3D(Basis(Vector3.UP, f.cook.yaw), h.aim * NoodleBundle.HAND - Vector3.UP * 0.026)
	k.grab(h, _b, _b.global_transform.affine_inverse() * h.aim)


func busy() -> bool:
	return _state != OVER
