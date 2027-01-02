class_name OnCart
extends Node
## What stands fast on the counter, the cutting table and the stoves, and still can be moved from one to the other (Hassan: "change place of stuff"): the fires with the pots on them, the pan's, the burger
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
const ALL := ["pot", "pot_2", "pan", "burgers", "tea", "rest", "tray", "eggs", "breads", "irons", "rest_2"]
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


# ---------------------------------------------------------------- on what

## The counter and the two tables that are as high: each with the part of it where pieces may stand, in its own space. On the counter that ends where the
## bowls that are served stand, the coins and the slips
func woods() -> Array:
	var out := []
	for t in kitchen.tables:
		if in_the_air(t):                                    # somebody walks about with it
			continue
		if t.spot == "":
			out.append([t, Rect2(-t.half.x + 0.02, -t.half.y - 0.017, t.half.x * 2.0 - 0.04, t.half.y + 0.017 + Places.front("served") + 0.02 + (0.17 if Places.other else 0.0))])
		elif t.spot in Places.TALL or t.spot == Journey.TAIL:
			out.append([t, Rect2(-t.half + Vector2(0.02, -0.017), t.half * 2.0 - Vector2(0.04, 0.0))])
	return out


func in_the_air(t: Table) -> bool:
	return moves.up.values().any(func(u: Moves.Lifted) -> bool: return u.tables.any(func(l: Array) -> bool: return l[0] == t))


## is this place on one of them?
func on_wood(p: Vector2, more := 0.0) -> bool:
	return woods().any(func(w: Array) -> bool: return (w[1] as Rect2).grow(more).has_point((w[0] as Table).mine(p)))


## is it over one of them at all, also where the travelers take their bowls? On an open cart things lie there, too
func over_table(p: Vector2) -> bool:
	return woods().any(func(w: Array) -> bool: return Rect2(-w[0].half, w[0].half * 2.0).grow(0.05).has_point((w[0] as Table).mine(p)))


## the nearest place to this one where a piece with this outline round its middle is all on one of them
func keep_on(want: Vector2, round_it: PackedVector2Array) -> Vector2:
	var best := want
	var least := INF
	for w: Array in woods():
		var t: Table = w[0]
		var box := Rect2()
		for p in round_it:
			box = box.expand(p.rotated(t.turn))
		var low: Vector2 = w[1].position - box.position + Vector2.ONE * 0.002
		var high: Vector2 = w[1].end - box.end - Vector2.ONE * 0.002
		if low.x > high.x or low.y > high.y:
			continue
		var q := t.out(t.mine(want).clamp(low, high))
		if q.distance_to(want) < least:
			least = q.distance_to(want)
			best = q
	return best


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
		elif it.shelved and on(l, u.base, it.home.origin):   # I came into the game while a friend carried it
			u.shelved[it] = inv * it.home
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
		if it.holders.is_empty() and it.inside == null and it.carrier == null and not it.shelved and not it is Haul and on(l, l.at, it.global_position):
			out.append(it)
	return out


func pose(piece: String, to: Transform3D) -> void:
	var u: Lifted = up.get(piece)
	if u == null or to.is_equal_approx(u.now):
		return
	u.now = to
	stands(piece, to)
	for n: Variant in u.nodes:
		if is_instance_valid(n):
			n.global_transform = to * u.nodes[n]
	for it: Variant in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it.global_transform = to * u.shelved[it]
			it.reset_physics_interpolation()


## it is there now, only the piece itself
func stands(piece: String, to: Transform3D) -> void:
	for p in kitchen.who("counter_piece_at"):
		if p.counter_pieces().has(piece):
			p.counter_piece_at(piece, to)


## Down it goes, there. `stood`: Item -> its place on it
func put(piece: String, to: Transform3D, stood := {}) -> void:
	if not up.has(piece):
		var inv: Transform3D = line(piece).at.affine_inverse()
		for it in loose(piece):
			stood[it] = inv * it.global_transform
	var u := lift(piece)
	pose(piece, to)
	for it: Variant in stood:
		if is_instance_valid(it) and it.holders.is_empty() and it.inside == null:
			it.global_transform = to * stood[it]
			it._goal = it.global_transform
			it.reset_physics_interpolation()
	for it: Variant in u.homes:
		if is_instance_valid(it):
			it.home = to * u.homes[it]
	for p: Array in kitchen._laid:
		if u.laid.has(p[1]):
			p[2] = to * u.laid[p[1]]
	for it: Variant in u.shelved:
		if is_instance_valid(it) and it.shelved:
			it._goal = it.global_transform
	up.erase(piece)
	for p in kitchen.who("counter_moved"):
		p.counter_moved(piece, to * u.base.affine_inverse())
	var h := haul(piece)
	h.global_transform = to
	h._goal = to
	h.home = to


## It wasn't there and comes now, or comes back: this is its first place. See evening/kits.gd
func comes(piece: String) -> void:
	_first.erase(piece)
	line(piece)


## The host: it has just come with these things on it (`own`), and somebody has put something else where it belongs. It goes to the nearest free place. If there
## is none, small things make room
func finds_room(piece: String, own: Array) -> void:
	var at: Transform3D = line(piece).at
	_with(piece, own, FAR_OFF)                               # as long as it stands there, what stands in its place isn't taken for its own
	var to := at
	var taken := may_stand(piece, at) != "" or in_the_way(piece, at).any(func(it: Item) -> bool: return it.global_position.distance_to(it.home.origin) > 0.04)      # its old neighbours stand close to it
	if taken:
		to = _nearest(piece, at)
	lift(piece)
	var moved := _room(piece, to) if taken else {}
	for a: Array in _aside:                                  # at once, or the pot pushes them off the table first
		(a[0] as Item).freeze = true
		(a[0] as Item).collision_layer = 0
		(a[0] as Item).collision_mask = 0
	_has_come(piece, to, moved, own)
	if (moved or to != at) and kitchen.linked() and multiplayer.get_peers():
		_say_come.rpc(piece, to.origin.x, to.origin.z, to.basis.get_euler().y, moved, PackedInt32Array(own.map(func(it: Item) -> int: return it.id)))


const FAR_OFF := Vector3(40, 0, 0)


## the piece itself, and what came on it, so much further
func _with(piece: String, own: Array, by: Vector3) -> void:
	stands(piece, (line(piece).at as Transform3D).translated(by))
	for it: Item in own:
		it.global_position += by
		it._goal = it.global_transform
		it.home.origin += by
		for p: Array in kitchen._laid:
			if p[1] == it.id:
				p[2] = it.home


func _nearest(piece: String, at: Transform3D) -> Transform3D:
	var some := at
	for ring in range(1, 30):
		for i in ring * 6:
			var v := Vector2.from_angle(TAU * i / (ring * 6.0) + ring) * ring * EVERY
			var to := at.translated(Vector3(v.x, 0, v.y))
			if may_stand(piece, to) == "":
				if in_the_way(piece, to).is_empty():
					return to
				if some == at:
					some = to
	return some


## it stands far off still, see finds_room()
func _has_come(piece: String, to: Transform3D, moved: Dictionary, own: Array) -> void:
	var inv := (line(piece).at as Transform3D).affine_inverse()
	var stood := {}
	for it: Item in own:
		if not it.shelved:
			stood[it] = inv * it.global_transform
	lift(piece)
	put(piece, to, stood)
	_at_home(moved)


@rpc("authority", "reliable")
func _say_come(piece: String, x: float, z: float, turn: float, moved: Dictionary, own: PackedInt32Array) -> void:
	if piece in ALL and here(piece) and is_finite(x + z + turn):
		var its := Array(own).map(kitchen.thing).filter(func(it: Item) -> bool: return it != null and it.holders.is_empty())
		_with(piece, its, FAR_OFF)
		_has_come(piece, _flat(piece, Vector2(x, z), turn), moved, its)


## Its cook sets it down here. Things that lie there go to the nearest free place, and what belongs there belongs somewhere else from now on
func set_down(h: Shift) -> void:
	var to := h.on_ground(h.global_transform)
	h.lands(to)
	var moved := _room(h.station, to)
	_at_home(moved)
	if kitchen.linked() and multiplayer.get_peers():
		_say_down.rpc(h.station, to.origin.x, to.origin.z, to.basis.get_euler().y, moved)


## number of a thing -> where it belongs now
func _room(piece: String, to: Transform3D) -> Dictionary:
	var l := line(piece)
	var taken: Array[Vector3] = []
	var moved := {}
	var all := in_the_way(piece, to).filter(func(it: Item) -> bool: return it.mass <= HEAVY and not it.shelved)
	var own: Array = haul(piece).cargo + (up[piece].shelved.keys() if up.has(piece) else [])      # it stands over the bowl that is in its way: its eggs are not the bowl's
	for it: Item in all.duplicate():                         # a glass stands on its tray: that one goes, with all the glasses
		for o in kitchen.items:
			if not o in all and not o is Haul and not o.shelved and o.holders.is_empty() and o.inside == null and o.mass <= HEAVY and o.global_position.y <= it.global_position.y + 0.001 \
					and o.global_position.distance_squared_to(it.global_position) < 0.16 and it in kitchen.riders(o):
				all.append(o)
	for it in all:
		var with := kitchen.riders(it)                       # what stands on a tray stays on it
		with.assign(with.filter(func(o: Item) -> bool: return not o.shelved and not o in own))
		if all.any(func(o: Item) -> bool: return o != it and it in kitchen.riders(o)):
			continue
		var free := free_place(it, it.global_transform, piece, to, taken, with)
		if free == Vector3.INF:
			continue
		taken.append(Vector3(free.x, free.z, it.wide()))
		var by := Transform3D(Basis(), free - it.global_position)
		for o: Item in [it] + with:
			kitchen._claimed.erase(o.id)
			kitchen.claim(o)
			_aside.append([o, o.global_transform, by * o.global_transform, 0.0])
			if o.home.origin.distance_to(o.global_position) < 0.10:
				moved[o.id] = by * o.home
	for it in kitchen.items:                                 # what is somewhere else right now, but would come back to here
		if not moved.has(it.id) and not (up.has(piece) and up[piece].homes.has(it)) and not it is Haul and it.home.origin.y < Kitchen.TOP + 0.2 and on(l, to, it.home.origin):
			var free := free_place(it, it.home, piece, to, taken, [])
			if free != Vector3.INF:
				taken.append(Vector3(free.x, free.z, it.wide()))
				moved[it.id] = Transform3D(it.home.basis, free)
	return moved


@rpc("any_peer", "reliable")
func _say_down(piece: String, x: float, z: float, turn: float, moved: Dictionary) -> void:
	if not piece in ALL or not is_finite(x + z + turn) or not on_wood(Vector2(x, z), 0.1) or not here(piece):
		return
	var h := haul(piece)
	if h.holders and h.holders[0].cook.peer == multiplayer.get_remote_sender_id():
		h.lands(_flat(piece, Vector2(x, z), turn))
		_at_home(moved)


# ---------------------------------------------------------------- a whole table goes somewhere else, see moves.gd

## what stands on it and isn't in somebody's hands. Two that are just changing places are there first
func on_table(spot: String) -> Array[String]:
	var out: Array[String] = []
	for t in kitchen.tables:
		if t.spot == spot:
			for piece: String in ALL:
				var l := line(piece)
				if l and _slides.has(piece):
					_there(piece)
					l = line(piece)
				if l and not up.has(piece) and t.gap(Vector2(l.at.origin.x, l.at.origin.z)) == 0.0:
					out.append(piece)
	return out


## It stands on the ground again, moved like that. Its pieces are there already; here goes what remembers a place on it
func table_goes(station: String, u: Moves.Lifted, by: Transform3D) -> void:
	var spot: String = Moves.ALL[station].table
	for piece: String in ALL:
		if here(piece) and Places.table_of(piece) == spot:   # also one that stands elsewhere now: here it would be in a new game
			_first[piece] = by * (_first[piece] as Transform3D)
	for piece: String in up:                                 # a friend has it in their hands. If they leave it comes back to here
		if _was_on(station, u, up[piece].base):
			up[piece].base = by * (up[piece].base as Transform3D)
	for some: Dictionary in [homes, _begin]:
		for id: Variant in some:
			if _was_on(station, u, some[id]):
				some[id] = by * (some[id] as Transform3D)
	for piece: String in u.pieces:
		for p in kitchen.who("counter_moved"):
			p.counter_moved(piece, by)
		var h := haul(piece)
		h.global_transform = line(piece).at
		h._goal = h.global_transform
		h.home = h.global_transform


static func _was_on(station: String, u: Moves.Lifted, at: Transform3D) -> bool:
	var r: Array = Moves.ALL[station].room
	var p := u.base.affine_inverse() * at.origin
	return Rect2(r[0], r[1], r[2], r[3]).grow(0.03).has_point(Vector2(p.x, p.z))


# ---------------------------------------------------------------- two change places
# The table is full. What is set down where another piece stands sends that one to where it came from itself.

const ARCH := 0.26                           # metres: over a pot with its ladle
const SLIDES := 0.46                         # seconds
var _slides := {}                            # piece -> [from, to, how far 0..1, Item -> its place on it, how far out it goes, which way is away from the cook]


## what stands there, if the middle is over it
func other_at(piece: String, to: Transform3D) -> String:
	var l := line(piece)
	var off: Vector2 = l.get("off", Vector2.ZERO)
	var mid := to * Vector3(off.x, 0, off.y)
	for o: String in ALL:
		if o != piece and here(o) and not up.has(o) and gap(line(o), line(o).at, mid) < 0.02:
			return o
	return ""


## [where this one would stand, where the other one], or [] if they don't fit
func change(piece: String, to: Transform3D, other: String) -> Array:
	if not up.has(piece) or up.has(other):
		return []
	var l := line(other)
	var away: Vector2 = (l.get("off", Vector2.ZERO) as Vector2)
	var mid: Vector3 = l.at * Vector3(away.x, 0, away.y)
	away = line(piece).get("off", Vector2.ZERO)
	mid -= to.basis * Vector3(away.x, 0, away.y)
	mid.y = to.origin.y
	var base: Transform3D = up[piece].base
	for a: Vector2 in _tries(0.05, 6):
		var one := Transform3D(to.basis, mid + Vector3(a.x, 0, a.y))
		if may_stand(piece, one, other) != "":
			continue
		var hull := _on_table(piece, one)
		for b: Vector2 in _tries(0.04, 6) + _tries(0.08, 8).slice(1):
			var two := Transform3D((l.at as Transform3D).basis, Vector3(base.origin.x + b.x, (l.at as Transform3D).origin.y, base.origin.z + b.y))
			if Geometry2D.intersect_polygons(hull, _on_table(other, two)).is_empty() and may_stand(other, two, piece) == "" and in_the_way(other, two, 0.006, piece).is_empty():
				return [one, two]
		return []
	return []


static func _tries(far: float, many: int) -> Array:
	return [Vector2.ZERO] + range(many).map(func(i: int) -> Vector2: return Vector2.from_angle(TAU * i / many) * far)


func _on_table(piece: String, at: Transform3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in outline(line(piece)):
		var q := at * Vector3(p.x, 0, p.y)
		out.append(Vector2(q.x, q.z))
	return out


## the other one goes there, for everybody
func send(piece: String, to: Transform3D) -> void:
	_slide(piece, to)
	if kitchen.linked() and multiplayer.get_peers():
		_say_slide.rpc(piece, to.origin.x, to.origin.z, to.basis.get_euler().y)


@rpc("any_peer", "reliable")
func _say_slide(piece: String, x: float, z: float, turn: float) -> void:
	if piece in ALL and is_finite(x + z + turn) and on_wood(Vector2(x, z), 0.1) and here(piece) and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_slide(piece, _flat(piece, Vector2(x, z), turn))


func slides(piece: String) -> bool:
	return _slides.has(piece)


func _slide(piece: String, to: Transform3D) -> void:
	if haul(piece).holders:
		return
	if _slides.has(piece):
		_there(piece)
	var from: Transform3D = line(piece).at
	var inv := from.affine_inverse()
	var stood := {}
	for it in loose(piece):
		stood[it] = inv * it.global_transform
	var deep := 0.0
	var t := kitchen.table_at(Vector2(from.origin.x, from.origin.z))
	for p in _on_table(piece, from):
		deep = maxf(deep, t.mine(Vector2(from.origin.x, from.origin.z)).y - t.mine(p).y)
	lift(piece)
	_slides[piece] = [from, to, 0.0, stood, clampf(deep + 0.16, 0.22, 0.34), Basis(Vector3.UP, t.turn).z]
	Sfx.play("wood_knock", from.origin, 0.5, 0.8)


func _go_on(dt: float) -> void:
	for piece: String in _slides.keys():
		var s: Array = _slides[piece]
		s[2] += dt / SLIDES
		if s[2] >= 1.0:
			_there(piece)
			continue
		var t: float = s[2]                                  # what takes its place hovers right over it: out towards the cook first, then over whatever stands between
		var now: Transform3D = (s[0] as Transform3D).interpolate_with(s[1], smoothstep(0.18, 0.82, t))
		now.origin -= s[5] * s[4] * smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.70, 1.0, t))
		now.origin.y += ARCH * smoothstep(0.12, 0.36, t) * (1.0 - smoothstep(0.70, 0.96, t))
		pose(piece, now)
		for it: Variant in s[3]:
			if is_instance_valid(it) and it.holders.is_empty() and it.inside == null:
				it.freeze = true
				it.collision_layer = Item.CARRIED            # it pushes nothing on its way
				it.collision_mask = 0
				it.global_transform = now * s[3][it]
				it._goal = it.global_transform
				it.reset_physics_interpolation()


func _there(piece: String) -> void:
	var s: Array = _slides[piece]
	_slides.erase(piece)
	put(piece, s[1], s[3])
	for it: Variant in s[3]:
		if is_instance_valid(it):
			it.settle()
	Sfx.play("wood_knock", (s[1] as Transform3D).origin, 0.8, 0.6)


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
	_go_on(dt)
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
func may_stand(piece: String, to: Transform3D, without := "") -> String:
	var l := line(piece)
	for was: Transform3D in [first(piece), up[piece].base if up.has(piece) else l.at]:
		if to.is_equal_approx(was) and (was == first(piece) and _nobody_else(piece, to) or up.has(piece)):
			return ""
	for c in outline(l):
		var p := to * Vector3(c.x, 0, c.y)
		if not on_wood(Vector2(p.x, p.z)):
			return "that is not on the table"
	var hits := _touches(piece, to, 1, 0.004, without)
	if hits:
		return "something fast is there: %s" % (hits[0] as Node).get_path()
	for it in in_the_way(piece, to, 0.006, without):
		if it.mass > HEAVY or it.shelved or it.card.has("fixed"):
			return "there is the %s" % it.kind
	return ""


## No other piece has come to its first place, and nothing heavy. What else is there was there in the beginning, and it stood among it
func _nobody_else(piece: String, to: Transform3D) -> bool:
	return not _touches(piece, to, 1, 0.03).any(func(b: Object) -> bool: return of(b) != "") and not in_the_way(piece, to, 0.03).any(func(it: Item) -> bool: return it.mass > HEAVY and not it.shelved)


## what lies where it will stand and doesn't belong to it
func in_the_way(piece: String, to: Transform3D, less := 0.006, without := "") -> Array[Item]:
	var out: Array[Item] = []
	var h := haul(piece)
	var its: Array[Item] = h.cargo if h.holders else loose(piece)
	var shelved: Dictionary = up[piece].shelved if up.has(piece) else {}
	for b in _touches(piece, to, Item.LAYER, less, without):
		var it := b as Item
		while it and it.inside:
			it = it.inside
		if it and not it in out and not it in its and not it is Haul and it.holders.is_empty() and not shelved.has(it) and not (it.shelved and on(line(piece), line(piece).at, it.global_position)):
			out.append(it)
	return out


## the tools in the rest, the bread on its pile
func _shelved(piece: String) -> Array[Item]:
	var l := line(piece)
	return kitchen.items.filter(func(it: Item) -> bool: return it.shelved and not it is Haul and on(l, l.at, it.global_position))


func _takes(l: Dictionary) -> Array:
	var out := []
	for p in kitchen.who("counter_takes"):
		out += p.counter_takes().filter(func(n: Node3D) -> bool: return on(l, l.at, n.global_position))
	return out


## Everything solid over the place it would take, and in the way of what stands on it: a pan reaches out over its coals
func _touches(piece: String, to: Transform3D, layer: int, less: float, without := "") -> Array:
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
	if without:                                              # as if that one weren't there
		var w := line(without)
		own.append((w.body as StaticBody3D).get_rid())
		for n in _takes(w):
			if n is CollisionObject3D:
				own.append(n.get_rid())
		for it in haul(without).cargo + loose(without) + _shelved(without):
			own.append(it.get_rid())
	q.exclude = own
	var space := kitchen.get_world_3d().direct_space_state
	var out := space.intersect_shape(q, 160).map(func(d: Dictionary) -> Object: return d.collider)      # it counts every little body of a thing: six glasses are more than 24
	var inv: Transform3D = (up[piece].now if up.has(piece) else l.at).affine_inverse()
	for it in its:
		if it.kind == "ladle":                               # its long handle finds its way
			continue
		for n in it.get_children():
			if n is CollisionShape3D and n.shape:
				q.shape = n.shape
				q.transform = to * (it.seat if h.holders else inv * it.global_transform) * n.transform
				for d in space.intersect_shape(q, 64):
					if not d.collider in out:
						out.append(d.collider)
	return out


## The nearest place on the table where this thing has room, lying as it lies `now`, also when `piece` stands `to`. INF: none
func free_place(it: Item, now: Transform3D, piece: String, to: Transform3D, taken: Array[Vector3], with: Array[Item]) -> Vector3:
	var l := line(piece) if piece else {}                    # "": for nothing that stands here, only a free place
	var its: Array[RID] = [it.get_rid()]
	if l:
		its.append((l.body as StaticBody3D).get_rid())
	for o: Item in (haul(piece).cargo if l else []) + with:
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
	var wood := []                                           # wherever things may lie: on the counter also where the travelers take them
	for w: Array in woods():
		wood.append([w[0], Rect2(-w[0].half, w[0].half * 2.0).grow(-0.05 - minf(wide, 0.12))])
	var from := Vector2(now.origin.x, now.origin.z)
	for ring in range(1, 50):
		for i in ring * 6:
			var v := from + Vector2.from_angle(TAU * i / (ring * 6.0) + ring) * ring * EVERY
			var p := Vector3(v.x, now.origin.y, v.y)
			if not wood.any(func(w: Array) -> bool: return (w[1] as Rect2).has_point((w[0] as Table).mine(v))) or l and gap(l, to, p) < minf(wide, 0.10) or taken.any(func(t: Vector3) -> bool: return v.distance_to(Vector2(t.x, t.y)) < wide + t.z + 0.01):
				continue
			var by := Transform3D(Basis(), p - now.origin + Vector3.UP * 0.010)
			if some.all(func(s: Array) -> bool:
					s[0].transform = by * s[1]
					return space.intersect_shape(s[0], 1).is_empty()) and not (l and _over(l, to, it, by * now)):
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
			var t: Transform3D = _slides[piece][1] if _slides.has(piece) else up[piece].base if up.has(piece) else l.at
			var f := first(piece)
			if t.origin.distance_to(f.origin) > 0.0005 or t.basis.x.distance_to(f.basis.x) > 0.0005:
				out.pieces[piece] = [snappedf(t.origin.x, 0.0001), snappedf(t.origin.z, 0.0001), t.basis.get_euler().y]
	return out


func unpack(w: Dictionary) -> void:
	var to := {}
	var stood := {}
	for piece: String in ALL:                                # first all of them come up, or one that changes places with another takes along what is on that
		if not here(piece):
			continue
		if _slides.has(piece):
			_there(piece)
		if up.has(piece):
			for h: Hand in haul(piece).holders.duplicate():
				kitchen._unhold(h.cook.peer, h.number)
		var n: Variant = w.get("pieces", {}).get(piece)
		var at: Transform3D = line(piece).at
		var new := _flat(piece, Vector2(n[0], n[1]), n[2]) if n is Array and n.size() == 3 and on_wood(Vector2(n[0], n[1]), 0.1) else first(piece)
		if new.origin.distance_to(at.origin) > 0.0003 or new.basis.x.distance_to(at.basis.x) > 0.0003:
			to[piece] = new
			stood[piece] = {}
			for it in loose(piece):
				stood[piece][it] = at.affine_inverse() * it.global_transform
	for piece: String in to:
		lift(piece)
	for piece: String in to:
		put(piece, to[piece], stood[piece])
	var back := {}
	for id: int in homes:
		if _begin.has(id):
			back[id] = _begin[id]
	_at_home(back)
	homes.clear()
	_at_home(w.get("homes", {}))
