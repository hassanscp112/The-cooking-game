class_name TravelWay
extends RefCounted
## A road from one camping place to another as one smooth line, measured in metres from its beginning. Everything that rolls asks here where it is,
## so every player's cart stands in the same place when only one number is told.

const STEP := 0.25               # metres between two of its points
const ROUND := 9                 # so many points on both sides are mixed into each one: no corner is left

var line := PackedVector2Array()
var long := 0.0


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
	w.long = (even.size() - 1) * STEP
	return w


func at(s: float) -> Vector2:
	var u := s / STEP
	var i := clampi(int(floorf(u)), 0, line.size() - 2)
	return line[i] + (line[i + 1] - line[i]) * (u - i)       # before and behind it goes straight on


func dir(s: float) -> Vector2:
	return (at(s + 0.3) - at(s - 0.3)).normalized()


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


## From where the cart stands as a kitchen, past the camp's left edge onto the road, through the east gate, over the roofed bridge and up the village street to the meadow above it.
## Only land that was there already
static func to_the_meadow() -> TravelWay:
	# straight on until the horse is well in front of the cart, or whoever sits on the bench looks past it
	var z := OpenCart.PARKED.origin.z
	var p := PackedVector2Array([Vector2(-2.6, z)])
	for i in 7:                                              # round to the road, as wide as there is room
		p.append(Vector2(4.8, z + 5.6) + Vector2.from_angle(-PI * 0.5 + PI * 0.5 * i / 6.0) * 5.6)
	p.append_array([Vector2(10.2, 8.2), Vector2(9.7, 11.4)])
	return through(_by_the_road(p))


## The same from where the first cart stands as the storage: straight ahead, and round the camp's front to the road. The food cart is pulled onto this line
## behind it, see behind()
static func from_the_store(store: Vector3) -> TravelWay:
	var p := PackedVector2Array([Vector2(store.x, store.z - BEFORE)])
	for i in 9:
		p.append(Vector2(store.x + 5.6, 7.2) + Vector2.from_angle(PI - PI * 0.5 * i / 8.0) * 5.6)
	p.append_array([Vector2(2.5, 13.5), Vector2(4.8, 13.6), Vector2(7.08, 14.27), Vector2(8.82, 15.78)])
	return through(_by_the_road(p))


const BEFORE := 2.6              # so far before the cart's middle a way begins


## and from the camp's edge to the meadow, for both
static func _by_the_road(p: PackedVector2Array) -> PackedVector2Array:
	for q: Array in Clearing.camp().road:
		if q[1] > 16.8 and q[0] > 9.0 and VillageLand.ahead(Vector2(q[0], q[1])) < 0.5:
			p.append(Vector2(q[0], q[1]))
	for q: Array in VillageLand.info().road:
		if q[0] > 121.0:
			break
		p.append(Vector2(q[0], q[1]))
	p.append_array([Vector2(126.0, 52.6), Vector2(131.0, 51.7), Vector2(136.0, 50.8), Vector2(141.0, 49.7), Vector2(146.0, 48.4), Vector2(148.5, 47.7)])
	return p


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
	w.long = (w.line.size() - 1) * STEP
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
