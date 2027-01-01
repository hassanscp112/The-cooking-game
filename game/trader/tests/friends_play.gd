extends "res://market/tests/friends_play.gd"
## One of the cooks in the check friends.sh in this folder. More commands than in market/tests/friends_play.gd:
##   camp             before start: a journey with everything, whose camp stands and is warm
##   runs             the clock runs
##   notes            from now on it writes down where trader and farmer are, eight times a second
##   need trader WHAT waits until the trader is: coming, open, gone       need filled SHOP N   so many of this shop's boxes were brought today
##   away X Z         a few steps back, to there: the trader waits for whoever stands at its cart        secs N [DAY]    the clock, in seconds since the morning began
##   rounds WORD      one line about both of them and all shelves, to compare the devices

var _notes: FileAccess
var _next := 0.0


func _rounds() -> Rounds:
	return main.kitchen.get_node("Trader")


func _process(dt: float) -> void:
	super(dt)
	if _notes == null or not main.kitchen or not _rounds().trader or Time.get_ticks_msec() * 0.001 < _next:
		return
	_next = Time.get_ticks_msec() * 0.001 + 0.125
	var r := _rounds()
	var at := func(n: Node3D) -> String:
		var p := n.global_position if n.is_inside_tree() else Vector3.ZERO
		return "%.3f %.3f %.3f" % [p.x, p.y, p.z]
	_notes.store_line("%d %.3f %d %s %d %s %s" % [Day.number, CartLine.secs(), int(r.trader.cart.visible), at.call(r.trader.cart), int(r.farmer.cart.visible), at.call(r.farmer.cart), at.call(r.farmer)])
	_notes.flush()


func _sees(w: PackedStringArray) -> bool:
	match w[1]:
		"trader":
			var c: Dictionary = _rounds().today.camp
			return {coming = not c.is_empty(), open = c.get("open", false) and _stall() != null and _stall().keeper != null, gone = c.get("left", -1.0) >= 0.0}[w[2]]
		"filled":
			return range(FarmerWay.stops(w[2]).size()).filter(func(i: int) -> bool: return _rounds().done.get("%s %d" % [w[2], i], 0) == Day.number).size() >= int(w[3])
		"day":
			return Day.number >= int(w[2])
	return super(w)


func _means(w: PackedStringArray) -> bool:
	if w[1] == "ware" and w[2].begins_with("free_"):
		var j: Object = main.kitchen.flat._job
		return main.kitchen.flat.job == "take" and j.get("_shelf") == _stall().shelves[w[2]]
	return super(w)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	match w[0] if w else "":
		"camp":
			Saved.start_new(true, true)
		"runs":
			(k.get_node("Day") as Day).running = true
		"notes":
			_notes = FileAccess.open(out.path_join("notes.txt"), FileAccess.WRITE)
		"away":
			k.my_cook().place = Vector2(float(w[1]), float(w[2]))
			k.my_cook().stride.feet = Clearing.high(k.my_cook().place)
		"secs":
			var h := Day.PARTS.morning[0] as float
			while CartLine.secs_at(h) < float(w[1]) and h < 20.0:
				h += 0.005
			(k.get_node("Day") as Day).set_to(h, int(w[2]) if w.size() > 2 else Day.number)
			await get_tree().create_timer(0.25).timeout
		"rounds":
			var r := _rounds()
			var t := r.today.duplicate(true)
			t.camp.erase("lent")                             # only the host needs to know that
			var shelves := {}
			for shop: String in _all_stalls():
				shelves[shop] = (k.get_node("Market") as Market).stalls[shop].counts()
			var baskets := (k.get_node("Market") as Market).lent().map(func(b: Trug) -> String: return "%d %s %s" % [b.id, b.worn, b.things.size()])
			baskets.sort()
			print("ROUNDS %s " % w[1], JSON.stringify({today = t, done = r.done, came = r.came, shelves = shelves, baskets = baskets, coins = _evening().coins, day = Day.number}, "", true))
		_:
			await super(c)


func _all_stalls() -> Array:
	var all := (main.kitchen.get_node("Market") as Market).stalls.keys()
	all.sort()
	return all
