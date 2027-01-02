extends "res://trader/tests/friends_play.gd"
## One of the cooks in the check friends.sh in this folder. More commands than in trader/tests/friends_play.gd:
##   pours KIND N      so many grains fall out of that bowl at the mortar, as when my hand tips it        strews N   so much charcoal out of its basket
##   box               a full box for the mortar lies by it. Everybody who is there says so                    sweeps     I take it, and press the button that puts things away
##   eggs N            so many eggs go, one after the other
##   empties N         all bowls of the mortar have only such a part left                                 levels WORD   one line about all that is counted


func _bowl(kind: String) -> Mortars.SpiceBowl:
	var mo: Mortars = main.kitchen.get_node("Mortars")
	for id: int in mo.stocks:
		if mo.stocks[id].kind == kind:
			return mo.stocks[id]
	return null


func _sees(w: PackedStringArray) -> bool:
	if w[1] == "stations":                                   # need stations: mortar, pan and manqal stand here, with all that belongs to them
		return main.kitchen and main.kitchen.has_node("Mortars") and _bowl("saffron") != null and Stock.at(main.kitchen).pantry().crate("egg") != null and not main.kitchen.of("charcoal").is_empty()
	if w[1] == "bowl":                                       # need bowl KIND GRAMS
		return absf(Stock.at(main.kitchen).left(_bowl(w[2]).it) - float(w[3])) < 1.0
	return super(w)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	var st := Stock.at(k)
	match w[0] if w else "":
		"pours":
			var mo: Mortars = k.get_node("Mortars")
			var s := _bowl(w[1])
			for i in int(w[2]) / 5:
				mo._pour(s, null, 5, randi() & 0xffff)
				mo._poured[Vector2i(s.it.id, -1)] = int(mo._poured.get(Vector2i(s.it.id, -1), 0)) + 5
				await get_tree().create_timer(0.15).timeout
		"strews":
			st.strewed(k.of("charcoal")[0], float(w[1]))
		"eggs":
			for i in int(w[1]):
				var it := st.pantry().crate("egg").gives(Vector3.ZERO)
				it.shelve(false)
				k.vanish(it)
				await get_tree().create_timer(0.3).timeout
		"empties":
			for it in st.vessels("mortar_box"):
				if it.card.has("stocked"):
					st.strewed(it, Stock.full(it) * (1.0 - float(w[1])))
		"box":                                               # everybody who is here makes it, with the same number
			var by: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Mortars.SPOT)[0]
			var on := by.out(Vector2(0.9, -0.5))
			k.make("bag_mortar_box", 999900, Transform3D(Basis(), Vector3(on.x, Clearing.high(on) + 0.05, on.y)))
		"sweeps":
			var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Mortars.SPOT)[0]
			var q := t.out(Vector2(0.0, -0.80))
			var me := k.my_cook()
			me.place = q
			me.stride.feet = Clearing.high(q)
			await get_tree().create_timer(0.3).timeout
			k.flat.look_to(Vector3(t.at.x, t.top, t.at.y))
			await get_tree().create_timer(0.3).timeout
			var it := k.thing(999900)
			k.flat._choose_grip(me.hands[0], it)
			k.grab(me.hands[0], it, me.hands[0].grip)
			await get_tree().create_timer(0.6).timeout
			k.flat.back = true
			await get_tree().create_timer(3.5).timeout
			print("SWEPT with %s in the hand" % me.hands[0].held)
		"levels":
			var all := {}
			for it in k.items:
				if Stock.runs_out(it):
					all["%s %d" % [it.kind, it.id]] = snappedf(st.left(it), 0.1)
			for cr in st.pantry().others:
				all[cr.kind] = cr.left
			print("LEVELS %s " % w[1], JSON.stringify(all, "", true))
		_:
			await super(c)
