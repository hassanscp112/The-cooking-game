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


## From where the cart stands as a kitchen, past the camp's left edge onto the road, through the east gate, over the roofed bridge and up the village street to the meadow above it.
## Only land that was there already
static func to_the_meadow() -> TravelWay:
	# straight on until the horse is well in front of the cart, or whoever sits on the bench looks past it
	var z := OpenCart.PARKED.origin.z
	var p := PackedVector2Array([Vector2(-2.6, z)])
	for i in 7:                                              # round to the road, as wide as there is room
		p.append(Vector2(4.8, z + 5.6) + Vector2.from_angle(-PI * 0.5 + PI * 0.5 * i / 6.0) * 5.6)
	p.append_array([Vector2(10.2, 8.2), Vector2(9.7, 11.4)])
	for q: Array in Clearing.camp().road:
		if q[1] > 16.8 and q[0] > 9.0 and VillageLand.ahead(Vector2(q[0], q[1])) < 0.5:
			p.append(Vector2(q[0], q[1]))
	for q: Array in VillageLand.info().road:
		if q[0] > 121.0:
			break
		p.append(Vector2(q[0], q[1]))
	p.append_array([Vector2(126.0, 52.6), Vector2(131.0, 51.7), Vector2(136.0, 50.8), Vector2(141.0, 49.7), Vector2(146.0, 48.4), Vector2(148.5, 47.7)])
	return through(p)
