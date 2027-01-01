extends "res://tests/both.gd"
## One sets off while travelers are there, on the road, waiting, asleep, eating, with children: whoever waits goes on along the road, whoever eats finishes first, and
## nobody new comes before the camp stands again. All other trips are tested with nobody about, this one with them:
##   godot --headless --fixed-fps 60 res://tests/folk_leave.tscn -- leaves journey          one cart
##   KITCHEN=1 ... -- leaves journey                                                        both carts
##   ... -- again journey        they come home, and somebody comes again                   (KITCHEN=1 for both)
##   ... -- arrives journey      the kitchen cart is bought while somebody waits
##   ... -- stays_ journey       the hold is let go early: nobody goes, and others still come

var g: Guests
var e: Evening
var _new := []                       # who set off to us though the camp is being packed
var _known := []
var _by_carts := {}                      # who -> how close it came to a cart or a horse
var _counts := false


func here_() -> void:
	g = k.get_node("Guests")
	e = k.get_node("Evening")

	g.crowd.on = true
	g.crowd._in = 0.5


func states() -> Dictionary:
	var out := {}
	for n: int in g.who:
		out[n] = [g.who[n].kind, g.who[n].state, "meal" if g._meals.has(n) else "", "slip" if e.papers.has(n) else ""]
	return out


func is_(n: int, in_: Array) -> bool:
	return g.who.has(n) and g.who[n].state in in_


func call_(kind := "", kid := "") -> int:
	g.next_kind = kind
	g.next_kids = [] if kid == "" else [kid]
	var n := g.call_one()
	g.next_kind = ""
	print("CALLED ", kind, " ", n, " ", g.who.keys(), " free seat ", g.free_seat())
	await frames(3)
	print("  ", states())
	return n


func until_(ok: Callable, most := 60.0) -> bool:
	var n := 0
	while not ok.call() and n < most * fps():
		n += 1
		await get_tree().process_frame
		if n % 600 == 0:
			print("   ... ", states())
	return ok.call()


func bowl_for(n: int) -> bool:
	var x: float = Evening.SPOTS[e.slips[n].spot] + 0.02
	for b: Item in k.of("bowl"):
		if b.holders.is_empty() and b.visible and not g._left.has(b.id) and not (k.get_node("Liquids") as Liquids).brews.get(b.id, Brew.new()).amount() > 5.0:
			b.global_transform = Transform3D(Basis(), Vector3(x, Kitchen.TOP + 0.002, Places.front("bowls")))
			b.linear_velocity = Vector3.ZERO
			b.set_boss(k.me())
			(k.get_node("Liquids") as Liquids).brews[b.id] = Brew.new({water = 330.0, broth = 60.0, carrot = 60.0, onion = 40.0}, 64.0)
			(k.get_node("Liquids") as Liquids).brews[b.id].melted["~salt"] = 3.7
			return true
	return false


func _mind() -> void:
	super()


func _process(dt: float) -> void:
	super(dt)
	if not _counts:
		return
	for n: int in g.who:
		if n not in _known:
			_known.append(n)
			_new.append([n, g.who[n].kind, how()])
		var p := Vector2(g.who[n].spot.x, g.who[n].spot.z)
		var away_ := INF
		for box: Array in [[t.cart.global_transform, OpenCart.HALF.x, 0.70]] + ([[r_().cart().cart.global_transform, 1.72, 0.70]] if r_().there() else []):
			var q: Vector3 = box[0].affine_inverse() * Vector3(p.x, 0, p.y)
			away_ = minf(away_, Vector2(maxf(absf(q.x) - box[1], 0.0), maxf(absf(q.z) - box[2], 0.0)).length())
		_by_carts[n] = minf(_by_carts.get(n, INF), away_)


## people in all states, then the camp is packed
func gather_() -> Dictionary:
	here_()
	g.crowd.on = false
	var eats := await call_("wanderer")
	check("the first one waits", await until_(func() -> bool: return is_(eats, ["waiting"]) and e.papers.has(eats), 90.0), states())
	var waits := await call_("lantern")
	var fam := await call_("straw", Figure.kids()[0])
	check("the family waits", await until_(func() -> bool: return is_(waits, ["waiting", "resting"]) and is_(fam, ["waiting", "resting"]), 90.0), states())
	check("there is a bowl for the first one", bowl_for(eats))
	check("it eats", await until_(func() -> bool: return is_(eats, ["eating"]), 60.0), states())
	var road := await call_("door")
	await secs(4.0)
	print("PEOPLE ", states())
	return {eats = eats, waits = waits, fam = fam, road = road}


func leaves() -> void:
	var who_ := await gather_()
	_known = g.who.keys()
	_counts = true
	g.crowd.on = true
	g.crowd._in = 0.5
	await pack_()
	print("PACKED ", states())
	await secs(1.5)
	for w: String in ["waits", "fam", "road"]:
		check("%s goes on" % w, not g.who.has(who_[w]) or Guests.is_off(g.who[who_[w]]), states())
	check("the one that eats may finish", g.who.has(who_.eats) and g.who[who_.eats].state in ["eating", "done", "returning", "giving", "gave", "paying", "paid", "leaving"], states())
	var coins := e.coins
	print("ROOF ", r_().roof_goes(), " ", r_().roof_waits(), " | ", t.holds_us())
	if r_().there():
		check("the roof waits for whoever eats", r_().roof_waits() == "Somebody is still eating" or t.nobody_eats(), [r_().roof_waits(), states()])
	var n := 0
	while not t.nobody_eats() and n < 90 * fps():
		n += 1
		await get_tree().process_frame
	check("nobody needs the counter any more", t.nobody_eats(), ["%.1f s" % (n / fps()), states()])
	print("LEFT after %.1f s  %s" % [n / fps(), states()])
	await secs(1.0)
	if r_().there():                                          # with its roof up the kitchen might stay at home: then the coins may lie there
		await roof_()
	check("no coins lie on it", e.purse.heaps.is_empty() and e.coins > coins, [e.purse.heaps, coins, e.coins])
	check("and no slips", e.slips.keys().filter(e.papers.has).is_empty(), states())
	if r_().there():
		await pair_()
	else:
		await harness_()
	await sit_()
	check("everybody is gone", await until_(func() -> bool: return g.who.is_empty(), 60.0), states())
	if r_().there():
		await keys(0, -1, 2.6)
		await down_()
		await hook_()
	else:
		await follow([Vector2(8.6, 3.0), Vector2(8.4, 7.0)], false, 2.0)
		await down_()
	await secs(20.0)
	check("nobody new came to a camp that isn't there", _new.is_empty() and g.who.is_empty(), [_new, states()])
	print("NEAR ", _by_carts)
	check("nobody went through a cart", _by_carts.values().all(func(d: float) -> bool: return d > 0.12), _by_carts)
	_counts = false


## Home again: as soon as the camp stands somebody comes, sits down and wants something
func again() -> void:
	here_()
	if r_().there():
		await at_place(Vector2(3.0, 3.6), Vector2(-1, 0))
		await down_()
		r_().hooked_at = t.s - 5.0
		await home2_()
	else:
		_alone = true
		_packed(40.0)
		t.way = TravelWay.straight(Vector2(-5.0, 5.5), Vector2(0, -1), 38.0, Travel.HORSE + 3.0, 40.0)
		t.coach.way = null
		t._changed()
		t._harness(true)
		t.harness.jump()
		await _on_seat(0)
		await down_()
		check("nobody comes while it is away", g.who.is_empty() and not Journey.warm(), states())
		await rolls_in_()
	await secs(0.5)
	check("the camp is a camp again", Journey.warm() and not t.begins_to() and not t.packing, [Journey.warm(), t._begun, t.packing, t.home()])
	g.crowd._in = 0.5
	check("and somebody comes again", await until_(func() -> bool: return not g.who.is_empty(), 60.0), states())
	var next: int = g.who.keys()[0] if g.who else 0
	check("and sits down and wants something", await until_(func() -> bool: return is_(next, ["waiting"]) and e.papers.has(next), 90.0), states())


## A traveler brings the kitchen cart while others wait: as soon as it is paid for they go on, or the old cart could never be moved
func arrives() -> void:
	here_()
	g.crowd.on = false
	var kc := (k.get_node("Journey") as Journey).kitchen_cart
	var one := await call_("lantern")
	check("one waits", await until_(func() -> bool: return is_(one, ["waiting"]) and e.papers.has(one), 90.0), states())
	g.next_kids = []
	var brings := g.call_one("kitchen")
	e.gifts.bring(0, "kitchen")
	await secs(1.0)
	await turn_(true)
	c.place = Vector2(0.9, -2.6)
	await see(leg_())
	await secs(0.3)
	print("WHILE IT COMES ", job_(), " ", f.why if "why" in f else "")
	check("the legs say why nobody can pack now", job_() == "a_travel_pack.gd" and f._job.why_not() != "", how())
	await hold(leg_(), func() -> bool: return t.something_away(), 3.0)
	check("nobody packs while it comes in", t.pot.where == "chain" and t.poles.where == "stand" and not t.wanted, how())
	check("it stands for sale", await until_(func() -> bool: return kc.stage == KitchenComes.WAITS, 90.0), [kc.stage, states()])
	check("and the other one still waits", is_(one, ["waiting", "resting"]), states())
	e.coins = 200
	e.purse.tell(200)
	e.gifts._in_bowl(0, 180)
	await secs(2.0)
	check("it is ours", kc.stage == KitchenComes.PAID, kc.stage)
	check("who waited goes on", not g.who.has(one) or Guests.is_off(g.who[one]), states())
	g.crowd.on = true
	g.crowd._in = 0.5
	print("WHO BROUGHT IT ", brings, " ", states())
	check("nobody holds the old cart up any more", await until_(t.nobody_eats, 60.0), [states(), kc.held_up()])
	check("and nobody new comes", await until_(func() -> bool: return g.who.is_empty(), 90.0), states())


## The hold is let go at once, or the pot is only lifted off and hung back
func stays_() -> void:
	here_()
	g.crowd.on = false
	var one := await call_("wanderer")
	check("it waits", await until_(func() -> bool: return is_(one, ["waiting"]) and e.papers.has(one), 90.0), states())
	c.place = Vector2(0.9, -2.6)
	await secs(0.3)
	await turn_(true)
	await secs(4.0)
	check("turning the sign alone changes nothing: nobody leaves, no horse comes", is_(one, ["waiting"]) and e.papers.has(one) and Journey.warm() and not t.wanted, [states(), t.wanted])
	await hold(leg_(), func() -> bool: return t._begun > 0.0, 2.0)
	print("LET GO ", how(), " packing ", t.packing, " begun ", t._begun, " ", t.pot.where, " ", t.poles.where)
	await secs(8.0)
	print("LATER packing ", t.packing, " begun ", t._begun, " ", t.pot.where, " ", t.poles.where, " ", states())
	check("only the pot is on the cart", t.pot.where == "cart" and t.poles.where == "stand", how())
	check("it still waits", is_(one, ["waiting"]) and e.papers.has(one), states())
	g.crowd.on = true
	g.crowd._in = 0.5
	check("others come", await until_(func() -> bool: return g.who.size() > 1, 60.0), states())
	await sets_up_()
	await secs(6.0)
	check("it still waits", is_(one, ["waiting"]) and e.papers.has(one), states())
	check("and it is a camp as before", not t.packing and Journey.warm(), [t.packing, t._begun])
