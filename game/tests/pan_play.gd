extends "res://tests/play.gd"
## Like play.tscn, with a few words more for the frying pan:
##   dinner [HOW MUCH] (cut food falls into the pan), beef, heat H (how hot the iron is at once), brown SECONDS (as if it had fried that long),
##   over [S] (look at the pan), flick FAR S (heights of the picture, seconds)


func _fry() -> Frying:
	return main.kitchen.get_node("Frying")


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"dinner":
			InPan.dinner(k, float(w[1]) if w.size() > 1 else 1.0)
		"beef":
			InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.022).slice(1, 4))
		"whole":                                             # whole ones, which every table knows
			InPan.fill(k, InPan.whole(k, "mushroom").slice(0, 3) + InPan.whole(k, "onion").slice(0, 2) + InPan.whole(k, "carrot").slice(0, 1))
		"lies":                                              # one line per piece in the pan, to compare tables
			for id: int in _fry().pans:
				var t: Tumble = _fry().pans[id]
				var pan := k.thing(id)
				print("PAN %d at %.3f %.3f %.3f awake %s held %d" % [id, pan.global_position.x, pan.global_position.y, pan.global_position.z, t.awake, pan.holders.size()])
				for b in t.bits:
					var p := t.now.affine_inverse() * b.at.origin
					print("BIT %d %s side %d at %.4f %.4f %.4f" % [b.id, k.thing(b.id).kind, b.side, p.x, p.y, p.z])
			for it in k.items:
				if it.kind in ["mushroom", "onion", "carrot"] and it.id < Pantry.FIRST:
					print("AT %d %s %.3f %.3f %.3f in %d" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z, it.inside.id if it.inside else -1])
		"heat":
			for id: int in _fry().heat:
				_fry().heat[id] = float(w[1])
		"brown":
			for i in int(float(w[1]) / 0.12):
				for id: int in _fry().pans:
					_fry()._fry(k.thing(id), _fry().pans[id], 0.12)
		"over":
			var s := 0.0
			while s < (float(w[1]) if w.size() > 1 else 0.5):
				k.flat.look_to(InPan.pan(k).global_position + Vector3.UP * 0.02)
				await get_tree().process_frame
				s += get_process_delta_time()
		"flick":
			await super._do("down")
			await super._do("wait 0.3")
			await super._do("drag 0 -%s %s" % [w[1], w[2]])
			await super._do("up")
		_:
			await super._do(line)
