extends HandJob
## The long wooden peel. Press on a dough or a pizza and the blade goes under it; press again on the oven's floor or on a table, move it to where
## you want it and let go: the peel jerks back and leaves it there. In the oven you move sideways to turn it, its edge pushes the rim round.
## A press on the outside of the oven leans the peel there again.

const MOUSE := 0.75
const LIFT := 0.060
const PUSH := 0.55               # metres the blade goes for a movement as wide as the picture is high
const OUTSIDE := 1.0             # the middle of the blade, when it is before the mouth: metres from the middle of the oven
const WAY := 0.075               # so far from the middle of the mouth, and it would touch the clay

enum { NONE, UNDER, LEAVE, TURN, HOME }
enum { IN, STAY, OUT }

var _does := NONE
var _part := IN
var _d: Dough
var _t := 0.0                    # seconds in this part
var _k := 0.0                    # 0..1 how far the blade is in
var _to := Vector3.ZERO          # where the middle of the dough is, or is to be, on the floor there
var _in_oven := false
var _base := Transform3D()       # how the dough lay before the blade came
var _moved := Vector2.ZERO
var _round := 0.0                # where the blade pushes, metres from the middle of the mouth
var _back := 0.0                 # above 0: the blade goes round for the next push
var _slip := 0.0                 # grip on the handle, as told to everybody
var _busy := false
var _heard := 0.0


func _oven() -> Oven:
	return f.cook.kitchen.get_node_or_null("Oven") as Oven


func _peel() -> Peel:
	return f.hand().held as Peel


func title() -> String:
	if _does == UNDER and _in_oven and not _busy and not f.done.has("turn"):
		return "turn"
	return {UNDER: "take", LEAVE: "put", TURN: "turn", HOME: "put"}.get(_does, "")


func motion() -> String:
	return "side" if title() == "turn" else ""


func fits(held: Item, hit: Dictionary) -> Item:
	var p := held as Peel
	var o := _oven()
	if p == null or o == null:
		return null
	if hit.is_empty() and not _busy:
		_middle_grip(p)
		return null
	if _busy:
		return p
	var on := _aimed(p, o, hit)
	if on == null:
		_middle_grip(p)
	return on


func _aimed(p: Peel, o: Oven, hit: Dictionary) -> Item:
	var at: Vector3 = hit.position
	var far := Vector2(at.x - f.cook.place.x, at.z - f.cook.place.y).length()
	if far > 2.1:
		return null
	if p.dish:
		_d = p.dish
		if o.inside(at) or hit.collider == o.body and o.room.to_local(at).z > 0.45:       # its front means in there too
			_does = LEAVE
			_in_oven = true
			_to = o.spot(at, _d.radius)
			return p
		var t := f.cook.kitchen.table_at(Vector2(at.x, at.z))
		if far < 1.8 and f.cook.kitchen.table_gap(Vector2(at.x, at.z)) < 0.05 and at.y > t.top - 0.05 and at.y < t.top + 0.35:
			_does = LEAVE
			_in_oven = false
			_to = _on_table(t, at)
			return p
		return null
	var d := hit.collider as Dough
	if hit.collider is Item and hit.collider.inside is Dough:  # a mushroom on it means the pizza
		d = hit.collider.inside
	if d == null and o.inside(at):                             # anywhere near it is near enough in there
		for it in f.cook.kitchen.items:
			if it is Dough and it.shelved and it.inside == null and o.inside(it.global_position) and Vector2(at.x - it.global_position.x, at.z - it.global_position.z).length() < it.radius + 0.10:
				d = it
	if d and d.holders.is_empty() and d.inside == null and d.carrier == null and d.radius < 0.20 and d.bend.is_empty() and (d.shelved or d.global_basis.y.y > 0.95):
		_d = d
		_does = UNDER
		_in_oven = o.inside(d.global_position)
		_to = d.global_position
		return p
	if hit.collider == o.body and not o.inside(at):
		_does = HOME
		return p
	return null


func _on_table(t: Table, at: Vector3) -> Vector3:
	var q := t.mine(Vector2(at.x, at.z))
	var room := (t.half - Vector2.ONE * (_d.radius * 0.9)).max(Vector2.ZERO)
	var p := t.out(q.clamp(-room, room))
	return Vector3(p.x, t.top + 0.001, p.y)


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = IN
	_t = 0.0
	_k = 0.0
	_moved = Vector2.ZERO
	_round = 0.0
	_back = 0.0
	_slip = 0.0
	if _does == UNDER:
		f.cook.kitchen.claim(_d)
		_base = _d.global_transform
		if not _in_oven:
			_d.shelve(true)


## carried by the middle again
func _middle_grip(p: Peel) -> void:
	if absf(_slip) > 0.02:
		_slip = 0.0
		f.cook.kitchen.shift(f.hand(), p.grip_at(0.0, f.hand().side, Vector3.BACK), 0.25)


func work_at() -> Vector3:
	if _in_oven and _does == UNDER and _part == OUT:          # you look after what comes out
		return _to.lerp(_oven().room.to_global(Vector3(0, 0.05, 0.95)), smoothstep(1.0, 0.2, _k))
	return _oven().room.global_position + Vector3.UP * 0.10 if _does == HOME else _to + Vector3.UP * 0.05


func near() -> float:
	return 1.15 if _in_oven or _does == HOME else 0.75


func low() -> float:
	return 0.26 if _in_oven else 0.0


## which way the handle points, seen from the blade
func _way(blade: Vector3) -> Vector3:
	var c := f.cook
	var hip := Vector3(c.place.x, 0, c.place.y) + c.facing().x * 0.17
	if not _in_oven:
		var w := hip - blade
		w.y = 0.0
		return w.normalized() if w.length() > 0.1 else c.facing().z
	var o := _oven()
	var b := o.room.to_local(blade)
	var h := o.room.to_local(Vector3(hip.x, blade.y, hip.z))
	var z := 0.62                                             # through the mouth, and not through the clay beside it
	var x := lerpf(b.x, h.x, clampf((z - b.z) / maxf(0.2, h.z - b.z), 0.0, 1.0))
	x = clampf(x, -0.15, 0.15)
	if b.z > z - 0.05:
		x = clampf(b.x, -0.03, 0.03)
		z = b.z + 0.5
		b.x = x
	return (o.room.global_basis * Vector3(x - b.x, 0, z - b.z)).normalized()


## where the middle of the blade is when it is `k` of the way in
func _blade(k: float, high: float) -> Vector3:
	var end := _to + Vector3.UP * (Peel.UNDER + high)
	if _in_oven:
		var o := _oven()
		var a := o.room.to_local(end)
		var z := lerpf(OUTSIDE, a.z, k)
		return o.room.to_global(Vector3(lerpf(0.0, a.x, smoothstep(0.62, a.z, z)), lerpf(0.05, a.y, smoothstep(0.0, 0.35, k)), z))
	var w := _way(_to)
	return end + w * (1.0 - k) * (_d.radius + 0.26 if is_instance_valid(_d) else 0.4)


## it waits before the mouth of the oven, not in its wall, and beside the dough it is to go under
func hover(_dt: float) -> Variant:
	var p := _peel()
	if p == null or _does != HOME and not is_instance_valid(_d):
		return null
	if _does == HOME:                                          # upright, or its blade would be in the clay
		var v := f.cook.facing()
		var z := (v.z * 0.35 + Vector3.DOWN).normalized()
		return Transform3D(Basis(v.x, z.cross(v.x), z).orthonormalized(), f.cook.head + v * Vector3(0.24, -0.42, -0.36))
	var blade := _blade(0.0, 0.03)
	if _does == LEAVE and not _in_oven:
		blade = _to + Vector3.UP * 0.09
	return _hold(p, Peel.posed(blade, _way(blade), 0.10))


func frame(dt: float, drag: Vector2) -> Transform3D:
	var p := _peel()
	if p == null or _does != HOME and not is_instance_valid(_d):
		_stop()
		return f.hand().aim
	_t += dt
	_moved += drag
	match _does:
		UNDER:
			return _under(p, dt, drag)
		LEAVE:
			return _leave(p, dt, drag)
		TURN:
			return _turn(p, dt, drag)
		HOME:
			return _home(p)
	return p.global_transform


func _stop() -> void:
	_busy = false
	_does = NONE


## the hand slides along the handle, so that it stays before your body
func _hold(p: Peel, t: Transform3D) -> Transform3D:
	var body := Vector3(f.cook.place.x, 0, f.cook.place.y) + f.cook.facing().x * 0.17
	var s := (body - t.origin).dot(t.basis.z) - 0.36
	s = clampf(s, Peel.FRONT, Peel.END)
	if absf(s - _slip) > 0.05:
		_slip = s
		f.cook.kitchen.shift(f.hand(), p.grip_at(s, f.hand().side, Vector3.BACK), 0.16)
	f.both()
	return t


func _hiss(at: Vector3, loud: float) -> void:
	if _t - _heard > 0.22 or _t < _heard:
		_heard = _t
		Sfx.play("slide", at, loud, randf_range(0.8, 0.95))


func _under(p: Peel, dt: float, drag: Vector2) -> Transform3D:
	var blade := _blade(_k, 0.0)
	var goal := _hold(p, Peel.posed(blade, _way(blade), 0.03))
	match _part:
		IN:
			var stop := 1.0
			if _in_oven and f.grip:                              # at the rim it waits for which way you move
				stop = 1.0 - (_d.radius + 0.12) / (OUTSIDE - _oven().room.to_local(_to).z)
				if absf(_moved.x) > 0.045 and absf(_moved.x) > absf(_moved.y) and _k >= stop - 0.1:
					_does = TURN
					_t = 0.0
					_heard = 0.0
					return goal
				if _moved.y < -0.05 or _k > stop + 0.01:
					stop = 1.0
			_k = move_toward(_k, stop, dt * (1.9 if _in_oven else 2.6) + maxf(0.0, -drag.y) * 1.5)
			var over := 1.0 - (_to - p.blade()).length() / (_d.radius + 0.20)
			if over > 0.0:
				_hiss(blade, 0.25)
			_d.global_transform = _base.translated(Vector3.UP * (Peel.OVER + Peel.UNDER) * smoothstep(0.05, 0.55, over))
			if _k >= 1.0 and over > 0.92:
				_d.shelve(false)
				_oven().take_on(p, _d)
				Sfx.buzz(14)
				_part = OUT
				_t = 0.0
		OUT:
			if _in_oven:
				_k = move_toward(_k, 0.0, dt * 2.4)
				blade = _blade(_k, 0.035 * smoothstep(0.0, 0.12, _t))
				goal = _hold(p, Peel.posed(blade, _way(blade), 0.02))
			else:
				goal.origin.y += LIFT * smoothstep(0.0, 0.25, _t)
			if _t > (0.55 if _in_oven else 0.25):
				_stop()
	return goal


func _leave(p: Peel, dt: float, drag: Vector2) -> Transform3D:
	if _part != OUT:
		var see := f.cook.facing()
		_to += see * Vector3(drag.x, 0, drag.y) * MOUSE
		if _in_oven:
			_to = _oven().spot(_to, _d.radius)
		else:
			_to = _on_table(f.cook.kitchen.table_at(Vector2(_to.x, _to.z)), _to)
		_k = move_toward(_k, 1.0, dt * (1.7 if _in_oven else 3.0))
		var blade := _blade(_k, 0.004 + 0.05 * (1.0 - _k))
		if _k >= 1.0 and not f.grip and p.blade().distance_to(blade) < 0.020:
			_part = OUT
			_t = 0.0
			var flat := Basis(Vector3.UP, p.dish.global_basis.get_euler().y)
			_oven().let_off(p, _d, Transform3D(flat, Vector3(_to.x, _to.y + 0.001, _to.z)), _in_oven)
			Sfx.play("slide", _to, 0.5, 1.15)
			Sfx.buzz(20)
		return _hold(p, Peel.posed(blade, _way(blade), 0.03))
	# the jerk: all of it comes back at once
	_k = move_toward(_k, 0.0, dt * (4.5 if _in_oven else 7.0))
	var back := _blade(_k, 0.0)
	if _t > (0.36 if _in_oven else 0.25):
		_stop()
	return _hold(p, Peel.posed(back, _way(back), 0.04))


## its nose lies at the near rim and pushes it to the side, as the rim rolls along it. The mouth is narrow: then it steps back and pushes again
func _turn(p: Peel, dt: float, drag: Vector2) -> Transform3D:
	var o := _oven()
	var c := o.room.to_local(_to)
	var side := signf(o.room.global_basis.x.dot(f.cook.facing().x))
	if _back > 0.0:
		_back = maxf(0.0, _back - dt / 0.20)
	else:
		var by := drag.x * PUSH * side
		var x := clampf(_round + by, -WAY, WAY)
		if absf(x - _round) > 0.0002:
			o.turn(_d, (x - _round) / _d.radius)
			_hiss(_to, 0.3)
		_round = x
		if absf(by) > 0.0 and absf(x) >= WAY and signf(by) == signf(x):
			_round = -x
			_back = 1.0
			Sfx.buzz(6)
	var blade := Vector3(_round, Peel.UNDER, c.z + _d.radius + 0.175 + 0.05 * sin(PI * _back))
	if not f.grip and _back <= 0.0:                            # out again
		_part = OUT
		_k = move_toward(_k, 0.0, dt * 3.0)
		blade = blade.lerp(o.room.to_local(_blade(0.0, 0.0)), 1.0 - smoothstep(0.0, 0.6, _k))
		if _k <= 0.05:
			_stop()
	else:
		_k = 0.6
	blade = o.room.to_global(blade)
	return _hold(p, Peel.posed(blade, _way(blade), 0.03))


func _home(p: Peel) -> Transform3D:
	var t := p.home
	t.origin += p.home.basis.y * 0.10 * smoothstep(0.45, 0.20, _t)
	if _t > 0.62:
		var k := f.cook.kitchen
		_stop()
		Sfx.play("wood", p.global_position, 0.45, 0.8)
		_free.call_deferred(p, k)
	return t


func _free(p: Peel, k: Kitchen) -> void:
	if f.hand().held == p:
		k.release(f.hand())
		p.lean()


func end(_m: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return _busy
