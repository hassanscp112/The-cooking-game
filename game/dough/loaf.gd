class_name Loaf
extends Food
## Bread out of the oven: a loaf, a bun, a samoon, whatever shape the dough had (see ShapedDough). Every knife goes through it, and what one sees
## inside is what happened to it: big bubbles if the leaven had its time, none if it had not, dough in the middle if it came out too early.
## In the oven it goes on browning until it is coal, and a slice of it turns to toast near any fire.

const KIND := "loaf"
const LOOKS := preload("res://dough/loaf.gdshader")
const SMALL := preload("res://dough/loaf_diced.gdshader")
const LIGHTER := 0.88            # so much of the dough's weight is left
const TOASTS := 1.6              # a dry cut face browns so much faster than what lies in a pan
const LEAST_BITE := 0.018        # kilograms: a crumb is no meal

static var grown := {}           # number of a whole loaf -> what it was made of. Its pieces need that when the loaf itself is eaten long ago

var made := {}                   # form, slits, wide, rolled, kneaded, floury, puff, mix, loose
var baking := Crusting.new()
var build: LoafForm
var toast := PackedFloat32Array()            # of a piece: how brown each side of its box is
var toast_wet := PackedFloat32Array()
var _grew: Lump                  # as it came out of the oven


## what stands for bread when nobody has baked it
static func plain() -> Dictionary:
	var f := LoafForm.new()
	f.out_of(180.0e-6, 0.14, 0.5, 1.0, 1.0, 0.8)
	return {form = f.pack(), slits = PackedVector4Array(), wide = 0.004, rolled = 0.0, kneaded = 1.0, floury = 0.3, puff = 0.8, mix = {flour = 72.0, water = 44.0, "~salt" = 1.2}, loose = {}}


## for Foods.whole()
static func standard() -> Lump:
	return LoafForm.from(plain().form).lump()


static func good(w: Variant) -> bool:
	return w is Dictionary and w.has_all(["form", "slits", "wide", "rolled", "kneaded", "floury", "puff", "mix", "loose"]) and w.form is PackedFloat32Array and w.slits is PackedVector4Array \
			and w.slits.size() <= ShapedDough.SLITS and w.mix is Dictionary and w.loose is Dictionary and w.size() == 9


func _dress() -> void:
	if made.is_empty():
		_is(grown.get(id, plain()))
	_paint = ShaderMaterial.new()
	_paint.shader = LOOKS
	_paint.set_shader_parameter("dough_paint", preload("res://dough/dough.png"))
	_look()
	super()


func _is(what: Dictionary) -> void:
	made = what
	build = LoafForm.from(made.form)
	_grew = build.lump()


func _look() -> void:
	build.tell(_paint)
	_paint.set_shader_parameter("slits", ShapedDough.slits_of(made.slits))
	_paint.set_shader_parameter("many", made.slits.size())
	_paint.set_shader_parameter("slit_wide", made.wide)
	_paint.set_shader_parameter("rolled", made.rolled)
	_paint.set_shader_parameter("kneaded", made.kneaded)
	_paint.set_shader_parameter("puff", made.puff)
	_paint.set_shader_parameter("flour", ShapedDough.flour_on(made.floury, made.loose))
	Dough.show_specks(_paint, made.mix, made.loose, raw_grams())
	baking.show(_paint)


## what its dough weighed
func raw_grams() -> float:
	var s := 0.0
	for k: String in made.mix:
		s += float(made.mix[k])
	return s


func _be() -> void:
	super()
	density = raw_grams() * LIGHTER * 0.001 / maxf(_grew.volume, 1e-6)


func grams() -> float:
	return mass * 1000.0


## nobody has cut or bitten it
func entire() -> bool:
	return lump == _grew


func whole() -> void:
	cuts = 0
	root = id
	form = Basis()
	grown[id] = made
	reshape(_grew, Vector3.ZERO)


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	super(l, at, mesh)
	_paint.shader = LOOKS


func show_dice(d: Dice, arrays: Array, jump: bool) -> void:
	super(d, arrays, jump)
	_paint.shader = SMALL


func sprout() -> Food:
	var f := Loaf.new()
	f.made = made
	f.build = build
	f._grew = _grew
	f.baking.unpack(baking.pack().duplicate(true))
	f.shrunk = shrunk
	f.toast = toast.duplicate()
	f.toast_wet = toast_wet.duplicate()
	return f


func _piece_card() -> Dictionary:
	var c := super()
	if mass > LEAST_BITE:
		c.eaten = {how = "bite", sound = "crust" if baking.sum_up().x > 0.25 else "bite", loud = 0.6}
	if entire():
		c.solid = [{box = Vector3(0, build.half.y, 0), half = Vector3(build.long * 0.47, build.half.y * 0.96, build.half.x * 0.90)}]
		if build.long > 0.15:                                # from above, across its back
			c.erase("palm")
			c.grips = [{bar = Vector3(-build.long * 0.36, build.half.y * 0.95, 0), to = Vector3(build.long * 0.36, build.half.y * 0.95, 0), r = minf(build.half.y, 0.036), any = true}]
	return c


## so much room it takes in an oven or on a peel, metres from its middle
func flat_round() -> float:
	return reach() if not entire() else maxf(build.long * 0.5, build.half.x)


func footprint() -> Vector2:
	return Vector2(0, reach()) if not entire() else Vector2(maxf(build.long * 0.5 - build.half.x, 0.0), build.half.x)


# ---------------------------------------------------------------- heat

## Everybody works this out alike, and now and then the host says how it is
func bake(dt: float, sweet: float, steam: float) -> bool:
	if entire():
		if not baking.step(kitchen, drawn(), build, dt, sweet, steam):
			return false
		baking.show(_paint)
		return true
	return _toasts(dt, sweet)


## a slice, or half a bun: each side of its box by itself
func _toasts(dt: float, sweet: float) -> bool:
	baking.hot = 0.0
	if ops or Heat.at(kitchen, drawn() * heart()) < Crusting.FROM:
		return false
	var heats := PackedFloat32Array()
	var t := drawn()
	if toast.is_empty():
		toast.resize(6)
		toast_wet.resize(6)
		toast_wet.fill(0.35)
	for i in 6:
		var n: Vector3 = _turn[i % 3] * (1.0 if i < 3 else -1.0)
		heats.append(Crusting.kinder(minf(1.0, Heat.at(kitchen, t * (heart() + n * _half[i % 3]), t.basis * n) * 1.1), toast[i]))
		baking.hot += heats[i] / 6.0
	var sugar := PackedFloat32Array()
	if sweet > 0.01:
		sugar.resize(6)
		sugar.fill(sweet)
	Browning.step(toast, toast_wet, heats, dt * TOASTS, sugar)
	baking.heart = minf(Crusting.MOST, baking.heart + Crusting.THROUGH * maxf(baking.hot - 0.1, 0.0) * dt * 1.5)
	_paint.set_shader_parameter("inner", baking.heart)
	set_brown(toast)
	return true


## x how brown it is on the whole, y how much of it is burnt
func sum_up() -> Vector2:
	var s := baking.sum_up()
	if toast:
		for b in toast:
			s += Vector2(b, smoothstep(Browning.DARK, Browning.COAL, b)) / 6.0
		s *= 0.5
	return s


## In a soup it only gets soft, its colour is its own
func set_cooked(much: float) -> void:
	super(0.0)
	_paint.set_shader_parameter("over", clampf((much - 1.0) * 0.8, 0.0, 1.0))


## how much tougher it is than fresh bread: baked far too long
func dry() -> float:
	return smoothstep(1.10, Crusting.MOST, baking.heart)


# ---------------------------------------------------------------- eaten

var _uneaten: Mesh

func eaten_to(share: float) -> void:
	bitten(Bite.of(self, share) if share > 0.0 else null)


## `b` in my own space, also one that goes through a whole pile, see burger/burgers.gd. null: all of it is there
func bitten(b: Bite) -> void:
	if _uneaten == null:
		_uneaten = skin.mesh
	if b == null:
		skin.mesh = _uneaten
		return
	var many: int = _uneaten.surface_get_array_len(0)
	var m := b.seen(skin.transform).mesh(_uneaten, true)
	var a := m.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in range(many, uv.size()):                         # there one sees its inside, as after a cut
		uv[i] = Vector2(-1, 0)
	a[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	skin.mesh = out


# ---------------------------------------------------------------- for friends

func pack() -> PackedByteArray:
	return var_to_bytes([made, baking.pack(), root, toast, toast_wet])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data) if data else null
	if not a is Array or a.size() != 5 or not good(a[0]) or not a[2] is int or not a[3] is PackedFloat32Array or not a[4] is PackedFloat32Array or a[3].size() != a[4].size():
		return
	_is(a[0])
	root = a[2]
	grown[root] = made
	baking.unpack(a[1])
	toast = a[3]
	toast_wet = a[4]
	_look()
	density = raw_grams() * LIGHTER * 0.001 / maxf(_grew.volume, 1e-6)
	var story := _my_story()
	if story.is_empty():
		whole()
	else:
		reshape(story[0], (story[0] as Lump).middle)
		for op: Vector4 in story[1]:
			kitchen.get_node("Cuts").mincer._add(self, op)
	if toast.size() == 6 and story:
		set_brown(toast)


## Who comes late hears of the cuts before it is known what was cut. So it is cut again, now that this is known: [my shape, how I was chopped]
func _my_story() -> Array:
	var all := kitchen.get_node_or_null("Cuts")
	if all == null:
		return []
	var parts := {root: _grew}
	var chops := PackedVector4Array()
	var cut_ := false
	for s: Array in all._story:
		if s[5] != root:
			continue
		if s.size() == 7 and parts.has(s[0]):
			var two: Dictionary = (parts[s[0]] as Lump).cut(s[1], s[2])
			if two.is_empty():
				continue
			parts[s[0]] = two.over if s[4] else two.under
			parts[s[3]] = two.under if s[4] else two.over
			cut_ = cut_ or s[0] == id or s[3] == id
		elif s.size() == 8 and s[7] is String and s[7] == "chops" and s[0] == id:
			chops = s[1]
			cut_ = true
	return [parts[id], chops] if cut_ and parts.has(id) else []
