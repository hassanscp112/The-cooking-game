class_name FishLine
extends MeshInstance3D
## The line between the rod's tip and what is on it: a string of a few points that hangs, swings and lies on the water.
## A string only pulls. It is drawn as one ribbon that the graphics card lays through the points.

const N := 12
const ROWS := 34
static var _ribbon: ArrayMesh
var at := PackedVector3Array()           # first the tip, last the end
var long := 0.7                          # metres of it that are out
var end_w := 0.12                        # how easily the string moves its end: a hood 0.12, a fish 0.02
var calm := 0.9                          # how soon it stops swinging
var led := false                         # the end is where `end` says, not where it falls to
var end := Vector3.ZERO
var _was := PackedVector3Array()
var _h := 1.0 / 60.0
var _m := ShaderMaterial.new()


func _init() -> void:
	at.resize(N)
	_was.resize(N)
	if _ribbon == null:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in ROWS:
			for s: float in [-1.0, 1.0]:
				v.append(Vector3(i * 0.01, s * 0.01, 0))
				uv.append(Vector2(i * (N - 1.0) / (ROWS - 1.0), s))
			if i:
				var k := i * 2
				ix.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = ix
		_ribbon = ArrayMesh.new()
		_ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = _ribbon
	_m.shader = preload("res://fishing/line.gdshader")
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true


## hangs straight down from here, quite still
func lay(tip: Vector3) -> void:
	for i in N:
		at[i] = tip + Vector3.DOWN * long * i / (N - 1.0)
	_was = at.duplicate()


## the end gets a push, metres a second
func push(v: Vector3) -> void:
	_was[N - 1] -= v * _h


func speed() -> Vector3:
	return (at[N - 1] - _was[N - 1]) / _h


## one drawn frame. `water`: the height nothing sinks below out there, `floor_y` the same right under the tip
func step(dt: float, tip: Vector3, low: float) -> void:
	var h := clampf(dt, 0.004, 0.034)
	var k := h / _h * exp(-calm * h)
	_h = h
	if tip.distance_to(at[0]) > 3.0:                         # it was somewhere else a moment ago
		lay(tip)
	var fall := Vector3.DOWN * 9.8 * h * h
	for i in range(1, N):
		var p := at[i]
		at[i] = p + (p - _was[i]) * k + fall
		_was[i] = p
	at[0] = tip
	_was[0] = tip
	if led:
		at[N - 1] = end
	var seg := long / (N - 1.0)
	for turn in 5:
		for i in N - 1:
			var d := at[i + 1] - at[i]
			var l := d.length()
			if l <= seg or l < 0.0001:
				continue
			var a := 0.0 if i == 0 else 1.0
			var b := 1.0 if i + 1 < N - 1 else 0.0 if led else end_w
			if a + b > 0.0:
				d *= (l - seg) / l / (a + b)
				at[i] += d * a
				at[i + 1] -= d * b
	for i in range(1, N):
		if not led:                                          # it never gets longer, however hard it is thrown about
			var d := at[i] - tip
			if d.length() > seg * i:
				at[i] = tip + d.normalized() * seg * i
		if at[i].y < low and not (led and i == N - 1):
			at[i].y = low
			_was[i] = at[i].lerp(_was[i], 0.7)
			_was[i].y = low


func show_it(upto := 11.0, tint := Color(0.66, 0.60, 0.46)) -> void:
	_m.set_shader_parameter("pts", at)
	_m.set_shader_parameter("last", upto)
	_m.set_shader_parameter("tint", tint)
	var box := AABB(at[0], Vector3.ZERO)
	for p in at:
		box = box.expand(p)
	custom_aabb = box.grow(0.05)
