extends "res://tests/run.gd"
## Checks the rules of the soup without a screen:
##   godot --headless --fixed-fps 60 res://tests/soup.tscn

var l: Liquids


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.ladle(k)
	l = k.get_node("Liquids")
	await wait(0.2)
	l.brews[thing("ladle").id].parts.clear()                # it comes full out of the big pot
	l.brews[thing("ladle").id].bits.clear()
	l.brews[thing("ladle").id]._sum = -1.0
	var all := [_hollows, _colours, _ladle_to_bowl, _jug_to_pot, _too_full, _swimming, _eating, _back_again]
	var only := OS.get_cmdline_user_args()
	for t: Callable in all:
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		if held():
			k.release(k.flat.hand())
		k.tidy()
		await wait(0.6)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func ml(it: Item) -> float:
	return l.brews[it.id].amount()


## everything there is, in the vessels and on its way
func all_of_it() -> float:
	var s := 0.0
	for b: Brew in l.brews.values():
		s += b.amount()
	for f: Array in l._falling:
		s += Brew.amount_of(f[2])
	return s


func all_pieces() -> int:
	return 16 + 18 + 15 + 13


func _hollows() -> void:
	for v in l._vessels:
		var h := Hollow.of(v)
		check("%s: a sensible size" % v.kind, h.room > 150.0 and h.room < (30000.0 if v.kind == "cauldron" else 12000.0), h.room)
		check("%s: upright it keeps all" % v.kind, h.keeps(0.0) > h.room * 0.99, h.keeps(0.0))
		var last := h.room + 1.0
		for i in 13:
			var now := h.keeps(deg_to_rad(i * 10.0))
			check("%s: tipped further it keeps less (%d)" % [v.kind, i * 10], now <= last + h.room * 0.01, [last, now])
			last = now
		check("%s: upside down it is empty" % v.kind, last < h.room * 0.03, last)
		check("%s: half full is lower than full" % v.kind, h.level(h.room * 0.5, 0.0) < h.level(h.room, 0.0) - 0.01)


func _colours() -> void:
	var b := Brew.new({broth = 1000.0}, 90.0)
	var gold := b.colour()
	b.add({beet = 300.0}, 10.0)
	check("beetroot makes it red", b.colour().g < gold.g * 0.6 and b.colour().r > 0.3, b.colour())
	check("and cooler", b.heat < 75.0 and b.heat > 65.0, b.heat)
	var red := b.colour()
	b.add({cream = 600.0}, 10.0)
	check("cream makes it lighter", b.colour().get_luminance() > red.get_luminance() * 1.3, b.colour())
	var out := b.take(500.0)
	check("nothing gets lost", absf(b.amount() + Brew.amount_of(out) - 1900.0) < 0.01)


func _ladle_to_bowl() -> void:
	await stand(0.1)
	var pot := thing("pot")
	var ladle := thing("ladle")
	var bowl := thing("bowl", 1)
	var before := all_of_it()
	await pick(ladle, Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.14, 0))
	k.flat.grip = true
	await wait(0.4)
	check("over the soup the ladle stirs", k.flat.state == FlatHands.STIR, k.flat.job)
	for i in 60:
		await get_tree().process_frame
		k.flat.drag += Vector2.from_angle(i * 0.1) * 0.012
	check("the soup goes round", absf(l.flows[pot.id].turn) > 1.0, l.flows[pot.id].turn)
	k.flat.grip = false
	await wait(0.7)
	check("the ladle comes up full", ml(ladle) > Hollow.of(ladle).room * 0.85, ml(ladle))
	await look(bowl, Vector3(0, 0.05, 0))
	var pieces: int = l.brews[ladle.id].pieces()
	check("with pieces in it", pieces > 0 and pieces + l.brews[pot.id].pieces() == all_pieces(), [pieces, all_pieces()])
	check("and is still full over the bowl", ml(ladle) > Hollow.of(ladle).room * 0.8, ml(ladle))
	k.flat.grip = true
	await wait(0.4)
	check("there it pours", k.flat.state == FlatHands.WORK and k.flat.job == "pour", [k.flat.state, k.flat.job])
	await drag(Vector2(0, 0.5), 0.6)
	await wait(1.4)
	check("one pull empties it", ml(ladle) < Hollow.of(ladle).room * 0.06, ml(ladle))
	check("into the bowl", ml(bowl) > Hollow.of(ladle).room * 0.8, ml(bowl))
	check("the pieces too", l.brews[bowl.id].pieces() == pieces and l.brews[ladle.id].pieces() == 0, l.brews[bowl.id].bits)
	await wait(1.0)
	check("and they are seen in there", l.bits.all.filter(func(b: Bits.Bit) -> bool: return b.home == bowl.id and not b.falls).size() == pieces)
	check("and nothing is lost on the way", absf(all_of_it() - before) < 6.0, all_of_it() - before)
	k.flat.grip = false
	await wait(0.4)


func _jug_to_pot() -> void:
	await stand(-0.2)
	var pot := thing("pot")
	var jug := thing("jug", 1)
	var had := ml(pot)
	var gold: Color = l.brews[pot.id].colour()
	var before := all_of_it()
	await pick(jug, Vector3(0, 0.1, 0))
	await look(pot, Vector3(0, 0.14, 0))
	check("a jug that is carried spills nothing", ml(jug) > 2599.0, ml(jug))
	k.flat.grip = true
	await wait(0.4)
	await drag(Vector2(0, 0.42), 0.5)
	await wait(1.5)
	check("beetroot runs into the pot", ml(pot) > had + 100.0, ml(pot) - had)
	check("and all of it", absf(all_of_it() - before) < 1.0, all_of_it() - before)
	check("the soup turns red", l.brews[pot.id].colour().g < gold.g * 0.9, l.brews[pot.id].colour())
	await drag(Vector2(0, -0.6), 0.3)
	await wait(0.6)
	var now := ml(jug)
	await wait(0.4)
	check("upright again it stops", absf(ml(jug) - now) < 0.5 and now > 300.0, [now, ml(jug)])
	k.flat.grip = false
	await wait(0.4)


func _too_full() -> void:
	var bowl := thing("bowl", 1)
	l.brews[bowl.id] = Brew.new({broth = Hollow.of(bowl).room + 200.0}, 50.0)
	await wait(5.0)
	check("a bowl runs over down to its rim", ml(bowl) < Hollow.of(bowl).room + 3.0 and ml(bowl) > Hollow.of(bowl).room * 0.95, ml(bowl))


func _swimming() -> void:
	await stand(0.1)
	var pot := thing("pot")
	for n in 2:
		await pick(thing(["onion", "carrot"][n]))
		await look(pot, Vector3(0, 0.14, 0))
		await click()
	await wait(1.5)
	var top: float = l.tops[pot.id].high
	for n in 2:
		var o := thing(["onion", "carrot"][n])
		check("the %s swims" % o.kind, inside(o, pot) and absf(o.global_position.y - top) < 0.06, [o.global_position.y - top, o.global_position - pot.global_position, o.inside, o.holders, o.linear_velocity])
	var given := ml(pot)
	await pick(thing("ladle"), Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.14, 0))
	k.flat.grip = true
	await wait(0.4)
	for i in 300:
		await get_tree().process_frame
		k.flat.drag += Vector2.from_angle(i * 0.16) * 0.02
	check("stirred hard, both stay in", inside(thing("onion"), pot) and inside(thing("carrot"), pot))
	check("they give their colour away", l.brews[pot.id].parts.has("onion") and l.brews[pot.id].parts.has("carrot") and ml(pot) > given, l.brews[pot.id].parts)
	k.flat.grip = false
	await wait(0.5)


func _eating() -> void:
	var bowl := thing("bowl", 1)
	check("an empty bowl tastes of nothing", l.taste(bowl).is_empty())
	l.brews[bowl.id] = Brew.new({"broth": 400.0, "cream": 100.0, "#meat": 2, "#carrot": 3}, 80.0)
	await wait(0.1)
	var t := l.taste(bowl)
	check("a full one does", absf(t.amount - 500.0 / Hollow.of(bowl).room) < 0.02 and t.heat > 0.6 and absf(t.parts.broth - 0.8) < 0.01, t)
	check("and says which pieces", t.pieces == {"meat": 2, "carrot": 3}, t.pieces)
	l.drink(bowl, 0.1)
	await wait(0.2)
	check("a mouthful makes it less", absf(l.taste(bowl).amount - t.amount + 0.1) < 0.01, l.taste(bowl).amount)
	for i in 12:
		l.drink(bowl, 0.1)
	check("until it is empty", l.taste(bowl).is_empty(), l.taste(bowl))


func _back_again() -> void:
	var pot := thing("pot")
	l.brews[pot.id].add({beet = 900.0}, 20.0)
	k.tidy()
	await wait(0.2)
	check("tidied up, the pot is as it was", l.brews[pot.id].parts.size() == 1 and l.brews[pot.id].pieces() == all_pieces() and absf(ml(pot) - 6700.0) < 1.0, l.brews[pot.id].parts)
	var p := l.pack()
	l.brews[pot.id].take(3000.0)
	l.unpack(p)
	check("a friend who comes later gets the same pot", absf(ml(pot) - 6700.0) < 1.0, ml(pot))
