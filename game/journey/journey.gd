class_name Journey
extends Acts
## The journey (Hassan, 2026-12-27: "the player starts with a cart ... only having the basic stuff for soup, a tripod and the ability to build campfire",
## "the cooking cart will not be available from the beginning"). The same camp and the same cooking as the endless game, but another cart.
##   Journey.on         is this a journey? False in the endless game: then nothing in this folder does anything
##   sets_out(kept)     the host begins one: from the first morning, or, with another version of the game, from what was kept
##   over()             back to the menu: everything is as in the endless game again
## A friend, or a saved table of the same version, gets here through unpack_first(), before everything else is laid out.

const TAIL := "tail"                         # the back board of the cart, as a table
const TAIL_AT := Vector2(-OpenCart.HALF.x - 0.38, OpenCart.EDGE - OpenCart.HALF.y)
const AWAY := Vector3(200.0, -20.0, 0.0)     # what doesn't come along has to be somewhere
const LAMPS := [Vector3(-OpenCart.HALF.x - 0.06, 1.93, 0.36), Vector3(OpenCart.HALF.x + 0.06, 1.93, 0.36)]      # on two poles at the front corners
const GONE := [1, 2, 4, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19, 6006, 6007, 6011, 6012, 6013, 6014, 39861]      # the second pots and boards, cream, bread, nuts, what doubles in the second rest: they are for later
const TRAY := Trays.FIRST
const FIXED := ["rest", "tray"]              # what stands fast on the open cart and goes where it goes: the rest with the knives, the tray with salt and spoon
const TABLES := ["cutting", "stoves", "end_right"]
## The slate looks along the cart to where one cooks and serves, like on the food cart (Hassan, 2027-01-01: "It should be the other direction"). On a post of its
## own between the two poles, beside the shelf, and inside of the back board when that is folded up
const SLATE := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-OpenCart.HALF.x + 0.065, OpenCart.TOP + Slate.HANGS, 0.10))
## Stations that begin somewhere else on a journey, in Moves.ALL: middle, radians. Rice and dolma stand a step further in, so that the first cart has room behind them once it
## is the storage (KitchenComes.STORE), and whoever cuts at its back board, too
const STATIONS := {rice = [Vector2(-4.45, -5.00), -PI * 0.5]}
const ROOM := 10                             # so many crates go on the open cart

static var on := false

var cart: OpenCart
var fire: CampFire
static var _fire: CampFire                    # the same, for whoever only asks whether it burns
var kitchen_cart: KitchenComes                # the second cart, from the traveler who leads it in until it is the counter
var stand := Transform3D.IDENTITY            # how far this first cart was moved from where it is parked: later it is the storage
var _tail: Table
var _body: StaticBody3D
var _poles: Node3D
var _hidden: Array[Node3D] = []
var _asleep: Array[CollisionShape3D] = []
var _laid := []                              # how the endless table is laid
var _firsts := {}                            # and where its pieces stand
var _slate := Transform3D()
var _lamps := {}


func evening() -> Evening:
	return kitchen.get_node_or_null("Evening") as Evening


func pantry() -> Pantry:
	return kitchen.get_node("Pantry") as Pantry


func land() -> Clearing:
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			return n
	return null


# ------------------------------------------------------------ it begins, and is over

func sets_out(w: Dictionary) -> void:
	_dress()
	_lay(true)
	pantry().set_out(_stands)
	_kept = true
	unpack(w)
	_kept = false
	if fire.burns:                                           # it burned when one stopped
		fire._hearth().start()
	var ladle := kitchen.thing(5)
	if ladle:
		ladle.global_transform = ladle.home
		ladle.reset_physics_interpolation()


## A new cart for those who want to try the road at once: the kitchen stands, the first cart has its roof, and the fire burns. As in a save, see Evening.to_keep()
static func with_both_carts() -> Dictionary:
	var fire_ := {burns = true, poles = 1.0}
	var kitchen_ := {stage = KitchenComes.DONE, high = 1.0, stowed = [1.0, 1.0], back = KitchenComes.old_long()}
	return {gifts = {everything = false, owned = ["kitchen"], shops = true}, parts = {Journey = {on = true, fire = fire_, roof = DONE, pulled = 1.0, kitchen = kitchen_}}}


func over() -> void:
	if not on:
		return
	_undress()
	var e := evening()
	if e:
		e._become(e._fresh)
		e._send_home()


func keep() -> Dictionary:
	return pack()


func kept(_w: Dictionary) -> void:
	pass                                                     # sets_out() and unpack() have done it


func pack() -> Dictionary:
	return {on = on, fire = fire.pack(), roof = roof, stands = stands.duplicate(), hung = hung, pulled = pulled, untied = untied, ground = ground.duplicate(), kitchen = kitchen_cart.pack()} if on else {on = false}


func unpack_first(w: Dictionary) -> void:
	if w.get("on", false) == on:
		return
	if on:
		_undress()
	else:
		_dress()
		_lay(false)
		pantry().set_out(_stands)


func unpack(w: Dictionary) -> void:
	if on and fire:
		fire.unpack(w.get("fire", {}))
		_ladle()
		roof = w.get("roof", NONE)
		stands = PackedByteArray([1, 1] if roof == DONE else Array(w.get("stands", [0, 0])).slice(0, JourneyRoof.SLOTS))
		hung = w.get("hung", -1.0)
		pulled = w.get("pulled", 0.0) if roof != DONE else 1.0
		untied = w.get("untied", roof_stands())
		ground = w.get("ground", {}).duplicate()
		_lifts.clear()
		_stuff = -1
		_look_in = 0.0
		_mend_roof()
		_raise()
		kitchen_cart.unpack(w.get("kitchen", {}), _kept)


var _kept := false                           # what we unpack is a saved evening


# ------------------------------------------------------------ the other cart

## A journey or not, and with it the places of STATIONS. What a player has put somewhere else stays there
func _turns(to: bool) -> void:
	var m := kitchen.get_node("Moves") as Moves
	var go := STATIONS.keys().filter(func(s: String) -> bool: return m.stands(s).is_equal_approx(Moves.first(s)))
	on = to
	for s: String in go:
		m.goes(s, Moves.first(s))


func _dress() -> void:
	_turns(true)
	kitchen.child_entered_tree.connect(_has_come)
	_front(OpenCart.EDGE)
	var t := kitchen.tables[0]
	t.at = Vector2(OpenCart.PARKED.origin.x, OpenCart.PARKED.origin.z)
	t.half = OpenCart.HALF
	_laid = kitchen._laid.map(func(p: Array) -> Array: return p.duplicate())
	Joinery.light(land().night if land() else null)
	Linen.light(land().night if land() else null)
	cart = OpenCart.new()
	cart.transform = OpenCart.PARKED
	add_child(cart)
	_body = StaticBody3D.new()
	_body.name = "Solid_Open_Cart"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.physics_material_override = PhysicsMaterial.new()
	_body.physics_material_override.friction = 0.8
	_body.transform = OpenCart.PARKED
	OpenCart.solid(_body)
	add_child(_body)
	_tail = Table.new()
	_tail.spot = TAIL
	_tail.name = "Table_tail"
	_tail.at = TAIL_AT
	_tail.half = OpenCart.TAIL
	_tail.top = OpenCart.TOP
	_tail.turn = PI * 0.5
	kitchen.add_child(_tail)
	kitchen.tables.append(_tail)
	_poles = Node3D.new()
	_poles.name = "Poles"
	var g := Joinery.new()
	for l: Vector3 in LAMPS:
		for y: float in [OpenCart.TOP - 0.032, OpenCart.TOP - 0.094]:               # two irons hold it at the end of the bed and at the beam under it
			g.metal.box(Vector3(l.x - signf(l.x) * 0.017, y, l.z), Vector3(0.046, 0.011, 0.0265), 0.9)
		g.rod(Vector3(l.x, OpenCart.TOP - 0.16, l.z), l - Vector3(0, 0.11, 0), 0.022, 0.32)      # The lamp stands on top of it. A pole that went on up behind its two plates looked like a cross
		for y: float in [-0.10, 0.10]:
			g.metal.box(l + Vector3(0, y, 0), Vector3(0.056, 0.012, 0.056), 0.9)
		for k in 4:
			var c := Vector3(0.05 if k % 2 else -0.05, 0, 0.05 if k > 1 else -0.05)
			g.metal.rod(l + c + Vector3(0, -0.10, 0), l + c + Vector3(0, 0.10, 0), 0.007, 0.9, 5)
		g.metal.rod(l + Vector3(0, 0.11, 0), l + Vector3(0, 0.150, 0), 0.040, 0.9, 8, 0.012)
	for p: Array in [[Vector3(1.55, 1.0, -0.28), 0.50], [Vector3(1.55, 1.0, 0.28), 0.50], [HungBook.AT * Vector3(1, 0, 1) + Vector3(-0.045, 1.0, -0.02), HungBook.AT.y - 0.94]]:      # what the baskets and the book hang on
		g.rod(p[0], p[0] + Vector3.UP * p[1], 0.024, 0.33)
	g.show_on(_poles)
	add_child(_poles)
	var here := land()
	if here:
		for n: String in ["Cart", "Lanterns", "Lantern_Glow"]:
			if here.has_node(n):
				_hidden.append(here.get_node(n))
		for n in _hidden:
			n.visible = false
		var s: Dictionary = ThinCart.info().solid.rest
		var many: int = s.boxes.size() + s.hulls.size() + s.rods.size() + 1
		for c: CollisionShape3D in here.get_node("Solid_Cart").get_children() + here.get_node("Solid").get_children().slice(0, many):
			c.disabled = true
			_asleep.append(c)
	_hung.assign(_hooks().map(func(b: Node3D) -> Transform3D: return b.transform))
	for i in _hung.size():
		_hooks()[i].transform = BASKETS[i] if i < 2 else NOWHERE
	fire = CampFire.new()
	fire.name = "CampFire"
	fire.journey = self
	_fire = fire
	add_child(fire)
	fire.mend()
	_rain = JourneyRain.new()
	_rain.name = "Rain"
	_rain.journey = self
	add_child(_rain)
	kitchen_cart = KitchenComes.new()
	kitchen_cart.name = "KitchenComes"
	kitchen_cart.kitchen = kitchen
	kitchen_cart.journey = self
	add_child(kitchen_cart)
	_light(LAMPS)
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		_slate = slate.transform
		slate.held_by("post")
		slate.transform = SLATE


func _undress() -> void:
	comes_back()
	carry(Transform3D.IDENTITY)
	for i in _hung.size():
		_hooks()[i].transform = _hung[i]
	_hung.clear()
	kitchen_cart.clear()
	remove_child(kitchen_cart)
	kitchen_cart.queue_free()
	kitchen_cart = null
	_turns(false)
	kitchen.child_entered_tree.disconnect(_has_come)
	_front(INF)
	fire.leave()
	fire.clear()
	remove_child(fire)
	fire.queue_free()
	fire = null
	_fire = null
	remove_child(_rain)
	_rain.queue_free()
	roof = NONE
	stands.fill(0)
	pulled = 0.0
	_mend_roof()
	_raise()
	for n in _packed:
		n.queue_free()
	_packed.clear()
	_stuff = -1
	pantry().set_out(Callable())
	for n: Node in [cart, _body, _poles, _tail]:
		n.get_parent().remove_child(n)
		n.queue_free()
	kitchen.tables.erase(_tail)
	var t := kitchen.tables[0]
	t.at = Vector2.ZERO
	t.half = Kitchen.TABLE
	for n in _hidden:
		n.visible = true
	for c in _asleep:
		c.disabled = false
	_hidden.clear()
	_asleep.clear()
	_light(Clearing.LAMPS)
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		slate.transform = _slate
		slate.held_by("rail")
	kitchen._laid = _laid
	var counter := _pieces()
	for piece: String in _firsts:
		counter._first[piece] = _firsts[piece]
		if counter.here(piece):
			counter.put(piece, _firsts[piece])
	_firsts.clear()
	var e := evening()
	for i: Array in e._fresh.get("items", []) if e else []:
		if kitchen.thing(i[0]):
			kitchen.thing(i[0]).home = i[5]


const BASKETS: Array[Transform3D] = [Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(1.568, 1.42, -0.28)), Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(1.568, 1.42, 0.28))]      # on their two posts
const NOWHERE := Transform3D(Basis(), Vector3(0, -40, 0))      # the two of the pantry's wagon: there is none. They come with the food cart
var _hung: Array[Transform3D] = []           # where the hooks for the baskets are in the endless game


func _hooks() -> Array:
	var g := kitchen.get_node_or_null("Gather")
	return g.hooks.slice(0, Gather.FIXED) if g else []       # those of the camp, not the saddle's


## Where the counter ends towards the travelers: there the rail with their slips is. INF: the food cart is the counter
func _front(edge: float) -> void:
	Places.edge = edge
	if evening():
		evening().hang_rail()


func _light(at: Array) -> void:
	Clearing.LANTERNS.assign(at.slice(0, 2))
	var here := land()
	for i in here.night._hung.size() if here else 0:
		here.night._hung[i].position = at[i]
	if here:
		here.night.key.look_at_from_position(Vector3(clampf(at[0].x, -0.78, 0.78), 2.15, 0.25), Vector3(-0.05, 0.9, 0.02), Vector3.RIGHT)
		if here.water:
			here.water._m.set_shader_parameter("lamps", PackedVector3Array(at.slice(0, 2)))
	var i := 0
	for n in evening().get_children() if evening() else []:
		if n is Evening.Lamp:                                # four of them: two and two at the same place are fine
			n.position = Clearing.LAMPS[i] if at.size() > 2 or not on else at[i % 2]
			i += 1


func _pieces() -> OnCart:
	return (kitchen.get_node("Moves") as Moves).cart


## What the cooks have, and where. `all`: it is a new table, and everything goes there now; otherwise only where it belongs is said
func _lay(all: bool) -> void:
	var counter := _pieces()
	for id: int in GONE:
		kitchen.remove_item(id)
	for p: Array in kitchen._laid.duplicate():
		if p[1] in GONE or p[0] in ["carrot", "onion", "mushroom", "meat"]:
			kitchen.remove_item(p[1])
			kitchen._laid.erase(p)
	var stand_ := {pot = Transform3D(Basis(), AWAY), pot_2 = Transform3D(Basis(), AWAY + Vector3(0, 0, 3)), rest_2 = Transform3D(Basis(), AWAY + Vector3(0, 0, 6)), rest = on_tail(-0.30, 0.10)}
	for piece: String in stand_:
		if counter.here(piece):
			_firsts[piece] = counter.first(piece)
			var to: Transform3D = stand_[piece]
			counter.put(piece, to)
			counter._first[piece] = to
	_firsts.tray = counter.first("tray")                     # it stays where it is, but goes where the first cart goes
	for id: int in [6004, 6005]:                             # and the two knives of the second rest lie in the first one now
		var it := kitchen.thing(id)
		if it:
			it.home = ToolRest.home_of(it)
			it.global_transform = it.home
			it._goal = it.home
			it.reset_physics_interpolation()
			for p: Array in kitchen._laid:
				if p[1] == id:
					p[2] = it.home
	var needed := Kits.on_road(evening().gifts.owned) if all and evening() else []      # a friend and a saved evening bring theirs themselves, see Kitchen.become
	for spot: String in TABLES:
		if spot not in needed:
			kitchen.take_table(spot)
	var lie := _lies()
	for id: int in lie:
		_lay_at(id, lie[id], all)


func _lay_at(id: int, at: Transform3D, now: bool) -> void:
	var it := kitchen.thing(id)
	if it == null:
		return
	it.home = at
	for p: Array in kitchen._laid:
		if p[1] == id:
			p[2] = at
	if now:
		it.global_transform = at
		it.reset_physics_interpolation()


## Where the first board, the jug, the tray and the bowls lie on the open cart: number -> place. The jug stands between two who ride on the side, the tray
## behind them, the bowls in two piles at its end
func _lies() -> Dictionary:
	var out := {0: on_tail(0.20, -0.13, PI * 0.5), 3: Transform3D(Places.on_counter("jug").basis, Vector3(0.31, 1.002, -0.16)), 6: on_bed(1.14, -0.02, 0, 0.002), TRAY: on_bed(0.70, -0.275, 0, 0.002),
		7: on_bed(1.39, -0.05, 140, 0.042)}
	var three := [on_bed(1.39, -0.25, 30, 0.002), on_bed(1.39, -0.05, 80, 0.002), on_bed(1.39, -0.25, 10, 0.042)]
	for p: Array in kitchen._laid:                           # their numbers come after all that lies on the table, and that is more in a test than in the real game
		if p[0] == "bowl" and p[1] > 7 and p[1] < 100 and three:
			out[p[1]] = three.pop_front()
	return out


## and where this one goes that only comes now (evening/kits.gd), wherever the first cart stands today. `other`: where it lies in the endless game.
## There it goes if it has no place of its own on the first cart, and as soon as the kitchen cart stands there, which is laid like that one
func place_of(id: int, other: Transform3D) -> Transform3D:
	var on_kitchen := kitchen_cart.stage == KitchenComes.DONE and absf(other.origin.x) < Kitchen.TABLE.x and absf(other.origin.z) < Kitchen.TABLE.y
	return other if on_kitchen or not _lies().has(id) else stand * _lies()[id]


## the carry tray has come: one of them, on the cart. Once there is a kitchen it waits on that, as in the endless game
func has_tray() -> void:
	for p: Array in kitchen._laid.duplicate():
		if p[1] == TRAY + 1:
			kitchen._laid.erase(p)
	kitchen.remove_item(TRAY + 1)
	if kitchen_cart.stage != KitchenComes.DONE:
		_lay_at(TRAY, place_of(TRAY, Transform3D()), true)


## a place on the bed of the cart
static func on_bed(x: float, z: float, turn := 0.0, up := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, OpenCart.TOP + up, z))


## a place on the back board: so far to the left of who works there, so far away from them
func on_tail(side: float, off: float, turn := 0.0) -> Transform3D:
	var p := TAIL_AT + Vector2(side, off).rotated(-PI * 0.5)
	return Transform3D(Basis(Vector3.UP, PI * 0.5 + turn), Vector3(p.x, OpenCart.TOP + (0.0 if side < 0.0 else 0.002), p.y))


# ------------------------------------------------------------ the fire, see campfire.gd

## does anybody come? Not to a cold camp, nor to one where the carts are being moved
static func warm() -> bool:
	return not on or is_instance_valid(_fire) and _fire.burns and (not _fire.packed or _travel().poles.where == "stand") and not _moves() and not _travel().begins_to() and (_fire.journey.kitchen_cart.high >= 1.0 or _fire.journey.kitchen_cart.high <= 0.0 and _fire.journey.kitchen_cart.stage != KitchenComes.DONE)


static func _moves() -> bool:
	return _fire.journey.kitchen_cart.stage in [KitchenComes.PAID, KitchenComes.FREE, KitchenComes.MOVED, KitchenComes.IN]


static func _travel() -> Travel:
	return _fire.journey.kitchen.get_node("Travel")


## The camp breaks up, or its carts change places: who still waits for food goes on, or they would sit there for ever and the carts could never go. See evening/evening.gd
static func breaks_up() -> bool:
	return on and is_instance_valid(_fire) and _fire.burns and (_moves() or _travel().breaks_up())


## and the counter goes away with all that lies on it
static func takes_counter() -> bool:
	return breaks_up() and (_moves() or _travel().takes_counter())


## as long as there is no pot over the fire its ladle lies on the cart, its handle past the post of the slate
func _ladle() -> void:
	var it := kitchen.thing(5)
	if it == null:
		return
	var there := fire.up or fire.packed                      # it hangs over the fire, or travels with its ladle in it
	var leans := not there and it.holders.is_empty() and (it.inside is Hung and it.inside.id == Tripod.POT or it.global_position.distance_to(fire.global_position) < 1.6 or it.global_position.y < -5.0)
	it.home = _in_pot(it) if there else Transform3D(Basis(Vector3.UP, 0.38) * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, -PI / 2 + 0.08) * Basis.from_euler(Cards.all.ladle.lay * PI / 180.0), Vector3(0.50 - OpenCart.HALF.x, OpenCart.TOP + 0.052, 0.0))
	if leans:                                                # the pot goes away with the cart, its ladle lies down on it
		if it.inside is Hung:
			it.inside.cargo.erase(it)
			(it.inside as Hung)._rest.erase(it.id)
			it.inside = null
			it.settle()
		it.global_transform = it.home
		it.reset_physics_interpolation()


func _in_pot(it: Item) -> Transform3D:
	var pot := (kitchen.get_node("Tripod") as Tripod).pot
	return pot.hanging(Vector2.ZERO) * Transform3D(Basis(Vector3.UP, pot._still_turn() - pot.turn), Vector3.ZERO) * pot.leaning(it, pot.waits())      # as it will hang once it is still


## A piece goes into a gap of the first fire. Two may want the same one at once, so here the host says who has it
func lay(piece: int, slot: int) -> void:
	if kitchen.linked() and not kitchen.host():
		_please.rpc_id(1, piece, slot)
	else:
		_grant(piece, slot)


@rpc("any_peer", "reliable")
func _please(piece: int, slot: int) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_grant(piece, slot)


func _grant(piece: int, slot: int) -> void:
	if on and piece >= 0 and piece < CampFire.slots() and slot >= 0 and slot < CampFire.slots() and fire.filled[slot] == 0 and not fire.filled.has(piece + 1) \
			and CampFire.slot_kind(slot) == CampFire.slot_kind(piece) and (CampFire.slot_kind(slot) in ["stone", "leaf"] or fire.missing("leaf") == 0):
		act("lay", [piece, slot])


func _may_lay(who: int, _piece: int, _slot: int) -> bool:
	return who == 1


func _do_lay(_who: int, piece: int, slot: int) -> void:
	fire.lay(slot, piece)
	var from := kitchen.thing(FireLoad.FIRST + FireLoad.of(piece)) as FireLoad
	if from and FireLoad.OF[from.number()].all(func(i: int) -> bool: return fire.filled.has(i + 1)):      # nothing left of it
		kitchen.remove_item(from.id)


## somebody's hand brings a piece of wood from their arm into the fire, so that everybody sees it
func _may_pass(who: int, piece: int, slot: int, hand: int) -> bool:
	return piece < 0 or piece < CampFire.slots() and slot >= 0 and slot < CampFire.slots() and hand in [0, 1] and kitchen.cooks.has(who)


func _do_pass(who: int, piece: int, slot: int, hand: int) -> void:
	fire.pass_on(who, piece, slot, hand)


func _may_flints(who: int, yes: bool) -> bool:
	return fire.striker == 0 and fire.can_strike() if yes else fire.striker == who


func _do_flints(who: int, yes: bool) -> void:
	fire.striker = who if yes else 0


func _do_strike(_who: int, much: float, at: Vector3) -> void:
	fire.strike(clampf(much, 0.0, 1.0), at)


static func fire_now() -> CampFire:
	return _fire if on and is_instance_valid(_fire) else null


func _process(dt: float) -> void:
	if not on:
		return
	if fire.up != _was_up:
		_was_up = fire.up
		_ladle()
	_hint(dt)
	_offer()
	_lift_crates(dt)
	_load(dt)


var _was_up := false
var _step := -1                              # how far the fire was when we last looked
var _idle := 0.0                             # and how long nothing has gone on since
var _camped := false                         # the pot has hung over the fire once: they know how it goes


## A cold camp: one begins with the stones and the empty fireplace before one's eyes, not with the food
func first_look() -> void:
	if on and not fire.up and kitchen.flat:
		kitchen.flat.look_to(fire.global_position + Vector3.UP * 0.7)


## The first fire: only somebody who stands there and doesn't know gets a line. The little picture of the motion says the rest
func _hint(dt: float) -> void:
	if not kitchen.looks:                                   # the cover is still there, or one only comes up from the menu
		return
	var step := 9 if fire.burns and fire.up else 4 if fire.burns else 3 if fire.complete() else 2 if fire.missing("leaf") == 0 and fire.missing("stone") == 0 else 1 if fire.missing("stone") == 0 else 0
	if step != _step:
		_idle = 0.0
		_step = step
	_camped = _camped or step == 9
	var was := _idle
	_idle += dt
	var late := 3.0 if step == 0 else 7.0
	if was >= late or _idle < late or not kitchen.my_cook() or kitchen.my_cook().hands.any(func(h: Hand) -> bool: return h.held is FireLoad) or fire.striker:
		return
	if step == 4 and (_camped or fire.packed or kitchen_cart and kitchen_cart.stage == KitchenComes.DONE):      # they take it down themselves, to travel on
		return
	if step < 9:
		kitchen.say(["The kitchen has no fire yet. Bring the stones to the ring.", "Now the wood and the dry leaves.", "Now the wood and the dry leaves.", "Now it only needs a spark.", "The poles are still on the ground."][step])


## what is still to be done until the camp stands, and until the new kitchen is open: the row at the top, see ui/steps.gd.
func steps() -> Array:
	var out := []
	if not on:
		return out
	if not fire.packed:
		var parts := {stones = 1.0 - fire.missing("stone") / float(CampFire.NEED.stone), wood = 1.0 - (fire.missing("leaf") + fire.missing("stick") + fire.missing("log")) / float(CampFire.NEED.leaf + CampFire.NEED.stick + CampFire.NEED.log), flame = clampf(fire.glow * 0.99, 0.0, 0.99) if not fire.burns else 1.0}
		for m: String in parts:
			out.append({of = "camp", at = 10 + 10 * parts.keys().find(m), mark = m, part = parts[m]})
		var t := kitchen.get_node_or_null("Travel") as Travel
		if t:                                                # once it hung there the camp is done, also when they pack it again
			out.append({of = "camp", at = 40, mark = "pot", part = 1.0 if fire.up else 0.5 if t.stands() else 0.0})
	var k := kitchen_cart
	if k and k.stage >= KitchenComes.PAID:
		var a := {strap = float(k.stage > KitchenComes.PAID), push = k.back / KitchenComes.old_long() if k.stage == KitchenComes.FREE else float(k.stage > KitchenComes.FREE),
			wheel = float(k.stage >= KitchenComes.IN and not k.poles_out()) if k.stage != KitchenComes.MOVED else 0.8 * inverse_lerp(KitchenComes.at_sale(), k._at_end, k.s), roof = k.high if k.stage < KitchenComes.DONE else 1.0}
		for m: String in a:
			out.append({of = "kitchen", at = 10 + 10 * a.keys().find(m), mark = m, part = clampf(a[m], 0.0, 1.0)})
	if roof != NONE:
		out.append({of = "roof", at = 10, mark = "roof", part = JourneyRoof.part(pulled, hung) if stands[JourneyRoof.HOOD] else 0.0})
		out.append({of = "roof", at = 20, mark = "shelf", part = float(stands[JourneyRoof.SHELF])})
	return out


# ------------------------------------------------------------ on the road

## The cart with everything on it, moved by `pose` from where it stands parked. IDENTITY: it is parked again, and all is as it was. (Or `stand`, when it is the storage.)
## The travel part calls it every frame while it rolls. What lies on it is held fast until then; what stands beside it stays behind
func carry(pose: Transform3D, late := false) -> void:
	if not on or pose == stand and _rides.is_empty():
		return
	if _rides.is_empty():
		_rides = _riders(pose if late else stand)
		told = {}
	for r: Array in _rides:
		if is_instance_valid(r[0]):
			(r[0] as Node3D).global_transform = pose * (r[1] as Transform3D)
	if kitten() and (kitchen_cart == null or kitchen_cart.stage < KitchenComes.DONE or kitten().rides):      # later it sits on the food cart
		kitten().ride(null if pose == Transform3D.IDENTITY and stand == pose else pose)
	if pose == stand:
		for r: Array in _rides:
			if is_instance_valid(r[0]):
				if r[0] is Item:
					r[0].on_the_road = false
					r[0].settle()
				else:
					r[0].physics_interpolation_mode = r[2]
				(r[0] as Node3D).reset_physics_interpolation()
		for r: Array in _rides:                                # and where the next carrot comes up went along
			for i in r[0].places.size() if is_instance_valid(r[0]) and r[0] is Pantry.Crate else 0:
				r[0].places[i] = pose * (r[3][i] as Transform3D)
		_rides.clear()


## where each thing that rides along lies on it, by its number: for a friend who comes while it rolls. From where they see it they would
## get it wrong by as much as the cart is elsewhere for them in that moment
func lies() -> Dictionary:
	var out := {}
	for r: Array in _rides:
		if is_instance_valid(r[0]) and r[0] is Item:
			out[r[0].id] = r[1]
	return out


var told := {}                               # what the host said about it


func kitten() -> Cat:
	return kitchen.get_node_or_null("Cat") as Cat


## what rolls through the camp, for the cats: they get out of its way
func treads() -> Array:
	return kitchen_cart.treads() if kitchen_cart else []


func rolls() -> bool:
	return not _rides.is_empty()


var _rides: Array[Array] = []                # [node, where it is when parked]


## `pose`: where the things are already when we first hear of them (`late`: we came while it was on the road)
func _riders(pose: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	var all: Array[Node] = [cart, _body, _poles, _roof]
	all.append_array(_packed)
	if kitchen_cart == null or kitchen_cart.stage < KitchenComes.DONE or stand == Transform3D.IDENTITY:      # from then on they belong to the food cart, see travel/train.gd
		all.append_array(signs())
	all.append_array(_hooks().slice(0, 2))
	var parks := stand.affine_inverse()                      # what is fixed to it is where the cart last stood, also when `pose` is somewhere else already
	for c in pantry().crates:
		if _aboard(parks * c.global_position) or ground.has(c.kind):      # what stands before it on the ground is pushed along
			all.append(c)
	var counter := _pieces()
	for piece: String in FIXED:
		if counter.here(piece) and _aboard(parks * (counter.line(piece).at as Transform3D).origin):
			all.append(counter.line(piece).body.get_parent())
	for n in all:
		if n is Node3D and not out.any(func(r: Array) -> bool: return r[0] == n):
			out.append([n, parks * (n as Node3D).global_transform, n.physics_interpolation_mode, n.places.map(func(p: Transform3D) -> Transform3D: return parks * p) if n is Pantry.Crate else []])
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # drawn exactly where it is put, every frame
	var back := pose.affine_inverse()
	for it in kitchen.items:
		var parked: Transform3D = told.get(it.id, back * it.global_transform)
		if it is TravelGear or it is Hung or it is Trug and it.hooked:                  # they say themselves where they are, see travel/gear.gd
			continue
		if it.holders.is_empty() and _aboard(parked.origin):
			out.append([it, parked])
			it.on_the_road = true
			it.settle()
	return out


## slate, book, the rail for the slips, and the lamps with their light: what is fixed to the cart that is the counter
func signs() -> Array[Node]:
	var out: Array[Node] = [kitchen.get_node_or_null("Slate"), evening().rail if evening() else null]
	out.append_array(kitchen.find_children("*", "HungBook", true, false))
	if land():
		out.append_array(land().night._hung)
	for n in evening().get_children() if evening() else []:
		if n is Evening.Lamp:
			out.append(n)
	return out


## From now on it stands there: the storage beside the kitchen. `all`: also what lies on it goes along, or that is somebody else's to say
func put_aside(to: Transform3D, all: bool) -> void:
	if stand != Transform3D.IDENTITY:
		return
	if _rides.is_empty():
		_rides = _riders(Transform3D.IDENTITY)
		if not all:
			_rides = _rides.filter(func(r: Array) -> bool:
				if r[0] is Item:
					r[0].on_the_road = false
				return not r[0] is Item)
	stand = to
	_rail = Paint.part(Papers.MODEL, "Rail")                 # its wood stays on it, the slips go to the new counter
	_rail.material_override = Paint.mat("res://evening/art/rail.png")
	cart.add_child(_rail)
	_rail.global_transform = cart.global_transform * OpenCart.PARKED.affine_inverse() * Transform3D(Basis(), Evening.RAIL)
	if evening():
		evening().rail.visible = false
	carry(to)
	for it in kitchen.items:
		if _aboard(it.home.origin):
			it.home = to * it.home
	for p: Array in kitchen._laid:
		if _aboard(p[2].origin):
			p[2] = to * p[2]
	_fixed()
	var tail := to * Vector3(TAIL_AT.x, 0, TAIL_AT.y)
	_tail.at = Vector2(tail.x, tail.z)
	_tail.turn = PI * 0.5 + to.basis.get_euler().y
	_tail.transform = Transform3D(Basis(Vector3.UP, _tail.turn), Vector3(_tail.at.x, 0, _tail.at.y))
	_stuff = -1
	_look_in = 0.0


## all that lie in a rest say themselves where: the first ones on the storage, the others on the kitchen cart
func _knives_home() -> void:
	for it: Item in kitchen.items:
		if ToolRest.belongs(it):
			it.home = ToolRest.home_of(it)
			for p: Array in kitchen._laid:
				if p[1] == it.id:
					p[2] = it.home


## rest and tray belong where the first cart stands now
func _fixed() -> void:
	var counter := _pieces()
	for piece: String in FIXED:
		if counter.here(piece) and _aboard(stand.affine_inverse() * (counter.line(piece).at as Transform3D).origin):
			counter._first[piece] = counter.line(piece).at
			if piece == "rest":
				ToolRest.stand = counter.line(piece).at


## and back to where a journey begins: it is over, or somebody tells us how things really are
func comes_back() -> void:
	var road := kitchen.get_node_or_null("Travel") as Travel
	if road and is_instance_valid(road.train) and road.journey == self and kitchen_cart:
		road.train.home_again()
	if stand == Transform3D.IDENTITY and not rolls():
		return
	if _rides.is_empty():
		_rides = _riders(stand)
	stand = Transform3D.IDENTITY
	carry(stand)
	_fixed()
	if _rail:
		_rail.queue_free()
		_rail = null
	if evening():
		evening().rail.visible = true
	var t := kitchen.tables[0]
	t.at = Vector2(OpenCart.PARKED.origin.x, OpenCart.PARKED.origin.z)
	t.half = OpenCart.HALF
	_tail.at = TAIL_AT
	_tail.turn = PI * 0.5
	_tail.transform = Transform3D(Basis(Vector3.UP, _tail.turn), Vector3(_tail.at.x, 0, _tail.at.y))
	_front(OpenCart.EDGE)
	_light(LAMPS)
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		slate.transform = SLATE
		slate.held_by("post")
	for i in range(2, _hung.size()):
		_hooks()[i].transform = NOWHERE


## The food cart is the counter now. What belongs to it is there as in the endless game, with its lanterns and the rail
func has_kitchen() -> void:
	for n in _hidden:
		n.visible = true
	for c in _asleep:
		c.disabled = false
	_front(INF)
	for i in range(2, _hung.size()):                         # two more baskets hang on its posts, the first two stay on the storage
		_hooks()[i].transform = _hung[i - 2]
	if evening():
		evening().rail.visible = true
	_light(Clearing.LAMPS)
	var back := stand.affine_inverse()
	for n in kitchen.find_children("*", "HungBook", true, false):
		n.global_transform = back * n.global_transform
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		slate.transform = _slate
		slate.held_by("rail")
	var counter := _pieces()
	for l: Array in [["pot", _firsts.get("pot")], ["rest_2", Places.on_counter("rest")]]:      # it brings knives of its own, the others stay on the storage
		if _firsts.has(l[0]) and counter.here(l[0]):
			counter.put(l[0], l[1])
			counter._first[l[0]] = l[1]
	for p: Array in KitchenComes.brings(_laid):
		var it := kitchen.thing(p[1])
		if it == null:
			it = kitchen.make(p[0], p[1], p[2])
			it.shelve(ToolRest.belongs(it))
			kitchen._laid.append(p)
		it.home = p[2]
	for p: Array in _laid:                                   # bowls and jug belong on this counter from now on, wherever they lie. The first board stays with the storage: this cart has its own
		var it := kitchen.thing(p[1])
		if it and p[0] != "board" and it.home.origin.y > 0.9 and absf(p[2].origin.x) < Kitchen.TABLE.x and absf(p[2].origin.z) < Kitchen.TABLE.y:
			it.home = p[2]
	_knives_home()
	var e := evening()
	if e and is_instance_valid(e.purse.jar):
		e.purse.jar.home = Places.on_counter("jar")


var _rail: Node3D


static func _aboard(p: Vector3) -> bool:
	return p.y > OpenCart.TOP - 0.45 and p.y < 2.6 and absf(p.z - OpenCart.PARKED.origin.z) < OpenCart.HALF.y + 0.37 and absf(p.x + 0.12) < OpenCart.HALF.x + 1.08


# ------------------------------------------------------------ what it carries

func room() -> int:
	return maxi(0, all_room() - stuff())


## with all that is on it: the first cart has ten places, the shelf that comes with its roof has six more
func all_room() -> int:
	return ROOM + (JourneyRoof.places().size() if shelved() else 0)


## what the stations take that ride along
func stuff() -> int:
	var n := 0
	for part: String in STUFF:
		if kitchen.has_node(part):
			n += STUFF[part]
	return n


func _places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p in cart.places():
		out.append(stand * OpenCart.PARKED * p)
	if shelved():
		out.append_array(JourneyRoof.places().map(func(p: Transform3D) -> Transform3D: return stand * p))
	if _tea_on_it():
		var its := out[TEA]
		out[TEA] = out[-1]
		out[-1] = its
	return out


## The kettle on its coals stands where a crate would. That one is the last place then, so it is the first that is taken
func _tea_on_it() -> bool:
	return stand == Transform3D.IDENTITY and kitchen.has_node("Tea")


## a station has come and needs its place before anything there falls: a crate that still stands in it would knock the kettle over
func _has_come(what: Node) -> void:
	if on and STUFF.has(str(what.name)):
		_look_in = 0.0
		_load.call_deferred(0.0)


## how full it is, and one sees it: the wheels lean, a pan dangles, and what doesn't fit waits beside it
func _load(dt: float) -> void:
	_look_in -= dt
	if _look_in > 0.0 or rolls() or _lifts:
		return
	_look_in = 0.5
	_who_waits()
	var key := stuff() * 100 + all_room()
	if key != _stuff:
		_stuff = key
		pantry().stand_again()
		for n in _packed:
			n.queue_free()
		_packed.clear()
		var at := _places()
		for i in range(room(), at.size() - int(_tea_on_it())):
			var n := Packed.new(i, pantry()._wood)
			n.name = "Packed_%d" % i
			n.transform = at[i]
			add_child(n)
			_packed.append(n)
	var on_it := pantry().stood.size()
	cart.sag(float(on_it + stuff()) / all_room())
	var too_many := on_it > room()
	if too_many and not _said_full:
		kitchen.say("The cart is full. What doesn't fit waits beside it.")
	_said_full = too_many


const TEA := 7                               # in OpenCart.CRATES
const STUFF := {Tea = 1, Mortars = 1, Frying = 1, Manqal = 2, Bakery = 2, Dolma = 2, Seafood = 2}
var _packed: Array[Node3D] = []
var _stuff := -1
var _look_in := 0.0
var _said_full := false


# ------------------------------------------------------------ the cloth roof, see roof.gd

enum {NONE, LOOSE, DONE}                     # nobody has sold it yet; it is here in pieces, by the road and on the cart; all of it is on the cart
var roof := NONE
var stands := PackedByteArray([0, 0])        # what is on the cart, see JourneyRoof.stands
var hung := -1.0                             # onto which end of the cart it was set
var pulled := 0.0                            # and how far it is pulled along
var untied := Transform3D()                  # where the bundle stood when its rope was cut
var _rain: JourneyRain
var _roof: JourneyRoof
var _outlines := {}                          # slot -> what isn't there yet
var _aimed := -1                             # the place somebody is about to fill
var _covered := false
var _aimed_at := 0                           # and in which picture that was said
var _cloth: StaticBody3D


## all of it is there
func roofed() -> bool:
	return on and roof == DONE


## the shelf is on: six more places
func shelved() -> bool:
	return on and stands[JourneyRoof.SHELF] > 0


## the cloth is over the hoops
func covered() -> bool:
	return on and stands[JourneyRoof.HOOD] > 0 and pulled >= 1.0


## the hoops stand, and the cloth waits for somebody who pulls it over them
func hooped() -> bool:
	return on and stands[JourneyRoof.HOOD] > 0 and pulled < 1.0


## what rain doesn't reach
func dry() -> Array:
	if not covered() or rolls():
		return [Vector4.ZERO, Vector4.ZERO]
	var d := JourneyRoof.DRY
	if stand != Transform3D.IDENTITY:                        # turned by a quarter
		var m := stand * Vector3(d.x, 0, d.y)
		d = Vector4(m.x, m.z, d.w, d.z)
	return [Vector4(0, 0, 2.2, 1.0) if kitchen_cart and kitchen_cart.stage == KitchenComes.DONE else Vector4.ZERO, d]


## What the next traveler has on its back. The roof as soon as one has been rained on, and until then a place stays free for it
func next_gift(g: Gifts) -> String:
	if roof == NONE and JourneyRain.known(Day.number, Day.hour):
		return "roof" if g.slot_of("roof") < 0 else ""
	if roof == DONE and kitchen_cart.stage == KitchenComes.NONE and "kitchen" not in g.owned and g.slot_of("kitchen") < 0 and (kitchen.get_node("Stable") as Stable).visit == null and not (kitchen.get_node("Trader") as Rounds).near_camp():
		return "kitchen"
	if g.slots.slice(0, Gifts.BY_ROAD).any(func(s: Dictionary) -> bool: return not s.is_empty()):
		return ""
	for id: String in (["plates"] if kitchen_cart and kitchen_cart.stage == KitchenComes.DONE else []) + ["beef", "blades", "catdish", "jug", "saddle", "cushions", "tray", "baskets", "sack_8", "rods", "saws", "barrow", "mittens"]:      # plates: the open cart has no room for the pile
		if id not in g.owned and g.slot_of(id) < 0 and not Worth.gift(id).is_empty() and Gifts.there(Worth.gift(id)):
			return id
	return ""


## Where whoever brings the roof sets it down: beside the cart and not at the road, so that nobody has to carry a hoop across the whole camp
static func roof_stands() -> Transform3D:
	var p := Vector2(-OpenCart.HALF.x - 2.7, 1.9)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(-50.0)), Vector3(p.x, Clearing.high(p), p.y))


## its rope is cut, everybody hears of it at once: from now on there are two things, see roof_part.gd
func comes_loose(at: Transform3D) -> void:
	if roof != NONE:
		return
	roof = LOOSE
	untied = at
	_mend_roof()
	for i in JourneyRoof.SLOTS:
		var it := kitchen.thing(RoofPart.FIRST + i) as RoofPart
		if it and i == JourneyRoof.HOOD:
			it.falls(func(k: float) -> Transform3D: return JourneyRoof.falls(i, at, k), 0.15)
	_raise()


## Every piece is there once: on the cart or as a thing
func _mend_roof() -> void:
	for i in JourneyRoof.SLOTS:
		var it := kitchen.thing(RoofPart.FIRST + i)
		var there := roof == LOOSE and stands[i] == 0
		if it and not there:
			kitchen.remove_item(it.id)
		elif there and it == null:
			kitchen.make(RoofPart.KINDS[i], RoofPart.FIRST + i, JourneyRoof.falls(i, untied, 1.0)).shelve(true)


func parts() -> Array[RoofPart]:
	var out: Array[RoofPart] = []
	for i in JourneyRoof.SLOTS if on else 0:
		var it := kitchen.thing(RoofPart.FIRST + i) as RoofPart
		if it:
			out.append(it)
	return out


## what is still missing up there
func _offer() -> void:
	if _aimed_at < Engine.get_process_frames() - 1:
		_aimed = -1
	var mine := ""
	var cook := kitchen.my_cook()
	for h in cook.hands if cook else []:
		if h.held is RoofPart:
			mine = h.held.kind
	for i in JourneyRoof.SLOTS:
		var show_ := roof == LOOSE and stands[i] == 0 and not rolls()
		if show_ and not _outlines.has(i):
			_outlines[i] = JourneyRoof.outline(i)
			add_child(_outlines[i])
		elif not show_ and _outlines.has(i):
			_outlines[i].queue_free()
			_outlines.erase(i)
		if show_:
			_outlines[i].material_override = CampFire._here if i == _aimed else CampFire._meant if JourneyRoof.kind_of(i) == mine else CampFire._faint
			_outlines[i].visible = not (i == _aimed and _covered)


## `there_`: the piece is as good as in it, and hides its own outline
func aim(slot: int, there_ := false) -> void:
	_aimed = slot
	_covered = there_
	_aimed_at = Engine.get_process_frames()


## The place for this piece when you point there, -1: none
func roof_gap(it: RoofPart, p: Vector3) -> int:
	return it.number() if roof == LOOSE and not rolls() and at_cart(p) and stands[it.number()] == 0 else -1


## With a piece of the roof in your hands you point at the whole roof to be, not only at what is there already
func pointed(from: Vector3, way: Vector3, hit: Dictionary) -> Dictionary:
	if roof != LOOSE or rolls():
		return hit
	var room_ := AABB(Vector3(-JourneyRoof.LONG - 0.03, 0.80, OpenCart.PARKED.origin.z - JourneyRoof.BENT - 0.08), Vector3(2.0 * JourneyRoof.LONG + 0.06, 1.66, 2.0 * JourneyRoof.BENT + 0.16))
	var win := hit
	var far := from.distance_to(hit.position) if hit else FlatHands.REACH + 1.2
	for b: AABB in [room_, AABB(Vector3(JourneyRoof.RACK.x - 0.56, 0.90, JourneyRoof.RACK.y - 0.20), Vector3(1.12, 0.60, 0.40))]:
		var p: Variant = b.intersects_ray(from, way)
		if p != null and from.distance_to(p) < far and not b.has_point(from):
			far = from.distance_to(p)
			win = {collider = _body, position = p, normal = -way}
	return win


## Which of them you mean when you point there: hoops are thin, so inside their bow is near enough
func meant(it: RoofPart, p: Vector3) -> RoofPart:
	if it:
		return it
	for o in parts():
		if o.hoop() and o.holders.is_empty():
			var q := o.global_transform.affine_inverse() * p
			if absf(q.x) < 0.35 and absf(q.z) < 0.75 and q.y > -0.05 and q.y < 1.66:
				return o
	return null


## is this place at the cart?
static func at_cart(p: Vector3) -> bool:
	return absf(p.x + 0.4) < 2.6 and absf(p.z + 0.1) < 1.25


## A piece goes from your hands to its place. Two may want the same one at once, so the host says who has it, like lay()
func put(id: int, slot: int, from: float) -> void:
	if kitchen.linked() and not kitchen.host():
		_please_put.rpc_id(1, id, slot, from)
	else:
		_grant_put(id, slot, from)


@rpc("any_peer", "reliable")
func _please_put(id: int, slot: int, from: float) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_grant_put(id, slot, from)


func _grant_put(id: int, slot: int, from: float) -> void:
	var it := kitchen.thing(id) as RoofPart
	if on and roof == LOOSE and it and slot == it.number() and stands[slot] == 0:
		act("put", [id, slot, from])


func _may_put(who: int, _id: int, _slot: int, _from: float) -> bool:
	return who == 1


func _do_put(_who: int, id: int, slot: int, from: float) -> void:
	kitchen.remove_item(id)
	stands[slot] = 1
	if slot == JourneyRoof.HOOD:
		hung = signf(from)
		pulled = 0.0
	_raise()
	_roof.lands(slot)
	if slot == JourneyRoof.SHELF and ground:
		kitchen.say("There is room on the shelf now. Press and hold a crate to lift it up there.")
	_look_in = 0.0
	_ready_yet()


## how the roof is now, for the eyes and the hands
func _raise() -> void:
	if _cloth:
		_cloth.queue_free()
		_cloth = null
	if roof == NONE:
		if _roof:
			_roof.queue_free()
			_roof = null
		for i: int in _outlines:
			_outlines[i].queue_free()
		_outlines.clear()
		return
	if _roof == null:
		_roof = JourneyRoof.new()
		_roof.transform = stand
		add_child(_roof)
	_roof.wears(stands, hung)
	_roof.pull(pulled, _roof.shown == 0.0)
	if hooped():                                             # over your head, so that nothing on the table is in its way
		_cloth = StaticBody3D.new()
		_cloth.name = "Cloth"
		_cloth.collision_layer = 1
		_cloth.collision_mask = 0
		_cloth.set_meta("cover", true)
		var c := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(2.0 * JourneyRoof.LONG + 0.06, 0.70, 2.0 * JourneyRoof.BENT + 0.16)
		c.shape = x
		c.position = Vector3(0, 2.08, OpenCart.PARKED.origin.z)
		_cloth.add_child(c)
		add_child(_cloth)


func _do_cover(_who: int, much: float) -> void:
	if not hooped():
		return
	pulled = minf(1.0, pulled + clampf(much, 0.0, 0.5))
	_roof.pull(pulled)
	if pulled >= 1.0:
		_raise()
		Sfx.play("whoosh", Vector3(0, 1.8, 0), 0.7, 0.9)
		Sfx.play("puff", Vector3(0, 1.8, 0), 0.8)
		Sfx.buzz(50)
		_ready_yet()


func _ready_yet() -> void:
	if not stands.has(0) and pulled >= 1.0:
		roof = DONE


# ------------------------------------------------------------ crates that found no room

## What came when the cart was full stands on the ground beside the shelf's place. There it stays, also when there is room: a cook lifts it over with both
## hands, input/jobs/journey_crate.gd. A sack or a jug one simply takes, and it belongs up there from then on. The host says which these are
const WAITS := JourneyRoof.RACK + Vector2(-0.99, 0.05)          # the first of them. The next ones further left, away from the cart
const LIFT := 1.5                            # seconds from the ground to its place
var ground := {}                             # what is in it -> its number in the row
var _lifts: Array = []                       # [what is in it, from, to, seconds]: on their way in somebody's hands
var _place_there: MeshInstance3D             # and where it would go, as long as somebody points at it
var _place_seen := -9


## for the pantry: where its n-th crate stands
func _stands(n: int) -> Dictionary:
	var what: String = pantry().stood[n]
	if n < room() and not ground.has(what):
		return {stands = _places()[n]}
	n = ground.get(what, n - room())
	var p := WAITS - Vector2(0.42 * (n % 4), 0.42 * (n / 4))
	return {under = 0, stands = stand * Transform3D(Basis(Vector3.UP, 0.12 * sin(n * 2.1 + 1.0)), Vector3(p.x, Clearing.high(p), p.y))}


func _who_waits() -> void:
	if not kitchen.host():
		return
	var all := pantry().stood
	var now := {}
	for what: String in ground:
		var it := pantry().sack(what)
		if what in all and (it and it.holders.is_empty() or pantry().crate(what)):      # a sack somebody has taken belongs on the shelf from now on
			now[what] = ground[what]
	for n in range(room(), all.size()):
		if all[n] and not now.has(all[n]):
			var i := 0
			while i in now.values():
				i += 1
			now[all[n]] = i
	if now != ground:
		act("ground", [now])


func _may_ground(who: int, _now: Dictionary) -> bool:
	return who == 1


func _do_ground(_who: int, now: Dictionary) -> void:
	ground = now.duplicate()
	_stuff = -1


## Which place on the cart or its shelf this waiting crate could have now, -1: none
func crate_goes(what: String) -> int:
	if not on or rolls() or not ground.has(what) or pantry().crate(what) == null or _lifts.any(func(l: Array) -> bool: return l[0] == what):
		return -1
	var n := pantry().stood.find(what)
	if n >= room():
		n = pantry().stood.find("")
	return n if n >= 0 and n < room() else -1


## somebody points at it: one sees where it will go
func crate_aim(what: String) -> void:
	if _place_there == null:
		_place_there = MeshInstance3D.new()
		_place_there.mesh = Pantry._box()
		_place_there.material_override = CampFire._here
		_place_there.layers = 2
		add_child(_place_there)
	_place_there.global_transform = _places()[crate_goes(what)]
	_place_there.visible = true
	_place_seen = Engine.get_process_frames()


func lift_crate(what: String) -> void:
	if kitchen.linked() and not kitchen.host():
		_please_lift.rpc_id(1, what)
	else:
		_grant_lift(what)


@rpc("any_peer", "reliable")
func _please_lift(what: String) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_grant_lift(what)


func _grant_lift(what: String) -> void:
	var n := crate_goes(what)
	if n >= 0:
		act("lift", [what, n])


func _may_lift(who: int, _what: String, _n: int) -> bool:
	return who == 1


func _do_lift(_who: int, what: String, n: int) -> void:
	var c := pantry().crate(what)
	if c == null or n >= _places().size():
		return
	var all := pantry().stood
	if all.find(what) >= 0:
		all[all.find(what)] = ""
	while all.size() <= n:
		all.append("")
	all[n] = what
	ground.erase(what)
	_lifts.append([what, c.transform, _places()[n], 0.0])
	Sfx.play("wood_tap", c.position, 0.5, 0.8)


## where it is, so long after both hands had it: up, over, and down
static func lifted(from: Transform3D, to: Transform3D, t: float) -> Transform3D:
	var k := clampf(t / LIFT, 0.0, 1.0)
	var o := from.origin.lerp(to.origin, smoothstep(0.30, 0.86, k))
	o.y = lerpf(lerpf(from.origin.y, to.origin.y + 0.09, smoothstep(0.0, 0.55, k)), to.origin.y, smoothstep(0.86, 1.0, k))
	o.z += 0.30 * smoothstep(0.05, 0.40, k) * (1.0 - smoothstep(0.55, 0.88, k))      # before you, not through the boards
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.2, 0.8, k))), o)


## the crate that is in somebody's hands, null: it has arrived
func crate_up(what: String) -> Variant:
	for l: Array in _lifts:
		if l[0] == what:
			return lifted(l[1], l[2], l[3])
	return null


func _lift_crates(dt: float) -> void:
	if _place_there and _place_seen < Engine.get_process_frames() - 1:
		_place_there.visible = false
	for l: Array in _lifts.duplicate():
		l[3] += dt
		var c := pantry().crate(l[0])
		if c:
			pantry().crate_to(c, lifted(l[1], l[2], l[3]), l[3] >= LIFT)
		if c == null or l[3] >= LIFT:
			_lifts.erase(l)
			_look_in = 0.0
			Sfx.play("wood_tap", l[2].origin, 0.6, 0.7)
