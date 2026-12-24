class_name Guests
extends Node3D
## Who comes to eat, the same for every player. The host decides (somebody comes, a bowl is ready, how it tastes) and tells everybody;
## each device then plays it by itself, so nothing about a traveler's body ever travels over the network.
##
## A piece of the kitchen like the soup and the cuts (see PARTS in core/kitchen.gd). While a traveler has a bowl, the bowl's boss is NOBODY:
## it stays the same Item, but only the traveler moves it. A cook who grabs it back gets it.

signal tasted(guest: int, face: String)
signal served(dish: Dictionary)                          # a traveler has just got this bowl. Only on the host

const NOBODY := 0
const HAND_OVER := 0.62                                  # a bowl this near to a traveler's hands is meant for it
const SEE_IT := 1.7

## where one stands at the counter, and where a bowl goes back to. Seats and ways come from the camp, see paths.gd
const COUNTER_Z := 1.10
const PUT_Z := 0.47
const NOT_YET := ["knight", "squire", "soldier", "beekeeper", "hatter"]      # finished, but Hassan hasn't chosen among them

var seats := Paths.seats()
var kitchen: Kitchen
var who := {}                                            # number -> Traveler
var figure := Callable(Figure, "build")                  # kind -> its body
var next_kind := ""                                      # who comes next; empty: somebody who isn't here yet
var coming := false                                      # travelers come by themselves
var _next := 1
var _wait := 6.0
var _meals := {}                                         # number -> {bowl, face, back: where the bowl goes at the end}
var _asked := {}                                         # number -> true while its hands are out


func _boss() -> bool:
	return kitchen.host()


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


# ------------------------------------------------------------ what the host decides

func call_one() -> int:
	var seat := free_seat()
	if seat < 0:
		return -1
	var n := _next
	_next += 1
	_all(_come, [n, seat, next_kind if next_kind else _somebody()])
	return n


## not the same twice at one fire, as long as there are enough different ones
func _somebody() -> String:
	var all := Figure.travelers().filter(func(k: String) -> bool: return k not in NOT_YET)
	var others := all.filter(func(k: String) -> bool: return not who.values().any(func(t: Traveler) -> bool: return t.kind == k))
	return (others if others else all).pick_random()


func free_seat() -> int:
	for i in seats.size():
		if not who.values().any(func(t: Traveler) -> bool: return t.seat_no == i):
			return i
	return -1


func _process(dt: float) -> void:
	_keep_bowls()
	if not _boss():
		return
	if coming:
		_wait -= dt
		if _wait <= 0.0:
			_wait = randf_range(14.0, 30.0)
			call_one()
	for n: int in who:
		if who[n].state == "waiting" and not _meals.has(n):
			if _hand_over(n):
				continue
			var b := _served(n)
			if b:
				_meals[n] = {bowl = b.id}
				_all(_fetch, [n, b.id])


## what a traveler has in its hands belongs to nobody at the table
func _keep_bowls() -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	for n: int in who:
		var t: Traveler = who[n]
		var b := t.bowl
		if not t._holding or not is_instance_valid(b):
			continue
		if b.holders:                                        # taken back!
			for o in b.cargo:
				o.set_boss(b.boss)
			if t.state in ["returning", "giving"]:
				t.relieved()                                        # it wanted to bring it back anyway
			else:
				t.robbed()
				_meals.erase(n)
			continue
		if b.boss != NOBODY:
			b.set_boss(NOBODY)
		if soup and "_calm" in soup:                         # what it tips goes into the hood, not over its chest
			soup._calm[b.id] = 0.2


func food_in(b: Item) -> Dictionary:
	var out := {}
	var soup := kitchen.get_node_or_null("Liquids")
	if soup and soup.has_method("taste"):
		out = soup.taste(b).duplicate()
	var parts: Dictionary = out.get("parts", {}).duplicate()
	for o in kitchen.riders(b) if b.cargo.is_empty() else b.cargo:
		parts[o.kind] = parts.get(o.kind, 0.0) + 0.2
	if parts:
		out.parts = parts
	return out


func _taken(b: Item) -> bool:
	return _meals.values().any(func(m: Dictionary) -> bool: return m.bowl == b.id)


## a bowl with something in it that stands on the fire's side of the counter
func _served(_n: int) -> Item:
	for it in kitchen.items:
		if it.kind == "bowl" and it.holders.is_empty() and it.inside == null and it.quiet > 0.35 and not _taken(it):
			var p := it.global_position
			if p.y > 0.9 and p.z > 0.20 and absf(p.x) < 1.35 and it.global_basis.y.y > 0.9 and food_in(it):
				return it
	return null


## a cook comes over with a bowl
func _hand_over(n: int) -> bool:
	var t: Traveler = who[n]
	var out := t.global_transform * Vector3(0, 0.0, -0.40 + (0.36 if t.sitting > 0.5 else 0.0))
	out.y = t.global_position.y + t.puppet.joint("chest").y - 0.1
	for it in kitchen.items:
		if it.kind != "bowl" or it.holders.is_empty() or _taken(it) or food_in(it).is_empty():
			continue
		var d := it.global_position.distance_to(out)
		if d < SEE_IT and not _asked.has(n):
			_asked[n] = true
			_all(_invite, [n, true])
		if d < HAND_OVER and it.global_basis.y.y > 0.85:
			_asked.erase(n)
			_meals[n] = {bowl = it.id}
			_all(_accept, [n, it.id])
			return true
		if d < SEE_IT:
			return true
	if _asked.has(n):
		_asked.erase(n)
		_all(_invite, [n, false])
	return false


# ------------------------------------------------------------ what everybody plays

@rpc("authority", "reliable")
func _come(n: int, seat: int, kind: String) -> void:
	_new(n, seat, kind).arrive(Paths.way_in().slice(1))


func _new(n: int, seat: int, kind: String) -> Traveler:
	var t := Traveler.new(n)
	t.name = "Traveler_%d" % n
	add_child(t)
	t.ground = Paths.height
	if not Figure.KINDS.has(kind):                           # a friend with another version of the game
		kind = Figure.travelers()[0]
	t.dress(figure.call(kind), kind)
	t.fire = Clearing.FIRE + Vector3(0, 0.35, 0)
	t.cook = _nearest_cook.bind(t)
	t.belongs_on(seat, seats[seat])
	var road := Paths.way_in()
	t.stand_at(road[0], Body.yaw_to(road[1] - road[0]))
	who[n] = t
	t.took.connect(_on_took.bind(n))
	t.sip.connect(_on_sip.bind(n))
	t.finished.connect(_on_finished.bind(n))
	t.gone.connect(_on_gone.bind(n))
	return t


func _nearest_cook(t: Traveler) -> Variant:
	var best: Variant = null
	for c: Cook in kitchen.cooks.values():
		if best == null or c.head.distance_squared_to(t.global_position) < (best as Vector3).distance_squared_to(t.global_position):
			best = c.head
	return best


@rpc("authority", "reliable")
func _fetch(n: int, id: int) -> void:
	var it := kitchen.thing(id)
	if who.has(n) and it:
		_meals[n] = {bowl = id}
		who[n].fetch(it, _before(it.global_position))


func _before(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -1.3, 1.3), 0, COUNTER_Z)


@rpc("authority", "reliable")
func _invite(n: int, on: bool) -> void:
	if who.has(n):
		who[n].invite(on)


@rpc("authority", "reliable")
func _accept(n: int, id: int) -> void:
	var it := kitchen.thing(id)
	if who.has(n) and it:
		_meals[n] = {bowl = id}
		who[n].accept(it)


func _on_took(it: Item, n: int) -> void:
	var full: Array[Item] = it.cargo.duplicate() if it.cargo else kitchen.riders(it)
	for h in it.holders.duplicate():                         # out of the cook's hand
		kitchen._unhold(h.cook.peer, h.number)
	it.set_boss(NOBODY)
	it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for o in full:
		o.set_boss(NOBODY)
	it.empty_out()
	it.fill(full)
	if _boss():
		var dish := food_in(it)
		var face := Taste.face_for(dish)
		served.emit(dish)
		_meals[n].face = face
		_all(_taste, [n, face])


@rpc("authority", "reliable")
func _taste(n: int, face: String) -> void:
	if not who.has(n) or not face in Face.FACES:
		return
	var t: Traveler = who[n]
	if not t._holding:                                       # the news was quicker than the hands
		await t.took
	t.taste(face)
	tasted.emit(n, face)


func _on_sip(part: float, n: int) -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	if _boss() and soup and soup.has_method("drink") and who[n].bowl:
		soup.drink(who[n].bowl, part)                            # tells the others by itself


func _on_finished(face: String, n: int) -> void:
	if not _boss():
		return
	var t: Traveler = who[n]
	if face == "empty" or not Taste.eats_up(face):
		_all(_done, [n, _free_place(n), face == "empty"])
	else:
		_all(_settle, [n, t.sitting > 0.5])


## a free spot on the fire's side of the counter where the cook sees it, the nearest to where it is
func _free_place(n: int) -> float:
	var t: Traveler = who[n]
	var best := 0.5
	var least := INF
	for i in 9:
		var x := -1.0 + 0.25 * i
		var far := absf(x - t.spot.x)
		for it in kitchen.items:
			var p := it.global_position
			if it != t.bowl and p.y > 0.9 and Vector2(p.x - x, p.z - PUT_Z).length() < 0.24:
				far += 5.0
			elif it != t.bowl and p.y > 0.9 and absf(p.x - x) < 0.21 and p.z < PUT_Z and it.skin.mesh.get_aabb().size.y > 0.15:
				far += 2.0                                      # behind a jug or the pot no cook would find it
		for m: int in _meals:
			if m != n and _meals[m].has("back") and absf(_meals[m].back - x) < 0.6:
				far += 3.0
		if far < least:
			least = far
			best = x
	return best


@rpc("authority", "reliable")
func _settle(n: int, sits: bool) -> void:
	if not who.has(n):
		return
	if sits:
		_sure(n).eat_up()
	else:
		_sure(n).settle_down()


## a device that fell behind may not have come to the taking yet: it has the bowl now
func _sure(n: int) -> Traveler:
	var t: Traveler = who[n]
	var it := kitchen.thing(_meals.get(n, {}).get("bowl", -1))
	if not t._holding and it:
		t.catch_up(it)
	return t


## the bowl goes back to the counter, at `x`, and the traveler down the road
@rpc("authority", "reliable")
func _done(n: int, x: float, all_eaten: bool) -> void:
	if not who.has(n):
		return
	var t := _sure(n)
	var b := t.bowl
	if _meals.has(n):
		_meals[n].back = x
	if b and all_eaten:
		for o in b.cargo.duplicate():
			kitchen.remove_item(o.id)
	var place := Vector3(x, Traveler.COUNTER + 0.002, PUT_Z)
	t.bring_back(_before(place), place)
	while is_instance_valid(t) and t._holding:
		await get_tree().process_frame
	if not is_instance_valid(t) or t.state != "free":        # somebody took it out of its hands
		return
	if is_instance_valid(b) and b.holders.is_empty():
		_ours_again(b)
	_meals.erase(n)
	await get_tree().create_timer(0.7).timeout
	if is_instance_valid(t) and t.state == "free":
		t.leave(Paths.way_out())


func _ours_again(b: Item) -> void:
	var full := b.cargo.duplicate()
	b.empty_out()
	for o: Item in full:
		o.set_boss(1)
	b.set_boss(1)
	b.reset_physics_interpolation()


func _on_gone(n: int) -> void:
	who[n].queue_free()
	who.erase(n)
	_meals.erase(n)
	_asked.erase(n)


# ------------------------------------------------------------ for the kitchen

func tidy() -> void:
	for n: int in who:
		if who[n]._holding:
			who[n].robbed()
	_meals.clear()


## a friend who comes later sees them where they are, and they go on from there
func pack() -> Array:
	var out := []
	for n: int in who:
		var t: Traveler = who[n]
		out.append([n, t.seat_no, t.state, t.spot, t.yaw, t.sitting > 0.5, t.face.shown, t._holding, _meals.get(n, {}), t.kind])
	return out


func unpack(list: Array) -> void:
	for t: Traveler in who.values():
		t.queue_free()
	who.clear()
	_meals.clear()
	for g: Array in list:
		if g[2] in ["free", "leaving", "away"]:                 # its back is all there is left to see
			continue
		_new(g[0], g[1], g[9])
		if g[8]:
			_meals[g[0]] = g[8]
		_go_on.call_deferred(g[0], g)                            # the things are laid out after the pieces are unpacked


func _go_on(n: int, g: Array) -> void:
	if not who.has(n):
		return
	var t: Traveler = who[n]
	var meal: Dictionary = g[8]
	var it := kitchen.thing(meal.get("bowl", -1))
	t.skip_to(g[3], g[4], g[5], g[6], it if g[7] else null)
	match g[2]:
		"coming", "here": t.arrive([])
		"waiting": t.wait_here()
		"fetching", "at_counter":
			if it: _fetch(n, it.id)
		"taking":
			if it: t.accept(it)
		"tasting", "tasted":
			t.state = g[2]
			if g[6] == "" and meal.has("face"):
				t.taste(meal.face)
		"settling": t.settle_down()
		"eating", "done": t.eat_up()
		"returning", "giving": _done(n, meal.get("back", 0.0), false)
