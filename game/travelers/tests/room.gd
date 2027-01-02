extends "res://travelers/tests/whole_day.gd"
## Does anybody ever go through anybody else? A busy camp with real orders, and a few times a second what every traveler really fills (bulk.gd)
## is laid beside what the others fill:
##   godot --headless --fixed-fps 20 res://travelers/tests/room.tscn -- [the numbers of whole_day.gd]
## Prints every touch between strangers and inside a family: who, how deep, how long, at what height. Nothing deeper than 2 cm is the aim.
## ROOM_FAST=1 leaves the touches out (who is served, who waits how long), ROOM_CSV=1 prints how wide everybody is, WHY=1 what each one decides,
## ROOM_ONLY=dune,diver: only these come.
## ROOM_KIDS=1: everybody brings two children. Look at the line of the families: 0 seconds together may only mean that there was no child.
## Two helpings that are always worth playing: `5 170 6 14 4 1 10 14` (four cooks) and `5 60 6 8 4 1 10 14` (far too much food), at 20 and 60

const EVERY := 0.2                                       # seconds
const TOUCH := 0.010                                     # metres: less is not a touch

var _since := 0.0
var _touches := {}                                       # [number, number] -> the touch that goes on now
var _all := []
var _pairs := 0
var _widest := {}                                        # kind and doing -> how far it reaches
var _counted := 0.0
var _clocked := 0.0
var _used: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]       # each place at the counter: somebody stands there, somebody is on the way there
var _did := {}
var _yaws := {}
var _stuck := 0.0                                        # seconds walkers stood still on their way, all together
var _stood := {}                                         # number -> how long it has stood still on its way
var _longest := [0.0, ""]
var _odd := {}                                           # who waits for its food for ever, and what is known about it
var _how := {}                                           # doing -> seconds on its way or at work, seconds on the way aside, seconds it waits there, metres


func _ready() -> void:
	process_priority = 1000
	await super()


func _process(dt: float) -> void:
	super(dt)
	if g == null or g.who.is_empty():
		return
	if OS.has_environment("ROOM_KIDS"):                     # everybody brings two children, as long as there is room
		g.next_kids = [Figure.kids().pick_random(), Figure.kids().pick_random()]
	if OS.has_environment("ROOM_ONLY"):                     # only these come: ROOM_ONLY=dune,diver
		g.next_kind = Array(OS.get_environment("ROOM_ONLY").split(",")).pick_random()
	for n: int in g.who:
		var t: Traveler = g.who[n]
		if t.walking() and t.speed < 0.03:
			_stood[n] = _stood.get(n, 0.0) + dt
			_stuck += dt
			if _stood[n] > _longest[0]:
				_longest = [_stood[n], "%d %s %s at %.1f %.1f, %.1f to go" % [n, t.kind, t.state, t.spot.x, t.spot.z, t.left_to_go()]]
		else:
			_stood.erase(n)
		var h: Array = _how.get_or_add(t.state, [0.0, 0.0, 0.0, 0.0])
		h[3] += t.speed * dt
		h[0 if not g.berth.waits(t) else 2 if t.speed < 0.03 else 1] += dt
		if t.waited > 60.0 and t.state == "waiting" and not _odd.has(n):
			_odd[n] = "%d %s, %.0f s of the day: slip %s, meal %s, bowls for it %s, seat %d" % [n, t.kind, g.berth.clock, e.slips.get(n, {}).get("spot"), g._meals.get(n), k.items.filter(func(it: Item) -> bool: return it.get_meta("for", -1) == n).map(func(it: Item) -> Array: return [it.global_position, g._taken(it), g._good(it), e.whose(it.global_position)]), t.seat_no]
	_clocked += dt
	for i in 4:
		var x := -1.05 + 0.7 * i
		var on := false
		var to := false
		for t: Traveler in g.who.values():
			if t.spot.z < 1.2 and absf(t.spot.x - x) < 0.35 and not t.walking():
				on = true
				_did[t.state] = _did.get(t.state, 0.0) + dt
			elif g.berth.trips.has(t) and g.berth.trips[t].at[-1].distance_to(Vector2(x, Traveler.BEFORE)) < 0.35 and g.berth.trips[t].ends() < g.berth.clock + 5.0:
				to = true
		_used[i] += Vector2(dt if on else 0.0, dt if to and not on else 0.0)
	if OS.get_environment("WHY") and int(g.berth.clock * 20) % 100 == 0:
		print("--- %.0f s" % g.berth.clock)
		for t: Traveler in g.who.values():
			var w: Dictionary = g.berth.wishes.get(t, {})
			var trip: Berth.Trip = g.berth.trips.get(t)
			print("%3d %-9s %-10s at %5.1f %5.1f sit %.0f  %s %s" % [t.number, t.kind, t.state, t.spot.x, t.spot.z, t.sitting, "to %5.1f %5.1f in %.1f s" % [trip.at[-1].x, trip.at[-1].y, trip.ends() - g.berth.clock] if trip else "", "WAITS %.0f s: %s, to %s" % [g.berth.clock - w.since, w.get("why", ""), w.points[-1] if w.x == INF else str(w.x) + str(w.get("taken", []))] if w else ""])
	_since += dt
	if _since < EVERY or OS.get_environment("ROOM_FAST"):
		return
	_counted += _since
	var fills: Array[Bulk] = []
	for t: Traveler in g.who.values():
		if t.visible and is_instance_valid(t) and not t.is_queued_for_deletion() and t.global_position.distance_to(Vector3(0, 0, 6)) < 16.0:
			var b := Bulk.new(t)
			fills.append(b)
			if OS.get_environment("ROOM_CSV"):
				var ahead := Vector2(-sin(t.yaw), -cos(t.yaw))
				var most := [0.0, 0.0, 0.0, 0.0, 0.0]                 # front, half front, side, half back, back
				for i in Bulk.DIRS:
					var ang := absf(ahead.angle_to(Bulk.dirs()[i]))
					var far := 0.0
					for h in Bulk.HIGH:
						if not b.far[h].is_empty():
							far = maxf(far, b.far[h][i] - b.at.dot(Bulk.dirs()[i]))
					var which := clampi(roundi(ang / (PI / 4.0)), 0, 4)
					most[which] = maxf(most[which], far)
				print("CSV %s %s %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %d %.2f %d %.1f" % [t.kind, t.state, t.speed, angle_difference(_yaws.get(t.number, t.yaw), t.yaw) / _since, t.sitting, most[0], most[1], most[2], most[3], most[4], 1 if t.load_ else 0, b.bare, t.number, g.berth.clock])
				_yaws[t.number] = t.yaw
			var key := "%s %s" % [t.kind, "walks" if t.speed > 0.1 else "sits" if t.sitting >= 1.0 else t.state]
			var s := b.sides() if absf(angle_difference(t.yaw, roundf(t.yaw / (PI / 8.0)) * PI / 8.0)) < 0.1 else Vector4.ZERO
			var was: Vector4 = _widest.get(key, Vector4.ZERO)
			_widest[key] = Vector4(maxf(was.x, s.x), maxf(was.y, s.y), maxf(was.z, s.z), maxf(was.w, s.w))
	var now := {}
	for i in fills.size():
		for j in range(i + 1, fills.size()):
			_pairs += 1
			var d := Bulk.deep(fills[i], fills[j])
			if d.x > TOUCH:
				_touch(fills[i].t, fills[j].t, d, now, fills[i].towards(fills[j], int(d.y)), fills[j].towards(fills[i], clampi(int(d.y - round((fills[j].t.global_position.y - fills[i].t.global_position.y) / Bulk.BAND)), 0, Bulk.HIGH - 1)))
	for key: Array in _touches.keys():
		if not now.has(key):
			_all.append(_touches[key])
			_touches.erase(key)
	_since = 0.0


func _touch(a: Traveler, b: Traveler, d: Vector2, now: Dictionary, its: String, others: String) -> void:
	var key := [a.number, b.number]
	now[key] = true
	if not _touches.has(key):
		_touches[key] = {from = Time.get_ticks_msec(), secs = 0.0, deep = 0.0, own = is_instance_valid(a.big) and a.big == b or is_instance_valid(b.big) and b.big == a or is_instance_valid(a.big) and is_instance_valid(b.big) and a.big == b.big}
	var o: Dictionary = _touches[key]
	o.secs += _since
	if d.x > o.deep:
		o.deep = d.x
		o.high = d.y * Bulk.BAND
		o.hour = Day.hour
		o.reach = [its, others]
		for s: Array in [["a", a], ["b", b]]:
			var t: Traveler = s[1]
			o[s[0]] = "%d %s %s%s%s%s" % [t.number, t.kind, t.state, " walking" if t.speed > 0.1 else " sits" if t.sitting >= 1.0 else "", " with %.2v" % t._load_size() if t.load_ else "", _plan(t)]
		o.clock = g.berth.clock
		o.at = Vector2(a.spot.x + b.spot.x, a.spot.z + b.spot.z) * 0.5
		o.apart = Vector2(a.spot.x - b.spot.x, a.spot.z - b.spot.z).length()


## how far somebody is from where its way says it should be now
func _plan(t: Traveler) -> String:
	var trip: Berth.Trip = g.berth.trips.get(t)
	if trip == null:
		return " no way"
	var off := Vector2(t.spot.x, t.spot.z).distance_to(trip.where(g.berth.clock))
	return " %.2f off%s%s%s, speed %.2f, turns %.1f" % [off, " short" if trip.short else "", " bumped" if trip.bumped else "", " near %s" % str(trip.near.values()) if trip.near else "", t.speed, absf(angle_difference(t.yaw, t.want_yaw))]


## what a pair was doing and where, in few words
func _where(o: Dictionary) -> String:
	if o.at.y < 2.1:
		return "at the counter"
	if o.at.y > 11.5:
		return "on the road"
	return "on the logs" if "sits" in o.a and "sits" in o.b else "one sits, one passes" if "sits" in o.a or "sits" in o.b else "walking round the fire"


func _one_day(day: Day, o: Array) -> void:
	await super(day, o)
	_all.append_array(_touches.values())
	_touches.clear()
	for own: bool in [false, true]:
		var some := _all.filter(func(q: Dictionary) -> bool: return q.own == own)
		print("%s: %d touches, %.0f s together in %.0f s, the deepest %.0f cm" % ["a child and its own family" if own else "STRANGERS", some.size(), some.reduce(func(s: float, q: Dictionary) -> float: return s + q.secs, 0.0), _counted, 100.0 * some.reduce(func(s: float, q: Dictionary) -> float: return maxf(s, q.deep), 0.0)])
		var by := {}
		for q: Dictionary in some:
			var w: Array = by.get_or_add(_where(q), [0, 0.0, 0.0])
			w[0] += 1
			w[1] += q.secs
			w[2] = maxf(w[2], q.deep)
		for w: String in by:
			print("   %s: %d, %.0f s, %.0f cm" % [w, by[w][0], by[w][1], 100.0 * by[w][2]])
		some.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.deep > q.deep)
		for q: Dictionary in some.slice(0, 12):
			print("      %.1f: %2.0f cm, %4.1f s, %.1f m up, %.2f m apart, at %.1f %.1f: %s (%s) / %s (%s)" % [q.clock, 100.0 * q.deep, q.secs, q.high, q.apart, q.at.x, q.at.y, q.a, q.reach[0], q.b, q.reach[1]])
	print("stood still on their way: %.0f s all together, the longest %.1f s (%s)" % [_stuck, _longest[0], _longest[1]])
	print("   the places at the counter: %s;  there %s" % [", ".join(_used.map(func(v: Vector2) -> String: return "%d %% taken + %d %% kept" % [100.0 * v.x / _clocked, 100.0 * v.y / _clocked])), _did])
	for n: int in _odd:
		print("   waits for ever: ", _odd[n])
	for key: String in _how:
		var h: Array = _how[key]
		if h[1] + h[2] > 1.0 or h[3] > 20.0:
			print("   %-10s %4.0f s, %4.0f s going aside, %4.0f s waiting there, %4.0f m" % [key, h[0], h[1], h[2], h[3]])
	for key: String in g.berth.spent:
		var v: Vector3i = g.berth.spent[key]
		print("   ways %s: %d, %.1f ms each, %.1f ms at most" % [key, v.x, v.y / 1000.0 / v.x, v.z / 1000.0])
	print("   stopped short: %d, stuck: %d" % [g.berth.braked, g.berth.stuck])
	if OS.get_environment("ROOM_WIDE"):
		var keys := _widest.keys()
		keys.sort()
		for key: String in keys:
			print("   %-28s right %.2f left %.2f front %.2f back %.2f" % [key, _widest[key].x, _widest[key].y, _widest[key].z, _widest[key].w])
