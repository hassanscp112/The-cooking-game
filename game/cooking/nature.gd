class_name Nature
## What becomes of a food when heat gets at it: it goes limp, gives its water away, melts, lets its fat run, its skin comes loose. One set of
## rules for every food and every station, so that a tomato is the same tomato in a pan, in a pot, over coals and in the oven.
##
## A food that nobody wrote anything about here behaves as its line in the Larder says: how much water and fat is in it, whether it is meat, whether
## it falls to pieces. Only what those numbers can't say has a word of its own there (all of them may be left out):
##   limp     how soft it gets until it is done: 0 stays as it is, 1 lies down like a wet cloth
##   melts    what part of it turns into sauce all by itself. A tomato does
##   mashes   and what part when somebody works it with a spoon or a turner
##   runs     cheese: it flows apart, 1 wide and thin, 0.3 only a little
##   slow     and so many times longer than cheese it takes: berries do
##   clean    what melts of it is gone with its juice and leaves no mush: the honey of a comb
##   renders  millilitres of fat that run out of 100 g until it is well done
##   skin     "splits": it tears and rolls up (tomato). "blisters": it lifts off, wrinkles and blackens in spots (pepper). "crisps": a bird's
##   curls    a slice of it bends up like a saucer, 0 to 1
##   clear    it turns like glass before it turns gold (onion)
##   rings    its slices come apart into rings
##   toasts   small and dry: it rolls, hops and cracks in a dry pan (nuts, chickpeas)
##
## Whoever cooks says what it has been through (Morsels), and calls wear(). The rest is looks and belongs to cutting/food.gd and its shader.

const WORDS := {limp = -1.0, melts = 0.0, mashes = -1.0, runs = 0.0, slow = 1.0, clean = false, renders = -1.0, skin = "", curls = -1.0, clear = 0.0, rings = false, toasts = 0.0}

const TAN := preload("res://cooking/tan.gdshader")

static var _known := {}
static var waits: Array[Food] = []       # limp pieces that are getting a finer mesh, see Food.wear


## once every frame: one of them gets it
static func frame() -> void:
	for i in waits.size():
		if not is_instance_valid(waits[i]) or waits[i].fined():
			waits.remove_at(i)
			return


## all the words above for this food, filled in, and `leaf`: it wilts
static func of(kind: String) -> Dictionary:
	if not _known.has(kind):
		_known[kind] = _think(kind)
	return _known[kind]


static func _think(kind: String) -> Dictionary:
	var l := Larder.line(kind)
	var n := WORDS.duplicate()
	for w: String in WORDS:
		if l.has(w):
			n[w] = l[w]
	if Foods.has(kind):                                      # it tastes like another, but isn't the same: a breast without its skin is chicken, and nothing of it gets crisp
		n.merge(Foods.ALL[kind].get("nature", {}), true)
	var meat: bool = l.risky
	var cooks: bool = l.secs > 0.0 and not l.flows
	n.meat = meat
	n.sponge = l.soaks >= 100.0 and not l.flows              # bread: it is not done in a soup, it gets soggy
	n.leaf = not meat and Foods.has(kind) and Foods.ALL[kind].get("leaves", false)
	n.wet = float(l.wet)
	n.falls = float(l.falls)
	n.stews = l.stews
	if n.limp < 0.0:
		n.limp = 0.85 if n.sponge else 0.0 if not cooks and n.runs <= 0.0 else 0.10 if meat else 1.0 if n.leaf else lerpf(0.05, 0.28, smoothstep(5.0, 45.0, n.wet)) + 0.50 * smoothstep(50.0, 90.0, n.wet)
	if n.mashes < 0.0:
		n.mashes = 0.0 if meat or not cooks else 0.85 if n.falls > 0.0 else 0.0
	n.mashes = maxf(n.mashes, n.melts)
	if n.renders < 0.0:
		n.renders = float(l.fat) * (0.40 + float(l.fat) / 260.0) if meat and l.fat > 4.0 and n.wet > 5.0 else 0.0
	if n.curls < 0.0:
		n.curls = 0.45 if meat and l.fat < 25.0 else 0.0
	n.make_read_only()
	return n


## 0 firm .. 1 it falls apart when something touches it. `wet`: it lies in a soup, there meat gets tender; over a fire it only gets tougher
static func soft(kind: String, done: float, wet := true) -> float:
	var n := of(kind)
	var s: float = n.limp * smoothstep(0.12, 1.0, done)
	if n.falls > 0.0 and (wet or not n.meat):
		s = lerpf(s, 1.0, smoothstep(n.falls - 0.45, n.falls + 0.10, done))
	return s


## what part of it dissolves into the soup or the sauce by itself
static func melts(kind: String) -> float:
	return of(kind).melts


## millilitres of fat that 100 g of it give away until they are done
static func fat(kind: String) -> float:
	return of(kind).renders


## what part of the water it can lose is gone, for whoever doesn't count it. In a soup nothing dries
static func drained(kind: String, done: float, how: String) -> float:
	var n := of(kind)
	if n.wet <= 0.0:
		return 0.0
	if how in ["pot", "steam"]:
		return (0.55 if n.leaf else 0.45 if n.meat else 0.15) * smoothstep(0.0, 1.0, done)
	return clampf(done * (0.62 if n.leaf or how == "pan" else 0.34), 0.0, 1.0)


## how wet its outside stays, as Browning wants it: as long as water comes out of a vegetable it only turns soft, not brown
static func damp(kind: String, gone: float) -> float:
	var n := of(kind)
	if n.skin == "crisps":                                   # first the fat under the skin has to run out, only then it gets gold
		return clampf((0.95 - gone) * 0.9, 0.30, 0.62)
	return clampf((1.0 - gone) * 1.15 - 0.12, 0.0, 0.92) if n.wet >= 55.0 and not n.meat else 0.0


## seconds until a cheese this thick (metres) has run apart, in a good hot pan
static func runs_in(thick: float, kind := "") -> float:
	return 9.0 * clampf(thick / 0.008, 0.5, 9.0) * (float(of(kind).slow) if kind else 1.0)


## How it has changed its shape: x how wide, y how high, 1 as it was cut, z: how ragged its outline is.
## `gone`: what part of its water, `melted`: what part of it is sauce, or of a cheese how far it has run. `wet`: water carries it, there nothing sinks down
static func shape(kind: String, done: float, gone: float, melted: float, wet := false) -> Vector3:
	var n := of(kind)
	if n.runs > 0.0:
		var r: float = n.runs * smoothstep(0.0, 1.0, melted)
		var k := 1.0 - 0.66 * r
		return Vector3(pow(k, -0.44), k, r * 0.5)
	var s := soft(kind, done, wet)
	if n.sponge:                                             # it swells before it gives way
		return Vector3(1.0 + 0.09 * done + 0.06 * s, 1.0 + 0.10 * done - (0.15 if wet else 0.38) * s, 0.22 * s)
	var left: float = 1.0 - gone * n.wet / 100.0 * (1.02 if n.leaf else 0.80)       # of its volume
	left -= float(n.renders) / 100.0 * 0.85 * smoothstep(0.15, 1.35, done)
	left = maxf(left * (1.0 - 0.72 * melted), 0.05)
	var flat: float = 0.44 if n.meat else lerpf(0.34, 0.15, maxf(n.limp, melted))      # how much of that one sees in its width. Meat draws together and gets thick, an onion sinks down
	if n.leaf:
		flat = 0.37
	if wet and not n.leaf:                                   # water carries it: it only gets smaller
		flat = 1.0 / 3.0
	var wide := pow(left, flat)
	var high := left / (wide * wide)
	var sag := 1.0 - (0.06 if wet else 0.30) * s * (0.3 if n.meat else 1.0)         # and then it gives way under its own weight
	return Vector3(wide / pow(sag, 0.30), high * sag, 0.85 * melted + 0.25 * s * smoothstep(0.6, 1.0, float(n.limp)))


## a slice of it bends up like a saucer: 0 to 1
static func curl(kind: String, done: float) -> float:
	return of(kind).curls * smoothstep(0.25, 0.9, done) * (1.0 - 0.35 * smoothstep(1.2, 1.9, done))


## what one sees of it besides its colour: x glassy, y its skin blisters (below 0: it gets crisp), z its skin has torn, w its leaves hang, all 0 to 1
static func look(kind: String, done: float, melted: float) -> Vector4:
	var n := of(kind)
	return Vector4(n.clear * smoothstep(0.20, 0.80, done), smoothstep(0.35, 1.25, done) if n.skin == "blisters" else -smoothstep(0.1, 0.8, done) if n.skin == "crisps" else 0.0,
			maxf(smoothstep(0.35, 1.0, done), melted) if n.skin == "splits" else 0.0, smoothstep(0.05, 0.7, done) if n.leaf else 0.0)


## How much of its juice it lets out, 0 to 1. A whole tomato or pepper keeps it in until its skin tears: the water stays clear that long
static func lets_out(it: Item, done: float) -> float:
	if not it is Food or (it as Food).cuts > 0 or (it as Food).root != it.id or not of(it.kind).skin in ["splits", "blisters"]:
		return 1.0
	return lerpf(0.02, 1.0, smoothstep(0.35, 0.80, done))


## It looks the way it feels from now on. Ask as often as you like: as long as nothing happened to it this costs nothing
static func wear(it: Item, m: Morsel = null) -> void:
	if not it.has_method("wear"):
		return
	if m == null:
		var all := Morsels.at(it.kitchen) if it.kitchen else null
		if all == null or not all.all.has(it.id):
			return
		m = all.of(it)
	if m.how == "oven" and it.has_method("slump") and of(it.kind).runs > 0.0:
		it.call("slump", m.melted)
		return
	it.call("wear", soaked(it.kind, m, it.mass) if of(it.kind).sponge else m.done, m.gone, m.melted, m.how in ["pot", "steam"])


## how full of soup it is, 0 to 1. Oil doesn't make bread soggy, it fries it
static func soaked(kind: String, m: Morsel, kilos: float) -> float:
	if m.soaked.is_empty():
		return 0.0
	var ml := Brew.amount_of(m.soaked) - float(m.soaked.get("oil", 0.0)) - float(m.soaked.get("dihn", 0.0))
	return clampf(ml / maxf(kilos * 10.0 * float(Larder.line(kind).soaks), 0.1), 0.0, 1.0)


## Brown, and dull from boiling, for everything that doesn't know by itself how it looks: nuts, olives, corn, and whatever comes into the game one day
static func tan(it: Item, brown: float, boiled := 0.0) -> void:
	if it.skin == null or it.has_method("set_brown") or it.has_method("look") or boiled > 0.0 and it.has_method("set_cooked"):
		return
	if it.has_method("coat"):                                # many loose pieces
		it.call("coat", brown, boiled)
		return
	var over := it.skin.get_node_or_null("Tan") as MeshInstance3D
	if over == null:
		if brown < 0.06 and boiled < 0.06:
			return
		over = MeshInstance3D.new()                          # not material_overlay: that one shines when a hand points at it
		over.name = "Tan"
		over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		over.material_override = ShaderMaterial.new()
		(over.material_override as ShaderMaterial).shader = TAN
		it.skin.add_child(over)
	over.mesh = it.skin.mesh
	(over.material_override as ShaderMaterial).set_shader_parameter("brown", brown)
	(over.material_override as ShaderMaterial).set_shader_parameter("boiled", minf(boiled, 1.0))
