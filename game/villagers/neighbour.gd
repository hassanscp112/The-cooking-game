class_name Neighbour
extends Villager
## Somebody of the village who keeps no shop: out from morning to evening, at home at night. What they do all day is in knitter.gd, raker.gd
## and carrier.gd.
##
## Nobody ever sees one of them go in or come out. In the evening they stand before their door with a hand on it, look round at you, and wait.
## Turn away for a moment, and they are gone.

const SHY := 18.0                          # metres: who is farther away doesn't count
const JUMP := 0.12                         # hours, about five seconds
const NODS := 14.0                         # seconds between two greetings

var out_at := 6.4                          # from this hour on it is out,
var in_at := 19.5                          # until this one
var door := Vector3.INF                    # where it stands before its own door,
var door_yaw := 0.0                        # looking at it
var inside := false
var busy := false                          # has no eyes for anybody
var _yard: Node3D                          # what lies about at the place where it works
var _seen := true
var _away := 0.0
var _hour := Day.number * 24.0 + Day.hour
var _nods := 2.0
var _glances := 0.0


func dress(figure: Skeleton3D, kind_: String) -> void:
	super(figure, kind_)
	ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))


## something of it that lies out there all night, and also when it is somewhere else itself
func leaves_out(name_: String, node: Node3D, at: Transform3D) -> Node3D:
	_out_there(node)
	has(name_, node, PUT, at)
	node.global_transform = at
	return node


func _out_there(node: Node3D) -> void:
	if _yard == null:
		_yard = Node3D.new()
		get_parent().add_child(_yard)
	_yard.add_child(node)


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
	if _yard:
		var eyes := get_viewport().get_camera_3d()
		_yard.visible = eyes == null or eyes.global_position.distance_to(home) < sight()
	var hour := Day.number * 24.0 + Day.hour
	var jumped := absf(hour - _hour) > JUMP                              # the clock was set: a friend came, or the night is over
	_hour = hour
	if jumped or visible and not _seen:                                  # or it was far away and stood still all the time: where is it by now?
		begin()
	_seen = visible
	if not visible and not inside:                                       # nobody is near. But where would it be by now? Somebody could be near there
		_away -= dt
		if _away <= 0.0:
			_away = 1.0
			if _is_day():
				_is_there_already()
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


func way_to(goal: Vector3) -> Array:
	return Lanes.way(spot, goal)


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

