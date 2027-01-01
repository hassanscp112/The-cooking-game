extends Node3D
## One building of the village alone, from tools/art/village/one.py, without waiting for the whole land. In the game's own picture (360 lines, ink) or sharp.
## "own NAME 0.4 1.5" adds what game/village/NAME/NAME.gd makes (it needs a stand_in(seconds, paint)): the inside and all that moves
##   godot res://tests/house_look.tscn -- HOUSE.glb OUT_DIR "hour 15; sharp; only sleeper; cam X Y Z TX TY TZ FOV; shot a; small; shot b"

var see := PixelView.new()
var night := Night.new()
var cam := Camera3D.new()
var world := Node3D.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false               # a picture is only drawn when it is kept; the game knows no particles that need drawn frames
	var a := OS.get_cmdline_user_args()
	add_child(see)
	see.view.add_child(world)
	see.view.add_child(see.ink)
	night.lanterns = [Vector3(200, 1, 200)]
	night.fire_at = Vector3(200, 0, 200)
	night.ink = see.ink.material_override
	Night.open = 1.0
	world.add_child(night)
	world.add_child(cam)
	cam.far = 300.0
	cam.near = 0.05
	cam.make_current()
	var sky := Image.create(2, 2, false, Image.FORMAT_RGB8)
	sky.fill(Color.WHITE)
	var paint := _wears("res://village/village.gdshader", sky)
	paint.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	var green := _wears("res://look/leaf.gdshader", sky)
	green.set_shader_parameter("tile_a", load("res://assets/village/plants.png"))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(a[0], state)
	var house := doc.generate_scene(state)
	world.add_child(house)
	for n: Node in house.find_children("*", "", true, false):
		if n is MeshInstance3D:
			n.material_override = green if String(n.name).begins_with("Plants") else paint
			n.layers = 2
			n.position.x = 1000.0
	var floor_ := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(90, 90)
	floor_.mesh = q
	floor_.position = Vector3(1000, -0.02, 0)
	var grass := _wears("res://look/scan.gdshader", sky)
	for t in 3:
		grass.set_shader_parameter("tile_" + "abc"[t], ImageTexture.create_from_image(Clearing._grey(0.20)))
	floor_.material_override = grass
	world.add_child(floor_)
	for c in a[2].split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"hour":
				Day.hour = float(w[1])
				night.show_hour()
				paint.set_shader_parameter("lamp_power", Night.lamp(0, Day.hour))
			"own":                                             # what the house brings itself, NAME how high its floor is and how many seconds have gone by
				var own: Node3D = load("res://village/%s/%s.gd" % [w[1], w[1]]).new()
				own.position = Vector3(1000.0, float(w[2]), 0.0)
				world.add_child(own)
				own.lit(night)
				own.stand_in(float(w[3]), paint)
				night.show_hour()
			"only":
				for n: Node in house.find_children("*", "MeshInstance3D", true, false):
					n.visible = String(n.name).ends_with("_" + w[1])
			"sharp", "small":
				see.material.set_shader_parameter("grain", 1.0 if w[0] == "small" else 0.0)
				see.ink.visible = w[0] == "small"
				var s := Vector2i(get_window().size) if w[0] == "sharp" else Vector2i(640, 360)
				see.view.size = s
				see.material.set_shader_parameter("small_size", Vector2(s))
			"cam":
				cam.fov = float(w[7])
				cam.look_at_from_position(Vector3(1000.0 + float(w[1]), float(w[2]), float(w[3])), Vector3(1000.0 + float(w[4]), float(w[5]), float(w[6])))
			"shot":
				for i in 2:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[1].path_join(w[1] + ".png"))
				RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _wears(shader: String, sky: Image) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	night.lit(m)
	m.set_shader_parameter("crowns", ImageTexture.create_from_image(sky))
	return m
