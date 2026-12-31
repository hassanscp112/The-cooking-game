class_name TravelWay
extends RefCounted
## The track of the horses as one smooth line, measured in metres. Whoever drives draws it further with every step (travel/coachman.gd), and everything that rolls
## asks here where it is: carts run in the track of their horses, and stand in the same place for every player when only the line and one number are told.

const STEP := 0.25               # metres between two of its points

const ROUND := 9                 # so many points on both sides are mixed into each one: no corner is left

var line := PackedVector2Array()
var base := 0.0                  # how many metres its first point has: a friend who comes late hears only the last piece of it
var long: float:                 # how far it goes
	get: return base + (line.size() - 1) * STEP


## straight on: so far behind `from` it begins, there it has `at_from` metres, and so far before it it ends
static func straight(from: Vector2, to: Vector2, behind_: float, ahead: float, at_from: float) -> TravelWay:
	var w := TravelWay.new()
	w.base = at_from - behind_
	for i in ceili((behind_ + ahead) / STEP) + 1:
		w.line.append(from + to.normalized() * (i * STEP - behind_))
	return w


## a line through these places without corners
static func through(points: PackedVector2Array) -> TravelWay:
	var w := TravelWay.new()
	var even := PackedVector2Array()
	var left := 0.0
	for i in points.size() - 1:
		var far := points[i].distance_to(points[i + 1])
		while left < far:
			even.append(points[i].lerp(points[i + 1], left / far))
			left += STEP
		left -= far
	for turn in 2:                                           # twice, so that it bends softly too
		var soft := even.duplicate()
		for i in even.size():
			var n := mini(ROUND, mini(i, even.size() - 1 - i))      # its ends stay where they are
			var sum := Vector2.ZERO
			for k in range(i - n, i + n + 1):
				sum += even[k]
			soft[i] = sum / (2 * n + 1)
		even = soft
	w.line = even
	return w


func at(s: float) -> Vector2:
	var u := (s - base) / STEP
	var i := clampi(int(floorf(u)), 0, line.size() - 2)
	return line[i] + (line[i + 1] - line[i]) * (u - i)       # before and behind it goes straight on


func dir(s: float) -> Vector2:
	return (at(s + 0.3) - at(s - 0.3)).normalized()


## how sharp it bends there, one through the radius: more than 0 to the right
func bend(s: float) -> float:
	var a := at(s) - at(s - 0.5)
	return a.angle_to(at(s + 0.5) - at(s)) / 0.5


## nothing of it is left beyond this place
func cut(s: float) -> void:
	line.resize(clampi(int(floorf((s - base) / STEP + 0.0001)) + 1, 2, line.size()))


## how far along the way the place is that is nearest to `q`, between these two
func near(q: Vector2, from: float, to: float) -> float:
	var best := from
	var least := INF
	while from <= to:
		var far := q.distance_squared_to(at(from))
		if far < least:
			least = far
			best = from
		from += 0.2
	return best


## its points from here on: [number of the first one, the points]
func tell(from: float) -> Array:
	var i := clampi(int(floorf((from - base) / STEP)), 0, line.size() - 2)
	return [roundi(base / STEP) + i, line.slice(i)]


## The same from a friend: from the first one on it goes like this now. 0: a piece between is missing, 1: it goes on as it was, 2: what was known of it is wrong
func hear(first: int, points: PackedVector2Array) -> int:
	var i := first - roundi(base / STEP)
	if i < 0 or i > line.size() or points.size() < 2:
		return 0
	var both := mini(line.size() - i, points.size())
	var other := both > 0 and line[i + both - 1].distance_to(points[both - 1]) > 0.002
	line.resize(i)
	line.append_array(points)
	return 2 if other else 1


## The way of a cart that stands in the middle of the camp, looks to -x and is pulled onto this one: straight, a quarter turn to its left, and from there on
## it runs in the tracks of the first. Its own metres are those of the first cart plus `more`
func behind(middle: Vector2) -> TravelWay:
	var k := 0                                               # the point of this line where it comes in
	while k < line.size() - 1 and line[k + 1].y - middle.y <= middle.x - line[k + 1].x + 0.0001:
		k += 1
	var r := line[k].y - middle.y
	var back := PackedVector2Array()                         # from there to where it stands, and a few metres more
	var turn := r * PI * 0.5
	var far := middle.x - (line[k].x + r) + 4.0
	var i := 1
	while i * STEP < turn + far:
		var l := i * STEP
		back.append(line[k] + Vector2(r - r * cos(l / r), -r * sin(l / r)) if l < turn else Vector2(line[k].x + r + l - turn, middle.y))
		i += 1
	back.reverse()
	var w := TravelWay.new()
	w.line = back + line.slice(k)
	w.more = (back.size() - k) * STEP
	return w


var more := 0.0                  # see behind()


## How a cart with its front wheels `ahead` and its back wheels `after` its middle lies on this way, `far` along it. Every bump is spread over `soft` metres to both
## sides. `kept`: a Dictionary of whoever asks, so that the land isn't looked up again in every picture
func bed(far: float, ahead: float, after: float, kept: Dictionary, soft := 1.4) -> Transform3D:
	var a := at(far + ahead)
	var b := at(far - after)
	var d := (a - b).normalized()
	var side := Vector2(-d.y, d.x) * 0.62
	var h := [0.0, 0.0, 0.0, 0.0]
	var all := 0.0
	var n := roundi(soft / 0.1)
	var mid := roundi(far / 0.1)
	for i in range(mid - n, mid + n + 1):
		if not kept.has(i):
			var a_ := at(i * 0.1 + ahead)
			var b_ := at(i * 0.1 - after)
			var s_ := (a_ - b_).normalized().orthogonal() * -0.62
			kept[i] = [a_ - s_, a_ + s_, b_ - s_, b_ + s_].map(func(p: Vector2) -> float: return Clearing.high(p))
		var u := (i * 0.1 - far) / soft
		var w := pow(maxf(0.0, 1.0 - u * u), 2.0)
		all += w
		for k in 4:
			h[k] += kept[i][k] * w
	for k in 4:
		h[k] /= all
	var x := Vector3(a.x - b.x, (h[0] + h[1] - h[2] - h[3]) * 0.5, a.y - b.y).normalized()
	var z := Vector3(side.x * 2, (h[1] + h[3] - h[0] - h[2]) * 0.5, side.y * 2).normalized()
	var y := z.cross(x).normalized()
	var part := after / (ahead + after)                       # its middle isn't in the middle between the wheels
	var m := b.lerp(a, part)
	return Transform3D(Basis(x, y, x.cross(y)), Vector3(m.x, lerpf((h[2] + h[3]) * 0.5, (h[0] + h[1]) * 0.5, part), m.y))
