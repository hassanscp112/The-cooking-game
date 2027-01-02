extends HandJob
## A portion off the tray: with a plate or a bowl in your hand press on the dolma and swipe over it. Your other hand pushes over whatever it
## passes, and it lands on the plate. A short click brings a whole portion by itself. The flat turner lifts them out the same way, and over
## a plate they slide off it again.

const MOUSE := 0.55
const STEP := 0.036              # metres of swiping for one piece
const PACE := 0.075              # seconds between two
const CLICK := 5                 # so many come with a click
const REACH := 0.075             # this close to your hand

enum { TAKE, OFF }

var _on: Item
var _d: DolmaStation
var _what := TAKE
var _at := Vector2.ZERO          # where the pushing hand is over it, seen from the cook
var _shown := Vector2.ZERO
var _v := Vector2.ZERO
var _t := 0.0
var _went := 0.0
var _next := 0.0
var _own := 0                    # so many more come by themselves
var _nudge := 0.0                # the hand's little push when one goes over
var _high := 0.0
var _gone := -1.0                # seconds since they slid off


func title() -> String:
	return "serve"


func motion() -> String:
	return "side"


func alone(t: float) -> Vector2:
	return rounds(t, 0.30)


## can pieces lie on that at all? A plate, a small bowl, the turner. Not with soup in it
func _carries(it: Item) -> bool:
	if it.card.get("turns", false):
		return true
	if it.card.has("two") or it.card.has("scoops") or DolmaStation.hollow(it).is_empty() or it.round_part() < 0.06:
		return false
	var soup := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return soup == null or not soup.brews.has(it.id) or soup.brews[it.id].amount() < 8.0


func _full(it: Item) -> bool:
	return _d.packs.has(it.id) and not _d.packs[it.id].empty()


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or held is Rolls:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null or not _carries(held):
		return null
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.holders or _d.shuts(v) or v.card.get("refills", false):
		return null
	if _full(v) and _d.room_on(held) > 0:
		_what = TAKE
		return v
	if _full(held) and not DolmaStation.hollow(v).is_empty() and (_d.room_on(v) > 0 or v.round_part() > 0.13) and (held.card.get("turns", false) or not _full(v)):
		_what = OFF
		return v
	return null


func help() -> Item:
	return _on if _what == OFF or f.hand().held.card.get("turns", false) else null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	var q := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(q.x, q.z).limit_length(_room())
	_shown = _at
	_v = Vector2.ZERO
	_t = 0.0
	_went = 0.0
	_next = 0.16
	_own = 0
	_nudge = 0.0
	_gone = -1.0
	_high = _top(_at)


func _room() -> float:
	return float(DolmaStation.hollow(_on)[-1][0]) - 0.02


func _in(q: Vector2) -> Vector2:
	var p := _on.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


## how high the dolma is there, over the vessel's own zero
func _top(q: Vector2) -> float:
	var p: Pack = _d.packs.get(_on.id)
	if p == null:
		return 0.02
	var there := _in(q).limit_length(p.r * 0.95)
	return maxf(p.high_at(there.x, there.y), p.low)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	if _what == OFF:
		return _slides(it)
	_at = (_at + drag * MOUSE).limit_length(_room())
	_went += drag.length() * MOUSE
	var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.10, dt)
	var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.10, dt)
	_shown = Vector2(a.x, b.x)
	_v = Vector2(a.y, b.y)
	_high = lerpf(_high, _top(_shown), 1.0 - exp(-dt * 12.0))
	_nudge = maxf(0.0, _nudge - dt * 7.0)
	_next -= dt
	if _next <= 0.0 and (_own > 0 or _went >= STEP * 0.5) and _d.room_on(it) > 0:
		if _take(it, 0.5 if _own > 0 else REACH):
			_went -= STEP
			_own -= 1
			_next = PACE
			_nudge = 1.0
		else:
			_went = 0.0
			_own = 0
	return _pose(it)


func _take(it: Item, reach: float) -> bool:
	var p: Pack = _d.packs.get(_on.id)
	var i := p.next(_in(_at), reach) if p else -1
	if i < 0:
		return false
	var see := it.global_basis.inverse() * f.cook.facing()
	var x := see * Vector3(1, 0, 0.35)
	_d.tell_pot(_on, "serve", [it.id, PackedFloat32Array([p.what[i].seed]), atan2(-x.z, x.x)])
	Sfx.buzz(9)
	return true


## the plate waits to the right of them, tipped a little towards them. The turner goes under it by itself
func _pose(it: Item) -> Transform3D:
	var see := f.cook.facing()
	var down := smoothstep(0.0, 0.18, _t)
	var here := _on.global_position + see * Vector3(_shown.x, 0, _shown.y)
	var rim: float = DolmaStation.hollow(_on)[-1][1]
	if it.card.get("turns", false):
		var low := maxf(_high - 0.040, 0.012)
		var steep := clampf(atan2(rim - low + 0.03, _room() - _shown.y + 0.05), 0.14, 0.75)
		return Transform3D(see * Basis(Vector3.UP, -_shown.x * 1.6) * Basis(Vector3.RIGHT, -steep + 0.30 * _nudge), here + Vector3.UP * (low + 0.05 * (1.0 - down) + 0.022 * _nudge))
	var r := it.round_part()
	var y := maxf(rim + 0.012, _high - 0.030) + 0.05 * (1.0 - down)
	var lean := see * Basis(Vector3.BACK, 0.20 * down) * Basis(Vector3.RIGHT, -0.10 * down)
	return Transform3D(lean, here + see * Vector3(r + 0.030, 0, r * 0.62) + Vector3.UP * y)


## the free hand on their other side, its palm towards the plate
func left(_dt: float) -> Variant:
	if _what == OFF or f.hand().held.card.get("turns", false):
		return null
	var see := f.cook.facing()
	var o := f.other()
	o.reach_to = null
	o.mood = "reach"
	var p := _on.global_position + see * Vector3(_shown.x - 0.105 + 0.050 * _nudge, 0, _shown.y + 0.020) + Vector3.UP * (_high + 0.018 + 0.03 * (1.0 - smoothstep(0.0, 0.2, _t)))
	return [Transform3D(see * Basis(Vector3.UP, -0.75) * Basis(Vector3.BACK, 0.9) * Basis(Vector3.RIGHT, -0.15), p), maxf(0.02, 0.16 - _t)]


## off the turner, or off a plate: it tips away from you, and they go all together
func _slides(it: Item) -> Transform3D:
	var see := f.cook.facing()
	var e := smoothstep(0.10, 0.34, _t) * (1.0 - smoothstep(0.55, 0.75, _t))
	if _gone < 0.0 and _t > 0.26 and _d.packs.has(it.id):
		_gone = _t
		var p: Pack = _d.packs[it.id]
		var n := p.what.size() if _on.round_part() > 0.13 else mini(p.what.size(), _d.room_on(_on))
		var whose := PackedFloat32Array()
		for i in n:                                          # the lowest first: they lie side by side again
			whose.append(p.what[i].seed)
		var x := _on.global_basis.inverse() * see * Vector3(1, 0, 0.35)
		_d.tell_pot(it, "serve", [_on.id, whose, atan2(-x.z, x.x)])
		Sfx.buzz(14)
	var far := 0.045 if it.card.get("turns", false) else it.round_part() * 0.6
	var top: float = DolmaStation.hollow(_on)[-1][1]
	return Transform3D(see * Basis(Vector3.RIGHT, -0.85 * e), _on.global_position + see * Vector3(0, 0, far * (0.4 + 0.6 * e)) + Vector3.UP * (maxf(top, _top(Vector2.ZERO)) + 0.055 + 0.02 * e))


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * (_high * 0.6) if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.42


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.30


func end(moved: float, seconds: float) -> void:
	if _what == TAKE and moved < 0.03 and seconds < 0.30:
		_own = CLICK
		_next = minf(_next, 0.12)


func busy() -> bool:
	if _what == OFF:
		return _t < 0.72
	return _own > 0 and _d.room_on(f.hand().held) > 0 and _t < 1.6
