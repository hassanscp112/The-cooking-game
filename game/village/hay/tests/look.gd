extends Node3D
## Looks at the hay barn, its sleeper and its hens, without the kitchen.
##   godot --fixed-fps 30 --resolution 1280x720 res://village/hay/tests/look.tscn -- OUT_DIR "hour 15; run 4; own X Y Z TX TY TZ FOV; shot a; who 3 1; run 1; shot b" [BARN.glb [NEAR.glb]]
## own: the eye in the barn's own frame, floor 0, +z to the lane. who X Z [Y]: somebody stands there (who: nobody). go X Z S: and walks there in S seconds. run S: so long the clock goes on.
## BARN.glb: a barn fresh from tools/art/village/hay_look.py instead of the one in village.glb

var place := Clearing.new()
var cam := Camera3D.new()
var see := PixelView.new()
var house: Transform3D
var out: String


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	out = a[0]
	add_child(see)                                           # small and with ink, as in the game
	see.view.add_child(place)
	see.view.add_child(cam)
	cam.far = 360.0
	cam.near = 0.05
	cam.make_current()
	var v: Village = place.find_children("*", "Village", true, false)[0]
	for h: Dictionary in VillageLand.info().houses:
		if h.name == "hay":
			house = VillageLand.house(h)
	if a.size() > 2:
		_fresh(v, a[2])
	if a.size() > 3:                                          # and the things in it, fresh from hay_near.py
		var d := GLTFDocument.new()
		var s := GLTFState.new()
		d.append_from_file(a[3], s, 64)
		v.own.hay.hang_up(d.generate_scene(s))
	see.view.add_child(see.ink)
	place.night.ink = see.ink.material_override
	place.night.clear_air()
	Night.open = 1.0
	cam.global_position = house.origin + Vector3.UP * 2.0
	for c in a[1].split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"hour":
				Day.hour = float(w[1])
				place.night.show_hour()
			"own":
				cam.fov = float(w[7])
				cam.look_at_from_position(house * Vector3(float(w[1]), float(w[2]), float(w[3])), house * Vector3(float(w[4]), float(w[5]), float(w[6])), Vector3.UP if absf(float(w[1]) - float(w[4])) + absf(float(w[3]) - float(w[6])) > 0.05 else Vector3.RIGHT)
			"who":
				Night.people = PackedVector4Array() if w.size() < 3 else PackedVector4Array([_at(float(w[1]), float(w[2]), w)])
			"go":
				var from := Night.people[0]
				var to := _at(float(w[1]), float(w[2]), [])
				var n := int(float(w[3]) * 30.0)
				for i in n:
					var p := from.lerp(to, (i + 1.0) / n)
					Night.people = PackedVector4Array([Vector4(p.x, VillageLand.high(Vector2(p.x, p.z)), p.z, 1.8)])
					await _run(1)
			"hen":                                                # the eye before hen N, so many metres away, so many degrees round it, so high
				var h: Dictionary = v.own.hay.hens._all[int(w[1])]
				var m: Vector3 = house * (h.at as Vector3) + Vector3.UP * 0.2
				cam.fov = 40.0
				cam.look_at_from_position(m + Vector3(sin(deg_to_rad(float(w[3]))) * float(w[2]), float(w[4]), cos(deg_to_rad(float(w[3]))) * float(w[2])), m)
			"run":
				await _run(int(float(w[1]) * 30.0))
			"shot":
				await _shot(w[1])
	get_tree().quit()


func _at(x: float, z: float, w: Array) -> Vector4:
	var p := house * Vector3(x, 0, z)
	return Vector4(p.x, house.origin.y + float(w[3]) if w.size() > 3 else VillageLand.high(Vector2(p.x, p.z)), p.z, 1.8)


func _run(frames: int) -> void:
	for i in frames:
		Day.hour += Day.pace_at(Day.hour) / 30.0
		await get_tree().process_frame


func _shot(n: String) -> void:
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false


func _fresh(v: Village, file: String) -> void:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	d.append_from_file(file, s)
	for n: Node3D in v.find_children("House_hay*", "", false, false):
		n.queue_free()
		v._pieces = v._pieces.filter(func(p: Array) -> bool: return p[0] != n)
	for n: MeshInstance3D in d.generate_scene(s).find_children("House_hay", "MeshInstance3D", true, false):
		var one := MeshInstance3D.new()
		one.mesh = n.mesh
		one.transform = house
		one.material_override = v._paint
		one.layers = 2
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.add_child(one)
