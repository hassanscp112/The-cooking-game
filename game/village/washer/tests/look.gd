extends Node
## Pictures of the washer's house from inside, alone, in the look of the game.
##   godot res://village/washer/tests/look.tscn -- OUT_DIR HOUR name|x,y,z,tx,ty,tz,fov ...      TRIS=1: also says what is drawn

const CAMS := {
	street = [-1.6, 1.7, 7.4, -.6, 1.8, 0.0, 66], door = [2.2, 1.62, 3.1, -1.2, 1.2, -1.2, 76], drum = [-1.3, 1.62, .6, -3.4, .9, 2.0, 66], boiler = [-1.2, 1.62, -.2, -3.2, 1.1, -2.4, 66], vats = [-.2, 1.62, -1.3, -.5, 1.1, -3.2, 72],
	table = [1.3, 1.62, .7, -.8, .8, -.9, 62], shelves = [1.5, 1.62, -1.0, 4.2, 1.2, -1.1, 74], wringer = [2.2, 1.62, .9, 3.8, .9, 2.4, 62], up = [1.4, 1.62, -1.6, -.4, 3.5, 1.0, 76], front = [.6, 1.62, -1.9, .2, 1.2, 3.2, 76], back = [2.4, 1.62, 1.8, 1.4, 1.5, -3.2, 72], window = [-1.4, 1.62, -.6, -2.4, 1.3, 3.4, 70],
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
	var room := WasherRoom.make()
	see.view.add_child(room)
	room.lit(night)
	night.show_hour()
	room.hour(float(OS.get_environment("LAMPS")) if OS.get_environment("LAMPS") else 1.0)
	room.steam.set_shader_parameter("way_out", Vector3(0, 6.0, -1.05))
	for w: String in (CAMS.keys() if a.size() < 3 else Array(a.slice(2))):
		var c: Array = CAMS[w] if CAMS.has(w) else Array(w.split_floats(","))
		cam.fov = c[6]
		cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
		await get_tree().process_frame
		for i in 2:
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(a[0].path_join(w.replace(",", "_").left(28) + ".png"))
	print("%d draws, %d triangles" % [see.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), see.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	Paint.forget()
	WasherRoom.forget()
	get_tree().quit()
