extends Node
## What the two eyes of a headset would see, side by side, without a headset: the engine's own phone headset, with straight lenses.
## The project needs xr/shaders/enabled=true for this (see tools/vr/README.md).   godot res://tests/eyes.tscn -- OUT_DIR "NAME X Y Z YAW PITCH; ..." [which of Glasses.LOOKS] [fps]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var main := VrMain.new()
	var src := VrSource.new()
	src.head_seen = true
	main.source = src
	main.name = "Main"
	add_child(main)
	while main.warming():
		await get_tree().process_frame
	main.start()
	await get_tree().create_timer(0.3).timeout
	var xr := XRServer.find_interface("Native mobile") as MobileVRInterface
	print("both eyes: ", xr.initialize())
	xr.k1 = 0.0
	xr.k2 = 0.0
	xr.oversample = 1.0
	XRServer.primary_interface = xr
	var room := XROrigin3D.new()
	var eyes := XRCamera3D.new()
	eyes.near = 0.05
	eyes.far = 70.0
	room.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	room.add_child(eyes)
	add_child(room)
	main.view.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for c in find_children("*", "CanvasLayer", true, false) + find_children("*", "Control", true, false):
		c.visible = false
	main.view.visible = false
	var look: Array = Glasses.LOOKS[int(a[2]) if a.size() > 2 else 0]
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if look[1] else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = look[0]
	get_viewport().use_xr = true
	eyes.make_current()
	main.view.use_camera(eyes)
	for s in a[1].split(";"):
		var w := s.strip_edges().split(" ", false)
		var b := Basis(Vector3.UP, deg_to_rad(float(w[4]))) * Basis(Vector3.RIGHT, deg_to_rad(float(w[5])))
		var at := Transform3D(b, Vector3(float(w[1]), float(w[2]), float(w[3])))
		for i in 4:
			room.global_transform = at * eyes.transform.affine_inverse()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		OS.execute("import", ["-window", "root", a[0].path_join(w[0] + ".png")])      # the window: a texture only gives back the left eye
		print("picture ", w[0])
	get_tree().quit()
