extends HandJob
## Turning the pot over. The big tray in your hands over the pot: it goes on top, upside down. Then take hold of both and swing: they turn as
## far as you move, and past the middle the weight does the rest. Then a knock on the bottom (a short click), and pull up slowly: the pot comes off.

const PUSH := 5.2                # radians for a movement as high as the picture
const PULL := 0.42               # metres of lifting for the same
const KNOCK := 0.30              # seconds for one knock, down and up again
const OVER := 0.22               # seconds until the tray is upside down

enum { COVER, SWING, LIFT, HOLD }

var _on: Item
var _d: DolmaStation
var _what := COVER
var _t := 0.0
var _a := 0.0
var _up := 0.0
var _way := Vector2.ZERO
var _tell := 0.0
var _r := Transform3D()
var _l := Transform3D()
var _fast := 0.0
var _was := 0.0
var _placed := false
var _knock := 0.0                # seconds since the click that meant a knock, 0: none


func title() -> String:
	return ["tray", "flip", "lift", "hold"][_what]


func motion() -> String:
	return ["", "up", "up", ""][_what]


func alone(_t: float) -> Vector2:
	return Vector2(0, -0.24 if _what == SWING else -0.09 if _what == LIFT else 0.0)


func fits(held: Item, hit: Dictionary) -> Item:
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null or hit.is_empty():
		return null
	var it: Item = hit.collider if hit.collider is Item else null
	if held:
		if not held.card.get("takes_flip", false) or not held.cargo.is_empty() or _d.packs.has(held.id) and not _d.packs[held.id].empty():
			return null
		var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
		if v == null or not v.card.get("packs", false) or v.holders or _d.flips.has(v.id) or _d.shuts(v) or f.cook.kitchen.ask("pours", held) or not v.cargo.is_empty():
			return null
		_what = COVER
		return v
	for p: PotFlip in _d.flips.values():
		if it and (it.id == p.pot or it.id == p.tray):
			if p.turned and it.id == p.tray and p.opened:
				return null
			if p.who != 0 and p.who != f.cook.peer:          # a friend is at it: you take the other side
				_what = HOLD
				return f.cook.kitchen.thing(p.pot) if p.helper == 0 or p.helper == f.cook.peer else null
			_what = LIFT if p.turned else SWING
			return f.cook.kitchen.thing(p.pot)
	return null


func help() -> Item:
	return null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_way = Vector2.ZERO
	_tell = 0.0
	_fast = 0.0
	_placed = false
	var p: PotFlip = _d.flips.get(on.id)
	_a = p.a if p else 0.0
	_up = p.up if p else 0.0
	_was = _up
	_knock = 0.0
	if _what == COVER:
		_at_its_sides()


## The tray lies on the pot the way the pot stands. It is round, so your hands stay at its left and right, wherever its own front is, and it turns
## over between them like a wheel between two forks. If they turned with it, your arms would lie crossed over the pot
func _at_its_sides() -> void:
	var h := f.hand()
	var o := f.other()
	if o.held != h.held:
		return
	var now := (h.grip.origin - o.grip.origin) * h.side
	var then := _on.global_basis.inverse() * f.cook.facing().x
	var by := Transform3D(Basis(Vector3.UP, atan2(then.x, then.z) - atan2(now.x, now.z)), Vector3.ZERO)
	f._r.set_to(f._r.x * by.inverse())
	for one: Hand in [h, o]:
		one.grip = by * one.grip
		one.use = one.grip
		f.cook.kitchen.shift(one, Transform3D(Basis(then, -PI * 0.97), Vector3.ZERO) * one.grip, OVER)      # a little less than half round: then it knows which way


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var see := f.cook.facing()
	if _what == COVER:
		var it := f.hand().held
		var high := DolmaStation._rim(_on)
		var e := smoothstep(0.0, 0.34, _t)
		var over := _on.global_position + Vector3.UP * (high + 0.0055 + 0.16 * (1.0 - e))
		return Transform3D(Basis(see.x, PI * smoothstep(0.0, OVER, _t)) * _on.global_basis, over) if it else Transform3D()
	var p: PotFlip = _d.flips.get(_on.id)
	if p == null:
		return f.hand().aim
	if _what == HOLD:
		_tell -= dt
		if _tell <= 0.0:
			_tell = 0.25
			_d.tell_pot(_on, "hold", [f.cook.peer])
		return _helps(p)
	if _what == LIFT and (_knock > 0.0 or _t < 0.14):        # it may become a knock: both hands go to the handles only when you hold
		return _knocks(p, dt)
	var push := PUSH * (1.35 if p.helper else 1.0)
	if _what == SWING:
		_way += drag
		var along := -drag.y if absf(_way.y) >= absf(_way.x) else drag.x * signf(_way.x)      # over the top, or round to the side: as you like
		_a = clampf(_a + along * push, 0.0, PI)
		_a = minf(_a, p.a + 0.9)
	else:
		_up = clampf(_up - drag.y * PULL * (1.0 + 0.7 * smoothstep(0.04, 0.14, _up)), 0.0, PotFlip.TOP)      # slow while it matters
		_fast = maxf(_fast, (p.up - _was) / maxf(dt, 0.004))
		_was = p.up
		if p.up > 0.028 and not p.opened:
			_d.tell_pot(_on, "open", [_d.stands(p, _fast * (0.35 if p.helper else 1.0)), randi() % 100000, maxf(_fast, 0.15)])
	_tell -= dt
	if _tell <= 0.0:
		_tell = 0.07
		_d.tell_pot(_on, "turn" if _what == SWING else "lift", [_a if _what == SWING else _up, f.cook.peer])
	elif _what == SWING:
		p.goal = _a
		p.heard = 0.0
		p.who = f.cook.peer
	else:
		p.goal_up = _up
		p.heard = 0.0
	# the hands at both sides, at the pot's handles and the tray's edge
	var turn := Basis(p.axis, clampf(p.a, 0.0, PI))
	var c: Vector3 = f.cook.kitchen.thing(p.pot).global_transform * Vector3(0, p.high * 0.55, 0)
	var wide := _on.round_part() + 0.052
	var h := f.hand()
	h.mood = "reach"
	h.reach_to = null
	h.push = 0.6
	var half := Basis(p.axis, clampf(p.a, 0.0, PI) * 0.42 - 0.3) if _what == SWING else Basis(p.axis, -0.2)
	_r = Transform3D(half * see * Basis(Vector3.BACK, 1.15) * Basis(Vector3.UP, 0.25), c + see.x * wide + turn.y * 0.0)
	_l = Transform3D(half * see * Basis(Vector3.BACK, -1.15) * Basis(Vector3.UP, -0.25), c - see.x * wide)
	return _r


## the fist waits over the pot's bottom, which is on top now, and comes down on it once
func _knocks(p: PotFlip, dt: float) -> Transform3D:
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "fist"
	h.reach_to = null
	h.push = 0.0
	var before := _knock
	if _knock > 0.0:
		_knock += dt
		if before < KNOCK * 0.5 and _knock >= KNOCK * 0.5:
			_d.tell_pot(_on, "knock", [])
	var down := pow(sin(PI * clampf(_knock / KNOCK, 0.0, 1.0)), 2.0)
	var top := f.cook.kitchen.thing(p.pot).global_position
	return Transform3D(see * Basis(Vector3.RIGHT, 0.35 - 0.60 * down), top + see * Vector3(0.03, 0.045 + 0.10 * (1.0 - down), 0.045))


## both hands on your own side of it, wherever you stand
func _helps(p: PotFlip) -> Transform3D:
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "reach"
	h.reach_to = null
	h.push = 0.5
	var c: Vector3 = f.cook.kitchen.thing(p.pot).global_transform * Vector3(0, p.high * 0.55, 0)
	var side := see.z * (_on.round_part() + 0.045)
	var hold := see * Basis(Vector3.RIGHT, 0.5)
	_r = Transform3D(hold * Basis(Vector3.BACK, 0.5), c + side + see.x * 0.085)
	_l = Transform3D(hold * Basis(Vector3.BACK, -0.5), c + side - see.x * 0.085)
	return _r


func left(_dt: float) -> Variant:
	if _what == COVER or _what == LIFT and (_knock > 0.0 or _t < 0.14):
		return null
	var o := f.other()
	o.reach_to = null
	o.mood = "reach"
	o.push = 0.6
	return [_l, maxf(0.02, 0.22 - _t)]


func work_at() -> Vector3:
	var p: PotFlip = _d.flips.get(_on.id)
	if p and p.turned:                                       # your eyes stay with what comes out from under it
		return f.cook.kitchen.thing(p.tray).global_position + Vector3.UP * 0.05
	return _on.global_position + Vector3.UP * 0.14


func near() -> float:
	return 0.52


func low() -> float:
	return 0.16


func end(moved: float, seconds: float) -> void:
	if _what == COVER:
		return
	if _what == HOLD:
		f.hand().push = 0.0
		f.hand().mood = "rest"
		return
	var click := moved < 0.03 and seconds < 0.25
	var p: PotFlip = _d.flips.get(_on.id)
	if p == null or _what != LIFT or p.up <= 0.10:           # clear of the food it stays in your hands, so nobody lets go of it
		_d.tell_pot(_on, "off", [])
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if p == null:
		return
	if _what == SWING and click:                             # on second thoughts: the tray comes off again
		f._start_take.call_deferred(f.cook.kitchen.thing(p.tray))
	elif _what == LIFT:
		if click:
			_knock = 0.001
		elif p.up > 0.10:                                    # it is off: now you have it
			_keep.call_deferred()


## it stays in your hands where it is, beside the food
func _keep() -> void:
	f._start_take(_on)
	_on.set_meta("aside", f.cook.position)


func busy() -> bool:
	if _what != COVER:
		return _knock > 0.0 and _knock < KNOCK
	if _t < 0.42:
		return true
	if not _placed and f.hand().held:
		_placed = true
		var tray := f.hand().held
		var see := f.cook.facing()
		var h := f.hand()
		if f.other().held == tray:
			f.cook.kitchen.release(f.other())
		f.cook.kitchen.release(h)
		_d.tell_pot(_on, "cover", [tray.id, _on.global_transform, -see.x, DolmaStation._rim(_on)])
	return false
