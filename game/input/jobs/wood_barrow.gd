extends HandJob
## The wheelbarrow. An empty hand on it: you step between its handles and take both. With it in your hands a press lets it down again,
## or, right beside a stack its wood belongs on, pours the wood out there. When a friend has it, a press on it and you sit in it.

enum { TAKE, PUSH, POUR, DOWN, SIT, NOTHING }

const EVERY := 0.075             # seconds between two pieces that roll out
const NEAR := 1.25               # a stack this near to its wheel is meant

var _b: Barrow
var _what := NOTHING
var _heap: WoodStack
var _t := 0.0
var _wait := 0.0
var _over := true


func title() -> String:
	match _what:
		TAKE:
			return "take"
		POUR:
			return "tip"
		SIT:
			return "sit"
		NOTHING:
			return ""
	return "put"


func _woods() -> Woods:
	return f.cook.kitchen.get_node_or_null("Woods")


func glass() -> String:
	return "hand" if _what == TAKE else "look"


func fits(held: Item, hit: Dictionary) -> Item:
	if held is Barrow:
		_b = held
		_heap = _near_heap()
		_what = POUR if _heap else DOWN
		return held
	if held or hit.is_empty():
		return null
	var between := false
	if hit.collider is Barrow:
		_b = hit.collider
	else:
		_b = _between()                                      # you look through between its handles
		if _b == null:
			return null
		between = true
	if _b.holders.is_empty():
		if not between and not _b.at_handles(hit.position):
			return null                                      # wood out of it, see wood_gather.gd
		_what = TAKE
		return _b.knob if _far(_b) else _b
	if _b.rider == 0 and _b.parts.is_empty():
		_what = SIT
	elif _b.parts.is_empty() or _b.at_handles(hit.position):
		_what = NOTHING
	else:
		return null
	return _b


func _between() -> Barrow:
	var from := f.cook.camera.project_ray_origin(f.at)
	var way := f.cook.camera.project_ray_normal(f.at)
	for b in _woods().barrows():
		if b.holders or not f._near(b.global_position):
			continue
		var inv := b.global_transform.affine_inverse()
		var a := inv * from
		var n := inv.basis * way
		if a.y > 0.1 and n.y < -0.05:
			var p := a - n * (a.y / n.y)
			if absf(p.x) < 0.36 and p.z > -0.46 and p.z < 0.14:
				return b
	return null


## its zero is at the handles: from in front of its wheel that is further than an arm reaches
func _far(b: Barrow) -> bool:
	return not f._near(b.global_position)


func _near_heap() -> WoodStack:
	if _b.parts.is_empty():
		return null
	var w := _b.global_transform * (Vector3(0, 0, 0.1) - Barrow.HANDS)
	for s in _woods().stacks:
		if s.takes(_b.parts[-1]) and Vector2(w.x - s.global_position.x, w.z - s.global_position.z).length() < NEAR:
			return s
	return null


## rolling along with you
func hover(_dt: float) -> Variant:
	return _b.global_transform if f.hand().held == _b and _b else null


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_wait = 0.0
	_over = _what == NOTHING


func work_at() -> Vector3:
	if not is_instance_valid(_b):
		return f.cook.head - f.cook.gaze().z
	if _what == POUR and _heap:
		return _heap.global_position + Vector3.UP * 0.3
	return _b.global_transform * (Vector3(0, 0.40, 0.45) - Barrow.HANDS)


func near() -> float:
	return 1.35


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if _over or not is_instance_valid(_b):
		_over = true
		return _b.global_transform if is_instance_valid(_b) and h.held == _b else f.cook.global_frame() * f._r.x
	match _what:
		TAKE:
			return _step_to_it(dt)
		SIT:
			_over = true
			_woods().act("ride", [_b.id])
		DOWN:
			_b.let_down()
			if _b.letting >= 1.0 or _t > 0.6:
				_over = true
				f._let_go_left()
				f.cook.kitchen.release(h)
		POUR:
			_pour_out(dt)
	return _b.global_transform if h.held == _b else f.cook.global_frame() * f._r.x


## round it, not through it, to between its handles
func _step_to_it(dt: float) -> Transform3D:
	var c := f.cook
	var h := f.hand()
	if _b.holders:
		_over = true
		return h.aim
	var x := _b.global_basis.x
	var z := Vector3(_b.global_basis.z.x, 0, _b.global_basis.z.z).normalized()
	var to := _b.global_position + z * Barrow.AHEAD
	var goal := Vector2(to.x, to.z)
	var from := Vector3(c.place.x, 0, c.place.y) - Vector3(to.x, 0, to.z)
	if from.dot(z) < -0.35:                                  # beside its bed or before its wheel: first out to the side
		var side := signf(from.dot(x)) if absf(from.dot(x)) > 0.02 else 1.0
		goal += Vector2(x.x, x.z).normalized() * side * 0.80
	var was := c.place
	c.place = c.kitchen.room_for(c.place, c.place.move_toward(goal, dt * 4.2), c.stride.feet)
	c.stride.v = Vector2.ZERO
	var g := grip_of(1.0)
	var there := _b.global_transform * g
	h.mood = "reach"
	h.reach_to = null
	h.near = 0.6
	if c.place.distance_to(Vector2(to.x, to.z)) < 0.05 or _t > 1.6 or c.place.distance_to(was) < 0.001 and _t > 0.3 and c.place.distance_to(Vector2(to.x, to.z)) < 0.5:
		_over = true
		h.mood = "rest"
		var ga := c.kitchen.get_node_or_null("Gather") as Gather
		if ga:
			ga.hands_free()
		f.over = null
		c.yaw = lerp_angle(c.yaw, atan2(z.x, z.z), 1.0)
		for o in c.hands:
			o.grip = grip_of(o.side)
			o.aim = _b.global_transform * o.grip
			c.kitchen.grab(o, _b, o.grip)
	return there


static func grip_of(side: float) -> Transform3D:
	var g: Dictionary = Cards.all.barrow.grips[0 if side > 0.0 else 1]
	return Grips.best({grips = [g]}, side, (g.bar + g.to) * 0.5, Vector3(0, 0, 1))


## its front goes down, and one after the other rolls over to where it belongs
func _pour_out(dt: float) -> void:
	var out: bool = _b.parts.is_empty() or _heap == null or not _heap.takes(_b.parts[-1])
	_b.tipping = move_toward(_b.tipping, 0.0 if out else 1.0, dt * 3.2)
	if out:
		_over = _b.tipping <= 0.0
		return
	_wait -= dt
	if _b.tipping > 0.55 and _wait <= 0.0:
		_wait = EVERY
		_woods().act("stack", [_b.id, _heap.number])


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return not _over and _t < 5.0
