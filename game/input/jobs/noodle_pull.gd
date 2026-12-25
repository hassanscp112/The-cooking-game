extends HandJob
## Pulling noodles out of a lump of dough: the hands go apart as you move, whichever way, and come together when you turn back.
## There the bundle is laid double and its loop slaps the table: twice as many, half as thick. Let go when they are as you like them.

const MOUSE := 1.9               # metres apart for a movement as high as the picture
const SHUT := 0.15               # the hands side by side
const TOUCH := 0.088             # fist against fist: there it is laid double
const OPEN := 0.92               # and as far as arms go
const ENOUGH := 0.62             # shorter than this nobody can lay it double
const HIGH := 0.31               # over the table
const LOW := 0.20                # that far down when they meet: the loop has to hit the table
const FINEST := 0.0011           # thinner than this they snap

enum { WAIT, PULL, MEET, OVER }

var _d: Dough
var _b: NoodleBundle
var _state := WAIT
var _t := 0.0
var _at := Vector3.ZERO          # in the middle between the hands, on the table
var _want := Vector2.ZERO        # how far the player has moved since the last fold
var _peak := 0.0
var _sep := SHUT
var _sep_v := 0.0
var _y := HIGH
var _y_v := 0.0
var _dip := 0.0                  # the left hand goes down for the loop
var _left := Transform3D()
var _bye := false


func title() -> String:
	return "pull"


func motion() -> String:
	return "out"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Dough or hit.is_empty() or hit.collider is Item or (hit.normal as Vector3).y < 0.6:
		return null
	return held if f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) <= 0.0 and Noodles.at(f.cook.kitchen) else null


func begin(on: Item, at: Vector3) -> void:
	_d = on
	_b = null
	_state = WAIT
	_t = 0.0
	_want = Vector2.ZERO
	_peak = 0.0
	_sep = SHUT
	_sep_v = 0.0
	_y = HIGH
	_y_v = 0.0
	_dip = 0.0
	_bye = false
	_spot = at
	var c := f.cook
	var way := Vector3(at.x - c.place.x, 0, at.z - c.place.y)
	way = way.normalized() * clampf(way.length(), 0.52, 0.66)
	_at = Vector3(c.place.x + way.x, c.kitchen.top_at(Vector2(at.x, at.z)), c.place.y + way.z)
	_left = _pose(-1.0)


var _spot := Vector3.ZERO


func near() -> float:
	return 0.72


func work_at() -> Vector3:
	return _at + Vector3.UP * 0.20


## one hand like on a bar, the noodles go through it from thumb to little finger
func _pose(side: float) -> Transform3D:
	var across := f.cook.facing().x
	var back := f.cook.facing().z
	var p := _at + across * side * _sep * 0.5 + Vector3.UP * _y
	if side < 0.0:
		p += Vector3.DOWN * _dip
	var out := smoothstep(0.3, 0.9, _sep)                      # far apart the arms come in from the side
	var y := (Vector3.UP + back * 0.45).normalized()
	var x := (across + back * side * 0.30 * out).normalized()
	x = (x - y * x.dot(y)).normalized()
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, p - b * NoodleBundle.HAND)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_want += drag * MOUSE
	if _state == WAIT:
		return _wait()
	var h := f.hand()
	h.mood = "fist"
	h.reach_to = null
	h.push = 0.0
	if _b == null or not is_instance_valid(_b):
		_state = OVER
		return h.aim
	var far := _want.length()
	var goal := SHUT
	if _state == PULL:
		_peak = maxf(_peak, far)
		goal = SHUT + minf(far, OPEN - SHUT)
		if _bye or far < _peak * 0.6 and _peak > 0.12:
			_state = MEET
			_t = 0.0
	if _state == MEET:
		goal = TOUCH - 0.02
	var stiff := lerpf(0.75, 0.34, clampf(log(_b.count) / log(2.0) / 4.0, 0.0, 1.0))      # a thick rope of dough takes its time
	var e := Glide.ease_to(_sep, _sep_v, goal, stiff if goal > _sep else 0.30, dt)
	_sep = e.x
	_sep_v = e.y
	var u := Glide.ease_to(_y, _y_v, lerpf(LOW, HIGH, smoothstep(0.2, 0.7, _sep)) if not _bye else HIGH, 0.24, dt)
	_y = u.x
	_y_v = u.y
	_dip = move_toward(_dip, 0.0, dt * 0.7)
	if _state == MEET and _sep < TOUCH + 0.012:
		_together()
	_left = _pose(-1.0)
	return _pose(1.0)


## the hands meet
func _together() -> void:
	var n := Noodles.at(f.cook.kitchen)
	if _bye:
		_finish()
		return
	if _b.long > ENOUGH:
		n.say("fold", [_b.id, _b.count * 2, snappedf(_b.long * 0.5, 0.001)])
		_dip = 0.09
	_want = Vector2.ZERO
	_peak = 0.0
	_state = PULL
	_t = 0.0


## the lump is still in the right hand, the left comes to it
func _wait() -> Transform3D:
	var across := f.cook.facing().x
	if _want.length() > 0.05 and _t > 0.10:
		_start()
		return _pose(1.0)
	var p := _at + Vector3.UP * (HIGH - 0.03)
	var grip := f.hand().grip
	var b := _pose(1.0).basis * grip.basis.inverse()
	_left = _pose(-1.0)
	_left.origin -= across * 0.06
	return Transform3D(b, p + across * 0.06 + _pose(1.0).basis * Vector3.ZERO - b * grip.origin)


func _start() -> void:
	var k := f.cook.kitchen
	var id := k.new_id()
	var grams := _d.amount() * 1.15e6
	f._bare = true                                           # the lump is gone from the hand, and the work goes on
	Noodles.at(k).say("pull", [id, _d.id, [1, SHUT * 1.1, grams, 0.0, clampf(_d.floury + 0.4, 0.0, 1.0), 1.0, 0.0, 0.0, k.me(), 0]])
	_b = k.thing(id)
	f.over = _b
	_d = null
	_want = Vector2.ZERO
	_peak = 0.0
	_state = PULL
	Sfx.play("knead", _at + Vector3.UP * HIGH, 0.6)


func left(_dt: float) -> Variant:
	var o := f.other()
	o.mood = "fist" if _state != WAIT else "rest"
	o.reach_to = null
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
