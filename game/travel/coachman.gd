class_name Coachman
extends RefCounted
## What the driver's keys do to the horses: they walk a line, and this one draws it, a little ahead of them (travel/way.gd). It bends no sharper than horses and
## a cart can, less the faster they go. Horses have eyes: what stands in their way they go round by themselves, as near to where you want to go as they can.
## Where there is no way round they stop before it. Nothing here goes on without a key.
##
## In numbers: `p`, `h`, `k` are the end of the line, where it looks, and how sharp it bends (one through the radius, more than 0 to the right).

const LEAD := 1.0                # so far before the middle of the horses the line is ready
const SHARP := 1.0 / 3.9         # no bend is sharper than this,
const TWO := 1.0 / 5.8           # and none than this with two carts
const ASIDE := 4.2               # metres a second squared to the side, at most: at speed the bends get wide
const QUICK := 0.75              # how soon it bends more or less, every second
const LOW := 0.80                # half of what they need between walls and rails that are lower than the roof,
const TALL := 1.08               # and between trees and houses: so far the straw reaches
const BRAKES := 3.0              # metres a second squared, before something
const SHIES := 11.0              # and that hard they stop at worst: when they thought there was a way round, and there is none
const SEES := 4.6                # so far at least they look when they only go ahead: nearer than that there is no more going round a thing
const TRIES := [0.04, 0.09, 0.15, 0.21, 0.27, 0.34]      # so much sharper or wider it tries: round a tree, but not off to somewhere else. Then it rather goes slower
const CROOKED := 0.42            # the land may be so much higher on one side than on the other, for every metre
const STEEP := 0.50              # and rise so much
const BANK := 1.0                # and so high is the bank of a brook at most: that they go down and up again

var way: TravelWay
var p := Vector2.ZERO
var h := 0.0
var k := 0.0
var l := 0.0                     # how many metres the way has at its end
var free := INF                  # so far there is nothing in the way
var avoids := false              # it goes round something right now
var wide := 0.0                  # so much more room they need: two horses side by side
var sharp := SHARP               # and with a second cart behind they go round in wider bends: it comes so near to the first one otherwise that its straw is in the shelf there
var others: Array[Vector3] = []  # what stands around and isn't of the land: x, z, radius,
var tables: Array[Table] = []    # and the tables


## The horses' middle is here: the line goes on from there, and what was drawn beyond it is forgotten. True: something was
func take(on: TravelWay, s: float) -> bool:
	if on == way and absf(s + LEAD - l) < 0.002:
		return false
	var was := on.long
	way = on
	l = s + LEAD
	if l > way.long:                                          # it was never as long as this: straight on
		while way.long < l:
			way.line.append(way.line[-1] * 2.0 - way.line[-2])
	p = way.at(l)
	h = (way.at(l) - way.at(l - 0.3)).angle()
	k = clampf(way.bend(l - 0.6), -sharp, sharp)
	way.cut(l)
	return was > l + 1.0


## how sharp it may bend at this speed
func sharpest(v: float) -> float:
	return minf(sharp, ASIDE / maxf(v * v, 0.01))


## `want`: where the driver steers, -1 left, 1 right. Gives back how fast they may go
func steer(want: float, v: float, dt: float) -> float:
	var most := sharpest(v)
	var to := want * most
	var far := clampf(v * v / (2.0 * BRAKES) + 1.6, 2.4 if want else SEES, 11.0)
	free = _reach(to, far)
	avoids = false
	if free < far:
		var best := free
		var cost := (far - free) * 1.0
		var hold_ := lerpf(4.0, 14.0 * pow(sharp / SHARP, 2.0), clampf((absf(v) - 0.6) / 2.0, 0.0, 1.0))      # at a walk they rather go along a wall than stand before it. And who bends wider has to begin earlier
		for e: float in TRIES:
			for side: float in [1.0, -1.0]:
				var t := clampf(to + e * side, -sharp, sharp)
				var r := _reach(t, far)
				var c := (far - r) * 1.0 + absf(t - want * most) * hold_
				if c < cost - 0.01:
					cost = c
					best = r
					to = t
					avoids = true
			if best >= far:                                       # near enough to where one wants to go, and nothing in the way
				break
		free = best
		most = maxf(most, absf(to))
	k = move_toward(k, clampf(to, -most, most), QUICK * (1.0 + 1.5 * float(avoids)) * dt)
	return sqrt(2.0 * BRAKES * maxf(0.0, free - 0.25)) if free < far else INF


## the line grows by so much
func grow(ds: float) -> void:
	while ds > 0.00001:
		var part := minf(minf(ds, 0.05), way.long + TravelWay.STEP - l)
		h += k * part
		p += Vector2.from_angle(h) * part
		l += part
		ds -= part
		if l > way.long + TravelWay.STEP - 0.00002:
			way.line.append(p)


## how far one gets with this bend before something is in the way
func _reach(to: float, far: float) -> float:
	var q := p
	var a := h
	var b := k
	var s := 0.0
	var high := Clearing.high(q)
	var was := room(q)
	var stuck := was                                          # already too near to something: then only nearer is wrong
	while s < far:
		b = move_toward(b, to, 0.16)
		a += b * 0.5
		q += Vector2.from_angle(a) * 0.5
		s += 0.5
		var r := room(q)
		if r < 0.0 and r < stuck - 0.02:
			return s - 0.5 + 0.5 * maxf(0.0, was) / (maxf(0.0, was) - r)
		was = r
		stuck = minf(r, 0.0) if stuck < 0.0 else 0.0
		var up := Clearing.high(q)
		if absf(up - high) > STEEP * 0.5 and not _only_a_bank(q, a, up, high):
			return s - 0.5
		high = up
		var side := Vector2.from_angle(a).orthogonal() * 0.75
		var tips := absf(Clearing.high(q + side) - Clearing.high(q - side))
		if tips > CROOKED * 1.5 and (tips > 0.85 or not _only_a_bank(q, a + PI * 0.5, up, up)):
			return s - 0.5
	return far


## The bank of a brook: steep, but not for long, and nowhere deeper than a horse walks through. What goes on being steep is a wall
static func _only_a_bank(q: Vector2, a: float, up: float, was: float) -> bool:
	var way_ := Vector2.from_angle(a)
	return absf(up - was) < 0.5 and range(1, 6).all(func(i: int) -> bool: return absf(Clearing.high(q + way_ * i * 0.5) - was) < BANK) \
		and range(1, 6).all(func(i: int) -> bool: return absf(Clearing.high(q - way_ * i * 0.5) - was) < BANK)


## So much more room there is here than horses and carts need, less than 0: too little
func room(q: Vector2) -> float:
	var r := land(q)
	for o in others:
		r = minf(r, q.distance_to(Vector2(o.x, o.y)) - o.z - LOW)
	for t in tables:
		r = minf(r, t.gap(q) - LOW)
	return r - wide


## the same with nothing but the land and what grows and is built on it
static func land(q: Vector2) -> float:
	if _solid.is_empty():
		_survey()
	var there := VillageLand.has(q)
	var r := minf(minf(Clearing.room_at(q), VillageLand.cart_room(q)) - LOW, eaves(q) if there else INF)
	var past := VillageLand.ahead(q)
	if absf(past) < 2.2:                                      # in the gate each of the two lands ends for its own table
		var beside := absf((q - VillageLand._gate).cross(VillageLand._out))
		if beside < 1.72:
			r = maxf(r, 1.72 - beside - LOW)
	for t: Array in _solid.get(Vector2i((q / CELL).floor()), []):
		r = minf(r, q.distance_to(t[0] if t[1] == null else Geometry2D.get_closest_point_to_segment(q, t[0], t[1])) - t[2])
	return r


const EAVES := "res://assets/travel/eaves.json"      # what hangs over the ways of the village so low that the carts' roofs touch it: measured by tests/eaves.gd
const LOWEST := 1.2
static var _table := {}
static var _eaves := PackedByteArray()


## so much more room there is here than they need between eaves, signs and washing lines
static func eaves(q: Vector2) -> float:
	if _eaves.is_empty():
		_table = (load(EAVES) as JSON).data if ResourceLoader.exists(EAVES) else {}
		_eaves = Marshalls.base64_to_raw(_table.d) if _table else PackedByteArray([255])
	if _eaves.size() < 2:
		return INF
	var u: float = (q.x - _table.x) / _table.cell
	var w: float = (q.y - _table.z) / _table.cell
	if u < 0.0 or w < 0.0 or u >= _table.wide - 1.0 or w >= _table.long - 1.0:
		return INF
	var i := int(w) * int(_table.wide) + int(u)
	var j := i + int(_table.wide)
	var r := lerpf(lerpf(_eaves[i], _eaves[i + 1], u - int(u)), lerpf(_eaves[j], _eaves[j + 1], u - int(u)), w - int(w)) * 0.01 - LOWEST
	return r if r < 1.3 else INF


const CELL := 4.0
static var _solid := {}          # squares of the land: [from, to or null, so far away one has to stay] of everything that touches them


static func _survey() -> void:
	var c := Clearing.camp()
	_file(Vector2(Clearing.FIRE.x, Clearing.FIRE.z), null, c.ring + LOW)
	_file(Vector2(Clearing.CAMP.x, Clearing.CAMP.z), null, Tripod.FOOT + LOW)      # the travelers' tripod always stands
	for t: Array in c.circles:
		_file(Vector2(t[0], t[1]), null, float(t[2]) + (LOW if t.size() > 3 and t[3] - Clearing.high(Vector2(t[0], t[1])) < 1.3 else TALL))
	for b: Dictionary in c.bars:
		_bar(b)
	VillageLand.info()
	var seen := {}
	for square: Array in VillageLand._near.values():
		for t: Variant in square:
			if t is Vector4 and not seen.has(t):
				seen[t] = true
				_file(Vector2(t.x, t.y), null, t.z + (LOW if t.w - Clearing.high(Vector2(t.x, t.y)) < 1.3 else TALL))
			elif t is Dictionary and not seen.has([t.a, t.b]):
				seen[[t.a, t.b]] = true
				_bar(t, true)


## `corners`: a trough, a bench, a box in the village has some, further out than the round end it is told with, and round such a thing they bend sharply
static func _bar(b: Dictionary, corners := false) -> void:
	var from := Vector2(b.a[0], b.a[2])
	var to := Vector2(b.b[0], b.b[2])
	var high := (float(b.a[1]) + float(b.b[1])) * 0.5 + float(b.r) - Clearing.high((from + to) * 0.5)
	var short := corners and high < 1.3 and from.distance_to(to) < 3.0
	var on := from.direction_to(to) * float(b.r) * 0.6 if short else Vector2.ZERO
	_file(from - on, to + on, float(b.r) + (0.15 if short else 0.0) + (LOW if high < 1.3 else TALL))


static func _file(from: Vector2, to: Variant, away: float) -> void:
	var box := Rect2(from, Vector2.ZERO)
	if to != null:
		box = box.expand(to)
	box = box.grow(away + 0.6)
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			(_solid.get_or_add(Vector2i(x, y), []) as Array).append([from, to, away])
