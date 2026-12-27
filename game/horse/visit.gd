class_name Visit
extends RefCounted
## A traveler comes with a horse: leads it down the road on a rope, leaves it at its place by the road while eating, and takes it along again.
## Only the walking and the rope; what the horse has in its head is the stable's business.

const BEHIND := 2.95                               # the middle of the horse behind its traveler, metres
const FULL := 6.4                                 # so near its place it leaves the road: before the last bend, or it would have to turn round between the logs
const ROPE := 2.8
const FAST := 3.2                                 # it can keep up with anybody

var horse: Horse
var who: int                                      # the traveler's number
var look: String
var stage := "coming"                             # coming, here, leaving, over
var rope := Rope.new()
var _place := Places.at("guest_horse")
var _own: Array = []                              # the way of the horse
var _his: Array = []                              # and of the traveler,
var _own_meet := 0.0                              # and how far along each the place is where they part or meet
var _his_meet := 0.0


func _init(h: Horse, n: int, look_: String) -> void:
	horse = h
	who = n
	look = look_
	rope.long = ROPE
	rope.ground = h.ground
	rope.tied = func() -> Vector3: return h.global_transform * h.bones.place[h.bones.at.cord]


func facing() -> float:
	return _place.basis.get_euler().y


## how far along this way the point next to it is
static func along(way: Array, p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var gone := 0.0
	var best := 0.0
	var near := INF
	for i in way.size() - 1:
		var a := Vector2(way[i].x, way[i].z)
		var b := Vector2(way[i + 1].x, way[i + 1].z)
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		if c.distance_to(q) < near:
			near = c.distance_to(q)
			best = gone + a.distance_to(c)
		gone += a.distance_to(b)
	return best


## `from`: where it is already, for a friend who comes in the middle of it
func come(t: Traveler, from: Variant = null) -> void:
	stage = "coming"
	_his = Paths.way_in()
	_own = [_his[0] + (_his[0] - _his[1] as Vector3).normalized() * (BEHIND - 0.8)]      # a horse needs longer to get going, and the rope must last
	for p: Vector3 in _his:
		if p.distance_to(_place.origin) < FULL:
			break
		_own.append(p)
	var meet: Vector3 = _own[-1]
	_own.append(_place.origin - Horse.dir(facing()) * 1.6)
	_own.append(_place.origin)
	_own_meet = along(_own, meet)
	_his_meet = along(_his, meet)
	if from == null:
		horse.stand_at(_own[0], Horse.yaw_to(_own[1] - _own[0]))
	var gone := along(_own, horse.position)
	horse.walk(_own.filter(func(p: Vector3) -> bool: return along(_own, p) > gone + 0.3), facing())
	if t:
		_take(t)


func park() -> void:
	stage = "here"
	horse.stand_at(_place.origin, facing())


func go() -> void:
	stage = "leaving"
	_his = Paths.way_out()
	_own = [horse.position] + _his.slice(2)
	_own_meet = along(_own, _his[2])
	_his_meet = along(_his, _his[2])
	horse.walk(_own.slice(1))


func _hand(t: Traveler) -> Vector3:
	return t.global_transform * t.puppet.joint("hand_R")


func _take(t: Traveler) -> void:
	var its: WeakRef = weakref(t)
	rope.take(func() -> Vector3: return _hand(its.get_ref()) if its.get_ref() else rope.tied.call())
	t.close = Vector2(0.95, 0.35)
	t.hands[0].go(func() -> Transform3D:
		var h := t.hang(0)
		return Transform3D(h.basis, h.origin + Vector3(0.02, 0.09, 0.08)), 0.4)


func _leave(t: Traveler) -> void:
	rope.let_go()
	if t and t.sitting <= 0.0 and t.state in ["coming", "leaving"]:
		t.close = Vector2(0.35, 0.35)
		t.hands[0].go(t.hang.bind(0), 0.5)


## every frame. `t` is its traveler, or null when there is none any more
func frame(t: Traveler) -> void:
	var led := rope.held.is_valid()
	if t == null and led:
		_leave(null)
	if stage == "here":
		return
	var ahead := INF                                         # how far the traveler is before it, along the way
	if t:
		ahead = along(_his, t.spot) - _his_meet - (along(_own, horse.position) - _own_meet)
	if stage == "coming":
		if led and (t.state != "coming" or along(_his, t.spot) - _his_meet > 1.5 and _hand(t).distance_to(rope.tied.call()) > ROPE * 0.96):
			_leave(t)
			led = false
		horse.pace = clampf(t.speed + (ahead - BEHIND) * 1.1, 0.0, FAST) if led else 1.5
		if not horse.walking():
			stage = "here"
	else:
		if t and not led and _hand(t).distance_to(rope.tied.call()) < 2.2:
			_take(t)
		horse.pace = clampf(t.speed + (ahead - BEHIND) * 1.1, 0.0, FAST) if t else 2.0
		if not horse.walking():
			stage = "over"
