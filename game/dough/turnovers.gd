class_name Turnovers
extends Node
## Closes a flat piece of dough over whatever lies on it: dumplings, filled pastry, stuffed buns, rolls with something in them. No dish is known here. What
## lies on the dough goes into it, all of it, and how it was closed gives it its shape (TurnoverForm). From then on it is a Turnover, a food like any other.
## input/jobs/dough_close.gd is the motion.

const FLAT := 0.0165             # thicker dough isn't wrapped round anything
const HIGH := 0.085              # so far over the dough something may lie and still goes in
const LEAST := 1.5               # grams: a speck is no filling
## what is neither cut nor poured
const IN_THE_DARK := {carrot = Color(0.94, 0.73, 0.42), pumpkin = Color(0.94, 0.72, 0.40)}      # in a small cut face by lamplight their own orange is the red of raw meat
const COLOURS := {melting_cheese = Color(0.93, 0.80, 0.48), cheese = Color(0.94, 0.91, 0.82), mozzarella = Color(0.95, 0.93, 0.86), black_olives = Color(0.16, 0.11, 0.13),
	green_olives = Color(0.46, 0.47, 0.20), corn = Color(0.95, 0.76, 0.22), basil = Color(0.18, 0.36, 0.12)}

var bakery: Bakery
var kitchen: Kitchen


func set_up(in_bakery: Bakery) -> void:
	bakery = in_bakery
	kitchen = in_bakery.kitchen
	name = "Turnovers"


func _pizza(d: Dough) -> Pizza:
	var all := kitchen.get_node_or_null("Pizzas") as Pizzas
	return all.all.get(d.id) if all else null


## can it be closed over something? Only raw dough can
func ready_for(d: Dough) -> bool:
	if d.tall > FLAT or d.bend or d.pull or d.radius < 0.018:
		return false
	var p := _pizza(d)
	if p == null:
		return d.lies()
	return not p.baked() and p.warm < 0.1 and d.holders.is_empty() and d.inside == null and not d.shelved and d.carrier == null and d.global_basis.y.y > 0.9


## everything loose that lies on it
func lies_on(d: Dough) -> Array[Item]:
	var out: Array[Item] = []
	var p := _pizza(d)
	if p:
		for id: int in p.laid:
			if is_instance_valid(p.laid[id][0]):
				out.append(p.laid[id][0])
	for it: Item in kitchen.items:
		if it == d or it in out or not it.card.get("food", false) or it is Dough or it.holders or it.inside or it.carrier or it.shelved or it.afloat:
			continue
		var q := d.global_transform.affine_inverse() * (it.global_transform * ((it as Food).heart() if it is Food else Vector3.ZERO))
		if q.y > -0.004 and q.y < HIGH and absf(q.x) < 0.2 and absf(q.z) < 0.2 and Vector2(q.x, q.z).length() < d.edge_at(Vector2(q.x, q.z).normalized()) + 0.004:
			out.append(it)
	return out


## The same as one speaks of it: [the bite of each thing, its colour, where it lies on the dough]
func filling(d: Dough) -> Array:
	var out := []
	var all := Morsels.at(kitchen)
	if all == null:
		return out
	for it in lies_on(d):
		var b := all.bite(it)
		var q := d.global_transform.affine_inverse() * it.global_position
		out.append([b, _colour(it, b), Vector2(q.x, q.z)] + _hues(it))
	var p := _pizza(d)
	if p:
		for kind: String in p.strewn:
			var h: Dictionary = p.strewn[kind]
			if h.ml <= 0.3:
				continue
			var parts := clampi(h.seats.size(), 1, 9)            # where it lies matters, so it is told of in a few heaps
			for i in parts:
				var mid := Vector2.ZERO
				var n := 0
				for j in range(i, h.seats.size(), parts):
					mid += Vector2(h.seats[j].origin.x, h.seats[j].origin.z)
					n += 1
				var b := Pizza.strewn_bite(kind, h.ml / parts)
				out.append([b, _colour(null, b), mid / maxf(n, 1.0)])
		if p.sauce_ml() > 0.5:
			for q: Array in p.sauce_in_four():
				if q[0] > 0.1:
					out.append([{kind = "tomato_sauce", grams = q[0], size = 0.004, done = 1.0, brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0, fine = 1.0, how = "", tastes = {}, soaked = {}, mix = {}, heat = 20.0},
						Brew.KINDS.get("tomato_sauce", {colour = Color(0.6, 0.15, 0.06)}).colour, q[1]])
	return out


## what is mixed already, or closed in dough, brings all its colours: [[[raw, cooked, share], ...]]. Else []
static func _hues(it: Item) -> Array:
	var o := it as Turnover
	if o == null or o.made.colours.is_empty():
		return []
	var out := []
	@warning_ignore("integer_division")
	var n: int = o.made.colours.size() / 2
	for i in n:
		out.append([o.made.colours[i], o.made.colours[i + n], o.made.colours[i].a])
	return [out]


static func _colour(it: Item, b: Dictionary) -> Color:
	var c := Color(0.55, 0.40, 0.25)
	if it and it.get("tone") is Color:
		c = it.get("tone")
	elif IN_THE_DARK.has(b.kind):
		c = IN_THE_DARK[b.kind]
	elif Foods.has(b.kind):
		c = Foods.ALL[b.kind].out
	elif Brew.KINDS.has(b.kind):
		c = Brew.KINDS[b.kind].colour
	elif COLOURS.has(b.kind):
		c = COLOURS[b.kind]
	c = c.lerp(cooked_colour(b.kind, c), clampf(b.done, 0.0, 1.0))
	c.a = 1.0
	return Browning.colour(c, b.brown)


## what becomes of a colour when it is cooked inside the dough
static func cooked_colour(kind: String, c: Color) -> Color:
	var f: Dictionary = Foods.ALL.get(kind, {})
	if f.get("browns", 0.0) > 0.0 and f.has("dark"):
		return (f.dark as Color).lerp(f.light, 0.6).linear_to_srgb()
	return c * (f.done as Color if f.get("done") is Color else Color(0.95, 0.90, 0.78))


static func grams_of(all: Array) -> float:
	return all.reduce(func(sum: float, e: Array) -> float: return sum + float(e[0].grams) + Brew.amount_of(e[0].soaked), 0.0)


## Pushed over to one side, a sheet with a heap in its middle is folded in two; one that is covered all over, or has its filling along the edge that is
## taken, is rolled up. `way`: where that edge lies, in the dough's own space
func shape_for(d: Dough, all: Array, way: Vector2) -> int:
	var grams := 0.0
	var mid := Vector2.ZERO
	var wide := 0.0
	for e: Array in all:
		grams += e[0].grams
		mid += (e[2] as Vector2) * float(e[0].grams)
		wide += (e[2] as Vector2).length() * float(e[0].grams)
	if grams <= 0.0 or (mid / grams).dot(way) < -0.16 * d.radius:      # on one half only: the empty half comes over it
		return TurnoverForm.MOON
	return TurnoverForm.ROLL if d.radius > 0.05 and (wide / grams > d.radius * 0.44 or (mid / grams).dot(way) > d.radius * 0.36) else TurnoverForm.MOON


## the shape it gets
func form(d: Dough, all: Array, as_what: int) -> TurnoverForm:
	var wide := 0.0
	var grams := 0.0
	for e: Array in all:
		grams += e[0].grams
		wide += (e[2] as Vector2).length() * float(e[0].grams)
	return TurnoverForm.out_of(as_what, d.radius, d.grams() / Dough.DENSE * 1e-6, grams_of(all) * 1e-6, smoothstep(0.25, 0.55, wide / maxf(grams * d.radius, 1e-6)))


func closes(d: Dough, all: Array, as_what: int) -> bool:
	return TurnoverForm.closes(as_what, d.radius, d.grams() / Dough.DENSE * 1e-6, grams_of(all) * 1e-6)


## Any things together, as filling() tells of them: {mix, colours (see Turnover.made), coarse, grams, done}
static func mixed(all: Array) -> Dictionary:
	var mix := {}
	var hues := {}                                           # a colour -> [grams, what becomes of it in the heat]
	var size := 0.0
	var grams := 0.0
	var done := 0.0
	for e: Array in all:
		var b: Dictionary = e[0]
		var own: Dictionary = Dish._scaled(b.mix, b.grams) if b.mix else {b.kind: b.grams}
		var g := float(b.grams) + Brew.amount_of(b.soaked)   # with what it drank
		for k: String in own:
			mix[k] = float(mix.get(k, 0.0)) + float(own[k])
		for had: Dictionary in [b.soaked, b.get("crust", {})]:
			for k: String in had:
				if not k.begins_with("~"):
					mix[k] = float(mix.get(k, 0.0)) + float(had[k])
		var seen: Array = e[3] if e.size() > 3 else [[e[1], e[1] if b.done >= 0.9 else cooked_colour(b.kind, e[1]), 1.0]]
		for h: Array in seen:
			var key: String = (h[0] as Color).to_html(false)
			if not hues.has(key):
				hues[key] = [0.0, h[1]]
			hues[key][0] += g * float(h[2])
		size += g * (1.0 - 0.75 * float(b.fine)) * float(b.size)
		grams += g
		done += g * clampf(b.done, 0.0, 1.0)
	for k: String in mix:
		mix[k] = snappedf(mix[k], 0.01)
	var keys := hues.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return hues[x][0] > hues[y][0])
	var colours := PackedColorArray()
	for i in 2:                                              # raw ones, and the same ones cooked
		for k: String in keys.slice(0, 4):
			colours.append(Color(Color.html(k) if i == 0 else hues[k][1], clampf(hues[k][0] / maxf(grams, 0.01), 0.02, 1.0)))
	return {mix = mix, colours = colours, coarse = clampf(size / maxf(grams, 0.01) * 0.42, 0.0015, 0.010), grams = grams, done = done / maxf(grams, 0.01)}


## all there is to know about it, see Turnover.made
func make_up(d: Dough, all: Array, f: TurnoverForm) -> Dictionary:
	var own := {}
	for what: Dictionary in [d.mix, d.loose]:
		for k: String in what:
			own[k] = float(own.get(k, 0.0)) + float(what[k])
	var w := mixed(all)
	var mix := Dough.known(own)
	for k: String in w.mix:
		mix[k] = snappedf(float(mix.get(k, 0.0)) + float(w.mix[k]), 0.01)
	return {form = f.pack(), mix = mix, puff = snappedf(d.puff, 0.01), kneaded = snappedf(d.kneaded, 0.01), specks = own, colours = w.colours, coarse = maxf(w.coarse, 0.002), grams = d.grams() + grams_of(all)}


## Where the closed one lies, in the world. `way`: where the edge lies that was laid over, in the dough's own space
func lies_then(d: Dough, f: TurnoverForm, way: Vector2) -> Transform3D:
	var z := (d.global_basis * Vector3(-way.x, 0, -way.y)).normalized() if way else d.global_basis.z
	z = (z - Vector3.UP * z.y).normalized()
	var at := Vector3(d.global_position.x, d.floor_y() - Dough.THIN + 0.0006, d.global_position.z)
	if f.as_ == TurnoverForm.MOON:
		at += z * 0.45 * f.deep
	elif f.as_ == TurnoverForm.ROLL:
		at += z * d.radius * 0.45
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), at)


## It is closed now, for everybody. Whoever does it calls this
func close(d: Dough, all: Array, f: TurnoverForm, way: Vector2) -> Turnover:
	var ids := PackedInt32Array(lies_on(d).map(func(it: Item) -> int: return it.id))
	var w := make_up(d, all, f)
	var id := kitchen.new_id()
	var at := lies_then(d, f, way)
	if bakery._friends():
		_hear_close.rpc(d.id, id, at, w, ids)
	return _close(d, id, at, w, ids)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_close(dough: int, id: int, at: Transform3D, w: Dictionary, ids: PackedInt32Array) -> void:
	var d := kitchen.thing(dough) as Dough
	if d and kitchen.thing(id) == null and at.is_finite() and Turnover.good(w) and ids.size() < 200 and d.global_position.distance_to(at.origin) < 0.4:
		_close(d, id, at.orthonormalized(), w, ids).set_boss(multiplayer.get_remote_sender_id())


func _close(d: Dough, id: int, at: Transform3D, w: Dictionary, ids: PackedInt32Array) -> Turnover:
	var all := Morsels.at(kitchen)
	var tastes := {}
	var heat := 0.0
	if all and kitchen.host():                               # the host knows best what has happened to each of them
		for it in lies_on(d):
			if it.id in ids:
				var b := all.bite(it)
				Flavour.add(tastes, b.tastes)
				for had: Dictionary in [b.soaked, b.get("crust", {})]:
					for k: String in had:
						if k.begins_with("~"):
							Flavour.add(tastes, {k.substr(1): had[k]})
				heat += float(b.heat) * float(b.grams)
	Turnover.grown[id] = w
	var o := kitchen.make(Turnover.KIND, id, at) as Turnover
	o.reset_physics_interpolation()
	if all and kitchen.host():
		all.tell(o, {mix = w.mix, tastes = tastes, heat = maxf(Morsel.AIR, heat / maxf(float(w.grams), 1.0))})
	for n in ids:
		var it := kitchen.thing(n)
		if it and it.card.get("food", false) and it.global_position.distance_to(at.origin) < 0.5:
			kitchen.vanish(it, false)
	kitchen.vanish(d, false)
	Sfx.play("fold", at.origin, 0.45, 1.15)
	return o


## Flat dough that fell into hot oil or water is a piece of food from then on: it puffs, fries or boils like any other. Only the host says so
func let_in(d: Dough) -> void:
	var f := TurnoverForm.out_of(TurnoverForm.FLAT, d.radius, d.grams() / Dough.DENSE * 1e-6, 0.0)
	var w := make_up(d, [], f)
	w.puff = maxf(w.puff, 0.5 * smoothstep(0.012, 0.004, d.tall))      # a thin sheet fills with steam
	var id := kitchen.new_id()
	if bakery._friends():
		_hear_close.rpc(d.id, id, d.global_transform.orthonormalized(), w, PackedInt32Array())
	_close(d, id, d.global_transform.orthonormalized(), w, PackedInt32Array())


# ---------------------------------------------------------------- what one sees while hands close it

class Sheet extends MeshInstance3D:
	var look := ShaderMaterial.new()

	func _init(w: Dictionary, f: TurnoverForm, r: float, on: Color) -> void:
		look.shader = preload("res://dough/turnover_open.gdshader")
		look.set_shader_parameter("paint", preload("res://dough/dough.png"))
		look.set_shader_parameter("kneaded", w.kneaded)
		look.set_shader_parameter("puff", w.puff)
		f.tell(look)
		Dough.show_specks(look, w.specks, {}, maxf(w.grams, 1.0))
		Turnover.show_filling(look, w.colours, 0.0)
		var l := on.srgb_to_linear()
		look.set_shader_parameter("spread_on", Vector4(l.r, l.g, l.b, on.a))
		mesh = f.opened(r)
		material_override = look
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func shut(s: float) -> void:
		look.set_shader_parameter("shut", clampf(s, 0.0, 1.0))
