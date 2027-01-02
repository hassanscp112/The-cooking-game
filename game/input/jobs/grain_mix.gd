extends HandJob
## The bare hand in the bowl: go round in rice and water and the water turns milky, go round in a filling and it becomes one.
## The deeper you are in it the harder you squeeze. A short click takes the bowl instead.

const MOUSE := 0.46

var _on: Item
var _g: Grains
var _at := Vector2.ZERO
var _shown := Vector2.ZERO
var _v := Vector2.ZERO
var _t := 0.0
var _was := Vector2.ZERO
var _tick := 0.0
var _went := 0.0                 # metres since the last squelch
var _click := false


func title() -> String:
	return "mix"


func motion() -> String:
	return "round"


func says() -> String:
	if _g == null or not is_instance_valid(f.over) or not _g.washing(f.over):
		return ""
	var more := _g.tells(f.over)
	if f.over.card.get("packs", false):                      # a pot is there to cook in: what matters is the water, and a click takes it to the fire
		return "%s, %s" % [Names.of(f.over), more] if more else ""
	return "Wash the %s" % Names.said(_g.lot(f.over).kind()).to_lower() + (", " + more if more and more != "enough water" else "")


func tells() -> String:
	var says_ := _g.tells(_on) if is_instance_valid(_on) and _g.washing(_on) else ""
	return says_ if says_ != "enough water" else ""


func alone(t: float) -> Vector2:
	return rounds(t, 0.40, 1.7)


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is Item or not hit.collider.is_vessel():
		return null
	_g = Grains.at(f.cook.kitchen)
	var v: Item = hit.collider
	if _g == null or v.holders or not _worth(v):
		return null
	# only where you look into it: its rim and its side are for taking it
	var w := Grains.inside(v)
	var l := _g.lot(v)
	var y := v.global_position.y + l.heap.high_at(0, 0)
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if n.y > -0.05:
		return null
	var p := a + n * ((y - a.y) / n.y)
	return v if Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() < float(w[-1][0]) * 0.86 else null


## rice in water, or a filling; dry rice alone needs no hand
func _worth(v: Item) -> bool:
	var l := _g.lot(v)
	if l == null or l.heap.ml < 60.0 or l.heat > 55.0 or _g.fire_under(v) > 0.05:      # nobody puts a hand into a pot on the fire
		return false
	var soup := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return l.parts.size() > 1 or soup != null and soup.wet(v)


func begin(on: Item, at: Vector3) -> void:
	_on = on
	var q := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(q.x, q.z).limit_length(_room())
	_shown = _at
	_was = _at
	_v = Vector2.ZERO
	_t = 0.0
	_tick = 0.0
	_click = false


func _room() -> float:
	return maxf(0.01, float(Grains.inside(_on)[-1][0]) - 0.062)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_at = (_at + drag * MOUSE).limit_length(_room())
	var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.15, dt)
	var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.15, dt)
	_shown = Vector2(a.x, b.x)
	_v = Vector2(a.y, b.y)
	var h := f.hand()
	var fast := _v.length()
	var beat := 0.5 + 0.5 * sin(_t * 7.0)
	h.mood = "squeeze"
	h.push = lerpf(h.push, clampf(0.25 + 0.6 * beat * smoothstep(0.02, 0.25, fast), 0.0, 1.0), 1.0 - exp(-dt * 14.0))
	_tick += dt
	if _tick > 0.04 and _shown.distance_to(_was) > 0.004:
		var way := _in_vessel(_shown) - _in_vessel(_was)
		_g.stir(_on, _in_vessel(_shown), 0.055, clampf(way.length() * 14.0, 0.05, 0.55), way)
		_went += way.length()
		_was = _shown
		_tick = 0.0
		if _went > 0.10:
			_went = 0.0
			Sfx.play("grain_mix", h.aim.origin, clampf(0.25 + fast, 0.3, 0.8))
			Sfx.buzz(6)
	return _pose()


func _in_vessel(q: Vector2) -> Vector2:
	var p := _on.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


## the hand comes from above, its fingers in the heap
func _pose() -> Transform3D:
	var see := f.cook.facing()
	var there := _in_vessel(_shown)
	var l := _g.lot(_on)
	var y := _on.global_position.y + (l.heap.high_at(there.x, there.y) if l else 0.02)
	var low := _on.global_position.y + float(Grains.inside(_on)[0][1])
	var down := smoothstep(0.0, 0.22, _t)
	var lean := see * Basis(Vector3.UP, clampf(-_v.x * 0.5, -0.4, 0.4)) * Basis(Vector3.RIGHT, -0.95) * Basis(Vector3.BACK, clampf(-_v.x * 0.7, -0.35, 0.35))
	var tips := lean * Vector3(0, -0.012, -0.078)            # its fingertips
	var at := _on.global_position + see * Vector3(_shown.x, 0, _shown.y)
	return Transform3D(lean, Vector3(at.x, maxf(y - 0.026 * down + 0.05 * (1.0 - down), low + 0.004), at.z) - tips)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.05 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.46


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if moved < 0.03 and seconds < 0.25:
		f._start_take.call_deferred(_on)
