extends Node
## Pictures of the shops' insides, in the look of the game, without the forest round them.
##   godot res://shops/tests/look.tscn -- OUT_DIR HOUR plain|real shop:camera ...      shop alone: all its cameras. shop:x,y,z,tx,ty,tz,fov: a place of your own

const CAMS := {
	grocery = {door = [-2.15, 1.62, 2.3, .9, 1.1, -1.0, 74], room = [-.9, 1.62, 1.5, -2.6, .8, -1.2, 66], back = [-1.0, 1.62, .9, -.8, .85, -2.4, 66], buy = [-.55, 1.62, .95, 1.6, 1.05, .8, 66], tree = [-.6, 1.62, .2, 2.5, 1.7, -1.8, 66], up = [-1.6, 1.62, 1.9, .3, 3.0, -.8, 72], front = [-1.2, 1.62, -1.0, -.4, .6, 2.4, 66]},
	butcher = {door = [-1.55, 1.62, 2.1, .5, 1.05, -1.4, 74], buy = [.55, 1.62, .85, .3, .98, -.9, 66], left = [-.6, 1.62, .7, -1.8, .9, -.8, 60], right = [.9, 1.62, .8, 2.3, 1.1, -.9, 62], up = [-1.0, 1.62, 1.8, .2, 2.4, -1.6, 72], front = [.9, 1.62, -1.6, .4, .8, 2.2, 74]},
	gear = {door = [-.9, 1.62, 3.2, .6, 1.5, -1.6, 74], buy = [1.75, 1.62, .9, 3.6, 1.1, .7, 66], left = [-1.2, 1.62, 1.6, -3.6, 1.2, -.6, 66], back = [-.3, 1.62, .3, .3, 1.0, -2.8, 70], fire = [1.6, 1.62, -.6, 3.6, 1.1, -2.7, 64], up = [-1.8, 1.62, 2.6, .8, 3.6, -.4, 74], front = [-.8, 1.62, -1.6, -1.2, 1.0, 3.2, 74], camp = [-.55, 1.62, 1.25, -.55, .72, -.1, 66]},
}
var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # there is no graphics card here: only what is kept gets drawn
	var a := OS.get_cmdline_user_args()
	var night := Night.new()
	night.lanterns = [Vector3(0, -40, 0), Vector3(0, -40, 1)]
	night.fire_at = Vector3(0, -50, 0)
	Day.hour = float(a[1])
	add_child(see)
	see.view.add_child(night)
	night.ink = see.ink.material_override
	see.view.add_child(see.ink)
	var cam := Camera3D.new()
	cam.near = 0.04
	see.view.add_child(cam)
	cam.make_current()
	var shops := {}
	for s in a.slice(3):
		var what := s.get_slice(":", 0)
		if not shops.has(what):
			for o: Shops in shops.values():
				o.hide()
			shops[what] = Shops.make(what, a[2] == "plain")
			see.view.add_child(shops[what])
			shops[what].show_tops()
			for id in OS.get_environment("SOLD").split(",", false):
				shops[what].sold(id)
			night.lit(shops[what].paint)
			if shops[what]._water:
				night.lit(shops[what]._water)
			if a[2] == "plain":
				see.material.set_shader_parameter("grain", 0.5)
		for o: String in shops:
			shops[o].visible = o == what
		var which: Array = [s.get_slice(":", 1)] if ":" in s else CAMS[what].keys()
		for w: String in which:
			var c: Array = CAMS[what][w] if CAMS[what].has(w) else Array(w.split_floats(","))
			cam.fov = c[6]
			cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
			await get_tree().process_frame
			for i in 3:
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png(a[0].path_join("%s_%s.png" % [what, w.replace(",", "_").left(24)]))
		var tris := 0
		for m: MeshInstance3D in shops[what].find_children("*", "MeshInstance3D", true, false):
			tris += m.mesh.surface_get_array_index_len(0) / 3
		print("%s: %d triangles, %d draws seen last" % [what, tris, see.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	Paint.forget()
	Shops.forget()
	get_tree().quit()
