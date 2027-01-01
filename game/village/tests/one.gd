extends Node
## One house of tools/art/village/one_there.py in the village, in place of the old one:
##   xvfb-run godot ... res://village/tests/one.tscn -- HOUSE.glb OUT_DIR HOUR name:x,y,z,tx,ty,tz,fov ...      places in the frame of the house

var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # no graphics card here: only what is kept gets drawn
	var a := OS.get_cmdline_user_args()
	Day.hour = float(a[2])
	add_child(see)
	var place := Clearing.new()
	see.view.add_child(place)
	place.night.ink = see.ink.material_override
	see.view.add_child(see.ink)
	var cam := Camera3D.new()
	cam.near = 0.04
	see.view.add_child(cam)
	cam.make_current()
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0] + ".json"))
	var village: Village = place.find_child("Village", true, false)
	var where := Vector3(about.at[0], about.at[1], about.at[2])
	for n in village.get_children():                         # the old one goes, with what grew on it
		var green := String(n.name).begins_with("Plants") or String(n.name).begins_with("Tufts")
		if (String(n.name).ends_with("_" + about.name) and not (OS.has_environment("INSIDE") and (String(n.name).begins_with("Inside") or String(n.name).begins_with("Own")))) or (green and (n as MeshInstance3D).get_aabb().intersects(AABB(where - Vector3(6.5, 1, 8), Vector3(13, 9, 14)))):
			n.queue_free()
	for n in village.find_children(about.name + "_*", "MeshInstance3D", true, false):
		n.hide()
	village._pieces = village._pieces.filter(func(p: Array) -> bool: return not p[0].is_queued_for_deletion())
	village._plugs.erase(about.name)
	if not OS.has_environment("INSIDE"):
		village.shops.erase(about.name)
	village._lids.erase(about.name)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(a[0], state)
	var house := doc.generate_scene(state)
	var tris := 0
	for n: Node in house.find_children("*", "MeshInstance3D", true, false) + house.find_children("*", "ImporterMeshInstance3D", true, false):
		var one := MeshInstance3D.new()
		one.mesh = n.mesh.get_mesh() if n is ImporterMeshInstance3D else n.mesh
		one.material_override = {Tufts = village._grass, Plants = village._green, Glass = village._glass}.get(String(n.name), village._paint)
		one.layers = 2
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		village.add_child(one)
		var many: int = one.mesh.surface_get_array_index_len(0) / 3
		print("%s %d triangles" % [n.name, many])
		tris += many
	print("%d triangles" % tris)
	place.night.show_hour()
	var h := Transform3D(Basis(Vector3.UP, deg_to_rad(about.turn)), Vector3(about.at[0], about.at[1], about.at[2]))
	for s in a.slice(3):
		var c := s.get_slice(":", 1).split_floats(",")
		cam.fov = c[6]
		cam.look_at_from_position(h * Vector3(c[0], c[1], c[2]), h * Vector3(c[3], c[4], c[5]))
		await get_tree().create_timer(0.5).timeout
		for i in 3:
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(a[1].path_join(s.get_slice(":", 0) + ".png"))
	Paint.forget()
	get_tree().quit()
