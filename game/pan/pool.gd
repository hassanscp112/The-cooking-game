class_name PanPool
extends MeshInstance3D
## What stands in the pan: a film of oil as thin as paper, or a finger of it. It lies level in the world, so it runs to the low side
## when the pan is tipped, swings back, and leaves the higher spots of the hammered iron dry when there is only little of it.

const RINGS := 11
const SPOKES := 30
const MOST := 0.95               # it never leans more than this, metres a metre
const FIZZ := 20                 # so many pieces of food can bubble in it at once
static var _nets := {}

var ml := 0.0
var up := Vector3.UP             # its own idea of up, in the pan's space: it swings
var high := 0.0                  # how high it stands over the pan's middle
var mat := ShaderMaterial.new()
var _v := Vector2.ZERO
var _t: Tumble
var _at := PackedVector3Array()  # places all over the inside of the pan
var _area := PackedFloat32Array()     # and how much of it each stands for, square metres
var _was := Vector4(-1, 0, 0, 0)
var _fizz := PackedVector4Array()
var _ring := Vector4(0, 0, 9, 0)
var _trail := Vector3.ZERO       # leans x and z, y: how high. It stays behind when the oil runs off
var _dome := Vector2.ZERO        # how high it piles up in the middle, metres, and how fast
var _roll := Vector2.ZERO        # one wave from side to side
var _roll_way := Vector2.RIGHT


func _init(t: Tumble) -> void:
	_t = t
	if not _nets.has(t.brim):
		_nets[t.brim] = _net(t)
	mesh = _nets[t.brim]
	mat.shader = preload("res://pan/pool.gdshader")
	mat.render_priority = 100                                  # steam and splashes come after it
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false
	_fizz.resize(FIZZ)
	var line := PackedVector2Array([Vector2(0.0, t.ground(0.0).x)])
	for w: Array in t.wall:
		if w[0] > 0.0:
			line.append(Vector2(w[0], w[1]))
	while line.size() < 8:
		line.append(line[-1] + Vector2(0.001, 0.001))
	mat.set_shader_parameter("wall", line)
	var from := 0.0
	for k in 8:
		var to := (t.brim.x - 0.001) * (k + 1.0) / 8.0
		var r := sqrt((from * from + to * to) * 0.5)
		for s in 12:
			var a := TAU * (s + 0.5 * (k % 2)) / 12.0
			_at.append(_floor(t, cos(a) * r, sin(a) * r))
			_area.append(PI * (to * to - from * from) / 12.0)
		from = to


## hammered iron is never quite flat: a spoonful of oil lies on it in bays and tongues. The same line as in iron.gdshaderinc
static func _floor(t: Tumble, x: float, z: float) -> Vector3:
	return Vector3(x, t.ground(sqrt(x * x + z * z)).x + uneven(x, z), z)


static func uneven(x: float, z: float) -> float:
	return 0.00030 * sin(x * 41.0 + 1.3 + 1.4 * sin(z * 23.0)) * sin(z * 37.0 + 0.4) + 0.00021 * sin(x * 67.0 - z * 58.0 + 2.0) + 0.00008 * sin(x * 131.0 + 2.2 * sin(z * 87.0))


static func _net(t: Tumble) -> ArrayMesh:
	var v := PackedVector3Array([_floor(t, 0, 0)])
	var i := PackedInt32Array()
	for k in RINGS:
		var r := (t.brim.x - 0.001) * pow((k + 1.0) / RINGS, 0.8)
		for s in SPOKES:
			var a := TAU * (s + 0.5 * (k % 2)) / SPOKES
			v.append(_floor(t, cos(a) * r, sin(a) * r))
	for s in SPOKES:
		i.append_array([0, 1 + s, 1 + (s + 1) % SPOKES])
	for k in RINGS - 1:
		for s in SPOKES:
			var a := 1 + k * SPOKES + s
			var b := 1 + k * SPOKES + (s + 1) % SPOKES
			var c := a + SPOKES
			var d := b + SPOKES
			i.append_array([a, c, b, b, c, d] if k % 2 == 0 else [a, c, d, a, d, b])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_INDEX] = i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	var far := t.brim.x + 0.02
	out.custom_aabb = AABB(Vector3(-far, -0.02, -far), Vector3(far * 2.0, 0.12, far * 2.0))
	return out


## how deep it is there, metres; the place is one in the pan
func depth(x: float, z: float) -> float:
	if ml < 0.5:
		return 0.0
	return maxf(0.0, high - (up.x * x + up.z * z) / up.y - _t.ground(sqrt(x * x + z * z)).x)


## how high its top is at a place in the world
func top(p: Vector3) -> float:
	var l := _t.now.affine_inverse() * p
	return (_t.now * Vector3(l.x, high - (up.x * l.x + up.z * l.z) / up.y, l.z)).y


func ring(p: Vector3, strong: float) -> void:
	var l := _t.now.affine_inverse() * p
	_ring = Vector4(l.x, l.z, 0.0, strong)


## `push`: how the pan is being moved, metres a second squared, in the world
func frame(pan: Transform3D, now_ml: float, push: Vector3, dt: float) -> void:
	ml = now_ml
	visible = ml >= 0.5
	_ring.z += dt
	if not visible:
		_been = false
		return
	var want := (Vector3.UP * 9.8 + push.limit_length(14.0)) * pan.basis
	var weighs := clampf(want.y / 9.8, 0.0, 1.5)              # while the pan drops away under it, nothing pulls it anywhere: it drifts on
	var goal := (Vector2(want.x, want.z) / maxf(want.y, 4.0)).limit_length(1.0)
	var now := Vector2(up.x, up.z) / up.y
	var slow := 1.0 - 0.6 * (1.0 - smoothstep(4.0, 60.0, ml))      # a film creeps, a finger of it swings
	for k in 2:
		_v += ((goal - now) * 125.0 * slow * weighs - _v * 8.0) * dt * 0.5
		now += _v * dt * 0.5
		if now.length() > MOST:                                # as far up the wall as it gets: it turns round
			now = now.limit_length(MOST)
			_v -= now.normalized() * maxf(0.0, _v.dot(now.normalized())) * 1.25
	up = Vector3(now.x, 1.0, now.y).normalized()
	var is_ := Vector4(ml, now.x, now.y, 0)
	if absf(ml - _was.x) > 0.2 or absf(now.x - _was.y) > 0.0004 or absf(now.y - _was.z) > 0.0004:
		_was = is_
		_stand(now)
	global_transform = pan
	_waves(goal - now, push.y, minf(1.0, ml / 25.0), dt)
	var there := Vector3(now.x, high, now.y)
	var back := 1.0 - exp(-dt * (30.0 if not _been else 1.3))
	_been = true
	_trail = _trail.lerp(there, back)
	mat.set_shader_parameter("level", there)
	mat.set_shader_parameter("trail", _trail)
	mat.set_shader_parameter("swell", Vector4(_dome.x, _roll.x, _roll_way.x, _roll_way.y))
	mat.set_shader_parameter("ring", _ring)


var _been := false


## what a flat level can't show: thrown up it piles up in the middle and falls back, and a push sends one wave across
func _waves(off: Vector2, up_: float, full: float, dt: float) -> void:
	dt = minf(dt, 0.05)
	if off.length() > 0.12:
		var way := off.normalized()
		_roll_way = way if _roll_way.dot(way) < 0.0 and absf(_roll.x) < 0.0004 else _roll_way.lerp(way * signf(_roll_way.dot(way) + 0.001), minf(1.0, dt * 9.0)).normalized()
	for k in 2:
		var d := dt * 0.5
		_dome.y += (-up_ * 0.055 * full - _dome.x * 420.0 - _dome.y * 7.5) * d
		_dome.x = clampf(_dome.x + _dome.y * d, -0.007 * full, 0.010 * full)
		_roll.y += (off.dot(_roll_way) * 0.95 * full - _roll.x * 620.0 - _roll.y * 6.5) * d
		_roll.x = clampf(_roll.x + _roll.y * d, -0.005 * full, 0.005 * full)


## how high it has to stand so that all of it finds room
func _stand(lean: Vector2) -> void:
	var goal := ml * 1e-6
	var h := high
	for k in 7:
		var had := 0.0
		var wet := 0.0
		var lowest := INF
		for i in _at.size():
			var p := _at[i]
			var d := h - lean.x * p.x - lean.y * p.z - p.y
			lowest = minf(lowest, h - d)
			if d > 0.0:
				had += d * _area[i]
				wet += _area[i]
		if wet <= 0.0:                                         # below all of it: it would stay there, nobody sees any fat in a pan carried about
			h = lowest + 0.002
			continue
		var more := (goal - had) / wet
		h += clampf(more, -0.02, 0.02)
		if absf(more) < 0.00002:
			break
	high = h


## colour, how much one sees through it, how hot (0 still, 1 shimmers) and what bubbles: [x, z, radius, how strongly], in the pan
func look(c: Color, cloud: float, hot: float, fizz: Array[Vector4], water: float, specks := 0.0, sauce := 0.0) -> void:
	mat.set_shader_parameter("specks", specks)
	mat.set_shader_parameter("sauce", sauce)
	mat.set_shader_parameter("tint", c)
	mat.set_shader_parameter("cloud", cloud)
	mat.set_shader_parameter("hot", hot)
	mat.set_shader_parameter("water", water)
	var n := mini(fizz.size(), FIZZ)
	for i in n:
		_fizz[i] = fizz[i]
	mat.set_shader_parameter("fizz", _fizz)
	mat.set_shader_parameter("fizzes", n)
