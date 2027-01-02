class_name Pizzas
extends Node3D
## All pizzas in the kitchen. A dough that is flat enough becomes one with the first thing that lands on it, whatever that is: a piece from
## a hand, a knife or a board, strewn cheese, sauce out of a ladle. What one Pizza is and how it bakes: pizza.gd.
##
## Playing together: whoever scatters says what landed where. Everybody bakes alike, and now and then the host says how brown it really is.

const FLIES := 90                        # shreds in the air at once
const TELL := 0.1
const TRUTH := 3.0
const CROCK := 39810                    # its number and that of its ladle, the same for everybody
const WHEEL := 39812                    # and the wheel that cuts

var kitchen: Kitchen
var all := {}                            # number of the dough -> Pizza
var tubs: Array[Tub] = []
var shelf: PizzaShelf
var _boards := []                        # what one sees of it
var _flat: Array[Dough] = []
var _sliced: Array[PizzaSlice] = []
var _steam := Wisps.new()
var _look := 0
var _air := {}                           # what is strewn -> the MultiMesh of what falls through the air
var _falls := []                         # [dough's number, from, to (on the dough), seconds, how long, millilitres, turn, what]
var _say := {}                           # [number of the dough, what] -> where I strewed, for the others
var _strokes := {}                       # and where I spread
var _tell := 0.0
var _bake := 0.0
var _truth := 0.0
var _oven: Node
var strings := CheeseStrings.new()


## on a journey they run out, see Stock.pile(): so many handfuls are in a full one
const FULL := 12
const WARE := "pizza_basket"
const SEEN := 8                          # so many heights its heap has


## The wooden tub with torn cheese, or one of the little bowls. Whatever part of it you point at, there is a handful for you, as long as there is anything in it
class Tub:
	extends Pantry.Crate
	var id := -1
	var wait := 0.0
	var wide := 0.14
	var up := 0.082                      # so high lies the handful in it when it is full
	var deep := 0.030                    # and so much lower its heap is when there is hardly anything left
	var full_to := 1.0                   # what one sees of it
	var lay := false                     # the handful, until somebody takes it
	var all: Pizzas
	var _pours := 0.0

	func lies_at() -> Transform3D:
		return global_transform * Transform3D(Basis(), Vector3(0, up - deep * (1.0 - full_to), 0))

	## somebody empties a basket over it: everything goes where it belongs
	func gets_pieces(lip: Vector3, dt: float) -> void:
		_pours += dt
		while _pours > 0.05:
			_pours -= 0.05
			var to: Tub = all.tubs.pick_random()
			Toss.at(kitchen).go(load("res://market/filled.gd").bit(to.kind), Transform3D(Basis(Vector3.UP, randf() * TAU), lip), func() -> Variant: return to.lies_at().translated(Vector3.DOWN * 0.02), 0.0, Callable() if randf() > 0.3 else Sfx.play.bind("soft", to.global_position, 0.25, randf_range(0.9, 1.1)))

	func gives(_p: Vector3) -> Item:
		return kitchen.thing(id)

	func over(p: Vector3) -> bool:
		var q := global_transform.affine_inverse() * p
		return Vector2(q.x, q.z).length() < wide and q.y > 0.0 and q.y < 0.24


func _ready() -> void:
	strings.kitchen = kitchen
	add_child(strings)
	add_child(_steam)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_set_table()


## Its own step behind the bakers' bench. From your right to your left: the tub with the cheese, the crock with the sauce, five bowls with a hand's
## width between them, and a ladle that waits in the sauce, so that nobody has to come with the one out of the soup.
## Each of them has worn a ring into the wood, see tools/stations/bakers_bench.py
func _set_table() -> void:
	shelf = PizzaShelf.of(kitchen.bring_table("end_left"))
	kitchen.tables.append(shelf)
	kitchen.add_child(shelf)
	var spot := func(x: float, z: float, turn: float) -> Transform3D:
		var p := shelf.out(Vector2(x, z))
		return Transform3D(Basis(Vector3.UP, shelf.turn + turn), Vector3(p.x, shelf.top + 0.001, p.y))
	var skin := Paint.part("res://pizza/pizza.glb", "Tub")
	skin.material_override = Paint.mat("res://pizza/pots.png")
	var c := _tub("melting_cheese", spot.call(-0.74, 0.0, 0.7), 0.135, 0.085, 0.082)
	c.add_child(skin)
	var heap := MeshInstance3D.new()
	heap.name = "Heap"
	heap.mesh = Shreds.heap(0.118, 0.034, 34, 7)
	heap.material_override = Paint.mat("res://pizza/strewn.png")
	heap.position.y = 0.054
	heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(heap)
	_set_bowls(spot)
	if not kitchen.by_id.has(WHEEL):                          # it lies at the end of the step, on its side: on the rim of its disc and the knob of its handle
		var t: Transform3D = spot.call(0.965, 0.062, deg_to_rad(-158.0))
		kitchen.make("pizza_wheel", WHEEL, Transform3D(t.basis * Basis(Vector3.RIGHT, deg_to_rad(-3.4)) * Basis(Vector3.BACK, PI / 2), t.origin + Vector3.UP * 0.0052))
	if kitchen.host():
		for one in tubs:
			_stock(one, _next_number(), false)
	if kitchen.by_id.has(CROCK) or kitchen.by_id.has(CROCK + 1):           # a friend told us already
		return
	kitchen.make("sauce_crock", CROCK, spot.call(-0.40, 0.0, 0.3))
	kitchen.make("ladle", CROCK + 1, _in_crock())


## where the ladle waits: in the crock, its long handle over the rim to your right and away from you, so that it lies over nothing
func _in_crock() -> Transform3D:
	var c := kitchen.thing(CROCK)
	var arm := Basis(Vector3.UP, shelf.turn) * Vector3(-0.80, 0, 0.60)
	return Transform3D(Basis(Vector3.UP, atan2(arm.x, arm.z)), c.global_position + Vector3.UP * (float(Cards.all.sauce_crock.solid[0].floor) + 0.043))      # level its handle just clears the rim


## the ladle, while it waits in the crock on this step, or null
func in_crock() -> Item:
	var c := kitchen.thing(CROCK)
	var l := kitchen.thing(CROCK + 1)
	if c == null or l == null or c.holders or l.holders or c.global_basis.y.y < 0.9:
		return null
	var off := l.global_position - c.global_position
	return l if Vector2(off.x, off.z).length() < 0.08 and absf(off.y) < 0.12 else null


## The crock's own ladle goes back into it, wherever on this table or its shelf you point: it is far too long to lie beside a dough
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it.id != CROCK + 1 or hit.is_empty():
		return null
	var c := kitchen.thing(CROCK)
	if c == null or not c.holders.is_empty() or c.global_basis.y.y < 0.9 or shelf.gap(Vector2(c.global_position.x, c.global_position.z)) > 0.0:
		return null
	var p: Vector3 = hit.position
	var here := Vector2(p.x, p.z)
	if hit.collider != c and minf(shelf.gap(here), shelf.behind.gap(here)) > 0.0:
		return null
	return _in_crock()


func _tub(kind: String, where: Transform3D, wide: float, tall: float, up: float) -> Tub:
	var c := Tub.new()
	c.name = "Tub_" + kind
	c.all = self
	c.kitchen = kitchen
	c.kind = kind
	c.wide = wide + 0.005
	c.up = up
	c.collision_layer = 1
	c.collision_mask = 0
	c.transform = where
	add_child(c)
	var s := CylinderShape3D.new()
	s.radius = wide
	s.height = tall
	var b := CollisionShape3D.new()
	b.shape = s
	b.position.y = tall * 0.5
	c.add_child(b)
	tubs.append(c)
	return c


## what goes along when a cook moves the flour table, see moves/
func station_takes(station: String) -> Array:
	return _boards + tubs if station == "flour" else []


## All that is drawn of the bowls are two things: what lies in them, and what is glazed
func _set_bowls(spot: Callable) -> void:
	const BOWL := 0.62                                        # the crock, made smaller
	var here := shelf.behind.top
	var where := Transform3D(Basis(Vector3.UP, shelf.turn), Vector3(shelf.behind.at.x, here, shelf.behind.at.y))
	var home := where.affine_inverse()
	var clay := SurfaceTool.new()
	var x := -0.125
	for kind: String in Strewn.KINDS:
		if Strewn.KINDS[kind].part == "" or Specials.rare(kind):      # no bowl of what only people from far away bring
			continue
		var stands: Transform3D = spot.call(x, 0.0, x * 7.0)
		clay.append_from(Paint.mesh("res://pizza/pizza.glb", "Crock"), 0, home * stands * Transform3D(Basis().scaled(Vector3.ONE * BOWL), Vector3.ZERO))
		_tub(kind, stands, 0.084, 0.071, 0.068)
		x += 0.215
	for a: Array in [[_heaps(), Strewn.PAINT], [clay.commit(), "res://pizza/pots.png"]]:
		var n := MeshInstance3D.new()
		n.mesh = a[0]
		n.material_override = Paint.mat(a[1])
		n.transform = where
		add_child(n)
		_boards.append(n)


## what is in the five bowls is one shape, each heap as high as there is of it
func _heaps() -> ArrayMesh:
	var where: Transform3D = _boards[0].global_transform if _boards else Transform3D(Basis(Vector3.UP, shelf.turn), Vector3(shelf.behind.at.x, shelf.behind.top, shelf.behind.at.y))
	if tubs.all(func(t: Tub) -> bool: return Strewn.KINDS[t.kind].part == "" or t.full_to <= 0.0):
		return ArrayMesh.new()
	var out := SurfaceTool.new()
	for t in tubs:
		if Strewn.KINDS[t.kind].part and t.full_to > 0.0:
			var small := 0.80 + 0.20 * t.full_to              # the bowl gets narrower down there
			out.append_from(Shreds.heap(0.071, 0.021, Strewn.KINDS[t.kind].heap, 5, Strewn.shape(t.kind), Strewn.shade(t.kind)), 0, where.affine_inverse() * t.global_transform * Transform3D(Basis.from_scale(Vector3(small, 1.0, small)), Vector3(0, 0.054 - t.deep * (1.0 - t.full_to), 0)))
	return out.commit()


# ---------------------------------------------------------------- the tub

func _next_number() -> int:
	var p := kitchen.get_node_or_null("Pantry")
	return p._number() if p else kitchen.new_id()


## the tub this belongs to: itself, or the handful that lies in it
func tub_of(c: Object) -> Tub:
	for t in tubs:
		if c == t or c is Handful and (c as Handful).id == t.id:
			return t
	return null


func _stock(t: Tub, id: int, rises: bool) -> void:
	if kitchen.thing(id):
		return
	var it := kitchen.make(t.kind, id, t.lies_at()) as Handful
	it.become(t.kind, it.full() * minf(1.0, _of(t)))
	it.shelve(true)
	t.id = id
	if rises:
		it.skin.position.y = -0.03
		it.create_tween().tween_property(it.skin, "position", Vector3.ZERO, 0.3)


@rpc("authority", "reliable", "call_remote", 4)
func _say_stock(which: int, id: int) -> void:
	if which >= 0 and which < tubs.size():
		_stock(tubs[which], id, true)


var _stock_: Stock

## so many handfuls are in there, the one on top too
func _of(t: Tub) -> float:
	return float(FULL) if _stock_ == null else _stock_.share(t.kind) * FULL


func _gives(kind: String, n: float) -> void:
	if _stock_:
		_stock_.gives_out(kind, n)


## the heaps sink with what is taken, for everybody
func _heaps_sink() -> void:
	if _stock_ == null:
		_stock_ = kitchen.get_node_or_null("Stock")
		for t in tubs if _stock_ else []:
			_stock_.pile(t.kind, WARE, t, FULL)
	var bowls := false
	for t in tubs:
		var now := ceili(_of(t) / FULL * SEEN - 0.01) / float(SEEN)
		if now == t.full_to:
			continue
		t.full_to = now
		var heap := t.get_node_or_null("Heap") as MeshInstance3D
		if heap:
			heap.visible = now > 0.0
			heap.position.y = 0.054 - t.deep * (1.0 - now)
		bowls = bowls or heap == null
		var it := kitchen.thing(t.id)
		if it and it.shelved:
			it.global_transform = t.lies_at()
			it.home = it.global_transform
			it.reset_physics_interpolation()
	if bowls:
		_boards[0].mesh = _heaps()


func _keep_stocked(dt: float) -> void:
	for i in tubs.size():
		var t := tubs[i]
		var it := kitchen.thing(t.id) as Handful
		if it and it.shelved:
			t.wait = 0.0
			t.lay = true
			if _of(t) < 0.05:                                   # the last of it went into somebody's hand
				t.lay = false
				kitchen.vanish(it)
			elif it.left > it.full() * _of(t) + 0.1:
				it.become(t.kind, it.full() * _of(t))
			continue
		if t.lay:
			t.lay = false
			_gives(t.kind, it.left / it.full() if it else 1.0)
		t.wait += dt
		if t.wait > 0.35 and _of(t) > 0.05:
			t.wait = 0.0
			var id := _next_number()
			_stock(t, id, true)
			if _friends():
				_say_stock.rpc(i, id)
	if Engine.get_physics_frames() % 20 == 0:                  # laid back where it belongs
		for o in kitchen.items:
			if o is Handful and not o.shelved and o.holders.is_empty() and o.inside == null and o.carrier == null and o.quiet > 0.2 \
					and tubs.any(func(t: Tub) -> bool: return t.kind == o.kind and t.over(o.global_position)):
				if (o as Handful).fresh():
					_gives(o.kind, -(o as Handful).left / (o as Handful).full())
				kitchen.vanish(o, true)
				break


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ---------------------------------------------------------------- which dough

## a sheet of dough in a bowl or a pot lies between the other food there, or over it. That is no pizza, whatever falls on it
func _in_dish(d: Item) -> bool:
	for v in kitchen.items:
		if v != d and v.card.solid[0].has("wall") and v.global_position.distance_squared_to(d.global_position) < 0.16:
			var h := Hollow.of(v)
			var q := v.global_transform.affine_inverse() * d.global_position
			if h and h.brim.y > 0.055 and v.global_basis.y.y > 0.5 and Vector2(q.x, q.z).length() < h.brim.x and q.y > 0.0 and q.y < h.brim.y + 0.12:      # also while it falls into it
				return true
	return false


## the flat dough under (or over) this place, if it lies there for everybody to top it
func under(p: Vector3, more := 0.0) -> Dough:
	for d in _flat:
		if is_instance_valid(d) and d.holders.is_empty() and d.carrier == null:
			var q := d.global_transform.affine_inverse() * p
			if absf(q.y) < 0.6 and Vector2(q.x, q.z).length() < (_edge(d, q) + more):
				return d
	return null


func _edge(d: Dough, q: Vector3) -> float:
	return edge(d, Vector2(q.x, q.z))


## how far out its edge is that way, metres
func edge(d: Dough, way: Vector2) -> float:
	return (all[d.id] as Pizza).far(way.angle()) if all.has(d.id) else d.edge_at(way.normalized()) if way.length() > 0.001 else d.radius


## How a calm hand goes over a whole dough by itself: round and round, from where it is out to the edge and back to the middle. `at`: where it is now, on
## the dough, `most`: so far out it goes, `v`: metres a second. Gives back its speed. `out`: [1 or -1], whether it is on its way out, and it is turned round here
static func glide(at_: Vector2, most: float, v: float, out: Array, lane := 0.045) -> Vector2:
	var r := at_.length()
	if r > most - 0.004:
		out[0] = -1.0
	elif r < 0.014:
		out[0] = 1.0
	var way := at_ / r if r > 0.001 else Vector2.DOWN
	var turns := v / maxf(r, 0.024)                            # no whirl in the middle
	return way.orthogonal() * turns * r + way * out[0] * lane / TAU * turns


## once it has baked it is no dough any more: a pizza with things on it, a bread without
static func word(d: Dough) -> String:
	var here := d.kitchen.get_node_or_null("Pizzas") as Pizzas if d.kitchen else null
	var p: Pizza = here.all.get(d.id) if here else null
	if p == null or not p.baked():
		return ""
	return "Pizza" if p.laid or p.sauce_ml() > 1.0 or p.strewn.values().any(func(s: Variant) -> bool: return s.ml > 0.0) else "Bread"


func at(d: Dough) -> Pizza:
	if not all.has(d.id):
		var p := Pizza.new(d)
		all[d.id] = p
		d.add_child(p)
	return all[d.id]


## anything one could eat, up to the size of a whole onion
static func edible(o: Item) -> bool:
	return not o is PizzaSlice and (o is Food or o.card.get("food", false) or o.kind.begins_with("loaf")) and not o is Dough and o.wide() < 0.10


# ---------------------------------------------------------------- what falls on it

func _physics_process(dt: float) -> void:
	if _late:
		_catch_up()
	_look -= 1
	if _look <= 0:
		_look = 12
		_flat.clear()
		_sliced.clear()
		for it in kitchen.items:
			if it is PizzaSlice:
				_sliced.append(it)
			elif it is Dough and (all.has(it.id) or Pizza.fits(it) and not _in_dish(it)) and it.inside == null:
				_flat.append(it)
	_heaps_sink()
	if kitchen.host():
		_keep_stocked(dt)
	if _flat:
		for o in kitchen.items:
			if not o.freeze and not o.afloat and o.mine() and edible(o):
				_touch_down(o)
	for id: int in all.keys():
		var p: Variant = all[id]
		if not is_instance_valid(p) or kitchen.thing(id) == null:
			all.erase(id)
			continue
		for piece: int in p.laid.keys():
			var o: Item = p.laid[piece][0] if is_instance_valid(p.laid[piece][0]) else null
			if o == null or o.holders or o.inside != p.dough:       # somebody took it off again
				p.lift(piece)
		if p.warm > 0.12 and p.melt[0] > 0.1:                    # the cheese bubbles, in the oven and a while after
			Sfx.hold("pizza %d" % id, "fish_fry", p.dough.global_position, 0.45 * p.melt[0] * smoothstep(0.12, 0.7, p.warm))
	_steaming(dt)
	_bake += dt
	if _bake > 0.2:
		_heat(_bake)
		_bake = 0.0


## fresh from the oven it steams, whole or in slices. In there the heat takes it away
func _steaming(dt: float) -> void:
	var hot := []
	for id: int in all:
		var p: Variant = all[id]
		if is_instance_valid(p) and p.warm > 0.3 and p.burns < 0.02 and p.visible:
			hot.append([p.dough.global_position + Vector3.UP * 0.02, 0.105, 0.85 * smoothstep(0.3, 0.9, p.warm), 8])
	for s: Variant in _sliced:
		if is_instance_valid(s) and not s.inside and s.whole and s.whole.warm() > 0.3:
			hot.append([s.global_position + Vector3.UP * 0.02, 0.055, 0.65 * smoothstep(0.3, 0.9, s.whole.warm()), 3])
	_steam.frame(hot, dt)


func _touch_down(o: Item) -> void:
	var c: Vector3 = o.global_transform * (Vector3.ZERO if o is Food else o.shapes_middle())
	for d in _flat:
		if not is_instance_valid(d) or d.holders or d.carrier:
			continue
		var q := d.global_transform.affine_inverse() * c
		if absf(q.y) > 0.12 or Vector2(q.x, q.z).length() > _edge(d, q):
			continue
		var p2 := Vector2(q.x, q.z)
		var low := q.y - _reaches_down(o)
		var top := (all[d.id] as Pizza).top(p2) if all.has(d.id) else d.tall
		if low > top + 0.005 + maxf(0.0, -o.linear_velocity.y) * 0.017 or o.linear_velocity.y > 0.4:
			continue
		if not all.has(d.id) and _in_dish(d):
			continue
		if o is Handful:
			_crumble(o, d, p2)
		else:
			var p := at(d)
			lay(d, o, p.rest(o))
		return


static func _reaches_down(o: Item) -> float:
	if o is Food:
		var b: Array = o.box()
		var t: Basis = o.global_basis * (b[1] as Basis)
		return absf(t.x.y) * b[0].x + absf(t.y.y) * b[0].y + absf(t.z.y) * b[0].z
	return o.wide() * 0.6


## from now on it lies there, for everybody
func lay(d: Dough, o: Item, seat: Transform3D) -> void:
	at(d).lay(o, seat)
	Sfx.play("soft", o.global_position, 0.30, randf_range(1.05, 1.35))
	if _friends():
		_say_lay.rpc(d.id, o.id, seat)


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_lay(id: int, piece: int, seat: Transform3D) -> void:
	var d := kitchen.thing(id) as Dough
	var o := kitchen.thing(piece)
	if d == null or o == null or o.holders or not seat.is_finite() or seat.origin.length() > 0.3 or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	at(d).lay(o, seat.orthonormalized())


## an egg was opened over it. Every PC does this by itself
func opened_on(d: Dough, e: Egg) -> void:
	var q := d.global_transform.affine_inverse() * e.global_position
	var spot := Vector2(q.x, q.z)
	at(d).lay(e, Transform3D(Basis(Vector3.UP, e.global_rotation.y), Vector3(spot.x, at(d).top(spot), spot.y)), false)


# ---------------------------------------------------------------- strewing

## A piece leaves the hand here and lands there (a place on the dough)
func throw(d: Dough, from: Vector3, to: Vector2, ml: float, kind := "melting_cheese") -> void:
	_fall(d.id, from, to, ml, randf() * TAU, kind)
	if _friends():
		_say.get_or_add([d.id, kind], []).append_array([from.x, from.y, from.z, to.x, to.y, ml])


func _fall(id: int, from: Vector3, to: Vector2, ml: float, turn: float, kind: String) -> void:
	var d := kitchen.thing(id) as Dough
	if d == null:
		return
	var high := maxf(0.02, from.y - d.global_position.y)
	_falls.append([id, from, to, 0.0, sqrt(2.0 * high / 9.8), ml, turn, kind])


## put down in one lump: it lies there in a heap
func _crumble(o: Handful, d: Dough, p: Vector2) -> void:
	var m: Array = Strewn.KINDS[o.kind].ml
	while o.left > 0.0:
		var ml := minf(o.left, randf_range(m[0], m[1]))
		o.left -= ml
		var to := p + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.042
		throw(d, o.global_position, to.limit_length(at(d).far(to.angle()) - 0.021), ml, o.kind)
	kitchen.vanish(o)


## how much is left in my hand, and of what, for the others
func say_handful(h: Handful) -> void:
	if _friends():
		_say_handful.rpc(h.id, Strewn.names().find(h.kind), h.left)


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_handful(id: int, which: int, left: float) -> void:
	var h := kitchen.thing(id) as Handful
	if h and which >= 0 and which < Strewn.KINDS.size() and is_finite(left) and h.boss == multiplayer.get_remote_sender_id():
		h.become(Strewn.names()[which], left)


func _flying(kind: String) -> MultiMesh:
	if not _air.has(kind):
		var m := ShaderMaterial.new()
		if Strewn.KINDS[kind].part == "":
			m.shader = preload("res://pizza/shred.gdshader")
			m.render_priority = 102
		else:
			m.shader = preload("res://pizza/strewn.gdshader")
			m.set_shader_parameter("paint", preload("res://pizza/toppings.png"))
		m.set_shader_parameter("grain", preload("res://pizza/grain.png"))
		m.set_shader_parameter("spots", preload("res://pizza/spots.png"))
		m.set_shader_parameter("loose", true)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Strewn.shape(kind)
		mm.instance_count = FLIES
		mm.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 6, 40))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_air[kind] = n
	return _air[kind].multimesh


func _process(dt: float) -> void:
	if _marked and Time.get_ticks_msec() - _marks_at > 120:      # nobody asks for the line any more
		mark([], Vector3.ZERO, Vector3.ZERO, false)
	var many := {}
	var still := []
	for f: Array in _falls:
		var d := kitchen.thing(f[0]) as Dough
		if d == null:
			continue
		f[3] += dt
		var t: float = f[3] / f[4]
		var kind: String = f[7]
		if t >= 1.0:
			at(d).strew(f[2], f[5], f[6], kind)
			_heard_one(d.global_position, Strewn.KINDS[kind].get("hears", -1.0))
			continue
		still.append(f)
		var n: int = many.get(kind, 0)
		if n < FLIES:
			var end := d.global_transform * Vector3(f[2].x, 0.012, f[2].y)
			var p: Vector3 = (f[1] as Vector3).lerp(end, t)
			p.y = lerpf(f[1].y, end.y, t * t)
			var mm := _flying(kind)
			mm.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(f[3] * 9.0 + f[6], f[6], f[3] * 7.0)).scaled(Vector3.ONE * Strewn.size_of(kind, f[5])), p))
			mm.set_instance_custom_data(n, Color(f[2].x, f[2].y, 0, fposmod(f[6], 1.0)))
			many[kind] = n + 1
	_falls = still
	for kind: String in _air:
		_air[kind].multimesh.visible_instance_count = many.get(kind, 0)
		_air[kind].visible = many.has(kind)
	_tell += dt
	if _tell > TELL:
		_tell = 0.0
		if _friends():
			for k: Array in _say:
				_say_strewn.rpc(k[0], Strewn.names().find(k[1]), PackedFloat32Array(_say[k]))
			for id: int in _strokes:
				_say_spread.rpc(id, PackedFloat32Array(_strokes[id]))
		_say.clear()
		_strokes.clear()
		_even_out()


var _heard := 0.0


## `pitch`: under 0 soft as cheese, 0 nothing to hear
func _heard_one(p: Vector3, pitch: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _heard > 0.055 and pitch != 0.0:
		_heard = now
		Sfx.play("soft", p, 0.10 if pitch < 0.0 else 0.18, randf_range(1.5, 1.9) if pitch < 0.0 else pitch * randf_range(0.9, 1.15))


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_strewn(id: int, which: int, what: PackedFloat32Array) -> void:
	if which < 0 or which >= Strewn.KINDS.size() or what.size() > 6 * 200 or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	for i in range(0, what.size() - 5, 6):
		if is_finite(what[i] + what[i + 1] + what[i + 2] + what[i + 3] + what[i + 4]) and what[i + 5] > 0.0 and what[i + 5] < 5.0:
			_fall(id, Vector3(what[i], what[i + 1], what[i + 2]), Vector2(what[i + 3], what[i + 4]).limit_length(0.2), what[i + 5], randf() * TAU, Strewn.names()[which])


# ---------------------------------------------------------------- sauce

## Something liquid lands here. Everybody's PC works out the stream by itself, so nobody has to be told
func takes_pour(from: Item, place: Vector3, ml: float, colour: Color) -> bool:
	var d := under(place)
	if d == null or place.y < d.global_position.y - 0.05:
		return false
	var q := d.global_transform.affine_inverse() * place
	var p := at(d)
	var spot := Vector2(q.x, q.z)
	if p.sauce_ml() > p.room():
		var a := spot.angle() + randfn(0.0, 0.5)
		var over := Vector2.from_angle(a) * (p.far(a) + 0.02)
		(kitchen.get_node("Liquids") as Liquids)._land(from, d.global_transform * Vector3(over.x, 0.0, over.y), Vector3.DOWN * 0.3, ml)
		return true
	p.pour(spot, ml, colour, _what(from))
	_poured[d.id] = true
	return true


## in a millilitre of what runs out of this. Its last drops are still on their way when it is empty
func _what(from: Item) -> Dictionary:
	var b: Brew = (kitchen.get_node("Liquids") as Liquids).brews.get(from.id)
	if b and b.liquid() > 0.5:
		var out := {}
		for some: Dictionary in [b.parts, b.melted]:
			for k: String in some:
				if float(some[k]) > 0.0:
					out[k] = float(some[k]) / b.liquid()
		_ran[from.id] = out
	return _ran.get(from.id, {})


var _ran := {}
var _poured := {}                        # numbers of the pizzas that got sauce just now


## Every PC has its own stream, a little different from the others. When it has run out the host says how much there is now
func _even_out() -> void:
	for id: int in _poured.keys():
		var d := kitchen.thing(id) as Dough
		if d and at(d)._flows > 0.0:
			continue
		_poured.erase(id)
		if d and _friends() and kitchen.host():
			_say_sauce.rpc(id, at(d).sauce_ml())


@rpc("authority", "reliable", "call_remote", 5)
func _say_sauce(id: int, ml: float) -> void:
	var d := kitchen.thing(id) as Dough
	if d and is_finite(ml) and ml > 0.0:
		at(d).sauce_is(ml)


## the back of the ladle goes from here to there (places on the dough)
func spread(d: Dough, from: Vector2, to: Vector2) -> void:
	at(d).spread(from, to)
	if _friends():
		_strokes.get_or_add(d.id, []).append_array([from.x, from.y, to.x, to.y])


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_spread(id: int, what: PackedFloat32Array) -> void:
	var d := kitchen.thing(id) as Dough
	if d == null or what.size() > 4 * 60 or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	for i in range(0, what.size() - 3, 4):
		if is_finite(what[i] + what[i + 1] + what[i + 2] + what[i + 3]):
			at(d).spread(Vector2(what[i], what[i + 1]).limit_length(0.2), Vector2(what[i + 2], what[i + 3]).limit_length(0.2))


# ---------------------------------------------------------------- the knife

## The knife goes through all of these, straight down along the line through `at` that runs `way` (both in the world). Whoever holds it calls this.
## Gives back how many of them came apart
func cut(things: Array[Item], at_: Vector3, way: Vector3) -> int:
	var n := way.cross(Vector3.UP).normalized()
	var out := 0
	for o in things:
		var side := o.global_basis.inverse() * n
		var q := o.global_transform.affine_inverse() * at_
		var dir := Vector2(side.x, side.z).normalized()
		var d := dir.dot(Vector2(q.x, q.z) + (o.piece.middle if o is PizzaSlice else Vector2.ZERO))
		var a := kitchen.new_id()
		kitchen._numbered = a
		var b := kitchen.new_id()
		var id := o.id
		if _part(id, dir, d, a, b, kitchen.me()):
			out += 1
			if _friends():
				_say_part.rpc(id, dir, d, a, b)
	return out


var _soon := [-1, 0, null]                # what the next cut will go through: [number of the dough, its stamp, a PizzaPiece in the making]


## The knife is on its way to this pizza: a little of the work is done every time this is called
func get_ready(d: Dough) -> void:
	var p: Pizza = all[d.id]
	if _soon[0] != d.id or _soon[1] != p.stamp:
		var made := PizzaPiece.of(p)
		_soon = [d.id, p.stamp, made]
	else:
		_soon[2].work()


## What a knife means that points here: a baked pizza or a slice of one that lies there, or null
func to_cut(o: Item) -> Item:
	if o == null or o.holders or o.carrier or o is Peel:
		return null
	if o is PizzaSlice:
		return o if o.inside == null and o.global_basis.y.y > 0.96 else null
	if o.inside is Dough:                                    # something that lies on it
		o = o.inside
	if o is Dough and o.inside == null and o.carrier == null and o.holders.is_empty() and all.has(o.id) and (all[o.id] as Pizza).baked():
		return null if _oven and _oven.inside(o.global_position) else o
	return null


func _paints(o: Item) -> Array[ShaderMaterial]:
	return (o as PizzaSlice)._mats if o is PizzaSlice else (all[o.id] as Pizza)._mats if all.has(o.id) else []


## A fine line shows where the cut will go: from here to there, in the world. The same place twice: none
var _marked: Array[Item] = []


func mark(things: Array[Item], a: Vector3, b: Vector3, _cutting: bool) -> void:
	for o: Variant in _marked:
		if is_instance_valid(o) and not o in things:
			_line(o, "mark", Vector3.ZERO, Vector3.ZERO)
			_line(o, "slit", Vector3.ZERO, Vector3.ZERO)
	_marked = things.duplicate()
	for o in things:
		_line(o, "mark", a, b)
		if a == b:
			_line(o, "slit", a, b)
	_marks_at = Time.get_ticks_msec()


## so far the knife has gone already
func slit(things: Array[Item], a: Vector3, b: Vector3) -> void:
	for o in things:
		_line(o, "slit", a, b)


func _line(o: Item, what: String, a: Vector3, b: Vector3) -> void:
	for m in _paints(o):
		m.set_shader_parameter(what + "_from", a)
		m.set_shader_parameter(what + "_to", b)


var _marks_at := 0


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_part(id: int, dir: Vector2, d: float, a: int, b: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if kitchen.cooks.has(who) and dir.is_finite() and is_finite(d) and absf(dir.length() - 1.0) < 0.01 and absf(d) < 0.3 and kitchen.thing(a) == null and kitchen.thing(b) == null:
		_part(id, dir, d, a, b, who)


func _part(id: int, dir: Vector2, d: float, a: int, b: int, who: int) -> bool:
	var o := kitchen.thing(id)
	var whole: PizzaSlice.Whole
	var piece: PizzaPiece
	if o is PizzaSlice:
		whole = o.whole
		piece = o.piece
	elif o is Dough and all.has(id):
		whole = _whole(all[id])
		var up := o.shelved                                  # a dough that lies in stock tells nothing about its shape
		o.shelved = false
		whole.start = {dough = o.pack(), state = (all[id] as Pizza).state(), laid = PizzaPiece.take_along(all[id])}
		o.shelved = up
		get_ready(o)
		piece = _soon[2]
		whole.area = piece.area
		_soon = [-1, 0, null]
	else:
		return false
	var two := piece.split(dir, d)
	if two.is_empty():
		return false
	whole.lines.append(Vector2(dir.orthogonal().angle(), d))
	whole.cuts.append([id, dir, d, a, b])
	var where := o.global_transform
	var mid := piece.middle if o is PizzaSlice else Vector2.ZERO
	if o is Dough:
		var p: Pizza = all[id]
		for piece_id: int in p.laid.keys():
			p.laid.erase(piece_id)
			kitchen.remove_item(piece_id)
		all.erase(id)
	kitchen.remove_item(id)
	var made: Array[PizzaSlice] = []
	for i in 2:
		var s := PizzaSlice.new()
		s.whole = whole
		s.piece = two[i]
		var off: Vector2 = s.piece.middle - mid + dir * (0.0022 if i else -0.0022)
		s.setup("pizza_slice", [a, b][i], where * Transform3D(Basis(), Vector3(off.x, 0.0, off.y)), kitchen)
		kitchen.add_item(s)
		s.set_boss(who)
		s.sleeping = true
		made.append(s)
	strings.handed(id, a, b, dir, d)
	strings.between(made[0], made[1])
	return true


## what all slices of this pizza will share. Its paint stays as it is now
func _whole(p: Pizza) -> PizzaSlice.Whole:
	var w := PizzaSlice.Whole.new()
	w.id = p.dough.id
	w.see = PizzaPiece.Sight.new(p)
	w.crust = p.crust_bite()
	w.grams = w.crust.grams
	w.area = PI * p.dough.radius * p.dough.radius
	w.hot = p.warm
	w.since = Time.get_ticks_msec() * 0.001
	p.looks.body = p._look
	var m := ShaderMaterial.new()
	m.shader = preload("res://pizza/strewn.gdshader")
	m.set_shader_parameter("paint", preload("res://pizza/toppings.png"))
	p._share(m)
	p.looks.strewn = m
	w.looks = p.looks
	return w


# ---------------------------------------------------------------- the fire

func _heat(dt: float) -> void:
	if _oven == null:
		_oven = kitchen.get_node_or_null("Oven")
	for p: Pizza in all.values():
		var mid := p.dough.global_position + Vector3.UP * 0.02
		p.burns = 0.0
		if _oven:
			p.blaze = _oven.room.to_global(Oven.BLAZE)
			p.burns = _oven.glow_at(mid)
		if Heat.at(kitchen, mid) > 0.08:
			p.bake(dt * (_oven.haste if _oven else 1.0), func(at_: Vector3, facing: Vector3) -> float: return Heat.at(kitchen, at_, facing))


# ---------------------------------------------------------------- to be eaten

## for the Dish: a whole baked pizza, or a slice of one
func eats(o: Item) -> Dictionary:
	if o is PizzaSlice and o.whole:
		return {what = "pizza", how = "oven", bites = o.bites(), heat = o.heat()}
	if o is Dough and all.has(o.id) and (all[o.id] as Pizza).baked():
		return {what = "pizza", how = "oven", bites = (all[o.id] as Pizza).bites(), heat = 20.0 + 72.0 * (all[o.id] as Pizza).warm}
	return {}


# ---------------------------------------------------------------- friends who come later, and starting over

func pack() -> Dictionary:
	var out := {tubs = tubs.map(func(t: Tub) -> int: return t.id), pizzas = {}, wholes = []}
	for id: int in all:
		out.pizzas[id] = small((all[id] as Pizza).state())
	var seen := []
	for o in kitchen.items:                                      # what is cut already is sent as it was before, and every cut after it
		if o is PizzaSlice and o.whole and not o.whole in seen:
			var w: PizzaSlice.Whole = o.whole
			seen.append(w)
			var start := w.start.duplicate()
			start.laid = w.start.laid.map(func(th: Array) -> Array: return th.slice(0, 10) + [null] + th.slice(11))
			out.wholes.append(small({id = w.id, start = start, cuts = w.cuts, warm = w.warm()}))
	return out


## as few bytes as it can be: how many there were, and then those
static func small(what: Variant) -> PackedByteArray:
	var b := var_to_bytes(what)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, b.size())
	return out + b.compress(FileAccess.COMPRESSION_ZSTD)


static func large(b: PackedByteArray) -> Variant:
	if b.size() < 5 or b.decode_u32(0) > 8000000:
		return null
	return bytes_to_var(b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_ZSTD))


## the slices of a pizza that was cut before I came: it is made once more, and cut the same way
func _again(w: Dictionary) -> void:
	var d := Dough.new()
	d.setup("dough", w.id, Transform3D(), kitchen)
	d.freeze = true
	d.collision_layer = 0
	d.collision_mask = 0
	d.visible = false
	add_child(d)
	d.unpack(w.start.dough)
	var p := Pizza.new(d)
	d.add_child(p)
	p.become(w.start.state)
	var piece := PizzaPiece.of(p, w.start.laid)
	while not piece.work():
		pass
	var whole := _whole(p)
	whole.hot = w.warm
	whole.area = piece.area
	whole.start = w.start
	whole.cuts = w.cuts
	var there := {w.id: piece}
	for c: Array in w.cuts:
		if not there.has(c[0]):
			continue
		var two: Array = (there[c[0]] as PizzaPiece).split(c[1], c[2])
		if two:
			there.erase(c[0])
			there[c[3]] = two[0]
			there[c[4]] = two[1]
			whole.lines.append(Vector2((c[1] as Vector2).orthogonal().angle(), c[2]))
	for id: int in there:
		var s := kitchen.thing(id) as PizzaSlice
		if s:
			s.whole = whole
			s.piece = there[id]
			s._be()
	d.queue_free()


func unpack(w: Dictionary) -> void:
	for p: Pizza in all.values():
		p.leave()
	all.clear()
	var ids: Array = w.get("tubs", [])
	for i in mini(ids.size(), tubs.size()):
		tubs[i].id = int(ids[i])
		var it := kitchen.thing(tubs[i].id)
		if it:
			it.shelve(true)
	_late.clear()
	for id: int in w.get("pizzas", {}):
		_late[id] = large(w.pizzas[id])
	for b: PackedByteArray in w.get("wholes", []):
		var was: Variant = large(b)
		if was is Dictionary:
			_again(was)


var _late := {}                          # pizzas a friend told me about: their dough and what lies on it is laid out a moment later


func _catch_up() -> void:
	for id: int in _late:
		var d := kitchen.thing(id) as Dough
		if d and _late[id] is Dictionary:
			at(d).become(_late[id])
	_late.clear()


func tidy() -> void:
	strings.clear()
	_soon = [-1, 0, null]
	for o in kitchen.items.duplicate():
		if o is PizzaSlice:
			kitchen.vanish(o)
	for p: Pizza in all.values():
		p.leave()
	all.clear()
