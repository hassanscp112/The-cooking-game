class_name Embers
extends Node3D
## For now: a flat iron pan of embers on three feet that carries the test pot. The real pot will hang over the fire;
## then only `under()` has to say how hot it is there.

const AT := Vector3(0.0, Kitchen.TOP, -0.22)
const TALL := 0.052
const WIDE := 0.205
const ASIDE := 0.10              # a pot this far out of the middle gets half the heat
var _bed := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _t := 0.0


func _ready() -> void:
	position = AT
	var iron := ShaderMaterial.new()
	iron.shader = preload("res://look/world.gdshader")
	iron.set_shader_parameter("paint", preload("res://liquid/art/iron.png"))
	iron.set_shader_parameter("tint", Color(0.34, 0.31, 0.30))
	var all := SurfaceTool.new()                             # pan, lugs and feet are drawn in one go
	all.append_from(_lathe([Vector2(0.0, 0.012), Vector2(0.13, 0.012), Vector2(0.185, 0.020), Vector2(WIDE, 0.044), Vector2(WIDE + 0.006, 0.043), Vector2(0.190, 0.012), Vector2(0.13, 0.004), Vector2(0.0, 0.004)], 24), 0, Transform3D())
	all.index()                                              # the boxes are numbered, so it has to be too, or it is left out
	for i in 3:                                              # three lugs carry the pot, three feet the pan
		var a := TAU * i / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		for part in [[Vector3(0.026, TALL - 0.006, 0.030), d * 0.118 + Vector3.UP * (TALL * 0.5 + 0.004)], [Vector3(0.024, 0.014, 0.024), d * 0.165 + Vector3.UP * 0.006]]:
			var b := BoxMesh.new()
			b.size = part[0]
			all.append_from(b, 0, Transform3D(Basis(Vector3.UP, -a), part[1]))
	var pan := MeshInstance3D.new()
	pan.mesh = all.commit()
	pan.material_override = iron
	add_child(pan)
	_bed.shader = preload("res://liquid/coals.gdshader")
	_bed.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var bed := MeshInstance3D.new()
	bed.mesh = _heap()
	bed.material_override = _bed
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.42
	_light.light_cull_mask = 1
	_light.omni_attenuation = 1.2
	_light.light_energy = 0.3
	_light.position = Vector3(0, 0.035, 0)
	add_child(_light)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = WIDE
	s.height = TALL
	c.shape = s
	c.position.y = TALL * 0.5
	body.add_child(c)
	add_child(body)


static func _lathe(line: Array, around: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		for k in around:
			var t0 := TAU * k / around
			var t1 := TAU * (k + 1) / around
			var q := [Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x), Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x), Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x), Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)]
			for n: int in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = q[n]
				if a.x == 0.0 and n == 1 or b.x == 0.0 and n == 3:
					pass
				st.set_uv(Vector2(v.x, v.z) * 2.4 + Vector2(0.5, 0.5 + v.y * 2.0))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## lumps of coal round the pot, higher in the middle of the ring
static func _heap() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lump := func(at: Vector3, r: float) -> void:
		var pts := []
		var turn := Basis.from_euler(Vector3(rng.randf() * 0.7, rng.randf() * TAU, rng.randf() * 0.7))
		for k in 6:                                          # a crooked block: six corners round the middle, a top
			var a := TAU * k / 6.0
			pts.append(at + turn * Vector3(cos(a) * r * rng.randf_range(0.8, 1.15), rng.randf_range(-0.2, 0.35) * r, sin(a) * r * rng.randf_range(0.65, 1.0)))
		var top := at + turn * Vector3(rng.randf_range(-0.3, 0.3) * r, r * rng.randf_range(0.6, 0.85), rng.randf_range(-0.3, 0.3) * r)
		var u := Vector2(rng.randf(), rng.randf()) * 0.7
		for k in 6:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[(k + 1) % 6]
			var a2 := Vector3(a.x, 0.012, a.z)
			var b2 := Vector3(b.x, 0.012, b.z)
			for t in [[top, a, b], [a, a2, b2], [a, b2, b]]:
				for v: Vector3 in t:
					st.set_color(Color(clampf((v.y - 0.012) / 0.034, 0, 1), rng.randf(), 0))
					st.set_uv(u + Vector2(v.x - at.x, v.z - at.z + v.y - at.y) * 5.0)
					st.add_vertex(v)
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf() * 0.1
		lump.call(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.155, 0.178) + Vector3.UP * 0.026, rng.randf_range(0.016, 0.025))
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf() * 0.2
		lump.call(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.10, 0.135) + Vector3.UP * 0.024, rng.randf_range(0.018, 0.026))
	st.generate_normals()
	return st.commit()


func frame(dt: float) -> void:
	_t += dt
	_light.light_energy = 0.30 + 0.04 * sin(_t * 2.3) + 0.03 * sin(_t * 5.9 + 1.0)


## how hot a vessel gets where it stands, 0 to 1
func under(v: Item) -> float:
	var d := Vector2(v.global_position.x - AT.x, v.global_position.z - AT.z).length()
	return 1.0 - smoothstep(0.03, 0.17, d) if v.global_position.y - AT.y < TALL + 0.05 and v.global_position.y > AT.y else 0.0


## what spilled soup meets here
func high(p: Vector3) -> float:
	return 0.03 if Vector2(p.x - AT.x, p.z - AT.z).length() < WIDE else 0.0
