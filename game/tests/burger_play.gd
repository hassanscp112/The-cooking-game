extends "res://tests/pan_play.gd"
## Like pan_play.tscn, with a few words more for burgers:
##   fire (the manqal burns, the plate is hot), ball X Z [GRAMS] [HIGH MM] [DONE BROWN] (falls on the plate, seen from its middle; already so flat),
##   put KIND X Z [HIGH] (a thing lies there on the plate), give KIND (one lies on the counter before you)


func _plate() -> Item:
	return (main.kitchen.get_node("Burger") as Burgers).plate


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"fire":
			k.get_node("Manqal").add_coal(1.2, 1.0, -0.18)
			_fry().irons[_plate().id].heat = 0.86
		"ball":
			var at := _plate().global_transform * Vector3(float(w[1]), 0.03, float(w[2]))
			var p := k.make("patty", k.new_id(), Transform3D(Basis(Vector3.UP, randf() * TAU), at)) as Patty
			p.set_boss(k.me())
			if w.size() > 3:
				p.made_of(Mix.new({beef = float(w[3]) * 0.90, tail_fat = float(w[3]) * 0.10}, 1.0, 0.6))
			if w.size() > 4:
				p.high = float(w[4]) * 0.001
				p.rag = 1.0
				p.lace = 0.015
				p.reshape()
			if w.size() > 6:
				await get_tree().create_timer(0.4).timeout
				var s: Skillet.Sear = _fry().sears[p.id]
				s.done = float(w[5])
				s.brown = PackedFloat32Array([float(w[6]) * 0.6, 0, float(w[6]) * 0.6, float(w[6]) * 0.6, float(w[6]), float(w[6]) * 0.6])
				_fry()._show(p.id, s)
		"put":
			var it := k.make(w[1], k.new_id(), _plate().global_transform * Transform3D(Basis(), Vector3(float(w[2]), 0.012, float(w[3]))))
			it.set_boss(k.me())
		"give":
			var it := k.make(w[1], k.new_id(), Transform3D(Basis(), Vector3(float(w[2]), Kitchen.TOP + 0.01, float(w[3]))))
			it.set_boss(k.me())
		"flip":
			for b: Tumble.Bit in _fry().pans[_plate().id].bits:
				_fry().pans[_plate().id].turn_over(b, Vector3.BACK)
		_:
			await super._do(line)
