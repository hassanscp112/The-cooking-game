extends Node3D
## What only the autumn land has: leaves that fall, gusts that shake more of them down, and mist that lies on the pond in the morning.
##   land.own.falls = 0.5                              how many leaves fall on a calm day, 0 to 1

const MANY := 900
var land: Land
var falls := 0.42
var _leaves: ShaderMaterial
var _t := 0.0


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
	var one := MeshInstance3D.new()
	one.mesh = m
	_leaves = land.mat("falling")
	_leaves.set_shader_parameter("over", load(land.path("falls.png")))
	one.material_override = _leaves
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.layers = 2
	add_child(one)


## the mist on the pond belongs to the morning, a little of it comes back at night
func hour(now: Dictionary) -> void:
	land.mat("veil").set_shader_parameter("thick", now.veil)
	if now.stars < 0.5:                                      # a low sun is gold and not white
		var low := smoothstep(1.35, 0.75, now.sun.y / maxf(now.sun.x, 0.001) * 1.5)
		land.sky.set_shader_parameter("disc", Vector3(1.0, 0.95, 0.80).lerp(Vector3(1.0, 0.80, 0.62), low) * minf(now.sun.length(), 1.0) * 1.12)


func _process(dt: float) -> void:
	_mirror()
	_t += dt
	var gust := pow(maxf(sin(_t * 0.31) * 0.6 + sin(_t * 0.13 + 1.0) * 0.5, 0.0), 2.0)
	_leaves.set_shader_parameter("much", falls * (0.55 + 0.9 * gust))
	if land.ink:                                             # crowns are nothing but small leaves: ink round every one of them would make them black
		land.ink.set_shader_parameter("fade_start", 5.0)
		land.ink.set_shader_parameter("fade_end", 14.0)
		land.ink.set_shader_parameter("crease_fade_start", 3.5)
		land.ink.set_shader_parameter("crease_fade_end", 9.0)


## the pond's mirror costs as much as half a picture: it rests while nobody sees the water
func _mirror() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or land.glass == null:
		return
	var p := cam.global_position
	var sees := false
	if Vector2(p.x + 74.0, p.z + 16.0).length() < (260.0 if p.y > 14.0 else 140.0):      # from further off it lies hidden behind the wood
		var ways := cam.get_frustum()
		sees = true
		for w: Plane in ways:                                # the box round the pond lies wholly outside one side of what the eye sees
			var out := true
			for i in 8:
				var c := Vector3(-134.0 if i & 1 else -14.0, 0.5 if i & 2 else 0.0, -94.0 if i & 4 else 62.0)
				out = out and w.is_point_over(c)
			sees = sees and not out
	land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if sees else SubViewport.UPDATE_DISABLED
