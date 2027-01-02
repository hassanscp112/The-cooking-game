extends "res://great/floor/look.gd"
## Pictures of the whole wood, as great/floor/look.gd takes them (the same words): look.tscn -- OUT_DIR "hour 11; cam X Z TOX TOY TOZ HIGH FOV; shot NAME"
## and: ride METRES_A_SECOND SECONDS : rides straight on from `cam` in real time without drawing, 60 steps a second. How long does each step take, is every piece there in time?


func _init() -> void:
	wood.free()
	wood = GreatWood.new()


func _ready() -> void:
	cam.far = 12500.0
	super()
	cam.far = 12500.0


func _exit_tree() -> void:
	print("pieces made: ", (wood as GreatWood).made, ", asked before they were there: ", (wood as GreatWood).late)


func _do(w: PackedStringArray, out: String) -> void:
	if not w.is_empty() and w[0] == "shot":                     # coming out of the wood the air clears slowly; a picture doesn't wait for that
		wood.see(cam, true)
		for i in 60:
			wood.air.see(cam)
		wood.show_hour()
	if not w.is_empty() and w[0] == "without":                  # without cards / rings : of the far view only the other half
		for n: Node in (wood as GreatWood).far.get_children():
			n.visible = (n is MultiMeshInstance3D) == (w[1] == "rings")
		return
	if w.is_empty() or w[0] != "ride":
		await super(w, out)
		return
	wood.see(cam, true)
	var ahead := -cam.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized() * float(w[1]) / 60.0
	var times := PackedFloat32Array()
	var parts := [0, 0, 0, 0]
	var late := {near = 0, far = 0}
	var least := {near = INF, far = INF}                       # how near a piece was that had not come yet
	wood.longest = 0
	pix.view.render_target_update_mode = SubViewport.UPDATE_DISABLED      # nothing is drawn, but the engine still takes in all that has changed, or that would pile up
	RenderingServer.force_draw(false)
	var taken_in := PackedFloat32Array()
	var begin := Time.get_ticks_usec()
	for i in int(float(w[2]) * 60.0):
		cam.position += ahead
		cam.position.y = wood.high(Vector2(cam.position.x, cam.position.z)) + 2.35
		var t := Time.get_ticks_usec()
		wood.see(cam)
		t = Time.get_ticks_usec() - t
		times.append(t / 1000.0)
		t = Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		taken_in.append((Time.get_ticks_usec() - t) / 1000.0)
		for k in 4:
			parts[k] = maxi(parts[k], wood.took[k])
		for k: String in late:
			var d := 1e9
			for z in range(-8, 9):
				for x in range(-8, 9):
					var at := Vector2i(floori(cam.position.x / 32.0) + x, floori(cam.position.z / 32.0) + z)
					if wood.tiles.has(at) and wood.tiles[at][k] == 2:
						continue
					d = minf(d, Vector2(maxf(maxf(at.x * 32.0 - cam.position.x, cam.position.x - at.x * 32.0 - 32.0), 0.0), maxf(maxf(at.y * 32.0 - cam.position.z, cam.position.z - at.y * 32.0 - 32.0), 0.0)).length())
			least[k] = minf(least[k], d)
			late[k] += int(d < (ForestFloor.GROUND.y if k == "near" else 180.0))
		var rest := begin + (i + 1) * 16667 - Time.get_ticks_usec()
		if rest > 0:
			OS.delay_usec(rest)
	times.sort()
	taken_in.sort()
	var n := times.size()
	print("ride: the engine takes in what has changed: in the middle %.2f ms, 99 of 100 under %.2f, longest %.2f" % [taken_in[n / 2], taken_in[n * 99 / 100], taken_in[n - 1]])
	print("ride: %d steps, in the middle %.2f ms, 99 of 100 under %.2f, longest %.2f; the longest of its parts (sorting trees, asking, what has come, putting up): %s; longest single job %.2f ms" % [n, times[n / 2], times[n * 99 / 100], times[n - 1], parts, wood.longest / 1000.0])
	print("ride: nearest gap in the fine ground %.0f m (seen from %.0f), in the trees and plain ground %.0f m; steps with a gap in sight: %s; took %.1f s for %s; memory %.0f MB" % [least.near, ForestFloor.GROUND.y, least.far, late, (Time.get_ticks_usec() - begin) / 1e6, w[2], OS.get_static_memory_usage() / 1e6])
