class_name Errand
extends RefCounted
## On a phone you tap on what you want, also if it is further away than your arm is long: the cook walks there, round whatever stands in the way,
## looks at it, and then the tap counts there. A tap on the ground only walks. touch.gd owns this; it stops as soon as you walk by yourself.
##   start(at)      whatever is under that place of the picture. false: nothing to go to, or you stand there already
##   frame(dt)      true in the moment in which you stand before it and look at it. `does`: and now the tap. `point()`: where

const FAR := 18.0                # metres: so far away a tap still means something
const CELL := 0.27               # how finely the feet look for their way
const MOST := 900                # so many of these places at most
const ROUND := 5.0               # metres further out than here and there one never goes round something
const THINKS := 3000             # millionths of a second in one picture: a phone must not stop for it. The head turns meanwhile
const EASY := 1.25               # so near one takes things without stretching. The arm reaches FlatHands.REACH
const BACK := 0.33               # from the edge of a table: feet come no closer than 0.30
const GIVES := 1.75              # so near one hands somebody a bowl, give.gd allows 2.05
const RUNS := 3.2                # metres still to go: then quicker
const TURNS := 5.0               # radians a second at most

var flat: FlatHands
var on := false
var does := false                # the tap counts when you are there
var looks := true                # it turns your head too, until you look around by yourself
var ground := false              # only a place to stand
var _thing: Node3D
var _had := false                # there is such a thing, so if it is gone there is nothing left to do
var _who: Traveler               # somebody you bring something
var _off := Vector3.ZERO
var _goal := Vector3.ZERO
var _planned := Vector3.ZERO
var _path := PackedVector2Array()
var _asks := false               # still looking for the way
var _stands := []                # [place, how good, smaller is better]
var _asked: Array[Vector2] = []
var _best := PackedVector2Array()
var _least := INF
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _more := 0.0                 # what is not so good about standing there
var _heap := []
var _came := {}
var _cost := {}
var _closed := {}
var _known := {}                 # cell -> can one stand there
var _rounds := PackedVector3Array()
var _tables: Array[Table] = []
var _land := Rect2()
var _k := 0
var _there := 0.0                # seconds since the feet are there
var _still := 0.0                # seconds in which it got no nearer
var _again := 0                  # so often it has looked for another way
var _t := 0.0
var _mark: Mark


## `at`: the place on the small picture
func start(at: Vector2) -> bool:
	stop()
	if flat == null or flat.cook.sits.is_valid():
		return false
	var m := _meant(at)
	if m.is_empty():
		return false
	_thing = m.get("thing")
	_had = _thing != null
	_who = _thing as Traveler
	_goal = m.at
	_off = _goal - _thing.global_position if _thing and not _who else Vector3.ZERO
	ground = m.get("ground", false)
	does = not ground
	var far := Vector2(_goal.x, _goal.z).distance_to(flat.cook.place)
	if far < (0.45 if ground else 1.0) and _who == null:
		_forget()
		return false
	_path = PackedVector2Array()
	_plan()
	on = true
	looks = true
	_t = 0.0
	_there = 0.0
	_still = 0.0
	_again = 0
	_draw()
	return true


func stop() -> void:
	if on:
		flat.walk = Vector2.ZERO
		flat.sprint = false
	on = false
	_forget()


func _forget() -> void:
	_thing = null
	_who = null


## where the tap is meant, in the world
func point() -> Vector3:
	return _goal


func for_thing() -> bool:
	return _had


## and where else one could touch it: from here something else may be before the place that was tapped
func points() -> Array[Vector3]:
	var out: Array[Vector3] = [_goal]
	if _had and is_instance_valid(_thing) and _thing is Item:
		var it: Item = _thing
		var mid := it.global_transform * it.shapes_middle()
		out.append(mid)
		for i in 8:
			out.append(mid + Vector3.UP * 0.02 + (Vector3.FORWARD * it.wide() * 0.6).rotated(Vector3.UP, TAU * i / 8.0))
	return out


## that is what was meant: the thing itself, or what a hand with something in it does with it
func is_it(over: Item, job: String) -> bool:
	if not (_had and is_instance_valid(_thing) and _thing is Item):
		return true
	var it: Item = _thing
	return over == it or over != null and over.inside == it and job != "take" or job == "put" and not it.is_vessel() and not it is Food


# ------------------------------------------------------------ what one means

func _guests() -> Guests:
	return flat.cook.kitchen.get_node_or_null("Guests") as Guests


## {at, thing, ground}: the first thing along the way the finger points. What is small is found beside it too, the further away the more generously
func _meant(at: Vector2) -> Dictionary:
	var cam := flat.cook.camera
	var a := cam.project_ray_origin(at)
	var n := cam.project_ray_normal(at)
	var own := flat._own()
	var space := flat._space()
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * FAR, FlatHands.SEE, own))
	var far := FAR if hit.is_empty() else a.distance_to(hit.position)
	var held := flat.hand().held
	var g := _guests()
	if held and g:                                           # somebody who waits for just this
		var best: Traveler = null
		for v: Variant in g.who.values():
			if not is_instance_valid(v) or not v.visible or not g.wants(v, held):
				continue
			var t: Traveler = v
			var feet := t.global_position
			var p := Geometry3D.get_closest_points_between_segments(a, a + n * (far + 0.4), feet + Vector3.UP * 0.3, feet + Vector3.UP * 1.75)
			var d := p[0].distance_to(a)
			if p[0].distance_to(p[1]) < 0.30 + d * 0.02 and d < far + 0.4:
				far = d
				best = t
		if best:
			return {at = g.wants_at(best, held), thing = best}
	if hit and hit.collider is Item and not hit.collider.is_queued_for_deletion():
		return {at = hit.position, thing = hit.collider}
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = clampf(far * 0.030, 0.04, 0.16)
	s.shape = ball
	s.collision_mask = Item.LAYER | Item.CARRIED
	s.exclude = own
	s.transform = Transform3D(Basis(), a + n * 0.8)
	s.motion = n * maxf(0.05, far - 0.8 + ball.radius * 0.5)
	var f := space.cast_motion(s)
	if f[1] < 1.0:
		s.transform.origin += s.motion * f[1]
		s.motion = Vector3.ZERO
		var i := space.get_rest_info(s)
		var o: Object = instance_from_id(i.collider_id) if i else null
		if o is Item and not o.card.has("fixed") and (hit.is_empty() or not hit.collider.has_method("pressed")):
			return {at = i.point, thing = o}
	if hit:
		var low: bool = Item.near_ground(hit.position, 0.25) and not hit.collider.has_method("pressed") and not hit.collider is Pantry.Crate
		return {at = hit.position, ground = low}
	if n.y > -0.03:
		return {}
	var p := a + n * ((a.y - flat.cook.stride.feet) / -n.y)
	return {at = p, ground = true} if p.distance_to(a) < FAR else {}


# ------------------------------------------------------------ the way there

## what could be in the way at all
func _gather() -> void:
	var c := flat.cook
	_land = Rect2(c.place, Vector2.ZERO).expand(Vector2(_goal.x, _goal.z)).grow(ROUND)
	_rounds.clear()
	for b in c.kitchen.blocks:
		if _land.grow(b.z).has_point(Vector2(b.x, b.y)):
			_rounds.append(b)
	_tables.clear()
	for t in c.kitchen.tables:
		if _land.grow(maxf(t.half.x, t.half.y) + 0.5).has_point(t.at):
			_tables.append(t)
	_known.clear()


## The same answer as kitchen.way_for(p, p), only quicker
func _free(p: Vector2) -> bool:
	if not _land.has_point(p):
		return false
	for b in _rounds:
		if Vector2(b.x, b.y).distance_to(p) < b.z - 0.03:
			return false
	for t in _tables:
		if t.room_for(p, 0.30).distance_squared_to(p) > 0.0009:
			return false
	return Clearing.room_for(p, flat.cook.stride.feet, true).distance_squared_to(p) < 0.0016


func _clear(from: Vector2, to: Vector2) -> bool:
	var n := ceili(from.distance_to(to) / 0.15)
	for i in range(n, 0, -1):
		if not _free(from.lerp(to, float(i) / n)):
			return false
	return true


## places to stand for it, the best first
func _places() -> Array:
	var c := flat.cook
	var to := Vector2(_goal.x, _goal.z)
	var out := []
	var most := FlatHands.REACH - 0.20 - ((_thing as Item).round_part() if _thing is Item and (_thing as Item).is_vessel() else 0.0)      # also to its far side
	var t := c.kitchen.table_at(to)
	var laid := _who == null and t.gap(to) < 0.12 and _goal.y > t.top - 0.30      # it lies on a table: there one stands before it
	if laid:
		var q := t.mine(to)
		var a := t.low() - Vector2(BACK, BACK)
		var b := t.high() + Vector2(BACK, BACK)
		for s: Array in [[Vector2(q.x, a.y), 0.0], [Vector2(q.x, b.y), 0.9], [Vector2(a.x, q.y), 0.5], [Vector2(b.x, q.y), 0.5]]:
			for aside: float in [0.0, 0.35, -0.35]:
				var p := t.out((s[0] as Vector2) + (Vector2(aside, 0) if s[0].x == q.x else Vector2(0, aside)))
				if p.distance_to(to) < most:
					out.append([p, float(s[1]) + absf(aside) * 0.8])
	for r: float in [0.9, 1.15, 1.4, GIVES] if _who else [0.55, 0.75, 1.0, EASY]:
		for i in 12:
			out.append([to + Vector2.from_angle(TAU * i / 12.0) * r, 0.6 if laid else 0.35 * absf(r - (1.2 if _who else 0.75))])
	for s: Array in out:
		s.append(s[1] + c.place.distance_to(s[0]))
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	return out


## nothing stands between your eyes and it from there
func _seen_from(p: Vector2) -> bool:
	var not_it := flat._own()
	if _thing is Item:
		not_it.append((_thing as Item).get_rid())
	var hit := flat._space().intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, flat.cook.head.y, p.y), _goal, 1, not_it))
	return hit.is_empty() or hit.position.distance_to(_goal) < 0.22


func _plan() -> void:
	_planned = _goal
	_from = flat.cook.place
	_asks = true
	_asked.clear()
	_best = PackedVector2Array()
	_least = INF
	_heap.clear()
	_gather()
	if ground:
		var to := Vector2(_goal.x, _goal.z)
		to = flat.cook.kitchen.way_for(to, to, flat.cook.stride.feet)
		_stands = [[to, 0.0, _from.distance_to(to)]]
	else:
		_stands = _places()


func thinks() -> bool:
	return _asks


## Goes on looking for the way. Straight if that is possible, else A* over places that are only looked at when they are needed
func think() -> void:
	var until := Time.get_ticks_usec() + THINKS
	while _asks and Time.get_ticks_usec() < until:
		if _heap:
			_search(until)
		elif _stands.is_empty() or _asked.size() > 3 or _stands[0][2] >= _least:      # even straight there it would be further
			_asks = false
			_path = _best
			_k = 0
			if _path.is_empty():
				stop()
		else:
			var s: Array = _stands.pop_front()
			_to = s[0]
			if _asked.any(func(a: Vector2) -> bool: return a.distance_to(_to) < 0.45) or not _free(_to) or not ground and not _seen_from(_to):
				continue
			_asked.append(_to)
			_more = s[1]
			if _clear(_from, _to):
				_found(PackedVector2Array([_to]))
			else:
				_heap = [[0.0, Vector2i.ZERO]]
				_came = {Vector2i.ZERO: Vector2i.ZERO}
				_cost = {Vector2i.ZERO: 0.0}
				_closed.clear()


func _found(w: PackedVector2Array) -> void:
	var long := _more + _from.distance_to(w[0])
	for i in range(1, w.size()):
		long += w[i - 1].distance_to(w[i])
	if long < _least:
		_least = long
		_best = w
	_heap.clear()


func _search(until: int) -> void:
	while _heap and Time.get_ticks_usec() < until:
		if _closed.size() > MOST:
			_heap.clear()
			return
		var c: Vector2i = _pop(_heap)
		if _closed.has(c):
			continue
		_closed[c] = true
		var p := _from + Vector2(c) * CELL
		if p.distance_to(_to) < CELL * 1.5 and _clear(p, _to):
			_found(_tight(c))
			return
		for x in range(-1, 2):
			for y in range(-1, 2):
				var d := c + Vector2i(x, y)
				if d == c or _closed.has(d):
					continue
				if not _known.has(d):
					_known[d] = _free(_from + Vector2(d) * CELL)
				if not _known[d]:
					continue
				var g: float = _cost[c] + (CELL if x == 0 or y == 0 else CELL * 1.414)
				if g < _cost.get(d, INF):
					_cost[d] = g
					_came[d] = c
					_push(_heap, [g + (_from + Vector2(d) * CELL).distance_to(_to) * 1.25, d])


## pulled tight: only its corners are left
func _tight(end: Vector2i) -> PackedVector2Array:
	var all := [_to]
	while end != Vector2i.ZERO:
		all.append(_from + Vector2(end) * CELL)
		end = _came[end]
	all.append(_from)
	all.reverse()
	var out := PackedVector2Array()
	var i := 0
	while i < all.size() - 1:
		var next := i + 1
		var step := 8                                        # first in big steps: looking along a line costs something
		while step > 0:
			if next + step < all.size() and _clear(all[i], all[next + step]):
				next += step
			else:
				step >>= 1
		out.append(all[next])
		i = next
	return out


static func _push(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if h[up][0] <= h[i][0]:
			return
		var w: Array = h[up]
		h[up] = h[i]
		h[i] = w
		i = up


static func _pop(h: Array) -> Vector2i:
	var top: Array = h[0]
	var end: Array = h.pop_back()
	if h:
		h[0] = end
		var i := 0
		while true:
			var least := i
			for c: int in [i * 2 + 1, i * 2 + 2]:
				if c < h.size() and h[c][0] < h[least][0]:
					least = c
			if least == i:
				break
			var w: Array = h[i]
			h[i] = h[least]
			h[least] = w
			i = least
	return top[1]


# ------------------------------------------------------------ on the way

func frame(dt: float) -> bool:
	_fade(dt)
	if not on:
		return false
	var c := flat.cook
	_t += dt
	if _had and not is_instance_valid(_thing) or _t > 14.0 or c.sits.is_valid():
		stop()
		return false
	if _had:
		_goal = _guests().wants_at(_who, flat.hand().held) if _who else _thing.global_position + _off
		if _goal.distance_to(_planned) > 0.45 and not _asks:      # it has moved on
			_again += 1
			if _again > 8:
				stop()
				return false
			_plan()
	if _asks:
		think()
		if on:
			_look(dt, INF)
		if _asks or not on:
			flat.walk = Vector2.ZERO
			return false
	var left := c.place.distance_to(_path[_k])
	while _k < _path.size() - 1 and left < 0.20:
		_k += 1
		left = c.place.distance_to(_path[_k])
	var all := left
	for i in range(_k + 1, _path.size()):
		all += _path[i - 1].distance_to(_path[i])
	if all < 0.09 or _there > 0.0:
		_there += dt
		flat.walk = Vector2.ZERO
		flat.sprint = false
	else:
		var d := _path[_k] - c.place
		var own := c.facing().inverse() * Vector3(d.x, 0, d.y)
		flat.walk = Vector2(own.x, own.z).normalized() * clampf(all * 3.6, 0.22, 1.0)
		flat.sprint = all > RUNS
		_still = _still + dt if c.stride.v.length() < 0.35 and _t > 0.3 else 0.0
		if _still > 0.5:                                     # a friend stands there, or something came into the way
			_still = 0.0
			_again += 1
			if Vector2(_goal.x, _goal.z).distance_to(c.place) < EASY and not ground:
				_there = dt
			elif _again > 2:
				stop()
				return false
			else:
				_plan()
				return false
	var off := _look(dt, all)
	if _there > 0.0 and (ground or off < 0.07 or _there > 0.8 or not looks and off < 0.45):
		on = false
		if _mark:
			_mark.set_meta("gone", true)
		return true
	return false


## The head turns to where you go, and bends down to it once you are near. Gives back how far it still is, radians
func _look(dt: float, left: float) -> float:
	var c := flat.cook
	var d := _goal - c.head
	var flat_far := Vector2(d.x, d.z).length()
	if ground and flat_far < 0.9:
		return 0.0
	var yaw := wrapf(atan2(-d.x, -d.z) - c.yaw, -PI, PI)
	var pitch := atan2(d.y, flat_far) - c.pitch
	if ground:
		pitch = 0.0
	elif left > 0.5:                                         # first one sees where one walks
		pitch = maxf(atan2(d.y, flat_far), -0.40) - c.pitch
	var off := maxf(absf(yaw), absf(pitch))
	if looks:
		var k := 1.0 - exp(-dt * (9.0 if _there > 0.0 else 5.5))
		flat.look += Vector2(-clampf(yaw * k, -TURNS * dt, TURNS * dt), -clampf(pitch * k, -TURNS * dt, TURNS * dt))
	return off


# ------------------------------------------------------------ a chalk ring round it

func _draw() -> void:
	if not is_instance_valid(_mark):
		_mark = Mark.new()
		_mark.out = 0.01
		_mark.wide = 0.028
		_mark.clear = 0.0
		flat.cook.kitchen.add_child(_mark)
	var wide := 0.20
	var at := _goal
	if _thing is Item:
		wide = clampf((_thing as Item).wide() + 0.02, 0.06, 0.45)
		at = _thing.global_position
		at.y = minf(at.y, _goal.y)
	elif _who:
		at = _who.global_position
		wide = 0.34
	elif ground:
		at = Vector3(_goal.x, Clearing.high(Vector2(_goal.x, _goal.z)), _goal.z)
	else:
		wide = 0.12
	var ring := PackedVector2Array()
	for i in 20:
		ring.append(Vector2.from_angle(TAU * i / 20.0) * wide)
	_mark.hull = ring
	_mark.rings = [ring]
	_mark.build()
	_mark.set_meta("at", at)
	_mark.set_meta("gone", false)
	_mark.clear = 0.0


func _fade(dt: float) -> void:
	if not is_instance_valid(_mark) or not _mark.has_meta("at"):
		return
	var up: bool = on and not _mark.get_meta("gone")
	_mark.clear = move_toward(_mark.clear, 1.0 if up else 0.0, dt * (10.0 if up else 4.0))
	_mark.visible = _mark.clear > 0.0
	if _mark.visible:
		if on and _had and is_instance_valid(_thing):
			var at: Vector3 = _mark.get_meta("at")
			_mark.set_meta("at", Vector3(_thing.global_position.x, at.y, _thing.global_position.z))
		_mark.shows(Transform3D(Basis(), _mark.get_meta("at")), true, dt)
