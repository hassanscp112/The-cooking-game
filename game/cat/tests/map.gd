extends "res://tests/moving.gd"
## Where on the counter a kitten fits, as letters:   godot --headless --fixed-fps 60 res://cat/tests/map.tscn -- [x of the cook ...]
## # something stands there   . too tight to sit   o it fits, but would hide something   h it fits, but stands behind something tall   - it fits, but this is kept free for your work   @ it fits and all is well   K the kitten

func tests() -> Array[Callable]:
	return [_map, _nap]



func _map() -> void:
	var cat: Cat = k.get_node("Cat")
	var xs: Array = Array(OS.get_cmdline_user_args()).filter(func(s: String) -> bool: return s.is_valid_float()).map(func(s: String) -> float: return s.to_float())
	for it: Item in k.items.duplicate():                     # these lie only in tests: in the real game what is cut comes out of the crates
		if it.kind in ["carrot", "onion", "mushroom", "meat"] and it.id < 100:
			k.vanish(it)
	for x: float in xs if xs else [0.0]:
		await stand(x, -1.10, Vector3(x, 1, -0.3))
		await wait(7.0)
		var w := cat.ways
		w.look_at_all()
		print("cook at %.2f, kitten at %.2v %s, hidden %.1f, lying %.1f, covers something %s" % [x, cat.kit.at(), cat.kit.pose, w.hidden(cat.kit.at(), Vector3(x, Cat.EYES, c.place.y)), w.hidden(cat.kit.at(), Vector3(x, Cat.EYES, c.place.y), true), cat._covers(c)])
		print("        " + "".join(range(w._wide.x).map(func(i: int) -> String: return "|" if i % 5 == 2 else " ")) + "   | every 0.30, the middle one is 0")
		for y in w._wide.y:
			var line := ""
			for i in w._wide.x:
				var p := w.grid.get_point_position(Vector2i(i, y))
				var s := "#"
				if not w.grid.is_point_solid(Vector2i(i, y)):
					s = "."
					if w.roomy(p):
						s = "@"
						for it in k.items:
							for from: Vector2 in [c.place, Vector2(it.global_position.x, c.place.y)]:
								var v := cat._veil(from, it)
								if v and cat._off(v, p) < cat.HIDES:
									s = "o"
						if cat._hidden(c, p):
							s = "h"
						for r: Rect2 in cat._kept_free():
							if p.distance_to(p.clamp(r.position, r.end)) < Cat.BROAD:
								s = "-"
				if w.cell(cat.kit.at()) == Vector2i(i, y):
					s = "K"
				line += s
			print("%6.2f  %s" % [w.grid.get_point_position(Vector2i(0, y)).y, line])


## a long while with you in the middle: what it does, second by second
func _nap() -> void:
	var cat: Cat = k.get_node("Cat")
	for it: Item in k.items.duplicate():
		if it.kind in ["carrot", "onion", "mushroom", "meat"] and it.id < 100:
			k.vanish(it)
	await stand(0.0, -1.10, Vector3(0, 1, -0.3))
	var was := ""
	for i in 900:
		var now := "%s at %.1v%s%s" % [cat.kit.pose, cat.kit.at(), " walking" if cat.kit.walking() else "", " unseen" if cat._hidden(c, cat.kit.at(), cat.kit.pose in ["loaf", "sleep"]) else ""]
		if now != was and not cat.kit.walking():
			print("%5.1f s  %s" % [i * 0.2, now])
		was = now
		await wait(0.2)
