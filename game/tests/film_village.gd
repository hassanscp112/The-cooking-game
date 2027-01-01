extends "res://tests/film_wade.gd"
## Films the way from the cart to the village out of a cook's eyes, in the real game, and says when it passes what and how much is drawn there.
##   godot --headless --fixed-fps 60 res://tests/film_village.tscn -- WAYS.json go          only the walk and its numbers; WAYS.json comes from tests/village_walk.tscn
##   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_village.tscn -- WAYS.json film HOUR

var ways := {}


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	ways = JSON.parse_string(FileAccess.get_file_as_string(a[0])).ways
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(60)
	await call(a[1], a.slice(2))
	get_tree().quit()


## walks there, and slower the more it has to turn: running on it would go in circles round a place close by
func walk(points: Array, sprint := false, pitch := -0.25) -> void:
	for i in points.size():
		var t := 0
		while c.place.distance_to(points[i]) > (0.9 if i < points.size() - 1 else 0.25) and t < 400:
			t += 1
			var d: Vector2 = points[i] - c.place
			var off := angle_difference(c.yaw, atan2(-d.x, -d.y))
			c.yaw += clampf(off * 0.085, -0.075, 0.075)
			c.pitch = lerpf(c.pitch, pitch, 0.06)
			f.walk = Vector2(0, -clampf(1.35 - absf(off) * 1.3, 0.0, 1.0))
			f.sprint = sprint
			await get_tree().process_frame
	f.walk = Vector2.ZERO
	f.sprint = false


func _points(goal: String, every := 4) -> Array:
	var out := []
	var w: Array = ways[goal]
	for i in range(0, w.size(), every):
		out.append(Vector2(w[i][0], w[i][1]))
	out.append(Vector2(w[-1][0], w[-1][1]))
	return out


func _east() -> Gate:
	for n in main.find_children("*", "Clearing", true, false):
		return (n as Clearing).gates.East
	return null


## a cook who runs to the last shop and home again: is the gate open in time, how long does it take
func go(_more: Array) -> void:
	var gate := _east()
	var at := Vector2(VillageLand.info().gate[0], VillageLand.info().gate[2])
	for sprint: bool in [false, true]:
		var there := _points("gear at the counter", 2)
		while there[0].y < 9.0:                                # from the road before the camp: between here and the counter stand stations and guests
			there.pop_front()
		await put(there[0].x, there[0].y, there[1])
		for way: Array in [there, there.duplicate()]:
			if way != there or c.place.distance_to(there[0]) > 3.0:
				way.reverse()
			var t := 0
			var open := -1.0
			var past := -1
			var was := VillageLand.ahead(c.place)
			var i := 0
			while i < way.size() - 1 and t < 2700:
				while i < way.size() - 1 and c.place.distance_to(way[i]) < 0.5:
					i += 1
				var d: Vector2 = way[i] - c.place
				c.yaw = atan2(-d.x, -d.y)
				f.walk = Vector2(0, -1)
				f.sprint = sprint
				await get_tree().process_frame
				t += 1
				if t % 600 == 0:
					print("   %.0f s at %.1f %.1f, feet %.2f, point %d of %d" % [t / 60.0, c.place.x, c.place.y, c.stride.feet, i, way.size()])
				var now := VillageLand.ahead(c.place)
				if signf(now) != signf(was) and c.place.distance_to(at) < 3.0:
					open = gate.open
					past = t
				was = now
			f.walk = Vector2.ZERO
			print("%s %s: %.1f s, the gate was %.2f open when passed after %.1f s, ended %.1f m from the goal" % ["sprinting" if sprint else "running", "there" if i and way[0].distance_to(there[0]) < 1.0 else "home", t / 60.0, open, past / 60.0, c.place.distance_to(way[-1])])
	for i in 400:
		await get_tree().process_frame
	print("the gate afterwards: %.2f" % gate.open)


## the film for Hassan: on the road out through the gate, over the bridge, up the street with a look into each shop, home by the garden lane
func film(more: Array) -> void:
	hour(float(more[0]) if more else 16.0)
	var v := VillageLand.info()
	var gate := Vector2(v.gate[0], v.gate[2])
	var out := Vector2(v.out[0], v.out[2])
	var from_ := {                                             # each part can be filmed by itself, several at once: where it begins, and what one looks at there
		way = [gate - out * 7.0, gate], butcher = [_road(v, 56.0, 60.0)[0], _road(v, 64.0, 68.0)[0]], grocery = [_house("butcher", Vector2(-2.95, 7.9)), _road(v, 66.0, 78.0)[1]],
		oven = [_house("grocery", Vector2(-2.7, 6.6)), Vector2(106.4, 34.6)], gear = [_road(v, 98.0, 102.0)[0], _road(v, 108.0, 112.0)[0]], end = [_house("gear", Vector2(-0.6, 9.0)), _road(v, 144.0, 160.0)[1]],
		hill = [_path(v, 0)[0], _path(v, 0)[1]], lane = [Vector2(145.4, 66.0), Vector2(144.0, 71.0)], night = [_road(v, 68.0, 72.0)[0], _road(v, 76.0, 80.0)[0]]}
	await put(from_[more[1]][0].x, from_[more[1]][0].y, from_[more[1]][1], -0.03)
	await frames(60)
	roll(true)
	for part: String in more.slice(1):
		await call("_" + part, v)
	roll(false)


func _road(v: Dictionary, from_: float, to_: float, off := 0.0) -> Array:
	var out := []
	for i in range(int(from_ / 0.8), int(to_ / 0.8), 2):
		var a := Vector2(v.road[i][0], v.road[i][1])
		var b := Vector2(v.road[i + 1][0], v.road[i + 1][1])
		out.append(a + (b - a).orthogonal().normalized() * off)
	return out


func _way(v: Dictionary) -> void:
	var gate := Vector2(v.gate[0], v.gate[2])
	var out := Vector2(v.out[0], v.out[2])
	await walk([gate, gate + out * 4.0] + _road(v, 1.0, 58.0), false, -0.03)


func _butcher(v: Dictionary) -> void:
	await walk(_road(v, 56.0, 62.0) + [_house("butcher", Vector2(-2.95, 6.6)), _house("butcher", Vector2(-2.7, 1.9))], false, -0.05)
	await _look(_house("butcher", Vector2(1.6, -0.9)), 3.4, -0.10)
	await walk([_house("butcher", Vector2(-2.95, 3.6)), _house("butcher", Vector2(-2.95, 7.9))], false, -0.05)


func _grocery(v: Dictionary) -> void:
	await walk(_road(v, 66.0, 88.0) + [_house("grocery", Vector2(-2.7, 7.0)), _house("grocery", Vector2(-2.7, 1.6))], false, -0.02)
	await _look(_house("grocery", Vector2(-4.6, -1.0)), 1.6, -0.12)
	await _look(_house("grocery", Vector2(2.4, -1.6)), 3.0, -0.08)
	await walk([_house("grocery", Vector2(-2.7, 3.4)), _house("grocery", Vector2(-2.7, 6.6))], false, -0.03)


## under the old oak to the bread oven, and to the bees
func _oven(_v: Dictionary) -> void:
	await walk([Vector2(107.6, 45.0), Vector2(106.9, 38.0), Vector2(106.4, 34.9)], false, -0.03)
	await _look(Vector2(106.8, 31.6), 3.4, -0.10)
	await walk([Vector2(110.6, 37.6), Vector2(117.0, 38.2), Vector2(123.6, 35.4), _house("bees", Vector2(0.0, 5.6)), _house("bees", Vector2(0.0, 0.8))], false, -0.02)
	await _look(_house("bees", Vector2(-2.6, -1.0)), 1.8, -0.10)
	await _look(_house("bees", Vector2(2.6, -1.2)), 2.4, -0.06)


func _gear(v: Dictionary) -> void:
	await walk(_road(v, 98.0, 138.0) + [_house("gear", Vector2(0.0, 7.5)), _house("gear", Vector2(0.0, 2.6))], false, 0.0)
	await _look(_house("gear", Vector2(-4.0, -1.6)), 1.8, 0.0)
	await _look(_house("gear", Vector2(3.0, -2.0)), 3.0, -0.04)
	await walk([_house("gear", Vector2(0.0, 4.6)), _house("gear", Vector2(-0.6, 9.0))], false, -0.03)


## to where the road ends for now, at the bridge that isn't finished
func _end(v: Dictionary) -> void:
	await walk(_road(v, 144.0, 172.0), false, 0.0)
	await _look(Vector2(1150, -180), 4.0, 0.03)


## from the green up to the bench, and a look round from there
func _hill(v: Dictionary) -> void:
	await walk(_path(v, 0), false, 0.0)
	await _look(Vector2(1150, -180), 3.0, 0.04)
	await _look(Vector2(104, 48), 2.4, -0.07)
	var from_: float = Day.hour
	for i in 330:                                              # the evening goes by: lamps, windows, and the shops shut
		hour(lerpf(from_, 20.6, smoothstep(0.0, 1.0, i / 330.0)))
		await get_tree().process_frame
	await _look(Vector2(104, 48), 1.6, -0.07)


## by night down the street to the oven, whose fire never goes out
func _night(v: Dictionary) -> void:
	await walk(_road(v, 70.0, 84.0) + [Vector2(101.6, 44.6), Vector2(104.4, 38.6), Vector2(105.6, 35.4)], false, 0.0)
	await _look(Vector2(106.8, 31.6), 3.6, -0.04)


func _path(v: Dictionary, from_: int) -> Array:
	var out := []
	for p: Array in v.hill.slice(from_):
		out.append(Vector2(p[0], p[2]))
	return out


func _lane(v: Dictionary) -> void:
	var l := []
	for p: Array in v.loops["round the houses"].slice(8):
		l.append(Vector2(p[0], p[2]))
	await walk(l, false, -0.04)


func _house(n: String, p: Vector2) -> Vector2:
	for h: Dictionary in VillageLand.info().houses:
		if h.name == n:
			var q := VillageLand.house(h) * Vector3(p.x, 0, p.y)
			return Vector2(q.x, q.z)
	return Vector2.ZERO


## stands and turns the head there
func _look(to: Vector2, secs: float, pitch := -0.12) -> void:
	for i in int(secs * 30):
		var d := to - c.place
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.y), 0.06)
		c.pitch = lerpf(c.pitch, pitch, 0.06)
		await get_tree().process_frame


## pictures as a player sees them: stills OUT_DIR "name hour x z to_x to_z pitch" ...
func stills(more: Array) -> void:
	for s: String in more.slice(1):
		var w := s.split(" ", false)
		hour(float(w[1]))
		await put(float(w[2]), float(w[3]), Vector2(float(w[4]), float(w[5])), float(w[6]))
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(more[0].path_join(w[0] + ".png"))
		print("LOAD %s: %d draws, %d triangles" % [w[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if OS.has_environment("PARTS"):
			_parts()
		RenderingServer.render_loop_enabled = false


## what of all that is in the picture belongs to what: PARTS=1 in the environment
func _parts() -> void:
	var there := (get_tree().root.find_child("Village", true, false) as Node3D).get_viewport()
	var eye := there.get_camera_3d()
	var planes := eye.get_frustum()
	var sums := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.get_viewport() != there:
			continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
		if mesh == null or mesh is not ArrayMesh:
			continue
		var box := g.global_transform * (g.custom_aabb if g.custom_aabb.size != Vector3.ZERO else g.get_aabb())
		var far := eye.global_position.distance_to(box.get_center())
		if g.visibility_range_end > 0.0 and far > g.visibility_range_end or far < g.visibility_range_begin:
			continue
		var out := false
		for p in planes:
			if p.is_point_over(box.get_support(-p.normal)):
				out = true
		if out:
			continue
		var n := 0
		for i in mesh.get_surface_count():
			n += (mesh.surface_get_array_index_len(i) if mesh.surface_get_array_index_len(i) > 0 else mesh.surface_get_array_len(i)) / 3
		if g is MultiMeshInstance3D:
			n *= g.multimesh.instance_count if g.multimesh.visible_instance_count < 0 else g.multimesh.visible_instance_count
		var v := g
		var path := String(g.get_path()).trim_prefix("/root/")
		var called := path.get_slice("Village/", 1) if path.contains("Village/") else path
		called = called.get_slice("/", 0) + ("/" + called.get_slice("/", 1).rstrip("0123456789_") if called.contains("/") and called.begins_with("Own") else "")
		called = called.get_slice("_", 0) if called.get_slice("_", 0) in ["Things", "Ground", "Crowns", "Plants", "Tufts", "Street", "Hills"] else called
		var was: Array = sums.get(called, [0, 0])
		sums[called] = [was[0] + n, was[1] + 1]
	var all := sums.keys()
	all.sort_custom(func(x: String, y: String) -> bool: return sums[x][0] > sums[y][0])
	print("PARTS " + ", ".join(all.slice(0, 26).map(func(x: String) -> String: return "%s %d in %d" % [x, sums[x][0], sums[x][1]])))


## what the village costs a slow machine in every frame, without drawing: cost
func cost(_more: Array) -> void:
	var v: Village = get_tree().root.find_child("Village", true, false)
	var parts := {village = v, sounds = v.find_child("Sounds", true, false), market = get_tree().root.find_child("Market", true, false), villagers = get_tree().root.find_child("Villagers", true, false)}
	for p: Array in [["at the counter", 0.0, -1.4, Vector2(0, 5)], ["at the gate", 18.0, 30.0, Vector2(24, 40)], ["on the street", 88.0, 53.5, Vector2(110, 46)], ["in the grocery", _house("grocery", Vector2(-1.0, 0.6)).x, _house("grocery", Vector2(-1.0, 0.6)).y, _house("grocery", Vector2(1.2, -1.2))]]:
		await put(p[1], p[2], p[3])
		await frames(60)
		var says := "COST %s: " % p[0]
		for n: String in parts:
			var node: Node = parts[n]
			if node == null or not node.has_method("_process"):
				continue
			var most := 0
			var all := 0
			for i in 120:
				var t := Time.get_ticks_usec()
				node._process(1.0 / 60.0)
				t = Time.get_ticks_usec() - t
				most = maxi(most, t)
				all += t
			says += "%s %.2f ms, at most %.2f   " % [n, all / 120000.0, most / 1000.0]
		var whole := 0.0
		for i in 60:
			await get_tree().process_frame
			whole += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 / 60.0
		print(says + "whole frame %.1f ms" % whole)
