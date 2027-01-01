extends Node
## Does anything in a full basket stick out through its wicker?   godot --headless res://gather/tests/in_basket.tscn

const SETS := [["carrot", "onion", "tomato"], ["carrot"], ["tomato"], ["onion"], ["cucumber", "tomato", "eggplant"], ["bag_lentils", "carrot", "bag_chickpeas"], ["potato", "pepper", "lemon", "spinach"]]


func _ready() -> void:
	await get_tree().process_frame
	var t := Trug.new()
	t.kind = "trug"
	t._dress()
	var bad := 0
	for few: Array in SETS:
		t.things.clear()
		for n in 24:
			var kind: String = few[n % few.size()]
			if Cards.all.has(kind) and t.room(kind):
				t.add(kind)
		var out := 0
		var most := 0.0
		for e in t.things:
			var at := t.place(e)
			var through := 0.0
			for v: Vector3 in Gather.model(e.kind).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p := at * v
				if p.y < Trug.BRIM - 0.005:
					var w := Trug._wall(p.y) + 0.02
					through = maxf(through, (Vector2(p.x / (Trug.AX * w), p.z / (Trug.AZ * w)).length() - 1.0) * 0.17)
			most = maxf(most, through)
			out += int(through > 0.002)
		bad += int(out > 0)
		print("%s %s: %d of %d stick out, at most %.3f m" % ["ok   " if out == 0 else "WRONG", few, out, t.things.size(), most])
	t.free()
	print("BASKET %d wrong" % bad)
	get_tree().quit(1 if bad else 0)
