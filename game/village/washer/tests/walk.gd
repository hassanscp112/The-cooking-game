extends Node3D
## Can one walk through the washer's house and yard? By the rules a cook's feet follow: from the road in by the front door, to every place of work, out at the back,
## through the lines to the gap in the fence.   godot --headless res://village/washer/tests/walk.tscn     Prints the map of it too, a dot is 0.2 m.

const E := 0.2


func _ready() -> void:
	add_child(Clearing.new())
	var h: Dictionary
	for one: Dictionary in VillageLand.info().houses:
		if one.name == "washer":
			h = one
	var t := VillageLand.house(h)
	var world := func(x: float, z: float) -> Vector2: return Vector2((t * Vector3(x, 0, z)).x, (t * Vector3(x, 0, z)).z)
	var free := {}
	for i in range(-36, 37):
		for j in range(-64, 45):
			var q: Vector2 = world.call(i * E, j * E)
			free[Vector2i(i, j)] = Clearing.room_for(q, Clearing.ground_for(q, Clearing.high(q)), true).distance_to(q) < 0.03
	var seen := {Vector2i(5, 40): true}
	var row: Array[Vector2i] = [Vector2i(5, 40)]
	while row:
		var k: Vector2i = row.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if free.get(k + d, false) and not seen.has(k + d):
				seen[k + d] = true
				row.append(k + d)
	for j in range(44, -65, -1):
		var line := ""
		for i in range(-36, 37):
			var k := Vector2i(i, j)
			line += "." if seen.has(k) else "o" if free[k] else "#"
		print("%6.1f %s" % [j * E, line])
	var bad := 0
	var to := {"front door": Vector2(2.2, 3.6), "the middle": Vector2(1.4, .4), "the boiler": Vector2(-1.9, -1.4), "the drum": Vector2(-1.8, 1.6), "the table": Vector2(-.6, .6), "the shelves": Vector2(3.4, 0), "back door": Vector2(1.7, -3.6),
		"between the lines": Vector2(-3, -7.6), "last line": Vector2(3, -9.2), "the basin": Vector2(-3.4, 6.2), "the gap": Vector2(1.7, -11.4)}
	for g: String in to:
		var k := Vector2i((to[g] / E).round())
		var near := false
		for x in range(-2, 3):
			for y in range(-2, 3):
				near = near or seen.has(k + Vector2i(x, y))
		bad += 0 if near else 1
		print("ok   " if near else "BAD  ", g, "  floor %.2f" % (Clearing.high(world.call(to[g].x, to[g].y)) - t.origin.y))
	# and really walked, at a run, front to back
	var way := [Vector2(1.0, 7.6), Vector2(2.2, 4.6), Vector2(2.2, 2.6), Vector2(1.7, -2.6), Vector2(1.7, -5.0), Vector2(1.7, -11.2)]
	var q: Vector2 = world.call(way[0].x, way[0].y)
	var feet := Clearing.high(q)
	var low := INF
	var most := 0.0
	var secs := 0.0
	for p: Vector2 in way.slice(1):
		var aim: Vector2 = world.call(p.x, p.y)
		while q.distance_to(aim) > 0.1 and secs < 40.0:
			q = Clearing.room_for(q.move_toward(aim, 3.9 * Clearing.pace(q) / 60.0), feet, true)
			var g := Clearing.ground_for(q, feet)
			most = maxf(most, absf(g - feet))
			feet = lerpf(feet, g, 1.0 - exp(-22.0 / 60.0))
			low = minf(low, Clearing.room_at(q))
			secs += 1.0 / 60.0
	print("road to lane straight through the house: %.1f s, biggest step %.2f m" % [secs, most])
	print("all good" if bad == 0 and secs < 20.0 else "BAD")
	get_tree().quit(bad)
