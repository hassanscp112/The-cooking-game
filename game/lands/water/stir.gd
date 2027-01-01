class_name Stir
extends Node
## Water that answers to what touches it: bow waves, rings, a wake with its two arms. It lies on top of the big waves of waves.gd, in a square round the eye.
##   var s := Stir.new(sea); add_child(s)      OpenSea has one by itself: sea.stir
##   s.touch(key, still, way, half_long, half_wide, deep)      every frame, for each thing that stands in the water (at most 6). deep 0: it has left it
##   s.feed(material)                          any material whose shader includes sheet.gdshaderinc
## Two small pictures that work each other out in turn, two steps for every picture one sees. No compute shaders.

const DOTS := 256
const WIDE := 64.0                                           # metres from side to side
const FAST := 2.3                                            # m/s: a ring runs so fast. A boat that is faster draws a V
const MOST := 6
var on := true
var _views: Array[SubViewport] = []
var _mats: Array[ShaderMaterial] = []
var _fed: Array[ShaderMaterial] = []
var _from := Vector2.INF
var _touched := {}                                           # key: [now, was, body]


func _ready() -> void:
	process_priority = 50                                    # after everything that floats has moved
	for i in 2:
		var v := SubViewport.new()
		v.size = Vector2i(DOTS, DOTS)
		v.use_hdr_2d = true                                  # heights below zero, and finer than 1 / 255
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var r := ColorRect.new()
		r.size = Vector2(DOTS, DOTS)
		var m := ShaderMaterial.new()
		m.shader = preload("res://lands/water/stir.gdshader")
		m.set_shader_parameter("wide", WIDE)
		r.material = m
		v.add_child(r)
		add_child(v)
		_views.append(v)
		_mats.append(m)
	for i in 2:
		_mats[i].set_shader_parameter("last", _views[1 - i].get_texture())


func feed(m: ShaderMaterial) -> void:
	_fed.append(m)


func touch(key: Variant, still: Vector2, way: Vector2, half_long: float, half_wide: float, deep: float) -> void:
	var now := Vector4(still.x, still.y, way.x, way.y)
	if not _touched.has(key) or Vector2(_touched[key][0].x, _touched[key][0].y).distance_to(still) > 3.0:
		_touched[key] = [now, now, Vector4(half_long, half_wide, deep, deep)]
		return
	var t: Array = _touched[key]
	t[1] = t[0]
	t[0] = now
	t[2] = Vector4(half_long, half_wide, maxf(deep, 0.0), t[2].z)


## round this place, dt seconds later
func step(eye: Vector2, dt: float) -> void:
	if not is_inside_tree() or _mats.is_empty():
		return
	var cell := WIDE / DOTS
	var at := ((eye - Vector2.ONE * WIDE * 0.5) / cell).round() * cell
	var gone := Vector2.ONE * 9.0 if _from == Vector2.INF else (at - _from) / WIDE
	_from = at
	dt = clampf(dt, 0.004, 0.05) * 0.5
	var near := []
	for k: Variant in _touched:
		if Vector2(_touched[k][0].x, _touched[k][0].y).distance_to(eye) < WIDE * 0.5 and near.size() < MOST:
			near.append(_touched[k])
	for i in 2:
		var m := _mats[i]
		m.set_shader_parameter("gone", gone if i == 0 else Vector2.ZERO)
		m.set_shader_parameter("from", at)
		m.set_shader_parameter("dt", dt)
		m.set_shader_parameter("runs", minf(pow(FAST * dt / cell, 2.0), 0.24))
		var a := PackedVector4Array()
		var b := PackedVector4Array()
		var c := PackedVector4Array()
		for t: Array in near:                                # half of the way in the first step, the other half in the second
			var mid: Vector4 = (t[0] + t[1]) * 0.5
			var z: float = (t[2].z + t[2].w) * 0.5
			a.append(mid if i == 0 else t[0])
			b.append(t[1] if i == 0 else mid)
			c.append(Vector4(t[2].x, t[2].y, z if i == 0 else t[2].z, t[2].w if i == 0 else z))
		for p: PackedVector4Array in [a, b, c]:
			p.resize(MOST)
		m.set_shader_parameter("now", a)
		m.set_shader_parameter("was", b)
		m.set_shader_parameter("body", c)
		m.set_shader_parameter("many", near.size())
	for m in _fed:
		m.set_shader_parameter("stir", _views[1].get_texture())
		m.set_shader_parameter("stir_at", Vector4(at.x, at.y, 1.0 / WIDE, 1.0 if on else 0.0))
