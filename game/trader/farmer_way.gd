class_name FarmerWay
## Where the farmer goes with the big cart and when: out of the yard by the hay barn, along the garden lane and up the street to the grocery, to the butcher's, and
## round by the lane home again. One round without turning back anywhere, for a cart behind a horse can't.
##   FarmerWay.line()             the whole round and its timetable, see cart_line.gd
##   FarmerWay.stops("grocery")   where it puts down a box in there, and which shelves it fills from that place

const SETS_OFF := 12.0                                       # seconds after the day has begun
const LEADS := 1.20                                          # metres a second with the horse
const WALKS := Carter.WALKS                                  # and with a box
const LETS_GO := 0.9                                         # seconds: the rope out of its hand, and into it again
const TAKES := 1.9                                           # a box off the cart
const TURNS := 0.7                                           # lost when it stops and turns
const FILLS := 4.4                                           # its goods onto the shelves
const PUTS := 1.3                                            # the box back onto the cart
const CHEEK := Vector2(-0.80, 1.15)                          # there it walks, seen from the middle of the horse: at its left, so far before it
const SHOPS := ["grocery", "butcher"]
const BOXES := {grocery = [20, 19, 15, 14, 27], butcher = [6, 5]}      # which ones are for each: on the side of the door, and not those behind the wheel
const REACH := 1.55                                          # from where it stands to the middle of a heap, metres
## The places the way goes through between pieces of the village's road (numbers of its points). Halts: where the middle of the horse is then
const YARD := Vector2(134.0, 77.5)
const GROCERY := Vector2(105.2, 49.9)
const BUTCHER := Vector2(85.6, 58.6)
const IN := [Vector2(138.2, 76.0), Vector2(142.0, 72.2), Vector2(145.0, 67.8), Vector2(144.9, 63.6), [166, 126], Vector2(112.0, 46.9), Vector2(109.0, 49.0), GROCERY]
const ON := [Vector2(101.6, 49.4), Vector2(97.6, 47.9), [103, 93], Vector2(87.0, 51.9), Vector2(84.9, 54.6), BUTCHER]
const HOME := [Vector2(87.0, 62.4), Vector2(89.6, 66.2), Vector2(95.1, 70.5), Vector2(104.35, 71.6), Vector2(114.35, 72.1), Vector2(122.5, 73.7), Vector2(127.2, 75.6), Vector2(130.6, 77.0), YARD]

static var _line: CartLine
static var _stops := {}


## a village that is there, with its road
static func there() -> bool:
	return VillageLand.there() and VillageLand.info().get("road", []).size() > 222


static func line() -> CartLine:
	if _line == null:
		var places: Array[Vector2] = [YARD]
		var marks := {}
		for l: Array in [["grocery", IN], ["butcher", ON], ["yard", HOME]]:
			for p: Variant in l[1]:
				if p is Vector2:
					places.append(p)
				else:
					CartLine.road(VillageLand.info().road, p[0], p[1], places)
			marks[l[0]] = places.size() - 1
		_line = CartLine.through(places, marks, GoodsCart.BIG.ahead, CHEEK)
		_times()
	return _line


# ------------------------------------------------------------ in a shop

## Each is {at: where it stands, face: towards the shelves, places: [...], box, way: from beside the cart to there, far: metres}. They belong together: `places`
## of all of them are all shelves of the shop
static func stops(shop: String) -> Array:
	return _stops.get(shop, [])


const CELL := 0.2
const LOW := 0.12                                            # it steps over what is no higher than that,
const ROUND := 0.24                                          # and keeps so far from everything else


## Worked out once, when the shop is there: its shelves
static func finds_stops(shop: String, places: Dictionary) -> void:
	if _stops.has(shop) or not there():
		return
	var at := line().cart(line().at[shop])
	var boxes: Array = BOXES[shop]
	var net := AStarGrid2D.new()
	var box := Rect2(at.origin.x, at.origin.z, 0, 0).grow(3.0)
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
			if not _free(p) or _by_cart(at, p) < 0.24:
				net.set_point_solid(Vector2i(x, y))
	var first := at * GoodsCart.beside(GoodsCart.BIG, boxes[0])
	var open := _all_from(net, _nearest(net, Vector2(first.x, first.z)))
	var left := places.duplicate()
	var out := []
	while left and out.size() < boxes.size():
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
	for k: String in left:                                   # farther than an arm: whoever stands nearest sees to it
		var q := Vector2(left[k].x, left[k].z)
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(q) < b.at.distance_to(q))
		if out:
			out[0].places.append(k)
	var beside := Vector2(first.x, first.z)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(beside) < b.at.distance_squared_to(beside))
	for i in out.size():
		var s: Dictionary = out[i]
		var mid := Vector2.ZERO
		for k: String in s.places:
			mid += Vector2(places[k].x, places[k].z) / s.places.size()
		s.face = atan2(-(mid - s.at).x, -(mid - s.at).y) if mid.distance_to(s.at) > 0.1 else 0.0
		s.box = boxes[i]
		s.way = _way(net, at, s.box, s.at)
		s.far = 0.0
		for j in range(1, s.way.size()):
			s.far += s.way[j - 1].distance_to(s.way[j])
	_stops[shop] = out
	_times()


## Room to stand, and both feet on the floor. A cook may climb onto a low shelf, but with a box in its arms it goes round it
static func _free(p: Vector2) -> bool:
	var floor_ := Clearing.high(p)
	if Clearing.room_for(p, floor_, true).distance_to(p) > 0.02:
		return false
	for r: Variant in Clearing._things(p, floor_):
		if r is Vector4:
			if r.w > floor_ + LOW and p.distance_to(Vector2(r.x, r.y)) < r.z + ROUND:
				return false
		elif maxf(r.a[1], r.b[1]) + r.r > floor_ + LOW and p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(r.a[0], r.a[2]), Vector2(r.b[0], r.b[2]))) < r.r + ROUND:
			return false
	return true


## metres to the cart's planks and wheels, and to the horse
static func _by_cart(at: Transform3D, p: Vector2) -> float:
	var q := at.affine_inverse() * Vector3(p.x, at.origin.y, p.y)
	var bed := Vector2(maxf(absf(q.x) - 0.95, 0.0), maxf(absf(q.z) - 1.20, 0.0)).length()
	return minf(bed, Vector2(maxf(absf(q.x) - 0.45, 0.0), maxf(absf(q.z + 2.6) - 1.4, 0.0)).length())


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
	var s := at * GoodsCart.beside(GoodsCart.BIG, box)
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
		if not _free(p) or _by_cart(at, p) < 0.20:
			return false
	return true


# ------------------------------------------------------------ the timetable

## From the horse's cheek to beside this box, seen from the cart: at the left straight along, to the right side round before the horse's nose
static func round_the_horse(box: int) -> PackedVector3Array:
	var to := GoodsCart.beside(GoodsCart.BIG, box)
	var ahead: float = GoodsCart.BIG.ahead
	if to.x < 0.0:
		return PackedVector3Array([Vector3(CHEEK.x, 0, -ahead - CHEEK.y), Vector3(-1.10, 0, -ahead - 0.1), Vector3(-1.22, 0, -1.9), to])
	return PackedVector3Array([Vector3(CHEEK.x, 0, -ahead - CHEEK.y), Vector3(-0.72, 0, -ahead - 2.0), Vector3(0.0, 0, -ahead - 2.45), Vector3(0.80, 0, -ahead - 2.0),
			Vector3(1.05, 0, -ahead - 0.8), Vector3(1.20, 0, -1.9), to])


static func _long(list: PackedVector3Array) -> float:
	var out := 0.0
	for i in range(1, list.size()):
		out += list[i - 1].distance_to(list[i])
	return out


## what it does, one after the other, each from t0 to t1:
##   {what = "goes", from, to, fast}                   metres of the line
##   {what = "fills", shop, stop, box, fill}           one box: takes it, carries it in, `fill`: when its goods go onto the shelves, and brings it back
## Before the first it stands in the yard with the full cart, after the last with what is left
static func _times() -> void:
	var out := []
	var t := SETS_OFF
	var at := 0.0
	for halt: String in ["grocery", "butcher", "yard"]:
		out.append(_line.goes(at, _line.at[halt], t, LEADS))
		t = out[-1].t1
		at = _line.at[halt]
		for i in stops(halt).size():
			var s: Dictionary = stops(halt)[i]
			var first := _long(round_the_horse(s.box)) / WALKS + LETS_GO if i == 0 else 0.7
			var fill: float = t + first + TAKES + s.far / WALKS + TURNS
			var last := _long(round_the_horse(s.box)) / WALKS + LETS_GO if i == stops(halt).size() - 1 else 0.0
			out.append({what = "fills", shop = halt, stop = i, box = s.box, t0 = t, out = t + first, fill = fill, back = fill + FILLS, t1 = fill + FILLS + s.far / WALKS + TURNS + PUTS + last})
			t = out[-1].t1
	_line.plan = out
