extends "res://tests/pan_play.gd"
## pan_play.gd with a word more for travelling, for travel_two.sh:
##   deed WHAT ARGS...     does it as if by hand: deed rein 1, deed sit 0, deed hop, deed wedge false, deed stand 0, deed open 0.0
##   ahead METRES          the host only: the cart is so far already
##   burning              the first evening is over: the fire burns, the tripod stands, and nobody comes to eat
##   travel NAME           one line about all of it, to compare the players

func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var t: Travel = main.kitchen.get_node_or_null("Travel")
	match w[0]:
		"deed":
			t.act(w[1], Array(w.slice(2)).map(func(x: String) -> Variant: return str_to_var(x)))
		"burning":
			main.kitchen.get_node("Guests").coming = false
			(main.kitchen.get_node("Journey") as Journey).fire.unpack({stones = 2, kindled = true, burns = true, poles = 1.0})
			if w.size() > 1:                                     # burning roof: and the cloth roof is there
				var j := main.kitchen.get_node("Journey") as Journey
				j.roof = Journey.DONE
				j.unpack(j.pack())
				t.sail_to = j.sail
		"ahead":
			t.s = float(w[1])
		"travel":
			var cooks := {}
			for c: Cook in main.kitchen.cooks.values():
				cooks[c.seat] = [t.seats.get(c.peer, -1), snappedf(c.head.x, 0.001), snappedf(c.head.y, 0.001), snappedf(c.head.z, 0.001)]
			var things := {}
			for id: int in [0, 3, 5, 6]:                         # board, jug, ladle, bowl
				var it: Item = main.kitchen.thing(id)
				things[str(id)] = [snappedf(it.global_position.x, 0.001), snappedf(it.global_position.y, 0.001), snappedf(it.global_position.z, 0.001)] if it else []
			print("TRAVEL ", JSON.stringify({at = w[1], s = snappedf(t.s, 0.001), v = snappedf(t.v, 0.01), gait = t.gait, place = t.place, wedged = t.wedged, standing = t.standing, hung = t.hung, sail = snappedf(t.journey.sail, 0.01) if t.journey else -1.0, roof = t.journey.roofed() if t.journey else false,
				open = snappedf(t.poles.open, 0.01), pot = snappedf(t._pot_t, 0.01), horse = [snappedf(t.horse.position.x, 0.01), snappedf(t.horse.position.z, 0.01)], cooks = cooks, things = things, clock = Time.get_unix_time_from_system()}))
		_:
			await super(line)
