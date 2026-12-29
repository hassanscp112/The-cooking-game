class_name Journey
extends Acts
## The journey (Hassan, 2026-12-27: "the player starts with a cart ... only having the basic stuff for soup, a tripod and the ability to build campfire",
## "the cooking cart will not be available from the beginning"). The same camp and the same cooking as the endless game, but another cart.
##   Journey.on         is this a journey? False in the endless game: then nothing in this folder does anything
##   sets_out(kept)     the host begins one: from the first morning, or, with another version of the game, from what was kept
##   over()             back to the menu: everything is as in the endless game again
## A friend, or a saved table of the same version, gets here through unpack_first(), before everything else is laid out.

const TAIL := "tail"                         # the back board of the cart, as a table
const TAIL_AT := Vector2(-1.98, -0.17)
const AWAY := Vector3(200.0, -20.0, 0.0)     # what doesn't come along has to be somewhere
const LAMPS := [Vector3(-1.66, 1.93, 0.36), Vector3(1.66, 1.93, 0.36)]      # on two poles at the front corners
const GONE := [1, 2, 4, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19, 6011, 6012, 6013, 6014, 39861]      # the second pots and boards, cream, bread, nuts: they are for later
const TABLES := ["cutting", "stoves", "end_right"]
const SLATE := Vector3(-1.63, 1.30, 0.36)
const ROOM := 10                             # so many crates go on the open cart

static var on := false

var cart: OpenCart
var fire: CampFire
static var _fire: CampFire                    # the same, for whoever only asks whether it burns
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
	unpack(w)
	if fire.burns:                                           # it burned when one stopped
		fire._hearth().start()
	fire.mend()
	var ladle := kitchen.thing(5)
	if ladle:
		ladle.global_transform = ladle.home
		ladle.reset_physics_interpolation()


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
	return {on = on, fire = fire.pack(), roof = roof, pulled = pulled, loads = _loads()} if on else {on = false}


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
		for l: Array in w.get("loads", []):
			if kitchen.thing(l[0]) is JourneyLoad:
				(kitchen.thing(l[0]) as JourneyLoad).unpack(l[1])
		fire.unpack(w.get("fire", {}))
		_ladle()
		roof = w.get("roof", NONE)
		if w.has("roof_day") and roof != NONE:               # from when somebody built it at night: it is paid, so it is there
			roof = DONE
		pulled = w.get("pulled", 0.0)
		_raise()


# ------------------------------------------------------------ the other cart

func _dress() -> void:
	on = true
	var t := kitchen.tables[0]
	t.at = Vector2(OpenCart.PARKED.origin.x, OpenCart.PARKED.origin.z)
	t.half = OpenCart.HALF
	_laid = kitchen._laid.map(func(p: Array) -> Array: return p.duplicate())
	Joinery.light(land().night if land() else null)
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
		g.rod(Vector3(l.x, 0.45, l.z), l - Vector3(0, 0.11, 0), 0.022, 0.32)      # The lamp stands on top of it. A pole that went on up behind its two plates looked like a cross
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
	fire = CampFire.new()
	fire.name = "CampFire"
	fire.journey = self
	_fire = fire
	add_child(fire)
	_rain = JourneyRain.new()
	_rain.name = "Rain"
	_rain.journey = self
	add_child(_rain)
	_light(LAMPS)
	var slate := kitchen.get_node_or_null("Slate") as Node3D
	if slate:
		_slate = slate.transform
		slate.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), SLATE)


func _undress() -> void:
	carry(Transform3D.IDENTITY)
	on = false
	fire.leave()
	remove_child(fire)
	fire.queue_free()
	fire = null
	_fire = null
	remove_child(_rain)
	_rain.queue_free()
	roof = NONE
	_raise()
	for n in _straw:
		n.queue_free()
	_straw.clear()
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
	_light(Clearing.LAMPS.slice(0, 2))
	var slate := kitchen.get_node_or_null("Slate") as Node3D
	if slate:
		slate.transform = _slate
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


func _light(at: Array) -> void:
	Clearing.LANTERNS.assign(at)
	var here := land()
	for i in here.night._hung.size() if here else 0:
		here.night._hung[i].position = at[i]
	if here:
		here.night.key.look_at_from_position(Vector3(clampf(at[0].x, -0.78, 0.78), 2.15, 0.25), Vector3(-0.05, 0.9, 0.02), Vector3.RIGHT)
		if here.water:
			here.water._m.set_shader_parameter("lamps", PackedVector3Array(at))
	var i := 0
	for n in evening().get_children() if evening() else []:
		if n is Evening.Lamp:                                # four of them: two and two at the same place are fine
			n.position = at[i % 2] if on else Clearing.LAMPS[i]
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
	for piece: String in ["pot", "pot_2", "rest"]:
		if counter.here(piece):
			_firsts[piece] = counter.first(piece)
			var to := on_tail(-0.30, 0.10) if piece == "rest" else Transform3D(Basis(), AWAY + Vector3(0, 0, 3.0 if piece == "pot_2" else 0.0))
			counter.put(piece, to)
			counter._first[piece] = to
	for spot: String in TABLES:
		kitchen.take_table(spot)
	for l: Array in [[0, on_tail(0.20, -0.13, PI * 0.5)], [3, Places.on_counter("jug", 0.002)], [6, Transform3D(Basis(), Vector3(1.14, 1.002, -0.02))], [39860, Transform3D(Basis(), Vector3(0.66, 1.002, -0.13))]]:
		var it := kitchen.thing(l[0])
		if it == null:
			continue
		it.home = l[1]
		for p: Array in kitchen._laid:
			if p[1] == l[0]:
				p[2] = l[1]
		if all:
			it.global_transform = l[1]
			it.reset_physics_interpolation()


## a place on the back board: so far to the left of who works there, so far away from them
func on_tail(side: float, off: float, turn := 0.0) -> Transform3D:
	var p := TAIL_AT + Vector2(side, off).rotated(-PI * 0.5)
	return Transform3D(Basis(Vector3.UP, PI * 0.5 + turn), Vector3(p.x, OpenCart.TOP + (0.0 if side < 0.0 else 0.002), p.y))


# ------------------------------------------------------------ the fire, see campfire.gd

## does anybody come? Not to a cold camp
static func warm() -> bool:
	return not on or is_instance_valid(_fire) and _fire.burns and not _fire.packed


## as long as there is no pot over the fire its ladle lies on the cart
func _ladle() -> void:
	var it := kitchen.thing(5)
	if it == null:
		return
	var there := fire.up or fire.packed                      # it hangs over the fire, or travels with its ladle in it
	var leans := not there and it.holders.is_empty() and (it.inside is Hung or it.global_position.distance_to(fire.global_position) < 1.6 or it.global_position.y < -5.0)
	it.home = _in_pot(it) if there else Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, -PI / 2 + 0.08) * Basis.from_euler(Cards.all.ladle.lay * PI / 180.0), Vector3(-1.10, OpenCart.TOP + 0.052, 0.0))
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
	return pot.global_transform * pot.leaning(it, Vector3(1, 0, 0.8).normalized())


## what everybody has in their arms, by the number of the load
func _loads() -> Array:
	return fire.loads().map(func(l: JourneyLoad) -> Array: return [l.id, l.has.duplicate()])


## The first piece into two empty arms. Two may run over the same piece at once: each has it at first, then the host says whose it is
func _do_open(who: int, id: int, at: Transform3D, i: int) -> void:
	var it := kitchen.make("build_load", id, at) as JourneyLoad
	it.set_boss(who)
	_take(it, i)


func _do_scoop(_who: int, id: int, i: int) -> void:
	if kitchen.thing(id) is JourneyLoad:
		_take(kitchen.thing(id), i)


func _take(it: JourneyLoad, i: int) -> void:
	if i < 0 or i >= fire.gone.size():
		return
	if fire.gone[i] == 0:
		fire.take(i)
		it.add(i, fire)
	elif kitchen.host() and i not in it.has:
		var whose := 0                                       # 0: it is in the fire already
		for l in fire.loads():
			if i in l.has:
				whose = l.id
		act.call_deferred("owner", [i, whose])


func _may_owner(who: int, _i: int, _id: int) -> bool:
	return who == 1


func _do_owner(_who: int, i: int, id: int) -> void:
	for l in fire.loads():
		if l.id != id and i in l.has:
			l.lose(i)
		elif l.id == id and i not in l.has:
			l.add(i)


## What one carries goes into the fire place. Which piece comes to lie where depends on who was first, so here the host says when it happens
func throw_in(what: String, id: int) -> void:
	if kitchen.linked() and not kitchen.host():
		_please.rpc_id(1, what, id)
	else:
		_thrown(what, id)


@rpc("any_peer", "reliable")
func _please(what: String, id: int) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_thrown(what, id)


func _thrown(what: String, id: int) -> void:
	var it := kitchen.thing(id)
	if not on or fire.complete():
		return
	if what == "lay" and it is JourneyLoad:
		act("lay", [id, (it as JourneyLoad).has.duplicate()])
	elif what == "wood" and it is Armful:
		act("wood", [id])


func _may_lay(who: int, _id: int, _has: PackedByteArray) -> bool:
	return who == 1


func _do_lay(_who: int, id: int, has: PackedByteArray) -> void:
	var it := kitchen.thing(id) as JourneyLoad
	var all := []
	if it:
		it.unpack(has)
	for n in has.size():
		all.append([has[n], CampFire.scatter()[has[n]].kind, it.skin.global_transform * it.spot(n) if it else fire.global_transform])
	kitchen.remove_item(id)
	fire.throw_in(all)


## firewood somebody has gathered in the forest does it too
func _may_wood(who: int, _id: int) -> bool:
	return who == 1


func _do_wood(_who: int, id: int) -> void:
	var a := kitchen.thing(id) as Armful
	var need := {stick = fire.missing("stick"), log = fire.missing("log")}
	var all := []
	while a and not a.parts.is_empty():
		var kind := "stick" if a.parts[-1].twig else "log"
		if need[kind] <= 0:
			break
		need[kind] -= 1
		all.append([-1, kind, a.skin.global_transform * a.place(a.parts.size() - 1)])
		(kitchen.get_node("Woods") as Woods).pop(a)
	fire.throw_in(all)


## with something in both arms one only has to run: what lies in the way comes along
func _scoop(dt: float) -> void:
	_scoop_in -= dt
	var me := kitchen.my_cook()
	if _scoop_in > 0.0 or me == null or fire.complete():
		return
	for h in me.hands:
		var it := h.held as JourneyLoad
		if it and not it.full():
			var i := fire.near(Vector3(me.place.x, 0, me.place.y), ARMS)
			if i >= 0:
				act("scoop", [it.id, i])
				_scoop_in = 0.055
			return


const ARMS := 1.05                           # so near one has to come
var _scoop_in := 0.0


func _do_strike(_who: int, much: float, at: Vector3) -> void:
	fire.strike(clampf(much, 0.0, 1.0), at)


func _process(dt: float) -> void:
	if not on:
		return
	if fire.up != _was_up:
		_was_up = fire.up
		_ladle()
	_hint(dt)
	_scoop(dt)
	_offer()
	_load(dt)


var _was_up := false
var _step := -1                              # how far the fire was when we last looked
var _idle := 0.0                             # and how long nothing has gone on since


## The first fire: only somebody who stands there and doesn't know gets a line. The little picture of the motion says the rest
func _hint(dt: float) -> void:
	var step := 9 if fire.burns and fire.up else 2 if fire.burns else 1 if fire.complete() else 0
	if step != _step:
		_idle = 0.0
		_step = step
	var was := _idle
	_idle += dt
	var late := 3.0 if step == 0 else 9.0
	if was >= late or _idle < late or not kitchen.my_cook() or kitchen.my_cook().hands.any(func(h: Hand) -> bool: return h.held is JourneyLoad):
		return
	var main := kitchen.get_parent()
	if step < 9 and "hud" in main:
		main.hud.toast(["The camp is cold. Pick up a stone and run, the rest comes along.", "It is all there. Strike two stones over it.", "The poles are still on the ground."][step], 6.0)


# ------------------------------------------------------------ on the road

## The cart with everything on it, moved by `pose` from where it stands parked. IDENTITY: it is parked again, and all is as it was.
## The travel part calls it every frame while it rolls. What lies on it is held fast until then; what stands beside it stays behind
func carry(pose: Transform3D, late := false) -> void:
	if not on or pose == Transform3D.IDENTITY and _rides.is_empty():
		return
	if _rides.is_empty():
		_rides = _riders(pose if late else Transform3D.IDENTITY)
	for r: Array in _rides:
		if is_instance_valid(r[0]):
			(r[0] as Node3D).global_transform = pose * (r[1] as Transform3D)
	if pose == Transform3D.IDENTITY:
		for r: Array in _rides:
			if is_instance_valid(r[0]):
				if r[0] is Item:
					r[0].on_the_road = false
					r[0].settle()
				else:
					r[0].physics_interpolation_mode = r[2]
				(r[0] as Node3D).reset_physics_interpolation()
		_rides.clear()


func rolls() -> bool:
	return not _rides.is_empty()


var _rides: Array[Array] = []                # [node, where it is when parked]


## `pose`: where the things are already when we first hear of them (`late`: we came while it was on the road)
func _riders(pose: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	var all: Array[Node] = [cart, _body, _poles, _roof, kitchen.get_node_or_null("Slate")]
	for n in kitchen.find_children("*", "HungBook", true, false):
		all.append(n)
	var here := land()
	if here:
		all.append_array(here.night._hung)
	for n in evening().get_children() if evening() else []:
		if n is Evening.Lamp:
			all.append(n)
	for c in pantry().crates:
		if _aboard(c.global_position):
			all.append(c)
	for n in all:
		if n is Node3D and not out.any(func(r: Array) -> bool: return r[0] == n):
			out.append([n, (n as Node3D).global_transform, n.physics_interpolation_mode])
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # drawn exactly where it is put, every frame
	var back := pose.affine_inverse()
	for it in kitchen.items:
		var parked := it.global_transform
		parked = back * parked
		if it is TravelGear or it is Hung:                  # they say themselves where they are, see travel/gear.gd
			continue
		if it.holders.is_empty() and _aboard(parked.origin):
			out.append([it, parked])
			it.on_the_road = true
			it.settle()
	return out


static func _aboard(p: Vector3) -> bool:
	return p.y > OpenCart.TOP - 0.45 and p.y < 2.6 and absf(p.z - OpenCart.PARKED.origin.z) < 0.95 and p.x > -2.80 and p.x < 2.55


# ------------------------------------------------------------ what it carries

func room() -> int:
	return maxi(0, all_room() - stuff())


## with all that is on it: the first cart has ten places, its roof brings six more
func all_room() -> int:
	return ROOM + (JourneyRoof.places().size() if roofed() else 0)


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
		out.append(cart.transform * p)
	if roofed():
		out.append_array(JourneyRoof.places())
	return out


## how full it is, and one sees it: the wheels lean, a pan dangles, and what doesn't fit waits beside it
func _load(dt: float) -> void:
	_look_in -= dt
	if _look_in > 0.0 or rolls():
		return
	_look_in = 0.5
	var key := stuff() * 100 + all_room()
	if key != _stuff:
		_stuff = key
		pantry().stand_again()
		for n in _straw:
			n.queue_free()
		_straw.clear()
		var at := _places()
		for i in range(room(), at.size()):                       # packed in straw
			var g := Grey.new()
			g.box(Vector3(0, 0.11, 0), Vector3(0.155, 0.11, 0.17), 0.46)
			for k in 9:
				g.leaf(Transform3D(Basis.from_euler(Vector3(0.6 * sin(k * 2.0), k * 1.9, 0.5)), Vector3(0.11 * sin(k * 2.3), 0.225, 0.12 * cos(k * 1.7))), 0.05, 0.62)
			var n := Node3D.new()
			n.name = "Straw_%d" % i
			g.show_on(n)
			n.transform = at[i]
			add_child(n)
			_straw.append(n)
	var on_it := pantry().stood.size()
	cart.sag(float(on_it + stuff()) / all_room())
	var too_many := on_it > room()
	if too_many and not _said_full and "hud" in kitchen.get_parent():
		kitchen.get_parent().hud.toast("The cart is full. What doesn't fit waits beside it.", 6.0)
	_said_full = too_many


const STUFF := {Tea = 1, Mortars = 1, Frying = 1, Manqal = 2, Bakery = 2, Dolma = 2, Seafood = 2}
var _straw: Array[Node3D] = []
var _stuff := -1
var _look_in := 0.0
var _said_full := false


# ------------------------------------------------------------ the cloth roof, see roof.gd

enum {NONE, ORDERED, HOOPS, DONE}            # nobody has ORDERED one any more
var roof := NONE
var pulled := 0.0                            # how far the cloth is over the hoops
var _rain: JourneyRain
var _roof: JourneyRoof
var _outline: MeshInstance3D
var _cloth: StaticBody3D


func roofed() -> bool:
	return on and roof == DONE


## the hoops stand, and the cloth waits for somebody who pulls it over them
func hooped() -> bool:
	return on and roof == HOOPS and _roof and _roof.settled()


## what rain doesn't reach
func dry() -> Array:
	return [Vector4.ZERO, JourneyRoof.DRY if roofed() and not rolls() else Vector4.ZERO]


## What the next traveler has on its back. The roof as soon as one has been rained on, and until then a place stays free for it
func next_gift(g: Gifts) -> String:
	if roof == NONE and JourneyRain.known(Day.number, Day.hour):
		return "roof" if g.slot_of("roof") < 0 else ""
	if g.slots.slice(0, Gifts.BY_ROAD).any(func(s: Dictionary) -> bool: return not s.is_empty()):
		return ""
	for id: String in ["cushions", "sack_8", "mittens"]:
		if id not in g.owned and g.slot_of(id) < 0:
			return id
	return ""


## as soon as its rope is cut one sees on the cart where it goes
func _offer() -> void:
	var g := evening().gifts if evening() else null
	var i := g.slot_of("roof") if g and roof == NONE and not rolls() else -1
	var show_: bool = i >= 0 and g.slots[i].how == "loose"
	if show_ == (_outline != null):
		if _outline:
			var it := kitchen.thing(Gifts.FIRST + i)
			Grey.ghost().set_shader_parameter("want", 1.0 if it and it.holders else 0.0)
		return
	if show_:
		_outline = JourneyRoof.outline()
		add_child(_outline)
	else:
		_outline.queue_free()
		_outline = null


## is this place at the cart?
static func at_cart(p: Vector3) -> bool:
	return absf(p.x + 0.2) < 2.8 and absf(p.z + 0.1) < 1.25


func _may_hoops(_who: int, id: int) -> bool:
	return roof == NONE and kitchen.thing(id) is JourneyKit


func _do_hoops(_who: int, id: int) -> void:
	var it := kitchen.thing(id)
	var g := evening().gifts
	if roof != NONE or it == null:
		return
	var from := it.global_transform
	kitchen.remove_item(id)
	var i := g.slot_of("roof")
	if i >= 0:
		g._take_away(i)
	if "roof" not in g.owned:
		g.owned.append("roof")
	roof = HOOPS
	pulled = 0.0
	_raise()
	_roof.comes_from(from, fire)


func _raise() -> void:
	if _roof:
		_roof.queue_free()
		_roof = null
	if _cloth:
		_cloth.queue_free()
		_cloth = null
	if _outline:
		_outline.queue_free()
		_outline = null
	if roof < HOOPS:
		return
	_roof = JourneyRoof.new()
	add_child(_roof)
	_roof.pull(pulled if roof == HOOPS else 1.0)
	var slate := kitchen.get_node_or_null("Slate") as Node3D
	if slate and not rolls():                                # the rack stands before its old place
		slate.position.z = SLATE.z - 0.52
	if roof == HOOPS:                                        # over your head, so that nothing on the table is in its way
		_cloth = StaticBody3D.new()
		_cloth.name = "Cloth"
		_cloth.collision_layer = 1
		_cloth.collision_mask = 0
		_cloth.set_meta("cover", true)
		var c := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(3.5, 0.62, 1.30)
		c.shape = x
		c.position = Vector3(0, 2.18, -0.17)
		_cloth.add_child(c)
		add_child(_cloth)


func _do_cover(_who: int, much: float) -> void:
	if roof != HOOPS:
		return
	_roof.at_once()
	pulled = minf(1.0, pulled + clampf(much, 0.0, 0.5))
	Sfx.play("rustle", _roof.edge(pulled, 0.0), 0.5, 0.75)
	_roof.pull(pulled)
	if pulled >= 1.0:
		roof = DONE
		_raise()
		_look_in = 0.0
		Sfx.play("whoosh", Vector3(0, 1.8, 0), 0.7, 0.9)
		Sfx.play("puff", Vector3(0, 1.8, 0), 0.8)
		fire._dust(Vector3(0, 2.0, -0.85), 30, 1.4)
		Sfx.buzz(50)


## for the pantry: where its n-th crate stands
func _stands(n: int) -> Dictionary:
	if n < room():
		return {stands = _places()[n]}
	n -= room()                                              # no room left: it waits beside the cart, on an empty crate
	var p := Vector2(2.35 + 0.42 * (n % 3), -1.25 - 0.36 * (n / 3))
	return {under = 1, stands = Transform3D(Basis(Vector3.UP, 0.12 * sin(n * 2.1)), Vector3(p.x, Clearing.high(p) + Pantry.EMPTY, p.y))}
