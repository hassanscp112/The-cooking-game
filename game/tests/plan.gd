extends Node3D
## The place seen straight from above like a floor plan: no fog, cut off at a height, so roofs and crowns are gone.
##   godot res://tests/plan.tscn -- OUT.png [METRES_WIDE] [CUT_HEIGHT] [plain|-] [MIDDLE_X MIDDLE_Z]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var wide := float(a[1]) if a.size() > 1 else 24.0
	var cut := float(a[2]) if a.size() > 2 else 2.0
	Clearing.all_near = true                                 # nothing hidden because the eye is far up
	var place := Clearing.new()
	add_child(place)
	var env: Environment = (place.night.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	env.fog_enabled = false
	env.ambient_light_energy = 1.7
	env.background_color = Color("0e1416")
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = wide
	cam.near = 40.0 - cut
	cam.far = 60.0
	cam.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(float(a[4]) if a.size() > 4 else 0.0, 40.0, float(a[5]) if a.size() > 5 else 6.3))      # the road on the right, as in the sketch
	cam.make_current()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()
