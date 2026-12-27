class_name Neighbour
extends Villager
## Somebody of the village who keeps no shop: out from morning to evening, at home at night. What they do all day is in knitter.gd, raker.gd
## and carrier.gd.
##
## Nobody ever sees one of them go in or come out. In the evening they stand before their door with a hand on it, look round at you, and wait.
## Turn away for a moment, and they are gone.

const SHY := 18.0                          # metres: who is farther away doesn't count
const RIGHT_OF := 0.50                      # metres beside the middle of the lane
const NODS := 14.0                         # seconds between two greetings

var out_at := 6.4                          # from this hour on it is out,
var in_at := 19.5                          # until this one
var lane := PackedVector2Array()           # the way round the village that everybody takes, closed
var door := Vector3.INF                    # where it stands before its own door,
var door_yaw := 0.0                        # looking at it
var inside := false
var busy := false                          # has no eyes for anybody
var _seen := true
var _nods := 2.0
var _glances := 0.0


func dress(figure: Skeleton3D, kind_: String) -> void:
	super(figure, kind_)
	ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))


func begin() -> void:
	inside = not _is_day()
	if not inside:
		_is_there_already()
	_live()


func _is_day() -> bool:
	return Day.hour >= out_at and Day.hour < in_at


## the game begins in the middle of its day
func _is_there_already() -> void:
	stand_at(home, home_yaw)


func _process(dt: float) -> void:
	super(dt)
	if visible and not _seen:                                            # it was far away and stood still all the time: where is it by now?
		begin()
	_seen = visible
	if inside:
		visible = false
	elif visible:
		_greets(dt)


func _live() -> void:
	var run := new_run()
	await get_tree().process_frame
	while is_inside_tree() and run == _run:
		if inside:
			if not await _until(_is_day, run): return
			if not await _until(func() -> bool: return _unseen(door), run): return
			stand_at(door, door_yaw + PI)
			inside = false
			if not await rest(1.5, run): return
		await _day(run)
		if run != _run or not is_inside_tree(): return
		if not _is_day():
			await _goes_to_bed(run)


## one round of what it does all day. Whoever does something longer looks at _is_day() now and then
func _day(run: int) -> void:
	await rest(1.0, run)


# ------------------------------------------------------------ home

## can anybody on this device see somebody who stands there?
func _unseen(at: Vector3) -> bool:
	var eyes := get_viewport().get_camera_3d()
	if eyes == null or eyes.global_position.distance_to(at) > SHY:
		return true
	for high: float in [0.1, 1.0, 1.9]:
		for side: float in [-0.5, 0.5]:
			if eyes.is_position_in_frustum(at + Vector3(0, _ground(at) + high, 0) + eyes.global_basis.x * side):
				return false
	return true


func _goes_to_bed(run: int) -> void:
	if door == Vector3.INF:
		await rest(3.0, run)
		return
	walk(way_to(door), door_yaw)
	if not await _arrived(run): return
	var s := 0
	hands[s].go(_on_door.bind(s), 0.6, Vector3(0, 0, -0.05))
	if not await rest(0.7, run): return
	_hear("wood", hands[s].now.origin, 0.25)
	var waits := 0.0
	busy = true
	while not _unseen(door):
		see(func() -> Variant: return cook_near(SHY))                     # after you
		if not await rest(0.4, run): return
		waits += 0.4
		if fmod(waits, 6.0) < 0.4:
			tilt = Vector3(0, 0, 0.14 if fmod(waits, 12.0) < 6.0 else -0.12)
			_hear("knock", hands[s].now.origin, 0.15)
	busy = false
	inside = true
	_hear("door_thud", Vector3(0, 1, 0), 0.5)
	see(null)
	tilt = Vector3.ZERO
	hands[s].jump(hang.bind(s))


func _on_door(s: int) -> Transform3D:
	return grip(s, arm_root(s) + Vector3(0.02, -0.26, -puppet.arm_length() * 0.74), Vector3(-0.15, 0.85, -0.5), Vector3(0, 0.1, -1))


# ------------------------------------------------------------ ways through the village

## along the lane, the shorter way round, and only the last bit straight
func way_to(goal: Vector3) -> Array:
	var all := Neighbour.road(lane, spot, goal)
	var out := []
	for i in all.size() - 1:                                             # on the right, there the children don't run into anybody
		var d: Vector3 = (all[i + 1] - (all[i - 1] if i > 0 else spot)) * Vector3(1, 0, 1)
		out.append(all[i] + Vector3(-d.z, 0, d.x).normalized() * RIGHT_OF)
	return out + [goal]


static func road(line: PackedVector2Array, from: Vector3, to: Vector3) -> Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	if line.size() < 3 or a.distance_to(b) < 4.0:
		return [to]
	var i := _nearest(line, a)
	var j := _nearest(line, b)
	var n := line.size()
	var ahead := 0.0                                                     # from i up to j, and the other way round
	var all := 0.0
	for k in n:
		var l := line[k].distance_to(line[(k + 1) % n])
		all += l
		if posmod(k - i, n) < posmod(j - i, n):
			ahead += l
	var step := 1 if ahead <= all * 0.5 else -1
	var out := []
	var k := i
	while true:
		out.append(Vector3(line[k].x, 0, line[k].y))
		if k == j:
			break
		k = posmod(k + step, n)
	if out.size() > 1 and a.distance_to(line[posmod(i + step, n)]) < line[i].distance_to(line[posmod(i + step, n)]):
		out.pop_front()                                                  # that one lies behind it already
	if out.size() > 1 and b.distance_to(line[posmod(j - step, n)]) < line[j].distance_to(line[posmod(j - step, n)]):
		out.pop_back()
	return out + [to]


static func _nearest(line: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i in line.size():
		if line[i].distance_squared_to(p) < line[best].distance_squared_to(p):
			best = i
	return best


# ------------------------------------------------------------ good day

func _greets(dt: float) -> void:
	_nods -= dt
	if _glances > 0.0:
		_glances -= dt
		if _glances <= 0.0 and look == _to_you:
			look = _was_looking
		return
	if busy or asleep or _nods > 0.0 or cook_near() == null:
		return
	_nods = NODS
	_glances = 1.8
	_was_looking = look
	look = _to_you
	nod(0.9)


var _was_looking := Callable()


func _to_you() -> Variant:
	return cook_near(GREETS * 1.5)

