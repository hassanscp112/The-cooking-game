extends HandJob
## Kneading the meat in the basin, the way dough is kneaded too: keep pressing and move away and back. Going out the knuckles of both hands sink into it
## and push it away from you, coming back the hands open, take the far edge along and lay it over; then it is turned a little. Lumps of fat and onion melt into the meat,
## and at last it is smooth and sticky. A short press takes a handful out of it, rolled to a ball, for whoever of the other foods wants one:
## `take_ball(basin, where)` in a part of the kitchen. Without one it takes the basin up. By its rim you take the basin always.

const MOUSE := 0.55              # metres for a movement as high as the picture
const BACK := 0.012              # coming back by this much takes the edge along
const PUSH := 0.022              # after a push at least so long
const STEP := 0.020              # metres from one press to the next
const GAIN := 2.6                # the edge comes further than the hands move
const SOLE := Vector3(0, -0.0165, 0.004)      # this spot of an open hand lies on the meat
const KNUCKLES := Vector3(0, -0.044, -0.030)  # and here a fist goes in
const FIST := [Vector3(0.040, -0.038, -0.028), Vector3(-0.040, -0.038, -0.028), Vector3(0, -0.032, -0.072), Vector3(0, -0.044, -0.030)]
const OPEN := [Vector3(0.042, -0.015, -0.020), Vector3(-0.042, -0.015, -0.020), Vector3(0.020, -0.015, -0.092), Vector3(-0.020, -0.015, -0.092), Vector3(0, -0.018, 0.030)]

enum { PRESS, FOLD, TURN }

var _b: Basin
var _state := PRESS
var _t := 0.0                    # seconds in this state
var _want := Vector2.ZERO        # where the player wants the hands, seen from the middle of the meat, in the world's directions
var _soft := Vector2.ZERO
var _soft_v := Vector2.ZERO
var _high := [0.0, 0.0]
var _high_v := [0.0, 0.0]
var _peak := 0.0
var _from := INF
var _way := Vector2.ZERO
var _gone := 0.0                 # metres since the last press
var _pull := 0.0
var _share := 0.0
var _pose_ := [Transform3D(), Transform3D()]
var _over := false               # let go: it only finishes the fold
var _take := false
var _began := Vector3.ZERO
var _since := 0.0                # seconds since you pressed


func _butcher() -> Butcher:
	var m := f.cook.kitchen.get_node_or_null("Manqal") as Manqal
	return m.butcher if m else null


func title() -> String:
	return "knead"


func knows_its_way() -> bool:
	return f.state == f.WORK


func motion() -> String:
	return "fro"


func alone(t: float) -> Vector2:
	return away_and_back(t - 0.35, 0.55) if t > 0.35 else Vector2.ZERO      # first both hands sink in


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Basin or not hit.collider.holders.is_empty() or _butcher() == null:
		return null
	var b: Basin = hit.collider
	return b if not b.card.get("ready", false) and b.over(hit.position) and b.mix.grams() > 60.0 else null


func begin(on: Item, at: Vector3) -> void:
	_b = on
	_began = at
	_since = 0.0
	var q := at - _b.global_position
	_want = Vector2(q.x, q.z).limit_length(0.03)
	_soft = _want
	_soft_v = Vector2.ZERO
	_over = false
	for k in 2:
		_high[k] = _b.global_position.y + _b.mound.peak() + 0.05
		_high_v[k] = 0.0
	_go(PRESS)


func _go(to: int) -> void:
	_state = to
	_t = 0.0
	_peak = 0.0
	_from = INF
	_gone = -0.01                                            # the first press comes when they have sunk in


func work_at() -> Vector3:
	return _b.global_position + Vector3.UP * 0.05 if is_instance_valid(_b) else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.12


func low() -> float:
	return 0.12


## a way in the world, seen from above, in the meat's own space
func _in(way: Vector2) -> Vector2:
	var q := (_b.global_basis * _b.mound.settled()).inverse() * Vector3(way.x, 0, way.y)
	return Vector2(q.x, q.z)


func _reach(way: Vector2) -> float:
	return _b.mound.far_out(_in(way).normalized())


func frame(dt: float, drag: Vector2) -> Transform3D:
	_since += dt
	var h := f.hand()
	if not is_instance_valid(_b) or not _b.holders.is_empty() or _b.mix.grams() < 20.0:
		h.push = 0.0
		h.mood = "rest"
		return h.aim
	_t += dt
	h.reach_to = null
	h.squeeze = 0.0
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want += Vector2(by.x, by.z)
	match _state:
		PRESS:
			_press(dt, h)
		FOLD:
			_fold(dt, h, Vector2(by.x, by.z))
		TURN:
			_turn(h)
	return _pose_[0]


func left(_dt: float) -> Variant:
	if _since < 0.18:                                # perhaps only a click
		return null
	var o := f.other()
	o.mood = f.hand().mood
	o.push = f.hand().push
	o.reach_to = null
	return _pose_[1]


func _press(dt: float, h: Hand) -> void:
	var firm := smoothstep(0.10, 0.30, _t)
	h.mood = "fist"
	h.push = maxf(0.06, firm)
	var far := _want.length()
	if far > 0.004:
		var edge := maxf(0.022, _reach(_want) * 0.60)
		_want = _want.limit_length(edge)
		far = _want.length()
		if far > _peak:
			_peak = far
			_way = _want / far
		elif _peak - _want.dot(_way) > BACK and _t > 0.12:
			if _peak - _from > PUSH or _peak > edge * 0.75:
				_begin_fold()
				return
			_peak = far
			_from = far
		_from = minf(_from, far)
	var was := _soft
	var a := Glide.ease_to(_soft.x, _soft_v.x, _want.x, 0.09, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, _want.y, 0.09, dt)
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)
	_gone += _soft.distance_to(was) + (dt * 0.1 if _gone < 0.0 else 0.0)
	var across3 := f.cook.facing().x
	var across := Vector2(across3.x, across3.z).normalized()
	var apart := clampf(_reach(across) * 0.62, 0.034, 0.054)
	if firm > 0.7 and _gone > 0.0:
		var way := (_soft_v.normalized() if _soft_v.length() > 0.03 else Vector2.ZERO)
		_gone = -STEP
		_butcher().knead(_b, _in(_soft), _in(way), _in(across) * apart)
		Sfx.buzz(12)
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var q := _b.global_position + Vector3(_soft.x, 0, _soft.y) + across3 * apart * side
		var o := _in(Vector2(q.x - _b.global_position.x, q.z - _b.global_position.z))
		var ground := _b.global_position.y + _b.mound._ground(o)
		var top := _b.global_position.y + _b.mound.top(o)
		var e := Glide.ease_to(_high[k], _high_v[k], lerpf(top + 0.030, ground + maxf(0.010, (top - ground) * 0.36), firm), 0.07, dt)
		_high[k] = e.x
		_high_v[k] = e.y
		q.y = _high[k]
		var z := (_wrist(q, side) + Vector3.UP * 0.30).normalized()      # they come over the rim
		var y := Vector3.UP + across3 * side * 0.12
		y = (y - z * y.dot(z)).normalized()
		var g := Basis(y.cross(z), y, z)
		_pose_[k] = _inside(Transform3D(g, q - g * KNUCKLES), FIST)


## Which way the wrist lies from the hand, seen from above. Your head is right over the bowl, so the arms come from the sides; the hands still point ahead
func _wrist(p: Vector3, side: float) -> Vector3:
	var arm := f._arm(p, side)
	return (Vector3(arm.x, 0, arm.z).normalized() * 0.55 + f.cook.facing().z).normalized()


## lifted until no part of the hand is in the wood
func _inside(t: Transform3D, points: Array) -> Transform3D:
	var up := 0.0
	for p: Vector3 in points:
		var q := t * p - _b.global_position
		var far := Vector2(q.x, q.z).length()
		var wood := _b.mound._ground(Vector2(q.x, q.z)) if far < 0.152 else 0.084 * (1.0 - smoothstep(0.17, 0.19, far))
		up = maxf(up, wood + 0.002 - q.y)
	t.origin.y += up
	return t


func _begin_fold() -> void:
	var ahead := f.cook.facing() * Vector3.FORWARD
	_way = (_way + Vector2(ahead.x, ahead.z).normalized() * 0.7).normalized()
	_butcher().take_edge(_b, _in(_way))
	_go(FOLD)
	_pull = 0.0
	_share = 0.0


func _fold(dt: float, h: Hand, by: Vector2) -> void:
	h.mood = "steady"
	h.push = 0.0
	var m := _b.mound
	if not m.folding():
		_go(TURN)
		return
	_pull = maxf(_pull, _pull - by.dot(_way)) + dt * (0.25 if _over else 0.05)      # it follows you, and never stops half way
	var goal := clampf(_pull * GAIN / maxf(0.02, 2.0 * (float(m._bend.far) - float(m._bend.to))), 0.0, 1.0)
	_share = move_toward(_share, goal, dt / 0.26) * smoothstep(0.0, 0.10, _t)
	m.fold_to(_share)
	var e := m.held_edge()
	var own := _b.global_transform * Transform3D(m.settled())
	var p := own * e
	var across := f.cook.facing().x
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var q := p + across * 0.040 * side
		var z := _wrist(q, side)
		var y := (Vector3.UP - z * lerpf(0.75, -0.55, _share)).normalized()        # fingers reach down behind the edge, and at the end the palms are on it
		z = (z - y * z.dot(y)).normalized()
		_pose_[k] = _inside(Transform3D(Basis(y.cross(z), y, z), q + z * 0.072 + y * 0.018), OPEN)
	if _share > 0.97:
		_butcher().lay_edge(_b)
		_go(TURN)


## both hands turn it a little on the spot
func _turn(h: Hand) -> void:
	h.mood = "press"
	h.push = 0.0
	var turned := smoothstep(0.0, 0.30, _t) * 0.55 - 0.15
	var r := clampf(_reach(Vector2.RIGHT), 0.04, 0.10)
	var across := f.cook.facing().x
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var q := _b.global_position + across.rotated(Vector3.UP, turned) * (r * 0.96) * side + Vector3.UP * (_b.mound.peak() * 0.52 + 0.008)
		var z := (_wrist(q, side) + Vector3.UP * 0.35).normalized()
		var y := Vector3.UP + across * side * 1.3
		y = (y - z * y.dot(z)).normalized()
		var g := Basis(y.cross(z), y, z)
		_pose_[k] = _inside(Transform3D(g, q - g * SOLE), OPEN)
		_high[k] = q.y
		_high_v[k] = 0.0
	_want = _want.limit_length(0.03)
	_soft = _want
	_soft_v = Vector2.ZERO
	if _t > 0.30 and not _over:
		_go(PRESS)


func end(moved: float, seconds: float) -> void:
	_take = seconds < 0.22 and moved < 0.03
	_over = true
	f.hand().push = 0.0
	if _state != FOLD:
		f.hand().mood = "rest"


func busy() -> bool:
	return is_instance_valid(_b) and _over and (_state == FOLD or _state == TURN and _t < 0.2) and _b.holders.is_empty()


func grabs() -> Item:
	if not _take or not is_instance_valid(_b) or not _b.holders.is_empty():
		return null
	for p in f.cook.kitchen.parts:
		if p.has_method("take_ball"):
			var some: Item = p.take_ball(_b, _began)
			if some:
				return some
	return _b
