class_name Guests
extends Node3D
## Who comes to eat, the same for every player. The host decides (somebody comes, a bowl is ready, how it tastes) and tells everybody;
## each device then plays it by itself, so nothing about a traveler's body ever travels over the network.
##
## A piece of the kitchen like the soup and the cuts (see PARTS in core/kitchen.gd). While a traveler has a bowl, the bowl's boss is NOBODY:
## it stays the same Item, but only the traveler moves it. A cook who grabs it back gets it.

signal tasted(guest: int, face: String)

const NOBODY := 0
const HAND_OVER := 0.62                                  # a bowl this near to a traveler's hands is meant for it
const SEE_IT := 1.7

## the way through the forest, seats, and where one stands at the counter. Belongs to the clearing as it is now.
const FOREST := [Vector3(-0.7, 0, 14.0), Vector3(-0.35, 0, 9.5), Vector3(-0.25, 0, 6.4), Vector3(0.75, 0, 4.75)]
const SEATS := [
	{at = Vector3(2.98, 0, 3.80), high = 0.415, face = 0.22, by = [Vector3(1.35, 0, 3.98), Vector3(2.1, 0, 3.93)]},
	{at = Vector3(2.16, 0, 3.96), high = 0.415, face = -0.10, by = [Vector3(1.35, 0, 3.98)]}]
const COUNTER_Z := 1.10
const COUNTER_WAY := [Vector3(1.05, 0, 3.0)]
const FIRE := Vector3(2.35, 0.35, 2.75)

var kitchen: Kitchen
var who := {}                                            # number -> Traveler
var ground: GroundMap
var figure := Callable(StandIn, "build")                 # what they look like; the real figure goes here
var coming := false                                      # travelers come by themselves
var _next := 1
var _wait := 1.0
var _meals := {}                                         # number -> {bowl, face, home}
var _asked := {}                                         # number -> true while its hands are out


func _ready() -> void:
	ground = GroundMap.read(get_parent().get_parent() if get_parent() is Kitchen else get_parent())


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
	_all(_come, [n, seat])
	return n


func free_seat() -> int:
	for i in SEATS.size():
		if not who.values().any(func(t: Traveler) -> bool: return t.seat_spot == SEATS[i]):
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
	for n: int in who:
		var t: Traveler = who[n]
		var b := t.bowl
		if not t._holding or not is_instance_valid(b):
			continue
		if b.holders:                                        # taken back!
			for o in b.cargo:
				o.set_boss(b.boss)
			t.robbed()
			_meals.erase(n)
		elif b.boss != NOBODY:
			b.set_boss(NOBODY)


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


## a bowl with something in it that stands on the forest side of the counter
func _served(_n: int) -> Item:
	for it in kitchen.items:
		if it.kind == "bowl" and it.holders.is_empty() and it.inside == null and it.quiet > 0.35 and not _taken(it):
			var p := it.global_position
			if p.y > 0.9 and p.z > 0.28 and absf(p.x) < 1.35 and it.global_basis.y.y > 0.9 and food_in(it):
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
func _come(n: int, seat: int) -> void:
	_new(n, seat).arrive(FOREST.slice(1) + SEATS[seat].by, SEATS[seat])


func _new(n: int, seat: int) -> Traveler:
	var t := Traveler.new(n)
	t.name = "Traveler_%d" % n
	add_child(t)
	t.ground = ground.at
	t.dress(figure.call())
	t.fire = FIRE
	t.cook = _nearest_cook.bind(t)
	t.seat_spot = SEATS[seat]
	t.stand_at(FOREST[0], Body.yaw_to(FOREST[1] - FOREST[0]))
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
		var p := it.global_position
		who[n].fetch(it, [Vector3(1.5, 0, 3.72)] + COUNTER_WAY, Vector3(clampf(p.x, -1.3, 1.3), 0, COUNTER_Z))


@rpc("authority", "reliable")
func _invite(n: int, on: bool) -> void:
	if who.has(n):
		who[n].invite(on)


@rpc("authority", "reliable")
func _accept(n: int, id: int) -> void:
	var it := kitchen.thing(id)
	if who.has(n) and it:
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
		var face := Taste.face_for(food_in(it))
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
		_all(_done, [n, face == "empty"])
	else:
		_all(_settle, [n, t.sitting > 0.5])


@rpc("authority", "reliable")
func _settle(n: int, sits: bool) -> void:
	if not who.has(n):
		return
	if sits:
		who[n].eat_up()
	else:
		who[n].settle_down([COUNTER_WAY[0], Vector3(1.35, 0, 3.85)])


## the bowl goes back to the counter, and the traveler into the forest
@rpc("authority", "reliable")
func _done(n: int, all_eaten: bool) -> void:
	if not who.has(n):
		return
	var t: Traveler = who[n]
	var b := t.bowl
	if b and all_eaten:
		for o in b.cargo.duplicate():
			kitchen.remove_item(o.id)
	var at_table := t.sitting < 0.5
	if at_table:
		t.give_back(Vector3(t.global_position.x, Traveler.COUNTER + 0.002, 0.50))
	else:                                                    # leaves it where it sat
		t.give_back(Vector3(t.global_position.x, 0, t.global_position.z) + t.global_basis * Vector3(0.30, 0, 0.30) + Vector3.UP * 0.42)
	while is_instance_valid(t) and t._holding:
		await get_tree().process_frame
	if b and is_instance_valid(b) and b.holders.is_empty():
		var full := b.cargo.duplicate()
		b.empty_out()
		for o: Item in full:
			o.set_boss(1)
		b.set_boss(1)
		b.reset_physics_interpolation()
	_meals.erase(n)
	if is_instance_valid(t):
		await get_tree().create_timer(0.7).timeout
		if is_instance_valid(t):
			var way := ([] if at_table else [Vector3(1.35, 0, 3.95)]) + [FOREST[3], FOREST[2], FOREST[1], FOREST[0]]
			t.leave(([COUNTER_WAY[0]] + [FOREST[2], FOREST[1], FOREST[0]]) if at_table else way)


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


## a friend who comes later sees them sitting where they sit
func pack() -> Array:
	var out := []
	for n: int in who:
		var t: Traveler = who[n]
		out.append([n, SEATS.find(t.seat_spot), t.state, t.spot, t.yaw, t.face.shown, t.bowl.id if t._holding and t.bowl else -1])
	return out


func unpack(list: Array) -> void:
	for t: Traveler in who.values():
		t.queue_free()
	who.clear()
	for g: Array in list:
		var t := _new(g[0], g[1])
		t.skip_to(g[2], g[3], g[4], g[5])
		if g[6] >= 0:
			_give_later.call_deferred(t, g[6])


func _give_later(t: Traveler, id: int) -> void:                # the things are laid out after the pieces are unpacked
	var it := kitchen.thing(id)
	if it and is_instance_valid(t):
		t.bowl = it
		t._bowl_way.jump(t._carry)
		t._holding = true
		for s in 2:
			t.hands[s].jump(t._on_bowl.bind(s))
