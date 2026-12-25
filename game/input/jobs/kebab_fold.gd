extends HandJob
## Folding a bread shut: an empty hand on an open bread with food on it, hold and push away from you. Both hands take the near and the far
## edge, bring them over the food and press them down. A click takes the bread as it is, with all that lies on it.

const GOES := 0.18
const MOUSE := 2.6               # closed all round after so much of the picture's height

var _on: Item
var _t := 0.0
var _from := 0.0
var _now := 0.0
var _want := 0.0
var _started := false
var _click := false
var _done := true
var _held := true


func title() -> String:
	return "fold"


func motion() -> String:
	return "up"


func _wraps() -> Wraps:
	return (f.cook.kitchen.get_node("Manqal") as Manqal).wraps


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not f.cook.kitchen.has_node("Manqal"):
		return null
	var o := hit.collider as Item
	if o and o.inside and Wraps.is_bread(o.inside):
		o = o.inside
	if not Wraps.is_bread(o) or not o.holders.is_empty() or o.inside or _wraps().folded(o):
		return null
	return o if _wraps().has_food(o) or o == hit.collider and _wraps().riders(o) else null


func begin(on: Item, _p: Vector3) -> void:
	_on = on
	_t = 0.0
	_from = _wraps().shut_of(on)
	_now = _from
	_want = _from
	_started = false
	_click = false
	_done = false
	_held = true


## where an edge of the bread is when it is this far shut, seen from the bread. side: 1 or -1 along its X
func _edge(side: float, shut: float) -> Vector3:
	var s: Vector2 = _wraps().shuts[_on.id].size if _wraps().shuts.has(_on.id) else Vector2(0.05, 0.022)
	var half: float = 0.125
	var r := s.y * 0.5 + 0.004
	var p := Vector2.ZERO
	for i in 20:
		var a := clampf((half * i / 20.0 - s.x * 0.5) / r, 0.0, PI) * shut
		p += Vector2(cos(a), sin(a)) * half / 20.0
	return Vector3(p.x * side, p.y, 0)


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_on):
		_done = true
		return f.hand().aim
	_t += dt
	_want = clampf(_want + (absf(drag.y) + absf(drag.x) * 0.6) * MOUSE, _from, 1.0)
	if _want > _from + 0.10 and not _started:
		_started = true
		_wraps().gather(_on)
		_wraps().busy(_on, true)
		Sfx.play("soft", _on.global_position, 0.5, 0.9)
	if _started and not _held:
		_want = minf(1.0, _want + dt * 3.0)
	if _started and _t > GOES:
		_now = move_toward(_now, _want, dt * 3.5)
		_wraps().shut_to(_on, minf(_now, 0.995), 0.05)
		if _now >= 1.0:
			_wraps().shut_to(_on, 1.0, 0.06)
			_wraps().busy(_on, false)
			Sfx.play("soft", _on.global_position, 0.6, 0.8)
			Sfx.buzz(14)
			_done = true
	return _hand(1.0)


## a hand at one of the edges, its fingers under it at first, on top when it is closed
func _hand(side: float) -> Transform3D:
	var t := _on.global_transform
	var right := t.basis.x.dot(f.cook.facing() * Vector3(1, 0, 0.6))          # which edge is at your right
	var s := side * (1.0 if right >= 0.0 else -1.0)
	var p := t * (_edge(s, _now) + Vector3(0, 0, 0.0))
	var arm := (f.cook.facing() * Vector3(0.30 * side, 0.55, 0.80)).normalized()
	var inward := -(t.basis.x * s)
	var y := (Vector3.UP * (0.35 + _now) - inward * (1.0 - _now) * 0.8).normalized()
	y = (y - arm * y.dot(arm)).normalized()
	var b := Basis(y.cross(arm), y, arm)
	return Transform3D(b, p + b * Vector3(0, 0.012, 0.075))


func left(_dt: float) -> Variant:
	if _done or not is_instance_valid(_on):
		return null
	var o := f.other()
	o.mood = "steady"
	o.reach_to = null
	return [_hand(-1.0), maxf(GOES - _t, 0.05)]


func pace() -> float:
	return 0.10


func work_at() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else f.hand().aim.origin


func near() -> float:
	return 0.50


func end(moved: float, seconds: float) -> void:
	_held = false
	if not _started:
		_click = moved < 0.05 and seconds < 0.4
		_done = true


func busy() -> bool:
	return not _done


func grabs() -> Item:
	return _on if _click and is_instance_valid(_on) else null
