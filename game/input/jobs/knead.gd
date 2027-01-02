extends HandJob
## Kneading, the way it is done: lean on the dough and push it away, take the far edge and fold it back over, push again.
## The player only moves to and fro, whichever way: out from the middle and back again, and the hands take that edge along.

const MOUSE := 0.55              # metres for a movement as high as the picture
const OVER := 0.035              # so far past the edge the hand goes
const APART := 0.042             # from the middle of the work to the middle of each hand
const BACK := 0.012              # coming back by this much takes the edge along; going out again by as much lets go of it
const PUSH := 0.030              # after a push at least so long
const TURN := 1.25               # radians the dough is turned after every fold, so that it stays round
const GAIN := 1.7                # the edge comes further than the hand moves: the arms are quicker than a mouse

enum { PRESS, FOLD, SINK }

var _d: Dough
var _state := PRESS
var _t := 0.0                    # seconds in this state
var _want := Vector2.ZERO        # where the player wants the hand, in the world, seen from above
var _soft := Vector2.ZERO
var _soft_v := Vector2.ZERO
var _high := 0.0
var _high_v := 0.0
var _peak := 0.0                 # how far out over the edge it was
var _from := INF                 # and how near the middle that push began
var _way := Vector2.ZERO         # and which way
var _by := 0.0
var _most := 0.0
var _told := 0.0
var _left := Transform3D()       # where the other hand is to be
var _over := false               # let go: it only finishes the fold


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node("Bakery")


func title() -> String:
	return "knead"


func knows_its_way() -> bool:
	return f.state == f.WORK


## how the player moves, for the little moving picture: away and back
func motion() -> String:
	return "fro"


func alone(t: float) -> Vector2:
	return away_and_back(t, 0.55)


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Dough or not hit.collider.lies() or hit.collider.taken():
		return null
	var d: Dough = hit.collider                               # a thin sheet is taken by its edge
	return d if d.tall > 0.016 or d.press_here(hit.position) else null


func begin(on: Item, at: Vector3) -> void:
	_d = on
	_want = Vector2(at.x, at.z)
	_soft = _want
	_soft_v = Vector2.ZERO
	_high = _d.top_at(at)
	_high_v = 0.0
	_left = _pose(at + Vector3.UP * 0.04, -1.0, 0.0, 0.03, 0.0)
	_over = false
	_go(PRESS)
	f.cook.kitchen.claim(_d)


func _go(to: int) -> void:
	_state = to
	_t = 0.0
	_peak = 0.0
	_from = INF


func near() -> float:
	return 0.46


func work_at() -> Vector3:
	return _d.global_position if is_instance_valid(_d) else f._spot


func _middle() -> Vector2:
	return Vector2(_d.global_position.x, _d.global_position.z)


## a way seen from above, from the world into the dough's own space
func _in(way: Vector2) -> Vector2:
	var q := _d.global_basis.inverse() * Vector3(way.x, 0, way.y)
	return Vector2(q.x, q.z).normalized()


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if not is_instance_valid(_d) or not _d.lies():             # a friend took it away
		h.mood = "rest"
		h.push = 0.0
		return h.aim
	_t += dt
	h.reach_to = null
	h.squeeze = 0.0
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want += Vector2(by.x, by.z)
	match _state:
		PRESS:
			return _press(dt, h)
		FOLD:
			return _fold(dt, h)
	return _sink(dt, h)


func _round_off(dt: float) -> void:                          # a mouse moves in little steps, a hand doesn't
	var a := Glide.ease_to(_soft.x, _soft_v.x, _want.x, 0.10, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, _want.y, 0.10, dt)
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)


func _press(dt: float, h: Hand) -> Transform3D:
	var firm := smoothstep(0.12, 0.34, _t)
	h.mood = "press"
	h.push = firm
	var c := _middle()
	var v := _want - c
	var far := v.length()
	if far > 0.01:
		var edge := _d.edge_at(_in(v))
		v = v.limit_length(edge + OVER)
		_want = c + v
		far = v.length()
		if far > _peak:
			_peak = far
			_way = v / far
		elif _peak - v.dot(_way) > BACK and _t > 0.12:
			if _peak > edge * 0.45 and _peak - _from > PUSH:
				_begin_fold()
				return _fold(dt, h)
			_peak = far                                       # just to and fro: it is only pressed
			_from = far
		_from = minf(_from, far)
	_round_off(dt)
	return _palms(dt, firm)


## both hands side by side, their weight on the heels
func _palms(dt: float, firm: float) -> Transform3D:
	var out: Array[Transform3D] = []
	var across := f.cook.facing().x
	var apart := clampf(_d.radius * 0.5, 0.030, APART)
	var p := Vector3(_soft.x, 0, _soft.y)
	var e := Glide.ease_to(_high, _high_v, (_d.top_at(p + across * apart) + _d.top_at(p - across * apart)) * 0.5, 0.12, dt)
	_high = e.x
	_high_v = e.y
	for side: float in [1.0, -1.0]:
		var q := p + across * apart * side
		q.y = _high
		var arm := f._arm(q, side)
		var z := (Vector3(arm.x, 0, arm.z).normalized() + across * side * 0.25).normalized()
		var y := (Vector3.UP + z * 0.10 + across * side * 0.06).normalized()
		z = (z - y * z.dot(y)).normalized()
		var goal := Transform3D(Basis(y.cross(z), y, z), q + z * 0.030)
		goal.origin.y = maxf(q.y + lerpf(0.030, 0.0165 - 0.020, firm), _d.floor_y() + 0.0185)      # weight goes into it; how far it gives is the dough's business
		out.append(goal)
	_left = out[1]
	return out[0]


func left(_dt: float) -> Variant:
	if f._t < 0.15:                                          # it may be only a click, that takes the dough: the other hand waits and sees
		return null
	var o := f.other()
	o.mood = f.hand().mood
	o.push = f.hand().push
	o.reach_to = null
	return _left


func _begin_fold() -> void:
	_bakery().act(_d, "edge", [_in(_way).x, _in(_way).y])
	_go(FOLD)
	_by = 0.0
	_most = 0.0
	_told = 0.0
	_peak = _want.dot(_way) + BACK


func _fold(dt: float, h: Hand) -> Transform3D:
	if _d.bend.is_empty():                                   # a friend pressed it flat under the hand meanwhile
		_high = h.aim.origin.y - 0.02
		_high_v = 0.0
		_go(SINK)
		return _sink(dt, h)
	h.mood = "steady"
	h.push = 0.0
	_by = clampf((_peak - _want.dot(_way)) * GAIN, 0.0, _d.fold_most())
	_most = maxf(_most, _by)
	_d.fold_to(_by * smoothstep(0.04, 0.22, _t))
	_told += dt
	if _told > 0.08:
		_told = 0.0
		_bakery().tell(_d, "by", [snappedf(_by, 0.0005)])
	var e := _d.held_edge()
	var p: Vector3 = _d.global_transform * (e[0] as Vector3)
	_soft = Vector2(p.x, p.z)
	_soft_v = Vector2.ZERO
	var goal := _pose(p, 1.0, 0.35, 0.052, 0.022)
	_left = _pose(p, -1.0, 0.35, 0.052, 0.022)
	if _over or _by >= _d.fold_most() * 0.90 or _most - _by > BACK * GAIN:
		_let()
	return goal


func _let() -> void:
	_bakery().act(_d, "let", [snappedf(_by, 0.0005), TURN if _by > 0.04 else 0.0])
	_high = f.hand().aim.origin.y - 0.02
	_high_v = 0.0
	_go(SINK)


## it sinks down onto the rest, and the hand is on its way to the next push
func _sink(dt: float, h: Hand) -> Transform3D:
	h.mood = "press"
	h.push = 0.0
	if _d.bend.is_empty() and _t > 0.30:
		_high = _d.top_at(Vector3(_soft.x, 0, _soft.y)) + 0.02
		if not _over:
			_go(PRESS)
	var c := _middle()
	_want = c + (_want - c).limit_length(_d.radius)
	_round_off(dt)
	var p := Vector3(_soft.x, _d.global_position.y + _d.tall * 1.6 + 0.035, _soft.y)
	var round_ := sin(clampf(_t / 0.45, 0.0, 1.0) * PI) * 0.8       # they turn it on the way
	_left = _pose(p, -1.0, 0.0, 0.03, 0.0, round_)
	return _pose(p, 1.0, 0.0, 0.03, 0.0, round_)


## one hand over p, its back tilted towards the wrist by `lean`
func _pose(p: Vector3, side: float, lean: float, back: float, up: float, round_ := 0.0) -> Transform3D:
	var across := f.cook.facing().x * side
	p += across.rotated(Vector3.UP, round_) * (APART + absf(round_) * 0.03)
	var arm := f._arm(p, side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + across * 0.25).normalized()
	var y := (Vector3.UP + z * lean).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * back + y * up)


func end(moved: float, seconds: float) -> void:
	_over = true
	var h := f.hand()
	h.push = 0.0
	if is_instance_valid(_d):
		if _state == FOLD:
			_let()
		_bakery().done(_d)
		if seconds < 0.22 and moved < 0.03:                   # a click: it is in your hand
			f._start_take.call_deferred(_d)


func busy() -> bool:
	return is_instance_valid(_d) and _state == SINK and _t < 0.32
