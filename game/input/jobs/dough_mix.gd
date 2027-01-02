extends HandJob
## The bare hand in flour and water: go round, and it becomes crumbs, and the crumbs one lump. The other hand holds the trough.
## A short click takes the trough instead.

const MOUSE := 0.50              # metres for a movement as high as the picture
const ROOM := 0.118              # how far from the middle the hand gets

var _on: Item
var _b: Batch
var _at := Vector2.ZERO          # seen from the cook: right, towards you
var _shown := Vector2.ZERO
var _v := Vector2.ZERO
var _was := Vector2.ZERO
var _t := 0.0
var _tick := 0.0
var _went := 0.0
var _high := 0.0
var _high_v := 0.0
var _done := 0.0


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func title() -> String:
	return "mix"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.45, 1.6)


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item or _bakery() == null or not _bakery().takes(hit.collider):
		return null
	var v: Item = hit.collider
	if v.holders or v.global_basis.y.y < 0.9 or _bakery().batch(v).flour() < 15.0:
		return null
	# only where you look into it: its rim and its side are for taking it
	var y := v.global_position.y + _bakery().batch(v).top_at(0, 0)
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if n.y > -0.05:
		return null
	var p := a + n * ((y - a.y) / n.y)
	return v if Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() < 0.140 else null


func help() -> Item:
	return _on if f._t > 0.15 else null                       # a click takes it instead


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_b = _bakery().batch(on)
	var q := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(q.x, q.z).limit_length(ROOM)
	_shown = _at
	_was = _at
	_v = Vector2.ZERO
	_t = 0.0
	_tick = 0.0
	_done = 0.0
	_high = _b.top_at(_in(_at).x, _in(_at).y)
	_high_v = 0.0
	f.cook.kitchen.claim(_on)


## from what the cook sees into the trough's own space
func _in(q: Vector2) -> Vector2:
	var p := _on.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_at = (_at + drag * MOUSE).limit_length(ROOM)
	var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.13, dt)
	var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.13, dt)
	_shown = Vector2(a.x, b.x)
	_v = Vector2(a.y, b.y)
	var h := f.hand()
	h.reach_to = null
	h.mood = "squeeze"
	h.push = lerpf(h.push, 0.25 + 0.45 * smoothstep(0.02, 0.25, _v.length()) * (0.5 + 0.5 * sin(_t * 8.0)), 1.0 - exp(-dt * 12.0))
	var there := _in(_shown)
	var down := smoothstep(0.0, 0.25, _t)
	var ground := Batch.floor_at(there.length())
	var top := _b.top_at(there.x, there.y)
	var deep := lerpf(0.034, 0.014, smoothstep(0.4, 0.95, _b.one))      # so deep the fingertips go into it, less as it gets firm
	var d := _bakery().dough_in(_on)
	if d:                                                    # and round the finished lump they only stroke it
		top = maxf(top, d.top_at(_on.global_transform * Vector3(there.x, 0, there.y)) - _on.global_position.y)
		deep = 0.004
	var want := maxf(ground + 0.004, top - deep)
	var e := Glide.ease_to(_high, _high_v, want, 0.12, dt)
	_high = e.x
	_high_v = e.y
	_tick += dt
	if _tick >= 0.045 and _t > 0.12:
		var many := clampi(int(_tick / 0.045), 1, 4)         # a slow phone mixes as fast as any other
		_tick = minf(_tick - many * 0.045, 0.045)
		var from := _in(_was)
		var by := (there - from) / many
		if by.length() > 0.0015 or _t < 0.5:
			for i in many:
				_bakery().stir(_on, from + by * (i + 1), _high, by)
			_went += by.length() * many
			_was = _shown
			if _went > 0.09:
				_went = 0.0
				Sfx.play("dough_mix", _on.global_position, clampf(0.35 + _v.length(), 0.4, 0.8))
				Sfx.buzz(6)
	return _pose(_high + 0.05 * (1.0 - down))


## the hand comes from above, a little hollow, its fingers in the flour
func _pose(tips_at: float) -> Transform3D:
	var see := f.cook.facing()
	var lean := see * Basis(Vector3.UP, clampf(-_v.x * 0.5, -0.4, 0.4)) * Basis(Vector3.RIGHT, -0.85 + clampf(_v.y * 0.4, -0.2, 0.2)) * Basis(Vector3.BACK, clampf(-_v.x * 0.7, -0.35, 0.35))
	var tips := lean * Vector3(0, -0.012, -0.078)
	var at := _on.global_position + see * Vector3(_shown.x, 0, _shown.y)
	return Transform3D(lean, Vector3(at.x, _on.global_position.y + tips_at, at.z) - tips)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.05 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.46


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if moved < 0.03 and seconds < 0.25:
		f._start_take.call_deferred(_on)
