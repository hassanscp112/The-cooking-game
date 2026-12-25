extends HandJob
## A station: hold the button on its side for a moment, and both hands lift it with all that is on it. Then you walk about with it, the wheel or a second
## finger turns it, and a press sets it down where the line on the ground is pale. See moves/. The last one in the list on purpose: whatever else
## there is to do at a station comes first. Once it is in your hands nothing else is asked before it: station_down.gd.
## A jar on the cart's table that has something in it: a click takes that out, as always.

const HOLD := 0.45               # seconds until it comes up. A click on a table never moves it

var _station := ""
var _haul: Haul
var _t := 0.0
var _at := Vector3.ZERO
var _see := Vector3.ZERO
var _over := true
var _from := Transform3D()
var _gives: Item                 # what a click takes out of it
var _takes: Item


func title() -> String:
	return "put" if f.hand().held is Haul else "take" if _gives else "lift"


func motion() -> String:
	return "wheel" if f.hand().held is Haul else "" if _gives else "hold"


func last() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	return _gives if held == null and hit and hit.collider is Pantry.Crate and fits_place(held, hit) else null


func fits_place(held: Item, hit: Dictionary) -> bool:
	_gives = null
	if held is Haul:
		_haul = held
		return true
	if held or f.second() or hit.is_empty() or not _of_a_station(hit.collider) or not f._near(hit.position):
		return false
	var m := Moves.at(f.cook.kitchen)
	if m == null:
		return false
	var p: Vector3 = hit.position
	_gives = hit.collider.gives(p) if hit.collider is Pantry.Crate else null
	var piece := m.cart.of(hit.collider)                     # a fire, the rest or the tray on the cart's table
	if piece:
		_station = ""
		_haul = m.cart.haul(piece)
		return _haul.holders.is_empty() and not m.cart.slides(piece) and not f._friend(FlatHands.ARM)
	_haul = null
	if _gives:                                               # any part of a crate means what lies in it
		return false
	_station = m.which(Vector2(p.x, p.z), Moves.NEAR if p.y > 0.06 else 0.01)      # also the ground under it
	if _station == "" or f._friend(FlatHands.ARM):
		return false
	var t := f.cook.kitchen.table_at(Vector2(p.x, p.z))
	if t.spot and t.gap(Vector2(p.x, p.z)) == 0.0 and p.y > t.top - 0.02:      # on top of it is where one works
		return false
	return m.haul(_station).holders.is_empty()


## the side of a table, or what never leaves its place, like the big pot
func _of_a_station(what: Object) -> bool:
	return what is StaticBody3D or what is Item and what.card.has("hangs") and not what is Haul


func glass() -> String:
	return "look"


func lights() -> bool:
	return _gives != null


func hover(_dt: float) -> Variant:
	if f.hand().held is Haul:
		_haul = f.hand().held
		_haul.spin += f.turn
		if f.turn != 0.0:
			f.done["put"] = true
		return _haul.global_transform
	return null


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_at = at
	_over = false
	_takes = null
	_see = f.cook.head + f.cook.gaze() * Vector3(0, 0, -0.5)
	if f.hand().held is Haul:
		_haul = f.hand().held
		_haul.look_now()
		if _haul.fits != "":
			_over = true
			_haul.no()
		else:
			_t = -_haul.goes_down()
	elif _station:
		_haul = Moves.at(f.cook.kitchen).haul(_station)


## you stay as you are and look where you look: one lifts with straight arms
func work_at() -> Vector3:
	return _haul.global_position if f.hand().held is Shift else _see


func near() -> float:
	return Vector2(_see.x - f.cook.place.x, _see.z - f.cook.place.y).length()


func pace() -> float:
	return 0.0 if f.hand().held is Haul else 0.22


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if h.held is Haul:
		if not _over:
			_haul.letting = clampf(_t / 0.16, 0.0, 1.0)
			if _t >= 0.16:
				_over = true
				Moves.at(f.cook.kitchen).set_down(_haul)
				f._let_go_left()
				f.cook.kitchen.release(h)
				return _haul.global_transform * h.grip
		return _haul.global_transform
	var c := f.cook
	h.mood = "reach"
	if _over or _t < HOLD:
		return Grips.round_it(_at, Basis(Vector3.UP, c.yaw).x, 0.022, (c.shoulder(1.0) - _at).normalized(), 1.0)
	_over = true
	if _haul.holders:
		return h.aim
	f.done["lift"] = true
	_haul.ready_for(c)
	_haul._up()
	for o in c.hands:
		o.grip = _haul.grip_of(c, o.side)
		o.aim = _haul.global_transform * o.grip
		c.kitchen.grab(o, _haul, o.grip)
	return _haul.global_transform


func end(_moved: float, _seconds: float) -> void:
	_takes = _gives if not _over and is_instance_valid(_gives) else null


func grabs() -> Item:
	return _takes


func busy() -> bool:
	return not _over and f.hand().held is Haul
