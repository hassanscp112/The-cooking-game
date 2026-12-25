extends HandJob
## Press on a log and you sit on it, beside travelers and friends, looking into the fire. A step or a jump, and you are up again.
## What you hold stays in your hand. The file is called yum_... so that it is asked last: whoever has work to do at a log, like the saw, goes first.

const REACH := 2.7

var _place := []
var _t := 0.0


func title() -> String:
	return "sit"


func _yum() -> Yum:
	return f.cook.kitchen.get_node_or_null("Yum") as Yum


func fits_place(held: Item, hit: Dictionary) -> bool:
	_place = []
	var y := _yum()
	if y == null or hit.is_empty() or hit.collider is Item or held and held.card.has("two") or f.cook.air > 0.02 or f.cook._sits > 0.0:
		return false
	if f.cook.sits.is_valid() and not y.sits_here(f.cook):
		return false
	if Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > REACH:
		return false
	var on := y.log_at(hit.position)
	if on.is_empty():
		return false
	_place = y.room(f.cook.peer, on[0], on[1])
	if _place and y.seats.has(f.cook.peer):                     # you sit there already
		var s: Array = y.seats[f.cook.peer]
		if s[0] == _place[0] and absf(s[1] - _place[1]) < 0.4:
			_place = []
	return not _place.is_empty()


func glass() -> String:
	return "look"


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	if _place:
		_yum().act("sit", _place)
		f.done["sit"] = true


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	return f.cook.global_frame() * f._r.x if h.held else f.cook.rest_place(h.number)


## round to the fire
func work_at() -> Vector3:
	var y := _yum()
	if y == null or not y.seats.has(f.cook.peer):
		return f.cook.head - f.cook.gaze().z * 0.5
	var s := y.final_place(f.cook.peer)
	return s * Vector3(0, Cook.SITS - 0.45, -2.0)


func busy() -> bool:
	return _yum() != null and _yum().seats.has(f.cook.peer) and _t < 0.75
