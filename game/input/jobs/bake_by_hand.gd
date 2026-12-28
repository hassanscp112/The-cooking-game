extends HandJob
## Bread and pizza go into the oven without the peel too: held in the hand, point into the mouth and press. The hand lays it down just behind the mouth
## and is out again at once, it is hot in there. Deeper in, turning it and taking it out again is what the peel is for (oven_peel.gd, oven_hot.gd).
## Meat goes in the same way, whole birds and legs too, its shank to the mouth (oven/roaster.gd); a hand in its mitten takes it out again (oven_pot.gd).
## The oven's whole front means its mouth: a pizza never lands on the ground under it. (Its name comes before dough_stretch: over there one looks far, too.)

const BEFORE := 0.78             # so far from the middle of the oven its rim waits, metres
const OVER := 0.045              # so high over the floor it goes in
const PALM := 0.062              # so much higher if it lies on the open hand: that must not go into the clay. The last bit it drops
const WIDEST := 0.215

enum { WAY, IN, DOWN }

var _o: Oven
var _it: Item
var _r := 0.1
var _to := Vector3.ZERO
var _part := WAY
var _t := 0.0
var _up := 0.0
var _rest: Variant = null        # meat: how it will lie in there
var _busy := false


func title() -> String:
	return "put"


func knows_its_way() -> bool:
	return f.state == f.WORK


func either() -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy and is_instance_valid(_it) and is_instance_valid(_o):
		return _it
	_busy = false                                                  # what was in the hand is gone
	if held == null or hit.is_empty() or held is Peel or not (Peel.carries(held) or Roaster.takes(held)):
		return null
	_o = f.cook.kitchen.get_node_or_null("Oven") as Oven
	if _o == null or _o.shut() or not (_o.inside(hit.position) or hit.collider == _o.body and _o.room.to_local(hit.position).z > 0.30):
		return null
	if Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > 1.8:
		return null
	_rest = null
	if Roaster.takes(held):
		var p: Vector3 = _o.room.to_local(hit.position)
		_rest = _o.roaster.place_for(held, _o.room.to_global(Vector3(p.x, 0, clampf(p.z, 0.0, 0.20))))
		if _rest == null:
			return null
		_r = Roaster.size(Roaster.lies(held)).y
		_to = (_rest as Transform3D).origin
		_it = held
		return held
	_r = Peel.room_of(held)
	if _r <= 0.0 and held is Dough:                                # it hangs a little over the hand, on the floor it is flat again
		_r = (held as Dough).radius
	if _r <= 0.0 or _r > WIDEST:
		return null
	var near: Vector3 = _o.room.to_local(hit.position)            # not further in than an arm goes
	var free: Variant = _o.free_spot(_o.room.to_global(Vector3(near.x, 0, clampf(near.z, 0.10, 0.24))), _r)
	if free == null:
		return null
	_to = free
	_it = held
	return held


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = WAY
	_t = 0.0
	_up = clampf(0.05 - ((_rest as Transform3D).basis * f.hand().use.origin).y, 0.0, PALM) if _rest != null else PALM if (f._turned(_to, true) * f.hand().use.origin).y < -0.004 else 0.0
	f._let_go_left()


func work_at() -> Vector3:
	return _o.room.to_global(Vector3(0, 0.08, 0.30)) if is_instance_valid(_o) else f._spot


func near() -> float:
	return 1.05


func low() -> float:
	return Oven.LOOK


func pace() -> float:
	return 0.10


func busy() -> bool:
	return _busy


## along the way through the mouth: straight in first, then to the side
func _way(k: float, high: float) -> Vector3:
	var a := _o.room.to_local(_to)
	var z := lerpf(BEFORE + _r, a.z, k)
	return _o.room.to_global(Vector3(a.x * smoothstep(maxf(a.z + 0.10, 0.54 - _r), a.z, z), a.y + high, z))


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_o) or not is_instance_valid(_it) or h.held != _it:
		_stop()
		return h.aim
	var b: Basis = (_rest as Transform3D).basis if _rest != null else f._turned(_to, true)
	match _part:
		WAY:
			if _t > 0.24:
				_go(IN)
			return Transform3D(b, _way(0.0, OVER + _up))
		IN:
			if _t > 0.36:
				_go(DOWN)
			return Transform3D(b, _way(smoothstep(0.0, 0.34, _t), OVER + _up))
	if _t > 0.14:
		var k := f.cook.kitchen
		_stop()
		_lay.call_deferred(_it, k, _rest if _rest != null else Transform3D(Basis(Vector3.UP, _it.global_basis.get_euler().y), _to + Vector3.UP * 0.001))
	return Transform3D(b, _way(1.0, 0.003 + _up + OVER * smoothstep(0.13, 0.0, _t)))


func _go(part: int) -> void:
	_part = part
	_t = 0.0


func _lay(it: Item, k: Kitchen, to: Transform3D) -> void:
	if f.hand().held != it:
		return
	f.hand().mood = "rest"
	k.release(f.hand())
	_o.lay(it, to)
	if _o.hot > 0.3:
		Sfx.play("hiss", to.origin, 0.22, 1.3)
		Sfx.buzz(20)


func _stop() -> void:
	_busy = false
