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
const ASKS := 0.1                                         # seconds
const SEE_IT := 1.7
const LOW := 0.36                                         # flames so low that somebody by the fire throws a stick on it,
const BY_GATE := 5.4                                     # metres: the leaves swing out towards those who come
const SWING := 1.3                                       # seconds
const COOK_BACK := 9.5                                   # metres: for a cook who runs home, see _cook_near
const AGAIN := 120.0                                     # but not more often than this
const STAYS := 60.0                                      # who has had soup waits so long for a glass of tea, or the other way round

## where one stands at the counter, and where a bowl goes back to. Seats and ways come from the camp, see paths.gd
static var PUT_Z: float:
	get:
		return Places.front("bowls")

const FAMILY := 0.28                                     # so many of the grown-ups bring a child along, if there is room for one
const TWO := 0.35                                        # and so many of those bring two, when there are cooks enough
const ELBOWS := 0.62                                     # a child and a stranger on one log
const SPLASH := 0.08                                     # a vessel less full than this isn't served: something ran in there while its neighbour was filled
enum {GOES, STAYS_ON, RESTS}                             # what somebody does after its meal: see _done

var seats := Paths.seats()
var kitchen: Kitchen
var who := {}                                            # number -> Traveler
var figure := Callable(Figure, "build")                  # kind -> its body
var next_kind := ""                                      # who comes next; empty: somebody who isn't here yet
var next_kids: Variant = null                            # and with whom: a list of kinds; null: whoever
var coming := false                                      # travelers come by themselves
var early := {}                                          # who sat here in the menu already (ui/title.gd) and stays when the cooking starts: numbers
var crowd := Crowd.new(self)                             # and when: with orders on, Evening asks it
var berth := Berth.new(self)                             # nobody goes through anybody
var _next := 1
var _wait := 6.0
var _fire_wait := 20.0
var _gates := []
var _gate_at := {}                                       # Gate -> the ground in its middle
var _ajar := {}                                          # Gate -> how far it has come, evenly
var _meals := {}                                         # number -> {bowl: whatever it got, how: it eats that, face, back: where the bowl goes at the end}
var _alone := {}                          # big trays: when a cook's hand was last near them
var _still := {}                                         # what a cook holds out: thing -> [where, how full, since when]
var _clock := 0.0
var _line: Array[int] = []                               # things there that are looked into next
var _asks := 0.0                                          # when the counter is looked at next
var _asked := {}                                         # number -> true while its hands are out
var _left := {}                                          # what somebody brought back half full, until a cook has had it in hand. The host's


func _boss() -> bool:
	return kitchen.host()


## orders, judging and coins (game/evening/), when it is on. Without it nobody orders or pays, and taste.gd says how it tastes
func _evening() -> Node:
	var e := kitchen.get_node_or_null("Evening")
	return e if e and e.on else null


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


## which ways the travelers go, see same_way.gd
@rpc("authority", "reliable")
func _ways(all: Array) -> void:
	berth.same.tidy()
	for p: Array in all:
		if who.has(p[0]) and is_instance_valid(who[p[0]]):
			berth.same.hears(who[p[0]], p)


## a friend has laid out everything, which takes some seconds: where are they now?
@rpc("any_peer", "reliable")
func _asks_ways() -> void:
	if _boss():
		_ways.rpc_id(multiplayer.get_remote_sender_id(), _all_ways())


func _all_ways() -> Array:
	return who.values().filter(func(t: Traveler) -> bool: return berth.trips.has(t) or berth.wishes.has(t)).map(berth.same.parcel)


# ------------------------------------------------------------ what the host decides

## The next number nobody has. `had`: this one is taken, in a game that was saved or at a friend's cart
func counted(had := -1) -> int:
	if had >= 0:
		_next = maxi(_next, had + 1)
		return had
	_next += 1
	return _next - 1


## `gift`: something big it brings on its back, a name Evening knows (see bundle)
func call_one(gift := "") -> int:
	var seat := free_seat()
	if seat < 0:
		return -1
	var n := counted()
	var kind := next_kind if next_kind else _somebody(gift != "")
	var small: Array = []
	if gift == "" and _owners(seat).is_empty():
		var kids := _kids_of(kind)
		if kids:
			var best := _family_seat(kids.size())
			small = _children(kids, best) if best >= 0 else []
			seat = best if small else seat
	_next += small.size()
	if small:
		_all(_family, [n, seat, kind, small])
	else:
		_all(_come, [n, seat, kind, gift])
	return n


## what kind of children it brings along this time
func _kids_of(kind: String) -> Array:
	var kinds: Array = []
	if next_kids is Array:
		kinds = next_kids
	elif next_kids == null and _may_bring() > 0 and randf() < FAMILY:
		var own: String = Figure.of(kind, "kid")
		kinds = [own if own else Figure.kids().pick_random()]
		if _may_bring() > 1 and randf() < TWO:
			kinds.append(kinds[0] if kind == "nest" else Figure.kids().filter(func(k: String) -> bool: return k != kinds[0]).pick_random())
	return kinds


## The seat with room for so many children beside it, and where they take the fewest seats away from others; -1: there is none
func _family_seat(kids: int) -> int:
	var best := -1
	var least := INF
	for i in seats.size():
		var sides := [1.0, -1.0].filter(_free_beside.bind(i)) if _all_free(i) else []
		if sides.is_empty():
			continue
		var taken := sides.map(func(along: float) -> int: return _crowded(Paths.small_seat(seats[i], along).at, i).size())
		taken.sort()
		var lost := 10.0 * maxi(0, kids - sides.size())
		for n: int in taken.slice(0, kids):
			lost += n
		if lost < least:
			least = lost
			best = i
	return best


## the seats so near to this place that nobody can sit there as well, but for this one
func _crowded(at: Vector3, but: int) -> Array:
	return range(seats.size()).filter(func(i: int) -> bool: return i != but and (seats[i].at as Vector3).distance_to(at) < ELBOWS)


## who comes along with it: [number, kind, at which hand, on which side of it on the log], ...
func _children(kinds: Array, seat: int) -> Array:
	var sides := [1.0, -1.0].filter(_free_beside.bind(seat))
	sides.shuffle()
	var out := []
	for i in mini(kinds.size(), sides.size()):
		out.append([_next + i, kinds[i], 1 - i, sides[i]])
	return out


## So many children. The first one of a new game comes alone, and one family at a time is enough for a single cook
func _may_bring() -> int:
	var e := _evening()
	if e and e.today.meals == 0 and Day.number <= 1:
		return 0
	var room := maxi(1, kitchen.cooks.size() - 1) - who.values().filter(func(t: Traveler) -> bool: return t is Little and t.state not in ["leaving", "away"]).size()
	return clampi(room, 0, e.may_bring() if e else 2)


## nobody sits so near that the child would be half on their knees
func _free_beside(along: float, seat: int) -> bool:
	var s := Paths.small_seat(seats[seat], along)
	if not _crowded(s.at, seat).all(_all_free):
		return false
	return Paths.fits_on(s) and not _cook_on(s.on) and not who.values().any(func(t: Traveler) -> bool: return t is Little and t.state not in ["leaving", "away"] and (t.seat_spot.on as Vector3).distance_to(s.on) < 0.42)


## not the same twice at one fire, as long as there are enough different ones
func _somebody(strong := false) -> String:
	var all := Figure.travelers().filter(func(k: String) -> bool: return Figure.of(k, "carries") or not strong)
	var others := all.filter(func(k: String) -> bool: return not who.values().any(func(t: Traveler) -> bool: return t.kind == k))
	return (others if others else all).pick_random()


## The first one nobody has. If there is none, one whose owner has its food already: whoever sets off now is here when it gets up, and if
## not, it waits at the counter (Traveler._until_free)
func free_seat() -> int:
	var soon := -1
	for i in seats.size():
		if _cook_on(seats[i].at - Paths.dir_of(seats[i]) * Body.BEHIND):
			continue
		var on := _owners(i)
		if on.is_empty():
			return i
		if soon < 0 and on.size() == 1 and _evening() and on[0].state in ["tasting", "tasted", "settling", "eating", "done"] and family(on[0]).size() == 1:
			soon = i
	return soon


func _all_free(seat: int) -> bool:
	return _owners(seat).is_empty() and not _cook_on(seats[seat].at - Paths.dir_of(seats[seat]) * Body.BEHIND)


## Those a seat belongs to, and a child so near beside it that there is no room for anybody else. The way out is long, and who only brings
## its bowl back doesn't need it any more
func _owners(seat: int) -> Array:
	return who.values().filter(func(t: Traveler) -> bool: return (t.seat_no == seat or t is Little and _sits_half_on(t, seat)) and not t.goes and t.state not in ["leaving", "away"])


func _sits_half_on(t: Traveler, seat: int) -> bool:
	return t.seat_spot and (not is_instance_valid(t.big) or t.big.seat_no != seat) and (seats[seat].at as Vector3).distance_to(t.seat_spot.at) < ELBOWS


## somebody who came earlier is still on the seat of this one
func _on_its_seat(t: Traveler) -> bool:
	return t.seat_no >= 0 and _owners(t.seat_no).any(func(o: Traveler) -> bool: return o.number < t.number)


## a cook sits there, see yum/
func _cook_on(place: Vector3) -> bool:
	return kitchen.who("cook_near").any(func(p: Node) -> bool: return p.cook_near(place, 0.42))


func _process(dt: float) -> void:
	_keep_bowls()
	_mind_gates(dt)
	Paths.avoid(kitchen.blocks, kitchen.tables)
	berth.tick(dt)
	if not _boss():
		return
	if kitchen.linked() and multiplayer.get_peers():
		var ways := berth.same.news()
		if ways:
			_ways.rpc(ways)
	else:
		berth.same.quiet()
	if coming:
		_wait -= dt
		if _wait <= 0.0:
			_wait = randf_range(14.0, 30.0)
			call_one()
	_mind_fire(dt)
	_clock += dt
	var asks := _clock >= _asks                              # what stands there for them: all things are gone through now and then,
	var trays: Array[Item] = []                              # and one a frame is looked into, or it takes too long
	if asks:
		_asks = _clock + ASKS
		trays = kitchen.items.filter(Feast.is_for)
		_mind_trays(trays)
		if _line.is_empty() and who.values().any(func(t: Traveler) -> bool: return t.state == "waiting"):
			_line = _on_counter()
	var next: Item = null
	while _line and next == null:
		var it := kitchen.thing(_line.pop_front())
		if it and _stands_there(it) and _good(it) and not _in_store(it):
			next = it
		elif it:
			break
	for id: int in _left.keys():
		var it := kitchen.thing(id)
		if it == null or it.holders:
			_left.erase(id)
	for n: int in who.keys():
		var t: Traveler = who[n]
		if _open_to(t) and _hand_over(n):
			continue
		if t.state == "waiting" and not _meals.has(n):
			if next and next.kind not in t.had and (_evening() == null or _evening().meant_for(n, next)):
				_meals[n] = {bowl = next.id}
				_all(_fetch, [n, next.id])
				next = null
			elif asks and _gathers(n, trays):
				pass
			elif t.stays > 0.0:
				t.stays -= dt
				if t.stays <= 0.0:
					_all(_go, [n])


## Both gates of the road open for whoever comes near and shut again behind them. For everything in the group "passes" (a Node3D),
## also a horse; every device does it by itself
func _mind_gates(dt: float) -> void:
	if _gates.is_empty():
		for c in kitchen.get_parent().get_children():
			if c is Clearing:
				_gates = c.gates.values()
				for g: Dictionary in Clearing.camp().gates:
					_gate_at[c.gates[g.name]] = Vector3(g.at[0], 0, g.at[2])
	var all := get_tree().get_nodes_in_group("passes")
	for g: Gate in _gates:
		var to := float(all.any(func(n: Node3D) -> bool: return (n.global_position * Vector3(1, 0, 1)).distance_to(_gate_at[g]) < BY_GATE) or g.for_cooks and _cook_near(g))
		var now: float = _ajar.get(g, 0.0)
		if now == to:
			continue
		if now == 1.0 - to:
			Sfx.play("gate", _gate_at[g] + Vector3(0, 1.5, 0), 1.0)
		_ajar[g] = move_toward(now, to, dt / SWING)
		g.open = smoothstep(0.0, 1.0, _ajar[g])


## a cook is on the way to the village or comes back from it. They run, and coming back the leaves swing towards them, so it opens sooner than for travelers
func _cook_near(g: Gate) -> bool:
	var at := Vector2(_gate_at[g].x, _gate_at[g].z)
	return kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(at) < (COOK_BACK if VillageLand.ahead(c.place) > 0.0 else BY_GATE) + (absf(c.rides.v) * 1.2 if c.rides else 0.0))


## the fire (game/fire/, when it is there) is low, and somebody sits beside it and has nothing to do
func _mind_fire(dt: float) -> void:
	_fire_wait -= dt
	if _fire_wait > 0.0:
		return
	_fire_wait = 2.0
	var f := _fire()
	if f == null or f.camp.flame >= LOW:
		return
	var free := who.keys().filter(func(n: int) -> bool: return who[n].state == "waiting" and who[n].sitting >= 1.0 and not who[n] is Little and not who[n].asleep and not _meals.has(n) and not _asked.has(n))
	if free:
		_fire_wait = AGAIN
		_all(_stoke, [free.pick_random(), randi() % 1000])


func _fire() -> Node:
	var f := kitchen.get_node_or_null("Fire")
	return f if f and f.has_method("gift") else null


@rpc("authority", "reliable")
func _stoke(n: int, stick: int) -> void:
	if who.has(n) and _fire():
		who[n].stoke(_twig(stick))


## the same kind of branch as the fire takes, see wood/timber.gd
func _twig(n: int) -> Node3D:
	var out := MeshInstance3D.new()
	if ResourceLoader.exists("res://wood/timber.gd"):
		var t: RefCounted = load("res://wood/timber.gd").whole(n, 0.026, 0.42, true)
		out.mesh = t.mesh(t.middle())
		out.material_override = load("res://wood/wood_piece.gd").paint()
	return out


## what a traveler has in its hands belongs to nobody at the table
func _keep_bowls() -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	for n: int in who:
		var t: Traveler = who[n]
		var b := t.bowl
		if t.feast and _meals.get(n, {}).has("tray"):        # somebody carries the whole tray away
			var tray: Variant = t.feast.tray
			if not is_instance_valid(tray) or tray.holders or tray.global_position.distance_to(t.feast.get_or_add("was", tray.global_position)) > 0.15:
				_meals.erase(n)
				t.robbed()
			continue
		if not t._holding and t.state in ["fetching", "at_counter"] and _meals.get(n, {}).has("bowl") and kitchen.thing(_meals[n].bowl) == null:
			_meals.erase(n)                                      # it is gone before it was there
			t.robbed()
			continue
		if not t._holding or not is_instance_valid(b):
			continue
		if b.holders:                                        # taken back!
			for o in b.cargo:
				o.set_boss(b.boss)
			if _boss() and Ware.eaten(b) > 0.0:
				_all(_bitten, [b.id, Ware.eaten(b)])
			if t.state in ["returning", "giving"]:
				t.relieved()                                        # it wanted to bring it back anyway
			else:
				t.robbed()
				_meals.erase(n)
			continue
		if b.boss != NOBODY:
			b.set_boss(NOBODY)
		if soup and soup.has_method("calm"):                 # what it tips goes into the hood, not over its chest
			soup.calm(b, 0.2)


func food_in(b: Item) -> Dictionary:
	var out := _wet_in(b).duplicate()
	var drops: bool = out.get("amount", 1.0) < SPLASH
	if drops:
		out = {}
	if out.is_empty() and b.cargo.is_empty() and kitchen.riders(b).is_empty():
		var dish := {} if Ware.eaten(b) > 0.95 else Dish.of(kitchen, b)          # rice, dolma: not things of their own, their part knows of them
		if drops and dish.get("what", "") == "soup":
			return {}
		if dish:
			return {amount = 1.0 - Ware.eaten(b), parts = dish.kinds, alone = true}
		return {} if Ware.eaten(b) > 0.95 or b.card.solid[0].has("wall") else {amount = 1.0 - Ware.eaten(b), parts = {b.kind: 1.0}, alone = true}
	var parts: Dictionary = out.get("parts", {}).duplicate()
	for o in kitchen.riders(b) if b.cargo.is_empty() else b.cargo:
		if o.card.solid[0].has("wall"):                      # a bowl in a bowl is a pile of clean dishes and no meal
			continue
		parts[o.kind] = parts.get(o.kind, 0.0) + 0.2
	if parts:
		out.parts = parts
	if parts.has("tea"):                                     # needs nothing else in it
		out.alone = true
	return out


func _wet_in(b: Item) -> Dictionary:
	var soup := kitchen.get_node_or_null("Liquids")
	return soup.taste(b) if soup and soup.has_method("taste") else {}


func _taken(b: Item) -> bool:
	return _meals.values().any(func(m: Dictionary) -> bool: return m.get("bowl", -1) == b.id)


## it can be eaten, nobody has it yet, and this one hasn't had the same already
func _for(t: Traveler, it: Item) -> bool:
	return it.kind not in t.had and _good(it)


func _good(it: Item) -> bool:
	return Ware.can(it) and not Feast.is_for(it) and not _taken(it) and Ware.eaten(it) == 0.0 and not food_in(it).is_empty()


## bowls, glasses, breads that stand on the fire's side of the counter, by their numbers
func _on_counter() -> Array[int]:
	var out: Array[int] = []
	for it in kitchen.items:
		if _stands_there(it) and Ware.can(it):
			out.append(it.id)
	return out


func _stands_there(it: Item) -> bool:
	var p := it.position
	return p.z > Places.front("served") and p.y > 0.9 and absf(p.x) < Kitchen.TABLE.x - 0.37 and it.quiet > 0.35 and it.holders.is_empty() and it.inside == null and it.carrier == null and (it.basis.y.y > 0.9 or it is Food) and not _left.has(it.id)


## a loaf in the bread basket isn't served
func _in_store(it: Item) -> bool:
	return Ware.of(it).how == "bite" and kitchen.items.any(func(o: Item) -> bool: return o != it and o.card.solid[0].has("wall") and kitchen._lies_in(o, it))


## A big tray for all of them, and there is still room round it. `_alone`: since when no cook's hand has been near it
func _gathers(n: int, trays: Array[Item]) -> bool:
	for it in trays:
		if it.kind in who[n].had or not Feast.ready(kitchen, it):
			continue
		var there := _meals.values().filter(func(m: Dictionary) -> bool: return m.get("tray", -1) == it.id)
		if there.size() >= Feast.MOST or there.is_empty() and _clock - float(_alone.get(it.id, _clock)) < Feast.ALONE:
			continue
		var at := Feast.place(kitchen, it, there.map(func(m: Dictionary) -> Dictionary: return m.place), who[n].puppet.arm_length(), Figure.of(who[n].kind, "juts"))
		if at and who[n] is Little:                              # stands close to a low table, and can't have anything from a high one
			at = {at = at.at + Body.dir(at.yaw) * Feast.CLOSER, yaw = at.yaw, edge = at.edge - Feast.CLOSER, low = false} if at.low else {}
		if at:
			_all(_gather, [n, it.id, at])
			return true
	return false


func _mind_trays(trays: Array[Item]) -> void:
	for it in trays:
		if not _alone.has(it.id) or it.holders or Feast.hands_at(kitchen, it):
			_alone[it.id] = _clock


## Would this one take that thing out of a cook's hand now? Anything that can be eaten, or a tray with something for it on it.
## The same on every device
func wants(t: Traveler, it: Item) -> bool:
	return _open_to(t) and _of(it).any(func(o: Item) -> bool: return _for(t, o))


## and where: there it closes both hands round it, and then the cook's hand is empty. In the world; it moves with the traveler
func wants_at(t: Traveler, _it: Item = null) -> Vector3:
	return t.wants_at()


func _open_to(t: Traveler) -> bool:
	return not _meals.has(t.number) and (t.state in ["waiting", "helping"] or t.state == "coming" and (t.laid or _evening() == null) and t.visible)


func _of(it: Item) -> Array:
	return it.cargo + it.train if it.card.has("tray") else [it]


## a cook comes over with something in one hand, or with a tray full of glasses. It is taken when it is held still, not when it is
## only carried past or somebody still pours into it
func _hand_over(n: int) -> bool:
	var t: Traveler = who[n]
	var out := t.wants_at()
	var best: Item = null
	for it in kitchen.in_hands():
		if it.holders and _for_them(it, t):
			for o: Item in _of(it):
				var far := o.global_position.distance_to(out)
				if far < SEE_IT and (best == null or far < best.global_position.distance_to(out)) and _for(t, o):
					best = o
	if best == null:
		if _asked.has(n):
			_asked.erase(n)
			_all(_invite, [n, false])
		return false
	if t.state == "waiting" and not _asked.has(n):
		_asked[n] = true
		_all(_invite, [n, true])
	if t.reaches(best.global_position) and (best.global_basis.y.y > 0.85 or Ware.of(best).how == "bite") and _held_still(best):
		_asked.erase(n)
		_still.erase(best.id)
		_meals[n] = {bowl = best.id}
		_all(_accept, [n, best.id])
	return true


## a cook beside them on the log has dinner of their own on their knees. It is only for somebody else when the cook looks at them with it
func _for_them(it: Item, t: Traveler) -> bool:
	var c: Cook = it.holders[0].cook
	if c.on_log.is_empty():
		return true
	var to := t.global_position - c.head
	return absf(angle_difference(c.yaw, atan2(-to.x, -to.z))) < 0.45


func _held_still(it: Item) -> bool:
	var much: float = food_in(it).get("amount", 0.0)
	var was: Array = _still.get(it.id, [Vector3.INF, 0.0, 0.0])
	if it.global_position.distance_to(was[0]) > 0.05 or absf(much - was[1]) > 0.004:
		_still[it.id] = [it.global_position, much, _clock]
		return false
	return _clock - was[2] > 0.15


# ------------------------------------------------------------ what everybody plays

@rpc("authority", "reliable")
func _come(n: int, seat: int, kind: String, gift: String) -> void:
	_brings(_new(n, seat, kind), gift)
	_arrive(n, Paths.way_in().slice(1))


## `small`: see _children(). All of them start at once, hand in hand
@rpc("authority", "reliable")
func _family(n: int, seat: int, kind: String, small: Array) -> void:
	_new(n, seat, kind)
	for k: Array in small:
		_new_child(k[0], n, k[1], k[2], k[3])
	for m: int in [n] + small.map(func(k: Array) -> int: return k[0]):
		_arrive(m, Paths.way_in().slice(1))


func _new_child(n: int, parent: int, kind: String, hand: int, along: float) -> Traveler:
	var big: Traveler = who[parent]
	var t := _new(n, big.seat_no, kind if Figure.KINDS.has(kind) and Figure.of(kind, "child") else Figure.kids()[0], big)
	t.along = along
	t.hand = clampi(hand, 0, 1)
	t.belongs_on(-1, Paths.small_seat(seats[big.seat_no], along))      # a place of its own: no seat of the camp is taken by it
	var road := Paths.way_in()
	var a := Body.yaw_to(road[1] - road[0])
	_far_away(t, road[0] + Vector3(cos(a), 0, -sin(a)) * Puppet.SIGN[t.hand] * (t as Little).apart(), a)
	big.kids.append(t)
	return t


func _brings(t: Traveler, gift: String) -> void:
	var e := _evening()
	if gift and e:
		t.gift = gift
		if gift == "kitchen":                                # not on its back: a horse and a cart behind it
			(kitchen.get_node("Journey") as Journey).kitchen_cart.led_by(t)
		else:
			t.carry(e.bundle(gift), e.bundle_place.bind(gift))
		t.unloads.connect(func() -> void:
			t.gift = ""
			if _evening(): _evening().lay_bundle(gift))


func _arrive(n: int, way: Array) -> void:
	var e := _evening()
	if e and not who[n].laid:
		who[n].arrive(way, e.slip_place.bind(n), e.paper_of.bind(n))
	else:
		who[n].arrive(way)


func _new(n: int, seat: int, kind: String, parent: Traveler = null) -> Traveler:
	var t := Traveler.new(n) if parent == null else Little.new(n)
	t.big = parent
	t.parent = parent.number if parent else 0
	t.name = "Traveler_%d" % n
	t.add_to_group("passes")
	add_child(t)
	t.ground = Paths.height
	t.berth = berth
	if not Figure.KINDS.has(kind):                           # a friend with another version of the game
		kind = Figure.travelers()[0]
	t.dress(figure.call(kind), kind)
	t.fire = Clearing.CAMP + Vector3(0, 0.35, 0)
	t.cook = _nearest_cook.bind(t)
	t.taken = _on_its_seat.bind(t)
	t.belongs_on(seat, seats[seat])
	var road := Paths.way_in()
	_far_away(t, road[0], Body.yaw_to(road[1] - road[0]))
	who[n] = t
	t.took.connect(_on_took.bind(n))
	t.sip.connect(_on_sip.bind(n))
	t.swallowed.connect(_on_swallowed)
	t.finished.connect(_on_finished.bind(n))
	t.gathered.connect(_on_gathered.bind(n))
	t.pulls.connect(_on_pulls.bind(t))
	t.gone.connect(_on_gone.bind(n))
	t.lays.connect(func() -> void: if _evening(): _evening().lay_slip(n))
	t.pays.connect(func() -> void: if _evening(): _evening().lay_coins(n))
	t.spits.connect(_on_spits.bind(t))
	t.feeds.connect(func(from: Vector3) -> void: if _boss() and _fire(): _fire().gift(from))
	t.puffs.connect(func(smoke: bool) -> void:
		var out := t.global_basis * (t.puppet.neck * Vector3(0, 0, -1))
		add_child(Puff.new(t.global_transform * t.puppet.joint("head") + out * 0.16, out, smoke)))
	return t


## at the far end of the road
func _far_away(t: Traveler, p: Vector3, yaw: float) -> void:
	t.puppet.clothes.unseen = true
	t.stand_at(p, yaw)
	t.puppet.clothes.unseen = false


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
		who[n].fetch(it, it.global_position)


@rpc("authority", "reliable")
func _gather(n: int, id: int, place: Dictionary) -> void:
	var it := kitchen.thing(id)
	if who.has(n) and it:
		_meals[n] = {tray = id, how = "share", place = place}
		Feast.come(who[n], it, place, Feast.food.bind(kitchen, it))


## at its place round the tray: the host asks how it tastes
func _on_gathered(n: int) -> void:
	var it := kitchen.thing(_meals.get(n, {}).get("tray", -1))
	if not _boss() or it == null:
		return
	var dish := Dish.of(kitchen, it)
	var says: Dictionary = _evening().judge(n, it) if _evening() else {}
	if says.is_empty():
		var face := Taste.face_for({amount = 1.0, alone = true, parts = dish.get("kinds", {})})
		says = {face = face, eats = Taste.eats(face)}
	served.emit(dish)
	_all(_taste, [n, says.face, "share", says.eats, says.get("why", "") == "minds"])


func _on_pulls(place: Vector2, t: Traveler) -> void:
	var it: Variant = t.feast.get("tray")
	if _boss() and is_instance_valid(it) and Feast.food(kitchen, it):
		Feast.part(kitchen, it).bite(Feast.food(kitchen, it), place, Feast.WIDE)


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
	if it.inside:                                            # or from the tray it stood on
		it.inside.cargo.erase(it)
		it.inside = null
	it.ride(null)
	it.set_boss(NOBODY)
	it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for o in full:
		o.set_boss(NOBODY)
	it.empty_out()
	it.fill(full)
	if _boss():
		var dish := food_in(it)
		var says := {face = Taste.face_for(dish), eats = Taste.eats(Taste.face_for(dish))}
		if _evening():
			says = _evening().judge(n, it)
		served.emit(dish)
		var how: String = Ware.of(it).how
		if how == "sip" and _wet_in(it).get("amount", 0.0) < 0.05 and food_in(it):
			how = "scoop"                                        # only pieces: nobody can drink that
		_all(_taste, [n, says.face, how, says.eats, says.get("why", "") == "minds", berth.is_wanted(who[n])])


## `away`: others want its place at the counter, so it takes the first bite on its log
@rpc("authority", "reliable")
func _taste(n: int, face: String, how: String, eats: String, minds: bool, away := false) -> void:
	if not who.has(n) or not face in Face.FACES:
		return
	var t: Traveler = who[n]
	if _meals.has(n):
		_meals[n].face = face
		_meals[n].how = how
		_meals[n].eats = eats
		_meals[n].minds = minds
		_meals[n].away = away
	if how == "share":
		tasted.emit(n, face)
		Feast.tastes(t, face, eats, minds)
		return
	if not t._holding:                                       # the news was quicker than the hands
		await t.took
	t.taste(face, how, eats, minds, away)
	tasted.emit(n, face)


func _on_sip(part: float, n: int) -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	if _boss() and soup and soup.has_method("drink") and who[n].bowl:
		soup.drink(who[n].bowl, part)                            # tells the others by itself


## what it can't eat goes to the side in a few drops, or crumbs
func _on_spits(t: Traveler) -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	if soup == null or not soup.get("drops"):
		return
	var c: Color = t.ware.get("lump", Color(0.42, 0.28, 0.16))
	if t.how == "sip" and is_instance_valid(t.bowl) and soup.brews.has(t.bowl.id):
		c = soup.brews[t.bowl.id].colour()
	var out := t.global_basis * (t.puppet.neck * Vector3(0, -0.05, -1)).normalized()
	var from := t.global_transform * t.puppet.joint("head") + out * 0.15
	for i in 9:
		var wide := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 0.32
		soup.drops.drop(from, (out + wide) * randf_range(1.0, 2.0) + Vector3.UP * 0.6, randf_range(0.004, 0.009), c)


func _on_swallowed(bits: Array) -> void:
	if _boss():
		for o: Variant in bits:
			if is_instance_valid(o):
				kitchen.vanish(o)


## it has tasted (and goes on eating, or not at all), or it has had enough
func _on_finished(what: String, n: int) -> void:
	if not _boss():
		return
	var t: Traveler = who[n]
	if what in ["empty", "half"] and _meals.get(n, {}).has("tray") or t.eats == "spits" and _meals.get(n, {}).has("tray"):
		var it := kitchen.thing(_meals[n].tray)
		if it:
			t.had.append(it.kind)
		_all(_done, [n, 0.0, what == "empty", _and_then(t, what == "empty")])
	elif what in ["empty", "half"] or t.eats == "spits":
		var it := kitchen.thing(_meals.get(n, {}).get("bowl", -1))
		if it:
			t.had.append(it.kind)
			if what != "empty":
				_left[it.id] = true
		_all(_done, [n, _free_place(n), what == "empty", _and_then(t, what == "empty")])
	else:
		_all(_settle, [n, t.sitting > 0.5, range(seats.size()).all(func(i: int) -> bool: return not _owners(i).is_empty())])


## A family stays together: who has eaten sits by the fire until the last one has, and then they all go home
func _and_then(t: Traveler, liked: bool) -> int:
	var all := family(t)
	if all.size() > 1:
		t.fed = true
		return GOES if all.all(func(o: Traveler) -> bool: return o.fed) else RESTS
	return STAYS_ON if liked and _more_for(t) and _owners(t.seat_no).size() < 2 else GOES


## a traveler and all who belong to it, the parent first
func family(t: Traveler) -> Array:
	var first := t.big if is_instance_valid(t.big) else t
	return [first] + first.here()


## somebody makes tea, and this one hasn't had any: it stays a while. The same for soup after a tea
func _more_for(t: Traveler) -> bool:
	if t.had.size() > 1:
		return false
	for it in kitchen.items:
		if it.kind in ["glass", "quri"] and "glass" not in t.had and _wet_in(it).get("parts", {}).get("tea", 0.0) > 0.0 and not _taken(it):
			return true
	return t.had == ["glass"]


@rpc("authority", "reliable")
func _go(n: int) -> void:
	if who.has(n):
		who[n].leave(Paths.way_out())


## what a cook got back half eaten is as long for everybody
@rpc("authority", "reliable")
func _bitten(id: int, share: float) -> void:
	var it := kitchen.thing(id)
	if it:
		Ware.bite_off(it, share)


## where they are, x and z, how far a cook keeps away from their middle, and how high the top of the hood is: core/stride.gd, input/flat_hands.gd
func people() -> PackedVector4Array:
	var out := PackedVector4Array()
	for t: Variant in who.values():
		if is_instance_valid(t) and t.visible:
			out.append(Vector4(t.global_position.x, t.global_position.z, 0.54, t.top()))
	return out


## somebody on its way with a slip finds no room at the counter: may it lay it somewhere else? See Evening.other_spot
func other_slip(t: Traveler, fits: Callable) -> float:
	var e := _evening()
	return e.other_spot(t.number, fits) if e and _boss() and t.state == "coming" and not t.laid else INF


## a free spot on the fire's side of the counter where the cook sees it, the nearest to where it is
func _free_place(n: int) -> float:
	var t: Traveler = who[n]
	var near := _evening().slip_place(n).origin.x as float if _evening() else t.spot.x      # beside its own slip
	var best := 0.5
	var least := INF
	for i in 9:
		var x := -1.0 + 0.25 * i
		var far := absf(x - near)
		for it in kitchen.items:
			var p := it.global_position
			if it != t.bowl and p.y > 0.9 and Vector2(p.x - x, p.z - PUT_Z).length() < 0.24:
				far += 5.0
			elif it != t.bowl and p.y > 0.9 and absf(p.x - x) < 0.21 and p.z < PUT_Z and it.skin.mesh and it.skin.mesh.get_aabb().size.y > 0.15:      # (the tripod in a cook's hands has several)
				far += 2.0                                      # behind a jug or the pot no cook would find it
		for m: int in _meals:
			if m != n and _meals[m].has("back") and absf(_meals[m].back - x) < 0.6:
				far += 3.0
		if absf(x - near) > Berth.REACH:                         # it couldn't pay from there, and would need a second place at the counter
			far += 1.0
		if far < least:
			least = far
			best = x
	return best


## `brisk`: every seat is taken, somebody may be waiting for this one
@rpc("authority", "reliable")
func _settle(n: int, sits: bool, brisk: bool) -> void:
	if not who.has(n):
		return
	_sure(n).brisk = brisk
	if sits:
		who[n].eat_up()
	else:
		who[n].settle_down()


## a device that fell behind may not have come to the taking yet: it has the bowl now
func _sure(n: int) -> Traveler:
	var t: Traveler = who[n]
	var it := kitchen.thing(_meals.get(n, {}).get("bowl", -1))
	if not t._holding and it:
		t.catch_up(it, _meals[n].get("how", ""))
	return t


## the bowl goes back to the counter, at `x`, and the traveler down the road, or back to the fire if it `stays`
@rpc("authority", "reliable")
func _done(n: int, x: float, all_eaten: bool, stays: int) -> void:
	if not who.has(n):
		return
	who[n].goes = stays == GOES                              # whoever sets off now finds its seat free
	who[n].say_it()
	if who[n].state in ["settling", "eating"]:   # it is a little behind here, for a friend who came late: only its face
		who[n]._show(Moods.last(who[n]))
	if _meals.get(n, {}).has("tray"):                        # the tray stays, only its place is free again
		_meals.erase(n)
		await Feast.ends(who[n])
		if who.has(n) and who[n].state == "gave":
			_what_now(who[n], stays)
		return
	if all_eaten and _meals.get(n, {}).get("how", "") == "bite":      # there is nothing left to bring back
		if who[n]._holding:
			who[n].relieved()
		kitchen.remove_item(_meals[n].bowl)
		_meals.erase(n)
		_what_now(who[n], stays)
		return
	var t := _sure(n)
	var b := t.bowl
	if _meals.has(n):
		_meals[n].back = x
	if b and all_eaten:
		for o in b.cargo.duplicate():
			kitchen.remove_item(o.id)
	var place := Vector3(x, Traveler.COUNTER + 0.002 + (Ware.below(b) if b else 0.0), PUT_Z)
	t.bring_back(place)
	while is_instance_valid(t) and (t._holding or t.state == "giving"):      # a child lets go first and then climbs down
		await get_tree().process_frame
	if not is_instance_valid(t) or t.state != "gave":        # somebody took it out of its hands
		return
	if is_instance_valid(b) and b.holders.is_empty():
		_ours_again(b)
	_meals.erase(n)
	_what_now(t, stays)


const STILL_EATS: Array[String] = ["tasting", "tasted", "settling", "eating"]

func _what_now(t: Traveler, stays: int) -> void:
	await get_tree().create_timer(0.35).timeout
	var secs := 0.0
	while is_instance_valid(t) and t.state in STILL_EATS and secs < 20.0:      # for a friend who has come late it is a little behind
		await get_tree().process_frame
		secs += get_process_delta_time()
	if not is_instance_valid(t) or t.state not in ["gave", "done"]:
		return
	var e := _evening()
	if e and e.coins_in(t.number) > 0:
		t.pay(e.coins_place.bind(t.number))
		while is_instance_valid(t) and t.state == "paying":
			await get_tree().process_frame
		if not is_instance_valid(t) or t.state != "paid":
			return
	if stays == STAYS_ON:
		t.stays = STAYS
		t.stay()
	elif stays == RESTS:
		t.rests = true
		t.stay()
	else:
		for o: Traveler in family(t):
			if o != t:
				_goes_too(o)
		t.leave(Paths.way_out())


## the last one of its family has eaten. On another device it may still be on its way back to the log
func _goes_too(t: Traveler) -> void:
	var secs := 0.0
	while is_instance_valid(t) and (t.state in STILL_EATS or t.state in ["done", "returning", "giving", "gave", "paying", "paid", "staying"]) and secs < 20.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
	if is_instance_valid(t) and t.state not in ["leaving", "away"]:
		t.leave(Paths.way_out())


func _ours_again(b: Item) -> void:
	if Ware.holds(b) or Plates.is_one(b):                    # it can be filled again
		b.remove_meta("eaten")
	var full := b.cargo.duplicate()
	b.empty_out()
	for o: Item in full:
		o.set_boss(1)
	b.set_boss(1)
	b.reset_physics_interpolation()


# ------------------------------------------------------------ the camp breaks up, see Journey.breaks_up()

const STILL_WAITS := ["together", "coming", "helping", "waiting", "resting", "staying"]

## The host asks this now and then while the carts get ready for the road. Whoever has no food, and none on its way, gets up and goes on along the road, a family
## together. Who has some eats up, a little quicker, brings the bowl back and pays as always
func goes_on() -> void:
	var there: Array[Item] = []
	for id in _on_counter():
		if _good(kitchen.thing(id)) and not _in_store(kitchen.thing(id)):
			there.append(kitchen.thing(id))
	for n: int in who.keys():
		var t: Traveler = who[n]
		if is_off(t) or is_instance_valid(t.big):
			continue
		var all := family(t)
		if all.all(func(o: Traveler) -> bool: return is_off(o) or _has_nothing(o, there)):
			_all(_goes_on, [n])
		elif all.any(func(o: Traveler) -> bool: return _meals.has(o.number) and not o.brisk):
			_all(_hurries, [n])


static func is_off(t: Traveler) -> bool:
	return t.state in ["leaving", "away"]


## nobody needs the counter any more
func nobody_left() -> bool:
	return who.values().all(is_off)


func _has_nothing(t: Traveler, there: Array[Item]) -> bool:
	if t.state not in STILL_WAITS or t.gift or t._holding or _meals.has(t.number) or _asked.has(t.number):      # the last one: a cook is just holding something out to it
		return false
	return not (t.state == "waiting" and there.any(func(it: Item) -> bool: return it.kind not in t.had and (_evening() == null or _evening().meant_for(t.number, it))))


@rpc("authority", "reliable")
func _hurries(n: int) -> void:
	for o: Traveler in family(who[n]) if who.has(n) else []:
		o.brisk = true


@rpc("authority", "reliable")
func _goes_on(n: int) -> void:
	if not who.has(n):
		return
	var way := Paths.way_on(who[n].spot)
	for o: Traveler in family(who[n]):                       # the big one first: the children look whether it goes, and take its hand
		if not is_off(o):
			o.goes = true
			o.goes_on = true
			if _evening():
				_evening().takes_back(o.number)
			o.leave(way)


func _on_gone(n: int) -> void:
	if is_instance_valid(who[n].big):
		who[n].big.kids.erase(who[n])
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
func pack() -> Dictionary:
	var out := []
	var bitten := {}
	for it in kitchen.items:
		if Ware.eaten(it) > 0.0:
			bitten[it.id] = Ware.eaten(it)
	for n: int in who:
		var t: Traveler = who[n]
		out.append([n, t.seat_no, t.state, t.spot, t.yaw, t.sitting > 0.5, t.face.shown, t._holding, _meals.get(n, {}), t.kind, t.had, t.stays, t.laid, t.waited, t.asleep, t.gift, t.sipped,
				[t.parent, t.hand, t.along] if is_instance_valid(t.big) else [], t.fed, t.rests])
	return {who = out, bitten = bitten, ways = _all_ways()}


func unpack(w: Dictionary) -> void:
	var stay := {}                                           # whoever sits here in the menu, and there too, doesn't even blink
	for g: Array in w.who:
		var t: Traveler = who.get(g[0])
		if early.has(g[0]) and t and t.kind == g[9] and g[5] and t.sitting > 0.5 and t.seat_no == g[1] and (not g[17] or stay.has(g[17][0])):
			stay[g[0]] = t
	for n: int in who:
		if not stay.has(n):
			who[n].queue_free()
	for t: Traveler in stay.values():
		t.kids.assign(t.kids.filter(func(k: Traveler) -> bool: return stay.has(k.number)))
	who.clear()
	early.clear()
	berth.same.comes_in()
	_meals.clear()
	for id: int in w.bitten:
		_bitten.call_deferred(id, w.bitten[id])
	for g: Array in w.who:
		if g[2] in ["leaving", "away"]:                 # its back is all there is left to see
			continue
		var big: Array = g[17]
		counted(g[0])
		var t: Traveler = stay[g[0]] if stay.has(g[0]) else _new_child(g[0], big[0], g[9], big[1], big[2]) if big and who.has(big[0]) else _new(g[0], maxi(g[1], 0), g[9])
		who[g[0]] = t
		t.fed = g[18]
		t.rests = g[19]
		t.had.assign(g[10])
		t.stays = g[11]
		t.laid = g[12]
		t.waited = g[13]
		if g[8]:
			_meals[g[0]] = g[8]
		_go_on.call_deferred(g[0], g, stay.has(g[0]) and not g[7])                            # the things are laid out after the pieces are unpacked
	for p: Array in w.get("ways", []):
		if who.has(p[0]):
			berth.same.hears(who[p[0]], p, true)
	if kitchen.linked() and not _boss():
		_asks_ways.rpc_id.call_deferred(1)


## `stays`: it sits there just so, with empty hands
func _go_on(n: int, g: Array, stays := false) -> void:
	if not who.has(n):
		return
	var t: Traveler = who[n]
	var meal: Dictionary = g[8]
	var it := kitchen.thing(meal.get("bowl", -1))
	_brings(t, g[15])                                        # the evening has its bundles only now
	if not stays:
		t.skip_to(g[3], g[4], g[5], g[6], it if g[7] else null, meal.get("how", ""))
	t.eats = meal.get("eats", "all")
	t.why = meal.get("face", "")
	t.sipped = g[16]
	if meal.has("tray"):
		it = kitchen.thing(meal.tray)
		if it and g[2] in ["gathered", "sharing", "done"]:
			Feast.there(t, it, meal.place, Feast.food.bind(kitchen, it))
			t.eats = meal.get("eats", "all")
			if g[2] == "gathered":                             # nobody has told it yet how it tastes
				t.state = "gathered"
				t.gathered.emit()
			else:
				Feast.goes_on(t)
		elif it:
			_gather(n, meal.tray, meal.place)
		return
	match g[2]:
		"coming", "ordering", "here", "bringing", "together", "helping": _arrive(n, [] if t.laid else Paths.rest_of_way_in(t.spot))
		"waiting" when not g[5]: _arrive(n, [])                 # its seat isn't free yet
		"waiting", "resting": t.wait_here()
		"fetching", "at_counter":
			if it: _fetch(n, it.id)
		"taking":
			if it: t.accept(it)
		"tasting", "tasted":
			t.state = g[2]
			t.why = meal.get("face", "")
			t.eats = meal.get("eats", "all")
			if g[6] == "" and meal.has("face"):
				t.taste(meal.face, meal.get("how", ""), t.eats, meal.get("minds", false), meal.get("away", false))
		"settling": t.settle_down()
		"eating", "done": t.eat_up()
		"staying": t.stay()
		"gave", "rising", "paying", "paid":
			t.state = "gave"
			_what_now(t, _was_to(t))
		"returning", "giving": _done(n, meal.get("back", 0.0), false, _was_to(t))


func _was_to(t: Traveler) -> int:
	return RESTS if t.fed and family(t).any(func(o: Traveler) -> bool: return not o.fed) else STAYS_ON if t.stays > 0.0 else GOES
