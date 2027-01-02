extends "res://input/jobs/grain_mix.gd"
## With the flat turner in a pot of rice: push it in and lift, and what had set comes loose, grain by grain. Hurry, and the grains break.

var _lift := 0.0


func title() -> String:
	return "loosen"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not held.card.get("turns", false) or hit.is_empty():
		return null
	_g = Grains.at(f.cook.kitchen)
	if _g == null or not held.cargo.is_empty():
		return null
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.holders or _g.ml(v) < 40.0 or _g.shut(v) or _g.ml(held) > Grains.LEAST:
		return null
	var l := _g.lot(v)
	return null if l.done > 0.5 and not l.set_hard() and held.card.has("scoops") and not l.dry() else v      # loose enough: now it is lifted out, see grain_scoop.gd


func help() -> Item:
	return _on


func _room() -> float:
	return maxf(0.01, float(Grains.inside(_on)[-1][0]) - 0.066)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _own > 0.0:                                           # a click: once round by itself
		_own -= dt
		drag = alone(_t)
	_at = (_at + drag * MOUSE * 0.8).limit_length(_room())
	var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.17, dt)
	var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.17, dt)
	_shown = Vector2(a.x, b.x)
	_v = Vector2(a.y, b.y)
	_tick += dt
	if _tick > 0.04 and _shown.distance_to(_was) > 0.003:
		var way := _in_vessel(_shown) - _in_vessel(_was)
		_g.stir(_on, _in_vessel(_shown), 0.062, clampf(way.length() * 9.0, 0.04, 0.35), way)
		_went += way.length()
		_lift = fmod(_lift + way.length() * 26.0, TAU)
		_was = _shown
		_tick = 0.0
		if _went > 0.12:
			_went = 0.0
			Sfx.play("grain_dig", f.hand().held.global_position, clampf(0.3 + _v.length(), 0.3, 0.8), 1.15)
			Sfx.buzz(6)
	var l := _g.lot(_on)
	if l and l.heat > 55.0:                                  # a cloud of steam wherever it opens
		var there := _in_vessel(_shown)
		_g.steams_there(_on.global_transform * Vector3(there.x, l.heap.high_at(there.x, there.y), there.y), 0.055, GrainCooking.steams(l) * clampf(_v.length() * 4.0, 0.2, 1.6))
	return _pose()


## the blade slides in flat and comes up under the grains, again and again on its way
func _pose() -> Transform3D:
	var see := f.cook.facing()
	var there := _in_vessel(_shown)
	var l := _g.lot(_on)
	var high := l.heap.high_at(there.x, there.y) if l else 0.02
	var low: float = Grains.inside(_on)[0][1]
	var rim: float = Grains.inside(_on)[-1][1]
	var down := smoothstep(0.0, 0.22, _t)
	var wave := 0.5 - 0.5 * cos(_lift)
	var steep := clampf(atan2(rim - low + 0.02, float(Grains.inside(_on)[-1][0]) - _shown.y) - 0.30, 0.10, 0.75)       # its handle clears the rim
	var level := f._turned(_on.global_position, true)
	var lean := Basis(Vector3.UP, -_shown.x * 2.2) * Basis(level.x, -steep + 0.22 * wave) * level
	var deep := minf(high - low - 0.004, 0.030)
	var y := high - deep * (1.0 - 0.75 * wave) * down + 0.05 * (1.0 - down)
	var p := _on.global_position + see * Vector3(_shown.x, 0, _shown.y)
	return Transform3D(lean, Vector3(p.x, _on.global_position.y + maxf(y, low + 0.004), p.z))


func near() -> float:
	return 0.52


func end(moved: float, seconds: float) -> void:
	_own = ONCE if moved < 0.03 and seconds < 0.30 else 0.0


func busy() -> bool:
	return _own > 0.0 and is_instance_valid(_on) and f.hand().held != null


const ONCE := 1.1                # seconds a click goes on
var _own := 0.0
