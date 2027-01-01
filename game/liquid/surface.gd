class_name Surface
extends MeshInstance3D
## The top of the liquid in one vessel: puts the round net where the liquid stands, and tells the shader what goes on in it.

const RINGS := 6
const EYES := 16
const LAID := 32
static var _net: ArrayMesh
static var _small_net: ArrayMesh
static var _blank: ImageTexture

var flow: Flow                   # null: too small or too rarely seen to have its own moving colours
var mat := ShaderMaterial.new()
var wide := 0.1                  # metres to the wall, where the top is now
var whirls := 1.0                # see whirl_in
var high := 0.0                  # height of the top, world
var swarm: Swarm                 # rice or lentils in it, as soon as there are any
var _said := {}                  # what the shader was told: the swarm wants to know the same
var lip := 0.3                   # wall left above it, in `wide`
var rings: Array[Vector4] = []
var slosh := Vector2.ZERO        # how much it leans, metres per metre
var crest := Vector2.RIGHT       # where a wave stands at the wall
var lift := 0.0                  # 1: it reaches the rim, more: it goes over
var called := false              # as in Flow
var _lit := 1.0
var _burst := 1.0                # a wave on its way over: 0 it begins, 1 it is gone
var alive := 0.0
var warmth := 0.0                # what the camp fire gives to all that swims in it
var boil := 0.0
var _swing := Vector2.ZERO
var _last := Vector3.INF
var _was_at := Transform3D()
var _was_ml := -1.0
var _last_v := Vector3.ZERO
var _next := 0
var _eyes: Array[Vector4] = []
var laid := PackedVector4Array()       # see lay()
var _drift := PackedVector2Array()      # how the eyes drift, worked out anew for every third of them
var _beat := 0
var _rng := RandomNumberGenerator.new()


func _init(big := true) -> void:
	if _net == null:
		_net = _disc(14, 48)
		_small_net = _disc(4, 16)
		var i := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		i.fill(Color(0.5, 0.5, 0.5, 0.5))
		_blank = ImageTexture.create_from_image(i)
	mesh = _net if big else _small_net
	mat.shader = preload("res://liquid/soup.gdshader")
	mat.set_shader_parameter("dye", _blank)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false
	for i in RINGS:
		rings.append(Vector4(0, 0, 9, 0))


static func _disc(rounds: int, spokes: int) -> ArrayMesh:
	var v := PackedVector3Array([Vector3.ZERO])
	var n := PackedVector3Array([Vector3.UP])
	var t := PackedInt32Array()
	for r in rounds:
		var d := (r + 1.0) / rounds
		if r == rounds - 1:
			d = 1.0
		elif r == rounds - 2:
			d = 0.93
		for s in spokes:
			var a := TAU * (s + 0.5 * (r % 2)) / spokes
			v.append(Vector3(cos(a) * d, 0, sin(a) * d))
			n.append(Vector3.UP)
	for s in spokes:
		t.append_array([0, 1 + s, 1 + (s + 1) % spokes])
	for r in rounds - 1:
		for s in spokes:
			var a := 1 + r * spokes + s
			var b := 1 + r * spokes + (s + 1) % spokes
			var c := a + spokes
			var d := b + spokes
			if r % 2 == 0:
				t.append_array([a, c, b, b, c, d])
			else:
				t.append_array([a, c, d, a, d, b])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_INDEX] = t
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	out.custom_aabb = AABB(Vector3(-1.1, -0.1, -1.1), Vector3(2.2, 0.2, 2.2))
	return out


func _both(what: String, v: Variant) -> void:
	mat.set_shader_parameter(what, v)
	_said[what] = v
	if swarm:
		swarm.mat.set_shader_parameter(what, v)


## Rice, lentils and peas in it
func _swims(b: Brew, dt: float) -> void:
	if swarm == null:
		if b.loose.is_empty():
			return
		swarm = Swarm.new(Swarm.corner(flow.dots) if flow else 0, flow.dots if flow else 1)
		add_child(swarm)
		for k: String in _said:
			swarm.mat.set_shader_parameter(k, _said[k])
		if flow:
			flow.swarm = swarm
	swarm.show_brew(b, wide, flow, boil, dt)


func ring(p: Vector2, strength: float) -> void:
	called = true
	rings[_next] = Vector4(p.x, p.y, 0.0, strength)
	_next = (_next + 1) % RINGS


## The same turning makes a deeper hollow in a wide pot, and it runs over sooner: everything up to a hanging pot counts as small
static func whirl_in(wide_: float) -> float:
	return 1.0 + 2.0 * smoothstep(0.30, 0.50, wide_)


## a wave goes over the rim there
func throw_over(way: Vector2) -> void:
	called = true
	crest = way.normalized()
	_burst = 0.0


## the wave a wild ladle pushes along the wall
func _surge(dt: float) -> void:
	var want := 0.0
	if flow and flow.spoon.x < 5.0:
		want = 0.8 * smoothstep(3.6, 6.0, absf(flow.turn) * sqrt(whirls))
	lift = lerpf(minf(lift, 1.0), want, 1.0 - exp(-dt * 7.0))
	if _burst < 1.0:
		_burst += dt / 0.34
		lift = maxf(lift, 1.75 * sin(PI * clampf(_burst, 0.0, 1.0)))
	elif want > 0.0:
		crest = crest.slerp(Slop.ahead(flow), 1.0 - exp(-dt * 25.0)).normalized()
	_both("crest", Vector3(crest.x, crest.y, lift))


## What swims in it: where (x, y), how wide (z) and how high the top stands there (w), all in radii. The top lies smooth and a little darker round it.
## The biggest are the ones that count
func lay(what: PackedVector4Array) -> void:
	if what.size() > LAID:
		var all := Array(what)
		all.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z > b.z)
		what = PackedVector4Array(all.slice(0, LAID))
	if what.size() != laid.size():
		mat.set_shader_parameter("laid_count", what.size())
	laid = what
	if what:
		var all := what.duplicate()
		all.resize(LAID)
		mat.set_shader_parameter("laid", all)


## the nearest place where nothing swims, for what comes up from below
func beside(p: Vector2, wide_: float) -> Vector2:
	for l in laid:
		var d := p - Vector2(l.x, l.y)
		var far := l.z * 0.95 + wide_
		if d.length_squared() < far * far:
			p = Vector2(l.x, l.y) + (d.normalized() if d.length_squared() > 1e-6 else Vector2.RIGHT) * far
	return p


## where a world place lies on this top, 1 is the wall
func spot(p: Vector3) -> Vector2:
	var q := (p - global_position) / maxf(wide, 0.01)
	return Vector2(q.x, q.z)


## nothing moved since the last time: it stands where it stood
func rests(it: Item, ml: float) -> bool:
	return absf(ml - _was_ml) < 0.5 and _swing.length_squared() < 1e-6 and slosh.length_squared() < 1e-7 and it.global_transform == _was_at


## neither waves nor rings nor anything that swims in it
func still(seen: bool) -> bool:
	if alive > 0.01 or boil > 0.01 or _burst < 1.0 or lift > 0.001 or swarm and swarm.visible or flow and not flow.still(seen):
		return false
	return _swing.length_squared() < 1e-6 and slosh.length_squared() < 1e-7 and rings.all(func(r: Vector4) -> bool: return r.w <= 0.0)


## what the lantern, the camp fire and the hour give it. That changes slowly
func light(dt: float) -> void:
	_lit += dt
	if _lit < 0.25:
		return
	_lit = 0.0
	var middle := global_position
	var at_cooks := Vector2(middle.x - Clearing.FIRE.x, middle.z - Clearing.FIRE.z).length()
	var at_camp := Vector2(middle.x - Clearing.CAMP.x, middle.z - Clearing.CAMP.z).length()
	var to_fire := minf(at_cooks, at_camp)                   # the travelers' fire always burns, whatever the cooks' own does
	var power := Clearing.fire_power() if at_cooks < at_camp else Night.CAMP
	mat.set_shader_parameter("shine", lerpf(0.15, 1.0, maxf(smoothstep(4.0, 1.4, Vector2(middle.x, middle.z).length()), smoothstep(3.4, 1.0, to_fire))))
	warmth = 0.34 * power / (1.0 + to_fire * to_fire * 0.16) * smoothstep(9.0, 4.0, to_fire)
	_both("warmth", warmth)
	warmth *= lerpf(2.3, 1.0, smoothstep(0.0, 0.30, Night.sunny))      # solid things have no light of their own: at night the fire is all they get
	if swarm:
		swarm.mat.set_shader_parameter("warmth", warmth)


func place(it: Item, hollow: Hollow, ml: float, dt: float) -> void:
	_was_at = it.global_transform
	_was_ml = ml
	var up := it.global_basis.y.normalized()
	var tip := up.angle_to(Vector3.UP)
	var level := hollow.level(ml, tip)
	var t := hollow.top(minf(level, hollow.lip(tip) + 0.004), tip)
	var low := it.global_basis.inverse() * Vector3.DOWN
	low.y = 0.0
	low = low.normalized() if low.length() > 0.02 else Vector3.RIGHT
	var middle := it.global_transform * (low * t.x + Vector3.UP * t.y)
	# it lags behind the vessel and swings back
	if _last == Vector3.INF or dt <= 0.0 or middle.distance_to(_last) > 0.3:
		_last = middle
		_last_v = Vector3.ZERO
	var v := (middle - _last) / maxf(dt, 0.001)
	var push := ((v - _last_v) / maxf(dt, 0.001)).limit_length(14.0)
	_last = middle
	_last_v = _last_v.lerp(v, 0.5)
	if ml < 160.0 and tip < 0.1:                             # a little of it is a puddle on the bottom, not a sheet from wall to wall
		var small := minf(1.0, sqrt(ml * 1e-6 / (PI * 0.003)) / maxf(t.z, 0.001))
		t.z *= small
		t.w *= small
	wide = maxf(maxf(t.z, t.w), 0.002)
	visible = t.z > 0.002                                    # out of sight in a jug's belly
	var spare := clampf((hollow.lip(tip) - level) / wide, 0.03, 0.6)
	var stiff := 9.8 / maxf(wide, 0.03) * 1.6
	_swing += (Vector2(-push.x, -push.z) * 0.9 - slosh * stiff - _swing * 3.2) * minf(dt, 0.033)
	slosh = (slosh + _swing * minf(dt, 0.033)).limit_length(minf(0.32, spare))      # never over the rim
	lip = maxf(spare - slosh.length(), 0.0)
	_both("lip", lip)
	_both("flare", clampf((hollow.at(minf(t.y + 0.02, hollow.brim.y)) - hollow.at(maxf(t.y - 0.02, hollow.bottom))) / 0.04, -1.0, 1.5) if tip < 0.1 else 0.0)
	var along := it.global_basis * low
	along.y = 0.0
	along = along.normalized() if along.length() > 0.01 else Vector3.RIGHT
	var across := Vector3(-along.z, 0, along.x)
	# stretched towards the low side, but never turned: the colours stay where they are
	var into := 1.02
	var b := Basis()
	for i in 3:
		if i != 1:
			var e := Vector3.RIGHT if i == 0 else Vector3.BACK
			b[i] = (along * along.dot(e) * t.z + across * across.dot(e) * t.w) * into
			b[i].y = b[i].x * slosh.x + b[i].z * slosh.y
	b.y = Vector3.UP * wide
	high = middle.y
	global_transform = Transform3D(b, middle)
	light(dt)
	mat.set_shader_parameter("depth", maxf(t.y - hollow.bottom, 0.002))
	_both("wide", wide)
	whirls = whirl_in(wide)
	_both("whirls", whirls)
	if it is Bucket:
		var x := it.global_basis.x
		mat.set_shader_parameter("staves", 14.0)
		mat.set_shader_parameter("boards", Vector2(x.x, x.z).normalized())
	mat.set_shader_parameter("deep", smoothstep(0.0, 0.35, (t.y - hollow.bottom) / maxf(hollow.brim.y - hollow.bottom, 0.001)))


func show_brew(b: Brew, dt: float) -> void:
	var c := b.colour()
	_both("plain", Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("cloud", b.cloud())
	var oily := smoothstep(0.5, 0.95, (float(b.parts.get("oil", 0.0)) + float(b.parts.get("dihn", 0.0))) / maxf(b.amount(), 0.01))
	mat.set_shader_parameter("oily", oily)
	mat.set_shader_parameter("thick", clampf(b.thick(), 0.0, 1.0))
	_both("alive", alive)
	_swims(b, dt)
	var any := false
	for i in RINGS:
		if rings[i].w > 0.0:
			rings[i].z += dt
			if rings[i].z > 1.6:
				rings[i].w = 0.0
			any = true
	_both("rings", rings)
	if lift > 0.001 or _burst < 1.0 or flow and flow.spoon.x < 5.0:
		_surge(dt)
	if flow == null:
		return
	_both("moving_colour", 1.0 if flow.fine else 0.0)
	if flow.fine:
		_both("dye", flow.picture())
		mat.set_shader_parameter("dot_size", 1.0 / flow.dots)
	_both("turn", flow.turn)
	_both("spoon", flow.spoon)
	_both("spoon_b", flow.spoon_b)
	_both("eddies", flow.eddies)
	_both("wells", flow.wells)
	var film := smoothstep(0.0, 0.0006, b.grease() * 1e-6 / (PI * wide * wide)) * (1.0 - oily)      # so thick the oil would lie on it, metres
	mat.set_shader_parameter("golden", film)
	var e := b.eye()
	mat.set_shader_parameter("fat_is", Vector3(e.r / Broths.EYE.r, e.g / Broths.EYE.g, e.b / Broths.EYE.b))
	_float_eyes(maxf(b.fat() * (1.0 - oily), film), film, dt)              # no eyes of fat in fat


## golden eyes of fat: they drift with the soup, run together, and a hard stir breaks them up again
func _float_eyes(fat: float, film: float, dt: float) -> void:
	var want := int(clampf(fat, 0.0, 1.0) * EYES)
	while _eyes.size() < want:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 0.9
		_eyes.append(Vector4(cos(a) * r, sin(a) * r, 0.005, _rng.randf_range(0.025, 0.07) * (1.0 + 1.5 * film)))
	if _eyes.size() > want:
		_eyes.resize(want)
	_drift.resize(EYES)
	_beat += 1
	var grow := 1.0 - exp(-dt * 1.8)
	for i in _eyes.size():
		var e := _eyes[i]
		var p := Vector2(e.x, e.y)
		var turn_ := (i + _beat) % 3 == 0
		if turn_:
			_drift[i] = flow.at(p)
		var was := p.length()
		p += _drift[i] * dt
		p = p.limit_length(was + dt * 0.12)                  # they go round, and only slowly outwards
		for j in (i if turn_ else 0):                       # they keep a little apart, or become one
			var o := _eyes[j]
			var d := p - Vector2(o.x, o.y)
			var l := d.length()
			if l < (e.z + o.z) * 0.92 and l > 0.001:
				if flow.busy < 0.15 and o.z < 0.12 + 0.06 * film and e.z < 0.05:
					_eyes[j].w = minf(sqrt(o.w * o.w + e.w * e.w), 0.10 + 0.09 * film)
					var a := _rng.randf() * TAU
					p = Vector2(cos(a), sin(a)) * _rng.randf_range(0.2, 0.9)
					e.z = 0.004
					e.w = _rng.randf_range(0.03, 0.07)
				else:
					p += d / l * dt * 0.75
		if flow.busy > 0.5 and e.w > 0.05:
			e.w = move_toward(e.w, 0.032, dt * 0.05)
		if p.length() > 0.93:
			p = p.normalized() * 0.93
		e.z = lerpf(e.z, e.w, grow)
		_eyes[i] = Vector4(p.x, p.y, e.z, e.w)
	var list := _eyes.duplicate()
	list.resize(EYES)
	mat.set_shader_parameter("eyes", list)
	mat.set_shader_parameter("eye_count", _eyes.size())


## how high the top stands at this place, in radii: the big shapes of soup.gdshader, for what floats on it
func high_at(q: Vector2, f: Flow) -> float:
	if f == null:
		return 0.0
	var whirl := clampf(f.turn * f.turn * 0.0085 * whirls, 0.0, 0.32)
	var h := whirl * (q.length_squared() - 0.45) - maxf(whirl * 0.55 - lip * 0.7, 0.0)
	for i in Flow.WELLS - 1:
		var w := f.wells[i]
		if w.z > 0.02:
			var d := Vector2(q.x - w.x, q.y - w.y).length_squared()
			h += w.z * 0.045 * exp(-d / (w.w * w.w + 0.001))
	return h
