extends HandJob
## At a basket. Empty hand on its handle or side: it goes onto your arm. On what lies in it: you take that one out. On the horse it is always the whole basket.
## With something from the kitchen in your hand: it goes in.

enum { WEAR, OUT, IN }

var _g: Gather
var _on: Trug
var _what := WEAR
var _e := {}
var _t := 0.0
var _over := false
var _brings := 0.0               # seconds the hand still brings it to the other arm: it doesn't go there by itself
var _grip := Transform3D()


func title() -> String:
	return "put" if _what == IN else "take"


func fits(held: Item, hit: Dictionary) -> Item:
	_g = f.cook.kitchen.get_node_or_null("Gather")
	if _g == null or hit.is_empty():
		return null
	var t: Trug = hit.collider if hit.collider is Trug else _g.on_hook(hit.collider)
	if t == null:
		return null
	if held:
		if not Trug.likes(held, f.cook.kitchen) or not t.room(held.kind):
			return null
		_what = IN
		_on = t
		return t
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if t.worn and _g.hazel and HazelBush.gives() and _g.hazel.at_ray(a, n, f.cook.place) >= 0:
		return null                                           # it only hangs in front of the rod you want
	_e = t.at_ray(a, n) if t.things and not (t.hooked and t.hook >= Gather.FIXED) and t.to_local(hit.position).y < 0.17 and (t.worn or t.seen_into(a, n)) else {}
	if _e.is_empty() and t.worn and t.things:
		_e = t.things[-1]
	if _e:
		_what = OUT
	elif t.worn:
		return null
	else:
		_what = WEAR
	_on = t
	return t


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_brings = 0.0
	_over = false
	var h := f.hand()
	if _what == WEAR:
		_grip = _on.easy_grip(1.0, Vector3(0, Trug.HANDLE, 0), _on.global_basis.inverse() * f._arm(_on.global_position, 1.0))


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.12 if is_instance_valid(_on) and _on.worn == 0 else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.60


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	var k := f.cook.kitchen
	if _over or not is_instance_valid(_on):
		_over = true
		h.mood = "rest"
		return f.cook.global_frame() * f._r.x
	match _what:
		IN:
			var top := _on.global_position + _on.global_basis.y * 0.20
			var goal := Transform3D(f._turned(top, true), top)
			if h.held.global_position.distance_to(top) < 0.10 or _t > 0.5:
				_over = true
				_g.act("put_in", [_on.id, h.held.id])
			return goal
		OUT:
			if not _on.has_place(_e):
				_over = true
				return h.aim
			var at := _on.global_transform * _on.place(_e)
			var m: Dictionary = Gather.model(_e.kind)
			var mid := at * (m.mid as Vector3)
			var b := f.cook.facing() * Basis(Vector3.RIGHT, -0.9)
			var there := Transform3D(b, mid - b * Vector3(0, -0.035, -0.06))
			h.mood = "steady"
			if h.aim.origin.distance_to(there.origin) > 0.05 and _t < 0.45:
				return there
			var id := k.new_id()
			_g.act("take_out", [_on.id, _e.kind, _e.data, id, at, Vector3.ZERO])
			var it := k.thing(id)
			if it:
				f._spot = it.global_position
				f._choose_grip(h, it)
				k.grab(h, it, h.grip)
			_over = true
			return h.aim
	var there := _on.global_transform * _grip
	h.mood = "fist" if _t > 0.12 else "steady"
	if _brings > 0.0:
		_brings -= dt
		_over = _brings <= 0.0
		return there
	if h.aim.origin.distance_to(there.origin) < 0.05 or _t > 0.45:
		_brings = 0.15
		var mine := _g.trug_of(k.me())
		if mine:                                             # you have one already: they change places
			_g.act("lay", [mine.id, _on._to, _on.hooked])
		f.over = null
		_g.act("wear", [_on.id])
	return there


func pace() -> float:
	return 0.07 if _brings > 0.0 else super()


func busy() -> bool:
	return not _over and _t < 1.0 or _brings > 0.0
