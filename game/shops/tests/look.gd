extends Node
## Pictures of the shops' insides, in the look of the game, without the forest round them.
##   godot res://shops/tests/look.tscn -- OUT_DIR HOUR plain|real|there shop:camera ...      shop alone: all its cameras. shop:x,y,z,tx,ty,tz,fov: a place of your own
## "there": not alone but in their houses in the village, with the street before the door.
## SOLD=tea,mortar  LOWER=manqal:0.5  in the environment: what is bought, and what is on its way down

const CAMS := {
	grocery = {street = [-1.0, 1.7, 9.0, .4, 1.9, 3.5, 70], door = [-2.7, 1.62, 3.9, .8, 1.35, -1.6, 76], way = [-2.4, 1.62, 3.3, -2.4, 1.2, -3.8, 74], left = [-.6, 1.62, 1.6, -4.6, .7, -1.3, 72], buy = [.75, 1.62, 1.2, 3.3, 1.05, 1.75, 70], tree = [-.9, 1.62, 1.1, 1.9, 1.9, -1.4, 74], nook = [2.9, 1.62, -1.6, 4.9, 1.0, -2.4, 78], up = [-1.8, 1.62, 2.2, 1.3, 4.1, -1.0, 80], back = [-2.0, 1.62, -.4, .3, .9, -3.8, 72], front = [-1.7, 1.62, -1.9, -.2, .8, 3.8, 76], fromback = [-2.3, 1.62, -3.6, .6, 1.3, 1.5, 76]},
	butcher = {street = [-.9, 1.7, 6.2, -.2, 1.7, 2.3, 70], door = [-1.55, 1.62, 2.1, .5, 1.05, -1.4, 74], buy = [.55, 1.62, .85, .3, .98, -.9, 66], left = [-.6, 1.62, .7, -1.8, .9, -.8, 60], right = [.9, 1.62, .8, 2.3, 1.1, -.9, 62], up = [-1.0, 1.62, 1.8, .2, 2.4, -1.6, 72], front = [.9, 1.62, -1.6, .4, .8, 2.2, 74]},
	gear = {street = [-1.4, 1.8, 8.6, .4, 2.3, 3.5, 70], door = [-.9, 1.62, 3.2, .6, 1.5, -1.6, 74], buy = [1.75, 1.62, .9, 3.6, 1.1, .7, 66], left = [-1.2, 1.62, 1.6, -3.6, 1.2, -.6, 66], back = [-.3, 1.62, .3, .3, 1.0, -2.8, 70], fire = [1.6, 1.62, -.6, 3.6, 1.1, -2.7, 64], up = [-1.8, 1.62, 2.6, .8, 3.6, -.4, 74], front = [-.8, 1.62, -1.6, -1.2, 1.0, 3.2, 74], camp = [-.55, 1.62, 1.25, -.55, .72, -.1, 66]},
}
var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # there is no graphics card here: only what is kept gets drawn
	var a := OS.get_cmdline_user_args()
	Day.hour = float(a[1])
	add_child(see)
	var there: bool = a[2] == "there"
	var place: Node3D = Clearing.new() if there else null
	var night: Night
	if there:
		see.view.add_child(place)
		night = place.night
	else:
		night = Night.new()
		night.lanterns = [Vector3(0, -40, 0), Vector3(0, -40, 1)]
		night.fire_at = Vector3(0, -50, 0)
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
			if there:
				shops[what] = place.find_child("Inside_" + what, true, false)
			else:
				for o: Shops in shops.values():
					o.hide()
				shops[what] = Shops.make(what, a[2] == "plain")
				see.view.add_child(shops[what])
			shops[what].show_tops()
			for id in OS.get_environment("SOLD").split(",", false):
				shops[what].owned(id, true)
			for l in OS.get_environment("LOWER").split(",", false):       # LOWER=manqal:0.5,mortar:1
				shops[what].lower(l.get_slice(":", 0), float(l.get_slice(":", 1)))
			shops[what].lit(night)
			night.show_hour()
			if a[2] == "plain":
				see.material.set_shader_parameter("grain", 0.5)
		for o: String in shops if not there else {}:
			shops[o].visible = o == what
		var which: Array = [s.get_slice(":", 1)] if ":" in s else CAMS[what].keys()
		for w: String in which:
			var c: Array = CAMS[what][w] if CAMS[what].has(w) else Array(w.split_floats(","))
			cam.fov = c[6]
			var h: Transform3D = shops[what].global_transform
			cam.look_at_from_position(h * Vector3(c[0], c[1], c[2]), h * Vector3(c[3], c[4], c[5]))
			await get_tree().create_timer(0.6 if there else 0.01).timeout      # the village looks only now and then how near one is, before it shows a room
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
