extends "res://tests/moving.gd"
## Is there always somebody to serve? A stand-in cook works through whole days, and the clock runs as in the real game:
##   godot --headless --fixed-fps 20 res://travelers/tests/whole_day.tscn -- [DAY POT BOWLS HAND COOKS DAYS FROM TO SIDE]
## DAY: which one it begins with; POT: seconds until a pot of soup is ready; BOWLS: how many come out of it; HAND: seconds to fill one and set
## it down; COOKS: so many work like that; DAYS: how many in a row; FROM, TO: only these hours (0 0: all of them);
## SIDE: so many litres of a good soup hang over the campfire each morning, for everybody to take a cup of (0: nothing in there)

var e: Evening
var g: Guests
var l: Liquids
var _id := 90000
var _pots := []                                           # one for each cook: {ready: in so many seconds, left: bowls, busy}
var _gave := {}                                           # traveler -> how long it waited


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	e = k.get_node("Evening")
	g = k.get_node("Guests")
	l = k.get_node("Liquids")
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	e.on = true
	var a := Array(OS.get_cmdline_user_args()).map(func(s: String) -> float: return float(s))
	var o := [1.0, 170.0, 6.0, 14.0, 1.0, 1.0, 0.0, 0.0, 0.0]
	for i in a.size():
		o[i] = a[i]
	for i in range(1, int(o[4])):
		k.add_cook(1 + i, i, "Cook %d" % i)
	for i in int(o[4]):
		_pots.append({ready = o[1] * (i + 1.0) / o[4], left = 0, busy = 0.0})
	var day: Day = k.get_node("Day")
	g.coming = true
	await get_tree().process_frame
	await get_tree().process_frame
	day.set_to(o[6] if o[6] > 0.0 else Day.FIRST if o[0] == 1.0 else 5.6, int(o[0]))
	day.running = true
	for i in int(o[5]):
		await _one_day(day, o)
	get_tree().quit()


func _one_day(day: Day, o: Array) -> void:
	var nr := Day.number
	var idle := {}                                           # part of the day -> seconds with nobody to serve
	var all := {}
	var longest := 0.0
	var now := 0.0
	var most := 0
	var most_wait := 0
	var walking := 0
	var bowls := 0
	var came := {}
	var before := e.coins
	var worst := 0.0
	var spent := Time.get_ticks_msec()
	_gave.clear()
	var cups := {}
	if o[8] > 0.0:
		_soup_for_all(o[8])
	var frames := 0
	var doing := {}                                          # state -> seconds, all travelers together
	while Day.number == nr and (o[7] == 0.0 or Day.hour < o[7]):
		await get_tree().process_frame
		var dt := get_process_delta_time()
		frames += 1
		var part := Day.part()
		var open := _open()
		all[part] = all.get(part, 0.0) + dt
		if open.is_empty():
			idle[part] = idle.get(part, 0.0) + dt
			now += dt
			longest = maxf(longest, now)
		else:
			now = 0.0
		var here := 0
		for n: int in g.who:
			came[n] = true
			doing[g.who[n].state] = doing.get(g.who[n].state, 0.0) + dt
			here += int(g.who[n].state != "leaving")
			worst = maxf(worst, g.who[n].waited)
			if e.slips.get(n, {}).has("side"):
				cups[n] = e.slips[n].side
		most = maxi(most, here)
		walking = maxi(walking, g.who.size())
		most_wait = maxi(most_wait, open.size())
		bowls = maxi(bowls, k.items.filter(func(it: Item) -> bool: return it.has_meta("for")).size())
		for p: Dictionary in _pots:
			p.busy -= dt
			if p.left == 0:
				p.ready -= dt
				if p.ready <= 0.0:
					p.left = int(o[2])
					p.ready = o[1]
			elif p.busy <= 0.0 and open:
				var n: int = open.pop_front()
				_serve(n)
				p.left -= 1
				p.busy = o[3]
		if frames % 60 == 0:
			_wash()
	var sum := func(d: Dictionary) -> float: return d.values().reduce(func(x: float, y: float) -> float: return x + y, 0.0)
	print("DAY %d  cooks %d  pot %d s of %d, %d s a bowl" % [nr, _pots.size(), o[1], o[2], o[3]])
	print("   came %d, served %d, %d in the camp at most (%d with those on their way home), %d waiting for food at most, %d bowls out at most, %d coins" % [came.size(), _gave.size(), most, walking, most_wait, bowls, e.coins - before])
	print("   nobody to serve: %d %% of the day, %d s at the longest.   %s" % [100.0 * sum.call(idle) / sum.call(all), longest, "  ".join(all.keys().map(func(p: String) -> String: return "%s %d %%" % [p, 100.0 * idle.get(p, 0.0) / all[p]]))])
	if o[8] > 0.0:
		var d := Dish.of(k, e.side.the_pot())
		print("   from the pot over the campfire: %d had a cup, %d coins of all of them; %.1f litres are left, %s" % [cups.size(), cups.values().reduce(func(x: int, y: int) -> int: return x + y, 0), d.get("grams", 0.0) / 1000.0, str(SidePot.opinion(d)) if d else ""])
	print("   seconds each spends: ", "  ".join(doing.keys().map(func(p: String) -> String: return "%s %.0f" % [p, doing[p] / came.size()])))
	var w := _gave.values()
	print("   they waited %d s, %d s at the longest.   A picture of the game costs %.1f ms of thinking" % [w.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxf(1.0, w.size()), worst, float(Time.get_ticks_msec() - spent) / frames])


func _soup_for_all(litres: float) -> void:
	var pot := e.side.the_pot()
	l.brews[pot.id] = Brew.new({water = 650.0 * litres, broth = 150.0 * litres, beetroot = 110.0 * litres, mushroom = 90.0 * litres}, 88.0)
	l.brews[pot.id].melted["~salt"] = l.brews[pot.id].amount() * 0.0075


## who sits there and has nothing yet
func _open() -> Array:
	return g.who.keys().filter(func(n: int) -> bool: return e.slips.has(n) and e._seen.get(n, {}).get("slip", false) and not e.slips[n].has("verdict") and not g._meals.has(n) and g.who[n].state == "waiting" and not _mine(n))


func _mine(n: int) -> bool:
	return k.items.any(func(it: Item) -> bool: return it.get_meta("for", -1) == n and g._good(it))      # (one that was knocked over is made again)


func _serve(n: int) -> void:
	_gave[n] = g.who[n].waited
	e.slips[n].want = {}
	e.slips[n].erase("no")
	var x: float = e.slip_place(n).origin.x
	var b := k.make("bowl", _id, Transform3D(Basis(), Vector3(x, Kitchen.TOP + 0.002, 0.46)))
	_id += 1
	b.set_meta("for", n)
	l.brews[b.id] = Brew.new({water = 330.0, broth = 60.0, carrot = 60.0, onion = 40.0}, 64.0)
	l.brews[b.id].melted["~salt"] = l.brews[b.id].amount() * 0.0075


## what came back empty
func _wash() -> void:
	for it: Item in k.items.duplicate():
		if it.has_meta("for") and not g._taken(it) and (not g.who.has(it.get_meta("for")) or g.who[it.get_meta("for")].state == "leaving"):
			k.remove_item(it.id)
