extends Node
## Looks at single things made for the insides (tools/shops/household/show.py) from as near as a player comes, in the look of the game.
##   godot --fixed-fps 60 --resolution 1280x720 res://village/hay/tests/things.tscn -- THINGS.glb OUT_DIR [HOUR] [NAME[:turn,height,metres,fov,look height] ...]
## Without anything behind the name: once whole and once from 45 cm.

var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # only what is kept gets drawn
	var a := OS.get_cmdline_user_args()
	Day.hour = 11.0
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
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	d.append_from_file(a[0], s, 64)                          # 64: unsqueezed, or the numbers of the tiles are wrong
	var all := d.generate_scene(s)
	see.view.add_child(all)
	var things := {}
	for m: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).ends_with("_loose"):
			continue
		m.material_override = paint
		m.layers = 2
		var l := all.find_child(String(m.name) + "_loose", true, false) as MeshInstance3D
		if l:
			LooseStraw.of(m, l.mesh, paint)
			l.hide()
		m.hide()
		things[String(m.name)] = m
	night.lit(paint)
	night.show_hour()
	var many := 0
	var asked := Array(a.slice(2)) if a.size() > 2 else things.keys()
	for q: String in asked:
		var n := q.get_slice(":", 0)
		things[n].show()
		var views := [q.get_slice(":", 1).split_floats(",")] if ":" in q else [PackedFloat64Array([18, 1.35, 2.0, 50, 0.7]), PackedFloat64Array([-25, 1.1, 0.75, 55, 0.8])]
		for i in views.size():
			var v: Array = Array(views[i])
			var t := deg_to_rad(v[0])
			var at := Vector3(0, v[4] if v.size() > 4 else 0.6, 0)
			cam.fov = v[3]
			cam.look_at_from_position(Vector3(sin(t) * v[2], v[1], cos(t) * v[2]), at)
			await get_tree().process_frame
			for k in 3:
				RenderingServer.force_draw(false)
			many += 1
			get_viewport().get_texture().get_image().save_png(a[1].path_join("%02d_%s.png" % [many, n]))
		things[n].hide()
	Paint.forget()
	get_tree().quit()
