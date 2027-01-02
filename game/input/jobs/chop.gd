extends "res://input/jobs/cut.gd"
## Chopping what is sliced already: a whole pile at once, into sticks, cubes, and as fine as you like.
##
## Left hand and blade push everything together from both sides, into one low heap. Then the left hand lies on the back of the knife near its
## tip, and it rocks over the heap in a quick beat. Your movement drives it along, to and fro, whichever way you move: slowly it cuts fine, fast
## it cuts coarse. At the end of the heap the knife swings round its tip and goes across what it has cut: sticks become cubes. After
## every second time both hands scrape the heap together again. Nothing in it moves unless a hand or the blade moves it.
##
## It is never found by pointing. cut.gd goes over into it when you come back over your slices, sweep.gd when you press on them.

enum { PUSH_IN, CHOP, SWING }

const QUICK := 0.175             # seconds from chop to chop
const ROLL := 0.34               # radians: no further the handle goes up
const COARSE := 0.15             # as fast as you like, no coarser than this part of a slice
const DRIVE := 0.66              # how much of your own speed the knife goes along with
const MANY := 60                 # so many at once, the others wait
const MUCH := 300.0e-6           # and no more than this, cubic metres: more is a mountain nobody can chop
const STACK := 640.0e-6          # slabs of beef or cheese lie flat on each other, two or three at a time: those are more
const BIG := 55.0e-6             # from this size on it is such a slab
const TOUCH := 0.026             # what lies this close to one of them belongs to it
const SCRAPE := 0.055            # and what lies this close is taken in when the hands scrape the heap together
const STEEP := 0.50              # a heap is so much higher than half its width
const HIGH := 0.038              # but no higher than this: a big one gets wider
const WIDEST := 0.100
const TALL := 0.040              # on a heap as high as this nothing more is laid: it goes beside it
const LAYERS := 0.62             # slices lie on each other: they need only so much of their own area
const SLAB := 0.039               # a slice up to this thick is chopped as well
const THICK := 0.013             # thicker ones lie side by side
const TOGETHER := 0.30           # seconds in which the hands push them together
const SWUNG := 0.19              # and in which the knife swings round
const ROCK := 0.008              # how high the edge goes over the pile
const CROSS := 0.16               # radians its tip goes further to the left every second time. No more: across the board the arm would have to go all round the heap
const BACK_AGAIN := -0.38         # and the other times it points straight away from you. Never to the right: there the wrist turns over
const CELL := 0.008
const WIDE := 32

var _pile: Array[Food] = []
var _seat: Array[Transform3D] = []       # where each will lie, seen from the middle of the heap
var _from: Array[Transform3D] = []       # and where it lay before the hands came, in the world
var _half: Array[Vector2] = []           # so far each reaches to the right and away from you
var _mid := Vector3.ZERO
var _doing := CHOP
var _t := 0.0                            # seconds since that began
var _tumble := false                     # the chips get mixed up when the hands scrape them together
var _come := 0.0                         # seconds the hands need to get there
var _right := Vector3.RIGHT              # which way the hands push: from the left and from the right, as you see it
var _walls := [0.0, 0.0, 0.0, 0.0]       # where hand and blade begin, and where they end up
var _start_at := Vector3.ZERO            # the knife, before it moves over there
var _start_high := 0.0
var _start_blade := Vector3.FORWARD
var _side := 1.0                         # where it comes down after a turn: 1 on the right, -1 on the left
var _ahead_now := Vector3.FORWARD        # how it lies in the hand, and how it goes through the heap this time
var _passes := 0
var _dir := 1.0                          # which way the knife goes along the pile
var _lo := 0.0                           # from where to where the pile goes, from its middle
var _hi := 0.0
var _s := 0.0                            # where the knife is on that way
var _rate := 0.0                         # how fast you move, metres a second
var _against := 0.0                      # how long you have been going the other way, seconds
var _heading := 0.0                      # and which way you go, smoothed: over 0 to the right of the blade
var _step := 0.007                       # the widest step from chop to chop
var _phase := 0.0                        # of the chop: 0 up, 0.5 on the board
var _went := false
var _cutting := 0                        # how many chops went through something since the last turn
var _wobble := 0.0
var _spot := Vector3.INF                 # the last chop
var _halved := {}                        # number -> how often a big piece fell in two here
var _slicer: HandJob                     # cut.gd, if it came from there without letting go
var _thick: Food                         # what that has to slice first
var _point := Vector3.ZERO               # where you are yourself: the knife stays over its heap, you may go further
var _passed := {}                        # and what you have gone right across by now, numbers
var _waiting := []                       # [which, from which side, where]: big pieces under the blade that fall in two in the next pictures. All at once a phone would stop
var _rng := RandomNumberGenerator.new()


func fits(_held: Item, _hit: Dictionary) -> Item:
	return null


func title() -> String:
	return "cut"


func _mincer() -> Mincer:
	return _cuts().mincer


func _long_edge() -> float:
	var e: Array = _cuts().edge_of(f.hand().held)
	return (e[1] as Vector3).distance_to(e[0])


# ---------------------------------------------------------------- which ones

func _init() -> void:
	spot = 0.42                                                  # nearer to the handle than a slice is cut: round its tip the hand has less far to go up and down
	heelward = 0.079
	tipward = 0.109


## A slice lies flat and has no long way of its own: the knife waits over them pointing away from you, as it will chop
func _choose(food: Food) -> void:
	var was := _blade
	super._choose(food)
	if _blade != was:
		_blade = _ahead_there(food)
		_past_others(food, 1.0)


## the slices that lie together here, one next to the other, of whatever they are
func _gather(first: Food, most := INF) -> Array[Food]:
	var out: Array[Food] = [first]
	var all: Array[Food] = []
	var from := first.global_position
	var vessels := _vessels(from)
	for o: Food in f.cook.kitchen.every(Food):
		var d := o.global_position - from
		if o != first and absf(d.y) < 0.05 and d.x * d.x + d.z * d.z < 0.2025 and _times(o) <= most and _belongs(o, o.root == first.root) \
				and not _in_one(o, vessels):
			all.append(o)
	all.sort_custom(func(p: Food, q: Food) -> bool: return p.global_position.distance_squared_to(from) < q.global_position.distance_squared_to(from))
	var spots := PackedVector2Array()                           # all of it looked up once: with sixty pieces that are thousands of questions
	var far := PackedFloat32Array()
	var size := PackedFloat32Array()
	var taken := PackedByteArray()
	taken.resize(all.size())
	for o in all:
		spots.append(Vector2(o.global_position.x, o.global_position.z))
		far.append(o.reach() * 0.85)
		size.append(o.volume())
	var much := first.volume()
	var room := MUCH
	var i := 0
	while i < out.size() and out.size() < MANY and much < room:
		var a := out[i]
		i += 1
		if a.volume() > BIG:
			room = STACK
		var at := Vector2(a.global_position.x, a.global_position.z)
		var near_ := TOUCH + a.reach() * 0.85
		for k in all.size():
			if taken[k] == 0 and spots[k].distance_to(at) < near_ + far[k] and much + size[k] < room * 1.1:
				taken[k] = 1
				out.append(all[k])
				much += size[k]
				if out.size() >= MANY:
					break
	return out


## Is it chopped with the others? A thick slice too, and of the same food what is left of it. Half an onion that you keep for later isn't
func _belongs(o: Food, same: bool) -> bool:
	var h: Heap = _cuts().heap
	if h.loose(o) and not h.whole(o) and (h.slice(o) or o.thin() < SLAB or same and o.volume() <= Heap.STUB):
		return true
	return same and h.stub(o)


## what the blade meets here
func _cross(n: Vector3, at: Vector3) -> Array[Food]:
	var out: Array[Food] = []
	var long := _long_edge()
	for food in _pile:
		if not is_instance_valid(food) or food.holders or food.inside:
			continue
		var s := at.dot(n)
		var span := food.span(n)
		var over := food.span(_blade)
		var b := at.dot(_blade)
		if s > span.x + Dice.THIN and s < span.y - Dice.THIN and over.y > b - long * spot and over.x < b + long * (1.0 - spot):
			out.append(food)
	return out


## how often the knife has been through it here. A big one falls in two each time, and both halves know it
func _times(o: Food) -> int:
	return o.ops.size() + int(_halved.get(o.id, 0))


## This heap is finer by now than something else that lies cut up on the board: then it is that one's turn, so that all of it gets fine
func _coarser() -> Food:
	var mine: float = _pile.reduce(func(sum: float, o: Food) -> float: return sum + _times(o), 0.0) / maxi(1, _pile.size())
	var best: Food = null
	var least := mine - 3.0
	var board := _board()
	var vessels := _vessels(_mid)
	for o: Food in f.cook.kitchen.every(Food):
		if _flat(o.global_position - _mid).length() > 0.42 or absf(o.global_position.y - _floor) > 0.25 or _times(o) > least or o in _pile or not _belongs(o, _mine(o)) \
				or not _level_with(o) or _wood(o) != board or _in_one(o, vessels):
			continue
		if best == null or _times(o) < _times(best) or _times(o) == _times(best) and _flat(o.global_position - _mid).length() < _flat(best.global_position - _mid).length():
			best = o
			least = _times(o)
	return best


## You came here without letting go, and a thick piece of the same food was left over, or you have gone right across another one that is still
## whole: that is sliced first, and then it goes on with all of them. Who pressed on the slices means only those, and keeps the other half
func _left_over() -> Food:
	if _slicer == null:
		return null
	var best: Food = null
	var board := _board()
	for o: Food in f.cook.kitchen.every(Food):
		if _flat(o.global_position - _mid).length() < 0.60 and not o in _pile and (o.cuts + int(o.root != o.id) > 0 and _mine(o) or _passed.has(o.id)) and takes(o) and not _belongs(o, true) and o.holders.is_empty() and o.inside == null and o.carrier == null and o.on_body == null \
				and _level_with(o) and _wood(o) == board and (best == null or o.volume() > best.volume()):
			best = o
	return best


## is some of the same food in the heap?
func _mine(o: Food) -> bool:
	return _pile.any(func(p: Variant) -> bool: return is_instance_valid(p) and p.root == o.root)


## Scraping it together, the hands take in what else lies close by, slices that were left over
func _take_more() -> void:
	var much: float = _pile.reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0)
	var line := PackedVector2Array()
	for food in _pile:
		line.append_array(food.rim())
	line = Geometry2D.convex_hull(line)
	for o: Food in f.cook.kitchen.every(Food):
		if much >= MUCH or _pile.size() >= MANY:
			return
		if _flat(o.global_position - _mid).length() > 0.42 or o in _pile or not _belongs(o, _mine(o)) or much + o.volume() > MUCH * 1.1 or not _level_with(o) or f.cook.kitchen.vessel_at(o.global_position, o):
			continue
		var c := o.global_transform * o.heart()
		var gap := INF
		for i in line.size():
			gap = minf(gap, Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), line[i - 1], line[i]).distance_to(Vector2(c.x, c.z)))
		if gap < SCRAPE + o.reach():
			_pile.append(o)
			much += o.volume()
			f.cook.kitchen.claim(o)
			o.keep_still()


# ---------------------------------------------------------------- the heap

## Where each one goes: into one low heap, the big ones below, and each as near as possible to where it lies now
func _heap_up() -> void:
	var n := _pile.size()
	var sizes := []
	var all := 0.0                                              # what they take up in a heap
	var flat := 0.0                                             # and side by side
	for i in n:
		var food := _pile[i]
		var up := food.global_basis * (_flat_side(food) if food.volume() > BIG else _mincer()._up(food) as Vector3)
		var axis := up.cross(Vector3.UP)
		var b := food.global_basis.orthonormalized()
		if axis.length() > 0.001:                                # it lies down on its flat side, and stays turned as it is
			b = (Basis(axis.normalized(), up.angle_to(Vector3.UP)) * b).orthonormalized()
		var c := food.heart()
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for q in food._pts:
			var v := b * (q - c)
			lo = lo.min(v)
			hi = hi.max(v)
		var heap := food.is_heap()
		var half := Vector2(hi.x - lo.x, hi.z - lo.z) * 0.5
		all += food.volume() * (food.bulky() * 1.1 if heap else 1.35)
		flat += half.x * half.y * (0.0 if heap else 3.3 if hi.y - lo.y < THICK else 5.6)
		sizes.append({i = i, b = b, c = c, off = Vector2(lo.x + hi.x, lo.z + hi.z) * 0.5, half = half, low = lo.y, high = hi.y - lo.y, heap = heap, area = half.x * half.y, now = _flat(food.global_transform * c - _mid)})
	sizes.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.area > q.area)
	var r := pow(all / (PI * STEEP * STEEP), 1.0 / 3.0)
	r = maxf(r, sqrt(all / (PI * STEEP * HIGH)))
	r = minf(maxf(r, sqrt(flat * LAYERS / PI)), WIDEST)
	var rough := 0.0                                            # so much of it is hardly cut yet: that becomes cubes first, and fine later
	for food in _pile:
		rough += food.volume() * (1.0 - smoothstep(2.0, 5.0, _times(food)))
	rough /= maxf(1e-9, _pile.reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0))
	var coarse := lerpf(0.0100, 0.0230, smoothstep(0.045, 0.085, r)) * lerpf(0.6, 1.0, rough)
	if sizes.any(func(z: Dictionary) -> bool: return _slab(z) and z.high > 0.014):      # beef for a stew: big cubes first
		coarse = 0.030
	_step = coarse if coarse == 0.030 else clampf(2.0 * minf(sizes[n / 2].half.x, sizes[n / 2].half.y) * COARSE, lerpf(0.0060, coarse * 0.8, smoothstep(0.0, 0.3, rough)), coarse)
	# places in a spiral, from the middle outwards
	var spots: Array[Vector2] = []
	var total: float = sizes.reduce(func(sum: float, z: Dictionary) -> float: return sum + z.area, 0.0)
	var so_far := 0.0
	for k in n:
		var z: Dictionary = sizes[k]
		var far := sqrt((so_far + z.area * 0.5) / total) * r if n > 1 else 0.0
		so_far += z.area
		far = minf(far, maxf(0.0, r - minf(z.half.x, z.half.y) * 0.8))
		if _slab(z):                                             # one on the other
			far = minf(far, 0.010)
		spots.append(Vector2.from_angle(k * 2.39996 + _rng.randf_range(-0.25, 0.25)) * far * _rng.randf_range(0.92, 1.04))
	# whoever is near a place gets it, so that they don't run through each other
	for round in 3:
		for i in n:
			for j in range(i + 1, n):
				if sizes[i].area * 0.6 > sizes[j].area:
					break
				var a := Vector2(sizes[i].now.x, sizes[i].now.z)
				var b := Vector2(sizes[j].now.x, sizes[j].now.z)
				if (b - a).dot(spots[i] - spots[j]) > 1e-7:
					var q := spots[i]
					spots[i] = spots[j]
					spots[j] = q
	for round in 10:                                            # the thick ones make room for each other
		for i in n:
			if sizes[i].high < THICK or sizes[i].heap or _slab(sizes[i]):
				continue
			for j in range(i + 1, n):
				if sizes[j].high < THICK or sizes[j].heap or _slab(sizes[j]):
					continue
				var d := spots[j] - spots[i]
				var into: float = (sizes[i].half.x + sizes[i].half.y + sizes[j].half.x + sizes[j].half.y) * 0.5 - d.length()
				if into > 0.0:
					d = d.normalized() if d.length() > 0.0005 else Vector2.from_angle(i * 2.4)
					var mine: float = sizes[j].area / (sizes[i].area + sizes[j].area)
					spots[i] -= d * into * mine
					spots[j] += d * into * (1.0 - mine)
	# and how high it is there by then
	var map := PackedFloat32Array()
	map.resize(WIDE * WIDE)
	_seat.resize(n)
	_half.resize(n)
	for k in n:
		var z: Dictionary = sizes[k]
		var p := spots[k]
		var h: Vector2 = z.half
		var y := _heights(map, p, h)
		var at := _lies_at(y, z)
		if at > TALL:                                            # no towers: it goes beside them, where the heap is lowest
			var least := at
			for ring in 4:
				for turn in 12:
					var q := Vector2.from_angle(TAU * (turn + ring * 0.5) / 12.0) * (ring + 1) * 0.025
					if q.length() > WIDEST - minf(h.x, h.y) * 0.6:
						continue
					var there := _heights(map, q, h)
					var cost := _lies_at(there, z) + q.distance_to(p) * 0.15
					if cost < least:
						least = cost
						spots[k] = q
			p = spots[k]
			y = _heights(map, p, h)
			at = _lies_at(y, z)
		var thick: float = z.high * (0.40 if z.heap else 0.92)
		var size := Vector2i((h / CELL).ceil()) + Vector2i.ONE
		var mid := Vector2i((p / CELL).floor()) + Vector2i.ONE * WIDE / 2
		for cz in range(maxi(0, mid.y - size.y), mini(WIDE, mid.y + size.y + 1)):
			for cx in range(maxi(0, mid.x - size.x), mini(WIDE, mid.x + size.x + 1)):
				var q := ((Vector2(cx, cz) + Vector2.ONE * (0.5 - WIDE * 0.5)) * CELL - p) / h
				if q.length_squared() < 1.0:
					map[cx + WIDE * cz] = maxf(map[cx + WIDE * cz], at + thick * (1.0 - 0.35 * q.length_squared()))
		# it leans on what lies under one side of it
		var lean := 0.25 if z.heap or _slab(z) else 0.75
		var tilt := Basis(Vector3.BACK, clampf(atan2(y[1] - y[2], h.x * 1.5) * lean, -0.5, 0.5)) * Basis(Vector3.RIGHT, clampf(atan2(y[4] - y[3], h.y * 1.5) * lean, -0.5, 0.5))
		var b := Basis(Vector3.UP, _rng.randfn(0.0, 0.45 if _tumble else 0.10)) * tilt * (z.b as Basis)      # mixed up by the hands they get cut from another side
		var low := INF
		for q in _pile[z.i]._pts:
			low = minf(low, (b * (q - z.c)).y)
		_seat[z.i] = Transform3D(b, Vector3(p.x - z.off.x, at - low + 0.0005, p.y - z.off.y) - b * (z.c as Vector3))
		_half[z.i] = h


## how high the heap is so far, under something this big: in its middle, at its four sides and in between
static func _heights(map: PackedFloat32Array, p: Vector2, h: Vector2) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	for d: Vector2 in [Vector2.ZERO, Vector2(h.x, 0), Vector2(-h.x, 0), Vector2(0, h.y), Vector2(0, -h.y), h * 0.55, -h * 0.55, Vector2(h.x, -h.y) * 0.55, Vector2(-h.x, h.y) * 0.55]:
		y.append(map[_cell(p + d * 0.75)])
	return y


## and how high it comes to lie on that
static func _lies_at(y: PackedFloat32Array, z: Dictionary) -> float:
	var most := 0.0
	var sum := 0.0
	for v in y:
		most = maxf(most, v)
		sum += v
	return lerpf(sum / y.size(), most, 0.85 if _slab(z) else 0.10 if z.heap or z.high > THICK else 0.55)


## A slab still stands where it was sliced: the hands lay it down, and the knife gets at all of it
func _flat_side(food: Food) -> Vector3:
	var k := food._half.min_axis_index()
	if food._half[k] > food._half[(k + 1) % 3] * 0.6 or food._half[k] > food._half[(k + 2) % 3] * 0.6:
		return _mincer()._up(food)
	var a: Vector3 = food._turn[k].normalized()
	return a if (food.global_basis * a).y >= 0.0 else -a


## flat and wide: it can lie on another one like it
static func _slab(z: Dictionary) -> bool:
	return not z.heap and minf(z.half.x, z.half.y) > 0.028 and z.high < minf(z.half.x, z.half.y)


static func _cell(q: Vector2) -> int:
	return clampi(int(q.x / CELL + WIDE * 0.5), 0, WIDE - 1) + WIDE * clampi(int(q.y / CELL + WIDE * 0.5), 0, WIDE - 1)


## the outline of the heap around its middle, seen from above
func _rim() -> PackedVector2Array:
	var mine := PackedVector2Array()
	for i in _pile.size():
		for q in _pile[i]._pts:
			var v := _seat[i] * q
			mine.append(Vector2(v.x, v.z))
	return Geometry2D.convex_hull(mine)


## The board the heap lies on. One piece may lie high up on the others or hang over the edge: then the next one knows. Or null
func _board() -> Item:
	for food in _pile:
		if is_instance_valid(food):
			var board := _wood(food)
			if board:
				return board
	return null


## all of it stays on its board, or at least on the table
func _keep_on(p: Vector3, room: Array) -> Vector3:
	if room.is_empty():
		return f.cook.kitchen.table_at(Vector2(p.x, p.z)).keep(p, maxf(_hi - _lo, 0.05) * 0.5)
	var q: Vector3 = room[1] * p
	q.x = clampf(q.x, room[2].x, room[3].x)
	q.z = clampf(q.z, room[2].y, room[3].y)
	return room[0] * q


## where the middle of a heap with this outline may be: [the board, and back, from, to]. Empty: there is no board
func _room_on(base: Item, rim: PackedVector2Array) -> Array:
	if base == null:
		return []
	var t: Vector3 = base.card.tray
	var inv := base.global_transform.affine_inverse()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for v in rim:
		var w := inv.basis * Vector3(v.x, 0, v.y)
		lo = lo.min(Vector2(w.x, w.z))
		hi = hi.max(Vector2(w.x, w.z))
	var half := Vector2(t.x, t.z) - Vector2.ONE * 0.006
	return [base.global_transform, inv, Vector2(minf(-half.x - lo.x, 0.0), minf(-half.y - lo.y, 0.0)), Vector2(maxf(half.x - hi.x, 0.0), maxf(half.y - hi.y, 0.0))]


## the pots and bowls round here: looked up once, and not for every piece again
func _vessels(at: Vector3) -> Array[Item]:
	var out: Array[Item] = []
	for v in f.cook.kitchen.items:
		if absf(v.global_position.x - at.x) < 0.9 and absf(v.global_position.z - at.z) < 0.9 and v.is_vessel():
			out.append(v)
	return out


## is this piece over one of them? See Kitchen.vessel_at()
func _in_one(o: Food, vessels: Array[Item]) -> bool:
	for v in vessels:
		if Vector2(o.global_position.x - v.global_position.x, o.global_position.z - v.global_position.z).length() < v.card.solid[0].wall[-1][0] and o.global_position.y > v.global_position.y - 0.02:
			return true
	return false


## Beside what else lies there, the half that isn't chopped for example, never in it: the shortest way out of all of them
func _beside(p: Vector3, mine: PackedVector2Array, base: Item, room: Array) -> Vector3:
	var high := _floor + _pile_high()
	var there: Array[PackedVector2Array] = []
	var real: Array[bool] = []                                  # its true outline, not only a circle round it
	for it in f.cook.kitchen.items:
		if _flat(it.global_position - p).length() > 0.30 or it == base or it.holders or it.inside or it.carrier or it.afloat or it is Food and it in _pile:
			continue
		var o := PackedVector2Array()
		if it is Food:
			if it.low() > high or it.top() < _floor + 0.002:
				continue
			o = it.rim()
		elif absf(it.global_position.y - _floor) < 0.05:
			for k in 8:
				o.append(Vector2(it.global_position.x, it.global_position.z) + Vector2.from_angle(TAU * k / 8.0) * it.wide())
		if o:
			there.append(o)
			real.append(it is Food)
	if there.is_empty():
		return p
	# how far it would have to go in each direction to be past each of them
	var ways := PackedVector2Array()
	for k in 24:
		ways.append(Vector2.from_angle(TAU * k / 24.0))
	var own := PackedFloat32Array()                              # how far the heap itself reaches back from there
	for d in ways:
		var near_ := INF
		for q in mine:
			near_ = minf(near_, q.dot(d) - 0.006)
		own.append(near_)
	var past: Array[PackedFloat32Array] = []
	for o in there:
		var row := PackedFloat32Array()
		for k in 24:
			var far := -INF
			for q in o:
				far = maxf(far, q.dot(ways[k]))
			row.append(far - own[k])
		past.append(row)
	var here := Vector2(p.x, p.z)
	var close := PackedFloat32Array()                            # how deep it is in each of them where it is now. Below zero: so far it may go before it can touch that one
	for row in past:
		var into := INF
		for k in 24:
			into = minf(into, row[k] - here.dot(ways[k]))
		close.append(into)
	var best := here
	var least := INF
	for step in 9:                                              # first roughly, all round
		if step * 0.02 >= least:                                # nothing further away can be better
			break
		for k in range(0, 24 if step else 1, 3):
			var on := here + ways[k] * step * 0.02
			var cost := _in_the_way(on, here, p.y, ways, past, real, close, room, least)
			if cost < least:
				least = cost
				best = on
	for by: float in [0.010, 0.005]:                            # then exactly, around the best of those
		var from := best
		for k in range(0, 24, 3):
			var on := from + ways[k] * by
			var cost := _in_the_way(on, here, p.y, ways, past, real, close, room, least)
			if cost < least:
				least = cost
				best = on
	return Vector3(best.x, p.y, best.y)


## how bad it would be for the heap to lie there: the way, what it would run into, and the edge of the board. No need to know it exactly from `least` on
func _in_the_way(on: Vector2, here: Vector2, y: float, ways: PackedVector2Array, past: Array[PackedFloat32Array], real: Array[bool], close: PackedFloat32Array, room: Array, least: float) -> float:
	var s := on.distance_to(here)
	var to := Vector3(on.x, y, on.y)
	var cost := s + _flat(_keep_on(to, room) - to).length() * 20.0      # not over the edge of the board
	for n in past.size():
		if cost >= least:
			break
		if close[n] + s <= 0.0:
			continue
		var row := past[n]
		var into := INF
		for k in 24:
			into = minf(into, row[k] - on.dot(ways[k]))
			if into <= 0.0:                                      # they don't touch
				break
		cost += maxf(into, 0.0) * (20.0 if real[n] else 6.0)
	return cost


func _measure() -> void:
	var n := _blade.cross(Vector3.UP)
	var m := _mid.dot(n)
	_lo = INF
	_hi = -INF
	for food in _pile:
		if is_instance_valid(food):
			var span := food.span(n)
			_lo = minf(_lo, span.x - m)
			_hi = maxf(_hi, span.y - m)


func _pile_high() -> float:
	var y := 0.004
	for food in _pile:
		y = maxf(y, food.top() - _floor)
	return minf(y, 0.06)


# ---------------------------------------------------------------- both hands push it together

func _push_together(tumble := false) -> void:
	_tumble = tumble
	_right = f.cook.facing() * Vector3.RIGHT
	_plan_heap()
	_doing = PUSH_IN
	_t = 0.0
	_start_at = _at
	_start_high = _high
	_start_blade = _blade
	_come = 0.11 + 0.45 * _flat(_knife_wall(0.0) - _at).length()
	_tip_new = true


## where all of them go, and how far the hands have to
func _plan_heap() -> void:
	_from.clear()
	for food in _pile:
		_from.append(food.global_transform)
	_heap_up()
	var rim := _rim()
	var base := _board()
	var room := _room_on(base, rim)
	_mid = _keep_on(_beside(_keep_on(_mid, room), rim, base, room), room)
	_mid.y = _floor
	if base:
		_keep_each_on(base)
	var now := Vector2(INF, -INF)
	var then := Vector2(INF, -INF)
	for i in _pile.size():
		var c := _pile[i].heart()
		var half := Vector2(_right.x, _right.z).abs().dot(_half[i])
		var a := (_from[i] * c).dot(_right)
		var b := (_seat[i] * c + _mid).dot(_right)
		now = Vector2(minf(now.x, a - half), maxf(now.y, a + half))
		then = Vector2(minf(then.x, b - half), maxf(then.y, b + half))
	_walls = [minf(now.x, then.x) - 0.010, then.x, maxf(now.y, then.y) + 0.010, then.y]


## A heap that has no room anywhere hangs over the edge a little. But each piece of it lies with its middle on the wood, or it would fall, and a
## long one looks over it by no more than two fingers
func _keep_each_on(board: Item) -> void:
	var half := Vector2(board.card.tray.x, board.card.tray.z) - Vector2.ONE * 0.006
	var back := board.global_transform.affine_inverse()
	for i in _pile.size():
		var q: Vector3 = back * (_seat[i] * _pile[i].heart() + _mid)
		var x := (board.global_basis.x * Vector3(_half[i].x, 0, _half[i].y)).abs()
		var z := (board.global_basis.z * Vector3(_half[i].x, 0, _half[i].y)).abs()
		var in_ := Vector2(maxf(0.0, half.x - maxf(0.0, x.x + x.z - 0.030)), maxf(0.0, half.y - maxf(0.0, z.x + z.z - 0.030)))
		var to := Vector3(clampf(q.x, -in_.x, in_.x), q.y, clampf(q.z, -in_.y, in_.y))
		_seat[i].origin += board.global_basis * (to - q)


## the blade as the wall on the right: here it stands, from 0 to 1
func _knife_wall(much: float) -> Vector3:
	var p := _mid + _right * (lerpf(_walls[2], _walls[3], much) + 0.003 - _mid.dot(_right))
	return Vector3(p.x, 0, p.z)


func _pushing(dt: float) -> void:
	_t += dt
	var there := clampf(_t / _come, 0.0, 1.0)
	var much := smoothstep(0.0, 1.0, clampf((_t - _come) / TOGETHER, 0.0, 1.0))
	# the knife goes over them to the other side, and comes back down on the board
	var soft := smoothstep(0.0, 1.0, there)
	_blade = _start_blade.rotated(Vector3.UP, _start_blade.signed_angle_to(_ahead_now, Vector3.UP) * soft)
	_at = _start_at.lerp(_knife_wall(0.0), soft) if there < 1.0 else _knife_wall(much)
	_want = _at
	var over := maxf(0.0, _pile_high() + 0.016 - (_start_high - _floor) * 0.5) if (_start_at - _knife_wall(0.0)).dot(_right) < -0.02 else 0.0
	_high = lerpf(_start_high, _floor + 0.0010, soft) + over * 4.0 * soft * (1.0 - soft)
	if _t - dt <= _come and _t > _come:
		if _tumble:                                             # cubes don't stay in order: from now on it is a heap
			_mincer().loosen(_pile, 1.12)
			var was := [_walls[0], _walls[2]]
			_plan_heap()
			_walls[0] = minf(_walls[0], was[0])
			_walls[2] = maxf(_walls[2], was[1])
		Sfx.play("slide", _mid, 0.35, 1.25)
		Sfx.buzz(10)
	var l := [lerpf(_walls[0], _walls[1], much), lerpf(_walls[2], _walls[3], much)]
	for i in _pile.size():
		var food := _pile[i]
		if not food.mine() or there < 1.0:
			continue
		var c := food.heart()
		var a := _from[i] * c
		var b := _seat[i] * c + _mid
		var s0 := a.dot(_right)
		var s1 := b.dot(_right)
		var p := much
		if s1 > s0 + 0.004:                                      # from the left: it lies still until the hand comes, or what the hand pushes along
			var first := maxf(s0, _walls[0] + s1 - _walls[1])
			p = clampf((l[0] + s1 - _walls[1] - first) / maxf(0.001, s1 - first), 0.0, 1.0)
		elif s1 < s0 - 0.004:
			var first := minf(s0, _walls[2] - (_walls[3] - s1))
			p = clampf((first - l[1] + _walls[3] - s1) / maxf(0.001, first - s1), 0.0, 1.0)
		var at := _from[i].basis.get_rotation_quaternion().slerp(_seat[i].basis.get_rotation_quaternion(), p)
		var to := a.lerp(b, p)
		to.y = lerpf(a.y, b.y, p) + 0.004 * 4.0 * p * (1.0 - p)
		food.global_transform = Transform3D(Basis(at), to - Basis(at) * c)
		food.reset_physics_interpolation()
	if _t >= _come + TOGETHER:
		if not _pressed:                                         # you have let go by now: that is how it stays
			_rest()
		_begin_pass(1.0 if (_ahead_now.cross(Vector3.UP)).dot(_right) < 0.0 else -1.0)


## lies all of it together already, as it would after the hands have pushed it?
func _together() -> bool:
	if _pile.size() < 2 and _board() == null:
		return true
	var all := 0.0
	var line := PackedVector2Array()
	for food in _pile:
		if not food.is_heap():
			return false
		all += food.volume() * food.bulky() * 1.1
		line.append_array(food.rim())
	var board := _board()
	if board and _over_edge(board, line) > -0.004:
		return false
	var r := maxf(pow(all / (PI * STEEP * STEEP), 1.0 / 3.0), sqrt(all / (PI * STEEP * HIGH)))
	for q in line:
		if Vector2(_mid.x, _mid.z).distance_to(q) > r * 1.35 + 0.006:
			return false
	return true


# ---------------------------------------------------------------- waiting

func hover(dt: float) -> Variant:
	var food := f.over as Food
	if food == null or _cuts() == null or f.hand().held == null:
		return null
	_pressed = false
	_choose(food)
	_turn(f.turn, dt)
	_find_place(food)
	_v = 0.0
	_stroke = 0.0
	_high = _top + ready
	if _pile.is_empty() or not food in _pile or Engine.get_process_frames() % 12 == 0:
		_pile = _gather(food)
	if _pile.any(func(o: Variant) -> bool: return not is_instance_valid(o)):
		_pile = _gather(food)
	_cuts().glow(_pile.filter(func(o: Food) -> bool: return not o.ops.is_empty()) as Array[Food])
	_show_line(_cross(_blade.cross(Vector3.UP), _at))
	return _pose()


func _busy() -> bool:
	return false


## however the blade lies just now, away is away from you
func _along_arm() -> Vector3:
	return (f.cook.facing() * Vector3.FORWARD).normalized()


# ---------------------------------------------------------------- chopping

## the knife was slicing until now: it goes on just as it lies in the hand
func go_on(from: HandJob, food: Food) -> void:
	_blade = from._blade
	_root = food.root
	_food = null
	_last = _now()
	_high = from._high
	_tip = from._tip
	_tip_in = from._tip_in
	f._job = self
	f.over = food
	var at: Vector3 = from._at
	begin(food, at, true)
	_slicer = from
	_at = at
	_start_at = at


## `coming`: straight from slicing. Then the heap that is the least fine yet has its turn, wherever you came over
func begin(on: Item, at: Vector3, coming := false) -> void:
	var food := on as Food
	_aim = at
	_pressed = true
	_choose(food)
	_pile = _gather(food)
	_find_place(food)
	if coming:
		_mid = food.global_transform * food.heart()
		var next := _coarser()
		if next:
			food = next
			_food = next
			_pile = _gather(next, _times(next) + 3)
	_high = maxf(_high if f.hand().held and _here() else 0.0, _top + hop)
	_lays.clear()
	_lay = {}
	_slicer = null
	_thick = null
	_passed.clear()
	_point = at
	_start_pile()


func _start_pile() -> void:
	var c := Vector3.ZERO
	var all := 0.0
	for food in _pile:
		f.cook.kitchen.claim(food)
		food.keep_still()
		c += food.global_transform * food.heart() * food.volume()
		all += food.volume()
	_mid = c / all
	_mid.y = _floor
	_cutting = 0
	_rate = 0.0
	_against = 0.0
	_phase = 0.0
	_push = 0.0
	_slide = 0.0
	_went = false
	_spot = Vector3.INF
	_cuts().new_stroke()
	_passes = 2 if _pile.any(func(o: Food) -> bool: return o.is_heap()) else 1 if _pile.any(func(o: Food) -> bool: return not o.ops.is_empty()) else 0
	_ahead_now = _way_through()
	if _together():
		_swing()
	else:
		_push_together()


## how the knife lies this time: it goes to and fro like a fan, and the cuts cross
func _way_through() -> Vector3:
	var d := Vector2(_mid.x, _mid.z) - f.cook.place
	var way := Basis.looking_at(Vector3(d.x, 0, d.y).normalized()) if d.length() > 0.25 else f.cook.facing()
	var by := BACK_AGAIN if _passes % 2 == 0 else CROSS
	return (way * AHEAD).normalized().rotated(Vector3.UP, by + (_rng.randfn(0.0, 0.08) if _passes > 1 else 0.0))


func _swing() -> void:
	_doing = SWING
	_t = 0.0
	_start_at = _at
	_start_high = _high
	_start_blade = _blade
	_side = -1.0 if _heading > 0.02 else 1.0                     # it goes on the way you go
	_blade = _ahead_now
	_measure()
	_blade = _start_blade


## round its tip, over the heap, to the side where it goes on
func _swinging(dt: float) -> void:
	_t += dt
	var u := smoothstep(0.0, 1.0, clampf(_t / SWUNG, 0.0, 1.0))
	_blade = _start_blade.rotated(Vector3.UP, _start_blade.signed_angle_to(_ahead_now, Vector3.UP) * u)
	var to := _mid + _ahead_now.cross(Vector3.UP) * (_hi - 0.002 if _side > 0.0 else _lo + 0.002)
	_at = _start_at.lerp(Vector3(to.x, 0, to.z), u)
	_want = _at
	_high = lerpf(_start_high, _floor + _pile_high() + ROCK, u)
	if _t >= SWUNG:
		_begin_pass(-_side)


func _begin_pass(dir: float) -> void:
	_doing = CHOP
	_blade = _ahead_now
	_dir = dir
	_cutting = 0
	_against = 0.0
	var up := clampf((_high - _floor) / (_pile_high() * 0.8 + ROCK), 0.0, 1.0)
	_phase = 0.0 if up > 0.9 else 1.0 - acos(up * 2.0 - 1.0) / TAU      # it may still be down on the board: then it comes up first
	_went = _phase > 0.0
	_measure()
	_s = _lo + 0.001 if _dir > 0.0 else _hi - 0.001
	_tip_new = true
	_tip_in = 0.13


## the end of the heap: the knife comes back across what it has cut. Every second time the hands scrape it together first
func _next_pass() -> void:
	_halve(99)
	_passes += 1
	_thick = _left_over()
	if _thick:
		return
	if _passes > 2 and _on_to_coarser():
		return
	_ahead_now = _way_through()
	if _passes % 2:
		_swing()
		return
	_take_more()
	if not _on_to_coarser():
		_push_together(true)


## another heap lies there that is less fine than this one: on with that
func _on_to_coarser() -> bool:
	var next := _coarser()
	if next == null:
		return false
	_cuts().lie(_pile, _board())
	_pile = _gather(next, _times(next) + 3)
	_food = next
	_start_pile()
	return true


# ---------------------------------------------------------------- the left hand

func help() -> Item:
	return null


## It pushes from the left while the blade pushes from the right. Then it lies flat on the back of the knife, near the tip, and presses it down
func left(dt: float) -> Variant:
	var o := f.other()
	if o.held or _pile.is_empty() or not _pressed and _doing != PUSH_IN:
		_tip = Vector3.INF
		return null
	var new := _tip_new or _tip == Vector3.INF
	_tip_new = false
	o.reach_to = null
	if _doing == PUSH_IN:
		var much := smoothstep(0.0, 1.0, clampf((_t - _come) / TOGETHER, 0.0, 1.0))
		_tip = _mid + _right * (lerpf(_walls[0], _walls[1], much) - 0.004 - _mid.dot(_right))
		_tip.y = _floor + 0.004
		o.mood = "press"
		o.push = 0.05
		return [_scoop(_tip), maxf(0.0, _come - _t), new]
	_tip_in = maxf(0.0, _tip_in - dt)
	o.mood = "press"
	o.push = 0.25
	var t := f.hand().held.global_transform
	var box := f.hand().held.skin.mesh.get_aabb()
	var on := t * Vector3(0, box.end.y - 0.012, box.position.z + 0.070)
	_tip = on
	var arm := f._arm(on, -1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	z = (z + f.cook.facing() * Vector3(-0.8, 0.30, 0.0)).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	y = y.rotated(z, 0.20)                                      # the fingers press, the thumb stays on this side of the blade
	return [Transform3D(Basis(y.cross(z), y, z), on + y * 0.019 + z * 0.080), _tip_in, new]


## the hand on its edge, its palm towards the heap, the fingers ahead
func _scoop(at: Vector3) -> Transform3D:
	var arm := f._arm(at, -1.0)
	var back := (Vector3(arm.x, 0, arm.z).normalized() - _right * 0.35).normalized()
	var up := (-_right * 0.80 + Vector3.UP * 0.62).normalized()
	var z := (back + Vector3.UP * 0.25 - up * (back + Vector3.UP * 0.25).dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), at + z * 0.060 + up * 0.024 + Vector3.UP * 0.020)


func near() -> float:
	return 0.36


func low() -> float:
	return 0.10


func work_at() -> Vector3:
	return Vector3(_mid.x, _floor + 0.02, _mid.z)


## over the pile and back, finer and finer
func alone(_t: float) -> Vector2:
	return toward(_blade.cross(Vector3.UP) * _dir) * 0.11 / (FINGER if f.by_finger else MOUSE) if _pressed and not _pile.is_empty() else Vector2.ZERO


func frame(dt: float, drag: Vector2) -> Transform3D:
	var n := _blade.cross(Vector3.UP)
	var go := f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)
	if not _pressed:
		go = Vector3.ZERO
	_down = _phase >= 0.2 and _phase <= 0.8
	var first := _leaving(go, dt, FLICK if f.by_finger else PUSH * 1.15, 1.8, false)         # one hard push along the blade and not to and fro: away with all of it. A finger goes up and down to chop
	if first:
		return _away_with(first, dt)
	_rate = lerpf(_rate, go.length() / maxf(dt, 0.001), 1.0 - exp(-dt * 5.0))
	_heading = lerpf(_heading, go.dot(n) / maxf(dt, 0.001), 1.0 - exp(-dt * 9.0))
	if go.length() > 0.0001 and absf(go.dot(n)) > 0.6 * go.length():
		_against = _against + dt if go.dot(n) * _dir < 0.0 else 0.0
	if absf(f.turn) > 0.0 and _doing == CHOP:
		_blade = _blade.rotated(Vector3.UP, f.turn * TURN)
		_ahead_now = _blade
		_measure()
		_s = clampf(_s, _lo, _hi)
	_go_across(go)
	_run(dt)
	if _thick:
		_cuts().lie(_pile, _board())
		_slicer.slice_on(self, _thick)
		_thick = null
		return _slicer.frame(dt, drag)
	return _pose()


func _go_across(go: Vector3) -> void:
	var board := _board() if _slicer and go != Vector3.ZERO else null
	if board == null:
		return
	var n := _blade.cross(Vector3.UP)
	var was := _point
	var q := board.global_transform.affine_inverse() * (_point + go)
	q.x = clampf(q.x, -board.card.tray.x, board.card.tray.x)
	q.z = clampf(q.z, -board.card.tray.z, board.card.tray.z)
	_point = board.global_transform * q
	for o in _around():
		var c := (o.global_transform * o.heart()).dot(n)
		if (c - was.dot(n)) * (c - _point.dot(n)) < 0.0 and o.cuts == 0 and o.root == o.id and not o in _pile:
			var over := o.span(_blade)
			var b := _point.dot(_blade)
			if over.y > b - heelward - 0.03 and over.x < b + tipward + 0.03:
				_passed[o.id] = true


func _run(dt: float) -> void:
	_last = _now()
	_look_after()
	if _pile.is_empty():
		_phase = 1.0
		return
	if not is_instance_valid(_food) or not _food in _pile:
		_food = _pile[0]
	if _doing == PUSH_IN:
		_pushing(dt)
		return
	if _doing == SWING:
		_swinging(dt)
		return
	var n := _blade.cross(Vector3.UP)
	var speed := minf(_rate * DRIVE, _step / _tempo())
	if _phase < 0.22 or _phase > 0.72:                          # while the edge is out of it
		_s += _dir * speed * dt / 0.5
	var at_end := _s > _hi - 0.002 if _dir > 0.0 else _s < _lo + 0.002
	_s = clampf(_s, _lo + 0.001, _hi - 0.001)
	var back := _against > (0.20 if _rate < 0.13 else 0.45) and not at_end      # you turn round on purpose. Quick strokes to and fro are not that
	if back and _cutting < 2:
		_dir = -_dir
		_against = 0.0
		back = false
	if (at_end or back) and _phase < 0.2 and _rate > 0.03:      # where it has been there is nothing more to cut this way: it comes from the other end, and goes your way again
		if _cutting > 0 or _hi - _lo < 0.01:
			_next_pass()
		else:
			_dir = -_dir
		return
	_go_to(dt, n)
	_rock(dt, n)


## they stay where they are, and who is gone is gone
func _look_after() -> void:
	for i in range(_pile.size() - 1, -1, -1):
		var food: Variant = _pile[i]
		if not is_instance_valid(food) or food.is_queued_for_deletion() or food.holders or food.inside or food.carrier:      # somebody took it
			_pile.remove_at(i)
			if _doing == PUSH_IN:
				_seat.remove_at(i)
				_from.remove_at(i)
				_half.remove_at(i)
			continue
		food.keep_still()
		if not food.mine():
			f.cook.kitchen.claim(food)


func _go_to(dt: float, n: Vector3) -> void:
	var to := _mid + n * _s
	var by := _flat(to - _at) * (1.0 - exp(-26.0 * dt))
	_at += by.limit_length(1.0 * dt)
	_want = _at


## the higher the handle has to go the longer it takes
func _tempo() -> float:
	return clampf(5.8 * sqrt((_pile_high() * 0.8 + ROCK) / HASTE), QUICK, 0.24)


## One beat of the knife: down through all of it, up again. The tip stays low, the handle does the work
func _rock(dt: float, n: Vector3) -> void:
	var was_at := _phase
	_halve(2)
	var high := _pile_high()
	if _phase < 0.12 and _rate < 0.02 and _spot != Vector3.INF and _flat(_at - _spot).length() < 0.0012:
		_reach(_floor + high + hop, dt)                          # nothing new to cut here: it waits
		return
	_phase += dt / _tempo()
	var top := high * 0.8 + ROCK
	_bite_top = _floor + high
	_high = _floor + 0.0004 + top * (0.5 + 0.5 * cos(TAU * minf(_phase, 1.0)))
	if _phase >= 0.24 and not _went:
		_went = true
		_halve(99)
		var lean := n.rotated(Vector3.UP, _wobble)
		_wobble = 0.0 if _passes < 2 else _rng.randfn(0.0, 0.10)
		_spot = _at
		_go_through(_cross(lean, _at), lean)
	if was_at < 0.5 and _phase >= 0.5:
		_knock()
	if _phase >= 1.0:
		_went = false
		_phase = fposmod(_phase, 1.0)


func _go_through(prey: Array[Food], n: Vector3) -> void:
	var little: Array[Food] = []
	for food in prey:
		if not food.mine():
			continue
		if _mincer().small(food):
			little.append(food)
			continue
		_waiting.append([food, n, _at])
	_halve(1)
	if little:
		_mincer().chop(little, n, _at)
	if prey:
		_cutting += 1
		_cuts().last = Time.get_ticks_msec()
		_cuts().made += 1
		_sound(prey[0], prey.size())


## so many of them now
func _halve(most: int) -> void:
	while _waiting and most > 0:
		most -= 1
		var w: Array = _waiting.pop_front()
		if not is_instance_valid(w[0]) or not w[0] in _pile or not w[0].mine():
			continue
		var food: Food = w[0]
		var n: Vector3 = w[1]
		var piece: Food = _cuts().part(food, n, w[2])
		if piece:                                               # two pieces now, and both stay in the pile
			if _halved.size() > 400:
				_halved.clear()
			_halved[food.id] = int(_halved.get(food.id, 0)) + 1
			_halved[piece.id] = _halved[food.id]
			var out := food.global_transform * food.heart() - piece.global_transform * piece.heart()
			var gap := 0.0026 if food.volume() + piece.volume() > BIG else 0.0007      # beef moves apart behind the blade, so that one sees the cubes
			food.global_position += n * signf(out.dot(n)) * gap
			piece.global_position -= n * signf(out.dot(n)) * gap
			_pile.append(piece)
			piece.keep_still()


func _sound(food: Food, many: int) -> void:
	var loud := clampf(0.30 + 0.05 * many, 0.3, 0.5)
	match String(food.traits.sound):
		"carrot", "onion":
			Sfx.play("knife_crisp", _at, loud, _rng.randf_range(1.0, 1.25))
		"leaf":
			Sfx.play("knife_leaf", _at, loud, _rng.randf_range(0.95, 1.2))
		"hard", "dense":
			Sfx.play("knife_dense", _at, loud, _rng.randf_range(0.95, 1.15))
		"meat":
			Sfx.play("knife_wet", _at, loud * 0.7, _rng.randf_range(0.9, 1.1))
		_:
			Sfx.play("knife_soft", _at, loud, _rng.randf_range(0.95, 1.2))
	Sfx.play("chop", _at, 0.28, _rng.randf_range(1.0, 1.15))
	Sfx.buzz(8)


func _knock() -> void:
	if Time.get_ticks_msec() - int(_cuts().last) > 150:
		Sfx.play("chop", Vector3(_at.x, _floor, _at.z), 0.25, 1.1)


## the heel goes up, the tip stays near the board
func _pose() -> Transform3D:
	if not _pressed:
		return super._pose()
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var up := maxf(0.0, _high - _floor)
	var far := _long_edge() * (1.0 - spot)
	var nod := asin(clampf(up / far, 0.0, sin(ROLL)))
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var tip := Vector3(_at.x, _high - far * sin(nod), _at.z) + _blade * far      # that stays where it is
	return Transform3D(b, tip - b * (e[1] as Vector3))


## let go while the hands push: they finish that
func busy() -> bool:
	return _doing == PUSH_IN and not _pile.is_empty() or super.busy()


func _rest() -> void:
	_halve(99)
	_look_after()
	if _pile:
		_cuts().lie(_pile, _board())


func end(_moved: float, _seconds: float) -> void:
	_pressed = false
	if _doing != PUSH_IN:
		_rest()
