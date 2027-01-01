extends "res://tests/thumbs.gd"
## What it costs to find the way to a tap, thousandths of a second:   godot --headless --fixed-fps 60 res://tests/errand_cost.tscn


func tests() -> Array[Callable]:
	return [_costs]


func _costs() -> void:
	_on()
	var e := main.touch.errand
	e.flat = f
	var us := Time.get_ticks_usec()
	for i in 2000:
		k.way_for(Vector2(i * 0.002, 3.0), Vector2(i * 0.002, 3.0), 0.0)
	print("one way_for: %.1f us, tables %d, blocks %d" % [(Time.get_ticks_usec() - us) / 2000.0, k.tables.size(), k.blocks.size()])
	var all := []
	for from: Vector2 in [Vector2(1.0, 6.0), Vector2(0.3, -5.0), Vector2(-3.4, -0.8), Vector2(7.0, 1.0), Vector2(-5.0, -6.0), Vector2(-4, 8)]:
		for kind: String in ["carrot", "cauldron", "pot", "bowl", "onion", "knife"]:
			var it := thing(kind)
			if it == null:
				continue
			await stand(from.x, from.y, it.global_position)
			await wait(0.1)
			us = Time.get_ticks_usec()
			var went := e.start(main.view.to_view(at(it.global_position)))
			var longest := Time.get_ticks_usec() - us
			var sum := longest
			if e.has_method("think"):
				while e.on and e.thinks():
					us = Time.get_ticks_usec()
					e.think()
					var d := Time.get_ticks_usec() - us
					longest = maxi(longest, d)
					sum += d
			all.append([sum / 1000.0, longest / 1000.0, kind, from, went, e._path.size()])
			e.stop()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for a: Array in all.slice(0, 8):
		print(a)
	print("usual %.1f ms, longest at once %.1f ms" % [all[all.size() / 2][0], all.map(func(a: Array) -> float: return a[1]).max()])
