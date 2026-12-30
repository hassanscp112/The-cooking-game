extends Node3D
## What only the red canyon has: the picture of its layers for every rock, and the cloudburst.
##   land.own.raining = 1.0; land.show_hour(15.0)     rain; red water comes over the rim and the dry bed fills
##   land.own.blows = 0.3                              red dust over the ground, when it does not rain

const MANY := 1700
var land: Land
var raining := 0.0
var blows := 0.0
var snowing: float:                                          # what tests/lands.gd calls "weather" in every land
	get:
		return raining
	set(v):
		raining = v
var _rain := MeshInstance3D.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 8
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
	_rain.mesh = m
	_rain.material_override = land.mat("drops")
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.layers = 2
	add_child(_rain)
	var l: Texture2D = load(land.path("layers.png"))
	var r: Texture2D = load(land.path("runs.png"))
	var usual: Array = load((land.look.tiles as String).replace(".png", ".json")).data
	for one in land._all:
		one.set_shader_parameter("layers", l)
		one.set_shader_parameter("runs", r)
		one.set_shader_parameter("rocks_usual", Vector4(usual[5][0], usual[5][1], usual[6][0], usual[6][1]))


## before the hour goes to the paints: what the weather makes of it
func before(now: Dictionary) -> void:
	var s := raining
	_rain.visible = s > 0.01
	for n in land.get_children():
		if n is MeshInstance3D and String(n.name) == "flood":
			n.visible = s > 0.02
	var dull: Vector3 = now.up * 0.66 + now.sun * 0.06
	now.air = (now.air as Vector3).lerp(dull, s * 0.85)
	now.glow *= 1.0 - s
	now.sun *= 1.0 - 0.86 * s
	now.up *= 1.0 + 0.32 * s
	now.down *= 1.0 + 0.22 * s
	now.far = lerpf(now.far, 520.0, sqrt(s))
	land.sky.set_shader_parameter("hidden", minf(s * 1.4, 0.94))


func hour(_now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("full", raining)
		m.set_shader_parameter("blows", Vector3(0.86, -0.5, blows * (1.0 - raining)))
