extends HandJob
## Sauce on a masgouf, with the herb brush or the wooden spoon. Click on a bowl and it is dipped in. Keep pressing on an open fish and your
## movement is the stroke: the sauce goes on right there, until there is none left on it. A fish in its ring is turned to you while you do it.

const MOUSE := 0.50
const DIP := 0.62                # seconds for going in and coming out

var _bowl: Item
var _fish: Carp
var _stand: Seafood.Stand
var _was_turn := 0.0
var _at := Vector2.ZERO          # metres in the open fish
var _want := Vector2.ZERO
var _last := Vector2.ZERO
var _went := 0.0                 # so far the pointer has moved
var _lean := Vector3.ZERO        # the tool trails behind its way
var _down := 0.0
var _t := 0.0
var _wet := false
var _hiss := 0.0
var _over := false               # let go, but still coming out of the bowl


func title() -> String:
	return "dip" if _bowl else "brush"


func motion() -> String:
	return "" if _bowl else "side"


func alone(t: float) -> Vector2:
	return rounds(t, 0.34, 1.6) if _bowl == null else Vector2.ZERO


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is SauceTool or hit.is_empty() or _sea() == null:
		return null
	var c := hit.collider as Carp
	if c and c.opened() and c.cuts == 0 and c.root == c.id and c.holders.is_empty():
		var s := _sea().stand_of(c)
		if s or c.global_basis.y.y > 0.7:
			_bowl = null
			_fish = c
			return c
	var v: Item = hit.collider as Item
	if v and not v.is_vessel():
		v = f.cook.kitchen.vessel_at(hit.position, held)
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if v == null or l == null or v == held or not l.wet(v) or not l.tops.has(v.id) or v.holders:
		return null
	_bowl = v
	_fish = null
	return v


func begin(on: Item, at: Vector3) -> void:
	_t = 0.0
	_down = 0.0
	_wet = false
	_over = false
	_lean = Vector3.ZERO
	_went = 0.0
	_stand = null
	if on == _bowl:
		return
	_stand = _sea().stand_of(_fish)
	if _stand:
		_was_turn = _stand.turn
		_sea().tend(_stand, _stand.far, _stand.turned_to(f.cook.head), 1.0)
	_want = _fish.flat_place(at)
	if _stand and absf(wrapf(_stand.turn - _was_turn, -PI, PI)) > 1.2:      # you pointed at its back: the same place seen from the other side
		_want.x = -_want.x
	_want = _inside(_want)
	_at = _want
	_last = _want


func _inside(p: Vector2) -> Vector2:
	p.y = clampf(p.y, 0.012, Coat.LONG - 0.012)
	var h := Carp.along(Carp.HIGH, p.y / Coat.LONG) - 0.008
	return Vector2(clampf(p.x, -h, h), p.y)


func work_at() -> Vector3:
	if _bowl:
		return _bowl.global_position + Vector3.UP * 0.03
	return _stand.foot(_stand.shown_far, _stand.shown_lean) * Vector3(0, Seafood.TALL - 0.02, 0) if _stand else _fish.global_position if is_instance_valid(_fish) else f._spot


func near() -> float:
	return 0.46


func low() -> float:
	return 0.62 if _stand else 0.0


func help() -> Item:
	return _bowl


func left(_dt: float) -> Variant:
	if _stand == null:
		return null
	return _stand.rim_hold(f, -1.0)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as SauceTool
	if it == null:
		return f.hand().aim
	if _bowl:
		return _dip(it) if is_instance_valid(_bowl) else f.hand().aim
	if not is_instance_valid(_fish) or _fish.holders or _stand and _stand.fish != _fish:
		return f.hand().aim
	if _stand:
		_sea().tend(_stand, _stand.far, _stand.turned_to(f.cook.head), smoothstep(0.0, 0.3, _t))
	var g := _fish.global_transform
	var n := g.basis.y
	var cam := f.cook.camera.global_basis
	var ex := (cam.x - n * cam.x.dot(n)).normalized()
	var ey := (cam.y - n * cam.y.dot(n)).normalized()
	var by := g.basis.inverse() * (ex * drag.x - ey * drag.y) * MOUSE
	_went += drag.length()
	var under: Variant = under_finger(Plane(n, g * _fish.flat_spot(_at))) if _went > 0.02 else null
	_want = _inside(_fish.flat_place(under) if under else _want + Vector2(by.x, by.z))
	var before := _at
	_at = _at.lerp(_want, 1.0 - exp(-20.0 * dt))
	_down = smoothstep(0.10 if _stand == null else 0.24, 0.24 if _stand == null else 0.42, _t)
	if _down >= 1.0:
		var go := _at.distance_to(_last)
		if go > 0.005:
			_sea().sauces.stroke(it, _fish, _last, _at)
			_last = _at
			_hiss -= go
			if _hiss <= 0.0:
				_hiss = 0.075
				_sea().hear_stroke(g * _fish.flat_spot(_at), it.ml > 0.2)
	else:
		_last = _at
	var v := (_at - before) / maxf(dt, 0.001)
	_lean = _lean.lerp(g.basis * Vector3(v.x, 0, v.y).limit_length(0.7), 1.0 - exp(-12.0 * dt))
	var on := g * _fish.flat_spot(_at)
	if _stand:                                               # the hand waits before it while the ring comes round, it doesn't swing round with it
		var calm := smoothstep(0.12, 0.40, _t)
		var to := (f.cook.head - Vector3.UP * 0.35 - work_at()).normalized()
		n = (to * (1.0 - calm) + n * calm).normalized() if to.dot(n) > -0.5 or calm > 0.9 else to
		on = (work_at() + to * 0.16).lerp(on, calm)
	return _pose(it, on, n, 0.045 * (1.0 - _down) - 0.002)


## its end touches this place, its handle comes towards your arm
func _pose(it: SauceTool, on: Vector3, n: Vector3, off: float) -> Transform3D:
	var z := Grips.butt(f._arm(on, 1.0), n, 1.0) * 0.80 + n * 0.62 - _lean * 0.55
	z = z.normalized()
	var y := (n - z * n.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, on + n * off - b * Vector3(it.card.tip))


## how high the sauce stands in the bowl
func _level() -> float:
	var l := f.cook.kitchen.get_node("Liquids") as Liquids
	return l.tops[_bowl.id].high if l.tops.has(_bowl.id) else _bowl.global_position.y + 0.04


func _dips() -> Dips:
	return _sea().sauces.dips


func _dip(it: SauceTool) -> Transform3D:
	var top := _level()
	var in_ := smoothstep(0.10, 0.26, _t) * (1.0 - smoothstep(0.42, DIP, _t))
	if _t > 0.34 and not _wet:
		_wet = true
		_dips().dip(it, _bowl)
	var see := f.cook.facing()
	var round_ := Vector3(cos(_t * 13.0), 0, sin(_t * 13.0)) * 0.012 * in_
	var on := Vector3(_bowl.global_position.x, top, _bowl.global_position.z) + round_
	on.y += lerpf(0.10, -0.016, in_)
	var z := (see * Vector3(0.42, 0, 0.55) + Vector3.UP * lerpf(0.75, 1.15, in_)).normalized()
	if it.card.get("scoops", false):                         # comes out level, or it would lose it
		z = (see * Vector3(0.42, 0, 0.62) + Vector3.UP * lerpf(0.20, 0.62, in_)).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, on - b * Vector3(it.card.tip))


func end(_moved: float, _seconds: float) -> void:
	_over = true
	if _stand and _stand.fish:
		_sea().tend(_stand, _stand.far, _stand.turn + wrapf(_was_turn - _stand.turn, -PI, PI), 0.0, true)


func busy() -> bool:
	return _bowl != null and _over and _t < DIP
