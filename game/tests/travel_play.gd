extends "res://tests/pan_play.gd"
## pan_play.gd with a word more for travelling, for travel_two.sh:
##   deed WHAT ARGS...     does it as if by hand: deed rein 1, deed sit 0, deed hop, deed hitch true, deed reins true, deed open 1.0
##   take poles, lay poles cart    with real hands: the poles, the pot or the wedge
##   horse                 waits until it stands before the cart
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
		"horse":                                                 # it has to walk over first
			while not t.ready_for_it():
				await main.get_tree().process_frame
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
			for it: Item in [t.poles, t.pot, t.wedge]:
				things[it.kind] = [snappedf(it.global_position.x, 0.001), snappedf(it.global_position.y, 0.001), snappedf(it.global_position.z, 0.001)]
			print("TRAVEL ", JSON.stringify({at = w[1], s = snappedf(t.s, 0.001), v = snappedf(t.v, 0.01), gait = t.gait, place = t.place, wedge = t.wedge.where, poles = t.poles.where, pot = t.pot.where, hitched = t.hitched, reins = t.reins, shaft = snappedf(t.shaft, 0.01), roof = t.journey.roofed() if t.journey else false,
				open = snappedf(t.poles.open, 0.01), held = [t.poles, t.pot, t.wedge].map(func(it: Item) -> int: return it.holders.size()), horse = [snappedf(t.horse.position.x, 0.01), snappedf(t.horse.position.z, 0.01)], cooks = cooks, things = things, clock = Time.get_unix_time_from_system()}))
		"take":                                                  # take poles: into my hands, the way the hands do it
			var it := _gear(t, w[1])
			for h: Hand in main.kitchen.my_cook().hands.slice(0, 2 if it.card.has("two") else 1):
				h.aim = it.global_transform * it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK)
				main.kitchen.grab(h, it, it.global_transform.affine_inverse() * h.aim)
		"lay":                                                   # lay poles cart: out of my hands and onto its place
			var it := _gear(t, w[1])
			for h: Hand in main.kitchen.my_cook().hands:
				if h.held == it:
					main.kitchen.release(h)
			t.act("lay", [it.id, w[2], 0.0])
		_:
			await super(line)


func _gear(t: Travel, what: String) -> Item:
	return {poles = t.poles, pot = t.pot, wedge = t.wedge}[what]
