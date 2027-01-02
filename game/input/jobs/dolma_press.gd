extends HandJob
## Both hands flat on what is packed in the pot: hold and lean on it, and everything moves closer. A pot pressed well comes out as one piece.
## A short click takes the pot instead.

var _on: Item
var _d: DolmaStation
var _t := 0.0
var _deep := 0.0                 # 0..1 how hard you lean on it now
var _due := 0.0
var _wait := 0.0
var _r := Transform3D()
var _l := Transform3D()


func title() -> String:
	return "press"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is Item or not hit.collider.is_vessel():
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	var v: Item = hit.collider
	if _d == null or v.holders or not _d.packs.has(v.id) or _d.packs[v.id].empty() or _d.packs[v.id].cake or _d.shuts(v) or _d.packs[v.id].what[0].skin > 0.1:
		return null
	var q := v.global_transform.affine_inverse() * (hit.position as Vector3)
	return v if Vector2(q.x, q.z).length() < _d.packs[v.id].r * 0.93 and q.y < DolmaStation._rim(v) - 0.004 else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_deep = 0.0
	_due = 0.0
	_wait = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var p: Pack = _d.packs.get(_on.id)
	var want := smoothstep(0.22, 0.60, _t)
	_deep = lerpf(_deep, clampf(want + drag.length() * 6.0, 0.0, 1.0), 1.0 - exp(-dt * 10.0))
	if p:
		_due += dt * 0.55 * _deep * (1.0 - 0.6 * p.pressed)
		_wait -= dt
		if _due > 0.02 and _wait <= 0.0:
			_d.tell_pot(_on, "press", [_due])
			_due = 0.0
			_wait = 0.09
			Sfx.buzz(5)
			if fmod(_t, 0.5) < 0.1:
				Sfx.play("leaf", _on.global_position, 0.35, 0.8)
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "press"
	h.push = _deep
	var top := _on.global_position + Vector3.UP * ((p.level() if p else 0.03) + 0.036 - 0.012 * _deep)
	# One hand behind the other, each turned its own way: side by side and alike,
	# two pale gloves in a round pot look like a skull.
	_r = Transform3D(see * Basis(Vector3.UP, 0.95) * Basis(Vector3.RIGHT, -0.12), top + see * Vector3(0.070, 0.012, 0.000))
	_l = Transform3D(see * Basis(Vector3.UP, -0.30) * Basis(Vector3.RIGHT, -0.12), top + see * Vector3(-0.048, 0, 0.052))
	return _r


func left(_dt: float) -> Variant:
	var o := f.other()
	o.reach_to = null
	o.mood = "press"
	o.push = _deep
	return [_l, maxf(0.02, 0.22 - _t)]


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.08 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.24


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.40


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if moved < 0.03 and seconds < 0.25:
		f._start_take.call_deferred(_on)
