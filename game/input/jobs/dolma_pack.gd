extends HandJob
## Rolls go into the pot: press over it and swipe along where they should lie. Each finds the closest free place there by itself, beside its
## neighbours and against the wall. All that are in your hand go in; a short click begins at the place you look at and follows the ring.

const STEP := 0.085              # metres of swiping for one roll
const PACE := 0.075              # seconds between two that go by themselves
const MOUSE := 0.60

var _on: Item
var _d: DolmaStation
var _at := Vector2.ZERO          # where the hand is over the pot, seen from the cook
var _shown := Vector2.ZERO
var _v := Vector2.ZERO
var _t := 0.0
var _went := 0.0
var _next := 0.0
var _auto := false
var _last := Vector2.INF         # where the last one lies, in the pot's space
var _turned := 1.0


func title() -> String:
	return "pack"


func motion() -> String:
	return "round"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Rolls or (held as Rolls).wraps.is_empty() or hit.is_empty():
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if _d == null or v == null or not v.card.get("packs", false) or v.holders or _d.shuts(v):
		return null
	if _d.packs.has(v.id) and _d.packs[v.id].top() > DolmaStation._rim(v) - 0.022:      # full
		return null
	return v


func help() -> Item:
	return _on


func begin(on: Item, at: Vector3) -> void:
	_on = on
	var q := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(q.x, q.z).limit_length(_room())
	if _at.length() < 0.03:
		_at = Vector2(0, -_room())
	_shown = _at
	_v = Vector2.ZERO
	_t = 0.0
	_went = 0.0
	_next = 0.20
	_auto = false
	_last = Vector2.INF
	_turned = 1.0


func _room() -> float:
	return float(Grains.inside(_on)[-1][0]) - 0.012


func _in_pot(q: Vector2) -> Vector2:
	var p := _on.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as Rolls
	if not _auto:
		_at = (_at + drag * MOUSE).limit_length(_room())
		_went += drag.length() * MOUSE
	var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.12, dt)
	var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.12, dt)
	_shown = Vector2(a.x, b.x)
	_v = Vector2(a.y, b.y)
	_next -= dt
	if it and it.wraps and _next <= 0.0 and (_auto or _went >= 0.0):
		_place(it)
		_went -= STEP
		_next = PACE if _auto else 0.05
	var see := f.cook.facing()
	var p := _d.packs.get(_on.id) as Pack
	var high := maxf(DolmaStation._rim(_on), p.top() if p else 0.0) + 0.075
	var tip := smoothstep(0.05, 0.22, _t) * 0.55
	return Transform3D(see * Basis(Vector3.RIGHT, tip * 0.8) * Basis(Vector3.BACK, tip * 0.4), _on.global_position + see * Vector3(_shown.x, 0, _shown.y) * 0.72 + Vector3.UP * high)


func _place(it: Rolls) -> void:
	var p := _d.pack_of(_on)
	var w := it.wraps[0]
	var near := _in_pot(_at)
	if _last != Vector2.INF and _auto:                       # it goes on beside the last one, all the way round
		near = _last.rotated(0.60 / maxf(_last.length() / 0.13, 0.5))
	var t := p.place(w, near, fmod(w.seed * 7.31, 1.0))
	_last = Vector2(t.origin.x, t.origin.z)
	var q := t.basis.get_rotation_quaternion()
	var from := _on.global_transform.affine_inverse() * it.global_transform * Vector3(0, 0.02, 0)
	if not _auto:
		_at = _at.lerp(_from_pot(_last), 0.0)
	_d.tell_pot(_on, "add", [it.id, [w.pack()], PackedFloat32Array([t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]), from])
	Sfx.buzz(10)


func _from_pot(q: Vector2) -> Vector2:
	var p := f.cook.facing().inverse() * (_on.global_basis * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.10


func near() -> float:
	return 0.24


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.40


func end(_moved: float, _seconds: float) -> void:
	_auto = true                                             # whatever is still in the hand goes in too
	_next = minf(_next, 0.12)


func busy() -> bool:
	var it := f.hand().held as Rolls
	if it == null:
		return false
	if it.wraps:
		return _t < 4.0
	f.cook.kitchen.vanish.call_deferred(it)
	return false
