extends "res://evening/tests/cart.gd"
## Stop in the middle of a day and go on as if nothing had been:
##   godot --headless --fixed-fps 60 res://evening/tests/save.tscn


func tests() -> Array[Callable]:
	super()
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	return [_nothing_yet, _go_on, _another_version, _a_broken_file, _a_new_cart, _the_old_one_again, _on_a_friends_table, _what_others_said, _clean_up]


func start_again() -> void:
	main.start()
	g.coming = true                                          # as in the real game
	await wait(0.3)
	f = k.flat
	c = k.my_cook()


func _nothing_yet() -> void:
	check("no save yet", not Saved.there() and Saved.about() == {} and Saved.read().is_empty())
	main.to_front()
	await wait(0.1)
	check("a test never writes one", not Saved.there())
	main.start()
	f = k.flat
	c = k.my_cook()


func _go_on() -> void:
	await start_again()
	check("a new cart", e.open and e.coins == 0 and Day.number == 1)
	var day: Day = k.get_node("Day")
	day.set_to(17.0, 4)
	e.guests().crowd.on = false                              # nobody else comes in between
	e.coins = 128
	e.pages = [{key = "soup:pot:beef", name = "Old Coat", dish = {what = "soup"}, by = "door", day = 2}]
	e.last = {what = "soup", kinds = {water = 0.8, beef = 0.2}}
	var n := await come("sleeper", {say = "Soft, please.", want = {heat = Worth.WARM}})
	await until(func() -> bool: return e._seen[n].slip and g.who[n].state == "waiting", 60.0)
	e.purse.lay(9990, Vector3(0.3, 1.0, Places.front("bowls")), 6)
	var pot := thing("pot")
	l.brews[pot.id].add({carrot = 700.0, onion = 300.0}, 70.0)
	var knife := thing("knife")
	knife.shelve(false)                                      # out of its rest
	knife.global_position = Vector3(0.30, 1.02, 0.02)
	var held := thing("onion")
	await take(held)
	check("something is in the hand", f.hand().held != null)
	await wait(0.3)
	var soup_was: Dictionary = l.brews[pot.id].parts.duplicate()
	var t0 := Time.get_ticks_usec()
	var whole: Dictionary = k.whole()
	var t1 := Time.get_ticks_usec()
	Saved.write({game = Saved.game(), cart = e.to_keep(), whole = whole})
	Saved.write_soon({game = Saved.game(), cart = e.to_keep(), whole = whole})
	check("one that is written while the cooking goes on is the same", Saved.read().get("whole", {}).size() == whole.size() and Saved.there(), Saved.read().keys())
	print("       whole() %.1f ms, writing %.1f ms, %d bytes" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0, FileAccess.get_file_as_bytes(Saved.dir + Saved.NAME).size()])
	main.to_front()
	await wait(0.3)
	check("it is saved when one stops", Saved.about() == {day = 4, coins = 128}, Saved.about())
	check("nobody sits there any more", g.who.is_empty() and e.papers._slips.values().all(func(s: Dictionary) -> bool: return s.away > 0.0) and not e.open)
	e.coins = 3
	l.brews[pot.id].parts = {water = 100.0}
	await wait(1.0)
	await start_again()
	check("the coins are back", e.coins == 128 and e.purse.shown == 128, [e.coins, e.purse.shown])
	check("the notebook", e.pages.size() == 1 and e.pages[0].name == "Old Coat", e.pages)
	check("the day and the hour", Day.number == 4 and absf(Day.hour - 17.0) < 0.7, [Day.number, Day.hour])
	check("the soup in the pot", absf(l.brews[thing("pot").id].parts.get("carrot", 0.0) - soup_was.carrot) < 20.0, [l.brews[thing("pot").id].parts, soup_was])
	check("the knife where it lay", thing("knife").global_position.distance_to(Vector3(0.30, 1.02, 0.02)) < 0.2, thing("knife").global_position)
	check("the sleeper, still waiting", g.who.size() == 1 and g.who.values()[0].kind == "sleeper" and g.who.values()[0].state == "waiting", g.who.values().map(func(x: Traveler) -> Array: return [x.kind, x.state]))
	var m: int = g.who.keys()[0]
	check("with its slip", e.papers.has(m) and e.slips[m].say == "Soft, please.", e.slips)
	check("the coins on the counter", e.purse.heaps.get(9990, [0, 0])[1] == 6, e.purse.heaps)
	check("what was in the hand is back in its place", f.hand().held == null and k.items.all(func(i: Item) -> bool: return i.holders.is_empty()))
	check("what the door had", e.last == {what = "soup", kinds = {water = 0.8, beef = 0.2}})
	check("and what is on the slip still counts", e.slips[m].want == {heat = Worth.WARM}, e.slips[m])
	var x: float = Evening.SPOTS[e.slips[m].spot]
	var b := bowl_at(2, x, Places.front("bowls"))
	soup(b)
	check("and it still wants to eat, and says something", await until(func() -> bool: return e.slips.get(m, {}).has("verdict"), 40.0) and e.slips[m].verdict.good, e.slips.get(m))


func _another_version() -> void:
	k.get_node("Day").set_to(12.0, 6)
	var was := 6
	await wait(0.1)
	e.coins = 40
	e.purse.clear()
	e.purse.lay(9991, Vector3(0.3, 1.0, Places.front("bowls")), 2)
	e.save()
	var w := Saved.read()
	w.game = "older"
	w.whole = {nonsense = true}
	Saved.write(w)
	e.open = false
	main.to_front()
	await wait(0.2)
	await start_again()
	check("another version: the coins stay, also those that still lay there", e.coins == 42, e.coins)
	check("the day stays", Day.number == was, [Day.number, was])
	check("the table is a fresh one", l.brews[thing("pot").id].parts.keys() == ["water"] and g.who.is_empty(), l.brews[thing("pot").id].parts)


func _a_broken_file() -> void:
	e.coins = 50
	e.save()
	e.coins = 60
	e.save()
	var h := FileAccess.open(Saved.dir + Saved.NAME, FileAccess.WRITE)
	h.store_string("CART....")
	h.close()
	check("a broken file: the one before it counts", Saved.there() and Saved.about().get("coins") == 50, Saved.about())


func _a_new_cart() -> void:
	e.open = false
	main.to_front()
	Saved.start_new()
	check("the old one is laid aside", not Saved.there() and DirAccess.get_files_at(Saved.dir + Saved.ASIDE).size() >= 1, DirAccess.get_files_at(Saved.dir + Saved.ASIDE))
	await start_again()
	var old := Saved.old()
	check("and can be found there", old.size() >= 1 and old[0].coins == 50, old)
	check("a new one begins at nothing", e.coins == 0 and e.pages.is_empty() and Day.number == 1 and absf(Day.hour - Day.FIRST) < 0.1 and e.last.is_empty(), [e.coins, Day.number, Day.hour])


func _the_old_one_again() -> void:
	e.coins = 11
	e.open = true
	main.to_front()
	await wait(0.2)
	var before := Saved.old().size()
	check("the old one comes back", Saved.take_back(Saved.old()[0].file) and Saved.about().coins == 50, Saved.about())
	check("and today's is laid aside instead", Saved.old().size() == before and Saved.old()[0].coins == 11, Saved.old())
	check("nothing happens with a file that isn't there", not Saved.take_back("nope.save") and Saved.about().coins == 50)
	await start_again()
	check("it goes on", e.coins == 50 and Day.number == 1, [e.coins, Day.number])


## who only helps never writes over their own cart
func _on_a_friends_table() -> void:
	e.coins = 7
	e.save()
	k.my_id = 5
	e.unpack(e.pack())
	k.my_id = 1
	e.coins = 999
	e.stop()
	check("a friend's coins are not mine", Saved.about() == {day = 1, coins = 7}, Saved.about())


## what was said at a friend's cart about a dish one helped with comes home too, but brings no other dishes along
func _what_others_said() -> void:
	var p := {key = "soup:pot:beef", name = "Old Coat", dish = {what = "soup"}, by = "door", day = 2, ate = [1, 0, 0]}
	Saved.bring_home(p)
	p.ate = [1, 0, 1]
	Saved.bring_home(p, true)
	Saved.bring_home({key = "tea:coals:mint", name = "Leaf", dish = {what = "tea"}, by = "nest", day = 1, ate = [4, 0, 0]}, true)
	var all := Saved.from_friends()
	check("only the dish one helped with, and how they liked it", all.size() == 1 and all[0].key == p.key and all[0].ate == [1, 0, 1], all)


func _clean_up() -> void:
	for d: String in [Saved.dir + Saved.ASIDE + "/", Saved.dir]:
		for n in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d + n)
		DirAccess.remove_absolute(d)
	check("nothing is left of this test", not DirAccess.dir_exists_absolute(Saved.dir))
