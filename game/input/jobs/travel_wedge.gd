extends HandJob
## The wooden wedge: push it away from you, and it slides under the wheel; pull it to you, and it comes out. A click does it in one shove.
## See travel/travel.gd

const LONG := 0.16               # how far you move for it, 1 = the height of the picture

var _far := 0.0                  # 0 to 1
var _down := false               # it goes under the wheel
var _over := false
var _self := false
var _t := 0.0


func title() -> String:
	return "wedge"


func motion() -> String:
	return "up" if _down else "down"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


## how far the line of sight passes from this place
static func off(hands: FlatHands, p: Vector3) -> float:
	var from := hands.cook.camera.project_ray_origin(hands.at)
	var n := hands.cook.camera.project_ray_normal(hands.at)
	return (p - from - n * maxf(0.0, (p - from).dot(n))).length()


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _travel()
	if t == null:
		no_place = not Travel.on
		return false
	if held or f.cook.sits.is_valid() or not t._may_wedge(f.cook.peer, not t.wedged) or t.wedged and t.standing == 1:
		return false
	var p := t._wedge_node.global_position
	if Vector2(p.x - f.cook.place.x, p.z - f.cook.place.y).length() > 1.6 or off(f, p) > 0.26:
		return false
	_down = not t.wedged
	return true


func begin(_on: Item, _at: Vector3) -> void:
	_far = 0.0
	_over = false
	_self = false
	_t = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _travel()
	if not _over:
		_far = clampf(_far + (-drag.y if _down else drag.y) / LONG, 0.0, 1.0)
		if _self:
			_far = move_toward(_far, 1.0, dt / 0.25)
		if _far >= 1.0 and _t > 0.2:
			_over = true
			_t = 0.0
			t.act("wedge", [_down])
			Sfx.buzz(25)
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.push = 0.5
	var p := t._wedge_node.global_position
	var x := t.cart.global_basis.x
	p += -x * (0.10 + 0.05 * (1.0 - _far) if _down else 0.10 - 0.05 * _far) + Vector3.UP * 0.05
	return h.clasp(p, t.cart.global_basis.z, 0.045)


func work_at() -> Vector3:
	return _travel()._wedge_node.global_position


func low() -> float:
	return 0.35


func near() -> float:
	return 0.62


func end(moved: float, _seconds: float) -> void:
	if not _over and (moved < 0.03 or _far > 0.45):
		_self = true
	f.hand().push = 0.0


func busy() -> bool:
	return _self and not _over or _over and _t < 0.30
