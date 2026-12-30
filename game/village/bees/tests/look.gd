extends Node3D
## Looks at the beekeeper's house without the kitchen: quick, and as sharp as one likes.
## Before the village is built anew: swap FILE.glb puts what tools/art/village/look_bees.py made in place of the old house.
##   godot res://village/bees/tests/look.tscn -- OUT_DIR "hour 15; clear; cam X Y Z TX TY TZ FOV; shot a; top X Z WIDE [CUT]; shot b" [plain]

var place := Clearing.new()
var cam := Camera3D.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false               # a picture is only drawn when it is kept
	var a := OS.get_cmdline_user_args()
	add_child(place)
	add_child(cam)
	cam.far = 360.0
	cam.make_current()
	for c in a[1].split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"hour":
				Day.hour = float(w[1])
				place.night.show_hour()
				if not place.night.is_processing():
					_no_haze()
			"clear":
				place.night.clear_air()
				for n: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
					n.visibility_range_end = 0.0
				for v: Village in place.find_children("*", "Village", true, false):
					v.set_process(false)
					for n: String in v._plugs:
						v._plugs[n].visible = false
				for t: Trees in place.find_children("*", "Trees", true, false):
					t.far = 200.0
			"swap":
				_swap(w[1])
			"bees":                                          # what lives and moves there; seconds that have gone by
				for b: Node in place.find_children("*", "BeeHouse", true, false):
					b.call("stand_in", w.slice(1))
			"hide":
				for n: Node3D in place.find_children(w[1], "", true, false):
					n.visible = false
			"cam":
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				cam.fov = float(w[7])
				cam.near = 0.05
				cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
			"top":
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL
				cam.keep_aspect = Camera3D.KEEP_WIDTH
				cam.size = float(w[3])
				cam.near = 60.0 - (float(w[4]) if w.size() > 4 else 40.0)
				cam.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(float(w[1]), 60.0, float(w[2])))
			"shot":
				for i in 3:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 2:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[0].path_join(w[1] + ".png"))
				RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _swap(file: String) -> void:
	var v: Village = place.find_children("*", "Village", true, false)[0]
	v.set_process(false)
	for n: Node3D in v.find_children("House_bees*", "", true, false):
		n.free()
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	d.append_from_file(file, s)
	var root := d.generate_scene(s)
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).contains("_L"):
			continue
		var one := MeshInstance3D.new()
		one.name = n.name
		one.mesh = n.mesh
		one.material_override = v._green if String(n.name).begins_with("Plants") else v._paint
		one.layers = 2
		v.add_child(one)
	var leaf: Mesh
	for n: Node in root.find_children("Door*", "MeshInstance3D", true, false):
		leaf = n.mesh
	root.free()
	for n: Node in v.find_children("Door*", "MeshInstance3D", false, false):
		n.free()
	for b: Node in place.find_children("*", "BeeHouse", true, false):
		b.free()
	var one := BeeHouse.make(leaf, v._paint)
	for h: Dictionary in VillageLand.info().houses:
		if h.name == "bees":
			one.transform = VillageLand.house(h)
	v.add_child(one)
	one.lit(place.night)


func _no_haze() -> void:
	for m: ShaderMaterial in place.night._lit:
		m.set_shader_parameter("haze", Vector4(900.0, 1000.0, 1.0, 0.0))
