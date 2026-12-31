extends EasyJob
## The ring of the first fire: with a stack of stones in your arms, hold the button. You go along the ring, and in every gap you set the whole stack down
## and take it up again without its lowest stone: that one lies there now. One knock each. See journey/campfire.gd, load.gd

const OVER := 0.17               # seconds until the stack is over the next gap
const DOWN := 0.33               # and until its lowest stone lies there
const NEXT := 0.38               # and until it goes on
const CLEAR := 0.235             # so high over the ground it passes the stones that lie already
const STAND := 1.26              # metres from the middle, where you are
const ROUND := 1.34              # and where you walk from one side to the other

var _j: Journey
var _slot := -1
var _last := -1
var _s := 0.0                    # seconds since it goes on to this gap
var _down := false
var _from := Transform3D()
var _here := Vector2.ZERO        # where you stand for this gap


func word() -> String:
	return "Lay the ring"


func knocks() -> int:
	return CampFire.NEED.stone


func _fire() -> CampFire:
	return (f.cook.kitchen.get_node("Journey") as Journey).fire


func part() -> float:
	var fire := _fire()
	var n := 0
	for i in CampFire.NEED.stone:
		n += int(not fire.is_open(i))
	return n / float(CampFire.NEED.stone)


func laden(held: Item, _hit: Dictionary) -> bool:
	return held is FireLoad and held.stones() and at_fire()


## you stand by the ring and look that way; more nobody has to aim with both arms full
func at_fire() -> bool:
	var d := _fire().global_position - f.cook.head
	var flat := Vector2(d.x, d.z)
	return flat.length() < 4.2 and (flat.length() < 0.5 or flat.normalized().dot(Vector2(-f.cook.facing().z.x, -f.cook.facing().z.z)) > 0.72)


## Near enough for your arms: a pot or a log may be in the way of the very best place
func there() -> bool:
	if _slot < 0:
		return at_it
	var o := _j.fire.to_global(_j.fire.slot_place(_slot).origin)
	return Vector2(o.x, o.z).distance_to(f.cook.place) < (1.02 if _s > 0.0 else 0.90)


func _load() -> FireLoad:
	return f.hand().held as FireLoad


func starts() -> void:
	_j = f.cook.kitchen.get_node("Journey")
	_last = -1
	_next()


func _next() -> void:
	_s = 0.0
	_down = false
	var l := _load()
	_slot = -1 if l == null or l.pieces().is_empty() else _gap()
	if _slot < 0:
		_stop()
		return
	_here = _stand(_slot)


func _stand(slot: int) -> Vector2:
	var o := _j.fire.slot_place(slot).origin
	return _stand_by(_mid(), Vector2(o.x, o.z).normalized(), STAND)


## the empty gap with the shortest way there; and one after the other along the ring
func _gap() -> int:
	var best := -1
	var least := INF
	for i in CampFire.NEED.stone:
		if not _j.fire.is_open(i):
			continue
		var far := absf(_turns(_mid(), ROUND, _stand(i)))
		if _last >= 0:
			far += absf(angle_difference(CampFire._turn(i), CampFire._turn(_last)))
		if far < least - 0.001:
			least = far
			best = i
	return best


func spot() -> Variant:
	if not on or _slot < 0:
		var me := f.cook.place - _mid()
		return _mid() + me.normalized() * STAND
	return _here


## not across the fire, but round it
func stands() -> Variant:
	return _about(_mid(), ROUND, spot()) if on else null


func _mid() -> Vector2:
	var p := _fire().global_position
	return Vector2(p.x, p.z)


func works(dt: float) -> void:
	var l := _load()
	if l == null:
		_stop()
		return
	if _slot < 0 or not _down and not _j.fire.is_open(_slot):      # a friend was quicker
		_next()
		return
	if _s <= 0.0:
		_from = l.global_transform
	var was := _s
	_s += dt
	var piece: int = l.pieces()[0] if not _down else -1
	if was < OVER and _s >= OVER:                             # the hands let the lowest one go while it comes down, and hold the next one
		for h: Hand in [f.hand(), f.other()]:
			f.cook.kitchen.shift(h, l.at_end(h.side, 0.12, 1), 0.14)
	if not _down:
		_j.fire.aim(_slot, _s > OVER)
		l.widen(piece, lerpf(1.0, CampFire.widen(_slot), smoothstep(OVER, DOWN, _s)))
		if _s >= DOWN:
			_down = true
			_from = _goal(piece)
			_j.fire.set_down(_slot, piece)
			_last = _slot
			_j.lay(piece, _slot)
	elif _s >= NEXT:
		_next()


## where the stack is when this stone of it lies in its gap
func _goal(piece: int) -> Transform3D:
	return _j.fire.global_transform * _j.fire.slot_place(_slot, piece) * FireLoad.rest(piece).affine_inverse()


func thing(_dt: float) -> Transform3D:
	var l := _load()
	if not on or _slot < 0 or l.pieces().is_empty() or not at_it and _s <= 0.0:
		return l.carried(f.cook, f.hand().side)
	if _down:
		return Transform3D(_from.basis, _from.origin + Vector3.UP * 0.02 * smoothstep(DOWN, NEXT, _s))
	var piece: int = l.pieces()[0]
	var to := _goal(piece)
	var low: float = FireLoad.rest(piece).origin.y
	var a := smoothstep(0.0, OVER + 0.03, _s)
	var b := smoothstep(OVER * 0.80, DOWN, _s)
	var over_ := maxf(minf(_from.origin.y, to.origin.y + CLEAR + 0.15), to.origin.y + CLEAR)
	var p := _from.origin.lerp(to.origin, a)
	p.y = lerpf(lerpf(_from.origin.y, over_, a), to.origin.y, b)
	assert(low >= 0.0)
	return Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), a)), p)


func stops() -> void:
	var l := _load()
	if l == null or l.pieces().is_empty():
		return
	l.widen(l.pieces()[0], 1.0)
	for h: Hand in [f.hand(), f.other()]:
		if h.held == l:
			f.cook.kitchen.shift(h, l.at_end(h.side, 0.62), 0.25)


func looks() -> Vector3:
	if not on or _slot < 0:
		return _fire().global_position + Vector3.UP * 0.25
	return _fire().global_position.lerp(_j.fire.to_global(_j.fire.slot_place(_slot).origin), 0.5) + Vector3.UP * 0.22


func near() -> float:
	return 0.85


## the fewer stones are left, the deeper you kneel
func low() -> float:
	var l := _load()
	return 0.30 - 0.07 * l.pieces().size() if l else 0.25


func pace() -> float:
	return lerpf(0.16, 0.03, smoothstep(0.0, 0.15, _s)) if at_it else 0.20
