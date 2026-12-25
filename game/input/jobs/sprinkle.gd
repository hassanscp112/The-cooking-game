extends HandJob
## Strewing salt, sugar, leaves or spices out of the little bowl or tin you hold. Keep pressing and it trickles, with a little shake of the
## hand. Move and it goes along: over a pot or a piece of food wherever you like, over small glasses from one to the next.
## A short click gives one pinch. What falls and where it goes is worked out in strew/strew.gd.

const TIP := 1.03                # radians
const SHAKE := 0.17
const PINCH := 0.42              # seconds a click lasts

var _on: Item
var _row: GlassRow
var _start := Vector3.ZERO       # over what it strews
var _off := Vector2.ZERO
var _off_now := Vector2.ZERO
var _off_v := Vector2.ZERO
var _room := 0.0                 # how far one can go from there
var _place := Vector3.ZERO
var _tip := Vector2.ZERO
var _t := 0.0


func title() -> String:
	return "strew"


func motion() -> String:
	return "side"


func fits(held: Item, hit: Dictionary) -> Item:
	var k := f.cook.kitchen
	var what := Strew.of(k, held) if hit else {}
	if what.is_empty():
		return null
	var it: Item = hit.collider as Item
	if it == null or it == held:
		return null
	if Strew.welcome(k, it, what):
		return it
	var v := k.vessel_at(hit.position, held)
	if v and Strew.welcome(k, v, what):
		return v
	return GlassRow.nearest(k, hit.position, held) if it.card.has("tray") else null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_t = 0.0
	_tip = Vector2.ZERO
	_off = Vector2.ZERO
	_off_now = Vector2.ZERO
	_off_v = Vector2.ZERO
	_row = null
	_done = false
	_place = on.global_position
	if on.is_vessel():
		_row = GlassRow.new(on, f.hand().held, f.cook)
		_start = _row.spot(0) if _row.alone() else Vector3.ZERO
		_room = maxf(0.0, Hollow.of(on).brim.x - 0.03) if _row.alone() and not on.card.get("lidded", false) else 0.0
	else:
		_start = at
		_room = 0.22


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var see := f.cook.facing()
	var over: Vector3
	var on_way := false
	if _row and not _row.alone():
		over = _row.frame(drag.x, dt)
		_on = _row.on
		on_way = _row.between()
	else:
		_off = (_off + drag * 0.55).limit_length(_room)
		for i in 2:
			var e := Glide.ease_to(_off_now[i], _off_v[i], _off[i], 0.12, dt)
			_off_now[i] = e.x
			_off_v[i] = e.y
		over = (_row.spot(0) if _row else _start) + see * Vector3(_off_now.x, 0, _off_now.y)
	_place = over
	var go := 0.0
	if _t > 0.14 and not (_done and _t > PINCH):
		go = TIP * (0.72 if on_way else 1.0)                 # between two glasses it stops
	_tip = Glide.ease_to(_tip.x, _tip.y, go, 0.15, dt)
	var tip := _tip.x + SHAKE * sin(_t * 26.0) * smoothstep(0.7, TIP, _tip.x)
	# tipped to the left, away from the hand, so that one sees where it falls
	var to := (see * Vector3(-0.97, 0, -0.24)).normalized()
	var g: Vector3 = f.hand().grip.origin
	var back := see * Vector3(0.94, 0, 0.34)
	var level := Basis(Vector3.UP, atan2(back.x, back.z) - atan2(g.x, g.z)) if Vector2(g.x, g.z).length() > 0.01 else Basis(Vector3.UP, f.cook.yaw)
	var b := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var s: Dictionary = it.card.solid[0]
	var r := float(s.wall[-1][0]) if s.has("wall") else float(s.r)
	var y := float(s.wall[-1][1]) if s.has("wall") else float(s.to_y)
	var still := Basis(Vector3.UP.cross(to).normalized(), _tip.x)
	var lip := still * (to * r * 0.92 + Vector3.UP * y)
	var high := 0.065 if _row and not _row.alone() else 0.10
	return Transform3D(b, over + Vector3.UP * high - to * 0.022 - lip)


func work_at() -> Vector3:
	return _place + Vector3.UP * 0.02


func near() -> float:
	return 0.44


func low() -> float:
	return 0.14 if _row and not _row.alone() else 0.0


var _done := false

func end(_moved: float, _seconds: float) -> void:
	_done = true


func busy() -> bool:
	if _t < PINCH + 0.12 and _done:
		return true
	_done = false
	return false
