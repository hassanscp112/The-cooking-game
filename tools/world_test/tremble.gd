extends Node
## What single precision does to hands and things close to the eye, far away from the engine's zero. Lies as tests/tremble.gd in a copy of game/.
##   godot res://tests/tremble.tscn -- OUT FAR FRAMES   draws FRAMES pictures FAR metres east of zero; the same with FAR 0 is how it should look
## The hand hangs on the eye, so in the picture it may not move at all. The board stands on the ground while the eye goes by slowly, so it may only glide.

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	var far := float(a[1])
	add_child(view)
	view.view.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.32, 0.36, 0.34)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.78, 0.9)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	world.add_child(sun)
	world.add_child(cam)
	cam.near = 0.05
	cam.fov = 64.0
	cam.make_current()
	view.use_camera(cam)
	var mid := Vector3(far, 0.0, far * 0.37)
	_box(mid + Vector3(0, 0.80, -0.55), Vector3(1.5, 0.06, 0.62), Color(0.30, 0.20, 0.13))
	_box(mid + Vector3(0.02, 0.85, -0.50), Vector3(0.46, 0.03, 0.27), Color(0.55, 0.40, 0.25))
	for i in 9:                                               # slices
		_box(mid + Vector3(-0.15 + i * 0.016, 0.885, -0.52), Vector3(0.006, 0.05, 0.05), Color(0.80, 0.33, 0.16), 0.2)
	for i in 5:
		_ball(mid + Vector3(-0.50 + i * 0.09, 0.868, -0.62 - 0.02 * (i % 2)), 0.036, Color(0.72, 0.16, 0.12))
	_box(mid + Vector3(0, -0.02, -6), Vector3(40, 0.04, 40), Color(0.26, 0.33, 0.17))
	var hand: Node3D = (load("res://assets/hands/hand_right.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		m.material_override = Paint.mat("res://assets/hands/hand.png")
		m.extra_cull_margin = 2.0
	cam.add_child(hand)
	hand.transform = Transform3D(Basis.from_euler(Vector3(0.5, 0.35, 0.1)), Vector3(0.16, -0.17, -0.42))
	var many := int(a[2])
	for i in many + 4:
		var t := i / 30.0                                       # one goes by at 12 cm a second and breathes
		cam.position = mid + Vector3(-0.24 + 0.12 * t, 1.38 + 0.004 * sin(t * 2.0), 0.02)
		cam.rotation = Vector3(-0.62, 0.0, 0.0)
		await RenderingServer.frame_post_draw
		if i >= 4:
			view.view.get_texture().get_image().save_png(a[0].path_join("%03d.png" % (i - 4)))
	get_tree().quit()


func _box(at: Vector3, size: Vector3, c: Color, turn := 0.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	_thing(b, at, c).rotation.y = turn


func _ball(at: Vector3, r: float, c: Color) -> void:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	_thing(b, at, c)


func _thing(m: Mesh, at: Vector3, c: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = 1.0
	s.metallic_specular = 0.0
	n.material_override = s
	world.add_child(n)
	n.position = at
	return n
