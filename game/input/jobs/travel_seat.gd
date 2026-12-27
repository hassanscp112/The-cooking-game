extends HandJob
## Press on the cart and you sit on it, also while it rolls. A step or a jump, and you are off again. See travel/travel.gd

var _seat := -1
var _t := 0.0


func title() -> String:
	return "sit"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func glass() -> String:
	return "look"


func fits_place(held: Item, hit: Dictionary) -> bool:
	_seat = -1
	var t := _travel()
	if t == null:
		no_place = not Travel.on
		return false
	if hit.is_empty() or hit.collider != t.cart.solid or held and held.card.has("two") or f.cook.air > 0.02 or f.cook._sits > 0.0:
		return false
	if f.cook.sits.is_valid() and not t._mine(f.cook):
		return false
	if Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > Travel.REACH:
		return false
	_seat = t.seat_near(hit.position, f.cook.peer)
	return _seat >= 0 and t.seats.get(f.cook.peer, -1) != _seat


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	if _seat >= 0:
		if _travel().seats.has(f.cook.peer):
			_travel().act("hop", [])
		_travel().act("sit", [_seat])
		f.done["sit"] = true


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	return f.cook.global_frame() * f._r.x if h.held else f.cook.rest_place(h.number)


## round to where it goes
func work_at() -> Vector3:
	var t := _travel()
	if t == null or not t.seats.has(f.cook.peer):
		return f.cook.head - f.cook.gaze().z * 0.5
	return t.cart.spot("Seat_%d" % (t.seats[f.cook.peer] + 1)) * Vector3(0, Cook.SITS - 0.35, -2.5)


func busy() -> bool:
	return _travel() != null and _travel().seats.has(f.cook.peer) and _t < 0.75
