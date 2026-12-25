extends HandJob
## The rake: aim at the fire or at the patch beside it, or into the oven, hold and pull towards you. The blade goes in behind the embers and
## brings them out: through the gap in the stones, or through the oven's mouth. A click does one pull by itself; keep moving to and fro for more.

const BLADE := Vector3(0, -0.070, 0.004)     # the lower edge, in the rake's own space

enum { REST, REACH, PULL, BACK }

var _state := REST
var _s := 0.0                                # 0 in the fire, 1 on the patch
var _load := 0.0
var _own := false                            # let go: it finishes the pull by itself
var _t := 0.0
var _slip := 0.0                             # how far behind the blade the hand is
var _at: Node                                # the camp fire, or the oven: see "the rake" in fire/fire.gd


func _fire() -> Node:
	return _at if is_instance_valid(_at) else f.cook.kitchen.get_node_or_null("Fire")


func title() -> String:
	return "rake"


func near() -> float:
	return 1.05 if _fire() is Fire else 1.25


func low() -> float:
	return 0.0 if _fire() is Fire else Oven.LOOK                  # you look into the oven


func work_at() -> Vector3:
	return _fire().way(0.75)


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "rake" or hit.is_empty() or not f._near(hit.position):
		return null
	if _state != REST:
		return held
	for part in f.cook.kitchen.who("rakes"):
		if part.rakes(hit.position):
			_at = part
			return held
	return null


func begin(_what: Item, _place: Vector3) -> void:
	_own = false
	_slip = 0.0
	_start()


func _start() -> void:
	_state = REACH
	_t = 0.0
	_s = 0.0
	_load = 0.0


## the rake with its edge at `s` of the way, `high` metres over it. The handle points to the cook, a little up
func _pose(s: float, high: float) -> Transform3D:
	var c := f.cook
	var p: Vector3 = _fire().way(s) + Vector3.UP * high
	var hands := Vector3(c.place.x, maxf(c.head.y - 0.55, p.y + (0.17 if _fire() is Fire else 0.05 + high * 0.5)), c.place.y) + (p - Vector3(c.place.x, p.y, c.place.y)).normalized() * 0.32 + c.facing().x * 0.14
	var z := (hands - p).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	return Transform3D(b, p - b * BLADE)


## the hands slide along the handle: far out when the blade goes in, before your body when it comes. It is long enough for the oven
func _hold(t: Transform3D) -> Transform3D:
	var h := f.hand()
	if h.held == null:
		return t
	var body := Vector3(f.cook.place.x, 0, f.cook.place.y) + f.cook.facing().x * 0.17
	var s := clampf((body - t.origin).dot(t.basis.z) - lerpf(0.42, 0.30, _s), 0.60, 1.20)
	if absf(s - _slip) > 0.05:
		_slip = s
		f.cook.kitchen.shift(h, Grips.best(h.held.card, h.side, Vector3(0, 0, s), Vector3.BACK), 0.16)
	return t


func frame(dt: float, drag: Vector2) -> Transform3D:
	return _hold(_stroke(dt, drag))


func _stroke(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var fire := _fire()
	match _state:
		REACH:
			var t := _pose(0.0, 0.10 * smoothstep(0.30, 0.18, _t))
			if _t > 0.34:
				_state = PULL
				_t = 0.0
				Sfx.play("dig", fire.way(0.0), 0.5, 0.85)
			return t
		PULL:
			var by := drag.y * 1.9 + (dt * 2.2 if _own else 0.0)
			_s = clampf(_s + by, 0.0, 1.0)
			_load = maxf(_load, smoothstep(0.0, 0.25, _s))
			var h := f.hand().held
			if h:
				var edge := h.global_transform * BLADE
				edge.y = fire.way(_s).y - 0.02
				fire.ride(edge, h.global_basis.x, _load)
				if by > 0.0:
					Sfx.hold("rake", "rake_clay", edge, clampf(by / dt * 0.55, 0.0, 0.9))
			if _s >= 0.97:
				fire.pull(Fire.PULL * _load)
				fire.ride(Vector3.ZERO, Vector3.RIGHT, 0.0)
				_state = BACK
				_t = 0.0
			return _pose(_s, 0.0)
		BACK:
			if _t > 0.12 and (_own or not f.grip):
				_state = REST
			elif _t > 0.30:
				_start()
			return _pose(1.0, 0.09 * smoothstep(0.0, 0.12, _t))
	return _pose(0.9, 0.09)


func end(_moved: float, _seconds: float) -> void:
	_own = true


func busy() -> bool:
	if _state == REST:
		_fire().ride(Vector3.ZERO, Vector3.RIGHT, 0.0)
	return _state != REST
