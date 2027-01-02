class_name Moves
extends Node
## Hassan: "make so that i can change place of stuff and stations". Whoever holds the button on a station lifts it with both hands, with everything
## that stands on it, carries it about and sets it down. Friends see it, late friends too, and the game remembers it.
##
## What is held is a Haul, one for every station: a thing nobody sees, whose place is the station's place. So all that things can do, being held by
## one cook and seen by everybody, goes for stations too. This node makes the station follow it (pose), and looks after where it may stand (may_stand).
## Where the stations stand now is told by core/places.gd to whoever asks.

const PLAN := 2                              # one more whenever core/places.gd is laid out so differently that old places mean nothing any more
const FIRST := 39900                         # the numbers of the hauls, in the order of ALL: only add at the end

## Every station that can be moved.
##   table, ground  its own place in Places.TABLES or Places.GROUND. Zero is there, on the ground
##   with           other places in GROUND that go along
##   node           the piece of the kitchen that is the station itself: that node stands there
##   holds          so high are the hands, metres over the ground
##   room           what it takes up with all that belongs to it, from its zero: x, z and how far that way. Only for one that isn't bought yet:
##                  of one that is there every edge is known. tests/stations_move.gd compares the two
##   apart          each hand so far from the middle, if it is too narrow for Haul.APART
##   fire           so near to the middle of the cooks' fire it may stand, if that is nearer than for the others
## What stands on a table as a piece of its own (on_cart.gd: a pot's fire, the knives' rest) goes along with the table.
const ALL := {
	mortar = {table = "back_left", holds = 0.78, room = [-1.07, -0.45, 2.81, 1.06]},
	block = {table = "block", holds = 0.72, room = [-0.32, -0.34, 0.64, 0.68]},
	flour = {table = "end_left", holds = 0.80, room = [-1.09, -0.31, 2.50, 0.94]},
	rice = {table = "back_right", with = ["stove", "tray_step"], holds = 0.78, room = [-1.91, -0.45, 3.54, 1.04]},
	pantry = {table = "end_right", holds = 0.80, room = [-1.46, -0.54, 2.94, 1.30]},
	tannour = {ground = "tannour", node = "Tannour", holds = 0.62, room = [-0.38, -0.38, 0.76, 0.76]},
	lamp = {ground = "lamp", node = "Bakers_Lamp", holds = 1.0, room = [-0.10, -0.10, 0.20, 0.20]},
	oven = {ground = "oven", node = "Oven", holds = 0.62, room = [-0.73, -1.55, 1.46, 2.24]},
	tower = {ground = "tower", node = "Tower", holds = 0.62, room = [-0.86, -0.30, 1.71, 0.60]},
	big_pot = {ground = "big_pot", node = "BigPot", holds = 0.45, room = [-0.63, -0.63, 1.26, 1.26]},
	spit = {ground = "spit", node = "Spit", holds = 0.50, room = [-1.66, -0.85, 2.86, 1.30]},
	manqal = {ground = "manqal", node = "Manqal", holds = 0.78, room = [-0.99, -0.25, 1.98, 0.50]},
	low = {ground = "low_table", spot = "low", holds = 0.56, room = [-0.82, -0.31, 1.64, 0.62]},
	bench = {ground = "animal_bench", spot = "animal_bench", holds = 0.68, room = [-0.66, -0.26, 1.32, 0.52]},
	straw = {ground = "animal_cart", spot = "animal_cart", holds = 0.50, room = [-0.82, -0.60, 1.64, 1.20]},
	cutting = {table = "cutting", holds = 0.90, room = [-0.90, -0.36, 1.80, 0.72]},
	stoves = {table = "stoves", holds = 0.90, room = [-1.05, -0.36, 2.10, 0.72]},
	tray = {table = "tray_stand", holds = 0.66, apart = 0.17, fire = 0.86, room = [-0.30, -0.23, 0.60, 0.46]},
	cats = {ground = "cat_dish", node = "CatDish", holds = 0.10, apart = 0.33, room = [-0.35, -0.35, 0.70, 0.70]},
	meats = {table = "meats", holds = 0.80, room = [-0.99, -0.45, 1.98, 0.92]},
	far = {table = "far", holds = 0.80, room = [-0.99, -0.45, 1.98, 0.92]},
	grill = {ground = "grill", node = "Grill", holds = 0.70, room = [-0.92, -0.39, 1.25, 0.70]},
}
const LAND := Rect2(-10.6, -15.7, 17.4, 23.5)  # the kitchen's ground, x and z: level everywhere. No station leaves it
const FIXED := ["horse", "guest_horse", "gifts", "split_wood", "chopping", "trough"]      # these stay where they are, and their places stay free also when nobody is there
const LEVEL := 0.03                          # so uneven may it be under a station, metres
const NEAR := 0.12                           # what is so near to a station stands on it, or leans on it
const FEET := 0.30                           # half of what one needs to pass
const CELL := 0.20                           # of the net that looks whether everybody still gets everywhere
const WIDE := Vector2i(98, 134)
const CORNER := Vector2(-11.4, -15.6)

var kitchen: Kitchen
var cart: OnCart                             # the pieces on the cart's own table, see on_cart.gd
var up := {}                                 # name -> Lifted: what is being carried right now
var _all_free: Array[Vector3] = []
var _land := PackedByteArray()               # 1: nobody stands there, because of the land itself


## a station in the air, and what goes along with it. All places are seen from the station
class Lifted:
	var base: Transform3D                    # where it stood
	var now: Transform3D                     # and where it is
	var nodes := {}                          # Node3D -> Transform3D
	var tables := []                         # [Table, middle, turn]
	var pieces := {}                         # name in OnCart.ALL -> Transform3D
	var shelved := {}                        # Item -> Transform3D: what lies in its crates, hangs on its pegs
	var homes := {}                          # Item -> Transform3D: whatever belongs there, wherever it is
	var laid := {}                           # number -> Transform3D: the same in Kitchen._laid, also of what has been eaten
	var blocks: Array[Vector3] = []          # as they stood
	var edge := PackedVector2Array()         # points all round it and in it, seen from above
	var hull := PackedVector2Array()         # its outline
	var net := PackedByteArray()             # the net without it, and of which moment that is
	var net_of := -1
	var goals := {}                          # places that one could get to before: name -> x, z


static func at(k: Kitchen) -> Moves:
	return k.get_node_or_null("Moves") as Moves if is_instance_valid(k) else null


func _ready() -> void:
	for i in ALL.size():
		var h: Haul = kitchen.make("haul", FIRST + i, Transform3D())
		h.station = ALL.keys()[i]
		h.moves = self
		h.shelve(true)
	cart = OnCart.new()
	cart.name = "OnCart"
	cart.moves = self
	cart.kitchen = kitchen
	add_child(cart)


func _exit_tree() -> void:
	Places.forget()


func haul(station: String) -> Haul:
	return kitchen.thing(FIRST + ALL.keys().find(station)) as Haul


# ---------------------------------------------------------------- which station

## is it there? Whoever hasn't bought it yet doesn't have it
func here(station: String) -> bool:
	var s: Dictionary = ALL[station]
	if s.has("node"):
		return kitchen.has_node(s.node)
	var spot: String = s.get("table", s.get("spot", ""))
	return kitchen.tables.any(func(t: Table) -> bool: return t.spot == spot)


static func _place(station: String) -> String:
	return ALL[station].get("table", ALL[station].get("ground"))


static func _places(station: String) -> Array:
	return [_place(station)] + ALL[station].get("with", [])


## where it stands in a new game
static func first(station: String) -> Transform3D:
	if Journey.on and Journey.STATIONS.has(station):
		return flat(Journey.STATIONS[station][0], Journey.STATIONS[station][1])
	var place := _place(station)
	if Places.TABLES.has(place):
		return flat(Places.TABLES[place][0], Places.TABLES[place][1])
	return flat(Places.GROUND[place].at, deg_to_rad(Places.GROUND[place].turn))


static func flat(on: Vector2, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(on.x, 0, on.y))


## where it stands: zero on the ground
func stands(station: String) -> Transform3D:
	if up.has(station):
		return up[station].now
	return _where(_place(station))


static func _where(place: String) -> Transform3D:
	if Places.TABLES.has(place):
		var l := Places.line(place)
		return flat(l[0], l[1])
	var g := Places.ground(place)
	return flat(g.at, deg_to_rad(g.turn))


## how far a place is from it, 0: in it. Seen from above
func gap(station: String, p: Vector2) -> float:
	var near := INF
	for place: String in _places(station):
		if Places.TABLES.has(place):
			var l := Places.line(place)
			var q: Vector2 = (p - l[0]).rotated(l[1])
			near = minf(near, (q.abs() - (l[2] if l.size() > 2 else Table.HALF)).max(Vector2.ZERO).length())
			if Stations.has(place):
				for r: Rect2 in Stations.BODY[place].feet:
					near = minf(near, q.distance_to(q.clamp(r.position, r.end)))
		else:
			near = minf(near, Places.gap(place, p))
	for c in _crates(station):
		near = minf(near, _gap_of_crate(c, p))
	for part in kitchen.who("station_reaches"):
		for r: Array in part.station_reaches(station):
			near = minf(near, maxf(0.0, p.distance_to(r[0]) - r[1]))
	return near


func _crates(station: String) -> Array:
	var pantry := kitchen.get_node_or_null("Pantry") as Pantry
	return pantry.station_takes(station).filter(func(n: Node3D) -> bool: return n is Pantry.Crate) if pantry and ALL[station].has("table") else []


static func _gap_of_crate(c: Pantry.Crate, p: Vector2) -> float:
	var q := c.global_transform.affine_inverse() * Vector3(p.x, c.global_position.y, p.y)
	return (Vector2(q.x, q.z).abs() - Vector2(c.half.x, c.half.z)).max(Vector2.ZERO).length()


## the station at this place, "" if there is none. What is in the air isn't at its place, except for `also`, which is only just being lifted
func which(p: Vector2, near := NEAR, also := "") -> String:
	var best := ""
	var least := near
	for s: String in ALL:
		if here(s) and (s == also or not up.has(s)):
			var w := _where(_place(s)).origin
			if Vector2(w.x, w.z).distance_to(p) < 2.4:
				var d := gap(s, p)
				if d < least or d == least and best == "":
					least = d
					best = s
	return best


# ---------------------------------------------------------------- up, along and down again. The same on every device

## Somebody has it in their hands. Gathers all that belongs to it
func lift(station: String) -> Lifted:
	if up.has(station):
		return up[station]
	var u := Lifted.new()
	u.base = stands(station)
	u.now = u.base
	var inv := u.base.affine_inverse()
	for p in kitchen.who("station_lifted"):
		p.station_lifted(station)
	for it in kitchen.items:
		if it is Haul or it is Trug and it.hooked:           # a basket hangs on the cart, also over a station that stands close to it
			continue
		if _on_it(station, it.home.origin) and not it is Trug:
			u.homes[it] = inv * it.home
		if it.shelved and _on_it(station, it.global_position):
			u.shelved[it] = inv * it.global_transform
		elif it.shelved and _on_it(station, it.home.origin) and not it is Trug: # I came into the game while a friend carried it
			u.shelved[it] = inv * it.home
	for p: Array in kitchen._laid:
		if _on_it(station, p[2].origin):
			u.laid[p[1]] = inv * p[2]
	u.edge = _edge(station, inv)
	u.hull = _round(u.edge)
	var s: Dictionary = ALL[station]
	var all: Array = [kitchen.get_node(s.node)] if s.has("node") else []
	for t in kitchen.tables:
		if t.spot in [_place(station), s.get("spot")] or t != kitchen.tables[0] and which(t.at, 0.10) == station:
			var q := inv * Vector3(t.at.x, 0, t.at.y)
			u.tables.append([t, Vector2(q.x, q.z), t.turn - u.base.basis.get_euler().y])
			if t.position != Vector3.ZERO:                   # a stove's little table is only numbers, there is nothing to see of it
				all.append(t)
	for p in kitchen.who("station_takes"):
		all.append_array(p.station_takes(station))
	if ALL[station].has("table"):
		for piece in cart.on_table(ALL[station].table):
			u.pieces[piece] = inv * cart.line(piece).at
		for p in kitchen.who("counter_takes"):               # a butter pot
			all.append_array(p.counter_takes().filter(func(n: Node3D) -> bool: return _on_it(station, n.global_position)))
	for n: Variant in all:
		if is_instance_valid(n) and not u.nodes.has(n):
			u.nodes[n] = inv * n.global_transform
	for b in kitchen.blocks.duplicate():
		if which(Vector2(b.x, b.y), 0.16) == station:
			u.blocks.append(b)
			kitchen.blocks.erase(b)
	u.goals = _goals(station)
	up[station] = u
	return u


## its outline, seen from it, also while nobody has it in their hands
func hull_of(station: String) -> PackedVector2Array:
	return up[station].hull if up.has(station) else _round(_edge(station, stands(station).affine_inverse()))


static func _round(edge: PackedVector2Array) -> PackedVector2Array:
	var hull := Geometry2D.convex_hull(edge)
	if hull.size() > 1 and hull[0].is_equal_approx(hull[-1]):
		hull.remove_at(hull.size() - 1)
	return hull


func _on_it(station: String, p: Vector3) -> bool:
	var o := _where(_place(station)).origin
	if p.y < -0.1 or p.y > 2.4 or Vector2(p.x - o.x, p.z - o.z).length_squared() > 5.8:
		return false
	var q := Vector2(p.x, p.z)
	var far := gap(station, q)
	return far < NEAR and which(q, NEAR, station) == station and (far == 0.0 or kitchen.tables[0].gap(q) > 0.0)      # what is on the cart's table stays there


## what lies on it and isn't held: it goes along as if the station were a tray. Not a basket that hangs on the cart beside it
func loose(station: String) -> Array[Item]:
	var out: Array[Item] = []
	for it in kitchen.items:
		if it.holders.is_empty() and it.inside == null and it.carrier == null and not it.shelved and not it is Haul and not (it is Trug and it.hooked) and _on_it(station, it.global_position):
			out.append(it)
	return out


## it is there now, seen by everybody, in every picture while somebody carries it
func pose(station: String, to: Transform3D) -> void:
	var u: Lifted = up.get(station)
	if u == null or to.is_equal_approx(u.now):
		return
	u.now = to
	for n: Variant in u.nodes:
		if is_instance_valid(n):
			n.global_transform = to * u.nodes[n]
			n.reset_physics_interpolation()
	for piece: String in u.pieces:
		cart.stands(piece, to * u.pieces[piece])
	var turn := to.basis.get_euler().y
	for t: Array in u.tables:
		var q: Vector3 = to * Vector3(t[1].x, 0, t[1].y)
		t[0].at = Vector2(q.x, q.z)
		t[0].turn = turn + t[2]
	for it: Variant in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it.global_transform = to * u.shelved[it]
			it.reset_physics_interpolation()


## Down it goes, there. All who remember a place at it are told. `stood`: Item -> its place on it, if somebody has carried it
func put(station: String, to: Transform3D, stood := {}) -> void:
	if not up.has(station):
		var inv := stands(station).affine_inverse()
		for it in loose(station):
			stood[it] = inv * it.global_transform
	var u := lift(station)
	var by := to * u.base.affine_inverse()
	pose(station, to)
	for it: Variant in stood:                                # one of them may be eaten by now
		if is_instance_valid(it) and it.holders.is_empty() and it.inside == null:
			it.global_transform = to * stood[it]
			it._goal = it.global_transform
			it.reset_physics_interpolation()
	for it: Variant in u.homes:
		if is_instance_valid(it):
			it.home = to * u.homes[it]
	for it: Variant in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it._goal = it.global_transform
	for p: Array in kitchen._laid:
		if u.laid.has(p[1]):
			p[2] = to * u.laid[p[1]]
	var turned := by.basis.get_euler().y
	for place: String in _places(station):
		var w := by * _where(place)
		Places.put(place, Vector2(w.origin.x, w.origin.z), _where(place).basis.get_euler().y + turned)
	for b in u.blocks:
		_block_goes(b, by)
	up.erase(station)
	if ALL[station].has("table"):
		cart.table_goes(station, u, by)
	for p in kitchen.who("station_moved"):
		p.station_moved(station, by)
	var h := haul(station)
	h.global_transform = to
	h._goal = to
	h.home = to
	Paths.forget()


## Its cook sets it down here. Everybody hears the exact place, before they see it let go
func set_down(h: Haul) -> void:
	if h is Shift:
		cart.set_down(h)
		return
	var to := h.on_ground(h.global_transform)
	h.lands(to)
	if kitchen.linked() and multiplayer.get_peers():
		_say_down.rpc(h.station, to.origin.x, to.origin.z, to.basis.get_euler().y)
	if kitchen.host():
		_keep_room.call_deferred()


@rpc("any_peer", "reliable")
func _say_down(station: String, x: float, z: float, turn: float) -> void:
	if not ALL.has(station) or not is_finite(x + z + turn) or not LAND.grow(0.5).has_point(Vector2(x, z)):
		return
	var h := haul(station)
	if h.holders and h.holders[0].cook.peer == multiplayer.get_remote_sender_id():
		h.lands(flat(Vector2(x, z), turn))
		if kitchen.host():
			_keep_room.call_deferred()


# ---------------------------------------------------------------- what isn't bought yet, friends who come later, the saved game

## Wherever it is, there it goes, on this device. A station that isn't there yet will come to that place: everything that is built asks core/places.gd
func goes(station: String, to: Transform3D) -> void:
	all_go({station: to})


## Several at once: first all of them come up, or one that goes where another stands takes along what is on that one
func all_go(to: Dictionary) -> void:
	var stood := {}
	var some := to.keys().filter(func(station: String) -> bool:
		if up.has(station):
			for h: Hand in haul(station).holders.duplicate():
				kitchen._unhold(h.cook.peer, h.number)
		var from := stands(station)
		return from.origin.distance_to(to[station].origin) > 0.0005 or absf(wrapf(from.basis.get_euler().y - to[station].basis.get_euler().y, -PI, PI)) > 0.0005)
	for station: String in some:
		if here(station):
			var inv := stands(station).affine_inverse()
			stood[station] = {}
			for it in loose(station):
				stood[station][it] = inv * it.global_transform
	for station: String in stood:
		lift(station)
	for station: String in some:
		if here(station):
			put(station, to[station], stood[station])
		else:
			_place_goes(station, to[station])


## one that nobody has bought yet
func _place_goes(station: String, to: Transform3D) -> void:
	var from := stands(station)
	var by := to * from.affine_inverse()
	for place: String in _places(station):
		var w := by * _where(place)
		Places.put(place, Vector2(w.origin.x, w.origin.z), w.basis.get_euler().y)
	Paths.forget()


## The host: whatever isn't bought yet must still have its place. If something stands there now, it gets the nearest free one
func _keep_room() -> void:
	for s: String in ALL:
		if not here(s) and not free_for(s, stands(s)):
			var to := free_place(s)
			goes(s, to)
			if kitchen.linked() and multiplayer.get_peers():
				_say_place.rpc(s, to.origin.x, to.origin.z, to.basis.get_euler().y)


@rpc("authority", "reliable")
func _say_place(station: String, x: float, z: float, turn: float) -> void:
	if ALL.has(station) and is_finite(x + z + turn):
		goes(station, flat(Vector2(x, z), turn))


## is nothing there, for a station that nobody carries?
func free_for(station: String, to: Transform3D) -> bool:
	var r: Array = ALL[station].room
	var mid := Vector2(to.origin.x, to.origin.z)
	var tables := near_tables(mid, station)
	var blocks := near_blocks(mid)
	var n := Vector2i((Vector2(r[2], r[3]) / 0.2).ceil())
	for i in n.x + 1:
		for j in n.y + 1:
			var p := to * Vector3(r[0] + r[2] * i / n.x, 0, r[1] + r[3] * j / n.y)
			if out_of(Vector2(p.x, p.z), tables, blocks).distance_to(Vector2(p.x, p.z)) > 0.05:
				return false
	return true


## the free place nearest to where it stands in a new game, with a way to it and past it, its working side to the cart if it has to turn
func free_place(station: String) -> Transform3D:
	var home := first(station)
	if free_for(station, home):
		return home
	var u := Lifted.new()
	u.base = home
	u.now = home
	var r: Array = ALL[station].room
	u.hull = PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[0] + r[2], r[1]), Vector2(r[0] + r[2], r[1] + r[3]), Vector2(r[0], r[1] + r[3])])
	u.goals = _goals(station)
	for ring in range(1, 40):
		for i in ring * 6:
			var on := Vector2(home.origin.x, home.origin.z) + Vector2.from_angle(TAU * i / (ring * 6.0)) * ring * 0.25
			for turn: float in [home.basis.get_euler().y, atan2(-on.x, on.y) + PI if on.length() > 0.5 else 0.0]:
				var to := flat(on, turn)
				if LAND.has_point(on) and free_for(station, to):
					up[station] = u
					var no := _shut_off(station, to)
					up.erase(station)
					if no == "":
						return to
	return home


## where every station is that isn't at its first place, also those nobody has bought: name -> [x, z, degrees]. For friends who come later (Kitchen.whole)
func pack() -> Dictionary:
	var out := {}
	for s: String in ALL:
		var t: Transform3D = up[s].base if up.has(s) else _where(_place(s))
		var f := first(s)
		if t.origin.distance_to(f.origin) > 0.0005 or absf(wrapf(t.basis.get_euler().y - f.basis.get_euler().y, -PI, PI)) > 0.0005:
			out[s] = [snappedf(t.origin.x, 0.0001), snappedf(t.origin.z, 0.0001), snappedf(rad_to_deg(t.basis.get_euler().y), 0.001)]
	out.cart = cart.pack()
	return out


func unpack(w: Dictionary) -> void:
	var to := {}
	for s: String in ALL:
		var l: Variant = w.get(s)
		to[s] = flat(Vector2(l[0], l[1]), deg_to_rad(l[2])) if l is Array and l.size() == 3 and LAND.grow(0.5).has_point(Vector2(l[0], l[1])) else first(s)
	all_go(to)
	cart.unpack(w.get("cart", {}))                           # after the tables they stand on


## for the saved game, see evening/evening.gd
func keep() -> Dictionary:
	var out := pack()
	out.plan = PLAN
	return out


## The same, but perhaps from an older version of the game, whose stations were smaller: what doesn't fit there any more goes to its first place.
## From before the whole camp was laid out anew everything does, or a mortar would stand in the middle of a path and a jug beside the thin counter
func kept(w: Dictionary) -> void:
	if int(w.get("plan", 1)) != PLAN:
		w = {}
	unpack(w)
	for s: String in w:
		if ALL.has(s) and here(s):
			var u := lift(s)
			var to := u.base
			u.base = Transform3D(Basis(), Vector3.INF)       # as if it had never stood there
			var no := in_something(s, to)
			u.base = to
			put(s, to)
			if no:
				push_warning("%s doesn't fit there any more: %s" % [s, no])
				goes(s, free_place(s))


## where nobody walks through it, also for whoever takes the station away again (Kitchen.drop_part)
func _block_goes(b: Vector3, by: Transform3D) -> void:
	var q := by * Vector3(b.x, 0, b.y)
	var n := Vector3(q.x, q.z, b.z)
	kitchen.blocks.append(n)
	for its: Dictionary in kitchen._brought.values():
		var i: int = its.blocks.find(b)
		if i >= 0:
			its.blocks[i] = n


# ---------------------------------------------------------------- where it may stand

## points on its edge and in it, every 20 cm, seen from the station
func _edge(station: String, inv: Transform3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var add := func(where: Transform3D, r: Rect2) -> void:
		var n := Vector2i((r.size / 0.2).ceil()).max(Vector2i.ONE)
		for i in n.x + 1:
			for j in n.y + 1:
				var q := r.position + r.size * Vector2(float(i) / n.x, float(j) / n.y)
				var p := inv * (where * Vector3(q.x, 0, q.y))
				out.append(Vector2(p.x, p.z))
	for place: String in _places(station):
		var where := _where(place)
		if Places.TABLES.has(place):
			var l := Places.line(place)
			var half: Vector2 = l[2] if l.size() > 2 else Table.HALF
			add.call(where, Rect2(-half, half * 2.0))
			if Stations.has(place):
				for r: Rect2 in Stations.BODY[place].feet:
					add.call(where, r)
		else:
			var g := Places.ground(place)
			if g.has("round"):
				for i in 12:
					var p: Vector3 = inv * (where * Vector3(cos(TAU * i / 12.0) * g.round, 0, sin(TAU * i / 12.0) * g.round))
					out.append(Vector2(p.x, p.z))
			else:
				add.call(where, Rect2(g.get("off", Vector2.ZERO) - g.half, g.half * 2.0))
	for c in _crates(station):
		add.call(flat(Vector2(c.global_position.x, c.global_position.z), c.global_basis.get_euler().y), Rect2(-c.half.x, -c.half.z, c.half.x * 2.0, c.half.z * 2.0))
	for part in kitchen.who("station_reaches"):
		for r: Array in part.station_reaches(station):
			for i in 8:
				var p: Vector3 = inv * Vector3(r[0].x + cos(TAU * i / 8.0) * r[1], 0, r[0].y + sin(TAU * i / 8.0) * r[1])
				out.append(Vector2(p.x, p.z))
	return out


## The nearest place for this point of a station that is in nothing else. `tables`, `blocks`: what is near enough to matter
func out_of(p: Vector2, tables: Array, blocks: Array) -> Vector2:
	var q := p.clamp(LAND.position, LAND.end)
	for t: Table in tables:
		q = t.room_for(q, 0.03)
	for b: Vector3 in blocks:
		var r := maxf(b.z - FEET + 0.04, 0.10)               # that is how near one's middle gets, not how big it is
		var d := q - Vector2(b.x, b.y)
		if d.length() < r:
			q = Vector2(b.x, b.y) + (d.normalized() if d.length() > 0.001 else Vector2.UP) * r
	var land := Clearing.room_for(q) - q                     # so far a cook would have to step aside there: a table fits closer to a trunk
	return q + land.normalized() * maxf(0.0, land.length() - Clearing.SHOULDER * 0.85)


func near_tables(p: Vector2, station: String) -> Array:
	var own: Array = up[station].tables.map(func(t: Array) -> Table: return t[0]) if up.has(station) else []
	return kitchen.tables.filter(func(t: Table) -> bool: return t not in own and t.gap(p) < 3.0)


func near_blocks(p: Vector2) -> Array:
	return kitchen.blocks.filter(func(b: Vector3) -> bool: return p.distance_squared_to(Vector2(b.x, b.y)) < 12.0)


## Can it stay here? Level ground, nothing in it, nobody in it, and everybody still gets everywhere: "" is yes, or why not
func may_stand(station: String, to: Transform3D) -> String:
	var no := has_room(station, to)
	return no if no else _shut_off(station, to)


## x, z and how wide: here nothing may stand, though it is empty now. Behind the cart and before it, where the travelers get their bowls, round the
## camp fire, at the seats, on their way in, and where one stands at whatever never moves
func _free() -> Array[Vector3]:
	if _all_free.is_empty():
		for x: float in [-1.2, -0.4, 0.4, 1.2]:
			_all_free.append(Vector3(x, -1.15, 0.30))
			_all_free.append(Vector3(x, 1.15, 0.30))
		_all_free.append(Vector3(Clearing.FIRE.x, Clearing.FIRE.z, 1.12))
		_all_free.append(Vector3(Clearing.CAMP.x, Clearing.CAMP.z, 1.12))
		for g: String in FIXED:
			var c: Vector2 = Places.GROUND[g].cook
			_all_free.append(Vector3(c.x, c.y, 0.25))
		for s: Dictionary in Clearing.camp().seats:
			_all_free.append(Vector3(s.stand[0], s.stand[2], 0.25))
		for p: Array in Clearing.camp().path_in:
			_all_free.append(Vector3(p[0], p[2], 0.45))
		var b := Woods.PARKED
		_all_free.append(Vector3(b[0], b[1], 0.55))
	return _all_free


## The quick half of it, to ask while one walks. Whether it shuts somebody off takes longer
func has_room(station: String, to: Transform3D) -> String:
	var u: Lifted = up[station]
	var no := in_something(station, to)
	if no:
		return no
	var inv := to.affine_inverse()
	for who: Vector2 in _people(station):
		var q := inv * Vector3(who.x, 0, who.y)
		if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), u.hull):
			return "somebody is there"
	return ""


func in_something(station: String, to: Transform3D) -> String:
	var u: Lifted = up[station]
	var mid := Vector2(to.origin.x, to.origin.z)
	var tables := near_tables(mid, station)
	var blocks := near_blocks(mid)
	var fire := Vector2(Clearing.FIRE.x, Clearing.FIRE.z)
	var free := []
	for f: Vector3 in _free():
		if mid.distance_to(Vector2(f.x, f.y)) < 3.2:
			free.append(Vector3(f.x, f.y, ALL[station].fire) if ALL[station].has("fire") and fire.distance_to(Vector2(f.x, f.y)) < 0.01 else f)
	if to.origin.distance_to(u.base.origin) < 0.01:          # it stood here before
		return ""
	var began := to.origin.distance_to(first(station).origin) < 0.01
	var tight := 0.18 if began else 0.05      # the oven leans on a tree in the beginning
	var even := 0.05 if began else LEVEL      # the butcher's stall has a wheel rut under one foot
	for e in u.edge:
		var p3 := to * Vector3(e.x, 0, e.y)
		var p := Vector2(p3.x, p3.z)
		var q := out_of(p, tables, blocks)
		if q.distance_to(p) > tight:
			return "in something at %.2f %.2f, %.2f m" % [p.x, p.y, q.distance_to(p)]
		for g: String in FIXED:
			if Places.gap(g, p) < 0.05:
				return "that is the place of " + g
		for f: Vector3 in free:
			if p.distance_squared_to(Vector2(f.x, f.y)) < f.z * f.z:
				return "somebody has to stand at %.2f %.2f" % [f.x, f.y]
		if absf(Clearing.high(p)) > even or Clearing.water_at(p) > -INF:
			return "not level at %.2f %.2f" % [p.x, p.y]
	return ""


## who stands about: friends and travelers, not the one who carries it
func _people(station: String) -> Array:
	var out := []
	var h := haul(station)
	for c: Cook in kitchen.cooks.values():
		if h.holders.is_empty() or h.holders[0].cook != c:
			out.append(c.place)
	var guests := kitchen.get_node_or_null("Guests")
	for t: Node3D in guests.who.values() if guests else []:
		out.append(Vector2(t.global_position.x, t.global_position.z))
	return out


## places everybody has to get to, as long as one could get there before
func _goals(but: String) -> Dictionary:
	var z := Kitchen.TABLE.y + 0.41
	var out := {"the counter": Vector2(0, -z), "the counter's right end": Vector2(-1.4, -z), "the counter's left end": Vector2(1.4, -z),
		"the bowls": Vector2(0.0, z), "the bowls at the right": Vector2(-1.1, z), "the bowls at the left": Vector2(1.1, z),
		"the fire": Vector2(Clearing.FIRE.x, Clearing.FIRE.z + 0.75), "the travelers' fire": Vector2(Clearing.CAMP.x, Clearing.CAMP.z - 1.1), "the stream": Places.ground("trough").cook, "the road": Vector2(0.4, 10.2), "the pond": Vector2(-6.6, 3.4), "the gifts": Places.ground("gifts").cook,
		"the traveler's horse": Places.ground("guest_horse").cook, "the wood": Places.ground("split_wood").cook, "the chopping block": Places.ground("chopping").cook}
	for s: Dictionary in Clearing.camp().seats:
		out["seat %.1f %.1f" % [s.stand[0], s.stand[2]]] = Vector2(s.stand[0], s.stand[2])
	for p: Array in Clearing.camp().path_in:
		out["the way in %.1f %.1f" % [p[0], p[2]]] = Vector2(p[0], p[2])
	for s: String in ALL:
		if s != but and here(s):
			out[s] = _cook_at(s)
	var net := _net("")
	var seen := _flood(net, Vector2(0, -z))
	for g: String in out.keys():
		if not _reached(seen, out[g]):
			out.erase(g)
	return out


func _cook_at(station: String) -> Vector2:
	var place := _place(station)
	return Places.stand(place) if Places.TABLES.has(place) else Places.ground(place).cook


func _shut_off(station: String, to: Transform3D) -> String:
	var u: Lifted = up[station]
	if u.net.is_empty() or u.net_of != Places.times + up.size() * 100000:
		u.net = _net(station)
		u.net_of = Places.times + up.size() * 100000
	var net := u.net.duplicate()
	var inv := to.affine_inverse()
	var box := Rect2(Vector2(to.origin.x, to.origin.z), Vector2.ZERO)
	for e in u.hull:
		var p := to * Vector3(e.x, 0, e.y)
		box = box.expand(Vector2(p.x, p.z))
	var wide := Geometry2D.offset_polygon(u.hull, FEET - 0.03)
	_each(box.grow(FEET), func(i: int, p: Vector2) -> void:
		var q := inv * Vector3(p.x, 0, p.y)
		if wide and Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), wide[0]):
			net[i] = 1)
	var seen := _flood(net, Vector2(0, -(Kitchen.TABLE.y + 0.41)))
	for g: String in u.goals:
		if not _reached(seen, u.goals[g]):
			return "no way to " + g
	var c := _cook_at(station)
	var old := u.base.affine_inverse() * Vector3(c.x, 0, c.y)
	var new := to * old
	if not _reached(seen, Vector2(new.x, new.z)):
		return "no way to it"
	for who: Vector2 in _people(station):
		if Rect2(CORNER, Vector2(WIDE) * CELL).grow(-0.5).has_point(who) and not _reached(seen, who, 3):
			return "somebody is shut in"
	return ""


# ---------------------------------------------------------------- the net: squares of 20 cm, 1 is where nobody can stand

func _each(box: Rect2, what: Callable) -> void:
	var a := Vector2i(((box.position - CORNER) / CELL).floor()).max(Vector2i.ZERO)
	var b := Vector2i(((box.end - CORNER) / CELL).ceil()).min(WIDE - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			what.call(y * WIDE.x + x, CORNER + Vector2(x, y) * CELL)


func _net(but: String) -> PackedByteArray:
	if _land.is_empty():
		_land.resize(WIDE.x * WIDE.y)
		_each(Rect2(CORNER, Vector2(WIDE) * CELL), func(i: int, p: Vector2) -> void:
			if Clearing.room_for(p, 0.0).distance_to(p) > 0.05:
				_land[i] = 1)
	var out := _land.duplicate()
	var own: Array = up[but].tables.map(func(t: Array) -> Table: return t[0]) if up.has(but) else []
	for t in kitchen.tables:
		if t not in own:
			var r := t.half.length() + 0.6
			_each(Rect2(t.at, Vector2.ZERO).grow(r), func(i: int, p: Vector2) -> void:
				if out[i] == 0 and t.room_for(p, FEET - 0.03).distance_to(p) > 0.001:
					out[i] = 1)
	for b in kitchen.blocks:
		_each(Rect2(Vector2(b.x, b.y), Vector2.ZERO).grow(b.z), func(i: int, p: Vector2) -> void:
			if p.distance_to(Vector2(b.x, b.y)) < b.z - 0.03:
				out[i] = 1)
	return out


func _flood(net: PackedByteArray, from: Vector2) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(net.size())
	var open := PackedInt32Array()
	_each(Rect2(from, Vector2.ZERO).grow(CELL), func(i: int, _p: Vector2) -> void:
		if net[i] == 0 and seen[i] == 0:
			seen[i] = 1
			open.append(i))
	var head := 0
	while head < open.size():
		var i := open[head]
		head += 1
		var x := i % WIDE.x
		for n: int in [i - 1 if x > 0 else -1, i + 1 if x < WIDE.x - 1 else -1, i - WIDE.x, i + WIDE.x]:
			if n >= 0 and n < net.size() and net[n] == 0 and seen[n] == 0:
				seen[n] = 1
				open.append(n)
	return seen


func _reached(seen: PackedByteArray, p: Vector2, near := 2) -> bool:
	var c := Vector2i(((p - CORNER) / CELL).round())
	for y in range(maxi(c.y - near, 0), mini(c.y + near, WIDE.y - 1) + 1):
		for x in range(maxi(c.x - near, 0), mini(c.x + near, WIDE.x - 1) + 1):
			if seen[y * WIDE.x + x]:
				return true
	return false
