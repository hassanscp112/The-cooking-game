class_name Towers
extends Node
## All piles of food in this kitchen. Any food can lie on any other that is flat enough, in any order, see Tower.
##
## Playing together: everybody is told who put what where and what fell off; how high it lies and how it sways everybody works out alone,
## from the lowest piece, which goes over the net like any other thing.

const MOST := 60                 # pieces in one pile, for slow phones
const SOFT := {bun_bottom = 0.20, bun_top = 0.16, loaf_1 = 0.12, loaf_2 = 0.12, loaf = 0.12, patty = 0.07, cheese_block = 0.10, egg = 0.22, mushroom = 0.10}
const DOME := {bun_top = 0.62, bun_bottom = 0.0}

var kitchen: Kitchen
var all := {}                    # number of the lowest piece -> Tower
var _greet := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	kitchen.cooks_changed.connect(func() -> void: _greet = 1.2)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ---------------------------------------------------------------- what can lie on what

## food that one can put on a pile
func can_lie(o: Item) -> bool:
	return o != null and (o.card.get("food", false) or o.card.has("eaten")) and not o.is_vessel() and not o.card.has("bulk") and not o is Dough and o.wide() < 0.17 and not (o.card.get("any_way", false) and o.mass > 0.5) and not (o is Egg and o.wet)


## something flat enough to begin a pile on
func can_carry(o: Item) -> bool:
	if not can_lie(o) or o.carrier or o.holders or o.inside and not Frying.fries(o.inside):
		return false
	if all.has(o.id):
		return true
	var h: Vector3 = Frying.box_of(o)[0]
	var a := up_of(o)
	return minf(h[(a + 1) % 3], h[(a + 2) % 3]) > 0.026 and h[a] < minf(h[(a + 1) % 3], h[(a + 2) % 3]) * 0.85


## the side of its box that is up: 0, 1 or 2
static func up_of(o: Item) -> int:
	var b: Basis = o.global_basis.orthonormalized() * (Frying.box_of(o)[1] as Transform3D).basis
	return 0 if absf(b.x.y) > maxf(absf(b.y.y), absf(b.z.y)) else 1 if absf(b.y.y) > absf(b.z.y) else 2


## A place on the top of the lowest piece, y up, in its own space
static func seat_of(o: Item) -> Transform3D:
	var box := Frying.box_of(o)
	var t: Transform3D = box[1]
	var a := up_of(o)
	var u: Vector3 = t.basis[a]
	if (o.global_basis * u).y < 0.0:
		u = -u
	var x: Vector3 = t.basis[(a + 1) % 3]
	return Transform3D(Basis(x, u, x.cross(u)), t.origin + u * float(box[0][a]))


func root(t: Tower) -> Transform3D:
	var o := kitchen.thing(t.base)
	var s: Transform3D = t.get_meta("seat")
	if o is Patty:
		s.origin = Vector3.UP * (o.high if s.basis.y.y > 0.0 else 0.0)
	return o.drawn() * s


## Everything a pile has to know about a piece. `on`: the pile's own directions in the world; it keeps the side that is up and the way it points
func layer(o: Item, on: Basis) -> Tower.Layer:
	var box := Frying.box_of(o)
	var h: Vector3 = box[0]
	var t: Basis = box[1].basis
	var a := up_of(o)
	if o is Food and (o.cuts > 0 or o.root != o.id or h[h.min_axis_index()] < h[a] * 0.6):      # a slice lies on its flat side
		a = h.min_axis_index()
	var u: Vector3 = t[a]
	if (o.global_basis * u).y < 0.0:
		u = -u
	var x: Vector3 = t[(a + 1) % 3]
	var now := on.inverse() * o.global_basis.orthonormalized()
	var w := Quaternion((now * u).normalized(), Vector3.UP) * (now * x)      # laid over the short way, without spinning
	var yaw := atan2(-w.z, w.x)
	return lying(o, Basis(Vector3.UP, yaw) * Basis(x, u, x.cross(u)).transposed())


## the same if it is known how it lies there
func lying(o: Item, turn: Basis) -> Tower.Layer:
	var l := Tower.Layer.new()
	var box := Frying.box_of(o)
	var h: Vector3 = box[0]
	var t: Basis = box[1].basis
	var u := turn.transposed() * Vector3.UP
	var a := 0 if absf(u.dot(t.x)) > 0.8 else 1 if absf(u.dot(t.y)) > 0.8 else 2
	var i := (a + 1) % 3
	var x := turn * t[i]
	l.id = o.id
	l.mass = maxf(o.mass, 0.004)
	l.half = Vector3(h[i], h[a], h[3 - a - i])
	l.mid = box[1].origin
	l.turn = turn
	l.form = form(o, turn, l, Vector2(x.x, x.z).normalized())
	l.soft = float(SOFT.get(o.kind, 0.03))
	return l


## its top and its underside. Food that was cut or grew crooked is measured; what is round and flat needs no measuring
static func form(o: Item, turn: Basis, l: Tower.Layer, long: Vector2) -> Tower.Form:
	if o is Food and not DOME.has(o.kind) and o.skin.mesh:
		return Tower.Form.of(o.skin.mesh, Transform3D(turn, -(turn * l.mid)) * (o.skin.get_meta("lay", o.skin.transform) as Transform3D), Vector2(l.half.x, l.half.z).length())
	var dome: float = DOME.get(o.kind, 0.0)
	var over := (turn * Vector3.UP).y > 0.0
	return Tower.Form.plain(l.half, long, true, dome if over else 0.0, 0.0 if over else dome)


## Where each of these comes to lie when they are put there: one goes where you point, a handful is strewn round it
func arrange(on: Item, things: Array[Item], at: Vector2) -> Array[Tower.Layer]:
	var out: Array[Tower.Layer] = []
	var s: Basis = root(all[on.id]).basis if all.has(on.id) else on.drawn().basis * seat_of(on).basis
	var room := reach(on)
	var n := things.size()
	for k in n:
		var l := layer(things[k], s)
		if n > 1:
			var far := maxf(0.012, room - maxf(l.half.x, l.half.z) * 0.8)
			var r := far * 0.72 if n < 7 else far * sqrt((k + 0.5) / n)
			var a := TAU * k / n if n < 7 else k * 2.39996
			l.at = at * 0.4 + Vector2(cos(a), sin(a)) * r
		else:
			l.at = at
		out.append(l)
	return out


## how far from the middle the top of it reaches
func reach(on: Item) -> float:
	if all.has(on.id):
		return minf(all[on.id].foot.x, all[on.id].foot.y)
	var h: Vector3 = Frying.box_of(on)[0]
	var a := up_of(on)
	return minf(h[(a + 1) % 3], h[(a + 2) % 3])


func high(on: Item) -> float:
	return all[on.id].high if all.has(on.id) else 0.0


func top(on: Item) -> Transform3D:
	return root(all[on.id]) if all.has(on.id) else on.drawn() * seat_of(on)


## the lowest piece of the pile this belongs to, or null
func base_of(o: Item) -> Item:
	if o == null:
		return null
	if all.has(o.id):
		return o
	return o.inside if o.inside and all.has(o.inside.id) and all[o.inside.id].find(o.id) >= 0 else null


## What a look goes to: [the lowest piece, where on its top], or []. `far`: nothing further than this counts
func aim(from: Vector3, n: Vector3, far: float, but: Array[Item]) -> Array:
	var best := []
	for o in kitchen.items:
		if o in but or not (all.has(o.id) or can_carry(o)) or o.holders or o.shelved:      # shelved: nobody builds in the crate
			continue
		var t := top(o)
		if t.basis.y.y < 0.9 or t.origin.distance_to(from) > 1.9:
			continue
		var r := reach(o)
		var h := high(o)
		var y := t.origin.y + h
		var p := Vector3.INF
		if n.y < -0.02:
			p = from + n * ((y - from.y) / n.y)
		var d := Vector2(p.x - t.origin.x, p.z - t.origin.z).length() if p != Vector3.INF else INF
		if d > r * 1.15 and h > 0.004:                         # its side: the nearest place on its axis
			var q := Geometry3D.get_closest_points_between_segments(from, from + n * 2.4, t.origin, t.origin + Vector3.UP * h)
			var off := q[0].distance_to(q[1])
			if off > r * 1.05:
				continue
			p = q[0]
			d = 0.0
			var l := t.affine_inverse() * p
			p = t * Vector3(clampf(l.x, -r, r) * 0.6, h, 0.0)
		elif d > r * (1.15 if h > 0.0 else 1.0):
			continue
		var away := from.distance_to(p)
		if away < far + 0.10:
			far = away - 0.10
			var l := t.affine_inverse() * p
			best = [o, Vector2(l.x, l.z).limit_length(r)]
	return best


## Number of the bun, or the half of a bread, that closes this pile: what comes now goes under it. 0: there is none
func lid_of(on: Item) -> int:
	var t: Tower = all.get(on.id)
	var top_ := kitchen.thing(t.layers[-1].id) if t and t.layers else null
	return top_.id if top_ and top_.kind in LIDS else 0


const LIDS := ["bun_top", "loaf_1", "loaf_2", "loaf"]
const STICKS := 0.25               # cheese that has run so far sticks to what it lies on


## What a hand takes that points at this: all of a pile that has its lid on or still lies on the iron, else this piece. Cheese that has run down over
## something comes along with that. `it` itself if it is in no pile
func meant(it: Item) -> Item:
	var base := base_of(it)
	if base == null or base == it:
		return it
	if base.inside or lid_of(base):
		return base
	return sticks(it, base, all[base.id].layers)


func sticks(it: Item, base: Item, layers: Array[Tower.Layer]) -> Item:
	var b := get_parent() as Burgers
	while b.melts.has(it.id) and b.melts[it.id].much > STICKS:
		var i := layers.find_custom(func(l: Tower.Layer) -> bool: return l.id == it.id)
		if i < 0:
			break
		var j := layers[i].on[0] if layers[i].on else -1        # -1: the lowest piece
		it = kitchen.thing(layers[j].id) if j >= 0 else base
		if it == null:
			return base
	return it


## what people call it: a bun with meat in it is a burger
func _called(t: Tower, on: Item) -> void:
	if not on.kind in ["bun_bottom", "loaf_1", "loaf_2"]:
		return
	var full := lid_of(on) != 0 and t.layers.size() > 1
	on.holds_what = "" if not full else "Burger" if t.layers.any(func(l: Tower.Layer) -> bool: return kitchen.thing(l.id) is Patty) else "Sandwich"


# ---------------------------------------------------------------- putting on

## `lid`: number of the piece on top of it if these go under that, 0: on top of everything. `way`: the side on which it is open, seen from the pile
func put(on: Item, what: Array[Tower.Layer], lid := 0, way := Vector2.RIGHT) -> void:
	var ids := PackedInt32Array()
	var ats := PackedVector2Array()
	var turns: Array[Basis] = []
	for l in what:
		ids.append(l.id)
		ats.append(l.at)
		turns.append(l.turn)
	kitchen.claim(on)
	_put_now(on.id, ids, ats, turns, false, lid, way)
	if _friends():
		_hear_put.rpc(on.id, ids, ats, turns, false, lid, way)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_put(base: int, ids: PackedInt32Array, ats: PackedVector2Array, turns: Array[Basis], still: bool, lid := 0, way := Vector2.RIGHT) -> void:
	if not way.is_finite() or ids.size() != ats.size() or ids.size() != turns.size() or ids.size() > MOST or not turns.all(func(b: Basis) -> bool: return b.is_finite() and absf(b.determinant()) > 0.5):
		return
	for a in ats:
		if not a.is_finite() or a.length() > 0.3:
			return
	_put_now(base, ids, ats, turns, still, lid, way)


func _put_now(base: int, ids: PackedInt32Array, ats: PackedVector2Array, turns: Array[Basis], still: bool, lid := 0, way := Vector2.RIGHT) -> void:
	var on := kitchen.thing(base)
	if on == null or on.id in ids:
		return
	var t: Tower = all.get(base)
	if t == null:
		t = _new(on)
	var fry := kitchen.get_node_or_null("Frying") as Frying
	var inv := root(t).affine_inverse()
	var on_top: Tower.Layer = t.layers.pop_back() if lid and t.layers and t.layers[-1].id == lid and not lid in ids else null
	for i in ids.size():
		var o := kitchen.thing(ids[i])
		if o == null or t.find(o.id) >= 0 or t.layers.size() >= MOST:
			continue
		var was := inv * o.drawn()
		for h in o.holders.duplicate():
			kitchen._unhold(h.cook.peer, h.number)
		if o.inside:
			if fry and fry.pans.has(o.inside.id):
				fry._free(fry.pans[o.inside.id], o.id)
			elif o.inside.cargo.has(o):
				o.inside.cargo.erase(o)
				if o.inside.cargo.is_empty():
					o.inside.piled = false
			o.inside = null
		o.shelved = false
		var turn := turns[i].orthonormalized()
		var l := lying(o, turn)
		l.at = ats[i]
		_add(t, on, o, l)
		if all.has(o.id):                                    # a pile on a pile: from now on it is one
			var up: Tower = all[o.id]
			var b: Basis = turn * (up.get_meta("seat") as Transform3D).basis
			all.erase(o.id)
			for m in up.layers:
				var c := b * Vector3(m.at.x, 0, m.at.y)
				var n := lying(kitchen.thing(m.id), b * m.turn)
				n.at = l.at + Vector2(c.x, c.z)
				_add(t, on, kitchen.thing(m.id), n)
		l.set_meta("was", was)
	if on_top:
		t.layers.append(on_top)
		if not still:
			on_top.open = 1.0
			on_top.way = way.normalized() if way.length() > 0.1 else Vector2.RIGHT
			on_top.kept = maxf(on_top.kept, 0.10)
	t.settle()
	for i in t.layers.size():
		var l := t.layers[i]
		if l.has_meta("was"):
			var from: Transform3D = l.get_meta("was")
			l.remove_meta("was")
			if not still:
				l.fall = clampf((from * l.mid).y - t.place(i).origin.y - (t.place(i).basis * l.mid).y, 0.0005, 0.25)
				l.speed = 0.35
				for k in l.over:
					if t.layers[k].fall <= 0.0:
						t.layers[k].fall = l.fall
						t.layers[k].speed = l.speed
	if on.get_meta("eaten", 0.0) > 0.0:                        # we came late, and somebody has eaten of it
		(get_parent() as Burgers).eaten_from(on, on.get_meta("eaten"))


func _new(on: Item) -> Tower:
	var t := Tower.new()
	t.base = on.id
	t.set_meta("seat", seat_of(on))
	_stand(t, on)
	return t


## the top of the lowest piece, where the pile begins
func _stand(t: Tower, on: Item) -> void:
	var l := lying(on, (t.get_meta("seat") as Transform3D).basis.transposed())
	t.foot = Vector2(l.half.x, l.half.z)
	t.foot_form = l.form
	for k in l.form.up.size():
		l.form.up[k] -= l.half.y
	all[on.id] = t


func _add(t: Tower, on: Item, o: Item, l: Tower.Layer) -> void:
	if o == null:
		return
	o.ride(null)
	o.set_boss(on.boss)
	o.inside = on
	o.afloat = true                                          # we move it, everywhere alike
	o.by_spoon = false
	if not o.skin.has_meta("lay"):
		o.skin.set_meta("lay", o.skin.transform)
	o.settle()
	t.layers.append(l)


# ---------------------------------------------------------------- coming off

## it is a thing by itself again
func _loose(o: Item) -> void:
	if o == null:
		return
	if o.skin.has_meta("lay"):
		o.skin.transform = o.skin.get_meta("lay")
		o.skin.remove_meta("lay")
	o.afloat = false
	o.by_spoon = false
	if o.inside and not o.inside.cargo.has(o):
		o.inside = null
	o.settle()


## Somebody took this piece: what lies on it goes with it, and is a pile of its own
func _split(t: Tower, i: int) -> void:
	var l := t.layers[i]
	var o := kitchen.thing(l.id)
	var with := l.over.duplicate()
	with.sort()
	var rest: Array[Tower.Layer] = []
	var up: Array[Tower.Layer] = []
	for k in t.layers.size():
		if k in with:
			up.append(t.layers[k])
		elif k != i:
			rest.append(t.layers[k])
	t.layers = rest
	_loose(o)
	if up and o:
		var n := _new_from(o, l)
		var b: Basis = (l.turn * (n.get_meta("seat") as Transform3D).basis).inverse()
		for m in up:
			var c := b * Vector3(m.at.x - l.at.x, 0, m.at.y - l.at.y)
			var p := kitchen.thing(m.id)
			if p:
				var q := lying(p, b * m.turn)
				q.at = Vector2(c.x, c.z)
				p.inside = o
				p.set_boss(o.boss)
				n.layers.append(q)
		n.settle()
		n.sway = t.sway * 0.5
		n.sway_v = t.sway_v
	elif up:
		for m in up:
			_loose(kitchen.thing(m.id))
	t.settle()


## the pile that stood on this piece while it was in another one
func _new_from(o: Item, l: Tower.Layer) -> Tower:
	var t := Tower.new()
	var u := l.turn.transposed() * Vector3.UP
	var x := l.turn.transposed() * Vector3.RIGHT
	t.base = o.id
	t.set_meta("seat", Transform3D(Basis(x, u, x.cross(u)).orthonormalized(), l.mid + u * l.half.y))
	_stand(t, o)
	return t


## These come down. Whoever moves the lowest piece says so
func fall(t: Tower, which: PackedInt32Array, more := Vector3.ZERO) -> void:
	var at := root(t)
	var ids := PackedInt32Array()
	var places: Array[Transform3D] = []
	var speeds := PackedVector3Array()
	for i in which:
		var l := t.layers[i]
		var s := t.shift(l.y)
		var own := Vector3(s[0].x, 0, s[0].y).normalized() * t.sway_v.length() * clampf(l.y / maxf(t.high, 0.02), 0.2, 1.0) * signf(t.sway.dot(t.sway_v))
		ids.append(l.id)
		var p := at * t.place(i)
		p.origin.y += 0.0015 * (ids.size())
		places.append(p.orthonormalized())
		speeds.append((at.basis * own + more + t._v).limit_length(2.0))
	_fall_now(t.base, ids, places, speeds)
	if _friends():
		_hear_fall.rpc(t.base, ids, places, speeds)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_fall(base: int, ids: PackedInt32Array, places: Array[Transform3D], speeds: PackedVector3Array) -> void:
	if ids.size() == places.size() and ids.size() == speeds.size() and places.all(func(p: Transform3D) -> bool: return p.is_finite()):
		_fall_now(base, ids, places, speeds)


func _fall_now(base: int, ids: PackedInt32Array, places: Array[Transform3D], speeds: PackedVector3Array) -> void:
	var t: Tower = all.get(base)
	if t == null:
		return
	for i in ids.size():
		var k := t.find(ids[i])
		var o := kitchen.thing(ids[i])
		if k < 0:
			continue
		t.layers.remove_at(k)
		if o == null:
			continue
		_loose(o)
		o.global_transform = places[i]
		o.reset_physics_interpolation()
		if o.mine():
			o.fly(speeds[i].limit_length(4.0), Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.8)
			kitchen._still[o.id] = false
		else:
			o.hear(places[i], speeds[i])
	t.settle()


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if _greet > 0.0:
		_greet -= dt
		if _greet <= 0.0 and _friends() and kitchen.host():
			_say_all()
	for id: int in all.keys():
		var t: Tower = all.get(id)
		if t:
			_one(t, dt)


func _one(t: Tower, dt: float) -> void:
	var on := kitchen.thing(t.base)
	if on == null:
		for l in t.layers:
			_loose(kitchen.thing(l.id))
		all.erase(t.base)
		return
	for i in range(t.layers.size() - 1, -1, -1):
		if i < t.layers.size():
			var o := kitchen.thing(t.layers[i].id)
			if o == null or o.inside != on or o.holders:
				_split(t, i)
	if t.layers.is_empty():
		all.erase(t.base)
		on.holds_what = "" if on is not Patty else on.holds_what
		return
	if t.layers.size() != t.counted:
		t.counted = t.layers.size()
		_called(t, on)
	if t.held != not on.holders.is_empty():
		t.held = not t.held
		t.calm = 0.8 if t.held else 0.0
	var at := root(t)
	t.frame(at, dt)
	var hidden: bool = t.held or on.by_spoon
	for i in t.layers.size():
		var l := t.layers[i]
		var o := kitchen.thing(l.id)
		if l.fall < 0.0:
			_lands(t, l, o)
		if o.boss != on.boss:
			o.set_boss(on.boss)
		if o.by_spoon != hidden:
			o.by_spoon = hidden
			o.settle()
		var p := (at * t.place(i)).orthonormalized()
		o.global_transform = p
		var k := l.thick * (1.0 - t.give * clampf(l.soft * 6.0, 0.2, 1.3))
		var u := l.turn.transposed() * Vector3.UP
		var s := Basis(Vector3.RIGHT + u * u.x * (k - 1.0), Vector3.UP + u * u.y * (k - 1.0), Vector3.BACK + u * u.z * (k - 1.0))
		o.skin.transform = Transform3D(s, l.mid - s * l.mid) * (o.skin.get_meta("lay") as Transform3D)
	if not on.mine():
		return
	if at.basis.y.y < 0.72:                                   # tipped over
		fall(t, PackedInt32Array(range(t.layers.size())))
		return
	var i := t.gives_way()
	if i >= 0:
		var which := t.layers[i].over.duplicate()
		which.append(i)
		which.sort()
		var l := t.layers[i]
		var out := at.basis * Vector3(l.at.x - l.rest.x, 0, l.at.y - l.rest.y)
		fall(t, which, out.normalized() * 0.22)


func _lands(t: Tower, l: Tower.Layer, o: Item) -> void:
	l.fall = 0.0
	var hard := clampf(l.speed / 1.4, 0.2, 1.0) * clampf(l.mass / 0.05, 0.3, 1.6)
	t.give_v += 2.6 * hard
	t.sway_v += (l.at - l.rest * 0.5) * 9.0 * hard * smoothstep(0.0, 0.25, t.high) + Vector2(_rng.randfn(), _rng.randfn()) * 0.05 * hard
	l.speed = 0.0
	var sound: String = o.card.get("sound", "soft")
	Sfx.play(sound, o.global_position, clampf(0.22 + 0.25 * hard, 0.0, 0.6), _rng.randf_range(0.85, 1.1))


func _say_all() -> void:
	for id: int in all:
		var ids := PackedInt32Array()
		var ats := PackedVector2Array()
		var turns: Array[Basis] = []
		for l: Tower.Layer in all[id].layers:
			ids.append(l.id)
			ats.append(l.at)
			turns.append(l.turn)
		_hear_put.rpc(id, ids, ats, turns, true)
