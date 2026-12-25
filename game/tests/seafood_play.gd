extends "res://tests/play.gd"
## Plays like play.gd, and knows a few words more about fish:
##   stand N FAR DEGREES    an open, flat, seasoned carp stands on stakes N (0, 1, 2)
##   carp X Y Z             an open flat carp lies there
##   rings                  how the three rings are
##   season N               turmeric, salt and tamarind on it
##   haste X                the fire works so many times faster
##   secs S                 the fire works for S seconds at once
##   fish                   how all open carp are


func _sea() -> Seafood:
	return main.kitchen.get_node("Seafood")


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"stand":
			var it := main.kitchen.make("carp_open", main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 1.3, 0))) as Carp
			it.pressed = 1.0
			_sea().put_on(it, _sea().stands[int(w[1])], float(w[2]), deg_to_rad(float(w[3])))
		"carp":
			var it := main.kitchen.make("carp_open", main.kitchen.new_id(), Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3])))) as Carp
			it.pressed = 1.0
		"rings":
			for s in _sea().stands:
				print("RING far %.2f turn %.2f peek %.2f fish %s job %s" % [s.far, s.turn, s.peek, s.id, main.kitchen.my_cook().hands[0].mood])
		"season":
			var it := _sea().stands[int(w[1])].fish
			for j in 7:
				for i in 9:
					var p := it.at((i + 0.5) / 9.0, (j + 0.5) / 7.0)
					it.strew("turmeric", p, 0.32 + 0.12 * sin(i * 2.1 + j), 0.045)
					it.strew("tamarind", p, 0.22 + 0.10 * sin(i * 1.3 + j * 2.2), 0.045)
			for j in 14:
				it.strew("salt", it.at(fposmod(j * 0.618, 1.0), fposmod(j * 0.381 + 0.1, 1.0)), 0.7, 0.03)
		"haste":
			_sea().haste = float(w[1])
		"secs":
			for i in int(float(w[1]) * 4.0):
				_sea()._warm(0.25)
		"fish":
			for it in main.kitchen.items:
				if it is Carp and it.opened():
					print("FISH %d done %.2f inside %.2f skin %.2f hot %.2f wet %.2f at %s" % [it.id, Carp.mean(it.done), Carp.mean(it.brown[0]), Carp.mean(it.brown[1]), it.hot, Carp.mean(it.wet[0]), it.global_position.snappedf(0.01)])
		_:
			await super._do(c)
