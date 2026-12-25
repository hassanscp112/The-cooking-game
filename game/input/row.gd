class_name GlassRow
extends RefCounted
## Small vessels that stand together, in a ring or in a row: a motion that goes over one of them goes on to the next by moving
## sideways, without letting go. A big pot stands alone.

const NEXT := 0.19               # glasses so near each other belong together
const ROUND := 0.06              # only small openings are taken in a row

var on: Item                     # the one it is over now
var _all: Array[Item] = []       # in the order in which the hand goes over them
var _loop := false               # and from the last one on to the first
var _along := 0.0                # where on that way, 1 is the next glass
var _sign := 1.0
var _shown := Vector2.ZERO


func _init(first: Item, but: Item, cook: Cook) -> void:
	on = first
	_all = [first]
	if Hollow.of(first) == null or Hollow.of(first).brim.x > ROUND or first.holders:      # in a hand it is alone
		return
	var i := 0
	while i < _all.size():
		for o in cook.kitchen.items:
			if not o in _all and o != but and o.kind == first.kind and o.is_vessel() and o.holders.is_empty() and o.global_position.distance_to(_all[i].global_position) < NEXT:
				_all.append(o)
		i += 1
	if _all.size() < 2:
		return
	var mid := Vector3.ZERO
	for o in _all:
		mid += o.global_position / _all.size()
	var right := cook.facing().x
	var flat := 0.0                                          # how far they are from all standing in one line
	var far := 0.0
	for o in _all:
		far = maxf(far, (o.global_position - mid).length())
	for a in _all:
		for b in _all:
			flat = maxf(flat, (a.global_position - mid).cross(b.global_position - mid).length() / maxf(far * far, 0.0001))
	if _all.size() > 2 and flat > 0.5:
		_all.sort_custom(func(a: Item, b: Item) -> bool: return _angle(a, mid) < _angle(b, mid))
		_loop = _all.size() > 3
	else:
		_all.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
	# to the right with the hand is to the right on the table, at least at first
	var k := _all.find(on)
	_sign = 1.0 if (spot(k + 1) - spot(k)).dot(right) >= (spot(k - 1) - spot(k)).dot(right) else -1.0
	_along = k
	_shown = Vector2(k, 0.0)


static func _angle(a: Item, mid: Vector3) -> float:
	return atan2(a.global_position.z - mid.z, a.global_position.x - mid.x)


## the middle of the rim of number `k`
func spot(k: int) -> Vector3:
	var o := _all[posmod(k, _all.size())] if _loop else _all[clampi(k, 0, _all.size() - 1)]
	return o.global_position + Vector3.UP * (float(o.card.solid[0].wall[-1][1]) if o.card.solid[0].has("wall") else 0.0) if is_instance_valid(o) else on.global_position


## `aside`: how far the player moved, 1 = the height of the picture. Gives back the place over which to be
func frame(aside: float, dt: float) -> Vector3:
	_along += aside * _sign * 6.0
	if not _loop:
		_along = clampf(_along, 0.0, _all.size() - 1.0)
	if absf(aside) < 0.002:                                  # left alone it stays with the nearest one
		_along = move_toward(_along, roundf(_along), dt * 2.2)
	# it stays over a glass until the hand has really gone on, and then it goes quickly
	var k := floorf(_along)
	_shown = Glide.ease_to(_shown.x, _shown.y, k + smoothstep(0.38, 0.62, _along - k), 0.22, dt)
	var a := floori(_shown.x)
	var near := posmod(roundi(_shown.x), _all.size()) if _loop else clampi(roundi(_shown.x), 0, _all.size() - 1)
	if is_instance_valid(_all[near]):
		on = _all[near]
	return spot(a).lerp(spot(a + 1), _shown.x - a)


## on its way from one to the next?
func between() -> bool:
	return absf(_shown.x - roundf(_shown.x)) > 0.12


func alone() -> bool:
	return _all.size() < 2


## pointing beside the glass, on its tray: the nearest one is meant
static func nearest(k: Kitchen, place: Vector3, but: Item, far := 0.075) -> Item:
	var out: Item = null
	for o in k.items:
		if o != but and o.is_vessel() and Hollow.of(o):
			var d := Vector2(o.global_position.x - place.x, o.global_position.z - place.z).length()
			if d < far:
				far = d
				out = o
	return out
