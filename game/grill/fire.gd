class_name GrillFire
extends PanCoals
## The bowl of glowing coals under the grate. It always burns, like the one under the pan. Fierce in the middle, gentle along its rim: see Grate.far_heat()

const HIGH := 0.800              # so high lies the grate; the same numbers are in tools/art/grill.py
const BED := 0.236               # the coals reach so far from the middle
const SHELF := Rect2(-0.905, -0.250, 0.560, 0.500)
const SHELF_HIGH := 0.790
const LUMP := 54                 # corners of one lump, see Embers._heap()

var licks: Array = []            # since the last frame: [where in my space, how high, 0 to 1], what the flames under the food do
var _mm := MultiMeshInstance3D.new()
var _high := PackedFloat32Array()
var _flare := 0.0


func _body() -> void:
	tall = HIGH
	glow = 1.5
	var s := Paint.part(Grill.FILE, "Stand")
	s.material_override = Grill.stuff()
	s.layers = 2
	add_child(s)
	_light.position = Vector3(0, 0.73, 0)
	_light.omni_range = 0.75
	_solid([[Vector3(0, 0.395, 0), 0.298, 0.79], [Vector3(-0.625, 0.776, 0), Vector3(0.280, 0.014, 0.250)], [Vector3(-0.840, 0.38, 0), Vector3(0.030, 0.38, 0.215)],
		[Vector3(-0.889, 1.00, 0.232), Vector3(0.009, 0.21, 0.009)], [Vector3(-0.752, 1.125, 0.206), Vector3(0.042, 0.055, 0.042)]])      # the iron that carries the lantern, and that
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 6
	mm.visible_instance_count = 0
	_mm.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", Vector2(20, 26))
	_mm.material_override = m
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	add_child(_mm)
	_high.resize(6)


## the lumps of all fires here, laid over the whole bowl, higher in the middle
func _coals() -> Mesh:
	var a := Embers._heap().surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
	var lumps := v.size() / LUMP
	var all := int(lumps * 1.6)
	var ov := PackedVector3Array()
	var oc := PackedColorArray()
	var on := PackedVector3Array()
	var ou := PackedVector2Array()
	for i in all:
		var from := (i % lumps) * LUMP
		var mid := Vector3.ZERO
		for k in LUMP:
			mid += v[from + k] / LUMP
		var r := BED * sqrt((i + 0.4) / all)
		var at := Vector3(cos(i * 2.39996) * r, 0.0, sin(i * 2.39996) * r)
		at.y = maxf(0.600 + 0.022 * (1.0 - r / BED), 0.612 + 1.15 * maxf(0.0, r - 0.170)) + 0.006 * sin(i * 1.7)
		var turn := Basis(Vector3.UP, i * 1.3) * Basis(Vector3.RIGHT, 0.5 * sin(i * 2.1)) * 1.22
		for k in LUMP:
			ov.append(turn * (v[from + k] - mid) + at)
			on.append((turn * n[from + k]).normalized() if n else Vector3.UP)
			oc.append(c[from + k])
			if uv:
				ou.append(uv[from + k])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = ov
	b[Mesh.ARRAY_NORMAL] = on
	b[Mesh.ARRAY_COLOR] = oc
	if ou:
		b[Mesh.ARRAY_TEX_UV] = ou
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return m


func frame(dt: float) -> void:
	super(dt)
	licks.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
	var n := 0
	var most := 0.0
	for i in 6:
		var want: float = licks[i][1] if i < licks.size() else 0.0
		_high[i] = lerpf(_high[i], want, 1.0 - exp(-dt * (9.0 if want > _high[i] else 3.0)))
		if _high[i] > 0.06 and i < licks.size():
			var s := 0.5 + 0.5 * _high[i]
			var p: Vector3 = licks[i][0]
			_mm.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(0.13 * s, 0.21 * s, 0.13 * s)), Vector3(p.x, 0.635, p.z)))
			n += 1
			most = maxf(most, _high[i])
	licks.clear()
	_mm.multimesh.visible_instance_count = n
	_flare = lerpf(_flare, most, 1.0 - exp(-dt * 8.0))
	_light.light_energy = 0.62 + 0.05 * sin(_t * 2.1 + 2.0) + 0.03 * sin(_t * 5.3) + _flare * (0.8 + 0.25 * sin(_t * 17.0))


## how high the flames are that the fat makes
func flare() -> float:
	return _flare


## 0 to 1, see cooking/heat.gd. Along the hoop it is gentler, but that the grate works out for everything that lies on it
func at(p: Vector3, facing := Vector3.ZERO) -> float:
	var d := to_local(p)
	var far := Vector2(d.x, d.z).length()
	if d.y < 0.5 or d.y > HIGH + 0.6 or far > 0.5:
		return 0.0
	return (1.0 - smoothstep(0.25, 0.42, far)) * (1.0 - smoothstep(0.05, 0.40, d.y - HIGH)) * Heat.seen(facing, global_basis * Vector3(-d.x * 0.5, 0.63 - d.y, -d.z * 0.5)) * 0.95
