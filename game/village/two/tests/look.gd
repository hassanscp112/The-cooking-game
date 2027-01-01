extends Node
## Pictures of both homes alone, in the look of the game:  bash village/two/tests/look.sh OUT_DIR HOUR name|x,y,z,tx,ty,tz,fov ...

const CAMS := {
	o_top = [-2.0, 9.5, 7.0, 0, 7.4, -1.4, 50], o_up = [0, 30.0, 3.0, 0, 0, 2.0, 40],
	o_street = [-1.5, 1.6, 15.0, 0, 2.4, 0, 62], o_left = [-7.5, 1.4, 9.8, -4.4, 1.5, 2.0, 66], o_right = [7.6, 1.4, 10.0, 3.6, 1.6, 2.0, 66], o_doorl = [-4.0, 1.4, 6.9, -4.0, 1.3, 3.0, 66], o_doorr = [4.1, 1.4, 7.1, 4.1, 1.3, 3.0, 66], o_gl = [-13.5, 1.5, 1.0, -7.0, 2.6, 0, 62], o_gr = [14.0, 1.5, 2.0, 7.0, 2.4, 0, 62], o_back = [2.0, 1.6, -13.0, 0, 2.6, 0, 66], o_far = [-14.0, 3.0, 37.0, 0, 2.5, 0, 26],
	l_door = [-4.0, 1.62, 3.3, -3.4, 1.05, -1.0, 78], l_back = [-3.2, 1.62, .9, -4.6, 1.05, -3.2, 72], l_fire = [-3.2, 1.62, -.2, -.3, .95, -.6, 74], l_bed = [-3.8, 1.62, -.6, -6.9, .9, -2.4, 72], l_hoods = [-3.9, 1.62, .3, -6.9, 1.1, 2.4, 72], l_wall = [-3.4, 1.62, .4, -.2, .9, 1.7, 74], l_front = [-3.6, 1.62, -1.4, -3.0, .9, 3.4, 76], l_up = [-4.6, 1.62, 2.9, -3.4, 3.4, -1.0, 80],
	r_door = [4.1, 1.62, 3.3, 3.5, 1.05, -1.0, 78], r_back = [3.0, 1.62, .9, 2.6, .9, -3.2, 72], r_fire = [2.7, 1.62, .1, .3, .95, -1.0, 76], r_boat = [5.9, 1.62, 1.5, 3.8, .9, -1.2, 72], r_hoods = [3.6, 1.62, .4, 5.7, .9, 3.2, 74], r_table = [3.6, 1.62, -.3, .6, .75, 1.3, 74], r_front = [4.0, 1.62, .2, 1.8, .8, 3.4, 74], r_up = [4.6, 1.62, 3.0, 3.6, 3.4, -1.0, 80], r_bean = [4.0, 1.62, 1.0, 6.9, 1.8, .4, 76],
}
var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	Day.hour = float(a[1])
	add_child(see)
	var night := Night.new()
	night.lanterns = [Vector3(0, -40, 0), Vector3(0, -40, 1)]
	night.fire_at = Vector3(0, -50, 0)
	see.view.add_child(night)
	night.ink = see.ink.material_override
	see.view.add_child(see.ink)
	var cam := Camera3D.new()
	cam.near = 0.04
	see.view.add_child(cam)
	cam.make_current()
	var two := TwoHomes.make()
	see.view.add_child(two)
	if OS.has_environment("OUT"):
		_outside(night, two)
	if OS.has_environment("BENCH"):                             # household things alone, from tools/homes/bench.py
		var d := GLTFDocument.new()
		var st := GLTFState.new()
		d.append_from_file(ProjectSettings.globalize_path("res://village/two/tests/tmp/bench.glb"), st, 64)      # 64: its second UVs carry whole numbers, nothing may pack them
		var part: Node = d.generate_scene(st).get_child(0)
		var one := MeshInstance3D.new()
		one.mesh = part.mesh.get_mesh() if part is ImporterMeshInstance3D else part.mesh
		one.material_override = two.paint
		one.layers = 2
		for c in two.get_children():
			if c is Node3D:
				c.visible = false
		two.add_child(one)
	two.lit(night)
	night.show_hour()
	for w: String in (CAMS.keys().filter(func(k: String) -> bool: return k.begins_with("o_") == OS.has_environment("OUT")) if a.size() < 3 else Array(a.slice(2))):
		var c: Array = CAMS[w] if CAMS.has(w) else Array(w.split_floats(","))
		cam.fov = c[6]
		cam.look_at_from_position(two.transform * Vector3(c[0], c[1], c[2]), two.transform * Vector3(c[3], c[4], c[5]))
		await get_tree().process_frame
		for i in 3:
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(a[0].path_join("%s.png" % w.replace(",", "_").left(30)))
	var tris := 0
	for m: MeshInstance3D in two.find_children("*", "MeshInstance3D", true, false):
		tris += m.mesh.surface_get_array_index_len(0) / 3
	print("both homes: %d triangles, %d draws seen last" % [tris, see.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	Paint.forget()
	TwoHomes.forget()
	get_tree().quit()


## OUT=1: the house and its gardens from outside, from tools/homes/see_two.py. Read from the file itself, nothing to import
func _outside(night: Night, two: Node3D) -> void:
	const DIR := "res://village/two/tests/tmp/out."
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	d.append_from_file(ProjectSettings.globalize_path(DIR + "glb"), st)
	var place := d.generate_scene(st)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://village/village.gdshader")
	paint.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://village/grass.gdshader")
	grass.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	var green := ShaderMaterial.new()
	green.shader = preload("res://look/leaf.gdshader")
	green.set_shader_parameter("tile_a", load("res://assets/village/plants.png"))
	for m: ShaderMaterial in [paint, grass, green]:
		night.lit(m)
	for n: Node in place.find_children("*", "", true, false):
		if n is ImporterMeshInstance3D or n is MeshInstance3D:
			var one := MeshInstance3D.new()
			one.mesh = n.mesh.get_mesh() if n is ImporterMeshInstance3D else n.mesh
			one.material_override = green if n.name.begins_with("Plants") else grass if n.name.begins_with("Tufts") else paint
			one.layers = 2
			see.view.add_child(one)
	var h: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "json"))
	two.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(h.turn)), Vector3(h.at[0], h.at[1], h.at[2]))
