extends HandJob
## A small piece of dough under both flat hands. To and fro and it gets longer, a boat first and then a rope; round and round and it draws
## together into a ball. Take a boat by its end and draw outwards, and both ends become points. Hold still and lean on it, and it is pressed flat.
## A click takes it.
## The rope always lies square to the way the hands go.

const MOUSE := 0.55
const STARTS := 0.012            # so far one has to move before it begins to roll
const LONGER := 1.35             # a metre to and fro under the hands makes it e^1.35 times as long
const SHORTER := 2.6             # and a metre round and round takes as much away again
const ROUNDS := 0.07             # after such a way it has lost the shape it lay there with
const STILL := 0.65              # seconds, then it is pressed flat
const FLESH := 0.0165            # from the middle of the palm to its skin
const HALF := 0.036              # a hand is so wide, half
const KNEADED := 0.85            # a big piece is kneaded until it is this smooth, only then it is rolled
const TIPS := 0.055              # so far one draws until its ends are points
const DRAWN := 1.30              # drawing makes it at most so many times as long

enum { WAIT, ROLL, FLAT, TIP }

var _it: Item                    # a Dough at first, then a ShapedDough
var _state := WAIT
var _t := 0.0
var _went := 0.0
var _want := Vector2.ZERO        # where the player wants the hands, in the world, from above
var _soft := Vector2.ZERO
var _soft_v := Vector2.ZERO
var _at := Vector2.ZERO          # the middle of the dough
var _off := Vector2.ZERO         # the hands, from there
var _way := Vector2.ZERO         # the last movements, their direction only: to and fro is the same
var _ways := Vector3.ZERO        # x*x, x*y, y*y of the last movements: long and thin if one goes to and fro, round if round
var _apart := 0.0
var _high := 0.0
var _high_v := 0.0
var _told := 0.0
var _hiss := 0.0
var _left := Transform3D()
var _tip := 0.0                  # on which end the pointer is: 1 towards its X, -1, or 0
var _since := 0.0                # seconds since the hands began this
var _out := 0.0                  # how far they are drawn
var _out_v := 0.0
var _out_to := 0.0
var _was := Vector2.ZERO         # how long and how sharp it was before


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func title() -> String:
	return "pull" if _tip != 0.0 and _state != ROLL else "roll"


func motion() -> String:
	return "out" if _tip != 0.0 and _state != ROLL else "fro"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _bakery() == null:
		return null
	var it := hit.collider as Item
	if it == null or it.shelved or it.kind == "board":
		it = _bakery().sticks.under(hit)
	if it is ShapedDough:
		_tip = end_of(it, hit.position)
		return it if it.lies() and it.on == null and it.soft() and not Item.near_ground(it.global_position) else null
	_tip = 0.0
	return it if it is Dough and small(it) else null


## 1 or -1 if this place is on an end of it that can be drawn out: it is a boat, neither a ball nor a rope
static func end_of(s: ShapedDough, at: Vector3) -> float:
	if s.round_ < 0.8 or s.long < s.ball() * 1.25 or s.long > 0.32 or s.fat() < 0.014 or s.sharp > 0.98:
		return 0.0
	var x := (s.global_transform.affine_inverse() * at).x / (s.form.long * 0.5)
	return signf(x) if absf(x) > 0.62 else 0.0


## a piece that fits under the hands, and is dough enough to be rolled
static func small(d: Dough) -> bool:
	var g := d.grams()
	return d.lies() and not d.taken() and g > ShapedDough.LEAST and (g < ShapedDough.MOST and d.kneaded > 0.35 or g < ShapedDough.LOAF and d.kneaded > KNEADED) and d.tall > 0.014 and d.runny() < 0.5 and d.bend.is_empty() and d.pull.is_empty() and d.plies < 1.5


func begin(on: Item, at: Vector3) -> void:
	_it = on
	_state = WAIT
	_since = 1.0
	_t = 0.0
	_went = 0.0
	_at = Vector2(on.global_position.x, on.global_position.z)
	_want = Vector2(at.x, at.z)
	_soft = _want
	_soft_v = Vector2.ZERO
	_ways = Vector3.ZERO
	_way = Vector2.ZERO
	_tip = end_of(on, at) if on is ShapedDough else 0.0
	_out = 0.0
	_out_v = 0.0
	_out_to = 0.0
	if on is ShapedDough:                                    # the hands know how it lies
		var x := on.global_basis.x
		_way = Vector2(-x.z, x.x).normalized() * 0.03
		_ways = Vector3(_way.x * _way.x, _way.x * _way.y, _way.y * _way.y)
	_off = (_want - _at).limit_length(0.04)
	_apart = _spread()
	_high = _top() + 0.03
	_high_v = 0.0
	_told = 0.0
	_hiss = 0.0
	f.cook.kitchen.claim(_it)


func near() -> float:
	return 0.38


func work_at() -> Vector3:
	return Vector3(_at.x, _high, _at.y)


func _top() -> float:
	if _it is ShapedDough:
		return _it.global_position.y + _it.tall()
	return (_it as Dough).top_at(Vector3(_soft.x, 0, _soft.y))


## from the middle to each hand: side by side on something small, on a rope they part
func _spread() -> float:
	var s := _it as ShapedDough
	return 0.0 if s == null else smoothstep(0.075, 0.17, s.long) * clampf(s.long * 0.5 - 0.045, HALF + 0.004, 0.17)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if not is_instance_valid(_it) or not _it.holders.is_empty():
		h.mood = "rest"
		h.push = 0.0
		return h.aim
	_t += dt
	_since += dt
	h.reach_to = null
	h.squeeze = 0.0
	h.mood = "press"
	var by3 := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want += Vector2(by3.x, by3.z)
	var a := Glide.ease_to(_soft.x, _soft_v.x, _want.x, 0.05, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, _want.y, 0.05, dt)
	var by := Vector2(a.x, b.x) - _soft
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)
	match _state:
		WAIT:
			_went += by.length()
			_note(by)
			h.push = smoothstep(0.10, 0.32, _t)
			if _went > STARTS and _outwards():
				_state = TIP
				_since = 0.0
				(_it as ShapedDough).work(true)
				_was = Vector2((_it as ShapedDough).long, (_it as ShapedDough).sharp)
				Sfx.play("dough_pull", _it.global_position, 0.3)
			elif _went > STARTS:
				_start()
			elif _t > STILL:
				_press()
		ROLL:
			_roll(dt, by)
			h.push = 1.0
		FLAT:
			h.push = 1.0
		TIP:
			_draw_out(dt, by3)
			return _ends(dt)
	return _palms(dt)


## its end was taken, and the hand goes away from its middle
func _outwards() -> bool:
	if _tip == 0.0:
		return false
	var x := _it.global_basis.x * _tip
	return (_want - Vector2(_it.global_position.x, _it.global_position.z)).length() > 0.0 and _way.length() > 0.5 and _soft_v.normalized().dot(Vector2(x.x, x.z).normalized()) > 0.75


## Both hands draw at its ends: they get thin and pointed, and it gets a little longer. It never goes back by itself
func _draw_out(dt: float, by: Vector3) -> void:
	var s := _it as ShapedDough
	_out_to = clampf(_out_to + by.dot(s.global_basis.x * _tip), _out, TIPS * 1.6)
	var e := Glide.ease_to(_out, _out_v, _out_to, 0.09, dt)
	var more := maxf(e.x - _out, 0.0)
	_out = maxf(e.x, _out)
	_out_v = maxf(e.y, 0.0)
	s.sharp = maxf(s.sharp, lerpf(_was.y, 1.0, smoothstep(0.0, TIPS, _out)))
	s.long = maxf(s.long, minf(_was.x * lerpf(1.0, DRAWN, smoothstep(0.0, TIPS * 1.6, _out)), s.longest()))
	s.fit()
	f.hand().push = 1.0
	_told += dt
	if _told > 0.1:
		_told = 0.0
		_bakery().sticks.say(s)
	_hiss += more
	if _hiss > 0.018:
		_hiss = 0.0
		Sfx.play("dough_pull", s.global_position, 0.3)
		Sfx.buzz(5)


## each hand has one end between its fingers and its thumb
func _ends(_dt: float) -> Transform3D:
	var s := _it as ShapedDough
	f.hand().mood = "squeeze"
	var x := s.global_basis.x
	if x.dot(f.cook.facing().x) < 0.0:
		x = -x
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		var p := s.global_transform * Vector3(0, s.form.low * s.form.half.y * 2.0, 0) + x * side * (s.form.long * 0.5 - 0.016)
		var arm := f._arm(p, side)
		var z := (Vector3(arm.x, 0, arm.z).normalized() + x * side * 0.8).normalized()
		var y := (Vector3.UP + z * 0.40).normalized()
		z = (z - y * z.dot(y)).normalized()
		out.append(Transform3D(Basis(y.cross(z), y, z), p + z * 0.050 + y * lerpf(0.045, 0.020, smoothstep(0.0, 0.15, _t))))
	_left = out[1]
	return out[0]


## remembers which way the hands go, and whether round
func _note(by: Vector2) -> void:
	var l := by.length()
	if l < 1e-6:
		return
	var keep := exp(-l / 0.055)                              # the last five centimetres count
	_ways = _ways * keep + Vector3(by.x * by.x, by.x * by.y, by.y * by.y) / l
	var mid := (_ways.x + _ways.z) * 0.5
	var far := sqrt(pow((_ways.x - _ways.z) * 0.5, 2.0) + _ways.y * _ways.y)
	var a := 0.5 * atan2(2.0 * _ways.y, _ways.x - _ways.z)
	_way = Vector2.from_angle(a) * far / maxf(mid, 1e-9)      # its length: 1 straight to and fro .. 0 round and round


func _start() -> void:
	_state = ROLL
	if _it is Dough:
		var u := _way.normalized() if _way.length() > 0.01 else Vector2(0, 1)
		var q := _it.global_basis.inverse() * Vector3(-u.y, 0, u.x)
		_it = _bakery().sticks.shape(_it, Vector2(q.x, q.z))
		_at = Vector2(_it.global_position.x, _it.global_position.z)
	(_it as ShapedDough).work(true)
	_off = (_soft - _at).limit_length(0.05)
	_tip = 0.0
	Sfx.play("knead", _it.global_position, 0.3)


## held still: the hands lean on it
func _press() -> void:
	_state = FLAT
	if _it is ShapedDough:
		_it = _bakery().sticks.flat(_it)


func _roll(dt: float, by: Vector2) -> void:
	var s := _it as ShapedDough
	_note(by)
	var l := by.length()
	var straight := smoothstep(0.55, 0.85, _way.length())
	var u := _way.normalized() if _way.length() > 0.01 else Vector2(0, 1)
	# it rolls along under them, half as far as they go
	_at += by * 0.5
	_off = (_off + by * 0.5).limit_length(0.045)
	var table := f.cook.kitchen.table_at(_at)
	var in_ := table.mine(_at)
	var room := Vector2(table.half.x - minf(s.long * 0.3, 0.2) - 0.03, table.half.y - 0.05)
	_at += (table.out(in_.clamp(-room, room)) - _at) * (1.0 - exp(-6.0 * dt))
	s.global_position = Vector3(_at.x, s.global_position.y, _at.y)
	# which way it lies: square to the movement, whichever way round is nearer
	var want := Vector2(-u.y, u.x)
	var now := Vector2(s.global_basis.x.x, s.global_basis.x.z).normalized()
	if now.dot(want) < 0.0:
		want = -want
	var turn := now.angle_to(want) * (1.0 - exp(-l * straight * lerpf(60.0, 14.0, smoothstep(0.05, 0.2, s.long))))
	turn += l * (1.0 - straight) * 9.0 * signf(_ways.x + 1.0)    # round and round it spins
	s.global_basis = (Basis(Vector3.UP, -turn) * s.global_basis).orthonormalized()
	s.turned = fposmod(s.turned + by.dot(Vector2(-now.y, now.x)) * 0.5 / maxf(s.fat(), 0.005), TAU * 64.0)
	s.round_ = minf(1.0, s.round_ + l / ROUNDS * (1.0 - s.round_ * 0.6))
	s.sat *= exp(-l / 0.05)                                  # it no longer lies flat
	if straight < 0.5:                                       # and its points go in again
		s.sharp = lerpf(s.sharp, 0.5, 1.0 - exp(-l / 0.05))
	if s.slits:                                              # cuts close under the hands
		s.opened = maxf(0.0, s.opened - l / 0.06)
		if s.opened == 0.0:
			_bakery().sticks.score(s, PackedVector4Array())
	# longer or shorter
	var tight := 1.0 - 0.75 * s.tense * smoothstep(0.10, 0.22, s.long)       # just kneaded it draws back: let it rest
	var ball := s.ball()
	var most := s.longest()
	var more := l * straight * LONGER * tight * smoothstep(1.02, 0.80, s.long / most) * clampf(0.060 / ball, 0.5, 1.0)      # there is more of a big one
	if straight < 0.5:
		more = -l * (1.0 - straight * 2.0) * SHORTER
	s.long = clampf(s.long * exp(more), ball, maxf(most, ball))
	s.kneaded = minf(1.0, s.kneaded + l * 0.05)
	s.tense = minf(1.0, s.tense + l * 0.10)
	s.floury = maxf(0.0, s.floury - l * 0.05)
	s.fit()
	_told += dt
	if _told > 0.1:
		_told = 0.0
		s.look()
		_bakery().sticks.say(s)
	_hiss += l
	if _hiss > 0.075:
		_hiss = 0.0
		Sfx.play("knead", s.global_position, clampf(l / dt * 0.5, 0.08, 0.3), 1.25)
		Sfx.buzz(4)


## both palms flat on it, fingers away from you; on a rope they glide apart
func _palms(dt: float) -> Transform3D:
	var firm := f.hand().push
	_apart = lerpf(_apart, _spread(), 1.0 - exp(-8.0 * dt))
	var c := _at + _off if _state == ROLL else _soft
	var line := f.cook.facing().x
	var floor_ := _it.global_position.y
	var s := _it as ShapedDough
	if s and _apart > 0.02:                                  # along the rope, the right hand on its right end
		var x := s.global_basis.x
		line = x if x.dot(f.cook.facing().x) > 0.0 else -x
		c = _at + _off
	var e := Glide.ease_to(_high, _high_v, _top(), 0.07, dt)
	_high = e.x
	_high_v = e.y
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		var q := Vector3(c.x, 0, c.y)
		var up := 0.0
		if _apart > 0.02:
			q += line * _apart * side
		elif side > 0.0:
			q += f.cook.facing().x * 0.004
		else:                                                # a small one needs one hand, the other lies on its back
			q += f.cook.facing() * Vector3(-0.010, 0, 0.012)
			up = 0.024
		q.y = _high
		var arm := f._arm(q, side)
		var across := f.cook.facing().x * side
		var z := (Vector3(arm.x, 0, arm.z).normalized() + across * 0.22 - f.cook.facing().x * (0.55 if side < 0.0 and up > 0.0 else 0.0)).normalized()
		var y := (Vector3.UP + z * 0.05).normalized()
		z = (z - y * z.dot(y)).normalized()
		var goal := Transform3D(Basis(y.cross(z), y, z), q + z * 0.030)
		goal.origin.y = maxf(q.y + lerpf(0.032, FLESH - (0.018 if _state == FLAT and _it is Dough else 0.001), firm), floor_ + 0.0185) + up
		out.append(goal)
	_left = out[1]
	return out[0]


func left(_dt: float) -> Variant:
	if f._t < 0.15 or _state == WAIT and _tip != 0.0 or _it is Dough and _apart < 0.02 and _state != FLAT and _t < 0.2:
		return null
	var o := f.other()
	o.mood = "press" if _state != TIP else "squeeze"
	o.push = f.hand().push
	o.reach_to = null
	return _left


## quick on the dough, but not so quick from its back to its ends
func pace() -> float:
	return lerpf(0.25, 0.05, smoothstep(0.05, 0.35, _since))


func end(moved: float, seconds: float) -> void:
	_state = WAIT
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if not is_instance_valid(_it):
		return
	if _it is ShapedDough:
		var s := _it as ShapedDough
		_bakery().sticks.say(s, true)
		s.work(false)
		s.look()
	else:
		_bakery().done(_it as Dough)
	if seconds < 0.22 and moved < 0.03:
		f._start_take.call_deferred(_it)
