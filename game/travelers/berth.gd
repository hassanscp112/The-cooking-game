class_name Berth
extends RefCounted
## Nobody goes through anybody: every traveler gives the others a wide berth. One of these for all of them (Guests.berth). The host lays the ways,
## and friends walk what it tells them, see same_way.gd.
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
const MORE_ROOM := 0.07                                   # round those who stand there it walks so much further away than it must
const SIDE := 0.375                                       # elbow to elbow on a log one is only so wide (at the counter: Figure "side"),
const BY_SEAT := 0.55                                     # from its seat so far on,
const UP_TO := 0.33                                       # and so far before the counter
const BACK := 0.48                                        # So far before it somebody has turned to it already, and goes straight on; and backwards, before it turns away
const SIDLES := 0.90                                      # along the counter it goes sideways, if it isn't further than that
const ARM := 0.085                                        # an arm over the counter needs so much on both sides
const SITS := 0.20                                        # the middle of somebody who sits is so far behind its feet
const OWN := 0.72                                         # and its arms and cloaks may come so much nearer to each other
const KIN := 0.54                                         # a family sits closer, and stands closer on the road
const HOLDS: Array[String] = ["together", "leaving"]       # then they take each other's hands
const REACH := 0.60                                       # so far beside its food it can stand at the counter and still get it
const ONE := 0.70                                         # a gap between two at the counter that is narrower than this is of no use to anybody
const ENDS := 1.45                                        # of the counter
const KEEP := 6.0                                         # seconds before it is there a place at the counter is kept for somebody, not sooner
const SOON := 8                                           # steps: whoever is in its way only later is no reason to stop
const EARLIER := 1.5                                      # seconds: who is at the counter so much sooner goes first
const FAIR := 5.0                                         # who has waited so long for a place at the counter gets the next one
const STUCK := 7.0                                        # seconds
const QUEUE := 5                                          # so many may stand about near the counter and wait for a place, the next ones wait on their seats
const HELD := 0.7                                         # so long a friend's one lets somebody go first who is in its way only there,
const PASSES := 5.0                                       # and then it goes on
const BITS := 62                                          # of a whole number, for a row of places
const ALL := (1 << BITS) - 1
const MANY := 5                                           # steps that are looked at together while somebody is far away
const PIECES := 2.0                                       # so much is thought about in one picture of the game,
const LOOKS := 3                                          # and so many of those who walk are asked whether their way is still good

## what somebody walks, and when
class Trip:
	var from := 0.0                                       # the clock when it began
	var at: PackedVector2Array                            # where it is after so many half steps of walking,
	var gone: PackedFloat32Array                          # how many metres that are,
	var when: PackedInt32Array                            # and how many of them it has done at each step
	var look := 0.0
	var wish := {}
	var short := false                                    # it only comes to a stop
	var told := false                                     # the host has laid it,
	var held := INF                                       # and here somebody has been in its way since then
	var bumped := false
	var near := {}                                        # who was so near already when it set off: Traveler -> metres

	func ends() -> float:
		return from + (when.size() - 1) * STEP

	func half(clock: float) -> int:
		return when[clampi(roundi((clock - from) / STEP), 0, when.size() - 1)]

	func where(clock: float) -> Vector2:
		return at[half(clock)]

	## where that is of it which goes so far behind it, before it (below 0), or so far to its right
	func part(u: int, b: Vector3) -> Vector2:
		if b.x < 0.0:
			var g := gone[u] - b.x
			var v := u
			while v < at.size() - 1 and gone[v] < g:
				v += 1
			if gone[v] >= g or v == 0 or b.z < 0.30:           # its legs stop where it stops, only a bundle goes further
				return at[v]
			return at[v] + (at[v] - at[maxi(v - 3, 0)]).normalized() * (g - gone[v])
		if b.x > 0.0:
			var g := gone[u] - b.x
			var v := u
			while v > 0 and gone[v] > g:
				v -= 1
			if g >= 0.0 or at.size() < 2:
				return at[v]
			return at[0] + (at[mini(3, at.size() - 1)] - at[0]).normalized() * g
		var ahead := (at[mini(u + 1, at.size() - 1)] - at[maxi(u - 1, 0)]).normalized()
		return at[u] + Vector2(-ahead.y, ahead.x) * b.y

	## the same for the first `n` places of its way in one go
	func line(b: Vector3, n: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		out.resize(n)
		var v := 0
		var most := at.size() - 1
		if b.x == 0.0:
			for u in n:
				out[u] = part(u, b)
		elif b.x < 0.0:
			for u in n:
				var g := gone[u] - b.x
				v = maxi(v, u)
				while v < most and gone[v] < g:
					v += 1
				out[u] = at[v] if gone[v] >= g or v == 0 or b.z < 0.30 else at[v] + (at[v] - at[maxi(v - 3, 0)]).normalized() * (g - gone[v])
		else:
			for u in n:
				var g := gone[u] - b.x
				if g < 0.0:
					out[u] = part(u, b)
					continue
				while v < most and gone[v + 1] <= g:
					v += 1
				out[u] = at[v]
		return out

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
var searches := {}                                        # Traveler -> Search: who is looking for a way just now, the next one first
var news := false                                         # somebody stands where nobody could know it: all look again
var plans := 0                                            # for the checks: how often a way was laid,
var failed := 0                                           # how often there was none,
var braked := 0                                           # and how often somebody had to stop short
var same := SameWay.new(self)
var _aside: PackedVector2Array
var _rows := 0                                            # so many of them have been looked at
const ROWS := 24


func _init(g: Guests) -> void:
	guests = g


# ------------------------------------------------------------ how much room somebody takes

static func wide(t: Traveler) -> float:
	if not _wide.has(t.kind):
		_wide[t.kind] = float(Figure.of(t.kind, "round"))
	return _wide[t.kind]


static var _wide := {}
var _came := -1.0                                         # when the last one set out on the road


## What else there is of it beside that circle: [so far behind its middle, so far to its right, how wide]. A cloak flies only while it `walks`
static func _more(t: Traveler, walks: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if walks:
		for o: Array in [["ahead", -1.0], ["flies", 1.0]]:
			var far_ := float(Figure.of(t.kind, o[0]))
			if far_ > wide(t) + 0.05:
				out.append(Vector3(o[1] * (far_ - 0.28), 0, 0.28))
	if t.feast and t.feast.low:
		out.append(Vector3(0.28, 0, 0.23))                    # who kneels has its feet far behind it
	if t.load_ and is_instance_valid(t.load_.node):
		var s := t._load_size()
		out.append(Vector3(float(Figure.of(t.kind, "behind")) + s.z * 0.5, 0, maxf(s.x, s.z) * 0.5 + 0.05))
		out.append(Vector3(-0.42, 0, 0.32))                   # bent under it, and it puts it down before its feet
	if t.leads:
		out.append_array([Vector3(1.5, 0, 0.6), Vector3(2.5, 0, 0.7), Vector3(3.6, 0, 0.9), Vector3(4.8, 0, 0.9)])
	for k: Little in t.kids.filter(func(k: Variant) -> bool: return is_instance_valid(k)):
		if _led(k) or t.state == "together" or t.state == "leaving" and t.sets_off:
			out.append(Vector3(0, Puppet.SIGN[k.hand] * k.apart(), wide(k)))
	return out


## the same as one circle round its middle
static func _all_of_it(main: float, more: Array[Vector3]) -> float:
	for b in more:
		main = maxf(main, absf(b.x) + absf(b.y) + b.z)
	return main


## so wide it is for a way between others: with the children at its hands, and with what is so wide behind it
static func _abreast(t: Traveler, more: Array[Vector3]) -> float:
	var out := wide(t)
	for b in more:
		out = maxf(out, absf(b.y) + b.z)
	return out


static func _part(p: Vector2, yaw: float, b: Vector3) -> Vector2:
	return p + Vector2(sin(yaw), cos(yaw)) * b.x + Vector2(cos(yaw), -sin(yaw)) * b.y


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
	return _everybody.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != t)


var arms := {}                                            # Traveler -> where at the counter it has something to do: x, so far to both sides
var _why := ""                                            # the last way was no good because
var tells := OS.has_environment("WHY")
var _everybody := []
var _seen := -1.0
var _all_size := 0


## beside others who look the same way: on its seat, round a tray with them, or at the counter
func _seated(t: Traveler, p: Vector2) -> bool:
	return p.y < Traveler.BEFORE + UP_TO and absf(p.x) < ENDS + 0.2 or t.feast and p.distance_to(Vector2(t.feast.at.x, t.feast.at.z)) < BY_SEAT or t.seat_spot and p.distance_to(Vector2(t.seat_spot.at.x, t.seat_spot.at.z)) < BY_SEAT


## how far the middles of these two have to be apart when they are there
func apart(t: Traveler, p: Vector2, o: Traveler, q: Vector2) -> float:
	if kin(t, o) and p.y > 2.0 and (t.state in HOLDS or o.state in HOLDS or _seated(t, p) or _seated(o, q)):
		return KIN
	return _room(t, p) + _room(o, q)


## and how much of it is this one's
func _room(t: Traveler, p: Vector2) -> float:
	return (side(t) if p.y < 2.0 else minf(SIDE, wide(t))) if _seated(t, p) else wide(t)


static func side(t: Traveler) -> float:
	if not _side.has(t.kind):
		_side[t.kind] = float(Figure.of(t.kind, "side"))
	return _side[t.kind]


static var _side := {}


# ------------------------------------------------------------ what a traveler asks for

## Through these points and no further. `x`: the last one is free to choose, somewhere at the counter near there. `live` says it anew all the time.
## `reach`: so far beside it is near enough
func walk(t: Traveler, points: Array, facing: float, x := INF, live := Callable(), reach := REACH) -> void:
	var w := {start = t.spot, points = points, facing = facing, x = x, live = live, reach = reach, since = clock, tried = clock, next = clock, aside = 0.0}
	wishes[t] = w
	searches.erase(t)
	if same.follows():
		same.asks(t, w)
		return
	same.tell(t, w)                                           # the friends hear at once that it waits for its way, also if that takes some pictures to find
	w.first = true
	_seek(t, w)
	while _done < PIECES and searches.has(t):                 # at once, if nobody else has needed this picture
		_go_on(t)


## it stands at the counter already: can it reach that from there without another one's arms in its way?
func reaches(t: Traveler, x: float) -> bool:
	_drop()
	if absf(t.spot.z - Traveler.BEFORE) > 0.06 or absf(t.spot.x - x) > REACH or t.walking():
		return false
	if not same.follows() and _before(t, x, REACH, _taken(t, {x = x, since = -INF}, clock)) != t.spot:
		return false
	arms[t] = Vector2(x, ARM)
	return true


## At the far end of the road: is there room for one more, or does the last one still stand there? (The next one isn't to be seen until then)
func may_come(t: Traveler) -> bool:
	var p := Vector2(t.spot.x, t.spot.z)
	var road: Vector3 = Paths.way_in()[0]
	if p.distance_to(Vector2(road.x, road.z)) > 0.1:          # a friend came into the game while it was on its way
		return true
	if same.follows() and same.knows(t):
		return true
	if _came == clock:                                        # one after the other, also when several were called at once
		return false
	for o: Traveler in _others(t):
		var more := _more(o, true)
		if not kin(t, o) and ([Vector3(0, 0, wide(o))] + more).any(func(b: Vector3) -> bool: return p.distance_to(_part(middle(o), o.yaw, b)) < wide(t) + b.z + 0.40):
			return false
	_came = clock
	return true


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
	arms.erase(t)
	searches.erase(t)
	same.forget(t)
	news = true


## so fast it may go now, if it wants to go `fast`
func at_most(t: Traveler, fast: float) -> float:
	var trip: Trip = trips.get(t)
	if trip == null:
		return fast
	var late := trip.due(clock + 0.25) - t._gone
	var want := clampf(late / 0.25, 0.0, fast * (1.5 if trip.told and late > 1.0 else 1.2))
	if want > 0.0 and not (trip.told and _passes(trip)) and _bumps(t):
		t.speed = 0.0
		if trip.held == INF:
			trip.held = clock
		if not trip.bumped and not trip.told:                                   # another way, from where it stands now
			trip.bumped = true
			trip.look = clock + STEP
		return 0.0
	return want


## At the host's they didn't meet: somebody is late here, and must not be later still because of that
func _passes(trip: Trip) -> bool:
	if clock > trip.held + HELD + PASSES:
		trip.held = INF
	return clock > trip.held + HELD and trip.held < INF


## The last look before a step, for whatever nobody thought of. Closer than that it doesn't go to anybody
func _bumps(t: Traveler) -> bool:
	var p := Vector2(t.spot.x, t.spot.z)
	var ahead := t._way.sample_baked(t._gone + 0.06)
	var q := Vector2(ahead.x, ahead.z)
	for o: Traveler in _others(t):
		var m := middle(o)
		var d := q.distance_to(m)
		if d < 1.8 and d < p.distance_to(m) - 0.002 and d < minf(apart(t, q, o, m) * _squeeze(t, o) - 0.10, trips[t].near.get(o, INF) - 0.04):
			return true
	return false


# ------------------------------------------------------------ all the time

func tick(dt: float) -> void:
	var at := Time.get_ticks_usec()
	clock += dt
	_done = 0.0
	if _rows < ROWS:
		_quiet_places(_rows + 1)
	_drop()
	_mind_stuck(dt)
	_look_ahead()
	for t: Traveler in wishes.keys():
		var w: Dictionary = wishes[t]
		if clock < w.next or searches.has(t):
			continue
		if w.has("told"):                                     # a friend's one has waited for news from the host, in vain
			w.erase("told")
			same.lonely += 1
			if tells: _say(t, "ALONE")
		_seek(t, w)
	while _done < PIECES and searches:                        # one piece for each, until this picture has had enough
		_go_on(searches.keys()[0])
	_cost("a picture", at)


## is it still good, what they are walking?
func _look_ahead() -> void:
	if news:
		for trip: Trip in trips.values():
			trip.look = minf(trip.look, clock) if not trip.told else trip.look
	news = false
	var looks := LOOKS
	for t: Traveler in trips.keys():
		var trip: Trip = trips[t]
		if trip.told:
			continue
		if trip.bumped and (trip.short or wishes.has(t)):     # somebody is in its way while it only stops or goes aside: no further, it stands now
			trips.erase(t)
			t.take_way(null, INF)
			same.tell(t, trip.wish)
			continue
		if clock < trip.look or trip.short or looks == 0:     # (the others have their turn with the next picture)
			continue
		looks -= 1
		trip.look = clock + LOOK
		var meets := _meets(t, trip)
		if trip.bumped or not _on_time(t, trip) or _has_moved(trip.wish) or meets >= 0:
			if tells: _say(t, "its way is no good: off %.2f moved %s meets %d" % [trip.due(clock) - t._gone, _has_moved(trip.wish), meets])
			var s: Search = searches.get(t)
			if s == null:
				s = Search.new(t, trip.wish)
				searches[t] = s
			s.trip = trip
			s.touches = clock + meets * STEP if meets >= 0 else INF


func _on_time(t: Traveler, trip: Trip) -> bool:
	return absf(trip.due(clock) - t._gone) < 0.45


## those who have gone, or have arrived
func _drop() -> void:
	for t: Variant in trips.keys():
		if not is_instance_valid(t) or t._way == null:
			trips.erase(t)
	for t: Variant in wishes.keys():
		if not is_instance_valid(t) or not t.visible and t.state == "away":
			wishes.erase(t)
	for t: Variant in arms.keys():
		if not is_instance_valid(t):
			arms.erase(t)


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
					if tells: _say(t, "STUCK %s" % (wishes[t].get("why", "") if wishes.has(t) else "on its way"))


func _squeeze(t: Traveler, o: Traveler) -> float:
	var long: float = maxf(_stands.get(t, 0.0), _stands.get(o, 0.0)) - STUCK
	return 1.0 if long <= 0.0 else maxf(0.0, 1.0 - long * 0.10)


var _stands := {}                                         # Traveler -> seconds it has stood still on its way
var stuck := 0                                            # for the checks: how often


## Step by step beside all others: the first one where it would touch somebody, or -1
func _meets(t: Traveler, trip: Trip) -> int:
	var mine := _more(t, true)
	var flying := mine.size() - _more(t, false).size()        # so many of them only while it walks
	var my_all := _all_of_it(wide(t), mine)
	for o: Traveler in _others(t):
		var other: Trip = trips.get(o)
		var own := OWN if kin(t, o) else 1.0
		var its := _more(o, other != null)
		var its_flying := its.size() - _more(o, false).size()
		var all := my_all + _all_of_it(wide(o), its)
		var k := 0
		var d0 := middle(t).distance_to(middle(o))
		var d1 := PackedFloat32Array()                        # so near they are now, each part to each: nobody is blamed for that
		var squeeze := _squeeze(t, o)
		var until := clock + SURE * STEP
		for a: Trip in [trip, other]:                         # no place is promised to either of them yet: that is seen to when they come nearer
			if a and _is_late(a):
				until = minf(until, a.ends() - 8 * STEP)
			elif a and _vanishes(t if a == trip else o, a):
				until = minf(until, a.ends())
		while clock + k * STEP <= until:
			var c := clock + k * STEP
			var u := trip.half(c)
			var p := trip.at[u]
			var v := other.half(c) if other else 0
			var q := other.at[v] if other else middle(o)
			var least := p.distance_to(q) - all
			if least < 0.0:
				least = p.distance_to(q) - minf(apart(t, p, o, q) * squeeze, maxf(0.0, d0 - 0.02))
				var n := 0
				var there := u == trip.at.size() - 1
				var its_there := other and v == other.at.size() - 1
				for i in mine.size() + 1:
					var a := mine[i - 1] if i else Vector3.ZERO
					var pa := trip.part(u, a) if a else p
					for j in its.size() + 1:
						var b := its[j - 1] if j else Vector3.ZERO
						if i or j:
							var qb := q if not b else other.part(v, b) if other else _part(q, o.yaw, b)
							var r := (a.z if a else _room(t, p)) + (b.z if b else _room(o, q))
							var d := pa.distance_to(qb)
							if k == 0:
								d1.append(minf(d, d0) if d0 < 0.30 else d)
							if not (there and i > 0 and i <= flying) and not (its_there and j > 0 and j <= its_flying):
								least = minf(least, d - minf(r * squeeze * own, maxf(0.0, (d1[n] if d1 else INF) - 0.02)))
							n += 1
			if least < -0.03:
				return k
			k += maxi(1, int(least / 0.7))
	return -1


## it has found neither another way nor a place aside: it stops right there
func _brakes(t: Traveler, trip: Trip) -> void:
	var w := trip.wish
	braked += 1
	t.stop()
	same.tell(t, w)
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


# ------------------------------------------------------------ the search, a little of it in every picture of the game

enum {MORE, FOUND, NONE}

## Somebody looks for its way. When there is none that takes long, and on a phone everything would stand still for so long. So it is done in
## pieces: where it could go, when it could go there, and the same again with another way. Each piece looks at where all the others are just
## then, so it doesn't matter what has changed since the last one
class Search:
	var t: Traveler
	var w := {}
	var trip: Trip                                        # it walks this one until then, which is no good any more,
	var touches := INF                                    # because then it would touch somebody
	var loose := false                                    # it only has to make room, and wants to go nowhere
	var aside := false                                    # no longer where it wants to go, but to one of these to wait there
	var places: Variant = null
	var x := INF                                          # the place at the counter it looks for a way to
	# the piece that comes next
	var half := 0                                         # so wide (which of them),
	var ways := false                                     # also round where the others will walk,
	var soft := 0                                         # so round its corners (which of them)
	var list := []                                        # round whoever stands there,
	var from := Vector3.INF                               # from here
	var long := 0.0
	var slow := {}                                        # a way, but somebody is in it for long: {list, soft, takes}
	var takes_it := false                                 # and there is no better one

	func _init(who: Traveler, wish: Dictionary) -> void:
		t = who
		w = wish

	func anew() -> void:
		half = 0
		_first()

	func next_half() -> void:
		half += 1
		_first()

	func _first() -> void:
		ways = false
		soft = 0
		list = []
		slow = {}
		takes_it = false


var _done := 0.0                                          # so much was thought about already in this picture
var spent := {}                                           # for the checks: what -> (how often, microseconds together, the longest)

func _cost(what: String, since: int) -> void:
	var much := Time.get_ticks_usec() - since
	var was: Vector3i = spent.get(what, Vector3i.ZERO)
	spent[what] = Vector3i(was.x + 1, was.y + much, maxi(was.z, much))


func _seek(t: Traveler, w: Dictionary) -> void:
	plans += 1
	searches[t] = Search.new(t, w)


## the next piece of this one's search, and what follows from it
func _go_on(t: Variant) -> void:
	var s: Search = searches[t]
	searches.erase(t)                                         # (and it goes to the end of the line)
	if not is_instance_valid(t):
		return
	if s.trip and trips.get(t) != s.trip:
		s.trip = null
	if not s.trip and not s.loose and not is_same(wishes.get(t), s.w):
		return
	var at := Time.get_ticks_usec()
	var w := s.w
	var got := _aside_piece(s) if s.aside else _piece(s)
	_cost("a piece", at)
	if got == MORE:
		searches[t] = s
		return
	if got == FOUND:
		if s.aside and not s.loose and not wishes.has(t):
			wishes[t] = w                                     # there it goes on looking
		return
	if s.aside:
		if s.trip:
			if not s.trip.bumped and _on_time(t, s.trip) and _meets(t, s.trip) < 0:      # by now nobody is in its way any more
				return
			if not wishes.has(t):
				wishes[t] = w
			_brakes(t, s.trip)
		return
	failed += 1
	w.next = clock + AGAIN
	if s.trip:
		if s.touches > clock + SOON * STEP and _on_time(t, s.trip):      # until then a lot can happen
			s.trip.look = clock + AGAIN
			return
		w.tried = clock
	else:
		var first: bool = w.get("first", false)
		w.erase("first")
		if first and w.x != INF:                              # near the counter, and there it waits for its turn
			if t.spot.z < 3.0 and _in_peace(middle(t)):
				return
		elif clock - maxf(w.tried, w.aside) > PATIENCE and not trips.has(t) and not t.is_down() and not _in_peace(middle(t)):
			w.aside = clock + PATIENCE
		else:
			return
	s.aside = true
	s.anew()
	searches[t] = s


## towards where it wants to go
func _piece(s: Search) -> int:
	var t := s.t
	var w := s.w
	_drop()
	if _has_moved(w):
		w.x = w.live.call()
	var points := _rest(t, w)
	_later.clear()
	if w.x != INF:
		var there := _arrives(t, w, points)
		_whoever_is_later(t, w, there)
		var taken := _taken(t, w, there)
		w.taken = taken[1]                                    # (for the checks)
		var reach: float = w.get("reach", REACH)
		var p := _before(t, w.x, reach, taken)
		if p == Vector3.INF:
			var x := guests.other_slip(t, func(x: float) -> bool: return _before(t, x, REACH, taken) != Vector3.INF) if _length(t, points) < 9.0 else INF
			if x != INF:
				w.x = x
				p = _before(t, w.x, reach, taken)
		if p == Vector3.INF:
			if _length(t, points) < 9.0:
				w.why = "no place at the counter"
				_done += 0.25
				_later.clear()
				return NONE
			p = Vector3(clampf(w.x, -ENDS, ENDS), 0, Traveler.BEFORE)      # that is far away: by then there will be one
		if absf(p.x - s.x) > 0.02:                            # another place than with the last piece
			s.anew()
			s.x = p.x
		var last: Vector3 = points[-1] if points else t.spot
		var turned := Vector3(p.x, 0, Traveler.BEFORE + BACK)
		points = points + (Paths.way(last, turned) + [p] if last.distance_to(p) > BACK + 0.2 and not (_faces_it(t) and points.is_empty()) else [p])
	var got := _lay(s, points, w.facing)
	if got == FOUND:
		if w.x != INF:
			arms[t] = Vector2(w.x, ARM + REACH - w.get("reach", REACH))
		else:
			arms.erase(t)
		if tells: _say(t, "GOES to %.1f %.1f in %.1f s, %.1f m" % [trips[t].at[-1].x, trips[t].at[-1].y, trips[t].ends() - clock, trips[t].gone[-1]] if trips.has(t) else "is there")
		wishes.erase(t)
		for o: Traveler in _later:                            # they look again at once: that place may be taken now
			trips[o].look = 0.0
	_later.clear()
	return got


## somewhere near where it is in nobody's way
func _aside_piece(s: Search) -> int:
	var t := s.t
	var w := s.w
	if s.places == null:
		_done += 1.0
		_drop()
		var here := Vector2(t.spot.x, t.spot.z)
		var to_be := Vector2(w.x if w.x != INF else 0.0, 1.6)      # near the counter, where it has to go later
		var all := PackedVector3Array()
		for p in _quiet_places():
			var d := p.distance_to(here)
			if d < 7.0:
				all.append(Vector3(d * 0.3 + p.distance_to(to_be), p.x, p.y))
		all.sort()                                            # the best ones first
		var ends_ := _ends(t)
		s.places = []
		for a in all:
			var p := Vector2(a.y, a.z)
			if ends_.all(func(e: Array) -> bool: return p.distance_to(e[1]) >= apart(t, p, e[0], e[1]) + MORE_ROOM):
				s.places.append(p)
				if s.places.size() == 3:
					break
		return MORE if s.places else NONE
	var p: Vector2 = s.places[0]
	var to := Vector3(p.x, 0, p.y)
	var got := _lay(s, Paths.way(t.spot, to), Body.yaw_to(Vector3(0, 0, Traveler.BEFORE) - to))
	if got == FOUND and tells: _say(t, "ASIDE to %.1f %.1f, %.1f m (%s)" % [p.x, p.y, trips[t].gone[-1] if trips.has(t) else 0.0, w.get("why", "")])
	if got == NONE:
		s.places.pop_front()
		s.anew()
		return MORE if s.places else NONE
	return got


## what each of them decides and why, for whoever looks for a fault here: WHY=1 godot ...
func _say(t: Traveler, what: String) -> void:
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
	return p.x > Paths.FROM.x + 0.4 and p.x < Paths.TO.x - 0.4 and p.y < Paths.TO.y - 0.4      # (beside the cart, too)


func _length(t: Traveler, points: Array) -> float:
	var out := 0.0
	var p := t.spot
	for q: Vector3 in points:
		out += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return out


## it stands at the counter and looks at it, or is just arriving there
func _faces_it(t: Traveler) -> bool:
	return t.spot.z < Traveler.BEFORE + BACK - 0.05 and absf(t.spot.x) < ENDS + 0.2 and absf(angle_difference(t.yaw, 0.0)) < 0.7


## One piece of the way through these points: first where, then when
func _lay(s: Search, points: Array, facing: float) -> int:
	var t := s.t
	var w := s.w
	var list := t.corners(points)
	if list.size() < 2:                                       # it is there already
		same.tell(t, w)
		trips.erase(t)
		t.take_way(null, facing)
		return FOUND
	var all := _others(t)
	var head := []                                            # nobody turns round between two others: first a step back,
	var foot := []                                            # and the last one before the counter straight on
	var backwards := 0.0
	var end: Vector3 = list[-1]
	var row := end.z < Traveler.BEFORE + 0.06
	if _faces_it(t):
		if row and absf(end.x - t.spot.x) < SIDLES and not _between(t, end.x):
			list = [t.spot, end]
			backwards = INF
		elif clock - float(w.get("tried", clock)) < 6.0:      # (else somebody stands right behind it)
			head = [t.spot]
			list[0] = Vector3(t.spot.x, 0, Traveler.BEFORE + BACK)
			backwards = list[0].z - t.spot.z
	if row and list.size() > 2 and absf(list[-2].x - end.x) < 0.02 and absf(list[-2].z - Traveler.BEFORE - BACK) < 0.02:
		foot = [end]
		list.resize(list.size() - 1)
	var more := _more(t, true)
	var halves := [wide(t)] if _abreast(t, more) == wide(t) else [_abreast(t, more), wide(t)]
	if s.half >= halves.size():
		return NONE
	if s.list.is_empty() or s.from.distance_to(t.spot) > 0.02:
		_done += 1.0
		s.list = _round(t, list, all, halves[s.half], s.ways)
		s.from = t.spot
		if s.list.is_empty() and not s.ways:
			w.why = "no way round"
			s.next_half()
			return MORE if s.half < halves.size() else NONE
		if s.list.is_empty() or s.ways and _metres(s.list) >= s.long * 1.5 + 1.0:
			return _no_better(s, halves.size())
		if not s.ways:
			s.long = _metres(s.list)
		if t.speed < 0.05:                                    # (who walks is somewhere else with the next piece)
			return MORE
	_done += 1.0
	var curve := t.rounded(head + s.list + foot, SOFT[s.soft], not head.is_empty(), not foot.is_empty())
	var trip := _trip(t, curve, t.speed, backwards)
	if not _when(t, trip, all):
		w.why = _why                                          # (for the checks)
		if s.takes_it:
			s.next_half()
			return MORE if s.half < halves.size() else NONE
		if s.soft < SOFT.size() - 1:
			s.soft += 1
			return MORE
		if s.ways:
			return _no_better(s, halves.size())
		s.ways = true                                         # is there another one, round their ways, too?
		s.soft = 0
		s.list = []
		return MORE
	var takes := trip.ends() - clock
	if not s.ways and not s.takes_it and takes > trip.at.size() * HALF + SLOW:      # somebody is in its way for so long: the same question
		s.slow = {list = s.list, soft = s.soft, takes = takes}
		s.ways = true
		s.soft = 0
		s.list = []
		return MORE
	if s.ways and s.slow and takes >= s.slow.takes - 0.5:
		return _no_better(s, halves.size())
	trip.wish = w
	trip.look = clock + LOOK * randf_range(0.7, 1.3)
	for o: Traveler in all:
		var d := middle(t).distance_to(middle(o))
		if d < 1.0:
			trip.near[o] = d
	trips[t] = trip
	t.take_way(curve, facing, backwards)
	same.tell(t, w)
	return FOUND


const SOFT: Array[float] = [1.0, 0.3]

## Round the ways of the others it is no better. So the slow one, if there was one, or as narrow as it can
func _no_better(s: Search, halves: int) -> int:
	if s.slow:
		s.list = s.slow.list
		s.soft = s.slow.soft
		s.ways = false
		s.takes_it = true
		return MORE
	s.next_half()
	return MORE if s.half < halves else NONE


## does somebody sit or stand so near on that side (0 right, 1 left) that elbows have to stay in?
func beside(t: Traveler, s: int) -> bool:
	var right := Vector3(cos(t.yaw), 0, -sin(t.yaw)) * Puppet.SIGN[s]
	return _others(t).any(func(o: Traveler) -> bool: return o.spot.distance_squared_to(t.spot) < 0.90 * 0.90 and (o.spot - t.spot).dot(right) > 0.4)


## does anybody stand at the counter on its way there?
func _between(t: Traveler, x: float) -> bool:
	return _ends(t).any(func(e: Array) -> bool: return e[1].y < 2.0 and (e[1].x > t.spot.x) != (e[1].x > x))


static func _metres(list: Array) -> float:
	var out := 0.0
	for i in range(1, list.size()):
		out += (list[i - 1] as Vector3).distance_to(list[i])
	return out


# ------------------------------------------------------------ where: round those who stand there

## The same way, but not through anybody who stands on it now or soon will. []: somebody stands where it wants to go.
## `half`: so wide a way it needs to either side. `ways`: also not where somebody walks in the next seconds
func _round(t: Traveler, list: Array, all: Array, half: float, ways := false) -> Array:
	if list.size() < 2 or list.size() == 2 and list[0].distance_to(list[1]) < 0.05:
		return list
	var discs: Array[Vector3] = []
	var from := Vector2(list[0].x, list[0].z)
	var to := Vector2(list[-1].x, list[-1].z)
	for o: Traveler in all:
		var q := middle(o)
		var trip: Trip = trips.get(o)
		if trip:
			if ways:
				var r0 := half + _abreast(o, _more(o, false))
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
		var r := KIN if kin(t, o) else half + _room(o, q)
		r = minf((r + MORE_ROOM) * _squeeze(t, o), from.distance_to(q) - 0.01)
		if _seated(t, to) or to.y < Traveler.BEFORE + BACK + 0.01 and absf(to.x) <= ENDS:      # (there it was asked already who stands beside it)
			r = minf(r, to.distance_to(q) - 0.01)
		elif kin(t, o) and to.distance_to(q) > KIN - 0.05:    # beside its own it stops as near as they hold hands, also between two of them
			r = minf(r, to.distance_to(q) - 0.01)
		if r > 0.05:
			discs.append(Vector3(q.x, q.y, r))
		if trip == null:
			for b in _more(o, false):
				var e := _part(q, o.yaw, b)
				discs.append(Vector3(e.x, e.y, minf((b.z + half) * _squeeze(t, o), from.distance_to(e) - 0.01)))
	if discs.is_empty():
		return list
	var pts := PackedVector2Array()
	for p: Vector3 in list:
		pts.append(Vector2(p.x, p.z))
	var out := PackedVector2Array([pts[0]])
	var i := 0
	var marked := []
	while i < pts.size() - 1:
		if _open(out[-1], pts[i + 1], discs) and (not _in_camp(out[-1]) or not _in_camp(pts[i + 1]) or Paths._clear(out[-1], pts[i + 1])):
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


## out on the road: in a bow round the first one who stands there, on the side where that is shorter
func _past(a: Vector2, b: Vector2, discs: Array[Vector3]) -> PackedVector2Array:
	var first := Vector3.ZERO
	var near := INF
	for d in discs:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(d.x, d.y), a, b)
		if q.distance_to(Vector2(d.x, d.y)) < d.z and q.distance_to(a) < near:
			near = q.distance_to(a)
			first = d
	var m := Vector2(first.x, first.y)
	var turn := (a - m).angle_to(b - m)
	var far_ := (first.z + 0.05) / cos(deg_to_rad(20.0))
	for way: float in [turn, turn - signf(turn) * TAU]:
		var n := maxi(1, ceili(absf(way) / deg_to_rad(40.0)))
		var out := PackedVector2Array()
		for i in n + 1:
			out.append(m + Vector2.from_angle((a - m).angle() + way * i / n) * far_)
		out.append(b)
		var fine := true
		var last := a
		for q in out:
			if last != a and not _open(last, q, discs) or q != b and not Paths.open(q, 0.15):      # (the first step is straight away from it)
				fine = false
				break
			last = q
		if fine:
			return out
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
func _trip(t: Traveler, curve: Curve3D, speed: float, backwards := 0.0) -> Trip:
	var trip := Trip.new()
	trip.from = clock
	var long := curve.get_baked_length()
	var quick := t.turns_round()
	var gone := 0.0
	var v := speed
	var first := curve.sample_baked(minf(backwards + 0.25, long)) - curve.sample_baked(minf(backwards, long))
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
		if gone < backwards:
			want = minf(want, sqrt(4.0 * (backwards - gone)) + 0.25)
		v = move_toward(v, want, dt * (3.2 if want > v else 4.0))
		if gone >= backwards:
			if off > 0.9 and gone < backwards + Body.TURN_ROOM:
				v = minf(v, 0.25)
			off = maxf(0.0, off - 3.0 * dt * quick)
		gone += v * dt
	var end := curve.sample_baked(long)
	trip.at.append(Vector2(end.x, end.z))
	trip.gone.append(long)
	trip.when = PackedInt32Array([0])
	return trip


## Fills in when it walks and when it stands still, so that it touches nobody. false: that isn't possible with this way.
## Every step is a row of bits, one for each place on its way: somebody is there then. So a whole row is looked at in one go
func _when(t: Traveler, trip: Trip, all: Array) -> bool:
	var at := trip.at
	var n := at.size() - 1
	var near := n <= 2 * AHEAD
	var high := n / 2 + WAITS if near else AHEAD              # steps that count
	var w := mini(n, 2 * high) + 1
	var words := (w - 1) / BITS + 1
	var bad := PackedInt64Array()                             # somebody is there at this step,
	bad.resize((high + 2) * words)
	var taken := PackedInt64Array()                           # and from this step on somebody stands there for good
	taken.resize((high + 2) * words)
	var any := false
	var fastest := 0.02
	for u in range(1, w):
		fastest = maxf(fastest, trip.gone[u] - trip.gone[u - 1])
	var wide_ := PackedFloat32Array()                         # (filled in where somebody comes near)
	wide_.resize(w)
	var mine := _more(t, true)
	var flying := mine.size() - _more(t, false).size()        # so many of them only while it walks
	var my_all := _all_of_it(wide(t), mine)
	var parts: Array[PackedVector2Array] = [at]               # where each of its circles is,
	var half := PackedFloat32Array([0.0])                     # and how wide that one is
	for b in mine:
		parts.append(trip.line(b, w))
		half.append(b.z)
	for o: Traveler in all:
		var other: Trip = trips.get(o)
		var near_kin := kin(t, o)
		var squeeze := _squeeze(t, o)
		var stays := middle(o)
		var d0 := maxf(0.0, at[0].distance_to(stays) - 0.01)
		var its := _more(o, other != null)
		var still := _more(o, false).size()                   # (a cloak doesn't fly any more when it has arrived, and that one comes first)
		var touch := my_all + _all_of_it(wide(o), its)
		if other == null and d0 > touch + trip.gone[w - 1]:   # it doesn't come that far
			continue
		var d1 := PackedFloat32Array()                        # so near they are now, each part to each: nobody is blamed for that,
		var in_it := d0 if d0 < 0.30 else INF                 # and who stands right in somebody must get out of there somehow
		var last := 0
		var later: bool = o in _later
		if other:
			last = mini(high, ceili((other.ends() - clock) / STEP) - (8 if later else 0))
		var k := -1
		while k < last:
			k += 1
			var c := clock + k * STEP
			var stands := other == null or k == last and not later and c >= other.ends() - 0.001 and not _vanishes(o, other)
			var v := other.half(c) if other else 0
			var q := other.at[v] if other else stays
			if k + MANY < last:                               # so far away that it needn't be looked at for some steps?
				var off := touch + other.gone[other.half(c + MANY * STEP)] - other.gone[v]
				var to := mini(w - 1, 2 * (k + MANY + 1))
				var x := 0
				while x <= to:
					var far_ := at[x].distance_to(q) - off
					if far_ < 0.0:
						break
					x += maxi(1, int(far_ / fastest))
				if x > to:
					k += MANY
					continue
			var qs := PackedVector2Array()
			var rs := PackedFloat32Array()
			var skip := its.size() - still if stands else 0
			var most := w - 1 if stands else mini(w - 1, 2 * (k + 1))
			var u := 0
			while u <= most:
				var p := at[u]
				var much := p.distance_to(q)
				var d := much - touch
				if d < 0.0:
					if qs.is_empty():
						qs.append(q)
						rs.append(_room(o, q))
						for j in range(skip, its.size()):
							qs.append(other.part(v, its[j]) if other else _part(q, o.yaw, its[j]))
							rs.append(its[j].z)
						if d1.is_empty():
							for i in parts.size():
								for j in its.size() + 1:
									var b := its[j - 1] if j else Vector3.ZERO
									d1.append(minf(in_it, maxf(0.0, parts[i][0].distance_to(stays if not b else other.part(other.half(clock), b) if other else _part(stays, o.yaw, b)) - 0.01)))
					if wide_[u] == 0.0:
						wide_[u] = _room(t, p)
					d = much - minf((apart(t, p, o, q) if near_kin else wide_[u] + rs[0]) * squeeze, d0)
					if parts.size() + qs.size() > 2:
						for i in parts.size():
							if u == n and i > 0 and i <= flying:
								continue
							for j in qs.size():
								if i or j:
									d = minf(d, parts[i][u].distance_to(qs[j]) - minf(((half[i] if i else wide_[u]) + rs[j]) * (squeeze * OWN if near_kin else squeeze), d1[i * (its.size() + 1) + (j + skip if j else 0)]))
				if d >= 0.0:
					u += maxi(1, int(d / fastest))
					continue
				var bit := 1 << (u % BITS)
				bad[k * words + u / BITS] |= bit
				if stands:
					taken[k * words + u / BITS] |= bit
					any = true
				u += 1
	# now each row with the one before it and the one after it, and who has come to stay is there in all later ones
	var full := PackedInt64Array()
	full.resize((high + 1) * words)
	for i in words:
		var stood := 0
		for k in high + 1:
			stood |= taken[k * words + i]
			full[k * words + i] = stood | bad[k * words + i] | bad[(k + 1) * words + i] | (bad[(k - 1) * words + i] if k else 0)
		taken[high * words + i] = stood
	var end_word := n / BITS
	var end_bit := 1 << (n % BITS)
	var earliest := 0                                         # before that somebody still passes where it wants to stay
	if near and not (t.state == "leaving" and not _in_camp(at[-1])):
		if taken[high * words + end_word] & end_bit:
			_why = "its end is taken"
			return false
		for k in high + 1:
			if (bad[k * words + end_word] | bad[(k + 1) * words + end_word] | (bad[(k - 1) * words + end_word] if k else 0)) & end_bit:
				earliest = k + 1
	# from the end back to now: from which places can it still get there?
	var good := PackedInt64Array()
	good.resize((high + 1) * words)
	for k in range(high, -1, -1):
		for i in words:
			var here := (ALL if not near and k == high else 0) | (end_bit if near and k >= earliest and i == end_word else 0)
			if k < high:
				var g := good[(k + 1) * words + i]
				here |= g | g >> 1 | g >> 2
				if i < words - 1:
					g = good[(k + 1) * words + i + 1]
					here |= (g & 1) << (BITS - 1) | (g & 3) << (BITS - 2)
			good[k * words + i] = here & (~full[k * words + i] if k else ALL) & ALL
	if not good[0] & 1:
		_why = "somebody stands on it" if any else "always somebody walking there"
		return false
	var u_ := 0                                               # and from now on always as fast as it can
	var k_ := 0
	var when := PackedInt32Array([0])
	while not (near and u_ == n and k_ >= earliest or not near and k_ == high):
		k_ += 1
		for go: int in [2, 1, 0]:
			var to := mini(u_ + go, w - 1)
			if good[k_ * words + to / BITS] & (1 << (to % BITS)):
				u_ = to
				break
		when.append(u_)
	while when[-1] < n:
		when.append(mini(when[-1] + 2, n))
	trip.when = when
	return true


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


## What others have of the counter, from here to there, as this one sees it when it arrives (`there`): first the places where somebody stands,
## then those for whoever goes first. Returns [the first ones, all]
func _taken(t: Traveler, w: Dictionary, there: float) -> Array:
	var z := Traveler.BEFORE
	var mine := side(t)
	var taken: Array[Vector2] = []
	for e: Array in _ends(t):
		var q: Vector2 = e[1]
		var r := _room(e[0], q)
		var off := q.y - z
		if off < r + mine:                                    # a circle that is further back takes less of the counter away
			var half := sqrt((r + mine) * (r + mine) - off * off) - mine
			var its := Vector2(q.x - half, q.x + half)
			if off < 0.1 and arms.has(e[0]):                  # and where its arms have to be
				var a: Vector2 = arms[e[0]]
				its = Vector2(minf(its.x, a.x - a.y), maxf(its.y, a.x + a.y))
			taken.append(its)
	var stand := taken.duplicate()
	for o: Traveler in wishes:                                # who has waited longer and is as near goes first
		var v: Dictionary = wishes[o]
		if o != t and v.x != INF and _rank(o, v) < _rank(t, w) and _about(o, v) < there + EARLIER:
			var half := side(o) if clock - float(v.since) > FAIR else 0.2      # nobody gets in its way again and again
			taken.append(Vector2(v.x - half, v.x + half))
	return [stand, taken]


## The free place at the counter that is nearest to `x`, or INF. Who stands near enough already stays there
func _before(t: Traveler, x: float, reach: float, taken: Array) -> Vector3:
	var z := Traveler.BEFORE
	var mine := side(t)
	var arm := ARM + REACH - reach                            # so far to both sides of there it has something to do
	if absf(t.spot.z - z) < 0.06 and absf(t.spot.x - x) < reach:
		var from := minf(t.spot.x - mine, x - arm) + 0.01
		var to := maxf(t.spot.x + mine, x + arm) - 0.01
		if taken[0].all(func(d: Vector2) -> bool: return d.y <= from or d.x >= to):
			return t.spot
	var p := _gap(taken[1], x, mine, reach, arm)
	return Vector3(p, 0, z) if p != INF else Vector3.INF


## The middle of somebody who is twice `half` wide, as near to `x` as there is room between all these, and so that no gap is left that is too
## narrow for the next one
static func _gap(taken: Array[Vector2], x: float, half: float, reach := REACH, arm := ARM) -> float:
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
			if d.y > minf(p - half, x - arm) + 0.001 and d.x < maxf(p + half, x + arm) - 0.001:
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
	_drop()
	for o: Traveler in wishes:
		if o != t and wishes[o].x != INF and absf(wishes[o].x - t.spot.x) < 1.0 and not kin(t, o):
			return true
	return false


## Whoever sits stays there as long as too many stand about already and wait for the counter
func its_turn() -> bool:
	_drop()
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


## where one can wait. Looked for when the game begins, one row of them in each picture
func _quiet_places(rows := ROWS) -> PackedVector2Array:
	while _rows < rows:
		for x in range(-11, 12):
			var p := Vector2(x * 0.4, 1.8 + _rows * 0.4)
			if Paths.open(p, 0.45) and _in_peace(p):
				_aside.append(p)
		_rows += 1
	return _aside


## whoever has to wait for its seat: not at the counter, others need that
func aside(t: Traveler) -> void:
	if not _in_peace(middle(t)):
		var s := Search.new(t, {points = [], facing = INF, x = INF, start = t.spot, since = clock, next = clock, aside = 0.0})
		s.loose = true
		s.aside = true
		searches[t] = s


