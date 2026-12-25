class_name OnCart
extends Node
## What stands fast on the cart's table and still can be moved (Hassan: "change place of stuff"): the fires with the pots on them, the pan's, the burger
## iron, the tea's coals, the rest with the knives, the tray for salt. Held by its side it comes up in both hands, with all that stands on it, over
## whatever is in the way; the look says where it goes, the chalk line where it would stand. Loose things that lie there make room.
##
## A part that has such a piece says so:
##   counter_pieces() -> {name: {at = Transform3D, round = radius, or half = Vector2, off = Vector2, high = how high its wood or iron is, body = StaticBody3D}}
##   counter_piece_at(name, to: Transform3D)     it stands there from now on, in every picture while it is carried. The part moves its nodes and
##                                               whatever it remembers; the things on it, and their homes, are moved here
##   counter_takes() -> [Node3D]                 what stands there without being a thing, and goes along if it stands on a piece
##   counter_moved(name, by: Transform3D)        a piece was set down somewhere else, for whoever remembers places in the world

const FIRST := 39950                         # the numbers of what the hands hold, in the order of ALL: only add at the end
const ALL := ["pot", "pot_2", "pan", "burgers", "tea", "rest", "tray", "eggs"]
const TABLE := Rect2(-1.70, -0.757, 3.40, 1.147)      # x and z. Before it lie the bowls that are served, the coins and the slips
const HEAVY := 1.3                           # kilograms: pots, pans and boards don't make room, everything lighter does
const EVERY := 0.05                          # so fine is it looked for a free place, metres

var moves: Moves
var kitchen: Kitchen
var up := {}                                 # name -> Lifted
var homes := {}                              # number of a thing -> where it belongs now, if that isn't where it was laid in the beginning
var _begin := {}                             # number -> where it belonged before that
var _first := {}                             # name -> where it stands in a new game
var _aside := []                             # [Item, from, to, seconds]: what is making room


class Lifted:
	var base: Transform3D
	var now: Transform3D
	var nodes := {}                          # Node3D -> its place on it: a butter pot on the tray
	var shelved := {}                        # Item -> its place on it
	var homes := {}
	var laid := {}                           # Array in Kitchen._laid -> its place on it


func _ready() -> void:
	for i in ALL.size():
		var s: Shift = kitchen.make("shift", FIRST + i, Transform3D())
		s.station = ALL[i]
		s.moves = moves
		s.cart = self
		s.shelve(true)


func haul(piece: String) -> Shift:
	return kitchen.thing(FIRST + ALL.find(piece)) as Shift


# ---------------------------------------------------------------- which piece

## the line of a piece, {} if it isn't there
func line(piece: String) -> Dictionary:
	for p in kitchen.who("counter_pieces"):
		var all: Dictionary = p.counter_pieces()
		if all.has(piece):
			if not _first.has(piece):
				_first[piece] = all[piece].at
			return all[piece]
	return {}


func here(piece: String) -> bool:
	return not line(piece).is_empty()


## whose wood or iron this is
func of(body: Object) -> String:
	for p in kitchen.who("counter_pieces"):
		var all: Dictionary = p.counter_pieces()
		for piece: String in all:
			if all[piece].body == body:
				return piece
	return ""


## how far a place is from the foot of a piece that stands `at`, 0: over it
static func gap(l: Dictionary, at: Transform3D, p: Vector3) -> float:
	var q := at.affine_inverse() * p
	var v := Vector2(q.x, q.z) - (l.get("off", Vector2.ZERO) as Vector2)
	return maxf(0.0, v.length() - l.round) if l.has("round") else (v.abs() - (l.half as Vector2)).max(Vector2.ZERO).length()


## its outline, seen from it
static func outline(l: Dictionary) -> PackedVector2Array:
	var off: Vector2 = l.get("off", Vector2.ZERO)
	var out := PackedVector2Array()
	if l.has("round"):
		for i in 20:
			out.append(off + Vector2.from_angle(TAU * i / 20.0) * l.round)
	else:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			out.append(off + c * l.half)
	return out


# ---------------------------------------------------------------- up, along and down again

func lift(piece: String) -> Lifted:
	if up.has(piece):
		return up[piece]
	var l := line(piece)
	var u := Lifted.new()
	u.base = l.at
	u.now = l.at
	var inv := u.base.affine_inverse()
	for it in kitchen.items:
		if it is Haul:
			continue
		if on(l, u.base, it.home.origin):
			u.homes[it] = inv * it.home
		if it.shelved and on(l, u.base, it.global_position):
			u.shelved[it] = inv * it.global_transform
	for p: Array in kitchen._laid:
		if on(l, u.base, p[2].origin):
			u.laid[p[1]] = inv * p[2]
	for p in kitchen.who("counter_takes"):
		for n: Node3D in p.counter_takes():
			if on(l, u.base, n.global_position) and l.body != n:
				u.nodes[n] = inv * n.global_transform
	up[piece] = u
	return u


## does this place belong to it? What stands on a fire may reach far out over it: its middle counts
static func on(l: Dictionary, at: Transform3D, p: Vector3) -> bool:
	return p.y > Kitchen.TOP - 0.02 and p.y < Kitchen.TOP + 0.75 and gap(l, at, p) < 0.012


## what stands on it and isn't held
func loose(piece: String) -> Array[Item]:
	var out: Array[Item] = []
	var l := line(piece)
	for it in kitchen.items:
		if it.holders.is_empty() and it.inside == null and not it.shelved and not it is Haul and on(l, l.at, it.global_position):
			out.append(it)
	return out


func pose(piece: String, to: Transform3D) -> void:
	var u: Lifted = up.get(piece)
	if u == null or to.is_equal_approx(u.now):
		return
	u.now = to
	for p in kitchen.who("counter_piece_at"):
		if p.counter_pieces().has(piece):
			p.counter_piece_at(piece, to)
	for n: Node3D in u.nodes:
		if is_instance_valid(n):
			n.global_transform = to * u.nodes[n]
	for it: Item in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it.global_transform = to * u.shelved[it]
			it.reset_physics_interpolation()


## Down it goes, there. `stood`: Item -> its place on it
func put(piece: String, to: Transform3D, stood := {}) -> void:
	if not up.has(piece):
		var inv: Transform3D = line(piece).at.affine_inverse()
		for it in loose(piece):
			stood[it] = inv * it.global_transform
	var u := lift(piece)
	pose(piece, to)
	for it: Item in stood:
		if is_instance_valid(it) and it.holders.is_empty() and it.inside == null:
			it.global_transform = to * stood[it]
			it._goal = it.global_transform
			it.reset_physics_interpolation()
	for it: Item in u.homes:
		if is_instance_valid(it):
			it.home = to * u.homes[it]
	for p: Array in kitchen._laid:
		if u.laid.has(p[1]):
			p[2] = to * u.laid[p[1]]
	for it: Item in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it._goal = it.global_transform
	up.erase(piece)
	for p in kitchen.who("counter_moved"):
		p.counter_moved(piece, to * u.base.affine_inverse())
	var h := haul(piece)
	h.global_transform = to
	h._goal = to
	h.home = to


## Its cook sets it down here. Things that lie there go to the nearest free place, and what belongs there belongs somewhere else from now on
func set_down(h: Shift) -> void:
	var to := h.on_ground(h.global_transform)
	h.lands(to)
	var l := line(h.station)
	var taken: Array[Vector3] = []
	var moved := {}
	var all := in_the_way(h.station, to).filter(func(it: Item) -> bool: return it.mass <= HEAVY and not it.shelved)
	for it in all:
		var with := kitchen.riders(it)                       # what stands on a tray stays on it
		if all.any(func(o: Item) -> bool: return o != it and it in kitchen.riders(o)):
			continue
		var free := free_place(it, it.global_transform, h.station, to, taken, with)
		if free == Vector3.INF:
			continue
		taken.append(Vector3(free.x, free.z, it.wide()))
		var by := Transform3D(Basis(), free - it.global_position)
		for o: Item in [it] + with:
			o.set_boss(kitchen.me())
			if kitchen.linked() and multiplayer.get_peers():
				kitchen._say_boss.rpc(o.id, kitchen.me())
			_aside.append([o, o.global_transform, by * o.global_transform, 0.0])
			if o.home.origin.distance_to(o.global_position) < 0.10:
				moved[o.id] = by * o.home
	for it in kitchen.items:                                 # what is somewhere else right now, but would come back to here
		if not moved.has(it.id) and not up[h.station].homes.has(it) and not it is Haul and it.home.origin.y < Kitchen.TOP + 0.2 and on(l, to, it.home.origin):
			var free := free_place(it, it.home, h.station, to, taken, [])
			if free != Vector3.INF:
				taken.append(Vector3(free.x, free.z, it.wide()))
				moved[it.id] = Transform3D(it.home.basis, free)
	_at_home(moved)
	if kitchen.linked() and multiplayer.get_peers():
		_say_down.rpc(h.station, to.origin.x, to.origin.z, to.basis.get_euler().y, moved)


@rpc("any_peer", "reliable")
func _say_down(piece: String, x: float, z: float, turn: float, moved: Dictionary) -> void:
	if not piece in ALL or not is_finite(x + z + turn) or not TABLE.grow(0.1).has_point(Vector2(x, z)) or not here(piece):
		return
	var h := haul(piece)
	if h.holders and h.holders[0].cook.peer == multiplayer.get_remote_sender_id():
		h.lands(_flat(piece, Vector2(x, z), turn))
		_at_home(moved)


func _flat(piece: String, p: Vector2, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, first(piece).origin.y, p.y))


## where it stands in a new game
func first(piece: String) -> Transform3D:
	line(piece)
	return _first.get(piece, Transform3D())


func _at_home(moved: Dictionary) -> void:
	for id: Variant in moved:
		if not moved[id] is Transform3D or not (moved[id] as Transform3D).is_finite():
			continue
		homes[id] = moved[id]
		var it := kitchen.thing(id)
		if it and not _begin.has(id):
			_begin[id] = it.home
		if it:
			it.home = moved[id]
		for p: Array in kitchen._laid:
			if p[1] == id:
				p[2] = moved[id]


## things make room: over whatever is between, not through it
func _process(dt: float) -> void:
	for a: Array in _aside.duplicate():
		var it: Item = a[0] if is_instance_valid(a[0]) else null
		if it == null or it.holders or it.inside or not it.mine():
			_aside.erase(a)
			continue
		a[3] += dt / 0.28
		var t := smoothstep(0.0, 1.0, minf(a[3], 1.0))
		it.freeze = true
		it.collision_layer = 0                               # it pushes nothing on its way
		it.collision_mask = 0
		it.global_transform = (a[1] as Transform3D).interpolate_with(a[2], t).translated(Vector3.UP * sin(PI * t) * 0.10)
		it.reset_physics_interpolation()
		if a[3] >= 1.0:
			_aside.erase(a)
			it.settle()


# ---------------------------------------------------------------- where it may stand

## "" or why not. `to`: on the table
func may_stand(piece: String, to: Transform3D) -> String:
	var l := line(piece)
	for was: Transform3D in [first(piece), up[piece].base if up.has(piece) else l.at]:
		if to.is_equal_approx(was) and (was == first(piece) and _nobody_else(piece, to) or up.has(piece)):
			return ""
	for c in outline(l):
		var p := to * Vector3(c.x, 0, c.y)
		if not TABLE.has_point(Vector2(p.x, p.z)):
			return "that is not on the table"
	var hits := _touches(piece, to, 1, 0.004)
	if hits:
		return "something fast is there: %s" % (hits[0] as Node).get_path()
	for it in in_the_way(piece, to):
		if it.mass > HEAVY or it.shelved or it.card.has("fixed"):
			return "there is the %s" % it.kind
	return ""


## No other piece has come to its first place, and nothing heavy. What else is there was there in the beginning, and it stood among it
func _nobody_else(piece: String, to: Transform3D) -> bool:
	return not _touches(piece, to, 1, 0.03).any(func(b: Object) -> bool: return of(b) != "") and not in_the_way(piece, to, 0.03).any(func(it: Item) -> bool: return it.mass > HEAVY and not it.shelved)


## what lies where it will stand and doesn't belong to it
func in_the_way(piece: String, to: Transform3D, less := 0.006) -> Array[Item]:
	var out: Array[Item] = []
	var h := haul(piece)
	var its: Array[Item] = h.cargo if h.holders else loose(piece)
	var shelved: Dictionary = up[piece].shelved if up.has(piece) else {}
	for b in _touches(piece, to, Item.LAYER, less):
		var it := b as Item
		while it and it.inside:
			it = it.inside
		if it and not it in out and not it in its and not it is Haul and it.holders.is_empty() and not shelved.has(it) and not (it.shelved and on(line(piece), line(piece).at, it.global_position)):
			out.append(it)
	return out


func _takes(l: Dictionary) -> Array:
	var out := []
	for p in kitchen.who("counter_takes"):
		out += p.counter_takes().filter(func(n: Node3D) -> bool: return on(l, l.at, n.global_position))
	return out


## Everything solid over the place it would take, and in the way of what stands on it: a pan reaches out over its coals
func _touches(piece: String, to: Transform3D, layer: int, less: float) -> Array:
	var l := line(piece)
	var q := PhysicsShapeQueryParameters3D.new()
	var high := 0.12
	var off: Vector2 = l.get("off", Vector2.ZERO)
	if l.has("round"):
		var s := CylinderShape3D.new()
		s.radius = l.round - less
		s.height = high
		q.shape = s
	else:
		var b := BoxShape3D.new()
		b.size = Vector3(l.half.x * 2.0 - less, high, l.half.y * 2.0 - less)
		q.shape = b
	q.transform = Transform3D(to.basis, Vector3(to.origin.x, Kitchen.TOP + 0.012 + high * 0.5, to.origin.z) + to.basis * Vector3(off.x, 0, off.y))
	q.collision_mask = layer
	var h := haul(piece)
	var its: Array[Item] = h.cargo if h.holders else loose(piece)
	var own: Array[RID] = [(l.body as StaticBody3D).get_rid()]
	for n in _takes(l):
		if n is CollisionObject3D:
			own.append(n.get_rid())
	for it in its:
		own.append(it.get_rid())
	q.exclude = own
	var space := kitchen.get_world_3d().direct_space_state
	var out := space.intersect_shape(q, 24).map(func(d: Dictionary) -> Object: return d.collider)
	var inv: Transform3D = (up[piece].now if up.has(piece) else l.at).affine_inverse()
	for it in its:
		if it.kind == "ladle":                               # its long handle finds its way
			continue
		for n in it.get_children():
			if n is CollisionShape3D and n.shape:
				q.shape = n.shape
				q.transform = to * (it.seat if h.holders else inv * it.global_transform) * n.transform
				for d in space.intersect_shape(q, 12):
					if not d.collider in out:
						out.append(d.collider)
	return out


## The nearest place on the table where this thing has room, lying as it lies `now`, also when `piece` stands `to`. INF: none
func free_place(it: Item, now: Transform3D, piece: String, to: Transform3D, taken: Array[Vector3], with: Array[Item]) -> Vector3:
	var l := line(piece)
	var its: Array[RID] = [(l.body as StaticBody3D).get_rid(), it.get_rid()]
	for o: Item in haul(piece).cargo + with:
		its.append(o.get_rid())
	var some := []
	for n in it.get_children():
		if n is CollisionShape3D and n.shape:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = n.shape
			q.transform = now * n.transform
			q.margin = 0.006
			q.exclude = its
			q.collision_mask = 1 | Item.LAYER
			some.append([q, q.transform])
	var space := kitchen.get_world_3d().direct_space_state
	var wide := it.wide()
	var wood := Rect2(-1.66, -0.70, 3.32, 1.36).grow(-minf(wide, 0.12))
	var from := Vector2(now.origin.x, now.origin.z)
	for ring in range(1, 50):
		for i in ring * 6:
			var v := from + Vector2.from_angle(TAU * i / (ring * 6.0) + ring) * ring * EVERY
			var p := Vector3(v.x, now.origin.y, v.y)
			if not wood.has_point(v) or gap(l, to, p) < minf(wide, 0.10) or taken.any(func(t: Vector3) -> bool: return v.distance_to(Vector2(t.x, t.y)) < wide + t.z + 0.01):
				continue
			var by := Transform3D(Basis(), p - now.origin + Vector3.UP * 0.010)
			if some.all(func(s: Array) -> bool:
					s[0].transform = by * s[1]
					return space.intersect_shape(s[0], 1).is_empty()) and not _over(l, to, it, by * now):
				return p
	return Vector3.INF


## does it reach over the piece that stands `to`?
static func _over(l: Dictionary, to: Transform3D, it: Item, at: Transform3D) -> bool:
	var b := it.skin.get_aabb()
	for i in 5:
		for j in 5:
			if gap(l, to, at * it.skin.transform * (b.position + b.size * Vector3(i / 4.0, 0.0, j / 4.0))) < 0.004:
				return true
	return false


# ---------------------------------------------------------------- friends who come later, the saved game

func pack() -> Dictionary:
	var out := {pieces = {}, homes = homes.duplicate()}
	for piece: String in ALL:
		var l := line(piece)
		if l:
			var t: Transform3D = up[piece].base if up.has(piece) else l.at
			var f := first(piece)
			if t.origin.distance_to(f.origin) > 0.0005 or t.basis.x.distance_to(f.basis.x) > 0.0005:
				out.pieces[piece] = [snappedf(t.origin.x, 0.0001), snappedf(t.origin.z, 0.0001), t.basis.get_euler().y]
	return out


func unpack(w: Dictionary) -> void:
	for piece: String in ALL:
		if not here(piece):
			continue
		if up.has(piece):
			for h: Hand in haul(piece).holders.duplicate():
				kitchen._unhold(h.cook.peer, h.number)
		var n: Variant = w.get("pieces", {}).get(piece)
		var to := _flat(piece, Vector2(n[0], n[1]), n[2]) if n is Array and n.size() == 3 and TABLE.grow(0.1).has_point(Vector2(n[0], n[1])) else first(piece)
		if to.origin.distance_to((line(piece).at as Transform3D).origin) > 0.0003 or to.basis.x.distance_to((line(piece).at as Transform3D).basis.x) > 0.0003:
			put(piece, to)
	var back := {}
	for id: int in homes:
		if _begin.has(id):
			back[id] = _begin[id]
	_at_home(back)
	homes.clear()
	_at_home(w.get("homes", {}))
