extends Node3D
## The village's one bread oven: stone, clay and straw, a fire that never goes out, bread that has just come out of it. Nobody has to do anything here, it lives by itself; whoever
## steps before its mouth makes a draught, and it glows up. tools/art/village/bread_oven/make.py makes bread_oven.glb and its pictures. Village._own hangs it in.

const HERE := "res://village/bread_oven/"
const FROM := [11.0, 26.0]                                   # metres: from there on it wears its plainer shapes, see world/fineness.gd
const FIRE := Vector3(-0.32, 1.10, -0.36)                    # in the oven's own frame, as in things.py
const FLAMES := [[Vector3(-0.08, 0.02, -0.04), 0.62, 0.60], [Vector3(0.16, 0.0, -0.02), 0.48, 0.44], [Vector3(-0.02, -0.02, 0.17), 0.42, 0.30]]      # where, how wide, how high
const STEAM := [Vector3(0.80, 1.10, 2.00), Vector3(-0.80, 1.10, 2.05), Vector3(2.40, 0.95, 0.16), Vector3(2.30, 1.02, 0.40), Vector3(2.44, 0.95, -0.08), Vector3(0.05, 1.12, 1.95)]
var plainer := Fineness.new()
var _oven := ShaderMaterial.new()
var _straw := ShaderMaterial.new()
var _steam := ShaderMaterial.new()
var _awake := 0.0


func _ready() -> void:
	_oven.shader = preload("res://village/bread_oven/bread_oven.gdshader")
	_oven.set_shader_parameter("paint", load(HERE + "bread_oven.png"))
	_oven.set_shader_parameter("skin", load(HERE + "bread_oven_skin.png"))
	_straw.shader = preload("res://village/bread_oven/straw.gdshader")
	_straw.set_shader_parameter("paint", load(HERE + "straw.png"))
	add_child(plainer)
	var all: Node = (load(HERE + "bread_oven.glb") as PackedScene).instantiate()
	for n: MeshInstance3D in all.get_children():
		if String(n.name).contains("_L"):
			continue
		var one := _hang(MeshInstance3D.new(), String(n.name), _straw if n.name == "Straw" else _oven)
		one.mesh = n.mesh
		if not Clearing.all_near:
			plainer.add(one, [1, 2].map(func(k: int) -> Mesh: return (all.get_node("%s_L%d" % [n.name, k]) as MeshInstance3D).mesh), FROM)
	all.free()
	var fire := ShaderMaterial.new()
	fire.shader = preload("res://fire/flame.gdshader")
	fire.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
	var f := _hang(MultiMeshInstance3D.new(), "Flames", fire)
	f.multimesh = _many(FLAMES.size())
	for i in FLAMES.size():
		var e: Array = FLAMES[i]
		f.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(e[1], e[2], e[1])), FIRE + e[0]))
		f.multimesh.set_instance_custom_data(i, Color(1.0, 0.17 + 0.31 * i, 0.0, 0.0))
	f.visibility_range_end = 45.0
	_steam.shader = preload("res://village/bread_oven/steam.gdshader")
	_steam.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
	_steam.render_priority = 119                             # over the ink
	var s := _hang(MultiMeshInstance3D.new(), "Steam", _steam)
	s.multimesh = _many(STEAM.size() * 2)
	for i in STEAM.size() * 2:
		s.multimesh.set_instance_transform(i, Transform3D(Basis(), STEAM[i % STEAM.size()]))
		s.multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 1.0, 0.0, 0.0))
	s.custom_aabb = AABB(Vector3(-1.3, 0.8, -0.6), Vector3(4.2, 1.6, 3.2))
	s.visibility_range_end = 12.0


func lit(night: Night) -> void:
	for m in [_oven, _straw, _steam]:
		night.lit(m, Village.SPOT)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := to_local(cam.global_position)
	var near := 1.0 if Vector2(p.x, p.z - 2.6).length() < 1.5 and p.y < 2.6 else 0.0
	if near == _awake:
		return
	_awake = move_toward(_awake, near, dt / (0.7 if near > _awake else 2.5))
	_oven.set_shader_parameter("awake", _awake)
	_straw.set_shader_parameter("awake", _awake)


func _hang(one: GeometryInstance3D, called: String, m: Material) -> GeometryInstance3D:
	one.name = called
	one.material_override = m
	one.layers = 2
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(one)
	return one


func _many(n: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = QuadMesh.new()
	m.instance_count = n
	return m
