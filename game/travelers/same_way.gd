class_name SameWay
extends RefCounted
## Everybody sees a traveler in the same place. Only the host lays ways and decides when somebody waits for whom (berth.gd); it tells the friends
## each way as it is decided, and there the body walks that very line at that very time. Where it is a little behind, because the friend has come
## late or the line is slow, it first walks to that line and hurries a bit.
##
## What a traveler does, one thing after the other, every device plays by itself (traveler.gd). So a friend's one may ask for its way a moment
## before or after the host has told it: what is told is kept until somebody asks for just that. Who hears nothing for ALONE seconds finds
## a way by itself.

const ALONE := 1.2
const UP := 5.0                                           # the same for somebody who waits for its turn to get up
const OLD := 20.0                                         # so long after its end a way is of no use any more,
const MANY := 4                                           # and so many of them are kept: here it may still be at the one before the last
const COMES_IN := 12.0                                    # So long after a friend has come in
const JUMPS := 1.2                                        # somebody who is further than that from where the host sees it is put there at once
const NEAR := 0.5                                         # two places are the same
const CM := 100.0

enum {ASIDE, PLACE, COUNTER}                              # where somebody wants to go. ASIDE: only out of the way, nobody has asked for that

var berth: Berth
var lonely := 0                                           # for the checks: how often a friend's one had to find its way alone
var _out := {}                                            # Traveler -> what it wished for; told with the next picture
var _up := {}                                             # Traveler -> it may get up for the counter: true here, when it was told there
var _asks_up := {}                                        # Traveler -> since when it wants to get up
var _told := {}                                           # Traveler -> what the host said, the newest last
var _new_here := -INF


func _init(b: Berth) -> void:
	berth = b


func follows() -> bool:
	return not berth.guests._boss() and berth.guests.kitchen.linked()


static func _goal(w: Dictionary) -> Array:
	if w.get("x", INF) != INF:
		return [COUNTER, w.x, 0.0]
	var points: Array = w.get("points", [])
	return [PLACE, points[-1].x, points[-1].z] if points else [ASIDE, 0.0, 0.0]


# ------------------------------------------------------------ the host

func tell(t: Traveler, w: Dictionary) -> void:
	if berth.guests._boss():
		_out[t] = w


## it gets up now
func tell_up(t: Traveler) -> void:
	if berth.guests._boss() and not _up.has(t):
		_up[t] = true


## everything that is new since the last time: for SameWay.hears() on the other devices
func news() -> Array:
	var out := []
	for t: Variant in _up:
		if is_instance_valid(t):
			out.append([t.number])
	for t: Variant in _out:
		if is_instance_valid(t):
			out.append(parcel(t, _out[t]))
	quiet()
	return out


## there is nobody to tell it to
func quiet() -> void:
	_up.clear()
	_out.clear()


## The way somebody is on: [number, where to, does it still wait for its way, how long it has walked already, the line, where it looks then,
## how far backwards, how many cm it has done at each step of time]
func parcel(t: Traveler, w := {}) -> Array:
	var trip: Berth.Trip = berth.trips.get(t)
	var wish: Dictionary = w if w else berth.wishes.get(t, trip.wish if trip else {})
	if trip == null or t._way == null:
		return [t.number, _goal(wish), berth.wishes.has(t), 0.0, PackedVector2Array([Vector2(t.spot.x, t.spot.z)]), t._facing_after, 0.0, PackedInt32Array()]
	var line := PackedVector2Array()
	for i in t._way.point_count:
		for v: Vector3 in [t._way.get_point_position(i), t._way.get_point_in(i), t._way.get_point_out(i)]:
			line.append(Vector2(v.x, v.z))
	var steps := PackedInt32Array()
	for u in trip.when:
		steps.append(roundi(trip.gone[u] * CM))
	return [t.number, _goal(wish), berth.wishes.has(t), berth.clock - trip.from, line, t._facing_after, t._backwards, steps]


# ------------------------------------------------------------ the friends

## `later`: it isn't laid out yet, and asks for its way itself when it is
func hears(t: Traveler, p: Array, later := false) -> void:
	if p.size() == 1:
		_up[t] = true
		return
	var all: Array = _told.get_or_add(t, [])
	all.append({goal = p[1], waits = p[2], from = berth.clock - p[3], line = p[4], facing = p[5], backwards = p[6], steps = p[7]})
	if all.size() > MANY:
		all.pop_front()
	if not later and _fits(t, all[-1]):
		_goes(t, all.size() - 1)


## this friend has just come into the game
func comes_in() -> void:
	_new_here = berth.clock


## It wants to go there: does one know already how? Else it waits for a moment
func asks(t: Traveler, w: Dictionary) -> void:
	w.next = berth.clock + ALONE
	w.told = true
	var all: Array = _told.get(t, [])
	for i in range(all.size() - 1, -1, -1):
		if _fits(t, all[i]):
			_goes(t, i)
			return


## may it get up for the counter? On every device
func gets_up(t: Traveler) -> bool:
	if not follows():
		if not berth.its_turn():
			return false
		tell_up(t)
		return true
	if not _asks_up.has(t):
		_asks_up[t] = berth.clock
	if _up.has(t) or _told.get(t, []).any(func(a: Dictionary) -> bool: return a.goal[0] == COUNTER and not _is_old(a)) or berth.clock - float(_asks_up[t]) > UP and berth.its_turn():
		_up.erase(t)
		_asks_up.erase(t)
		return true
	return false


## does the host have it walking already?
func knows(t: Traveler) -> bool:
	return _told.get(t, []).any(func(a: Dictionary) -> bool: return a.steps.size() > 1)


func forget(t: Traveler) -> void:
	_out.erase(t)


func tidy() -> void:
	for d: Dictionary in [_told, _up, _asks_up, _out]:
		for t: Variant in d.keys():
			if not is_instance_valid(t):
				d.erase(t)


func _is_old(told: Dictionary) -> bool:
	return told.from + maxi(0, told.steps.size() - 1) * Berth.STEP < berth.clock - OLD and not told.waits


## is that what it wants?
func _fits(t: Traveler, told: Dictionary) -> bool:
	if _is_old(told):
		return false
	var goal: Array = told.goal
	var trip: Berth.Trip = berth.trips.get(t)
	var w: Dictionary = berth.wishes.get(t, trip.wish if trip else {})
	if w.is_empty() or w.points.is_empty() and w.x == INF:    # it only stands there: then a few steps to the side do no harm
		var end: Vector2 = told.line[-3] if told.line.size() > 2 else told.line[0]
		return not t.is_down() and (goal[0] == ASIDE or end.distance_to(Vector2(t.spot.x, t.spot.z)) < 1.0)
	var mine := _goal(w)
	return mine[0] == goal[0] and (goal[0] == COUNTER or Vector2(mine[1], mine[2]).distance_to(Vector2(goal[1], goal[2])) < NEAR)


## It takes this one of the ways the host has told, from where it is here
func _goes(t: Traveler, i_: int) -> void:
	var told: Dictionary = _told[t][i_]
	_told[t] = _told[t].slice(i_ + 1)                         # (what was before that is over)
	var old: Berth.Trip = berth.trips.get(t)
	var w: Dictionary = berth.wishes.get(t, old.wish if old else {})
	if w.is_empty():
		w = {points = [], facing = told.facing, x = INF, since = berth.clock, next = INF, aside = 0.0, start = t.spot, told = true}
	var line: Curve3D = Curve3D.new()
	line.bake_interval = 0.08
	var l: PackedVector2Array = told.line
	if l.size() < 3:
		line.add_point(Vector3(l[0].x, 0, l[0].y))
	else:
		for i in range(0, l.size(), 3):
			line.add_point(Vector3(l[i].x, 0, l[i].y), Vector3(l[i + 1].x, 0, l[i + 1].y), Vector3(l[i + 2].x, 0, l[i + 2].y))
	var long := line.get_baked_length() if line.point_count > 1 else 0.0
	var steps := PackedFloat32Array()
	for s: int in told.steps:
		steps.append(minf(s / CM, long))
	if steps.is_empty():
		steps.append(0.0)
	var now := clampf((berth.clock - told.from) / Berth.STEP, 0.0, steps.size() - 1.0)
	var due := lerpf(steps[int(now)], steps[mini(int(now) + 1, steps.size() - 1)], now - int(now))
	var here := Vector2(t.spot.x, t.spot.z)
	if berth.clock < _new_here + COMES_IN and long > 0.0:
		var is_at := line.sample_baked(due)
		if here.distance_to(Vector2(is_at.x, is_at.z)) > JUMPS:
			var on := line.sample_baked(minf(due + 0.1, long)) - line.sample_baked(maxf(due - 0.1, 0.0))
			t.stand_at(is_at, Body.yaw_to(on) if on.length() > 0.01 else t.yaw)      # (that forgets what it wanted)
			if told.waits:
				berth.wishes[t] = w
			here = Vector2(is_at.x, is_at.z)
	# where it gets onto that line: as soon as it can, but not before the place where it is nearest
	var from := 0.0
	var near := INF
	var g := 0.0
	while g <= minf(long, due + 0.6):
		var p := line.sample_baked(g) if long > 0.0 else line.get_point_position(0)
		var d := here.distance_to(Vector2(p.x, p.z))
		if d < near - 0.005:
			near = d
			from = g
		g += 0.05
	_line = Curve3D.new()
	_line.bake_interval = 0.08
	_add(t.spot)
	var start := line.sample_baked(from) if long > 0.0 else line.get_point_position(0)
	var lead := _up_to(t, start) if near > 0.04 else 0.0
	var way := _line
	g = from
	while g < long - 0.02:
		_add(line.sample_baked(g))
		g += 0.12
	_add(line.sample_baked(long) if long > 0.0 else line.get_point_position(0))
	var all := way.get_baked_length() if way.point_count > 1 else 0.0
	if told.waits:
		if berth.wishes.has(t):
			berth.wishes[t].next = INF
	else:
		berth.wishes.erase(t)
	if all < 0.05:
		berth.trips.erase(t)
		t.take_way(null, INF if told.waits else told.facing)
		return
	var trip := Berth.Trip.new()
	trip.from = told.from
	trip.told = true
	trip.look = INF
	trip.wish = w
	for i in steps.size():
		var at := clampf(steps[i] - from + lead, 0.0, all) if i < steps.size() - 1 else all
		var p := way.sample_baked(at)
		trip.at.append(Vector2(p.x, p.z))
		trip.gone.append(at)
		trip.when.append(i)
	berth.trips[t] = trip
	t.take_way(way, told.facing, maxf(0.0, told.backwards - from + lead) if told.backwards > 0.0 else 0.0)


var _line: Curve3D                                        # the one that is laid now

## The beginning of its way, from where it stands to the line it has been told: still along its old way if that leads there. Gives the metres
func _up_to(t: Traveler, to: Vector3) -> float:
	var far := Vector2(t.spot.x, t.spot.z).distance_to(Vector2(to.x, to.z))
	if far > 0.6:
		var end := -1.0
		if t._way:
			var g := t._gone
			while g < t._way.get_baked_length():
				var p := t._way.sample_baked(g)
				if Vector2(p.x, p.z).distance_to(Vector2(to.x, to.z)) < 0.4:
					end = g
					break
				g += 0.1
		if end >= 0.0:
			var g := t._gone + 0.12
			while g < end:
				_add(t._way.sample_baked(g))
				g += 0.12
		elif Berth._in_camp(Vector2(t.spot.x, t.spot.z)) and Berth._in_camp(Vector2(to.x, to.z)):
			for p: Vector3 in Paths.way(t.spot, to):
				_add(p)
	_add(to)
	return _line.get_baked_length()


func _add(p: Vector3) -> void:
	var q := Vector3(p.x, 0, p.z)
	if _line.point_count == 0 or _line.get_point_position(_line.point_count - 1).distance_to(q) > 0.03:
		_line.add_point(q)
