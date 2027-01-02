extends "res://input/jobs/fetch.gd"
## A big gulp out of a pot: an empty bowl, a jug or the bucket goes right into the soup with one click and comes up full.
## The hanging pot can't be lifted, so this is also how it is emptied.
## The soup boils: it goes in over its far edge and stays tipped until it is full, so that your glove is always above the soup.

const GLOVE := 0.050             # so far over the soup the middle of the hand stays, metres

var _pot: Item


func title() -> String:
	return "dip out"


func fits(held: Item, hit: Dictionary) -> Item:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	var it: Item = hit.collider as Item if hit else null
	var v: Item = null
	if it:
		v = it if it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if _busy and held and (v == _pot or it == held) and is_instance_valid(_pot):
		return held
	_busy = false
	if held == null or l == null or v == null or v == held or held.kind == "ladle" or not Hollow.of(held) or not _as_good_as_empty(l, held) or not l.wet(v) or not l.tops.has(v.id) or _no_way(held):
		return null
	_least = _lean(held, v, l.tops[v.id].high)
	if _least < 0.0:
		return null
	_pot = v
	return v


## the hanging pot has nothing round it but its own wall, and in there it has to go; round the pots on the counter stands a stove
func knows_its_way() -> bool:
	return _busy and is_instance_valid(_pot) and _pot.card.has("hangs")


## a last drop in it doesn't matter
func _as_good_as_empty(l: Liquids, it: Item) -> bool:
	return it.cargo.is_empty() and l.brews.has(it.id) and l.brews[it.id].amount() < Hollow.of(it).room * 0.06 and l.brews[it.id].pieces() == 0 and l.bits.of_things(it.id).is_empty()


## Not everything can: a pan's handle would have to go through the side of the pot, and the fist round a glass right into the boiling soup. And a flat plate
## brings up nothing
static func _no_way(it: Item) -> bool:
	if Plates.is_one(it):
		return true
	var brim := Hollow.of(it).brim.x
	return Grips.handle(it.card, Vector3(0, 0.05, 0)).has("cup") \
			or it.card.grips.any(func(g: Dictionary) -> bool: return g.has("bar") and not g.has("mug") and maxf(Vector2(g.bar.x, g.bar.z).length(), Vector2(g.to.x, g.to.z).length()) > brim + 0.10)


## How far it has to lean to get its lip under the soup, radians. -1: it is too big for this pot, or there is too little in it
func _lean(it: Item, pot: Item, high: float) -> float:
	var h := Hollow.of(it)
	var p := Hollow.of(pot)
	if h == null or p == null:
		return -1.0
	var level := high - pot.global_position.y
	var deep := level - p.bottom - 0.006
	var wide := INF
	for w: Array in p.wall:
		if float(w[1]) >= level - 0.02:
			wide = minf(wide, float(w[0]))
	if it.wide() > wide + 0.05 and it.round_part() > wide - 0.02:
		return -1.0
	for i in 30:
		var t := i * 0.05
		var c := cos(t)
		var s := sin(t)
		var low := 0.0
		var left := 0.0
		var right := 0.0
		for w: Array in h.wall:
			var y := 0.0 if w == h.wall[0] else float(w[1])
			var r := float(w[0]) + 0.010
			low = minf(low, y * c - r * s)
			left = maxf(left, r * c - y * s)
			right = maxf(right, r * c + y * s)
		if h.brim.y * c - h.brim.x * s - low + DEEP < deep and left + right < 2.0 * wide - 0.02:
			return t
	return -1.0


## how far it has to lean at least for the hand on it to stay out of the soup while its lip is under, radians
func _dry(it: Item) -> float:
	var h := Hollow.of(it)
	var to := (f._turned(_at, true).inverse() * f.cook.facing() * _way()).normalized()
	var hand := f.hand().use.origin - to * h.brim.x - Vector3.UP * h.brim.y      # seen from its lip
	for i in 27:
		var t := i * 0.05
		if hand.y * cos(t) - hand.dot(to) * sin(t) - DEEP - 0.012 > GLOVE:
			return t
	return 0.0                                               # held where no tipping helps


func begin(_on: Item, _where: Vector3) -> void:
	if _busy:
		return
	var l: Liquids = f.cook.kitchen.get_node("Liquids")
	var h := Hollow.of(f.hand().held)
	_least = maxf(_least, _dry(f.hand().held))
	_steep = clampf(_least + 0.25, 0.75, 1.45)
	_over = f.cook.kitchen.rim_of(_pot) - l.tops[_pot.id].high + 0.05
	_at = _pot.global_position
	if _pot.card.has("hangs"):                               # clear of its chain, on your side
		_at += f.cook.facing() * Vector3(0.02, 0, clampf(0.21 - h.brim.x, 0.02, 0.10))
	_room = clampf(Hollow.of(_pot).brim.x - h.brim.x - 0.11, 0.0, 0.05)
	_off = Vector2.ZERO
	_shown = Vector2.ZERO
	_t = 0.0
	_tip = 0.30
	_done = 0.0
	_busy = true


func work_at() -> Vector3:
	return _at


func _pose(dt: float) -> Transform3D:
	var l: Liquids = f.cook.kitchen.get_node("Liquids")
	if is_instance_valid(_pot) and l.tops.has(_pot.id) and l.tops[_pot.id].visible:
		_at.y = l.tops[_pot.id].high                         # it sinks while this one fills
		var lean := _lean(f.hand().held, _pot, _at.y)
		if _done == 0.0 and lean >= 0.0:
			lean = maxf(lean, _dry(f.hand().held))
			_least = lean
			_steep = maxf(_steep, minf(lean + 0.1, 1.45))
	var t := super(dt)
	t.origin.y += maxf(0.0, _at.y + GLOVE * 0.8 - (t * f.hand().use.origin).y) * smoothstep(0.0, 0.1, _done)      # it comes upright only as fast as it comes up
	return t


## or it got nothing more for a while: the pot is empty
func _full(b: Brew, h: Hollow) -> float:
	if _t > 3.6 or is_instance_valid(_pot) and not f.cook.kitchen.get_node("Liquids").wet(_pot):
		return 1.0
	return clampf(b.amount() / (h.room * h.fit * 0.93), 0.0, 1.0)


func _way() -> Vector3:
	return Vector3(0, 0, 1) if f.hand().held.card.has("two") else super()
