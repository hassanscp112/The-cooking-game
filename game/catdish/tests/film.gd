extends "res://cats/tests/film.gd"
## The cats' film with words for their dish:   godot res://catdish/tests/film.tscn -- OUT_DIR "start; freeze 1; scraps meat 1 carrot 2; seat Smoke 40; shot a"
## scraps KIND N ... (so many lie in it, cut small where one can), whole KIND N ... (not cut: friends see them, too), into NAME KIND N ... (so many cut pieces into that bowl, or onto that board), gone NAME (what lies in it is taken away), soup ML (is poured into the dish), seat NAME DEGREES (that cat eats already, 0 is the side
## where the cook stands), hungry (all of them, now), dish (what is in it, and who is at it), ondish [S] (you look at it)

var _n := 0


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var d: CatDish = main.kitchen.get_node_or_null("CatDish") if main and main.kitchen else null
	match w[0] if not w.is_empty() else "":
		"scraps", "whole":
			for i in range(1, w.size() - 1, 2):
				for n in int(w[i + 1]):
					var it := main.kitchen.make(w[i], main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, _n * 1.1), Vector3(0, 2.5, 0)))
					var some: Array = [it]
					if w[0] == "scraps" and it is Food and w[i] in ["meat", "carrot", "onion", "tomato", "potato", "cucumber", "lamb", "mushroom", "beetroot"]:
						some = InPan.cut(main.kitchen, it, 0.014, 1)
					await get_tree().process_frame
					for o: Item in some:
						var at := Vector2.from_angle(_n * 2.4) * 0.14 * sqrt(float(_n % 7) / 7.0)
						o.set_boss(main.kitchen.me())
						o.global_transform = Transform3D(Basis.from_euler(Vector3(_n * 1.3, _n * 0.7, _n * 2.1)), d.global_position + Vector3(at.x, 0.16 + 0.02 * (_n % 5), at.y))
						o.reset_physics_interpolation()
						o.fly(Vector3.ZERO, Vector3.ZERO)
						_n += 1
						if _n % 5 == 0:
							await get_tree().create_timer(0.05).timeout
		"into":
			var v := thing(w[1])
			var all: Array[Item] = []
			for i in range(2, w.size() - 1, 2):
				var it := main.kitchen.make(w[i], main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 2.5, 0)))
				var some: Array = [it] if it.kind in CatDish.BONES or w[i] == "flatbread" else InPan.cut(main.kitchen, it, 0.012, 1).slice(0, int(w[i + 1]))
				for o: Item in some:
					o.set_boss(main.kitchen.me())
					var n := all.size()
					var q := Vector2.from_angle(n * 2.4) * v.round_part() * 0.5 * sqrt(float(n % 8) / 8.0)
					o.global_transform = v.global_transform * Transform3D(Basis.from_euler(Vector3(0, n, 0)), Vector3(q.x, 0.022 + 0.011 * (n / 8), q.y))
					all.append(o)
			v.fill(all)
		"gone":
			for o in thing(w[1]).cargo.duplicate():
				main.kitchen.remove_item(o.id)
		"soup":
			(main.kitchen.get_node("Liquids") as Liquids).fill(d.dish, {water = float(w[1]) * 0.9, cream = float(w[1]) * 0.1}, 45.0)
		"seat":
			var x: CampCat = (main.kitchen.get_node("Cats") as Cats).cat(w[1])
			var out := Vector2(0, -1).rotated(deg_to_rad(float(w[2])))
			var p := Vector2(d.position.x, d.position.z) + out * float(x.kit.breed.eats)
			x.starts(p, CampCat._towards(p, Vector2(d.position.x, d.position.z)), "eat")
		"hungry":
			for x: CampCat in (main.kitchen.get_node("Cats") as Cats).cats:
				x.full = 0.0
		"dish":
			print("DISH ", d._inside.size(), " things, ", roundi(d.flows()), " ml, ", roundi(d.grain()), " ml of grains, for ", d.giver, ": ", (main.kitchen.get_node("Cats") as Cats).cats.map(func(x: CampCat) -> String: return "%s %s %s" % [x.name, x.plan, x.kit.pose]))
		"ondish":
			await _look(func() -> Vector3: return d.global_position + Vector3.UP * 0.06, float(w[1]) if w.size() > 1 else 0.3)
		_:
			await super(c)
