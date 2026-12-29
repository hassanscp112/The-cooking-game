extends Node3D
## What only the snow land has: falling snow, and the weather that comes with it.
##   land.own.snowing = 0.7; land.show_hour(16.0)      how hard it snows, 0 to 1: the mountains go, the light gets flat
##   land.own.blows = 0.6                              how much loose snow the wind drives over the ground

const MANY := 1500
var land: Land
var snowing := 0.0
var blows := 0.55
var _flakes := ShaderMaterial.new()
var _one := MeshInstance3D.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var luck := PackedVector2Array()
	var t := PackedInt32Array()
	for i in MANY:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var l := Vector2(g.randf(), float(i) / MANY)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p)
			uv.append(c)
			luck.append(l)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = luck
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	_one.mesh = m
	_one.material_override = land.mat("flakes")
	_flakes = _one.material_override
	_flakes.set_shader_parameter("open_map", load(land.path("near_faces.png")))
	_one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_one.layers = 2
	add_child(_one)


## before the hour goes to the paints: what the weather makes of it
func before(now: Dictionary) -> void:
	var s := snowing
	_one.visible = s > 0.01
	var dull: Vector3 = now.up * 0.80 + now.sun * 0.10
	now.air = (now.air as Vector3).lerp(dull, s * 0.8)
	now.glow *= 1.0 - s
	now.sun *= 1.0 - 0.85 * s
	now.up = (now.up as Vector3).lerp(now.up * 0.9 + Vector3(0.03, 0.03, 0.03), s)
	now.far = lerpf(now.far, 260.0, pow(s, 0.35))
	now.mist *= 1.0 - s
	land.sky.set_shader_parameter("hidden", minf(s * 1.5, 0.96))


func hour(_now: Dictionary) -> void:
	_flakes.set_shader_parameter("much", snowing)
	for m in land._all:
		m.set_shader_parameter("blows", Vector3(0.86, -0.5, blows))
