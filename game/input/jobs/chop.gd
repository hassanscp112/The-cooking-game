extends "res://input/jobs/cut.gd"
## Chopping what is sliced already: a whole pile at once, into sticks, cubes, and as fine as you like.
##
## The left hand pushes the slices together, the knife rocks over them in a quick beat, and your movement drives it along, to and
## fro, whichever way you move. Slowly it cuts fine, fast it cuts coarse. At the end of the pile the hand turns it a quarter,
## and the way back cuts across what is there: sticks become cubes. After that it is a loose heap that gets finer and finer.
##
## It is never found by pointing. cut.gd goes over into it when you come back over your slices, sweep.gd when you press on them.

const QUICK := 0.125             # seconds from chop to chop
const COARSE := 0.15             # as fast as you like, no coarser than this part of a slice
const DRIVE := 0.42              # how much of your own speed the knife goes along with
const HEAP_HIGH := 0.020         # slices lie on each other up to here, more of them higher
const PATCH := 0.105             # and all of them together on a patch as wide as this
const MANY := 26                 # so many at once, the others wait
const AROUND := 0.085            # what lies this close to one of them belongs to it
const COME := 0.26               # seconds in which the hand pushes them together
const QUARTER := 0.24            # and turns them
const GIVE := 0.10                # metres a second the pile slides aside
const ROCK := 0.011              # how high the edge goes over the pile

var _pile: Array[Food] = []
var _seat: Array[Transform3D] = []       # where each lies, seen from the middle of the pile
var _from: Array[Transform3D] = []       # and where it lay before it is pushed or turned, in the world
var _mid := Vector3.ZERO
var _angle := 0.0                        # how far the pile is turned
var _move := 9.0                         # seconds since it began to be pushed or turned
var _long := COME
var _lift := 0.0
var _passes := 0
var _dir := 1.0                          # which way the knife goes along the pile
var _lo := 0.0                           # from where to where the pile goes, from its middle
var _hi := 0.0
var _s := 0.0                            # where the knife is on that way
var _rate := 0.0                         # how fast you move, metres a second
var _against := 0.0                      # how long you have been going the other way, seconds
var _step := 0.007                       # the widest step from chop to chop
var _phase := 0.0                        # of the chop: 0 up, 0.5 on the board
var _went := false
var _spun := 0.0
var _cutting := 0                        # how many chops went through something since the last turn
var _wobble := 0.0
var _spot := Vector3.INF                 # the last chop
var _seen_to := false                    # since the last chop it was looked whether the pile still lies clear
var _gives := Vector3.ZERO               # and so far it still has to slide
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

## the slices that lie together here, one next to the other
func _gather(first: Food) -> Array[Food]:
	var out: Array[Food] = [first]
	var h: Heap = _cuts().heap
	var i := 0
	while i < out.size() and out.size() < MANY:
		var a := out[i]
		i += 1
		for it in f.cook.kitchen.items:
			var o := it as Food
			if o and not o in out and (h.loose(o) and (h.slice(o) or o.root == first.root and o.volume() <= Heap.STUB and not h.whole(o)) or o.root == first.root and h.stub(o)) and absf(o.global_position.y - first.global_position.y) < 0.05 \
					and Vector2(o.global_position.x - a.global_position.x, o.global_position.z - a.global_position.z).length() < AROUND + o.reach() * 0.3 \
					and f.cook.kitchen.vessel_at(o.global_position, o) == null:
				out.append(o)
				if out.size() >= MANY:
					break
	return out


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
		if s > span.x + Dice.THIN and s < span.y - Dice.THIN and over.y > b - long * 0.62 and over.x < b + long * 0.38:
			out.append(food)
	return out


# ---------------------------------------------------------------- the pile

## Where each one goes: flat on the board, a few on each other, all in one patch the blade reaches across.
## `by`: how far each is turned on the way there
func _arrange(loose: bool, by := 0.0) -> void:
	var n := _blade.cross(Vector3.UP)
	var most := _long_edge() - 0.02
	var sizes := []
	for i in _pile.size():
		var food := _pile[i]
		var up := _mincer()._up(food)
		var side := _along(food, up, n.rotated(Vector3.UP, -by))                       # the side of it that comes to lie across the blade
		var over := side.cross(up)
		var pts := food._pts
		var c := food.heart()
		var a := Vector2(INF, -INF)
		var b := Vector2(INF, -INF)
		var y := Vector2(INF, -INF)
		for q in pts:
			var d := q - c
			a = Vector2(minf(a.x, d.dot(side)), maxf(a.y, d.dot(side)))
			b = Vector2(minf(b.x, d.dot(over)), maxf(b.y, d.dot(over)))
			y = Vector2(minf(y.x, d.dot(up)), maxf(y.y, d.dot(up)))
		sizes.append({i = i, side = side, up = up, over = over, half = Vector2(a.y - a.x, b.y - b.x) * 0.5, off = Vector2(a.x + a.y, b.x + b.y) * 0.5, low = y.x, high = y.y - y.x, c = c})
	sizes.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.half.x * p.half.y > q.half.x * q.half.y)
	_step = clampf(sizes[sizes.size() / 2].half.x * 2.0 * COARSE, 0.0055, 0.0095)
	# towers first
	var towers := []
	var high := HEAP_HIGH * (0.7 if loose else 1.0)
	var area := 0.0
	for z: Dictionary in sizes:
		area += 4.0 * z.half.x * z.half.y * z.high
	high = clampf(area / (PATCH * PATCH), high, 0.045)         # a big pile gets higher, not wider
	for z: Dictionary in sizes:
		var put := false
		for t: Dictionary in towers:
			if t.high + z.high <= high and z.half.x > t.half.x * 0.45:
				t.all.append([z, t.high])
				t.high += z.high
				put = true
				break
		if not put:
			towers.append({high = z.high, half = z.half, all = [[z, 0.0]]})
	# then the towers in rows along the blade
	var tight := 0.74 if loose else 0.98
	var wide := 0.0
	for t: Dictionary in towers:
		wide += 4.0 * t.half.x * t.half.y * tight * tight
	var row_long := clampf(sqrt(wide) * 1.1, 0.03, most)
	var rows := []
	var row := []
	var filled := 0.0
	for t: Dictionary in towers:
		if row and filled + t.half.y * 2.0 * tight > row_long:
			rows.append(row)
			row = []
			filled = 0.0
		row.append(t)
		filled += t.half.y * 2.0 * tight
	rows.append(row)
	var deep := 0.0
	for r: Array in rows:
		deep += r.map(func(t: Dictionary) -> float: return t.half.x).max() * 2.0 * tight
	var turns: Array[Basis] = []
	var spots: Array[Vector3] = []
	var owns: Array[Vector3] = []
	for q: Array in [turns, spots, owns]:
		q.resize(_pile.size())
	var x := -deep * 0.5
	for r: Array in rows:
		var hx: float = r.map(func(t: Dictionary) -> float: return t.half.x).max() * tight
		var all: float = r.reduce(func(sum: float, t: Dictionary) -> float: return sum + t.half.y * 2.0 * tight, 0.0)
		var y := -all * 0.5
		for t: Dictionary in r:
			y += t.half.y * tight
			for e: Array in t.all:
				var z: Dictionary = e[0]
				var from := Basis(z.side, z.up, -z.over).orthonormalized()
				var shake := 0.02 if e[1] > 0.0 else 0.008
				var turn: Basis = Basis(Vector3.UP, _rng.randfn(0.0, 0.06 if e[1] > 0.0 else 0.03)) * (Basis(n, Vector3.UP, -n.cross(Vector3.UP)) * from.transposed())
				var spot: Vector3 = n * (x + hx + _rng.randf_range(-1, 1) * shake * hx * 4.0) + _blade * (y + _rng.randf_range(-1, 1) * shake * t.half.y * 4.0)
				var own: Vector3 = z.c + z.side * z.off.x + z.over * z.off.y + z.up * z.low
				turns[z.i] = turn
				spots[z.i] = spot + Vector3.UP * (float(e[1]) + 0.0006)
				owns[z.i] = z.c + z.side * z.off.x + z.over * z.off.y + z.up * z.low
			y += t.half.y * tight
		x += hx * 2.0
	# whoever is near a place gets it, so that they don't run through each other
	var now: Array[Vector3] = []
	var area_of := {}
	for z: Dictionary in sizes:
		area_of[z.i] = z.half.x * z.half.y * z.high
	for food in _pile:
		now.append((food.global_transform * food.heart() - _mid).rotated(Vector3.UP, by))
	for round in 4:
		for i in _pile.size():
			for j in range(i + 1, _pile.size()):
				if absf(area_of[i] - area_of[j]) < 0.3 * maxf(area_of[i], area_of[j]) \
						and now[i].distance_squared_to(spots[j]) + now[j].distance_squared_to(spots[i]) < now[i].distance_squared_to(spots[i]) + now[j].distance_squared_to(spots[j]) - 1e-7:
					var q := spots[i]
					spots[i] = spots[j]
					spots[j] = q
	_seat.resize(_pile.size())
	for i in _pile.size():
		_seat[i] = Transform3D(turns[i], spots[i] - turns[i] * owns[i])


## Which way it is laid. What is long is cut across; what has been cut once is cut the other way now; the rest stays as it lies
func _along(food: Food, up: Vector3, n: Vector3) -> Vector3:
	var now := n * food.global_basis
	now = (now - up * now.dot(up)).normalized()
	var best := now
	if Mincer.last_of(food) == 0 and not food.is_heap():
		var last := Vector3(food.ops[-1].x, food.ops[-1].y, food.ops[-1].z)
		last = (last - up * last.dot(up)).normalized()
		best = last.cross(up)
	else:
		var x := food._turn.x
		var z := food._turn.z
		var y := food._turn.y
		var axes: Array[Vector3] = []
		var half: Array[float] = []
		for k in 3:
			var a: Vector3 = [x, y, z][k]
			if absf(a.dot(up)) < 0.7:
				axes.append(a.normalized())
				half.append(food._half[k])
		if axes.size() == 2 and maxf(half[0], half[1]) > 1.5 * minf(half[0], half[1]):
			best = axes[0] if half[0] > half[1] else axes[1]
		best = (best - up * best.dot(up)).normalized()
	return best if best.dot(now) >= 0.0 else -best


## The hand pushes them towards the middle of the board and a little towards the cook, where they are easy to see. Not where
## something else lies
func _good_place(p: Vector3) -> Vector3:
	var base: Item = _cuts().stains._under(_pile[0])
	if base == null or not base.card.has("tray"):
		return p
	var to := base.global_position - f.cook.facing() * Vector3(0, 0, -1) * 0.02
	to.y = p.y
	to = p + (to - p).limit_length(0.16)
	for it in f.cook.kitchen.items:
		if it != base and not (it is Food and it in _pile) and it.holders.is_empty() and it.inside == null and _flat(it.global_position - to).length() < 0.08 + it.wide():
			return p
	return to


## the patch stays on its board, or at least on the table
func _keep_on(p: Vector3) -> Vector3:
	var k := f.cook.kitchen
	var r := maxf(_hi - _lo, 0.05) * 0.5
	var base: Item = _cuts().stains._under(_pile[0])
	if base and base.card.has("tray"):
		var t: Vector3 = base.card.tray
		var q := base.global_transform.affine_inverse() * p
		q.x = clampf(q.x, minf(0.0, r - t.x), maxf(0.0, t.x - r))
		q.z = clampf(q.z, minf(0.0, r - t.z), maxf(0.0, t.z - r))
		p = base.global_transform * q
	return k.table_at(Vector2(p.x, p.z)).keep(p, r)


## Beside what else lies there, the half that isn't chopped for example, never in it: the shortest way out of all of them
func _beside(p: Vector3) -> Vector3:
	var base: Item = _cuts().stains._under(_pile[0])
	var high := _floor + _pile_high()
	var there: Array[PackedVector2Array] = []
	var real: Array[bool] = []                                  # its true outline, not only a circle round it
	for it in f.cook.kitchen.items:
		if it == base or it.holders or it.inside or it.carrier or it.afloat or it is Food and it in _pile or _flat(it.global_position - p).length() > 0.30:
			continue
		var o := PackedVector2Array()
		if it is Food:
			var low := INF
			for q: Vector3 in it._pts:
				var v: Vector3 = it.global_transform * q
				low = minf(low, v.y)
				o.append(Vector2(v.x, v.z))
			if low > high or it.top() < _floor + 0.002:
				continue
		elif absf(it.global_position.y - _floor) < 0.05:
			for k in 8:
				o.append(Vector2(it.global_position.x, it.global_position.z) + Vector2.from_angle(TAU * k / 8.0) * it.wide())
		if o:
			there.append(o)
			real.append(it is Food)
	if there.is_empty():
		return p
	var mine := PackedVector2Array()
	var turn := Basis(Vector3.UP, _angle)
	for i in _pile.size():
		var d := _pile[i].dice
		var own := PackedVector2Array()
		var at := Transform3D(turn, Vector3.ZERO) * _seat[i]
		if d:                                                   # every chip as it really lies there
			for c in d.chips.size():
				var all: PackedVector3Array = at * d.seats[c] * d.chips[c].tri_p
				for q in range(0, all.size(), 4):
					own.append(Vector2(all[q].x, all[q].z))
			own = Geometry2D.convex_hull(own)
		else:
			for q in _pile[i]._pts:
				var v := at * q
				own.append(Vector2(v.x, v.z))
		mine.append_array(own)
	mine = Geometry2D.convex_hull(mine)
	# how far it would have to go in each direction to be past each of them
	var ways := PackedVector2Array()
	for k in 24:
		ways.append(Vector2.from_angle(TAU * k / 24.0))
	var past: Array[PackedFloat32Array] = []
	for o in there:
		var row := PackedFloat32Array()
		for d in ways:
			var far := -INF
			var near_ := INF
			for q in o:
				far = maxf(far, q.dot(d))
			for q in mine:
				near_ = minf(near_, q.dot(d) - 0.003)
			row.append(far - near_)
		past.append(row)
	var best := p
	var least := INF
	for step in 21:
		if step * 0.008 >= least:                               # nothing further away can be better
			break
		for way: Vector2 in ways if step else ways.slice(0, 1):
			var to := p + Vector3(way.x, 0, way.y) * step * 0.008
			var cost := step * 0.008
			var on := Vector2(to.x, to.z)
			for n in past.size():
				var into := INF
				for k in 24:
					into = minf(into, past[n][k] - on.dot(ways[k]))
					if into <= 0.0:                              # they don't touch
						break
				cost += maxf(into, 0.0) * (20.0 if real[n] else 6.0)
				if cost >= least:
					break
			if cost < least:
				cost += _flat(_keep_on(to) - to).length() * 20.0      # not over the edge of the board
			if cost < least:
				least = cost
				best = to
	return best


## The chops throw bits about, and the pile gets wider: it slides out of the way of what lies beside it, while the knife goes on
func _give_way(dt: float, most: float) -> void:
	_pile = _pile.filter(func(o: Variant) -> bool: return is_instance_valid(o) and not (o.is_queued_for_deletion() or o.holders or o.inside or o.carrier)) as Array[Food] if not _seen_to else _pile
	if _pile.is_empty() or _move < _long:
		return
	if not _seen_to and (_cutting % 2 == 0 or dt >= 1.0):          # every second chop is soon enough
		_seen_to = true
		var frame := Transform3D(Basis(Vector3.UP, _angle), _mid)
		_seat.resize(_pile.size())
		for i in _pile.size():
			_seat[i] = frame.affine_inverse() * _pile[i].global_transform
		_gives = _flat(_keep_on(_beside(_mid)) - _mid)
	var by := _gives.limit_length(most)
	if by.length() < 0.00001:
		return
	_gives -= by
	_mid += by
	for food in _pile:
		if is_instance_valid(food) and food.mine():
			food.global_position += by
			if dt >= 1.0:
				food.reset_physics_interpolation()


func _measure() -> void:
	var n := _blade.cross(Vector3.UP)
	var turn := Basis(Vector3.UP, _angle)
	_lo = INF
	_hi = -INF
	for i in _pile.size():
		var t := turn * _seat[i].basis
		var o := turn * _seat[i].origin
		for q in _pile[i]._pts:
			var s := (o + t * q).dot(n)
			_lo = minf(_lo, s)
			_hi = maxf(_hi, s)


## everybody starts for the new place
func _set_off(secs: float, lift: float) -> void:
	_from.clear()
	for food in _pile:
		_from.append(food.global_transform)
	_move = 0.0
	_long = secs
	_lift = lift
	_measure()
	_mid = _keep_on(_beside(_keep_on(_mid)))
	_mid.y = _floor
	Sfx.play("slide", _mid, 0.35, 1.25)


func _place_all(dt: float) -> void:
	for i in range(_pile.size() - 1, -1, -1):
		var food := _pile[i]
		if not is_instance_valid(food) or food.is_queued_for_deletion() or food.holders or food.inside or food.carrier:      # somebody took it
			_pile.remove_at(i)
			_seat.remove_at(i)
			if i < _from.size():
				_from.remove_at(i)
	var going := _move < _long
	_move += dt
	var frame := Transform3D(Basis(Vector3.UP, _angle), _mid)
	for i in _pile.size():
		var food := _pile[i]
		food.keep_still()
		if not food.mine():
			f.cook.kitchen.claim(food)
			continue
		if not going:
			continue
		var t := smoothstep(0.0, 1.0, clampf(_move / _long * 1.25 - 0.25 * fposmod(i * 0.618, 1.0), 0.0, 1.0))
		var to := frame * _seat[i]
		var at := _from[i].interpolate_with(to, t)
		at.origin.y += _lift * 4.0 * t * (1.0 - t)
		food.global_transform = at
		food.reset_physics_interpolation()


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


# ---------------------------------------------------------------- chopping

## the knife was slicing until now: it goes on just as it lies in the hand
func go_on(from: HandJob, food: Food) -> void:
	_blade = from._blade
	_root = food.root
	_food = null
	_last = _now()
	_high = from._high
	f._job = self
	f.over = food
	begin(food, from._at)


func begin(on: Item, at: Vector3) -> void:
	var food := on as Food
	_aim = at
	_pressed = true
	_choose(food)
	_pile = _gather(food)
	_find_place(food)
	_high = maxf(_high if f.hand().held and _here() else 0.0, _top + hop)
	_start_pile()


func _start_pile() -> void:
	var c := Vector3.ZERO
	for food in _pile:
		f.cook.kitchen.claim(food)
		c += food.global_transform * food.heart()
	_mid = _good_place(c / _pile.size())
	_angle = 0.0
	_cutting = 0
	_rate = 0.0
	_against = 0.0
	_phase = 0.0
	_push = 0.0
	_slide = 0.0
	_went = false
	_spot = Vector3.INF
	_cuts().new_stroke()
	var loose := _pile.any(func(o: Food) -> bool: return o.is_heap())
	_passes = 2 if loose else 1 if _pile.any(func(o: Food) -> bool: return not o.ops.is_empty()) else 0
	_arrange(loose)
	_set_off(COME, 0.012)
	var n := _blade.cross(Vector3.UP)
	var s := (_at - _mid).dot(n)
	_dir = 1.0 if s < 0.0 else -1.0                            # from the end that is nearer
	_s = _lo if _dir > 0.0 else _hi


func help() -> Item:
	if _pile.is_empty():
		return null
	var n := _blade.cross(Vector3.UP)
	var best: Food = null
	var far := 0.0
	for food in _pile:                                         # the left hand is on the side the knife doesn't come from
		if is_instance_valid(food):
			var s := -(food.global_transform * food.heart() - _mid).dot(n)
			if best == null or s > far:
				far = s
				best = food
	if best == null or (_at - _mid).dot(n) + far < 0.03 and _move >= _long:
		return null
	best.steady = Vector3(_at.x, best.global_position.y, _at.z) if _move >= _long else _mid + n * 0.03
	best.steady_way = -n
	return best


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
	var first := _leaving(go, dt, PUSH * 1.5, 1.8, false)         # one hard push along the blade and not to and fro: away with all of it
	if first:
		return _away_with(first, dt)
	_rate = lerpf(_rate, go.length() / maxf(dt, 0.001), 1.0 - exp(-dt * 5.0))
	if go.length() > 0.0001:
		_against = _against + dt if go.dot(n) * _dir < 0.0 else 0.0
	if absf(f.turn) > 0.0 and _move >= _long:
		_spin_by(f.turn * TURN)
	_run(dt)
	return _pose()


func _spin_by(by: float) -> void:
	_angle += by
	_set_off(0.12, 0.0)


func _run(dt: float) -> void:
	_last = _now()
	_place_all(dt)
	if _pile.is_empty():
		_phase = 1.0
		return
	if not is_instance_valid(_food) or not _food in _pile:
		_food = _pile[0]
	var n := _blade.cross(Vector3.UP)
	if _move < _long:                                           # the hand is still busy with the pile
		_go_to(dt, n)
		_reach(_floor + _pile_high() + ready, dt)
		_phase = 0.0
		_went = false
		return
	var span := _hi - _lo
	var speed := minf(_rate * DRIVE, _step / QUICK)
	if _phase < 0.22 or _phase > 0.72:                          # while the edge is out of it
		_s += _dir * speed * dt / 0.5
	var at_end := _s > _hi - 0.002 if _dir > 0.0 else _s < _lo + 0.002
	_s = clampf(_s, _lo + 0.001, _hi - 0.001)
	if _against > (0.20 if _rate < 0.13 else 0.9) and not at_end:      # back on purpose, without a turn. Quick strokes to and fro are not that
		_dir = -_dir
		_against = 0.0
	if at_end and _phase < 0.2 and _rate > 0.03:
		if _cutting > 0 or span < 0.01:
			_quarter()
		else:
			_dir = -_dir
		return
	_give_way(dt, GIVE * dt)
	_go_to(dt, n)
	_rock(dt, n)


func _go_to(dt: float, n: Vector3) -> void:
	var to := _mid + n * _s
	var by := _flat(to - _at) * (1.0 - exp(-26.0 * dt))
	_at += by.limit_length(1.0 * dt)
	_want = _at


func _pile_high() -> float:
	var y := 0.004
	for food in _pile:
		y = maxf(y, food.top() - _floor)
	return minf(y, 0.06)


## the end of the pile: it is turned, and the knife comes back across what it has cut
func _quarter() -> void:
	_passes += 1
	_cutting = 0
	_against = 0.0
	var by := _rng.randf_range(1.15, 1.40) if _passes < 3 else _rng.randf_range(0.9, 1.35)      # a little less than a quarter
	if _passes >= 2:                                           # cubes don't stay in order: from now on it is a heap
		_mincer().loosen(_pile, minf(1.05 + 0.08 * _passes, 1.5))
		_angle = 0.0
		_arrange(true, by if _passes % 2 else -by)
		_set_off(QUARTER, 0.010)
	else:
		_mincer().shake(_pile)
		_angle += by if _passes % 2 else -by
		_set_off(QUARTER, 0.006)
	_dir = -_dir
	_s = _lo if _dir > 0.0 else _hi


## One beat of the knife: down through all of it, up again. The tip stays low, the handle does the work
func _rock(dt: float, n: Vector3) -> void:
	var before := _phase
	var high := _pile_high()
	if _phase < 0.12 and _rate < 0.02 and _spot != Vector3.INF and _flat(_at - _spot).length() < 0.0012:
		_reach(_floor + high + hop, dt)                          # nothing new to cut here: it waits
		return
	_phase += dt / QUICK
	var top := high + ROCK
	_bite_top = _floor + high
	_high = _floor + 0.0004 + top * (0.5 + 0.5 * cos(TAU * minf(_phase, 1.0)))
	if _phase >= 0.24 and not _went:
		_went = true
		var lean := n.rotated(Vector3.UP, _wobble)
		_wobble = 0.0 if _passes < 2 else _rng.randfn(0.0, 0.10)
		_spot = _at
		_go_through(_cross(lean, _at), lean)
	if before < 0.5 and _phase >= 0.5:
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
		var i := _pile.find(food)
		var piece: Food = _cuts().part(food, n, _at)
		if piece and _seat.size() == _pile.size():               # two pieces now, and both stay in the pile
			var frame := Transform3D(Basis(Vector3.UP, _angle), _mid)
			var out := food.global_transform * food.heart() - piece.global_transform * piece.heart()
			food.global_position += n * signf(out.dot(n)) * 0.0007
			piece.global_position -= n * signf(out.dot(n)) * 0.0007
			_seat[i] = frame.affine_inverse() * food.global_transform
			_pile.append(piece)
			_seat.append(frame.affine_inverse() * piece.global_transform)
			piece.keep_still()
	if little:
		_mincer().chop(little, n, _at)
	_seen_to = _seen_to and prey.is_empty()
	if prey:
		_cutting += 1
		_cuts().last = Time.get_ticks_msec()
		_cuts().made += 1
		_sound(prey[0], prey.size())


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
	var long := _long_edge()
	var nod := asin(clampf(up * 0.55 / (long * 0.62), 0.0, 0.5))
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], 0.62)
	return Transform3D(b, Vector3(_at.x, _high, _at.z) - b * c)


func end(_moved: float, _seconds: float) -> void:
	_pressed = false
	_seen_to = false
	_give_way(1.0, 0.006)                                       # what is left of the way, if it is only a little
	for food in _pile:
		if is_instance_valid(food):
			food.steady = Vector3.INF
