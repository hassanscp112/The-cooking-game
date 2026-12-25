extends HandJob
## A station: hold the button on its side for a moment, and both hands lift it with all that is on it. Then you walk about with it, the wheel or a second
## finger turns it, and a press sets it down where the line on the ground is pale. See moves/. The last one in the list on purpose: whatever else
## there is to do at a station comes first.

const HOLD := 0.45               # seconds until it comes up. A click on a table never moves it

var _station := ""
var _haul: Haul
var _t := 0.0
var _at := Vector3.ZERO
var _over := true
var _from := Transform3D()


func title() -> String:
	return "put" if f.hand().held is Haul else "lift"


func motion() -> String:
	return ""


func either() -> bool:
	return f.hand().held is Haul


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held is Haul:
		_haul = held
		return true
	if held or f.second() or hit.is_empty() or not hit.collider is StaticBody3D or not f._near(hit.position):
		return false
	var m := Moves.at(f.cook.kitchen)
	if m == null:
		return false
	var p: Vector3 = hit.position
	_station = m.which(Vector2(p.x, p.z))
	if _station == "" or f._friend(FlatHands.ARM):
		return false
	var t := f.cook.kitchen.table_at(Vector2(p.x, p.z))
	if t.spot and t.gap(Vector2(p.x, p.z)) == 0.0 and p.y > t.top - 0.02:      # on top of it is where one works
		return false
	return m.haul(_station).holders.is_empty()


func glass() -> String:
	return "look"


func lights() -> bool:
	return false


func hover(_dt: float) -> Variant:
	if f.hand().held is Haul:
		_haul = f.hand().held
		_haul.spin += f.turn
		return _haul.global_transform
	return null


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_at = at
	_over = false
	if f.hand().held is Haul:
		_haul = f.hand().held
		if _haul.fits != "":
			_over = true
			if _haul._mark:
				_haul._mark.no()
			Sfx.play("wood_knock", _haul.global_position + Vector3.UP * 0.5, 0.35, 1.3)
	else:
		_haul = Moves.at(f.cook.kitchen).haul(_station)


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 1.35


func pace() -> float:
	return 0.0 if f.hand().held is Haul else 0.22


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if h.held is Haul:
		if not _over:
			_haul.letting = minf(1.0, _t / 0.16)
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
	_haul.ready_for(c)
	Moves.at(c.kitchen).lift(_station)
	for o in c.hands:
		o.grip = _haul.grip_of(c, o.side)
		o.aim = _haul.global_transform * o.grip
		c.kitchen.grab(o, _haul, o.grip)
	return _haul.global_transform


func busy() -> bool:
	return not _over and f.hand().held is Haul
