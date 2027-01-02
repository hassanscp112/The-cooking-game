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
var _bends := 0.0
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
	_gives_way(dt)
	super(dt)
	if _yard:
		var eyes := get_viewport().get_camera_3d()
		_yard.visible = eyes == null or eyes.global_position.distance_to(home) < sight()
	var hour := Day.number * 24.0 + Day.hour
	var jumped := absf(hour - _hour) > JUMP                              # the clock was set: a friend came, or the night is over
	_hour = hour
	if jumped or _near and not _seen:                                    # or it was far away and stood still all the time: where is it by now?
		begin()
	_seen = _near
	if not _near and not inside:                                         # nobody is near. But where would it be by now? Somebody could be near there
		_away -= dt
		if _away <= 0.0:
			_away = 1.0
			if _is_day():
				far_off = true
				_is_there_already()
				far_off = false
	if visible:
		visible = not inside                                             # begin() may have sent it home just now
	if visible:
		_greets(dt)


func _hides() -> bool:
	return inside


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
	at.y = _ground(at)                                                   # a door says how high it lies, a place on the way does not
	if eyes == null or eyes.global_position.distance_to(at) > SHY:
		return true
	for high: float in [0.1, 1.0, 1.9]:
		for side: float in [-0.5, 0.5]:
			if eyes.is_position_in_frustum(at + Vector3(0, high, 0) + eyes.global_basis.x * side):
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


## somebody comes towards it, or is slower: a small bend round them, on the side where they are not. No bend where there is no room
func _gives_way(dt: float) -> void:
	_bends -= dt
	if _bends > 0.0 or not walking() or speed < 0.3:
		return
	_bends = 0.2
	var long := left_to_go()
	var edge: float = steps_off.call(self) if steps_off.is_valid() else 0.0
	for o: Object in carts:
		edge = o.steps_off_for(self) if edge == 0.0 else edge
	if edge != 0.0 and (_bend(STEP, edge, long) or _bend(STEP * 0.7, edge, long)):      # off the road, there it stands until the cart is past
		_bends = 0.6
		return
	for o in everybody:
		if o == self or o.kind == kind or o is Neighbour and (o as Neighbour).inside or _goes_with(o) or o.spot.distance_squared_to(spot) > 20.0:
			continue
		var least := 0.72
		var at := -1.0
		var off := 0.0
		for i in range(1, 13):
			var d := i * 0.35
			if d > long:
				break
			var p := _way.sample_baked(_gone + d)
			var q := o.spot + (Body.dir(o.yaw) * o.speed * d / maxf(speed, 0.5) if o.walking() else Vector3.ZERO)
			var h := _heading(_gone + d)
			var far := Vector2(q.x - p.x, q.z - p.z).length()
			if far < least:
				least = far
				at = d
				off = (q.x - p.x) * cos(h) - (q.z - p.z) * sin(h)               # how far to its right
		if at < 0.0:
			continue
		var side := -1.0 if off > 0.12 else 1.0
		var wide_ := 0.75 - absf(off) if not o.walking() else 0.62 - absf(off) * 0.5
		if _bend(at, side * wide_, long) or _bend(at, -side * (wide_ + absf(off)), long):
			_bends = 0.5
			return


func _bend(at: float, aside: float, long: float) -> bool:
	var list: Array[Vector3] = []
	var d := 0.0
	while d < long:
		var h := _heading(_gone + d)
		var p := _way.sample_baked(_gone + d)
		var k := smoothstep(1.0, 0.0, absf(d - at) / maxf(1.4, at)) * minf(1.0, (long - d) * 1.2)
		if k > 0.02:
			p += Vector3(cos(h), 0, -sin(h)) * aside * k
			if Clearing.room_at(Vector2(p.x, p.z)) < 0.12:
				return false
		list.append(p)
		d += 0.3
	list.append(_way.sample_baked(_way.get_baked_length()))
	list[0] = spot
	var way_ := Curve3D.new()
	way_.bake_interval = 0.08
	for i in list.size():
		var t := (list[mini(i + 1, list.size() - 1)] - list[maxi(i - 1, 0)]) / 6.0
		way_.add_point(list[i], -t, t)
	_way = way_
	_gone = 0.0
	return true


## A cart comes along the road (travel/travel.gd says it): it stands still until that is past
static var lets_by := Callable()             # (this one) -> bool
## And whoever walks on the road before it steps to the edge: so many metres to its right (or left, below 0), STEP metres further on
static var steps_off := Callable()           # (this one) -> float
const STEP := 1.6
## The same for carts that are no cook's, and for somebody on horseback (ride/ride.gd): each of these has lets_by_for(this one) and steps_off_for(this one), see trader/farmer.gd
static var carts: Array[Object] = []
var _stood := 0.0


func _at_most(fast: float) -> float:
	if not (lets_by.is_valid() and lets_by.call(self)) and not carts.any(func(o: Object) -> bool: return o.lets_by_for(self)):
		_stood = maxf(0.0, _stood - get_process_delta_time())
		return fast
	_stood += get_process_delta_time()
	return 0.0 if _stood < 25.0 else fast                                # it doesn't want to go on? Then so be it


## these two belong together and may touch
func _goes_with(_who: Villager) -> bool:
	return false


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

