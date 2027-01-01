class_name CartLine
## The way of a cart as one line, and the timetable of whoever goes with it. All of it follows from the land and the shops, so every device works out the same,
## and the clock alone says how far along everything is: nobody has to tell anybody. farmer_way.gd and trader_way.gd make one each.
##   puller(m)  axle(m)  turned(m)    so many metres along: what pulls the cart, its axle behind, and how it is turned
##   plan       [{what, t0, t1, ...}, ...]     one thing after the other, t0 and t1 in seconds since half past five in the morning, when the day changes

const STEP := 0.1

var pull := PackedVector2Array()
var axles := PackedVector2Array()
var walk := PackedVector2Array()                             # where whoever leads the horse walks, for each of these points
var at := {}                                                 # name of a halt -> metres
var plan := []


## round through all these places, and the axle drawn behind like anything on a pole of this length. marks: name of a halt -> number of its place. led: where
## whoever leads it walks, seen from what pulls: to its right, and before it
static func through(places: Array[Vector2], marks: Dictionary, pole: float, led := Vector2.ZERO) -> CartLine:
	var out := CartLine.new()
	var n := places.size()
	var t := PackedFloat32Array([0.0])
	for i in range(1, n):
		t.append(t[-1] + sqrt(places[i].distance_to(places[i - 1])))
	var m: Array[Vector2] = []
	for i in n:
		if i == 0 or i == n - 1:
			var k := mini(i, n - 2)
			m.append((places[k + 1] - places[k]) / (t[k + 1] - t[k]))
			continue
		var a := (places[i] - places[i - 1]) / (t[i] - t[i - 1])
		var b := (places[i + 1] - places[i]) / (t[i + 1] - t[i])
		m.append(a.lerp(b, (t[i] - t[i - 1]) / (t[i + 1] - t[i - 1])))
	out.pull.append(places[0])
	var far := 0.0                                           # metres of the curve so far
	var was := places[0]
	for i in n - 1:
		var h := t[i + 1] - t[i]
		var steps := maxi(4, int(places[i].distance_to(places[i + 1]) / 0.02))
		for j in range(1, steps + 1):
			var u := float(j) / steps
			var p := (2.0 * u * u * u - 3.0 * u * u + 1.0) * places[i] + (u * u * u - 2.0 * u * u + u) * h * m[i] \
					+ (3.0 * u * u - 2.0 * u * u * u) * places[i + 1] + (u * u * u - u * u) * h * m[i + 1]
			var d := was.distance_to(p)
			while far + d >= out.pull.size() * STEP:
				out.pull.append(was.lerp(p, (out.pull.size() * STEP - far) / d))
			far += d
			was = p
		for name_: String in marks:
			if marks[name_] == i + 1:
				out.at[name_] = far
	var first := out.pull[0] - (out.pull[1] - out.pull[0]).normalized() * pole
	for again in 2 if places[0] == places[-1] else 1:        # a whole round: it begins as it stood at the end
		if again:
			first = out.axles[-1]
		out.axles = PackedVector2Array([first])
		for i in range(1, out.pull.size()):
			out.axles.append(out.pull[i] - (out.pull[i] - out.axles[-1]).normalized() * pole)
	for i in out.pull.size():
		var d := Vector2.from_angle(out._points(i * STEP))
		out.walk.append(out.pull[i] + Vector2(-d.y, d.x) * led.x + d * led.y)
	return out


func long() -> float:
	return (pull.size() - 1) * STEP


static func _on(list: PackedVector2Array, metres: float) -> Vector2:
	var f := clampf(metres / STEP, 0.0, list.size() - 1.001)
	return list[int(f)].lerp(list[int(f) + 1], f - int(f))


func puller(metres: float) -> Vector2:
	return _on(pull, metres)


func axle(metres: float) -> Vector2:
	return _on(axles, metres)


func walker(metres: float) -> Vector2:
	return _on(walk, metres)


## how the cart is turned there
func turned(metres: float) -> float:
	var d := puller(metres) - axle(metres)
	return atan2(-d.x, -d.y)


## and a horse between its shafts: it bends into a turn a bit more than the cart does
func horse_turned(metres: float) -> float:
	var a := _points(metres)
	return atan2(-cos(a), -sin(a))


## the direction of what pulls it, as an angle on the map
func _points(metres: float) -> float:
	var ahead := puller(metres + 0.5) - puller(metres - 0.5)
	return (puller(metres) - axle(metres)).normalized().lerp(ahead.normalized(), 0.45).angle()


func cart(metres: float) -> Transform3D:
	var a := axle(metres)
	return Transform3D(Basis(Vector3.UP, turned(metres)), Vector3(a.x, Clearing.high(a), a.y))


## Who leads the horse is here. How far along is the cart then? It was at `was` a moment ago
func led_to(p: Vector2, was: float, last: float) -> float:
	var i := int(was / STEP)
	var best := was
	var least := INF
	for k in range(maxi(i - 1, 0), mini(i + 16, walk.size() - 1)):
		var q := Geometry2D.get_closest_point_to_segment(p, walk[k], walk[k + 1])
		if q.distance_to(p) < least - 0.0005:
			least = q.distance_to(p)
			best = (k + walk[k].distance_to(q) / maxf(walk[k].distance_to(walk[k + 1]), 0.001)) * STEP
	return clampf(best, was, last)


# ------------------------------------------------------------ the clock

## seconds since this day began
static func secs() -> float:
	return secs_at(Day.hour)


static func secs_at(hour: float) -> float:
	var h := fposmod(hour - Day.PARTS.morning[0], 24.0)
	var out := 0.0
	var all := 0.0
	for p: Array in Day.PARTS.values():
		var began := fposmod(p[0] - Day.PARTS.morning[0], 24.0)
		if h >= began:
			out = all + (h - began) / Day.pace_at(p[0])
		all += p[1] * 60.0
	return out


## which of these it is now: its number, -1 before the first, plan.size() after the last
func now(secs_: float) -> int:
	if plan.is_empty() or secs_ < plan[0].t0:
		return -1
	for i in plan.size():
		if secs_ < plan[i].t1:
			return i
	return plan.size()


## and where on the line, metres, as the clock has it
func metres(secs_: float) -> float:
	var i := now(secs_)
	if i < 0:
		return 0.0
	if i >= plan.size():
		return long()
	if plan[i].what == "goes":
		return minf(plan[i].from + (secs_ - plan[i].t0) * plan[i].fast, plan[i].to)
	while plan[i].what != "goes":
		i -= 1
	return plan[i].to


## it goes on to this halt: a line of the plan that begins at t
func goes(from: float, to: float, t: float, fast: float, more := 1.0) -> Dictionary:
	return {what = "goes", from = from, to = to, fast = fast, t0 = t, t1 = t + (to - from) / fast + more}


## the points of a road between two of its numbers, every fifth
static func road(list: Array, from: int, to: int, into: Array[Vector2], every := 5) -> void:
	var i := from
	while i != to and signi(to - i) == signi(to - from):
		into.append(Vector2(list[i][0], list[i][1]))
		i += every * signi(to - from)
	into.append(Vector2(list[to][0], list[to][1]))
