extends HandJob
## Food in your hand over a bun, a patty or a pile that somebody has begun: press, and it drops on top, where you point. Any food, in any order,
## as high as you like. Hold and move to choose the place more carefully. A handful of slices is strewn over it, and what lies on the turner
## or on the flat of the knife slides off.
## If a bun closes it already, it goes inside: the left hand lifts the upper half on one side and lets it down again. So a bun is a burger with the first
## thing laid in it, and nobody has to take it apart first. Another bun goes on top, and whoever takes the lid off piles on as they like.

const OVER := 0.045              # so high above the pile it waits
const LONGEST := 1.0

const LIFTS := 0.17              # seconds until the left hand has the lid
const OPENS := 0.22              # and until that is open
const SHUTS := 0.30
const BREADS := ["bun_top", "bun_bottom", "loaf_1", "loaf_2", "loaf"]

enum { WAITS, DOWN, AWAY }

var _on: Item
var _spot := Vector2.ZERO        # on its top
var _state := WAITS
var _t := 0.0
var _low := 0.0
var _over := true
var _seen := Vector2.INF
var _blade: HandJob              # the turner knows how a turner is held
var _last := Transform3D()
var _lay: Tower.Layer            # how it comes to lie there
var _lay_on := 0
var _asked := 0
var _lid := 0                    # number of the bun on top that it goes under, or 0
var _open := 0.0                 # how far that is open
var _lid_t := 0.0
var _hold := Transform3D()       # the left hand on it, seen from it


func _towers() -> Towers:
	var b := f.cook.kitchen.get_node_or_null("Burger") as Burgers
	return b.towers if b else null


func title() -> String:
	return "lay in" if _lid else "stack"


func says() -> String:
	return Deeds.line(title(), Names.of(_on)) if is_instance_valid(_on) else ""


## what would go onto the pile: the held thing with all that a hand keeps together with it, or what lies on a blade
func _what(held: Item) -> Array[Item]:
	var out: Array[Item] = []
	if _towers().can_lie(held):
		out.append(held)
	elif held.kind not in ["turner", "knife"] and not held.card.get("flips", false):
		return out
	for o in held.cargo:
		out.append(o)
	return out


func fits(held: Item, hit: Dictionary) -> Item:
	var t := _towers()
	if held == null or t == null:
		return null
	if f.working():
		return _on
	var what := _what(held)
	if what.is_empty() or not what.all(t.can_lie):
		return null
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var got := t.aim(from, n, 9.0 if hit.is_empty() else from.distance_to(hit.position), what + ([held] as Array[Item]))
	if got.is_empty():
		return null
	_on = got[0]
	_spot = _near_middle(got[1])
	_lid = t.lid_of(_on) if not what[0].kind in BREADS else 0
	return _on


## Roughly the middle is the middle: nobody has to aim to the millimetre. Further out it goes where you point
func _near_middle(p: Vector2) -> Vector2:
	var r := _towers().reach(_on)
	return p * smoothstep(0.10, 0.75, p.length() / r) * 0.80


func near() -> float:
	return 0.46


func pace() -> float:
	return 0.12 if _state == WAITS else 0.0


func work_at() -> Vector3:
	if not is_instance_valid(_on):
		return f.hand().aim.origin
	var t := _towers().top(_on)
	return t.origin + Vector3.UP * (_towers().high(_on) * 0.75 + 0.02)


## where the held thing is when it has come this close
func _pose(high: float) -> Transform3D:
	var held := f.hand().held
	var t := _towers()
	if held == null or not is_instance_valid(_on):
		return _last
	var up := t.top(_on)
	var tower: Tower = t.all.get(_on.id)
	var y := tower.high if tower else 0.0
	if tower and _lid and _state != AWAY:
		y = lerpf(y, tower.under_lid(), smoothstep(0.3, 1.0, _open))
	elif tower and _lid:
		y = tower.high + 0.02
	var p := Vector3(_spot.x, y + high, _spot.y)
	if tower:
		var s := tower.shift(tower.high)
		p += Vector3(s[0].x, 0, s[0].y)
	if _towers().can_lie(held):
		var now := Engine.get_process_frames()
		if _lay == null or _lay.id != held.id or _lay_on != _on.id or now - _asked > 3:      # once: asked again while it turns, the answer would turn along
			_lay = t.layer(held, up.basis)
			_lay_on = _on.id
		_asked = now
		var l := _lay
		_last = up * Transform3D(l.turn, p + Vector3.UP * l.half.y - l.turn * l.mid)
	else:
		if _blade == null:
			_blade = load("res://input/jobs/pan_turn.gd").new()
			_blade.f = f
		_blade._pan = null
		_blade._spot = up * p
		var tip := smoothstep(0.0, 0.25, _t) if _state == AWAY else 0.0
		_last = _blade._over_place(0.004, tip * 0.6)
		if held.kind == "knife":                              # flat, as it was swept up
			_last = Transform3D(_last.basis * Basis(Vector3.BACK, PI * 0.5), _last.origin)
	return _last


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_on):
		return null
	return _pose(OVER)


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_state = WAITS
	_t = 0.0
	_low = OVER
	_over = false
	_open = 0.0
	_lid_t = 0.0
	if _lid and f.other().held == null:
		f._choose_grip(f.other(), f.cook.kitchen.thing(_lid))
		_hold = f.other().grip


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_on) or f.hand().held == null and _state != AWAY or _on.holders:
		_over = true
		return f.hand().aim
	if _lid:
		_lifts(dt)
	if _state == WAITS:
		var up := _towers().top(_on).basis.inverse() * (f.cook.facing() * Vector3(drag.x, 0, drag.y)) * 0.30
		_spot = (_spot + Vector2(up.x, up.z)).limit_length(_towers().reach(_on) * 1.02)
		_low = lerpf(_low, OVER * 0.62, 1.0 - exp(-dt * 16.0))
	elif _state == DOWN:
		if _lid == 0 or _open > 0.8:
			_low = move_toward(_low, 0.012, dt * 0.55)
		if _low <= 0.0125:
			_drop()
	else:
		_over = _t > (0.40 if _lid == 0 else SHUTS + 0.08)
		if f.hand().held == null:
			return f.hand().aim
	var t := _pose(_low + (0.10 * smoothstep(0.18, 0.40, _t) if _state == AWAY else 0.0))
	if _state == AWAY and _blade and f.hand().held:
		t.origin += _blade._back() * 0.13 * smoothstep(0.05, 0.30, _t)
	return t


func _drop() -> void:
	var held := f.hand().held
	var t := _towers()
	var what := _what(held)
	var on := _on
	var how := t.arrange(on, what, _spot)
	_state = AWAY
	_t = 0.0
	if held in what:
		f.cook.kitchen.release(f.hand())
		_over = _lid == 0
	t.put(on, how, _lid, _way())
	Sfx.buzz(14)


## the side on which the lid goes up, seen from the pile: the one where the right hand comes from
func _way() -> Vector2:
	var x := _towers().top(_on).basis.inverse() * f.cook.facing().x
	return Vector2(x.x, x.z).normalized()


## The left hand lifts the lid, and lets it down when the thing lies there. If that hand is full, the thing itself pushes it up
func _lifts(dt: float) -> void:
	_lid_t += dt
	var t: Tower = _towers().all.get(_on.id)
	if t == null or t.layers.is_empty() or t.layers[-1].id != _lid:
		_lid = 0
		return
	if _state == AWAY:
		_open = move_toward(_open, 0.0, dt / SHUTS) if _t > 0.06 else _open
	elif _lid_t > (LIFTS if f.other().held == null else 0.0):
		_open = move_toward(_open, 1.0, dt / OPENS)
	var l := t.layers[-1]
	l.open = _open
	l.way = _way()
	l.kept = 0.10


func left(dt: float) -> Variant:
	if _lid == 0 or not is_instance_valid(_on) or _state == AWAY and _open <= 0.02:
		return null
	var lid := f.cook.kitchen.thing(_lid)
	if lid == null:
		return null
	var o := f.other()
	o.mood = "reach"
	o.reach_to = lid
	o.near = smoothstep(0.03, LIFTS, _lid_t)
	o.squeeze = o.near
	return [lid.global_transform * _hold, maxf(dt, LIFTS - _lid_t)]


func end(_m: float, _s: float) -> void:
	_state = DOWN
	_t = 0.0


func busy() -> bool:
	return not _over and _t < LONGEST
