extends "res://tests/film_village.gd"
## A cook visits the beekeeper in the real game: up to the door, in, round the pot, a look up at the combs, out again. Says BAD when the feet do not get there.
##   godot --headless --fixed-fps 60 res://village/bees/tests/visit.tscn -- WAYS.json visit HOUR       only the feet; any file with {"ways": {}} does for WAYS.json
##   godot --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://village/bees/tests/visit.tscn -- WAYS.json visit HOUR

const LOOKS := {"the wax bench": [2.9, 1.6, -0.22], "the hearth": [1.62, -2.02, -0.22], "the honey": [-0.05, -3.55, -0.08], "the bed": [-2.7, -1.5, -0.35], "the table": [-2.6, 1.7, -0.25]}      # where one looks from there
const WAY := [["the steps", 0.1, 5.6, -0.10], ["the door", 0.0, 4.0, -0.10], ["inside", 0.1, 2.3, -0.08], ["the wax bench", 1.3, 1.2, -0.16], ["the hearth", 1.05, -0.95, -0.12],
		["the honey", -0.25, -2.0, -0.12], ["the bed", -1.45, -0.6, -0.25], ["the table", -1.55, 0.75, -0.1], ["the way out", -0.05, 2.6, 0.0], ["the door again", 0.0, 4.4, 0.0], ["the garden", 0.4, 7.4, 0.0]]


func visit(more: Array) -> void:
	hour(float(more[0]) if more else 15.0)
	var at := func(x: float, z: float) -> Vector2: return _house("bees", Vector2(x, z))
	var a: Vector2 = at.call(1.0, 10.5)
	await put(a.x, a.y, at.call(0.0, 0.0), 0.06)
	await frames(60)
	roll(true)
	await frames(20)
	var bad := 0
	for w: Array in WAY:
		var q: Vector2 = at.call(w[1], w[2])
		var points: Array[Vector2] = [q]
		await walk(points, false, w[3])
		var off := c.place.distance_to(q)
		bad += int(off > 0.4)
		print("%s %s, %.2f m off, feet %.2f" % ["ok  " if off <= 0.4 else "BAD ", w[0], off, c.stride.feet])
		if w[0] == "inside" or w[0] == "the honey":
			if w[0] == "the honey":
				await look_at_(at.call(-0.05, -3.55), -0.08, 50)
			await look_at_(at.call(-0.2, -0.12), 0.42 if w[0] == "inside" else -0.35, 50)
			await frames(25)
			print("LOAD %s: %d draws, %d triangles" % [w[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		elif LOOKS.has(w[0]):
			await look_at_(at.call(LOOKS[w[0]][0], LOOKS[w[0]][1]), LOOKS[w[0]][2], 48)
	await look_at_(at.call(-6.3, 2.3), -0.08, 70)
	await frames(30)
	roll(false)
	print("all good" if bad == 0 else "%d BAD" % bad)


func look_at_(q: Vector2, pitch: float, n: int) -> void:
	for i in n:
		var d := q - c.place
		c.yaw += angle_difference(c.yaw, atan2(-d.x, -d.y)) * 0.07
		c.pitch = lerpf(c.pitch, pitch, 0.07)
		await get_tree().process_frame
