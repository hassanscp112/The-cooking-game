class_name Turnovers
extends Node
## Closes a flat piece of dough over whatever lies on it: dumplings, filled pastry, stuffed buns, rolls with something in them. No dish is known here. What
## lies on the dough goes into it, all of it, and how it was closed gives it its shape (TurnoverForm). From then on it is a Turnover, a food like any other.
## input/jobs/dough_close.gd is the motion.

const FLAT := 0.0165             # thicker dough isn't wrapped round anything
const HIGH := 0.085              # so far over the dough something may lie and still goes in
const LEAST := 1.5               # grams: a speck is no filling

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
	if not d.lies() or d.tall > FLAT or d.bend or d.pull or d.radius < 0.018:
		return false
	var p := _pizza(d)
	return p == null or not p.baked() and p.warm < 0.1


## everything loose that lies on it
func lies_on(d: Dough) -> Array[Item]:
	var out: Array[Item] = []
	var p := _pizza(d)
	if p:
		for id: int in p.laid:
			if is_instance_valid(p.laid[id][0]):
				out.append(p.laid[id][0])
		return out
	for it: Item in kitchen.items:
		if it == d or not it.card.get("food", false) or it is Dough or it.holders or it.inside or it.carrier or it.shelved or it.afloat:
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
		out.append([b, _colour(it, b), Vector2(q.x, q.z)])
	var p := _pizza(d)
	if p:
		for kind: String in p.strewn:
			if p.strewn[kind].ml > 0.3:
				var b := Pizza.strewn_bite(kind, p.strewn[kind].ml)
				out.append([b, _colour(null, b), Vector2(d.radius * 0.6, 0)])
		if p.sauce_ml() > 0.5:
			out.append([{kind = "tomato_sauce", grams = p.sauce_ml(), size = 0.004, done = 1.0, brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0, fine = 1.0, how = "", tastes = {}, soaked = {}, mix = {}, heat = 20.0},
				Brew.KINDS.get("tomato_sauce", {colour = Color(0.6, 0.15, 0.06)}).colour, Vector2(d.radius * 0.6, 0)])
	return out


func _colour(it: Item, b: Dictionary) -> Color:
	var c := Color(0.55, 0.40, 0.25)
	if it and it.get("tone") is Color:
		c = it.get("tone")
	elif Foods.has(b.kind):
		c = Foods.ALL[b.kind].out
	elif Brew.KINDS.has(b.kind):
		c = Brew.KINDS[b.kind].colour
	elif Strewn.KINDS.has(b.kind) and Strewn.KINDS[b.kind].has("colour"):
		c = Strewn.KINDS[b.kind].colour
	c.a = 1.0
	return Browning.colour(c, b.brown)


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
	if grams <= 0.0:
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


## all there is to know about it, see Turnover.made
func make_up(d: Dough, all: Array, f: TurnoverForm) -> Dictionary:
	var mix := {}
	var own := {}
	for what: Dictionary in [d.mix, d.loose]:
		for k: String in what:
			own[k] = float(own.get(k, 0.0)) + float(what[k])
	mix = Dough.known(own)
	var hues := {}
	var size := 0.0
	var grams := 0.0
	for e: Array in all:
		var b: Dictionary = e[0]
		for k: String in Dish._scaled(b.mix, b.grams) if b.mix else {b.kind: b.grams}:
			mix[k] = float(mix.get(k, 0.0)) + float(Dish._scaled(b.mix, b.grams)[k] if b.mix else b.grams)
		for had: Dictionary in [b.soaked, b.get("crust", {})]:
			for k: String in had:
				if not k.begins_with("~"):
					mix[k] = float(mix.get(k, 0.0)) + float(had[k])
		var key: String = (e[1] as Color).to_html(false)
		hues[key] = float(hues.get(key, 0.0)) + float(b.grams)
		size += float(b.grams) * clampf(float(b.size) * 0.45, 0.003, 0.016) * (1.0 - 0.6 * float(b.fine))
		grams += b.grams
	for k: String in mix:
		mix[k] = snappedf(mix[k], 0.01)
	var keys := hues.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return hues[x] > hues[y])
	var colours := PackedColorArray()
	for k: String in keys.slice(0, 4):
		var c := Color.html(k)
		c.a = clampf(hues[k] / maxf(grams, 0.01), 0.02, 1.0)
		colours.append(c)
	return {form = f.pack(), mix = mix, puff = snappedf(d.puff, 0.01), kneaded = snappedf(d.kneaded, 0.01), specks = own, colours = colours, coarse = size / maxf(grams, 0.01) if grams > 0.0 else 0.004,
		grams = d.grams() + grams_of(all)}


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
		Turnover.show_filling(look, w.colours)
		var l := on.srgb_to_linear()
		look.set_shader_parameter("spread_on", Vector4(l.r, l.g, l.b, on.a))
		mesh = f.opened(r)
		material_override = look
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func shut(s: float) -> void:
		look.set_shader_parameter("shut", clampf(s, 0.0, 1.0))
