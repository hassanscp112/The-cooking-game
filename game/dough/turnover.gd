class_name Turnover
extends Food
## Something wrapped in dough, whatever it is: folded over, gathered up or rolled, see TurnoverForm; or a flat piece of dough with nothing in it, when it
## fell into hot oil or water. A food like any other: every knife goes through it, and it is boiled, steamed, fried and baked like the rest. What is in
## it, it knows as `mix`, and that is what counts for whoever eats it. Turnovers makes them.

const KIND := "turnover"
const LOOKS := preload("res://dough/turnover.gdshader")
const SMALL := 65.0              # grams: what is bigger is no dumpling any more
const RISES := 0.52              # done so far it comes up in a soup

static var grown := {}           # number of a whole one -> what it was made of. Its pieces need that when the whole one is eaten long ago

var made := {}                   # form, mix (grams under the larder's names), puff, kneaded, specks (what was kneaded into the dough), colours (of its filling raw and then the same ones cooked, a: shares), coarse, grams
var build: TurnoverForm
var much := 0.0                  # how done it looks
var _grew: Lump


static func plain() -> Dictionary:
	return {form = TurnoverForm.out_of(TurnoverForm.MOON, 0.045, 10e-6, 14e-6).pack(), mix = {flour = 6.0, water = 4.0, onion = 14.0}, puff = 0.0, kneaded = 1.0, specks = {},
		colours = PackedColorArray([Color(0.9, 0.8, 0.6, 1.0), Color(0.8, 0.66, 0.42, 1.0)]), coarse = 0.005, grams = 25.0}


func _plain() -> Dictionary:
	return plain()


## for Foods.whole()
static func standard() -> Lump:
	return TurnoverForm.from(plain().form).lump()


static func good(w: Variant) -> bool:
	return w is Dictionary and w.size() == 8 and w.has_all(["form", "mix", "puff", "kneaded", "specks", "colours", "coarse", "grams"]) and w.form is PackedFloat32Array and w.mix is Dictionary \
			and w.specks is Dictionary and w.colours is PackedColorArray and w.colours.size() <= 8 and w.colours.size() % 2 == 0 and w.mix.size() < 60 and is_finite(w.grams)


func _dress() -> void:
	if made.is_empty():
		_is(grown.get(id, _plain()))
	_paint = ShaderMaterial.new()
	_paint.shader = LOOKS
	_paint.set_meta("plain", true)
	_paint.set_shader_parameter("paint", preload("res://dough/dough.png"))
	_look()
	super()


## what somebody would call it who has never heard of it: for the word under the dot and for what a dish is called, see Spoken
func idea() -> String:
	return idea_of(made, much)


static func idea_of(what: Dictionary, _done := 0.0) -> String:
	var small: bool = what.grams < SMALL
	match int(what.form[0]):
		TurnoverForm.MOON:
			return "dumpling" if small else "filled pastry"
		TurnoverForm.BAG:
			return "stuffed bun" if what.puff > 0.25 or not small else "dumpling"
		TurnoverForm.ROLL:
			return "filled roll"
		TurnoverForm.FLAT:
			if float(what.form[1]) > 0.05:
				return "flatbread"
	return "dumpling" if small and what.puff < 0.25 else "bun" if what.puff > 0.25 else "piece of dough"


func _is(what: Dictionary) -> void:
	made = what
	build = TurnoverForm.from(made.form)
	_grew = build.lump()


func _look() -> void:
	build.tell(_paint)
	_paint.set_shader_parameter("seed", fposmod(root * 1.618 if root >= 0 else id * 1.618, 7.0))
	_paint.set_shader_parameter("puff", made.puff)
	_paint.set_shader_parameter("kneaded", made.kneaded)
	_paint.set_shader_parameter("coarse", clampf(made.coarse, 0.002, 0.02))
	Dough.show_specks(_paint, made.specks, {}, maxf(made.grams, 1.0))
	show_filling(_paint, made.colours, smoothstep(0.2, 0.9, much))


## the colours of a filling, raw ones and then cooked ones, a: their shares
static func show_filling(m: ShaderMaterial, colours: PackedColorArray, done: float) -> void:
	var n := colours.size() / 2
	var sum := 0.0
	var all := 0.0
	for i in n:
		all += colours[i].a
	for i in 4:
		if n == 0:
			m.set_shader_parameter("fill_%d" % i, Vector4())
			continue
		var j := mini(i, n - 1)
		if i < n:
			sum += colours[i].a / maxf(all, 0.001)
		var l := colours[j].srgb_to_linear().lerp(colours[j + n].srgb_to_linear(), done)
		m.set_shader_parameter("fill_%d" % i, Vector4(l.r, l.g, l.b, sum if i < n - 1 else 1.01))


func _be() -> void:
	super()
	density = float(made.grams) * 0.001 / maxf(_grew.volume, 1e-7)


## nobody has cut it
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
	_paint.shader = LOOKS


func _another() -> Turnover:
	return Turnover.new()


func sprout() -> Food:
	var f := _another()
	f.made = made
	f.build = build
	f._grew = _grew
	f.much = much
	f.shrunk = shrunk
	return f


func _piece_card() -> Dictionary:
	var c := super()
	c.eaten = {how = "bite", sound = "crust" if _crisp() else "grab", loud = 0.4}
	if mass < 0.06:
		c.small = true
	return c


func _crisp() -> bool:
	var b: Variant = _paint.get_shader_parameter("brown_to")
	return b is Vector3 and (b as Vector3).length() > 0.4


## raw it is heavier than soup, see Bits. In oil everything with some air in it swims sooner
func sinks() -> bool:
	return much < RISES


func rides() -> float:
	return -_half[_half.min_axis_index()] * (0.75 if sinks() else 0.30)


func set_cooked(m: float) -> void:
	var below := sinks()
	if absf(smoothstep(0.2, 0.9, m) - smoothstep(0.2, 0.9, much)) > 0.02:
		show_filling(_paint, made.colours, smoothstep(0.2, 0.9, m))
	much = m
	super.set_cooked(m)
	if below != sinks() and afloat:
		var soup := kitchen.get_node_or_null("Liquids") as Liquids
		if soup:
			soup.bits.refit(self)


func pack() -> PackedByteArray:
	return var_to_bytes([made, root])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data) if data else null
	if not a is Array or a.size() != 2 or not good(a[0]) or not a[1] is int:
		return
	_is(a[0])
	root = a[1]
	grown[root] = made
	_look()
	density = float(made.grams) * 0.001 / maxf(_grew.volume, 1e-7)
	var story := _my_story()
	if story.is_empty():
		var was := root
		whole()
		root = was
	else:
		reshape(story[0], (story[0] as Lump).middle)
		for op: Vector4 in story[1]:
			kitchen.get_node("Cuts").mincer._add(self, op)


## Who comes late hears of the cuts before it is known what was cut, see Loaf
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
