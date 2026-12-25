extends "res://tests/moving.gd"
## A map of where the cats can walk, drawn with letters:   godot --headless --fixed-fps 60 res://cats/tests/ways.tscn
func tests() -> Array[Callable]:
	return [_map]

func _map() -> void:
	await wait(0.5)
	var t := Time.get_ticks_usec()
	var w := CatWays.new(k)
	print("made in %.1f ms, %d squares, %d of them land" % [(Time.get_ticks_usec() - t) / 1000.0, w._wide.x * w._wide.y, w._land.size()])
	t = Time.get_ticks_usec()
	while w._rounds == 0:
		w.look()
	print("looked at in %.1f ms, %d things" % [(Time.get_ticks_usec() - t) / 1000.0, w._things.size()])
	for y in w._wide.y:
		var line := ""
		for x in w._wide.x:
			var c := Vector2i(x, y)
			var p := w.grid.get_point_position(c)
			line += "~" if Clearing.water_at(p) > -INF else "#" if w._things.has(c) and not w._built(p) else "O" if w._built(p) else "x" if w.grid.is_point_solid(c) else "." if w.calm(p) else ","
		print("%6.1f " % w.grid.get_point_position(Vector2i(0, y)).y, line)
	t = Time.get_ticks_usec()
	var p := w.way(Vector2(-3.0, 1.0), Vector2(4.8, 8.0))
	print("a way in %.1f ms: %s" % [(Time.get_ticks_usec() - t) / 1000.0, p])
