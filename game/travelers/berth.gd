class_name Berth
extends RefCounted
## Nobody goes through anybody: every traveler gives the others a wide berth. One of these for all of them (Guests.berth), on every device its own.
##
## Everybody is a circle as wide as hat, cloak, elbows and lantern really reach (Figure "round"), and somebody with a bundle or a cart behind it
## is several. Whoever wants to walk is asked for nothing but where to; its way is laid round all who stand or sit, and then in time: of everybody
## who walks it is known where it will be in the next seconds, so a new one sets off a moment later, or waits half-way, and lets the others
## pass. At the counter each one takes the free place nearest to its slip. Who finds no place yet waits aside, where it is in nobody's way.
##
## What is promised holds only for AHEAD steps: later than that somebody may have got up. So all ways are looked at again and again while they are walked.

const STEP := 0.2                                         # seconds. Everybody's way is known that finely
const HALF := STEP * 0.5
const AHEAD := 40                                         # steps that are promised
const SURE := 32                                          # and so many of them are looked at again
const WAITS := 50                                         # and so many it would rather stand still on its way than look for another one
const AGAIN := 0.3                                        # seconds until somebody who found no way looks again,
const LOOK := 0.5                                         # and until a way that is being walked is looked at again
const SLOW := 1.2                                         # seconds it may lose to others before it looks for another way
const PATIENCE := 2.0                                     # so long it stands where it is before it goes aside
const MORE := 0.07                                        # round those who stand there it walks so much further away than it must
const SIDE := 0.375                                       # elbow to elbow on a log one is only so wide (at the counter: Figure "side"),
const BY_SEAT := 0.55                                     # from its seat so far on,
const UP_TO := 0.40                                       # and so far before the counter
const SITS := 0.20                                        # the middle of somebody who sits is so far behind its feet
const KIN := 0.34                                         # a family stands closer
const HANDS := 0.82                                       # a grown-up with children at its hands
const REACH := 0.60                                       # so far beside its food it can stand at the counter and still get it
const ONE := 0.70                                         # a gap between two at the counter that is narrower than this is of no use to anybody
const ENDS := 1.45                                        # of the counter
const KEEP := 6.0                                         # seconds before it is there a place at the counter is kept for somebody, not sooner
const EARLIER := 1.5                                      # seconds: who is at the counter so much sooner goes first
const FAIR := 5.0                                         # who has waited so long for a place at the counter gets the next one
const STUCK := 7.0                                        # seconds
const QUEUE := 5                                          # so many may stand about near the counter and wait for a place, the next ones wait on their seats
const NONE := 1 << 30

## what somebody walks, and when
class Trip:
	var from := 0.0                                       # the clock when it began
	var at: PackedVector2Array                            # where it is after so many half steps of walking,
	var gone: PackedFloat32Array                          # how many metres that are,
	var when: PackedInt32Array                            # and how many of them it has done at each step
	var look := 0.0
	var wish := {}
	var short := false                                    # it only comes to a stop

	func ends() -> float:
		return from + (when.size() - 1) * STEP

	func half(clock: float) -> int:
		return when[clampi(roundi((clock - from) / STEP), 0, when.size() - 1)]

	func where(clock: float) -> Vector2:
		return at[half(clock)]

	## how far it should have come by then
	func due(clock: float) -> float:
		var x := clampf((clock - from) / STEP, 0.0, when.size() - 1.0)
		var i := mini(int(x), when.size() - 2)
		if i < 0:
			return gone[-1]
		var u := lerpf(when[i], when[i + 1], x - i)
		var j := mini(int(u), gone.size() - 2)
		return lerpf(gone[j], gone[j + 1], u - j) if j >= 0 else gone[-1]


var guests: Guests
var clock := 0.0
var trips := {}                                           # Traveler -> Trip
var wishes := {}                                          # Traveler -> where it wants to go and has found no way yet: {points, facing, x, since, next}
var news := false                                         # somebody stands where nobody could know it: all look again
var plans := 0                                            # for the checks: how often a way was laid,
var failed := 0                                           # how often there was none,
var braked := 0                                           # and how often somebody had to stop short
var _aside: PackedVector2Array


func _init(g: Guests) -> void:
	guests = g


# ------------------------------------------------------------ how much room somebody takes

static func wide(t: Traveler) -> float:
	if not _wide.has(t.kind):
		_wide[t.kind] = float(Figure.of(t.kind, "round"))
	return _wide[t.kind]


static var _wide := {}


## with everybody it has at its hands
static func _with_all(t: Traveler) -> float:
	return HANDS if t.kids and t.state in ["together", "leaving"] and not t.here().is_empty() else wide(t)


## more of it behind: how far back, how wide
static func _tail(t: Traveler) -> Array:
	if t.load_ and is_instance_valid(t.load_.node):
		var s := t._load_size()
		return [Vector2(float(Figure.of(t.kind, "behind")) + s.z * 0.5, maxf(s.x, s.z) * 0.5 + 0.05)]
	if t.leads:
		return [Vector2(1.5, 0.6), Vector2(2.5, 0.7), Vector2(3.6, 0.9), Vector2(4.8, 0.9)]
	return []


## its middle as it stands, kneels or sits
static func middle(t: Traveler) -> Vector2:
	var p := Vector2(t.spot.x, t.spot.z)
	if t.sitting > 0.0:
		p -= Vector2(-sin(t.yaw), -cos(t.yaw)) * SITS * t.sitting
	return p


## it goes at somebody's hand, who makes room for both
static func _led(t: Traveler) -> bool:
	return t is Little and not (t as Little)._free and is_instance_valid(t.big)


static func kin(a: Traveler, b: Traveler) -> bool:
	return a.big == b or b.big == a or a.big != null and a.big == b.big


func _others(t: Traveler) -> Array:
	if _seen != clock or _all_size != guests.who.size():
		_seen = clock
		_all_size = guests.who.size()
		_everybody = guests.who.values().filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.visible and o.puppet != null and not _led(o))
	var out := _everybody.duplicate()
	out.erase(t)
	return out


var _why := ""
var _everybody := []
var _seen := -1.0
var _all_size := 0


## beside others who look the same way: on its seat, or at the counter
func _seated(t: Traveler, p: Vector2) -> bool:
	return p.y < Traveler.BEFORE + UP_TO and absf(p.x) < ENDS + 0.2 or t.seat_spot and p.distance_to(Vector2(t.seat_spot.at.x, t.seat_spot.at.z)) < BY_SEAT


## how far the middles of these two have to be apart when they are there
func apart(t: Traveler, p: Vector2, o: Traveler, q: Vector2) -> float:
	if kin(t, o):
		return KIN
	return _room(t, p) + _room(o, q)


## and how much of it is this one's
func _room(t: Traveler, p: Vector2) -> float:
	return (side(t) if p.y < 2.0 else minf(SIDE, wide(t))) if _seated(t, p) else _with_all(t)


static func side(t: Traveler) -> float:
	if not _side.has(t.kind):
		_side[t.kind] = float(Figure.of(t.kind, "side"))
	return _side[t.kind]


static var _side := {}


# ------------------------------------------------------------ what a traveler asks for

## Through these points and no further. `x`: the last one is free to choose, somewhere at the counter near there. `live` says it anew all the time.
## `reach`: so far beside it is near enough
func walk(t: Traveler, points: Array, facing: float, x := INF, live := Callable(), reach := REACH) -> void:
	var w := {start = t.spot, points = points, facing = facing, x = x, live = live, reach = reach, since = clock, tried = clock, next = clock, aside = false}
	wishes[t] = w
	if not _try(t, w) and x != INF and not (t.spot.z < 3.0 and _in_peace(middle(t))):
		_steps_aside(t, w)                                    # near the counter, and there it waits for its turn


## does it still wait for its way?
func waits(t: Traveler) -> bool:
	return wishes.has(t)


## so far it is about, for somebody who still waits for its way
func far(t: Traveler) -> float:
	var w: Dictionary = wishes[t]
	var out := 0.5
	var p := t.spot
	for q: Vector3 in w.points:
		out += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return out if w.x == INF else out + Vector2(w.x - p.x, Traveler.BEFORE - p.z).length()


func forget(t: Traveler) -> void:
	trips.erase(t)
	wishes.erase(t)
	news = true


## so fast it may go now, if it wants to go `fast`
func at_most(t: Traveler, fast: float) -> float:
	var trip: Trip = trips.get(t)
	if trip == null:
		return fast
	var want := clampf((trip.due(clock + 0.25) - t._gone) / 0.25, 0.0, fast * 1.2)
	if want > 0.0 and _bumps(t):
		t.speed = 0.0
		return 0.0
	return want


## The last look before a step, for whatever nobody thought of. Closer than that it doesn't go to anybody
func _bumps(t: Traveler) -> bool:
	var p := Vector2(t.spot.x, t.spot.z)
	var ahead := t._way.sample_baked(t._gone + 0.06)
	var q := Vector2(ahead.x, ahead.z)
	for o: Traveler in _others(t):
		var m := middle(o)
		var d := q.distance_to(m)
		if d < 1.8 and d < p.distance_to(m) - 0.002 and d < apart(t, q, o, m) * _squeeze(t, o) - 0.10:
			return true
	return false


# ------------------------------------------------------------ all the time

func tick(dt: float) -> void:
	clock += dt
	for t: Variant in trips.keys():
		if not is_instance_valid(t) or t._way == null:
			trips.erase(t)
	for t: Variant in wishes.keys():
		if not is_instance_valid(t) or not t.visible and t.state == "away":
			wishes.erase(t)
	_mind_stuck(dt)
	var work := 2                                             # ways in one picture of the game, no more
	for t: Traveler in trips.keys():
		var trip: Trip = trips[t]
		if not news and clock < trip.look or trip.short:
			continue
		trip.look = clock + LOOK
		if absf(trip.due(clock) - t._gone) > 0.45 or _has_moved(trip.wish) or _meets(t, trip) >= 0:
			_otherwise(t, trip)
			work -= 1
	news = false
	for t: Traveler in wishes.keys():
		var w: Dictionary = wishes[t]
		if clock < w.next:
			continue
		if work <= 0:
			break
		work -= 1
		if _try(t, w):
			continue
		if clock - float(w.tried) > PATIENCE and not w.aside and not trips.has(t) and not t.is_down() and not _in_peace(middle(t)):
			w.aside = true                                    # once. There it goes on looking
			_steps_aside(t, w)


## Nobody may stand there for ever, whatever has happened: who has found no way for STUCK seconds makes itself thinner and thinner, until it fits through.
## It should never come to that. A place at the counter is another thing: for that one waits
func _mind_stuck(dt: float) -> void:
	for t: Variant in _stands.keys():
		if not is_instance_valid(t) or not (trips.has(t) or wishes.has(t)):
			_stands.erase(t)
	for list: Dictionary in [trips, wishes]:
		for t: Traveler in list:
			if list == wishes and trips.has(t):
				continue
			if t.speed > 0.05 or t.is_down() or wishes.has(t) and wishes[t].get("why", "") == "no place at the counter":
				_stands.erase(t)
			else:
				var was: float = _stands.get(t, 0.0)
				_stands[t] = was + (dt if wishes.has(t) else dt * 0.5)      # (it may only let somebody pass, as it was planned)
				if _stands[t] >= STUCK and was < STUCK:
					stuck += 1
					_say(t, "STUCK %s" % (wishes[t].get("why", "") if wishes.has(t) else "on its way"))


func _squeeze(t: Traveler, o: Traveler) -> float:
	var long: float = maxf(_stands.get(t, 0.0), _stands.get(o, 0.0)) - STUCK
	return 1.0 if long <= 0.0 else maxf(0.0, 1.0 - long * 0.10)


var _stands := {}                                         # Traveler -> seconds it has stood still on its way
var stuck := 0                                            # for the checks: how often


## Step by step beside all others: the first one where it would touch somebody, or -1
func _meets(t: Traveler, trip: Trip) -> int:
	var mine := [Vector2(0, 0)] + _tail(t)
	for o: Traveler in _others(t):
		var other: Trip = trips.get(o)
		var k := 0
		var d0 := middle(t).distance_to(middle(o))
		var squeeze := _squeeze(t, o)
		var until := clock + SURE * STEP
		for a: Trip in [trip, other]:                         # no place is promised to either of them yet: that is seen to when they come nearer
			if a and _is_late(a):
				until = minf(until, a.ends() - 8 * STEP)
		while clock + k * STEP <= until:
			var c := clock + k * STEP
			var p := trip.where(c)
			var q := other.where(c) if other else middle(o)
			var least := INF
			for a: Vector2 in mine:
				var pa := p if a.x == 0.0 else _back(trip, c, a.x)
				for b: Vector2 in [Vector2(0, 0)] + _tail(o):
					var qb := q if b.x == 0.0 else _back(other, c, b.x) if other else q + Vector2(sin(o.yaw), cos(o.yaw)) * b.x
					var r := apart(t, pa, o, qb) if a.x == 0.0 and b.x == 0.0 else (a.y if a.x > 0.0 else _with_all(t)) + (b.y if b.x > 0.0 else _with_all(o))
					least = minf(least, pa.distance_to(qb) - minf(r * squeeze, maxf(0.0, d0 - 0.02)))
			if least < -0.02:
				return k
			k += maxi(1, int(least / 0.7))
	return -1


## where the cart or the bundle is that goes `far` behind it
func _back(trip: Trip, c: float, far_: float) -> Vector2:
	var u := trip.half(c)
	var g := trip.gone[u] - far_
	while u > 0 and trip.gone[u] > g:
		u -= 1
	if g >= 0.0 or trip.at.size() < 2:
		return trip.at[u]
	var d := trip.at[mini(3, trip.at.size() - 1)] - trip.at[0]
	return trip.at[0] + d.normalized() * g


## its way is no good any more: another one to the same place, or somewhere aside, or it stops right there
func _otherwise(t: Traveler, trip: Trip) -> void:
	var w := trip.wish
	_say(t, "its way is no good: off %.2f moved %s meets %d" % [trip.due(clock) - t._gone, _has_moved(w), _meets(t, trip)])
	if _try(t, w):
		return
	wishes[t] = w
	w.tried = clock
	w.next = clock + AGAIN
	if _steps_aside(t, w):
		return
	_say(t, "STOPS short %s" % w.get("why", ""))
	braked += 1
	t.stop()
	news = true
	if t._way == null or t._way.get_baked_length() < 0.05:
		t.take_way(null, INF)
		trips.erase(t)
		return
	var short := _trip(t, t._way, t.speed)
	for k in range(1, short.at.size() / 2 + 2):
		short.when.append(mini(2 * k, short.at.size() - 1))
	short.wish = w
	short.short = true
	short.from = clock
	trips[t] = short


var spent := {}                                           # for the checks: microseconds

func _try(t: Traveler, w: Dictionary) -> bool:
	var at := Time.get_ticks_usec()
	var out := _tries(t, w)
	var much := Time.get_ticks_usec() - at
	var key: String = "found" if out else w.get("why", "")
	var was: Vector3i = spent.get(key, Vector3i.ZERO)
	spent[key] = Vector3i(was.x + 1, was.y + much, maxi(was.z, much))
	return out


func _tries(t: Traveler, w: Dictionary) -> bool:
	plans += 1
	w.next = clock + AGAIN
	if _has_moved(w):
		w.x = w.live.call()
	var points := _rest(t, w)
	_later.clear()
	if w.x != INF:
		var there := _arrives(t, w, points)
		_whoever_is_later(t, w, there)
		var p := _before(t, w, there)
		if p == Vector3.INF:
			var x := guests.other_slip(t, func(x: float) -> bool: return _before(t, {x = x, since = w.since}, there) != Vector3.INF) if _length(t, points) < 9.0 else INF
			if x != INF:
				w.x = x
				p = _before(t, w, there)
		if p == Vector3.INF:
			if _length(t, points) < 9.0:
				failed += 1
				w.why = "no place at the counter"
				return false
			p = Vector3(clampf(w.x, -ENDS, ENDS), 0, Traveler.BEFORE)      # that is far away: by then there will be one
		var last: Vector3 = points[-1] if points else t.spot
		points = points + (Paths.way(last, p) if last.distance_to(p) > 0.12 else [p])
	if _goes(t, points, w.facing, w):
		_say(t, "GOES to %.1f %.1f in %.1f s, %.1f m" % [trips[t].at[-1].x, trips[t].at[-1].y, trips[t].ends() - clock, trips[t].gone[-1]] if trips.has(t) else "is there")
		wishes.erase(t)
		for o: Traveler in _later:                            # they look again at once: that place may be taken now
			trips[o].look = 0.0
		_later.clear()
		return true
	_later.clear()
	failed += 1
	return false


func _say(t: Traveler, what: String) -> void:
	if OS.get_environment("WHY"):
		print("@%d %.1f %s %s %.1f %.1f: %s" % [t.number, clock, t.kind, t.state, t.spot.x, t.spot.z, what])

static func _has_moved(w: Dictionary) -> bool:
	return w.get("live", Callable()).is_valid() and absf(w.live.call() - w.x) > 0.05


var _later := []                                          # for the way that is laid now these don't have a place at the counter yet

## when it could be at the counter at the earliest
func _arrives(t: Traveler, w: Dictionary, points: Array) -> float:
	var from := Vector2(points[-1].x, points[-1].z) if points else Vector2(t.spot.x, t.spot.z)
	return clock + (_length(t, points) + Vector2(w.x, Traveler.BEFORE).distance_to(from)) / t.pace + (1.0 if t.is_down() else 0.0)


## The counter belongs to whoever gets there first, not to whoever is only on the way to it
func _whoever_is_later(t: Traveler, w: Dictionary, there: float) -> void:
	for o: Traveler in trips:
		var trip: Trip = trips[o]
		if o != t and _is_late(trip):
			_later.append(o)


## it walks out of the picture: at the end of its way there is nobody
static func _vanishes(t: Traveler, trip: Trip) -> bool:
	return t.state == "leaving" and not trip.short and not _in_camp(trip.at[-1])


func _is_late(trip: Trip) -> bool:
	return trip.wish and trip.wish.x != INF and trip.ends() > clock + KEEP


## The points it hasn't passed yet. If it isn't on that way any more, first back to it. In the camp it needs no points to find its way, except
## where it has to come from: to the counter from anywhere, to its log from before it
func _rest(t: Traveler, w: Dictionary) -> Array:
	var points: Array = w.points
	if points.is_empty() or t.spot.distance_to(w.start) < 0.1:
		return points
	var p := Vector2(t.spot.x, t.spot.z)
	if _in_camp(p):
		var last := points.size() if w.x != INF else points.size() - (2 if t.seat_spot and points.size() > 1 and points[-1].distance_to(t.seat_spot.at) < 0.1 else 1)
		var i := last
		while i > 0 and not _in_camp(Vector2(points[i - 1].x, points[i - 1].z)):
			i -= 1
		if i > 0 or last == 0:                                    # (else its way never comes through here)
			if i == points.size():
				return []
			return (Paths.way(t.spot, points[i]) if p.distance_to(Vector2(points[i].x, points[i].z)) > 0.05 else [points[i]]) + points.slice(i + 1)
	var a := Vector2(w.start.x, w.start.z)
	var near := INF
	var next := 0
	for i in points.size():
		var b := Vector2(points[i].x, points[i].z)
		var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if d < near - 0.01:
			near = d
			next = i
		a = b
	return points.slice(next)


static func _in_camp(p: Vector2) -> bool:
	return Rect2(Paths.FROM, Paths.TO - Paths.FROM).grow(-0.4).has_point(p)


func _length(t: Traveler, points: Array) -> float:
	var out := 0.0
	var p := t.spot
	for q: Vector3 in points:
		out += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return out


func _goes(t: Traveler, points: Array, facing: float, w: Dictionary) -> bool:
	var list := t.corners(points)
	if list.size() < 2:                                       # it is there already
		trips.erase(t)
		t.take_way(null, facing)
		return true
	var all := _others(t)
	var round_ := _round(t, list, all)
	if round_.is_empty():
		w.why = "no way round"
		return false
	var best := _in_time(t, round_, all)
	if best.is_empty() or best[0].ends() - clock > best[0].at.size() * HALF + SLOW:      # somebody is in its way for so long: is there another one, round their ways too?
		var other := _round(t, list, all, true)
		var then := _in_time(t, other, all) if other and _metres(other) < _metres(round_) * 1.5 + 1.0 else []
		if then and (best.is_empty() or then[0].ends() < best[0].ends() - 0.5):
			best = then
	if best.is_empty():
		w.why = _why                          # (for the checks)
		return false
	var trip: Trip = best[0]
	trip.wish = w
	trip.look = clock + LOOK * randf_range(0.7, 1.3)
	trips[t] = trip
	t.take_way(best[1], facing)
	return true


static func _metres(list: Array) -> float:
	var out := 0.0
	for i in range(1, list.size()):
		out += (list[i - 1] as Vector3).distance_to(list[i])
	return out


## [the trip, its line], or nothing
func _in_time(t: Traveler, list: Array, all: Array) -> Array:
	for soft: float in [1.0, 0.3]:
		var curve := t.rounded(list, soft)
		var trip := _trip(t, curve, t.speed)
		if _when(t, trip, all):
			return [trip, curve]
	return []


# ------------------------------------------------------------ where: round those who stand there

## The same way, but not through anybody who stands on it now or soon will. []: somebody stands where it wants to go.
## `ways`: also not where somebody walks in the next seconds
func _round(t: Traveler, list: Array, all: Array, ways := false) -> Array:
	var discs: Array[Vector3] = []
	var from := Vector2(t.spot.x, t.spot.z)
	var to := Vector2(list[-1].x, list[-1].z)
	for o: Traveler in all:
		var q := middle(o)
		var trip: Trip = trips.get(o)
		if trip:
			if ways:
				var r0 := _with_all(t) + _with_all(o)
				for k in range(0, 30, 3):
					var m := trip.where(clock + k * STEP)
					var r1 := minf(r0, minf(from.distance_to(m), to.distance_to(m)) - 0.05)
					if r1 > 0.2 and m.distance_to(from) < 7.0:
						discs.append(Vector3(m.x, m.y, r1))
			if trip.ends() > clock + AHEAD * STEP or o in _later or _vanishes(o, trip):
				continue
			q = trip.at[-1]
		if q.distance_to(from) > 11.0:                        # until it gets there, who knows
			continue
		var r := KIN if kin(t, o) else _with_all(t) + _room(o, q)
		r = minf((r + MORE) * _squeeze(t, o), from.distance_to(q) - 0.01)
		if _seated(t, to):
			r = minf(r, to.distance_to(q) - 0.01)
		if r > 0.05:
			discs.append(Vector3(q.x, q.y, r))
		if trip == null:
			for b: Vector2 in _tail(o):
				var e := q + Vector2(sin(o.yaw), cos(o.yaw)) * b.x
				discs.append(Vector3(e.x, e.y, minf((b.y + wide(t)) * _squeeze(t, o), from.distance_to(e) - 0.01)))
	if discs.is_empty():
		return list
	var pts := PackedVector2Array()
	for p: Vector3 in list:
		pts.append(Vector2(p.x, p.z))
	var out := PackedVector2Array([pts[0]])
	var i := 0
	var marked := []
	while i < pts.size() - 1:
		if _open(out[-1], pts[i + 1], discs):
			out.append(pts[i + 1])
			i += 1
			continue
		var b := i + 1
		while b < pts.size() and (_in_one(pts[b], discs) or b < pts.size() - 1 and not _in_camp(out[-1]) and pts[b].distance_to(out[-1]) < 1.0):
			b += 1
		if b == pts.size():
			_unmark(marked)
			return []
		if marked.is_empty():
			marked = _mark(discs, [from, to])
		var found := _search(out[-1], pts[b], discs)
		if found.is_empty():
			_unmark(marked)
			return []
		out.append_array(found)
		i = b
	_unmark(marked)
	var back := []
	for p in out:
		back.append(Vector3(p.x, 0, p.y))
	return back


static func _in_one(p: Vector2, discs: Array[Vector3]) -> bool:
	for d in discs:
		if p.distance_to(Vector2(d.x, d.y)) < d.z:
			return true
	return false


static func _open(a: Vector2, b: Vector2, discs: Array[Vector3]) -> bool:
	for d in discs:
		var m := Vector2(d.x, d.y)
		if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < d.z:
			return false
	return true


## `free`: whoever is there already, at the edge of somebody else, must be able to get away from there
func _mark(discs: Array[Vector3], free: Array) -> Array:
	var g := Paths._net()
	var out := []
	for d in discs:
		var m := (Vector2(d.x, d.y) - Paths.FROM) / Paths.CELL
		var r := (d.z + 0.05) / Paths.CELL
		for p: Vector2 in free:
			r = minf(r, (p.distance_to(Vector2(d.x, d.y)) - 0.10) / Paths.CELL)
		for y in range(floori(m.y - r), ceili(m.y + r) + 1):
			for x in range(floori(m.x - r), ceili(m.x + r) + 1):
				var c := Vector2i(x, y)
				if Vector2(c).distance_to(m) < r and g.is_in_boundsv(c) and not g.is_point_solid(c):
					g.set_point_solid(c)
					out.append(c)
	return out


func _unmark(cells: Array) -> void:
	var g := Paths._net()
	for c: Vector2i in cells:
		g.set_point_solid(c, false)


## out on the road: one step to the side, past the first one who stands there
func _past(a: Vector2, b: Vector2, discs: Array[Vector3]) -> PackedVector2Array:
	var first := Vector3.ZERO
	var near := INF
	for d in discs:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(d.x, d.y), a, b)
		if q.distance_to(Vector2(d.x, d.y)) < d.z and q.distance_to(a) < near:
			near = q.distance_to(a)
			first = d
	var side_ := (b - a).normalized().orthogonal() * (first.z + 0.06)
	for s: float in [1.0, -1.0]:
		var q := Vector2(first.x, first.y) + side_ * s
		if _open(a, q, discs) and _open(q, b, discs):
			return PackedVector2Array([q, b])
	return PackedVector2Array()


func _search(a: Vector2, b: Vector2, discs: Array[Vector3]) -> PackedVector2Array:
	if not _in_camp(a):
		return _past(a, b, discs)
	var g := Paths._net()
	var steps := g.get_point_path(Paths._cell(a), Paths._cell(b))
	if steps.is_empty():
		return steps
	steps.append(b)
	var out := PackedVector2Array()
	var here := a
	var i := 0
	while i < steps.size():
		var far_ := i
		var k := steps.size() - 1
		while k > i:
			if _open(here, steps[k], discs) and Paths._clear(here, steps[k]):
				far_ = k
				break
			k -= 1 if k - i < 8 else 3
		here = steps[far_]
		out.append(here)
		i = far_ + 1
	return out


# ------------------------------------------------------------ when: before or after those who walk

## the same steps the body will make if nobody is in its way (Body._travel)
func _trip(t: Traveler, curve: Curve3D, speed: float) -> Trip:
	var trip := Trip.new()
	trip.from = clock
	var long := curve.get_baked_length()
	var gone := 0.0
	var v := speed
	var first := curve.sample_baked(minf(0.25, long)) - curve.sample_baked(0.0)
	var off := absf(angle_difference(t.yaw, Body.yaw_to(first))) if first.length() > 0.01 else 0.0
	var dt := HALF * 0.5
	var i := 0
	while gone < long - 0.015 and i < 6000:
		if i % 2 == 0:
			var p := curve.sample_baked(gone)
			trip.at.append(Vector2(p.x, p.z))
			trip.gone.append(gone)
		i += 1
		var left := long - gone
		var want := minf(t.top_speed(left), sqrt(3.2 * left) + 0.05)
		v = move_toward(v, want, dt * (3.2 if want > v else 4.0))
		if off > 0.9 and gone < 0.3:
			v = minf(v, 0.25)
		off = maxf(0.0, off - 3.0 * dt)
		gone += v * dt
	var end := curve.sample_baked(long)
	trip.at.append(Vector2(end.x, end.z))
	trip.gone.append(long)
	trip.when = PackedInt32Array([0])
	return trip


## Fills in when it walks and when it stands still, so that it touches nobody. false: that isn't possible with this way
func _when(t: Traveler, trip: Trip, all: Array) -> bool:
	var n := trip.at.size() - 1
	var near := n <= 2 * AHEAD
	var high := n / 2 + WAITS if near else AHEAD              # steps that count
	var w := mini(n, 2 * high) + 1
	var bad := PackedByteArray()
	bad.resize((high + 2) * w)
	var since := PackedInt32Array()                           # from this step on somebody stands there for good
	since.resize(w)
	since.fill(NONE)
	var mine: Array = [Vector2(0, _with_all(t))] + _tail(t)
	var fastest := 0.02
	for u in range(1, w):
		fastest = maxf(fastest, trip.gone[u] - trip.gone[u - 1])
	var wide_ := PackedFloat32Array()
	wide_.resize(w)
	for u in w:
		wide_[u] = _room(t, trip.at[u])
	for o: Traveler in all:
		var other: Trip = trips.get(o)
		var near_kin := kin(t, o)
		var squeeze := _squeeze(t, o)
		var d0 := trip.at[0].distance_to(middle(o))
		for b: Vector2 in [Vector2(0, _with_all(o))] + _tail(o):
			for a: Vector2 in mine:
				var last := 0
				var later: bool = o in _later
				if other:
					last = mini(high, ceili((other.ends() - clock) / STEP) - (8 if later else 0))
				for k in range(0, last + 1):
					var c := clock + k * STEP
					var stands := other == null or k == last and not later and c >= other.ends() - 0.001 and not _vanishes(o, other)
					var q: Vector2
					if other:
						q = other.where(c) if b.x == 0.0 else _back(other, c, b.x)
					else:
						q = middle(o) if b.x == 0.0 else middle(o) + Vector2(sin(o.yaw), cos(o.yaw)) * b.x
					var r2 := _room(o, q) if b.x == 0.0 else b.y
					var most := w - 1 if stands else mini(w - 1, 2 * (k + 1))
					var u := 0
					while u <= most:
						var p := trip.at[u] if a.x == 0.0 else _behind(trip, u, a.x)
						var r := (KIN if near_kin else (wide_[u] if a.x == 0.0 else a.y) + r2) * squeeze
						var d := p.distance_to(q) - minf(r, maxf(0.0, d0 - 0.01))
						if d >= 0.0:
							u += maxi(1, int(d / fastest))
							continue
						if stands:
							since[u] = mini(since[u], k)
						if k > 0:
							bad[(k - 1) * w + u] = 1
						bad[k * w + u] = 1
						bad[(k + 1) * w + u] = 1
						u += 1
	var earliest := 0                                         # before that somebody still passes where it wants to stay
	if near:
		if since[n] < NONE:
			_why = "its end is taken %s" % ["seat" if _seated(t, trip.at[n]) and trip.at[n].y > 2 else "counter" if trip.at[n].y < 2 else "elsewhere"]
			return false
		for k in high + 1:
			if bad[k * w + n]:
				earliest = k + 1
	var came := PackedByteArray()                             # how it got to this step and there: 1 stood, 2 half, 3 whole
	came.resize((high + 1) * w)
	came[0] = 4
	var line := PackedInt32Array([0])
	var end := -1
	while line:
		var s := line[-1]
		line.remove_at(line.size() - 1)
		var k := s / w
		var u := s % w
		if near and u == n and k >= earliest or not near and k == high:
			end = s
			break
		if k >= high:
			continue
		for go in 3:                                          # the last one is looked at first: as fast as it can
			var to := mini(u + go, w - 1)
			if go > 0 and to == u:
				continue
			var q := (k + 1) * w + to
			if came[q] or bad[q] or since[to] <= k + 1:
				continue
			came[q] = 1 + to - u
			line.append(q)
	if end < 0:
		var first := NONE
		for u in w:
			if since[u] < NONE:
				first = u
				break
		_why = "%s somebody stands on it" % t.state if first < NONE else "%s always somebody walking" % t.state
		return false
	var back := PackedInt32Array()
	while end > 0:
		back.append(end % w)
		end -= w + came[end] - 1
	back.append(0)
	back.reverse()
	while back[-1] < n:
		back.append(mini(back[-1] + 2, n))
	trip.when = back
	return true


func _behind(trip: Trip, u: int, far_: float) -> Vector2:
	var g := trip.gone[u] - far_
	while u > 0 and trip.gone[u] > g:
		u -= 1
	if g >= 0.0:
		return trip.at[u]
	return trip.at[0] + (trip.at[mini(3, trip.at.size() - 1)] - trip.at[0]).normalized() * g


# ------------------------------------------------------------ places to stand

## where everybody will be when they have arrived
func _ends(t: Traveler) -> Array:
	var out := []
	for o: Traveler in _others(t):
		var trip: Trip = trips.get(o)
		if trip and (trip.ends() > clock + AHEAD * STEP or _vanishes(o, trip)) or o in _later:
			continue
		out.append([o, trip.at[-1] if trip else middle(o)])
	return out


## The free place at the counter that is nearest to where it wants to, or INF. Who stands near enough already stays there. `there`: when it arrives
func _before(t: Traveler, w: Dictionary, there: float) -> Vector3:
	var z := Traveler.BEFORE
	var x: float = w.x
	var reach: float = w.get("reach", REACH)
	if absf(t.spot.z - z) < 0.06 and absf(t.spot.x - x) < reach:
		return t.spot
	var mine := side(t)
	var taken: Array[Vector2] = []                            # from here to there
	for e: Array in _ends(t):
		var q: Vector2 = e[1]
		var r := KIN if kin(t, e[0]) else _room(e[0], q)
		var off := q.y - z
		if off < r + mine:                                    # a circle that is further back takes less of the counter away
			var half := sqrt((r + mine) * (r + mine) - off * off) - mine
			taken.append(Vector2(q.x - half, q.x + half))
	for o: Traveler in wishes:                                # who has waited longer and is as near goes first
		var v: Dictionary = wishes[o]
		if o != t and v.x != INF and _rank(o, v) < _rank(t, w) and _about(o, v) < there + EARLIER:
			var half := side(o) if clock - float(v.since) > FAIR else 0.2      # nobody gets in its way again and again
			taken.append(Vector2(v.x - half, v.x + half))
	w.taken = taken
	var p := _gap(taken, x, mine, reach)
	return Vector3(p, 0, z) if p != INF else Vector3.INF


## The middle of somebody who is twice `half` wide, as near to `x` as there is room between all these, and so that no gap is left that is too
## narrow for the next one
static func _gap(taken: Array[Vector2], x: float, half: float, reach := REACH) -> float:
	var some := [clampf(x, -ENDS, ENDS), -ENDS, ENDS]
	for d in taken:
		some.append(d.x - half - 0.005)
		some.append(d.y + half + 0.005)
	var best := INF
	var least := INF
	for p: float in some:
		if absf(p) > ENDS or absf(p - clampf(x, -1.3, 1.3)) > reach:
			continue
		var left := p + ENDS                                  # free beside it, on both sides
		var right := ENDS - p
		var fits := true
		for d in taken:
			if d.y > p - half and d.x < p + half:
				fits = false
				break
			if d.y <= p - half:
				left = minf(left, p - half - d.y)
			else:
				right = minf(right, d.x - p - half)
		if not fits:
			continue
		var lost := 0.0
		for g: float in [left, right]:
			if g > 0.02 and g < ONE:
				lost += 0.25
		if absf(p - x) + lost < least:
			least = absf(p - x) + lost
			best = p
	return best


## the same, only roughly
func _about(t: Traveler, w: Dictionary) -> float:
	return clock + 1.2 * Vector2(t.spot.x, t.spot.z).distance_to(Vector2(w.x, Traveler.BEFORE)) / t.pace + (1.0 if t.is_down() else 0.0)


## since when it waits. Who comes for its food or brings its bowl back goes before those who come with a slip: they can lay that anywhere
func _rank(t: Traveler, w: Dictionary) -> float:
	return float(w.since) - (0.0 if t.state == "coming" else 20.0)


## somebody waits for a place at the counter and could have this one's
func is_wanted(t: Traveler) -> bool:
	for o: Traveler in wishes:
		if o != t and wishes[o].x != INF and absf(wishes[o].x - t.spot.x) < 1.0 and not kin(t, o):
			return true
	return false


func is_free(t: Traveler, x: float) -> bool:
	return _before(t, {x = x, since = INF}, clock) != Vector3.INF


## Whoever sits stays there as long as too many stand about already and wait for the counter
func its_turn() -> bool:
	var n := 0
	for o: Traveler in wishes:
		n += int(wishes[o].x != INF and not o.is_down() and o.spot.z < 6.0)
	return n < QUEUE


## not on anybody's way
func _in_peace(p: Vector2) -> bool:
	if p.y < 3.7 and absf(p.x) < 1.9 or p.distance_to(Vector2(Clearing.CAMP.x, Clearing.CAMP.z)) < 1.95:
		return false
	for s: Dictionary in guests.seats:
		if p.distance_to(Vector2(s.stand.x, s.stand.z)) < 0.85 or p.distance_to(Vector2(s.at.x, s.at.z)) < 0.85:
			return false
	var way := Paths.way_in().slice(-3)
	for i in way.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, Vector2(way[i].x, way[i].z), Vector2(way[i + 1].x, way[i + 1].z)).distance_to(p) < 1.1:
			return false
	return true


func _quiet_places() -> PackedVector2Array:
	if _aside.is_empty():
		for y in range(0, 24):
			for x in range(-11, 12):
				var p := Vector2(x * 0.4, 1.8 + y * 0.4)
				if Paths.open(p, 0.45) and _in_peace(p):
					_aside.append(p)
	return _aside


## somewhere near where it is in nobody's way
func _steps_aside(t: Traveler, w: Dictionary) -> bool:
	var here := Vector2(t.spot.x, t.spot.z)
	var ends_ := _ends(t)
	var all := Array(_quiet_places()).filter(func(p: Vector2) -> bool: return p.distance_to(here) < 7.0 and ends_.all(func(e: Array) -> bool: return p.distance_to(e[1]) >= apart(t, p, e[0], e[1]) + MORE))
	var to_be := Vector2(w.x if w.x != INF else 0.0, 1.6)      # near the counter, where it has to go later
	var good := func(p: Vector2) -> float: return p.distance_to(here) * 0.3 + p.distance_to(to_be)
	all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return good.call(a) < good.call(b))
	for p: Vector2 in all.slice(0, 3):
		var to := Vector3(p.x, 0, p.y)
		if _goes(t, Paths.way(t.spot, to), Body.yaw_to(Vector3(0, 0, Traveler.BEFORE) - to), w):
			_say(t, "ASIDE to %.1f %.1f, %.1f m (%s %s)" % [p.x, p.y, trips[t].gone[-1] if trips.has(t) else 0.0, w.get("why", ""), w.get("taken", "")])
			return true
	return false


## whoever has to wait for its seat: not at the counter, others need that
func aside(t: Traveler) -> void:
	if not _in_peace(middle(t)):
		_steps_aside(t, {points = [], facing = INF, x = INF, since = clock, next = clock, aside = true})


## nobody has to move for somebody who comes here to sit
func sits_well(seat_at: Vector3, face: float, kind: String) -> bool:
	var p := Vector2(seat_at.x, seat_at.z)
	return guests.who.values().all(func(o: Traveler) -> bool:
		return o.seat_spot.is_empty() or o.goes or o.state in ["leaving", "away"] or Vector2(o.seat_spot.at.x, o.seat_spot.at.z).distance_to(p) >= 0.5)
