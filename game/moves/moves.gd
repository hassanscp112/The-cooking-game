class_name Moves
extends Node
## Hassan: "make so that i can change place of stuff and stations". Whoever holds the button on a station lifts it with both hands, with everything
## that stands on it, carries it about and sets it down. Friends see it, late friends too, and the game remembers it.
##
## What is held is a Haul, one for every station: a thing nobody sees, whose place is the station's place. So all that things can do, being held by
## one cook and seen by everybody, goes for stations too. This node makes the station follow it (pose), and looks after where it may stand (may_stand).
## Where the stations stand now is told by core/places.gd to whoever asks.

const FIRST := 39900                         # the numbers of the hauls, in the order of ALL: only add at the end

## Every station that can be moved.
##   table, ground  its own place in Places.TABLES or Places.GROUND. Zero is there, on the ground
##   with           other places in GROUND that go along
##   node           the piece of the kitchen that is the station itself: that node stands there
##   holds          so high are the hands, metres over the ground
const ALL := {
	mortar = {table = "back_left", holds = 0.78},
	block = {table = "block", holds = 0.72},
	flour = {table = "end_left", holds = 0.80},
	rice = {table = "back_right", with = ["stove", "tray_step"], holds = 0.78},
	pantry = {table = "end_right", holds = 0.80},
	tannour = {ground = "tannour", node = "Tannour", holds = 0.62},
	lamp = {ground = "lamp", node = "Bakers_Lamp", holds = 1.0},
	oven = {ground = "oven", node = "Oven", holds = 0.62},
	tower = {ground = "tower", node = "Tower", holds = 0.62},
	big_pot = {ground = "big_pot", node = "BigPot", holds = 0.45},
	spit = {ground = "spit", node = "Spit", holds = 0.50},
	manqal = {ground = "manqal", node = "Manqal", holds = 0.78},
	low = {ground = "low_table", spot = "low", holds = 0.56},
	bench = {ground = "animal_bench", spot = "animal_bench", holds = 0.68},
	straw = {ground = "animal_cart", spot = "animal_cart", holds = 0.50},
}
const LAND := Rect2(-8.3, -3.4, 14.8, 11.2)  # the kitchen's ground, x and z: level everywhere. No station leaves it
const LEVEL := 0.03                          # so uneven may it be under a station, metres
const NEAR := 0.12                           # what is so near to a station stands on it, or leans on it
const FEET := 0.30                           # half of what one needs to pass
const CELL := 0.20                           # of the net that looks whether everybody still gets everywhere
const WIDE := Vector2i(86, 76)
const CORNER := Vector2(-9.0, -4.2)

var kitchen: Kitchen
var up := {}                                 # name -> Lifted: what is being carried right now
var later := {}                              # name -> [x, z, radians]: from the saved game, for a station that isn't bought yet
var _land := PackedByteArray()               # 1: nobody stands there, because of the land itself


## a station in the air, and what goes along with it. All places are seen from the station
class Lifted:
	var base: Transform3D                    # where it stood
	var now: Transform3D                     # and where it is
	var nodes := {}                          # Node3D -> Transform3D
	var tables := []                         # [Table, middle, turn]
	var shelved := {}                        # Item -> Transform3D: what lies in its crates, hangs on its pegs
	var homes := {}                          # Item -> Transform3D: whatever belongs there, wherever it is
	var blocks: Array[Vector3] = []          # as they stood
	var edge := PackedVector2Array()         # points all round it and in it, seen from above
	var hull := PackedVector2Array()         # its outline
	var goals := {}                          # places that one could get to before: name -> x, z


static func at(k: Kitchen) -> Moves:
	return k.get_node_or_null("Moves") as Moves if is_instance_valid(k) else null


func _ready() -> void:
	for i in ALL.size():
		var h: Haul = kitchen.make("haul", FIRST + i, Transform3D())
		h.station = ALL.keys()[i]
		h.moves = self
		h.shelve(true)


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
	for it in kitchen.items:
		if it is Haul:
			continue
		if _on_it(station, it.home.origin):
			u.homes[it] = inv * it.home
		if it.shelved and _on_it(station, it.global_position):
			u.shelved[it] = inv * it.global_transform
	u.edge = _edge(station, inv)
	u.hull = Geometry2D.convex_hull(u.edge)
	if u.hull.size() > 1 and u.hull[0].is_equal_approx(u.hull[-1]):
		u.hull.remove_at(u.hull.size() - 1)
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
	for n: Node3D in all:
		if is_instance_valid(n) and not u.nodes.has(n):
			u.nodes[n] = inv * n.global_transform
	for b in kitchen.blocks.duplicate():
		if which(Vector2(b.x, b.y), 0.16) == station:
			u.blocks.append(b)
			kitchen.blocks.erase(b)
	u.goals = _goals(station)
	up[station] = u
	return u


func _on_it(station: String, p: Vector3) -> bool:
	return p.y > -0.1 and p.y < 2.4 and which(Vector2(p.x, p.z), NEAR, station) == station


## what lies on it and isn't held: it goes along as if the station were a tray
func loose(station: String) -> Array[Item]:
	var out: Array[Item] = []
	for it in kitchen.items:
		if it.holders.is_empty() and it.inside == null and not it.shelved and not it is Haul and _on_it(station, it.global_position):
			out.append(it)
	return out


## it is there now, seen by everybody, in every picture while somebody carries it
func pose(station: String, to: Transform3D) -> void:
	var u: Lifted = up.get(station)
	if u == null or to.is_equal_approx(u.now):
		return
	u.now = to
	for n: Node3D in u.nodes:
		if is_instance_valid(n):
			n.global_transform = to * u.nodes[n]
			n.reset_physics_interpolation()
	var turn := to.basis.get_euler().y
	for t: Array in u.tables:
		var q: Vector3 = to * Vector3(t[1].x, 0, t[1].y)
		t[0].at = Vector2(q.x, q.z)
		t[0].turn = turn + t[2]
	for it: Item in u.shelved:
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
	for it: Item in stood:
		if is_instance_valid(it) and it.holders.is_empty() and it.inside == null:
			it.global_transform = to * stood[it]
			it._goal = it.global_transform
			it.reset_physics_interpolation()
	for it: Item in u.homes:
		if is_instance_valid(it):
			it.home = to * u.homes[it]
	for it: Item in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it._goal = it.global_transform
	var turned := by.basis.get_euler().y
	for place: String in _places(station):
		var w := by * _where(place)
		Places.put(place, Vector2(w.origin.x, w.origin.z), _where(place).basis.get_euler().y + turned)
	for b in u.blocks:
		_block_goes(b, by)
	up.erase(station)
	for p in kitchen.who("station_moved"):
		p.station_moved(station, by)
	var h := haul(station)
	h.global_transform = to
	h._goal = to
	h.home = to
	Paths.forget()


## Its cook sets it down here. Everybody hears the exact place, before they see it let go
func set_down(h: Haul) -> void:
	var to := h.on_ground(h.global_transform)
	h.lands(to)
	if kitchen.linked() and multiplayer.get_peers():
		_say_down.rpc(h.station, to.origin.x, to.origin.z, to.basis.get_euler().y)


@rpc("any_peer", "reliable")
func _say_down(station: String, x: float, z: float, turn: float) -> void:
	if not ALL.has(station) or not is_finite(x + z + turn) or not LAND.grow(0.5).has_point(Vector2(x, z)):
		return
	var h := haul(station)
	if h.holders and h.holders[0].cook.peer == multiplayer.get_remote_sender_id():
		h.lands(flat(Vector2(x, z), turn))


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
	var u: Lifted = up[station]
	var mid := Vector2(to.origin.x, to.origin.z)
	var tables := near_tables(mid, station)
	var blocks := near_blocks(mid)
	for e in u.edge:
		var p3 := to * Vector3(e.x, 0, e.y)
		var p := Vector2(p3.x, p3.z)
		if to.origin.distance_to(u.base.origin) < 0.01:      # it stood here before
			break
		var q := out_of(p, tables, blocks)
		if q.distance_to(p) > 0.05:
			return "in something at %.2f %.2f, %.2f m" % [p.x, p.y, q.distance_to(p)]
		if absf(Clearing.high(p)) > LEVEL or Clearing.water_at(p) > -INF:
			return "not level at %.2f %.2f" % [p.x, p.y]
	var inv := to.affine_inverse()
	for who: Vector2 in _people(station):
		var q := inv * Vector3(who.x, 0, who.y)
		if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), u.hull):
			return "somebody is there"
	return _shut_off(station, to)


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
	var out := {"the counter": Vector2(0, -1.15), "the counter's right end": Vector2(-1.4, -1.15), "the counter's left end": Vector2(1.4, -1.15),
		"the bowls": Vector2(0.0, 1.15), "the bowls at the right": Vector2(-1.1, 1.15), "the bowls at the left": Vector2(1.1, 1.15),
		"the fire": Vector2(0.0, 3.15), "the stream": Vector2(0.65, -3.0), "the road": Vector2(0.4, 10.2), "the pond": Vector2(-6.6, 3.4), "the gifts": Places.ground("gifts").cook,
		"the traveler's horse": Places.ground("guest_horse").cook, "the wood": Places.ground("split_wood").cook, "the chopping block": Places.ground("chopping").cook}
	for s: Dictionary in Clearing.camp().seats:
		out["seat %.1f %.1f" % [s.stand[0], s.stand[2]]] = Vector2(s.stand[0], s.stand[2])
	for p: Array in Clearing.camp().path_in:
		out["the way in %.1f %.1f" % [p[0], p[2]]] = Vector2(p[0], p[2])
	for s: String in ALL:
		if s != but and here(s):
			out[s] = _cook_at(s)
	var net := _net("")
	var seen := _flood(net, Vector2(0, -1.15))
	for g: String in out.keys():
		if not _reached(seen, out[g]):
			out.erase(g)
	return out


func _cook_at(station: String) -> Vector2:
	var place := _place(station)
	return Places.stand(place) if Places.TABLES.has(place) else Places.ground(place).cook


func _shut_off(station: String, to: Transform3D) -> String:
	var u: Lifted = up[station]
	var net := _net(station)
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
	var seen := _flood(net, Vector2(0, -1.15))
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
