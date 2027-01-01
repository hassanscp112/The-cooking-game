class_name VrTray
extends RefCounted
## A tray in one of your hands while the other one works on it: what you let go of over it lies down there and rides along, and so does what falls onto it.
## Hassan: "i want the tray to be held in the left hand and i can use my right hand to put the ingredients / i just want to put stuff one by one".
## In VR either hand may have it, by a handle or an edge, or both. Tilted, it loses what is on it, like a real one.

const OVER := 0.12               # metres above its wood: from here letting go still means laying it there
const ON := 0.012                # so near to what it falls on it has arrived
const SLOW := 0.5                # metres a second: no faster than this against the tray it stays, wherever it touched it


## the tray that this hand carries alone and level, or null
static func of(o: VrHands.One) -> Item:
	var it := o.hand.held
	return it if it and it.card.has("left") and it.holders.size() == 1 and Heap.takes(it) else null


## Not for a pot, and not for what is much longer than the tray. A knife may stick out over the edge
static func _fits(it: Item) -> bool:
	return not (it.card.has("two") or it.card.has("tray") or it.card.has("hangs") or it is Dough or it is Animal or it is Haul) and it.wide() < 0.24 \
		and not (it.card.solid[0].has("wall") and it.round_part() > 0.16)


## does it hang over this tray, not too high to be laid down there?
static func under(tray: Item, it: Item) -> bool:
	if not _fits(it):
		return false
	var box := _box(tray, it)
	return _within(tray, box) and box.position.y < tray.card.tray.y + _high(tray, box) + OVER and box.end.y > 0.0


## out of the hand and onto it: with a handful each piece for itself, with a bowl all that is in it
static func lay(heap: Heap, tray: Item, h: Hand) -> void:
	var it := h.held
	var with: Array[Item] = []
	if it.piled:
		for c in it.cargo.duplicate():
			_down(heap, tray, c)
	else:
		with = it.cargo.filter(func(c: Item) -> bool: return not c.afloat)
	it.kitchen.release(h)
	_down(heap, tray, it, with)


## what has just fallen onto it stays there. `pace`: how fast the tray itself goes
static func catch_loose(heap: Heap, tray: Item, pace: Vector3) -> void:
	for it in tray.kitchen.items:
		if it.freeze or it.inside or it.holders or it.collision_layer != Item.LAYER or not it.mine() or it.global_position.distance_squared_to(tray.global_position) > 0.16:
			continue
		if not _fits(it):
			continue
		var box := _box(tray, it)
		if not _within(tray, box) or box.end.y < 0.0:
			continue
		var gap: float = box.position.y - tray.card.tray.y - _high(tray, box)
		if gap < ON or gap < 0.05 and (it.linear_velocity - pace).length() < SLOW:
			_down(heap, tray, it)


static func _down(heap: Heap, tray: Item, it: Item, with: Array[Item] = []) -> void:
	var middle := tray.global_transform * _box(tray, it).get_center()
	heap.lay(tray, it, Heap.seat_on(tray, it, tray.global_basis.inverse() * _flat(it), middle), with, 0.0)


## turned the short way until it lies on its flat side, or stands if it can hold something
static func _flat(it: Item) -> Basis:
	if it is Food:
		return Heap._flat_down(it)
	var axis := Vector3.UP
	if not it.card.solid[0].has("wall"):
		var s := Heap._box(it, Transform3D()).size
		axis = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][s.min_axis_index()]
	var up := (it.global_basis * axis).normalized()
	up = -up if up.y < 0.0 else up
	return (Basis(Quaternion(up, Vector3.UP)) * it.global_basis).orthonormalized()


static func _box(tray: Item, it: Item) -> AABB:
	return Heap._box(it, tray.global_transform.affine_inverse() * it.global_transform)


static func _within(tray: Item, box: AABB) -> bool:
	var c := box.get_center()
	return absf(c.x) < tray.card.tray.x and absf(c.z) < tray.card.tray.z


## how high the things on it reach right under this box, above its wood
static func _high(tray: Item, box: AABB) -> float:
	var y := 0.0
	var c := box.get_center()
	for q in tray.cargo:
		var b := Heap._box(q, q.seat)
		if b.position.x < c.x and b.end.x > c.x and b.position.z < c.z and b.end.z > c.z:
			y = maxf(y, b.end.y - tray.card.tray.y)
	return y


## the things on it, as the other hand meets them
static func shapes(tray: Item) -> Array:
	var out := []
	for q in tray.cargo:
		for s: Array in VrArm.thing(q)[1]:
			out.append([s[0], q.seat * (s[1] as Transform3D), VrSolid.THING])
	return out
