extends HandJob
## Standing the open carp at the fire: aim at a free iron ring and press. It goes up over it and slides down between its bars, its inside to the flames.

const HIGH := 0.30               # so far over its place it comes in

var _stand: Seafood.Stand
var _busy := false
var _t := 0.0


func title() -> String:
	return "stand"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


## the ring you point at, wherever on it
func _aimed(hit: Dictionary) -> Seafood.Stand:
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var best: Seafood.Stand = null
	var near := 0.26
	for s in _sea().stands:
		if s.fish:
			continue
		var g := s.foot(s.shown_far, s.shown_lean)
		var p := Geometry3D.get_closest_points_between_segments(a, a + n * 3.0, g.origin, g * Vector3(0, 0.62, 0))
		var d := p[0].distance_to(p[1])
		if d < near:
			near = d
			best = s
	return best if best else _sea().free_stand(hit.position, 0.30) if hit and hit.position.y < 0.5 else null


func fits(held: Item, hit: Dictionary) -> Item:
	var c := held as Carp
	if c == null or not c.opened() or c.cuts > 0 or c.root != c.id or _sea() == null:
		_busy = false
		return null
	if _busy:
		return held
	var s := _aimed(hit)
	if s == null or not f._near(s.foot(s.shown_far, 0.0).origin):
		return null
	_stand = s
	return held


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_t = 0.0


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held as Carp
	if _stand.fish:                                          # a friend was faster
		_busy = false
		return null
	if it.global_position.distance_to(t.origin) < 0.02 and _t > 0.62 or _t > 1.6:
		_busy = false
		_put.call_deferred(it, _stand)
	return t


func _put(it: Carp, s: Seafood.Stand) -> void:
	if not is_instance_valid(it) or f.hand().held != it or s.fish:
		return
	f._let_go_left()
	f.cook.kitchen.release(f.hand())
	_sea().put_on(it, s, s.far, s.turn)
	Sfx.play("soft", it.global_position, 0.7, 0.9)
	Sfx.buzz(15)


## first over the ring, then down into it
func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var t := _stand.place(_stand.shown_far, _stand.shown_turn, _stand.shown_lean)
	t.origin += _stand.foot(_stand.shown_far, _stand.shown_lean).basis.y * HIGH * smoothstep(0.62, 0.30, _t)
	return t


func work_at() -> Vector3:
	return _stand.foot(_stand.shown_far, 0.0).origin + Vector3.UP * 0.3


func near() -> float:
	return 0.72
