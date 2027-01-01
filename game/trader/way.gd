class_name TraderWay
## Where the trader goes and when. All of it follows from the land and the shops, so every device works out the same, and the clock alone says how far along it
## is: nobody has to tell anybody.
##   TraderWay.plan(camp)       the timetable of a day, with the camp in it or without: [{what, t0, t1, ...}, ...], see _times()
##   TraderWay.line(camp)       the whole way of that day as one line: who pulls, and the axle behind, every STEP metres
##   TraderWay.stops("grocery") where it puts down a box in there, and which shelves it fills from that place
## Seconds are counted from half past five in the morning, when the day changes.

const STEP := 0.1
const SETS_OFF := 6.0                                        # seconds after the day has begun
const PULLS := 1.15                                          # metres a second with the cart
const WALKS := 1.35                                          # and with a box
const DOWN := 1.4                                            # seconds: the shafts let down, and lifted again
const TAKES := 1.9                                           # a box off the cart
const TURNS := 0.7                                           # lost when it stops and turns
const FILLS := 3.0                                           # its goods onto the shelves
const PUTS := 1.3                                            # the box back onto the cart
const SHOPS := ["grocery", "butcher"]
const MOST := {grocery = 5, butcher = 3}                     # so many boxes are for each. All eight are on the cart
const REACH := 1.55                                          # from where it stands to the middle of a heap, metres
const LEAVES_CAMP := 15.5                                    # the hour
const ROUND_CAMP := 4                                        # every so many days it goes on to the camp,
const FIRST_CAMP := 3                                        # the first time on this one
## The places the way goes through between pieces of the village's road (numbers of its points). Halts: where who pulls stands when the cart stands well before the door
const GROCERY := Vector2(105.7, 51.0)
const BUTCHER := Vector2(80.2, 58.9)
const CAMP := Vector2(8.9, 12.6)
const IN := [[222, 128], Vector2(112.6, 46.4), Vector2(109.6, 49.2), GROCERY]
const ON := [Vector2(102.6, 50.0), Vector2(98.6, 47.5), [104, 92], Vector2(86.2, 53.2), Vector2(83.2, 57.4), BUTCHER]
const BACK := [Vector2(78.3, 58.1), Vector2(77.3, 56.5), Vector2(78.3, 54.9), [80, 222]]
const TO_CAMP := [Vector2(77.6, 57.9), Vector2(74.6, 56.1), [71, 1], Vector2(21.1, 34.2), Vector2(18.6, 30.6), Vector2(16.4, 25.6), Vector2(13.6, 19.0), Vector2(11.4, 15.2), CAMP]
const FROM_CAMP := [Vector2(7.4, 11.2), Vector2(7.6, 9.2), Vector2(9.6, 8.6), Vector2(11.6, 10.4), Vector2(13.0, 14.6), Vector2(14.6, 20.0), Vector2(16.7, 25.8), Vector2(18.6, 30.6), Vector2(21.1, 34.2), [1, 222]]

static var _lines := {}
static var _plans := {}
static var _stops := {}


static func to_camp(day: int) -> bool:
	return day >= FIRST_CAMP and (day - FIRST_CAMP) % ROUND_CAMP == 0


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


## a village that is there, with its road
static func there() -> bool:
	return VillageLand.there() and VillageLand.info().get("road", []).size() > 222


# ------------------------------------------------------------ the line

## {pull: PackedVector2Array, axle: PackedVector2Array, at: {grocery: metres, butcher: .., camp: .., end: ..}}
static func line(camp: bool) -> Dictionary:
	if not _lines.has(camp):
		var places: Array[Vector2] = []
		var marks := {}
		var legs := [["grocery", IN], ["butcher", ON], ["camp", TO_CAMP], ["end", FROM_CAMP]] if camp else [["grocery", IN], ["butcher", ON], ["end", BACK]]
		for l: Array in legs:
			for p: Variant in l[1]:
				if p is Vector2:
					places.append(p)
				else:
					_road(p[0], p[1], places)
			marks[l[0]] = places.size() - 1
		_lines[camp] = _draw(places, marks)
	return _lines[camp]


static func _road(from: int, to: int, into: Array[Vector2]) -> void:
	var road: Array = VillageLand.info().road
	var i := from
	while i != to and signi(to - i) == signi(to - from):
		into.append(Vector2(road[i][0], road[i][1]))
		i += 5 * signi(to - from)
	into.append(Vector2(road[to][0], road[to][1]))


## round through all these places, and the axle drawn behind like anything on a pole
static func _draw(places: Array[Vector2], marks: Dictionary) -> Dictionary:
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
	var pull := PackedVector2Array([places[0]])
	var at := {}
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
			while far + d >= pull.size() * STEP:
				pull.append(was.lerp(p, (pull.size() * STEP - far) / d))
			far += d
			was = p
		for name_: String in marks:
			if marks[name_] == i + 1:
				at[name_] = far
	var axle := PackedVector2Array([pull[0] - (pull[1] - pull[0]).normalized() * Handcart.SHAFTS])
	for i in range(1, pull.size()):
		axle.append(pull[i] - (pull[i] - axle[-1]).normalized() * Handcart.SHAFTS)
	return {pull = pull, axle = axle, at = at}


static func _on(list: PackedVector2Array, metres: float) -> Vector2:
	var f := clampf(metres / STEP, 0.0, list.size() - 1.001)
	return list[int(f)].lerp(list[int(f) + 1], f - int(f))


## who pulls, so many metres along
static func puller(l: Dictionary, metres: float) -> Vector2:
	return _on(l.pull, metres)


static func axle(l: Dictionary, metres: float) -> Vector2:
	return _on(l.axle, metres)


## how the cart is turned there
static func turned(l: Dictionary, metres: float) -> float:
	var d := puller(l, metres) - axle(l, metres)
	return atan2(-d.x, -d.y)


static func cart(l: Dictionary, metres: float) -> Transform3D:
	var a := axle(l, metres)
	return Transform3D(Basis(Vector3.UP, turned(l, metres)), Vector3(a.x, Clearing.high(a), a.y))


# ------------------------------------------------------------ in a shop

## Each is {at: where it stands, face: towards the shelves, places: [...], way: from beside the cart to there, far: metres}. They belong together: `places` of
## all of them are all shelves of the shop
static func stops(shop: String) -> Array:
	return _stops.get(shop, [])


## Worked out once, when the shop is there: its shelves, and its room `root`
static func finds_stops(shop: String, places: Dictionary) -> void:
	if _stops.has(shop) or not there():
		return
	var l := line(false)
	var at := cart(l, l.at[shop])
	var net := AStarGrid2D.new()
	var box := Rect2(at.origin.x, at.origin.z, 0, 0).grow(2.0)
	for p: Vector3 in places.values():
		box = box.expand(Vector2(p.x, p.z))
	box = box.grow(1.2)
	net.region = Rect2i(Vector2i((box.position / CELL).floor()), Vector2i((box.size / CELL).ceil()))
	net.cell_size = Vector2.ONE * CELL
	net.offset = net.cell_size * 0.5
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	var r := net.region
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var p := net.get_point_position(Vector2i(x, y))
			if not _free(p) or _by_cart(at, p) < 0.32:
				net.set_point_solid(Vector2i(x, y))
	var from := {}                                           # side of the cart -> the cell there
	for i in [1, 5]:
		var s := at * Handcart.beside(i)
		from[i] = _nearest(net, Vector2(s.x, s.z))
	var open := _all_from(net, from[1])
	var left := places.duplicate()
	var out := []
	while left and out.size() < MOST[shop]:
		var best := Vector2i.ZERO
		var most := 0.0
		for c: Vector2i in open:
			var p := net.get_point_position(c)
			var n := 0.0
			for q: Vector3 in left.values():
				var d := p.distance_to(Vector2(q.x, q.z))
				if d < REACH:
					n += 1.0 + 0.3 * (1.0 - absf(d - 0.8) / REACH)
			if n > most:
				most = n
				best = c
		if most == 0.0:
			break
		var p := net.get_point_position(best)
		var mine := left.keys().filter(func(k: String) -> bool: return p.distance_to(Vector2(left[k].x, left[k].z)) < REACH)
		out.append({at = p, places = mine})
		for k: String in mine:
			left.erase(k)
	for k: String in left:                                   # farther than an arm: whoever stands nearest throws it there
		var q := Vector2(left[k].x, left[k].z)
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(q) < b.at.distance_to(q))
		if out:
			out[0].places.append(k)
	var beside := net.get_point_position(from[1])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(beside) < b.at.distance_squared_to(beside))
	var first := 0 if shop == SHOPS[0] else MOST[SHOPS[0]]
	for i in out.size():
		var s: Dictionary = out[i]
		var b := box_of(at, first + i)
		var mid := Vector2.ZERO
		for k: String in s.places:
			mid += Vector2(places[k].x, places[k].z) / s.places.size()
		s.face = atan2(-(mid - s.at).x, -(mid - s.at).y) if mid.distance_to(s.at) > 0.1 else 0.0
		s.box = b
		s.way = _way(net, at, b, s.at)
		s.far = 0.0
		for j in range(1, s.way.size()):
			s.far += s.way[j - 1].distance_to(s.way[j])
	_stops[shop] = out
	_plans.clear()


const CELL := 0.2


## The boxes for a shop: those on the side of the cart that looks to the door go first. Every shop has its own four or five of the eight
static func box_of(_at: Transform3D, i: int) -> int:
	return [4, 5, 6, 7, 0, 1, 2, 3][i]                       # both doors are at its left


static func _free(p: Vector2) -> bool:
	return Clearing.room_for(p, Clearing.high(p), true).distance_to(p) < 0.02


## metres to the cart's planks and wheels, and its shafts
static func _by_cart(at: Transform3D, p: Vector2) -> float:
	var q := at.affine_inverse() * Vector3(p.x, at.origin.y, p.y)
	var d := Vector2(maxf(absf(q.x) - 0.60, 0.0), maxf(absf(q.z - 0.08) - 0.75, 0.0)).length()
	return minf(d, Vector2(maxf(absf(q.x) - 0.40, 0.0), maxf(absf(q.z + 1.1) - 0.5, 0.0)).length())


static func _nearest(net: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := Vector2i((p / CELL).floor())
	var best := c
	var least := INF
	for x in range(c.x - 6, c.x + 7):
		for y in range(c.y - 6, c.y + 7):
			var q := Vector2i(x, y)
			if net.region.has_point(q) and not net.is_point_solid(q) and net.get_point_position(q).distance_to(p) < least:
				least = net.get_point_position(q).distance_to(p)
				best = q
	return best


static func _all_from(net: AStarGrid2D, first: Vector2i) -> Array[Vector2i]:
	var seen := {first: true}
	var out: Array[Vector2i] = [first]
	var i := 0
	while i < out.size():
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = out[i] + d
			if net.region.has_point(n) and not seen.has(n) and not net.is_point_solid(n):
				seen[n] = true
				out.append(n)
		i += 1
	return out


static func _way(net: AStarGrid2D, at: Transform3D, box: int, to: Vector2) -> PackedVector2Array:
	var s := at * Handcart.beside(box)
	var from := Vector2(s.x, s.z)
	var steps := net.get_point_path(_nearest(net, from), _nearest(net, to), true)
	var out := PackedVector2Array([from])
	var i := 0
	while i < steps.size():
		var j := steps.size() - 1
		while j > i and not _open(at, out[-1], steps[j]):
			j -= 1
		out.append(steps[j])
		i = j + 1
	if out[-1].distance_to(to) > 0.02:
		out.append(to)
	return out


static func _open(at: Transform3D, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.1)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if not _free(p) or _by_cart(at, p) < 0.28:
			return false
	return true


# ------------------------------------------------------------ the timetable

## From the shafts, where it stands when it has let them down, to beside this box. Out between them it goes forwards
static func round_the_shafts(box: int) -> PackedVector3Array:
	var side := 1.0 if box < 4 else -1.0
	return PackedVector3Array([Vector3(0, 0, -Handcart.SHAFTS), Vector3(side * 0.25, 0, -1.98), Vector3(side * 0.98, 0, -1.55), Handcart.beside(box)])


static func _long(list: PackedVector3Array) -> float:
	var out := 0.0
	for i in range(1, list.size()):
		out += list[i - 1].distance_to(list[i])
	return out


## what it does, one after the other, each from t0 to t1:
##   {what = "pulls", from, to}                        metres of the line
##   {what = "fills", shop, stop, box, fill}           one box: takes it, carries it in, `fill`: when its goods go onto the shelves, and brings it back
##   {what = "sells"}                                  at the camp
## Before the first it waits by the bridge, and after the last it is gone
static func plan(camp: bool) -> Array:
	if not _plans.has(camp):
		_plans[camp] = _times(camp)
	return _plans[camp]


static func _times(camp: bool) -> Array:
	if not there():
		return []
	var l := line(camp)
	var out := []
	var t := SETS_OFF
	var at := 0.0
	for halt: String in ["grocery", "butcher", "camp", "end"]:
		if not l.at.has(halt):
			continue
		out.append({what = "pulls", from = at, to = l.at[halt], t0 = t, t1 = t + (l.at[halt] - at) / PULLS + TURNS})
		t = out[-1].t1
		at = l.at[halt]
		if halt == "camp":
			out.append({what = "sells", t0 = t, t1 = secs_at(LEAVES_CAMP)})
			t = out[-1].t1
		for i in stops(halt).size():
			var s: Dictionary = stops(halt)[i]
			var first := _long(round_the_shafts(s.box)) / WALKS + DOWN if i == 0 else 0.6
			var fill: float = t + first + TAKES + s.far / WALKS + TURNS
			var last := _long(round_the_shafts(s.box)) / WALKS + DOWN if i == stops(halt).size() - 1 else 0.0
			out.append({what = "fills", shop = halt, stop = i, box = s.box, t0 = t, out = t + first, fill = fill, back = fill + FILLS, t1 = fill + FILLS + s.far / WALKS + TURNS + PUTS + last})
			t = out[-1].t1
	return out


## which of these it is now: its number, -1 before the first, plan.size() after the last
static func now(p: Array, secs_: float) -> int:
	if p.is_empty() or secs_ < p[0].t0:
		return -1
	for i in p.size():
		if secs_ < p[i].t1:
			return i
	return p.size()


## and where on the line, metres, as the clock has it
static func metres(p: Array, secs_: float) -> float:
	var i := now(p, secs_)
	if i < 0:
		return 0.0
	if i >= p.size():
		return p[-1].to
	if p[i].what == "pulls":
		return minf(p[i].from + (secs_ - p[i].t0) * PULLS, p[i].to)
	while p[i].what != "pulls":
		i -= 1
	return p[i].to
