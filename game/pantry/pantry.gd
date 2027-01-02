class_name Pantry
extends Node3D
## What never runs out: crates full of carrots, onions, mushrooms, beef and whatever the other pieces of the kitchen bring.
## Most of what you see in a crate is only a heap for the eye. What lies on top is real: take it, and the next one comes up out of the heap.
## Put a whole one back and it is part of the heap again.
##
## Four crates stand on the counter, the rest small ones on a stepped rack beside the cart. An ingredient the cooks don't have yet
## simply isn't there: bring() puts it in, also in a running game, only() says exactly which ones there are. Both on the host.
##
## The host decides when a new one comes up and tells everybody its number. A piece of the kitchen like the soup, see PARTS in core/kitchen.gd.
##
## ON A JOURNEY FOOD RUNS OUT (Stock.counts, see stock/README.md): then a crate holds exactly what one sees in it. The one on top is the real one.
## Take it and there is one less; put a whole one back and there is one more; empty stays empty until somebody fills it.

const FIRST := 40000                         # numbers nobody else gives away, see Kitchen.new_id()
const THINGS := 39700                        # and those of cruets, bowls and jars, one for each
const HALF := Vector3(0.165, 0.055, 0.137)   # half the outside of a crate
const SMALL := Vector3(0.132, 0.044, 0.108)  # and of a small one on the rack
const EMPTY := 0.113                         # an empty crate, upside down, makes the next one so much higher
const RISES := 0.45                          # seconds until the next one lies on top
const ASKS := 5                              # steps of the physics from one look into the crates to the next
const SOON := 0.35                           # and so long after the last one was taken it sets off
const SPOT := "end_right"                    # the table under the rack, see core/places.gd
const STEP := Vector2(0.236, 0.125)          # each step of the rack is so deep and so much higher than the one before
const APART := 0.284                         # from one small crate to the next, five on a step
const TOP_STEP := Vector2(0.290, 0.350)      # the highest step is deeper, and four big crates stand on it: from one to the next
const TAIL := Vector3(-0.920, 0.501, 0.0)    # the middle of the wagon's low back, how high it is over the ground. 0.36 x 0.66
const AT_FIRST := {carrot = 8, onion = 6}                         # on a journey: with so many of these it begins, {onion = 5}. All others are full
const MORNING := ["carrot", "onion", "salt", "spoon"]      # what a new cart begins with. All else comes one by one, see evening/kits.gd

## The four big crates: kind, its place on the highest step (column 0 to 3), and where the real ones lie on the heap: x, y, z, turned by x, y, z degrees.
## More of them come out of the part.gd of any other folder, see plugs.gd:
##   var crates := {
##      potato = {rack = Vector2(0, 1)},                                a small crate on the rack: column 0 to 4, step 0 to 2. The heap makes itself
##      squid = {at = Vector3(3.0, -0.35, 4), floor = 1.0, places = [[...], ...], heap = {many = [...], turn = 8.0, tip = 3.0}},     anywhere else
##      melon = {rack = Vector2(4, 2), bare = [[0.0, 0.0, 12.0]]},      it stands there without a crate, one for each x, z and turn; or just true
##      oil = {thing = "oil_cruet", rack = Vector2(4.2, 0), turn = 30}, no food but one thing with a card, on the rack
##      salt = {thing = "salt_cellar", at = Vector3(0.1, -0.58, 0)},    or on the counter
##      peas = {thing = "pea_sack", tail = Vector3(-0.1, 0.2, 30), also = ["scoop"]}}     or on the low back of the wagon: x and z from its middle, turned.
##                                                                      `also`: what comes along with it, a line of its own
##      figs = {at = Vector3(-3.4, 0.9, 90), under = 3},                on top of so many empty crates on the ground
##      dill = {by = "back_left", at = Vector3(1.3, 0.2, 0), under = 3},     the same beside a table of core/places.gd: `at` is by its middle and turn, and moves with it
##      lamb = {at = ..., floor = 0.94, needs = "Manqal", without = {by = "end_right", at = Vector3(1.31, 0.22, 0), under = 3}}    its shelf belongs to that
##                                                                      piece of the kitchen: as long as the cooks don't have it, it stands somewhere else
## `half`: a crate of another size, half of it each way. `stays`: it belongs to a station and stands there on a journey too, not among the crates of the cart.
## `floor`: how high it stands, the counter if there is nothing. `own`: a script that extends Pantry.Crate and makes its body and its look itself in build(), like the reed basket of the carp.
## Such a crate may also give something that is no whole food, see makes(), made of something else that is in the pantry, see `of`: slices of a block of cheese
const CRATES := [
	["carrot", Vector2(0, 3), [[-0.035, 0.108, -0.010, 0, 14, 0], [0.050, 0.110, 0.006, 0, 172, 0]]],
	["onion", Vector2(1, 3), [[-0.046, 0.098, -0.012, 14, 30, 8], [0.058, 0.100, 0.016, -10, 160, -12]]],
	["mushroom", Vector2(2, 3), [[-0.056, 0.082, -0.020, 24, 20, 10], [0.030, 0.086, 0.030, -18, 150, 14]]],
	["meat", Vector2(3, 3), [[0.004, 0.106, 0.004, 0, 74, 0]]],
]
## the heap under them: rows in x, rows in z, first height, how far they are apart, how much each is turned about at random
const HEAPS := {
	carrot = {many = [[6, 1, 0.034, 0.046, 0.0], [5, 1, 0.070, 0.050, 0.0]], turn = 8.0, tip = 3.0, flip = true},
	onion = {many = [[3, 2, 0.022, 0.096, 0.100], [2, 1, 0.064, 0.120, 0.0]], turn = 180.0, tip = 22.0},
	mushroom = {many = [[3, 2, 0.022, 0.094, 0.098], [2, 2, 0.048, 0.100, 0.090]], turn = 180.0, tip = 30.0},
	meat = {many = [[2, 1, 0.026, 0.142, 0.0]], turn = 6.0, tip = 2.0},
}

## true: everything there is stands there from the start, for trying things out. The evening sets it to false before the kitchen opens
static var everything := true
static var not_yet := []                     # kinds that are being built: the real game leaves them out at the start, see main.gd. Tests have them
static var _lines := {}
## Out on a journey there is no wagon with shelves: on_road.call(n) says where the n-th crate stands, {stands = Transform3D, under = empty crates below it}.
## See journey/journey.gd. Not valid: everything stands as its line says
static var on_road := Callable()
var stood: Array[String] = []                # which crate stands at which of those places, "" is free

var kitchen: Kitchen
var crates: Array[Crate] = []
var others: Array[Crate] = []                # those that belong to another part and run out: the eggs' nest, the butter's pot, see pan/store.gd
var _next := FIRST
var _empty := false                          # the crates that come now have nothing in them
var _here := PackedStringArray()             # the ingredients the cooks have, in the order of lines()
var _rack: Node3D
var _wood: ShaderMaterial


## a crate: it stands fast, and whatever part of it you point at, you mean what lies on top
class Crate:
	extends StaticBody3D
	var kind := ""
	var half := HALF
	var places: Array[Transform3D] = []      # in the world
	var ids: Array[int] = []                 # what lies there
	var gone: Array[float] = []              # seconds since it was taken
	var kitchen: Kitchen
	var block := Vector3.INF                 # on the ground: nobody walks through it
	var by := ""                             # the table it stands at
	var needs := ""                          # the piece of the kitchen whose shelf it is
	var without := false                     # and that one isn't here
	var counted := false                     # it runs out
	var left := 0                            # then: so many are in it, the real one on top too
	var heap: CrateHeap                      # where each of them lies. null: each has a place of its own, as in the reed basket of the carp
	var painted: MultiMesh                   # all but the one on top
	var ground: CollisionShape3D             # the heap, for what falls on it
	var of := ""                             # on a journey one whole of this kind in the pantry makes so many of it, and without that it stays empty
	var gets_of := 1
	var some := 0                            # so many are still made of the last one

	## what comes up in it
	func makes(id: int, at: Transform3D) -> Item:
		return kitchen.make(kind, id, at)

	## one of its own that nobody has changed: it may go back into it
	func accepts(it: Item) -> bool:
		return it is Food and it.kind == kind and it.cuts == 0 and it.root == it.id

	## where a hand lets go of that one, if it points here
	func takes_back(it: Item, p: Vector3) -> Transform3D:
		var room_ := Vector2(half.x, half.z) * 0.45
		return global_transform * Transform3D(Basis(Vector3.UP, it.global_basis.get_euler().y), Vector3(clampf(p.x, -room_.x, room_.x), minf(0.17, half.y * 2.0 + 0.06), clampf(p.z, -room_.y, room_.y)))

	## what accepts() is asked about
	func likes() -> String:
		return kind

	## is there something for the next one?
	func supplied(store: Pantry) -> bool:
		if of == "" or not Stock.counts or some > 0 or not Worth.comes_again(of):
			return true
		if store.left(of) <= 0:
			return false
		store.gets(of, -1)
		some = gets_of
		return true

	## so many more go in
	func room() -> int:
		return (heap.size() if heap else places.size()) - left if counted else 1000

	## the heap is as high as what is in it, and the real one lies on top of it
	func settle() -> void:
		if heap == null:
			return
		heap.seen(left, painted)
		var n := clampi(left, 1, heap.size()) - 1
		places[0] = global_transform * heap.at[n]
		var high := maxf(heap.high[mini(maxi(left - 1, 0), heap.size())], 0.02)
		(ground.shape as BoxShape3D).size.y = high
		ground.position.y = high * 0.5
		var it := kitchen.thing(ids[0])
		if it and it.shelved and it.holders.is_empty():
			it.global_transform = places[0]
			it.home = places[0]
			it.reset_physics_interpolation()

	func gives(p: Vector3) -> Item:
		var best: Item = null
		for id in ids:
			var it := kitchen.thing(id)
			if it and it.shelved and (best == null or it.global_position.distance_to(p) < best.global_position.distance_to(p)):
				best = it
		return best

	## how high the heap in it is, in the world
	func top() -> float:
		var high := global_position.y + half.y * 2.0
		for p in places:
			high = maxf(high, p.origin.y)
		return high

	## inside of it, a little above its rim too
	func over(p: Vector3) -> bool:
		var q := global_transform.affine_inverse() * p
		return absf(q.x) < half.x and absf(q.z) < half.z and q.y > 0.0 and q.y < 0.24


## every ingredient that can stand here: kind -> its line, and where it is, in the world
static func lines() -> Dictionary:
	if _lines.is_empty():
		for c: Array in CRATES:
			_lines[c[0]] = {rack = c[1], big = true, places = c[2], heap = HEAPS[c[0]]}
		var more := Plugs.lines("crates")                     # `late`: behind all the others, so that those keep their numbers (THINGS) when a whole stall comes in
		for late: bool in [false, true]:
			for kind: String in more:
				if more[kind].get("late", false) == late and not _lines.has(kind):
					_lines[kind] = more[kind]
		for kind: String in _lines.keys():
			var l: Dictionary = _lines[kind].duplicate()
			if l.has("thing") and not Cards.all.has(l.thing) or not l.has("thing") and not Foods.has(kind) and not (l.has("own") and Cards.all.has(l.get("card", kind))):
				_lines.erase(kind)                           # nobody has made it yet
				continue
			if l.has("without"):
				var other: Dictionary = l.duplicate()
				for k: String in ["at", "floor", "without"]:
					other.erase(k)
				l.other = _stands(other.merged(l.without, true))
			_lines[kind] = _stands(l)
	return _lines


static func _stands(l: Dictionary) -> Dictionary:
	if l.has("by"):
		var by := Places.line(l.by)
		var on: Vector2 = by[0] + Vector2(l.at.x, l.at.y).rotated(-by[1])
		l.at = Vector3(on.x, on.y, l.at.z + rad_to_deg(by[1]))
	if l.has("rack"):
		l.stands = on_rack(l.rack, l.get("turn", 0.0))
	elif l.has("tail"):
		l.stands = on_tail(l.tail, l.get("floor", TAIL.y))
	elif l.has("under"):
		l.stands = Transform3D(Basis(Vector3.UP, deg_to_rad(l.at.z)), Vector3(l.at.x, Clearing.high(Vector2(l.at.x, l.at.y)) + l.under * EMPTY, l.at.y))
	else:
		var at: Vector3 = Places.spot(l.counter) if l.has("counter") else l.at
		l.stands = Transform3D(Basis(Vector3.UP, deg_to_rad(at.z)), Vector3(at.x, l.get("floor", Kitchen.TOP), at.y))
	return l


## a place on the rack: column 0 to 4 from the left, as you stand between it and the cart, step 0 to 2. In between is fine too. Step 3: big ones, 0 to 3
static func on_rack(place: Vector2, turn := 0.0) -> Transform3D:
	var t := Table.on(SPOT)
	var at := Vector3((2.0 - place.x) * APART, STEP.y * place.y, -t.half.y + STEP.x * (place.y + 0.5))
	if place.y >= 3.0:
		at = Vector3((1.5 - place.x) * TOP_STEP.y, at.y, -t.half.y + STEP.x * 3.0 + TOP_STEP.x * 0.5)
	var out := rack(t) * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	t.free()
	return out


## a place on the low back of the wagon, or on the ground there: x and z from its middle, turned by degrees
static func on_tail(place: Vector3, floor_: float) -> Transform3D:
	var t := Table.on(SPOT)
	var out := rack(t) * Transform3D(Basis(Vector3.UP, deg_to_rad(place.z)), Vector3(TAIL.x + place.x, floor_ - t.top, TAIL.z + place.y))
	t.free()
	return out


## where the rack stands on its table: middle of the top. Its lowest step (-z) is towards the cart, whichever end the table is at
static func rack(t: Table) -> Transform3D:
	var front := Vector2(-sin(t.turn), -cos(t.turn))
	return Transform3D(Basis(Vector3.UP, t.turn + (PI if front.dot(t.at) > 0.0 else 0.0)), Vector3(t.at.x, t.top, t.at.y))


func _ready() -> void:
	_wood = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.02, 0.80))
	_set_up(PackedStringArray((lines().keys() if everything else MORNING).filter(func(kind: String) -> bool: return not kind in not_yet)))
	_stock_all()


func _stock_all() -> void:
	for c in crates:
		for i in c.places.size():
			if c.counted and (c.left == 0 or c.heap == null and c.ids[i] < 0):
				continue
			if kitchen.thing(c.ids[i]) == null or not kitchen.thing(c.ids[i]).shelved:
				while kitchen.by_id.has(_next):
					_next += 1
				_put(c, i, _next, false)
				_next += 1


# ------------------------------------------------------------ what the cooks have

func has(kind: String) -> bool:
	return kind in _here


## One more ingredient, or several. `empty`: only its crate comes, somebody has to fill it
func bring(kinds: Variant, empty := false) -> void:
	only(Array(_here) + (kinds if kinds is Array else [kinds]), empty)


## exactly these. What was cut or cooked of the others stays
func only(kinds: Array, empty := false) -> void:
	if not kitchen.host():
		return
	var all := PackedStringArray(kinds)
	if _friends():
		_say_here.rpc(all, empty)
	else:
		_say_here(all, empty)


@rpc("authority", "reliable", "call_local", 4)
func _say_here(kinds: PackedStringArray, empty: bool) -> void:
	_empty = empty
	_set_up(kinds)
	_empty = false


# ------------------------------------------------------------ how much of it. Without Stock.counts there is always enough

## so many are in its crate. Of what never runs out there are a thousand
func left(kind: String) -> int:
	var c := crate(kind)
	return 0 if c == null else c.left if c.counted else 1000


## so many more go in
func room(kind: String) -> int:
	var c := crate(kind)
	return c.room() if c else 0


## So many more are in it, or fewer. Only the host is asked, and tells everybody
func gets(kind: String, n: int) -> void:
	var c := crate(kind)
	if c == null or not c.counted or not kitchen.host() or n == 0:
		return
	if c.heap:
		n = mini(n, c.room())
		_tell(c, n, 0, _real(c) if c.left + n > 0 else -1)
		return
	for i in c.places.size():                                # each has its own place
		if n > 0 and c.ids[i] < 0:
			_tell(c, 1, i, _number())
			n -= 1
		elif n < 0 and c.ids[i] >= 0:
			_tell(c, -1, i, -1)
			n += 1


## the number of the one on top, or of the next one if that was taken
func _real(c: Crate) -> int:
	var it := kitchen.thing(c.ids[0])
	return it.id if it and it.shelved else _number()


func _tell(c: Crate, by: int, i: int, id: int) -> void:
	if _friends():
		_say_count.rpc(c.kind, by, i, id)
	else:
		_say_count(c.kind, by, i, id)


## It goes by steps and never by how many there are now: then it is the same for everybody in the end, whoever takes some meanwhile
@rpc("authority", "reliable", "call_local", 4)
func _say_count(kind: String, by: int, i: int, id: int) -> void:
	var c := crate(kind)
	if c == null or not c.counted or i < 0 or i >= c.places.size():
		return
	c.left += by
	var it := kitchen.thing(c.ids[i])
	if it and it.shelved and it.id != id:
		kitchen.remove_item(it.id)
	c.ids[i] = id
	c.settle()
	if id > 0 and kitchen.thing(id) == null:
		_put(c, i, id, false)


## the same for every player. New crates are still empty then: the host says what comes up in them
func _set_up(kinds: PackedStringArray) -> void:
	var all := lines()
	for k: String in kinds.duplicate():
		if all.has(k):
			kinds.append_array(PackedStringArray(all[k].get("also", [])))
	var want := PackedStringArray(all.keys().filter(func(k: String) -> bool: return k in kinds))
	if want == _here:
		return
	for i in stood.size():
		if not stood[i] in want:
			stood[i] = ""
	for k: String in want if on_road.is_valid() else PackedStringArray():
		if takes_room(k) and not k in stood:
			if "" in stood:
				stood[stood.find("")] = k
			else:
				stood.append(k)
	for i in all.size():
		var kind: String = all.keys()[i]
		if kind in _here and not kind in want:
			_take_away(kind, THINGS + i)
		elif kind in want and not kind in _here:
			if all[kind].has("thing"):
				if kitchen.thing(THINGS + i) == null:
					if _empty:
						Stock.empty[THINGS + i] = true           # who fills it up at first asks for this
					kitchen.make(all[kind].thing, THINGS + i, line_of(kind).stands)
			else:
				_new_crate(kind, line_of(kind))
	_here = want
	_build_rack()


## a crate, and not only a cruet that has its place on the counter
static func takes_room(kind: String) -> bool:
	var l: Dictionary = lines()[kind]
	return not l.has("stays") and (not l.has("thing") or l.has("by") or not l.has("at") and not l.has("counter"))


## where and how it stands, here and now
func line_of(kind: String) -> Dictionary:
	var l: Dictionary = lines()[kind]
	if not on_road.is_valid() or not kind in stood:
		return l
	l = l.duplicate()
	for k: String in ["rack", "tail", "by", "under", "needs", "without", "counter", "floor"]:
		l.erase(k)
	l.merge(on_road.call(stood.find(kind)), true)
	return l


## the places on the road are other ones now: every crate goes there with what lies in it
func stand_again() -> void:
	for c in crates.duplicate():
		if c.kind in stood and c.position.distance_to(line_of(c.kind).stands.origin) > 0.001:
			_on_its_shelf(c)
	for i in lines().size():
		var kind: String = lines().keys()[i]
		var it := kitchen.thing(THINGS + i)
		if it and kind in stood and it.home.origin.distance_to(line_of(kind).stands.origin) > 0.001:
			if it.holders.is_empty() and it.global_position.distance_to(it.home.origin) < 0.3:
				it.global_transform = line_of(kind).stands
				it.reset_physics_interpolation()
			it.home = line_of(kind).stands


func crate(kind: String) -> Crate:
	for c in crates:
		if c.kind == kind:
			return c
	return other(kind)


## one of them begins to count. A saved game may have said already how many are in it
func joins(c: Crate) -> void:
	others.append(c)
	if _later.has(c.kind):
		c.left = clampi(_later[c.kind], 0, c.left + c.room())
		_later.erase(c.kind)
		c.settle()


var _later := {}


func other(kind: String) -> Crate:
	for c in others:
		if c.kind == kind:
			return c
	return null


## what stands there without a crate, like a sack
func sack(kind: String) -> Item:
	return kitchen.thing(THINGS + lines().keys().find(kind)) if lines().get(kind, {}).has("thing") else null


## somebody has it in the hands, with all that lies in it: here it is now. `there`: and here it stays
func crate_to(c: Crate, at: Transform3D, there := false) -> void:
	var by := at * c.transform.affine_inverse()
	kitchen.blocks.erase(c.block)
	c.block = Vector3.INF
	c.transform = at
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in c.places.size():
		c.places[i] = by * c.places[i]
		var it := kitchen.thing(c.ids[i])
		if it and it.shelved and it.holders.is_empty():
			it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT if there else Node.PHYSICS_INTERPOLATION_MODE_OFF
			it.global_transform = c.places[i]
			it.home = c.places[i]
			if there:
				it.reset_physics_interpolation()
	if there:
		_on_its_shelf(c)


## Everything goes and comes again, elsewhere: a journey begins, or is over. The host fills them
func set_out(way: Callable) -> void:
	var had := _here
	_set_up(PackedStringArray())
	stood.clear()
	_later.clear()
	on_road = way
	Stock.counts = way.is_valid()
	Stock.empty.clear()
	_set_up(had)
	if kitchen.host():
		_stock_all()


## what goes along when a cook moves a station, see moves/: its crates, and the steps on the shelf wagon
func station_takes(station: String) -> Array:
	var table: String = Moves.ALL[station].get("table", "")
	if table == "":
		return []
	return crates.filter(func(c: Crate) -> bool: return c.by == table) + ([_rack] if table == SPOT and _rack else [])


func station_moved(station: String, by: Transform3D) -> void:
	for c: Crate in station_takes(station).filter(func(n: Node) -> bool: return n is Crate):
		for i in c.places.size():
			c.places[i] = by * c.places[i]
		if c.block != Vector3.INF:
			c.block = Vector3(c.position.x, c.position.z, c.block.z)
	_lines.clear()                                           # where the next crate will stand


func _take_away(kind: String, number: int) -> void:
	if kitchen.thing(number):
		kitchen.remove_item(number)
	for c in crates.duplicate():
		if c.kind == kind:
			for id: int in c.ids:
				if kitchen.thing(id) and kitchen.thing(id).shelved:
					kitchen.remove_item(id)
			crates.erase(c)
			c.queue_free()


## Its shelf came, or went: it moves there by itself, on every device, and what lies in it comes along
func _on_its_shelf(c: Crate) -> void:
	var ids := c.ids.duplicate()
	var gone := c.gone.duplicate()
	crates.erase(c)
	c.name = "Old"
	c.queue_free()
	_new_crate(c.kind, line_of(c.kind))
	var now: Crate = crates[-1]
	now.left = c.left
	now.settle()
	for i in mini(ids.size(), now.ids.size()):
		now.ids[i] = ids[i]
		now.gone[i] = gone[i]
		var it := kitchen.thing(ids[i])
		if it and it.shelved and it.holders.is_empty():
			it.global_transform = now.places[i]
			it.home = now.places[i]
			it.reset_physics_interpolation()


func _new_crate(kind: String, l: Dictionary) -> void:
	var needs: String = l.get("needs", "")
	var without := needs != "" and not kitchen.has_node(needs)
	if without:
		l = l.other
	var b: Crate = load(l.own).new() if l.has("own") else Crate.new()
	b.needs = needs
	b.without = without
	b.name = "Crate_" + kind
	b.kitchen = kitchen
	b.kind = kind
	b.half = l.get("half", SMALL if l.has("rack") and not l.get("big", false) else HALF)
	b.collision_layer = 1
	b.collision_mask = 0
	b.transform = l.stands
	b.by = SPOT if l.has("rack") or l.has("tail") else l.get("by", "")
	add_child(b)
	var on_top: Array = l.get("places", [])
	var heap: Dictionary = l.get("heap", {})
	if l.has("own"):
		b.call("build")
	elif heap.is_empty():
		heap = _own_heap(kind, b.half, l.bare if l.get("bare") is Array else [[0.0, 0.0, 0.0]] if l.has("bare") else [])
		on_top = heap.top
	if not l.has("rack") and not l.has("own") and not l.has("bare"):                                    # on the rack they are one piece with it
		var m := MeshInstance3D.new()
		m.mesh = _pile(l.under) if l.has("under") else _box(b.half)
		m.material_override = _wood
		b.add_child(m)
	if l.has("under"):
		_ground(b, l.under * EMPTY)
	b.counted = Stock.counts and Worth.comes_again(kind)
	if b.counted and not l.has("own") and not l.has("bare"):
		_counts(b, heap.get("like", kind))
		on_top = [[0, 0, 0, 0, 0, 0]]
	if not l.has("own"):
		_solid(b, heap.get("high", 0.072), l.has("bare"))
	if heap.get("many") and b.heap == null:
		b.add_child(_heap(kind, heap))
	for p: Array in on_top:
		b.places.append(b.transform * Transform3D(Basis.from_euler(Vector3(p[3], p[4], p[5]) * PI / 180.0), Vector3(p[0], p[1], p[2])))
		b.ids.append(-1)
		b.gone.append(0.0)
	if b.counted:
		b.left = 0 if _empty else mini(AT_FIRST.get(kind, 1000), b.heap.size()) if b.heap else b.places.size()
		if b.heap == null and not _empty:
			b.ids.fill(0)                                    # the host lays something there
		b.settle()
	crates.append(b)


# ------------------------------------------------------------ the host

func _physics_process(dt: float) -> void:
	var step := Engine.get_physics_frames()
	if step % 10 == 0:
		for c in crates.duplicate():
			if c.needs and c.without == kitchen.has_node(c.needs):
				_on_its_shelf(c)
	if not kitchen.host():
		return
	var ask := step % ASKS == 0
	for c in others if ask else []:
		_look_in(c)
	for n in crates.size():
		var c := crates[n]
		if c.counted:
			if ask:
				_look_in(c)
			if step % maxi(20, crates.size()) == n and c.room() > 0:
				_take_back(c)
			continue
		for i in c.ids.size() if ask else 0:
			var it := kitchen.thing(c.ids[i])
			if it and it.shelved:
				c.gone[i] = 0.0
				continue
			c.gone[i] += dt * ASKS
			if c.gone[i] > SOON and c.supplied(self) and (not on_road.is_valid() or c.position.distance_to(line_of(c.kind).stands.origin) < 0.01):      # not while it rolls away on a cart
				c.gone[i] = 0.0
				c.some -= 1
				if _friends():
					_say_stock.rpc(c.kind, i, _number())
				else:
					_say_stock(c.kind, i, _number())
		if step % maxi(20, crates.size()) == n:
			_take_back(c)


## It counts: what isn't there any more was taken. What lies beside it then is the next one
func _look_in(c: Crate) -> void:
	for i in c.ids.size():
		var it := kitchen.thing(c.ids[i])
		if it and it.shelved or c.ids[i] < 0 and (c.heap == null or c.left == 0):
			continue
		if c.ids[i] <= 0:                                    # nobody has laid one there yet
			_tell(c, 0, i, _number())
		elif c.heap:
			_tell(c, -1, i, _number() if c.left > 1 else -1)
		else:
			_tell(c, -1, i, -1)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _number() -> int:
	_next = FIRST if _next > 64000 else _next + 1
	while kitchen.by_id.has(_next):
		_next += 1
	return _next


## the crate this is, or in which it lies
func crate_of(what: Object) -> Crate:
	if what is Crate:
		return what
	if what is Item and what.shelved:
		for c: Crate in crates + others:
			if what.id in c.ids:
				return c
	return null


## the crate over or beside which this place is, seen from above, no further than `round_` from its wood
func crate_near(p: Vector3, round_: float, feet: Vector2) -> Crate:
	var best: Crate = null
	var near := round_
	for c in crates:
		if Vector2(c.global_position.x, c.global_position.z).distance_to(feet) > FlatHands.REACH + 0.1:
			continue
		var q := c.global_transform.affine_inverse() * p
		var d := (Vector2(q.x, q.z).abs() - Vector2(c.half.x, c.half.z)).max(Vector2.ZERO).length() + 0.02 * Vector2(q.x / c.half.x, q.z / c.half.z).length()
		if d < near:
			near = d
			best = c
	return best


## this place, but never farther than that from the nearest crate
func keep_near(p: Vector3, round_: float, feet: Vector2) -> Vector3:
	var c := crate_near(p, INF, feet)
	if c == null:
		return p
	var q := c.global_transform.affine_inverse() * p
	var room := Vector2(c.half.x, c.half.z)
	var on := Vector2(q.x, q.z)
	var edge := on.clamp(-room, room)
	on = edge + (on - edge).limit_length(round_ * 0.9)
	var out := c.global_transform * Vector3(on.x, 0, on.y)
	return Vector3(out.x, p.y, out.z)


## how one of these looks and what is known about it, also while nothing real lies on the heap
func first_in(c: Crate) -> Item:
	for id in c.ids:
		if kitchen.thing(id):
			return kitchen.thing(id)
	return null


## One of them goes away into a basket: the heap is as full as before, and the next one comes up in its place. The `n`th in a row, so they take
## turns. Gives back where it lay
func dips(kind: String, n: int) -> Transform3D:
	for c in crates:
		if c.kind == kind and c.counted:
			for k in c.ids.size():
				var i := (n + k) % c.ids.size()
				var it := kitchen.thing(c.ids[i])
				if c.left > 0 and it and it.shelved:
					var was := c.places[i]
					_say_count(kind, -1, i, c.ids[i] if c.heap and c.left > 1 else -1)
					return was
		elif c.kind == kind:
			var i := n % c.places.size()
			var it := kitchen.thing(c.ids[i])
			if it and it.shelved:
				_rise(it)
			return c.places[i]
	return Transform3D(Basis(), Vector3.INF)


func _rise(it: Item) -> void:
	var was: Tween = it.get_meta("rises") if it.has_meta("rises") else null
	if was and was.is_valid():
		was.kill()
	it.skin.position = it.global_basis.inverse() * Vector3.DOWN * 0.075
	var t := it.create_tween()
	it.set_meta("rises", t)
	t.tween_property(it.skin, "position", Vector3.ZERO, RISES).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## pointing at the crate it came from means back into it, wherever there is room or not
func home_for(it: Item, hit: Dictionary) -> Variant:
	var c := hit.get("collider") as Crate
	if c == null and hit.get("collider") is Item and hit.collider.shelved:
		for o in crates:
			if hit.collider.id in o.ids:
				c = o
	if c == null or not c.accepts(it) or c.room() <= 0:
		return null
	return c.takes_back(it, c.global_transform.affine_inverse() * (hit.position as Vector3))


## a whole one that was laid back
func _take_back(c: Crate) -> void:
	for it: Item in kitchen.of(c.likes()):
		if not it.shelved and it.holders.is_empty() and it.inside == null and it.carrier == null and not it.afloat \
				and c.accepts(it) and it.quiet > 0.3 and c.over(it.global_position):
			kitchen.vanish(it, not c.counted)
			gets(c.kind, 1)
			c.some += 1
			return


@rpc("authority", "reliable", "call_local", 4)
func _say_stock(kind: String, i: int, id: int) -> void:
	for c in crates:
		if c.kind == kind and i >= 0 and i < c.places.size() and kitchen.thing(id) == null:
			_put(c, i, id, true)


func _put(c: Crate, i: int, id: int, rises: bool) -> void:
	var it := c.makes(id, c.places[i])
	it.shelve(true)
	c.ids[i] = id
	if rises:
		_rise(it)
		Sfx.play("put", c.places[i].origin, 0.25, 1.2)


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Dictionary:
	var out := {here = _here, stood = stood.duplicate()}
	for c in crates:
		out[c.kind] = c.ids.duplicate()
	if Stock.counts:
		out.left = keep().left
	return out


## what the cart's save remembers of it, also for another version of the game
func keep() -> Dictionary:
	var left_ := {}
	for c: Crate in crates + others:
		if c.counted:
			left_[c.kind] = c.left
	return {left = left_} if left_ else {}


func kept(w: Dictionary) -> void:
	for kind: String in w.get("left", {}):
		if crate(kind):
			gets(kind, clampi(int(w.left[kind]), 0, crate(kind).left + crate(kind).room()) - crate(kind).left)
		else:
			_later[kind] = int(w.left[kind])


func unpack(w: Dictionary) -> void:
	if w.get("stood", []) != Array(stood):
		_set_up(PackedStringArray())
		stood.assign(w.get("stood", []))
	_set_up(w.here)
	for c in crates:
		if c.counted:
			c.left = clampi(int(w.get("left", {}).get(c.kind, c.left)), 0, c.left + c.room())
			c.ids.fill(0 if c.heap and c.left else -1)
			c.settle()
		var ids: Array = w.get(c.kind, [])
		for i in mini(ids.size(), c.ids.size()):
			var it := kitchen.thing(int(ids[i]))
			if c.counted and (it == null or c.left == 0):
				continue
			c.ids[i] = int(ids[i])
			var was := _other_shelf(c) * c.places[i]            # written down while its crate still stood on its other shelf: it comes along
			if it and not it.shelved and it.global_position.distance_to(was.origin) < 0.02 and it.holders.is_empty():
				it.global_transform = c.places[i]
				it.home = c.places[i]
				it.reset_physics_interpolation()
			if it and it.global_position.distance_to(c.places[i].origin) < 0.02 and it.holders.is_empty():
				it.shelve(true)


## from where this crate stands to where it stands with its piece of the kitchen, or without it, see `needs`
func _other_shelf(c: Crate) -> Transform3D:
	var l: Dictionary = lines()[c.kind]
	if c.needs == "" or not l.has("other"):
		return Transform3D.IDENTITY
	return (l if c.without else l.other).stands * c.transform.affine_inverse()


## Everything that came out of the crates goes back into them. Only the host is asked
func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it.id >= FIRST and not it.shelved and it.holders.is_empty() and it.inside == null:
			if Stock.counts and whole(it) and room(it.kind) > 0:
				gets(it.kind, 1)
			kitchen.vanish(it, true)


## nobody has cut it yet
static func whole(it: Item) -> bool:
	return it is Food and it.cuts == 0 and it.root == it.id or it is EggShell and not it.cracked or it is ButterLump and it.left == 1.0


## Somebody forgot one on the ground, and it is gone in a moment: on a journey it lies in its crate again, for it was paid
func forgets(it: Item) -> bool:
	if Stock.counts and whole(it) and room(it.kind) > 0:
		if kitchen.host():
			gets(it.kind, 1)
		elif kitchen.linked():
			_ask_back.rpc_id(1, it.kind)
	return false


@rpc("any_peer", "reliable")
func _ask_back(kind: String) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()) and room(kind) > 0:
		gets(kind, 1)


# ------------------------------------------------------------ how it looks

func _heap(kind: String, h: Dictionary) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	var all: Array[Transform3D] = []
	kind = h.get("like", kind)                                # the heap may show another food than the one you take: halves of a bun lie there whole
	var skin := Foods.skin(kind)
	var mid := skin.get_aabb().get_center() * Vector3(1, 0, 1)                  # a carrot's zero is not its middle
	var lift: float = h.get("lift", 0.0)
	for row: Array in h.many:
		for x: int in row[0]:
			for z: int in row[1]:
				var turn := deg_to_rad(h.get("yaw", 0.0) + r.randf_range(-h.turn, h.turn)) + (PI if h.has("flip") and r.randf() < 0.5 else 0.0)
				var tip := deg_to_rad(r.randf_range(-h.tip, h.tip))
				all.append(Transform3D(Basis(), Basis(Vector3.UP, turn) * -mid) * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, deg_to_rad(r.randf_range(-h.tip, h.tip))),
						Vector3((x - (row[0] - 1) * 0.5) * row[3], row[2] + lift + r.randf_range(-0.003, 0.003), (z - (row[1] - 1) * 0.5) * row[4])))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = skin
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, all[i])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = Foods.look(kind)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## `high`: how high the heap is
func _solid(b: Crate, high: float, bare: bool) -> void:
	var h := b.half
	var walls := [[Vector3(0, high * 0.5, 0), Vector3(h.x, high * 0.5, h.z)]] if not bare else []                    # the heap: things lie on it
	if not bare:
		walls += [[Vector3(h.x - 0.008, h.y, 0), Vector3(0.008, h.y, h.z)], [Vector3(-h.x + 0.008, h.y, 0), Vector3(0.008, h.y, h.z)],
				[Vector3(0, h.y, h.z - 0.008), Vector3(h.x, h.y, 0.008)], [Vector3(0, h.y, -h.z + 0.008), Vector3(h.x, h.y, 0.008)]]
	for w: Array in walls:
		var s := BoxShape3D.new()
		s.size = w[1] * 2.0
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = w[0]
		b.add_child(c)
		if w == walls[0] and b.heap:
			b.ground = c


## every single one has its place, and all but the one on top are painted
func _counts(b: Crate, like: String) -> void:
	b.heap = CrateHeap.plan(like, b.half)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Foods.skin(like)
	mm.instance_count = b.heap.size()
	mm.visible_instance_count = 0
	b.painted = mm
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = Foods.look(like)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(m)


## A heap that makes itself, from how big one of them is: as many as go side by side, in as many layers as the crate is high,
## and one or two real ones on top. The long side lies along the crate
static func _own_heap(kind: String, half: Vector3, bare: Array) -> Dictionary:
	var box := Foods.skin(kind).get_aabb()
	var s := box.size
	var turned := s.z > s.x * 1.25
	var long := s.z if turned else s.x
	var short := s.x if turned else s.z
	var mid := box.get_center()
	var yaw := 90.0 if turned else 0.0
	var lies := func(x: float, y: float, z: float, more: float) -> Array:                  # its middle comes to this place
		var q := Vector3(x, y, z) - Basis(Vector3.UP, deg_to_rad(yaw + more)) * mid
		return [q.x, q.y, q.z, 0.0, yaw + more, 0.0]
	if bare:
		return {many = [], high = 0.0, top = bare.map(func(b: Array) -> Array: return lies.call(b[0], s.y * 0.5, b[1], b[2]))}
	var room := half - Vector3(0.014, 0.0, 0.014)
	var nx := maxi(1, int(2.0 * room.x / (long * 0.93)))
	var nz := maxi(1, int(2.0 * room.z / (short * 0.93)))
	var up := s.y * 0.76
	var layers := maxi(1, int((half.y * 2.0 - 0.012) / up))
	var many := []
	for i in layers:
		var less := i % 2 if nx > 1 else 0                   # every second layer lies in the gaps
		many.append([nx - less, nz, 0.014 + up * i, 2.0 * room.x / nx, 2.0 * room.z / nz])
	var y := 0.014 + up * layers + s.y * 0.5
	var top := [lies.call(0.0, y, 0.0, 14.0)]
	if long < room.x * 1.05:
		top = [lies.call(-room.x * 0.48, y, -room.z * 0.10, 14.0), lies.call(room.x * 0.50, y, room.z * 0.14, 172.0)]
	var round_ := long < short * 1.25
	return {many = many, turn = 180.0 if round_ else 9.0, tip = 14.0 if round_ else 4.0, yaw = yaw, lift = -box.position.y, high = 0.014 + up * layers, top = top}


static var _boxes := {}                      # half its size -> the mesh


## a crate on top of so many empty ones, none of them quite straight
static func _pile(under: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7 + under
	_crate(st, r, HALF, Transform3D())
	for i in under:
		_crate(st, r, HALF, Transform3D(Basis(Vector3.UP, r.randf_range(-0.09, 0.09)) * Basis(Vector3.RIGHT, PI), Vector3(r.randf_range(-0.008, 0.008), -EMPTY * i - 0.001, r.randf_range(-0.008, 0.008))))
	return st.commit()


## and nobody walks through them
func _ground(b: Crate, high: float) -> void:
	if high > 0.0:
		var s := BoxShape3D.new()
		s.size = Vector3(b.half.x * 2.0, high, b.half.z * 2.0)
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = Vector3(0, -high * 0.5, 0)
		b.add_child(c)
	b.block = Vector3(b.position.x, b.position.z, 0.32)
	kitchen.blocks.append(b.block)
	b.tree_exiting.connect(func() -> void: kitchen.blocks.erase(b.block))


static func _box(half := HALF) -> ArrayMesh:
	if not _boxes.has(half):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := RandomNumberGenerator.new()
		r.seed = 7
		_crate(st, r, half, Transform3D())
		_boxes[half] = st.commit()
	return _boxes[half]


## the rack with its crates, all one piece of wood for the picture. Made again when a crate is brought
func _build_rack() -> void:
	if _rack:
		_rack.queue_free()
		_rack = null
	var all := lines()
	var on := Array(_here).filter(func(k: String) -> bool: return all[k].has("rack"))
	if on.is_empty() or on_road.is_valid():
		return
	var t := kitchen.bring_table(SPOT)
	_rack = StaticBody3D.new()
	(_rack as StaticBody3D).collision_layer = 1
	(_rack as StaticBody3D).collision_mask = 0
	_rack.transform = rack(t)
	var far := STEP.x * 3.0 + TOP_STEP.x - t.half.y * 2.0
	t.more = Vector2(0, far) if _rack.basis.z.dot(t.basis.z) > 0.0 else Vector2(far, 0)
	t.tall = STEP.y * 3.0
	add_child(_rack)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var wide := APART * 2.5 + 0.006
	for i: int in [1, 2, 3]:                                 # the steps themselves are part of the shelf wagon, see game/stations/
		var deep := STEP.x if i < 3 else TOP_STEP.x
		var z := -t.half.y + STEP.x * i + deep * 0.5
		var y := STEP.y * i
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(wide * 2.0, y, deep)
		c.shape = b
		c.position = Vector3(0, y * 0.5, z)
		_rack.add_child(c)
	for k: String in on:
		if not all[k].has("thing") and not all[k].has("bare"):
			_crate(st, r, HALF if all[k].get("big", false) else SMALL, _rack.transform.affine_inverse() * all[k].stands)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _wood
	_rack.add_child(m)


## rough boards, two on every side with a gap between them, posts in the corners on the inside
static func _crate(st: SurfaceTool, r: RandomNumberGenerator, half: Vector3, on: Transform3D) -> void:
	var t := 0.009 if half.x > 0.15 else 0.0075
	var tall := half.y / HALF.y
	for y: Array in [[0.029, 0.021], [0.083, 0.024]]:                                          # height, half width of the board
		for s: float in [-1.0, 1.0]:
			_board(st, r, Vector3(0, y[0] * tall, s * (half.z - t * 0.5)), Vector3(half.x + 0.004, y[1] * tall, t * 0.5), 0, on)
			_board(st, r, Vector3(s * (half.x - t * 0.5), y[0] * tall + 0.002, 0), Vector3(t * 0.5, y[1] * tall, half.z - t - 0.001), 2, on)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_board(st, r, Vector3(x * (half.x - t - 0.010), 0.056 * tall, z * (half.z - t - 0.010)), Vector3(0.010, 0.056 * tall, 0.010), 1, on)
	_board(st, r, Vector3(0, 0.010, 0), Vector3(half.x - t, 0.006, half.z - t), 0, on)


## one board. `long`: which way its grain runs
static func _board(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, half: Vector3, long: int, on := Transform3D()) -> void:
	var b := Basis.from_euler(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * 0.010)
	var from := Vector2(r.randf(), r.randf())
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			if v == long or u != long and half[u] > half[v]:
				var k := u
				u = v
				v = k
			var c := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := n * half
				p[u] = q.x * half[u]
				p[v] = q.y * half[v]
				c.append([on * (at + b * p), from + Vector2(p[v], p[u]) / 0.34])
			var turned: bool = (c[1][0] - c[0][0]).cross(c[2][0] - c[0][0]).dot(on.basis * b * n) > 0.0
			for i: int in ([0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]):
				st.set_normal(on.basis * b * n)
				st.set_uv(c[i][1])
				st.add_vertex(c[i][0])
