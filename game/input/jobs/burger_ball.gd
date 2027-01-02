extends HandJob
## An empty hand over mince that is ready, in the bowl beside the burgers' iron: a click takes a handful of it, rolled to a ball. Keep pressing, and
## the hand takes more and more, for a bigger one. By its rim one takes the bowl, as every bowl.

const MORE := 0.55               # seconds from one reach to the next
const STAYS := 0.34              # so long it may still be a click

var _b: Basin
var _ball: Patty
var _t := 0.0
var _next := 0.0
var _own := false                # the hand has hold of it


func _burgers() -> Burgers:
	return f.cook.kitchen.get_node_or_null("Burger") as Burgers


func title() -> String:
	return "handful"


func motion() -> String:
	return "click"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or _burgers() == null:
		return null
	if f.working():
		return _b
	if hit.is_empty() or not hit.collider is Basin:
		return null
	var b: Basin = hit.collider
	if not b.card.get("ready", false) or b.holders or not b.over(hit.position) or b.mix.grams() < 35.0:
		return null
	_b = b
	return b


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_next = STAYS
	_ball = _burgers().take_ball(_b, at) as Patty
	_own = false


func lost() -> bool:
	return not is_instance_valid(_b) or not is_instance_valid(_ball) or not _ball.holders.is_empty()


func work_at() -> Vector3:
	return _b.global_position + Vector3.UP * 0.05 if is_instance_valid(_b) else f.hand().aim.origin


func near() -> float:
	return 0.46


func pace() -> float:
	return 0.14


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "reach"
	h.reach_to = _ball
	h.near = smoothstep(0.05, 0.25, _t)
	h.squeeze = h.near
	if not _own or _t > _next:
		_own = true
		f._choose_grip(h, _ball)
	if _t > _next:
		_next = _t + MORE
		if _burgers().grows(_ball) and _b.mix.grams() > 1.0:
			_burgers().more(_ball, _b)
			Sfx.buzz(14)
	_burgers().waits(_ball)
	var deep := sin(clampf((_next - _t) / MORE, 0.0, 1.0) * PI) if _t > STAYS else 0.0
	return (_ball.global_transform * h.grip).translated(Vector3.DOWN * 0.012 * deep)


func end(_m: float, _s: float) -> void:
	f.hand().push = 0.0


func grabs() -> Item:
	return _ball if is_instance_valid(_ball) and _ball.holders.is_empty() else null
