class_name RollPath
extends RefCounted
## How a cart gets from where it is exactly to where it belongs when people push and pull it by hand: ahead and back, in bends as tight as its front wheels
## allow, round everything that stands there. Searched from its place outwards, a little in every picture (look()), so nothing ever stutters.
##   at     where its middle is, one after the other: x, z, and where it looks (an angle in the plane of x and z)
##   back   for each of them, whether it is pushed back to get there

const R := 2.4                   # its tightest bend
const BINS := 24                 # so many ways to look it knows,
const TURN := TAU / BINS         # and so far it turns
const STEP := R * TURN           # with every step
const GRID := 0.42
const NEAR := 0.36               # it begins so near to where the search arrives: the rest is spread over the first metres
const FINE := 5                  # so many places within a step
const SLIM := 0.40               # so much less room somebody on foot needs than a cart
const MOST := 26000              # so many it looks at before it gives up

var at := PackedVector3Array()
var back := PackedByteArray()
var far := PackedFloat32Array()  # how many metres until there
var found := false
var over := false                # it knows: found, or there is no way

var _from: Vector3               # where the cart is,
var _to: Vector3                 # and where it belongs
var _room: Callable              # q: Vector2 -> metres to spare
var man := 0.0                   # so far ahead of its middle somebody walks between the shafts, and must not be led through a table. 0: nobody
var _ends: Array                 # which points of the cart, along it, need room
var _rooms := {}
var _best := {}
var _heap: Array[Array] = []     # by cost: a row of places for every quarter of a metre
var _low := 0
var _nearest := -1
var _least := INF
var _x := PackedVector2Array()
var _h := PackedInt32Array()
var _g := PackedFloat32Array()
var _by := PackedInt32Array()
var _how := PackedInt32Array()   # turn + 1, and 3 more when back


## `ends`: [-1.4, 0, 1.4]: there it needs room
func _init(from: Vector3, to: Vector3, room: Callable, ends: Array) -> void:
	_from = from
	_to = to
	_room = room
	_ends = ends
	_put(Vector2(to.x, to.y), 0, 0.0, -1, 0)


## the pose of something that stands on the ground as x, z and an angle
static func flat(t: Transform3D) -> Vector3:
	return Vector3(t.origin.x, t.origin.z, atan2(t.basis.x.z, t.basis.x.x))


## goes on searching for so many millionths of a second. True: it is over
func look(usec: int) -> bool:
	var until := Time.get_ticks_usec() + usec
	while not over:
		for i in 24:
			if _one():
				break
		if Time.get_ticks_usec() > until:
			break
	return over


func _put(p: Vector2, h: int, g: float, by: int, how: int) -> void:
	var key := Vector3i(roundi((p.x - _to.x) / GRID), roundi((p.y - _to.y) / GRID), posmod(h, BINS))
	if _best.get(key, INF) <= g:
		return
	_best[key] = g
	_x.append(p)
	_h.append(h)
	_g.append(g)
	_by.append(by)
	_how.append(how)
	var off := absf(angle_difference(_to.z + h * TURN, _from.z))
	var row := int((g + 1.15 * maxf(p.distance_to(Vector2(_from.x, _from.y)), off * R * 0.8)) * 4.0)
	while _heap.size() <= row:
		_heap.append([])
	_heap[row].append(_x.size() - 1)
	_low = mini(_low, row)


func _one() -> bool:
	while _low < _heap.size() and _heap[_low].is_empty():
		_low += 1
	if _low >= _heap.size() or _x.size() > MOST:            # not quite there: then what came nearest, if that is near
		over = true
		found = _nearest >= 0
		if found:
			_make(_nearest)
		return true
	var n: int = _heap[_low].pop_back()
	var p := _x[n]
	var h := _h[n]
	if _best[Vector3i(roundi((p.x - _to.x) / GRID), roundi((p.y - _to.y) / GRID), posmod(h, BINS))] < _g[n] - 0.001:
		return false
	var off := p.distance_to(Vector2(_from.x, _from.y))
	var turned := absf(angle_difference(_to.z + h * TURN, _from.z))
	if off < 0.8 and turned < TURN * 1.1 and off + turned < _least:
		_least = off + turned
		_nearest = n
	if off < NEAR and turned < TURN * 0.6:
		_make(n)
		over = true
		found = true
		return true
	var was := _how[n]
	for d: float in [1.0, -1.0]:
		for turn: int in [0, -1, 1]:
			var a := _to.z + (h + turn * 0.5) * TURN
			var q := p + Vector2.from_angle(a) * d * (STEP if turn == 0 else 2.0 * R * sin(TURN * 0.5))
			if not _free(q, _to.z + (h + turn) * TURN):
				continue
			var g := _g[n] + STEP * (1.0 if d < 0.0 else 1.35)      # (searched backwards: here back means ahead later)
			if _by[n] >= 0:
				if (was >= 3) != (d < 0.0):
					g += 1.4
				elif was % 3 != turn + 1:
					g += 0.12
			_put(q, h + turn, g, n, turn + 1 + (3 if d < 0.0 else 0))
	return false


func _free(q: Vector2, a: float) -> bool:
	if q.distance_to(Vector2(_to.x, _to.y)) < 1.9 and absf(angle_difference(a, _to.z)) < TURN * 1.5:
		return true                                             # its own place: there it fits, also between narrow things
	if q.distance_to(Vector2(_from.x, _from.y)) < 0.7:
		return true
	var d := Vector2.from_angle(a)
	return _ends.all(func(e: float) -> bool: return _room_at(q + d * e) >= 0.0) and (man == 0.0 or _room_at(q + d * man) >= -SLIM)


func _room_at(q: Vector2) -> float:
	var key := Vector2i((q / 0.22).round())
	if not _rooms.has(key):
		_rooms[key] = _room.call(Vector2(key) * 0.22)
	return _rooms[key]


## from there to its place
func _make(n: int) -> void:
	var p := _x[n]
	at.append(Vector3(p.x, p.y, _to.z + _h[n] * TURN))
	back.append(0)
	while _by[n] >= 0:
		var b := _by[n]
		var d := 1.0 if _how[n] < 3 else -1.0
		var turn := _how[n] % 3 - 1
		for i in range(1, FINE + 1):                          # it came from b with this step: now the same step the other way
			var left := 1.0 - i / float(FINE)
			var a := _to.z + (_h[b] + turn * left * 0.5) * TURN
			var q := _x[b] + Vector2.from_angle(a) * d * (STEP * left if turn == 0 else 2.0 * R * sin(TURN * left * 0.5))
			at.append(Vector3(q.x, q.y, _to.z + (_h[b] + turn * left) * TURN))
			back.append(1 if d > 0.0 else 0)
		n = b
	if at.size() == 1:                                       # it is there already, but for a step
		at.append(_to)
		back.append(0)
	back[0] = back[1]
	_soften()
	var e := Vector3(_from.x - at[0].x, _from.y - at[0].y, angle_difference(at[0].z, _from.z))
	far.append(0.0)
	for i in range(1, at.size()):
		far.append(far[-1] + Vector2(at[i].x - at[i - 1].x, at[i].y - at[i - 1].y).length())
	var all := maxf(0.01, minf(2.5, far[-1]))
	for i in at.size():
		at[i] += e * (1.0 - smoothstep(0.0, all, far[i]))
	_x.clear()
	_heap.clear()
	_best.clear()
	_rooms.clear()


## no corners in its bends. Where it stops and goes the other way it stays where it is
func _soften() -> void:
	var stops := [0]
	for i in range(1, at.size()):
		if back[i] != back[i - 1] or i == at.size() - 1:
			stops.append(i - 1 if i < at.size() - 1 else i)
	for round_ in 2:
		var out := at.duplicate()
		for k in stops.size() - 1:
			for i in range(stops[k] + 1, stops[k + 1]):
				var n := mini(4, mini(i - stops[k], stops[k + 1] - i))
				var sum := Vector3.ZERO
				for m in range(i - n, i + n + 1):
					sum += at[m]
				out[i] = sum / (2 * n + 1)
		at = out


## how long it is
func long() -> float:
	return far[-1] if far else 0.0


func _index(l: float) -> int:
	return clampi(far.bsearch(l, false) - 1, 0, maxi(0, far.size() - 2))


## where it is after so many metres
func pose(l: float) -> Vector3:
	if at.size() < 2:
		return at[0] if at else _to
	var i := _index(l)
	return at[i].lerp(at[i + 1], clampf((l - far[i]) / maxf(0.0001, far[i + 1] - far[i]), 0.0, 1.0))


## -1: here it is pushed back, 1: pulled ahead
func way(l: float) -> float:
	return -1.0 if back[mini(_index(l) + 1, back.size() - 1)] else 1.0


## so far it still goes on like that, until it stops
func on(l: float) -> float:
	var i := _index(l) + 1
	while i < at.size() - 1 and back[i + 1] == back[i]:
		i += 1
	return far[i] - l


## what the friends need to know of it
func tell() -> Array:
	return [at, back]


static func told(at_: PackedVector3Array, back_: PackedByteArray) -> RollPath:
	var r := RollPath.new(Vector3.ZERO, Vector3.ZERO, Callable(), [])
	r.at = at_
	r.back = back_
	r.found = true
	r.over = true
	r.far.append(0.0)
	for i in range(1, at_.size()):
		r.far.append(r.far[-1] + Vector2(at_[i].x - at_[i - 1].x, at_[i].y - at_[i - 1].y).length())
	return r
