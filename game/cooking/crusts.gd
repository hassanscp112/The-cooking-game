class_name Crusts
extends Node
## What sticks to the outside of a piece of food: flour it was turned in, the egg or the batter it was dipped in, crumbs, sesame, grains, yogurt, honey.
## One layer after the other, so flour, egg and crumbs is a breaded cutlet and nobody had to tell the game. It is part of the food from then on: it
## browns in its stead, drinks fat, tastes, counts for whoever eats it, and in a soup or a sauce it comes off and thickens that.
## A child of Morsels, which keeps the numbers (Morsel.crust). The host decides, everybody sees the same. Nothing in here knows a dish.
##
## Dry things stick while a piece lies in them, more of them where it is wet. Something thick to drink or to spoon sticks when the piece is taken out.

const STEP := 0.2
const DUST := 0.011              # grams of a powder on a square centimetre of food that is only damp, as all raw food is
const CRUMBS := 0.065            # and on a wet one
const MOST := 0.20               # no more than this, whatever it is
const HOLDS := 1.7               # so many grams of something dry a gram of something wet can hold
const SURE := 0.5                # baked on as well as this, and it doesn't come off in a soup any more
const OFF := 6.0                 # seconds until it has come off in hot water
const BAKES := 9.0               # seconds until it is firm where it is hot
const DRINKS := 0.45             # grams of fat in a gram of it
## how thick a layer of it stays where it ran off: millilitres on a square centimetre
const CLINGS := {egg_white = 0.018, egg_yolk = 0.024, yogurt = 0.050, cream = 0.012, thick_cream = 0.045, honey = 0.035, tahini = 0.050, oil = 0.005, dihn = 0.005, water = 0.003, broth = 0.004,
		tomato_sauce = 0.030, caramel = 0.045, sugar_grains = 0.03, roux = 0.10, flour = 0.20}
const WORTH := 0.008             # thinner than this it is only wet
const ROUGH := {flour = 0.30, bread = 1.0, flatbread = 1.0, sesame = 0.80, walnut = 1.0, rice = 0.9, bulgur = 0.95, lentils = 0.9, peas = 0.9, chickpeas = 1.0, sugar_grains = 0.5}
const SPICES := ["salt", "pepper", "cumin", "coriander", "sumac", "saffron", "cardamom", "cardamom_seed", "chili", "lime"]      # a pinch of them is no crust: one tastes them

var kitchen: Kitchen
var all: Morsels
var _since := 0.0
var _has := {}                   # numbers of the pieces that have something on them
var _in := {}                    # number of a piece that lies in something thick -> number of that vessel


## the outside of it, square centimetres
static func skin_of(it: Item) -> float:
	var h: Vector3 = (it as Food).box()[0] if it is Food and (it as Food).lump else Vector3(it.wide() * 0.5, it.wide() * 0.3, it.wide() * 0.5)
	if it is Food and (it as Food).dice:                     # many small ones have more of it
		return maxf(6.0, pow(it.mass * 1000.0, 0.85) * 6.0)
	return 8.0 * (h.x * h.y + h.y * h.z + h.z * h.x) * 10000.0 * 0.75


static func grams(crust: Dictionary) -> float:
	var g := 0.0
	for k: String in crust:
		if not k.begins_with("~"):
			g += float(crust[k])
	return g


## how well it covers the food, 0 to 1
static func hides(m: Morsel, it: Item) -> float:
	return clampf(grams(m.crust) / (skin_of(it) * 0.022), 0.0, 1.0) if m.crust else 0.0


static func wet_of(crust: Dictionary) -> float:
	var g := 0.0
	for k: String in crust:
		if CLINGS.has(k) and k not in ["flour", "roux", "sugar_grains"]:
			g += float(crust[k])
	return g


## what one of these weighs in a soup, grams in a millilitre
static func dense(k: String) -> float:
	return Brew.DENSE if k in ["flour", "roux"] else Larder.grams_in(k) if k == "sugar_grains" else 1.0


static func hue_of(k: String) -> Color:
	if Crush.KINDS.has(k) and k not in ["yogurt", "tahini"]:
		return Crush.KINDS[k].colour
	if Grain.ALL.has(k) and Grain.ALL[k].what == 0:
		return Grain.ALL[k].raw
	return Brew.KINDS[k].colour if Brew.KINDS.has(k) else Color(0.80, 0.66, 0.44)


# ---------------------------------------------------------------- it sticks

## So much of this and that is on it now, over what was there. Grams, and tastes as "~salt". Only the host is asked
func put(it: Item, what: Dictionary) -> void:
	var g := grams(what)
	if not kitchen.host() or g <= 0.0 and what.is_empty():
		return
	var m := all._own(it)
	if m.crust.is_empty():
		m.crust_from = m.brown
		m.crust_set = 0.0
	if it is Food and (it as Food).lump:
		m.crust_cuts = (it as Food).lump.faces
	m.crust_set *= grams(m.crust) / maxf(grams(m.crust) + g, 0.001)
	Flavour.add(m.crust, what)
	var c := Vector3.ZERO
	var rough := 0.0
	var thick := 0.0
	var wet := 0.0
	var seen := 0.0
	for k: String in what:
		if k.begins_with("~"):
			continue
		var clear: float = Brew.KINDS[k].cloud if Brew.KINDS.has(k) and not ROUGH.has(k) else 1.0      # water and oil aren't to be seen on it
		clear *= 0.5 if k == "egg_white" else 1.0
		var w := float(what[k]) * clear * clear * (3.0 if k == "flour" else 1.0)
		var h := hue_of(k)
		c += Vector3(h.r, h.g, h.b) * w
		rough += float(ROUGH.get(k, 0.0)) * w
		wet += w * float(not ROUGH.has(k))
		thick += float(what[k]) * clear
		seen += w
	var area := skin_of(it)
	var hides := clampf(thick / area / 0.016, 0.0, 1.0)
	if seen > 0.0:
		c /= seen
		var hue := Color(c.x, c.y, c.z)
		if what.has("flour") and wet / seen > 0.15:          # wet flour isn't white
			hue = hue.lerp(Color(0.90, 0.80, 0.56), 0.35)
		var now := m.crust_look
		var over := hides if now.a > 0.0 else 1.0
		m.crust_look = Color(now.r, now.g, now.b).lerp(hue, over)
		m.crust_look.a = 1.0 - (1.0 - now.a) * (1.0 - hides)
		m.crust_rough = lerpf(m.crust_rough, rough / seen, over)
	m.crust_wet = clampf(wet_of(m.crust) * HOLDS / maxf(grams(m.crust), 0.001), 0.0, 1.0)
	_told(it)


## what somebody lets rain on it: {flour = 2.0, salt = 0.3}. Gives back what is no crust
func strew(it: Item, mix: Dictionary) -> Dictionary:
	var rest := {}
	var on := {}
	for k: String in mix:
		if k in SPICES or Crush.KINDS.has(k) and Crush.KINDS[k].shape in ["leaf", "strand"]:
			rest[k] = mix[k]
		else:
			on[k] = mix[k]
	if on:
		put(it, on)
	return rest


func _told(it: Item) -> void:
	_has[it.id] = true
	all._new[it.id] = true
	all._show(it)


# ---------------------------------------------------------------- what it does by itself

func _physics_process(dt: float) -> void:
	_since += dt
	if _since < STEP or not kitchen.host():
		return
	_lie_in_powder(_since)
	_lie_in_batter()
	_age(_since)
	_since = 0.0


func _foods(v: Item) -> Array:
	return kitchen.riders(v).filter(func(o: Item) -> bool: return o.card.get("food", false) and not o is Dough and o.get_meta("out_of", -1) != v.id)      # what was shaped from just this stuff doesn't get a coat of it


## a bowl of flour, of crumbs, of sesame: what lies in it gets its share, and more of it where it is wet
func _lie_in_powder(dt: float) -> void:
	var g := Grains.at(kitchen)
	for id: int in g.lots if g else {}:
		var l: Lot = g.lots[id]
		var v := kitchen.thing(id)
		if v == null or l.empty() or l.heap.ml < 2.0 or l.done > 0.2 or l.drunk > 1.0 or v.card.has("pool") or v.card.get("food", false):
			continue
		for o: Item in _foods(v):
			var some := _sticks(o, l.kind(), dt)
			if some <= 0.02:
				continue
			var p := v.global_transform.affine_inverse() * o.global_position
			var h := g.grab(v, minf(some * l.heap.ml / maxf(l.grams(), 0.01), l.heap.ml * 0.5), Vector2(p.x, p.z), o.wide() * 0.6)
			var what := {}
			for k: String in h.get("parts", {}):
				var as_ := "flour" if k == "lump" else k
				what[as_] = float(what.get(as_, 0.0)) + float(h.parts[k])
			if what:
				put(o, what)
				Sfx.hold("crust%d" % v.id, "pestle_rub", o.global_position, 0.12)
	var beds := (kitchen.get_node_or_null("Mortars") as Mortars)
	for id: int in beds.beds if beds else {}:
		var m: Mash = beds.beds[id]
		var v := kitchen.thing(id)
		if v == null or m.volume() < 2.0 or v.card.get("food", false) or v.card.has("bed_is_food"):
			continue
		if m.wetness() > Loads.DRY:
			for o: Item in _foods(v):
				_in[o.id] = v.id
			continue
		for o: Item in _foods(v):
			var some := _sticks(o, "bread", dt)
			if some > 0.02:
				_from_bed(o, v, m, some)


## grams of something dry that stick to it in this time
func _sticks(o: Item, kind: String, dt: float) -> float:
	var crust := all.of(o).crust
	var area := skin_of(o)
	var wet := wet_of(crust)
	var dry := grams(crust) - wet
	var fine := kind in ["flour", "lump"]
	var room := minf(area * (DUST if fine else 0.0) + wet * HOLDS, area * CRUMBS + wet * 0.3) - dry
	room = minf(room, area * MOST - wet - dry)
	return minf(room, area * CRUMBS * dt * 1.6)


func _from_bed(o: Item, v: Item, m: Mash, some: float) -> void:
	var got := m.scoop(some)
	if got.is_empty():
		return
	var what := {}
	for w: Dictionary in [got.mix, got.raw, got.wets]:
		for k: String in w:
			what[k] = float(what.get(k, 0.0)) + float(w[k])
	var rest := strew(o, what)
	if rest:
		all.season(o, Loads.tastes_of(rest))
	(kitchen.get_node_or_null("Mortars") as Mortars).worked(v)


## what was taken out of something thick brings some of it along
func _lie_in_batter() -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var beds := (kitchen.get_node_or_null("Mortars") as Mortars)
	if soups == null:
		return
	for id: int in _in.keys():
		var o := kitchen.thing(id)
		var v := kitchen.thing(_in[id])
		if o == null or v == null:
			_in.erase(id)
			continue
		var still := o.afloat and o.inside == v if soups.brews.has(v.id) and soups.wet(v) else o.holders.is_empty() and kitchen._lies_in(v, o)
		if still:
			continue
		_in.erase(id)
		if o.afloat and o.inside and soups.brews.has(o.inside.id) or v.being_tipped():      # ladled or poured along with it
			continue
		if beds and beds.beds.has(v.id):
			var m: Mash = beds.beds[v.id]
			if m.volume() > 0.5:
				_from_bed(o, v, m, minf(skin_of(o) * 0.06, m.volume() * 0.5))
			continue
		var b: Brew = soups.brews.get(v.id)
		if b and b.amount() > 1.0:
			_dipped(o, v, b, soups)
	for v: Variant in soups._vessels:
		if is_instance_valid(v) and soups.brews.has(v.id) and not v.card.has("pool") and not v.card.has("dips"):
			var b: Brew = soups.brews[v.id]
			if b.heat < 58.0 and not b.empty() and clings(b) > WORTH:
				for o in soups.bits.of_things(v.id):
					var it := kitchen.thing(o)
					if it and it.card.get("food", false):
						_in[o] = v.id


## millilitres of it that stay on a square centimetre
static func clings(b: Brew) -> float:
	var s := 0.0
	var ml := b.amount()
	for k: String in b.parts:
		s += float(b.parts[k]) * float(CLINGS.get(k, 0.010 if Skillet.sort(k) == Skillet.WATERY else 0.045))
	s += float(b.loose.get("%flour", 0.0)) / Brew.DENSE * float(CLINGS.flour)
	return minf(s / maxf(ml, 0.001), 0.10)


func _dipped(o: Item, v: Item, b: Brew, soups: Liquids) -> void:
	var c := clings(b)
	var ml := minf(skin_of(o) * c, b.amount() * 0.6)
	ml = minf(ml, (skin_of(o) * MOST - grams(all.of(o).crust)))
	if c <= WORTH or ml < 0.05:
		return
	var what := {}
	var share := ml / b.amount()
	for k: String in b.parts:
		what[k] = float(b.parts[k]) * share
	for k: String in b.melted:
		what[k] = float(b.melted[k]) * share
	for k: String in ["%flour", "%lump"]:
		if b.loose.has(k):
			what[k] = float(b.loose[k]) * share
	soups.out_of(v, what)
	var on := {}
	for k: String in what:
		var as_ := "flour" if k in ["%flour", "%lump"] else k
		on[as_] = float(on.get(as_, 0.0)) + float(what[k]) * (1.0 if k.begins_with("~") or k.begins_with("%") else dense(k))
	put(o, on)
	if o is Food:
		o.set_wet(false)


## it gets firm where it is hot, its water goes, and in a soup it comes off
func _age(dt: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var fry := kitchen.get_node_or_null("Frying") as Frying
	for id: int in _has.keys():
		var o := kitchen.thing(id)
		var m: Morsel = all.all.get(id)
		if o == null or m == null or m.crust.is_empty():
			_has.erase(id)
			continue
		var v := o.inside
		var b: Brew = soups.brews.get(v.id) if soups and v and o.afloat else null
		var iron: Skillet = fry.irons.get(v.id) if fry and v else null
		var wet := 0.0
		if iron:
			wet = smoothstep(4.0, 16.0, iron.free_water())
		elif b and not OneDish.in_oil(b):
			wet = 1.0 if clings(b) <= WORTH or b.heat > 58.0 else 0.0
		if m.crust_set < 1.0:
			var hot := smoothstep(62.0, 95.0, m.heat(all.now))
			var more := maxf(hot * dt / BAKES, smoothstep(0.01, 0.08, m.brown - m.crust_from) - m.crust_set)
			if more > 0.0:
				m.crust_set = minf(1.0, m.crust_set + more)
				var dries := exp(-more * 3.0)
				for k: String in ["water", "broth"]:
					if m.crust.has(k):
						m.crust[k] *= dries
				m.crust_wet *= exp(-more * 2.5)
				if absf(m.crust_set - m.crust_said) > 0.12:
					m.crust_said = m.crust_set
					_told(o)
		if wet > 0.0 and m.crust_set < SURE and soups:
			var part := 1.0 - exp(-dt * wet / OFF)
			if grams(m.crust) * (1.0 - part) < 0.15:
				part = 1.0
			var off := {}
			for k: String in m.crust.keys():
				var g := float(m.crust[k]) * part
				m.crust[k] -= g
				if k.begins_with("~") or Brew.KINDS.has(k):
					off[k] = g / (1.0 if k.begins_with("~") else dense(k))
				elif Grain.ALL.has(k) and Grain.ALL[k].what == 0:
					off["%" + k] = g
				elif Larder.has(k):
					off.food = float(off.get("food", 0.0)) + g / Larder.grams_in("food")
			m.crust_look.a *= 1.0 - part
			if part >= 1.0:
				m.crust.clear()
			soups.fill(v, off, iron.brew.heat if iron and iron.brew else b.heat if b else 20.0)
			_told(o)


## millilitres of fat it takes up besides what the food itself drinks
func thirst(it: Item, dt: float) -> float:
	var m := all.of(it)
	if m.crust.is_empty() or m.crust_set < 0.2:
		return 0.0
	return clampf(grams(m.crust) * DRINKS - float(m.soaked.get("oil", 0.0)) - float(m.soaked.get("dihn", 0.0)), 0.0, grams(m.crust) * DRINKS * dt / 12.0)


# ---------------------------------------------------------------- how it looks

const SHELL := preload("res://cooking/crust.gdshader")

static func show(it: Item, m: Morsel) -> void:
	if it is Food:
		(it as Food).set_crust(m.crust_look if m.crust else Color(0, 0, 0, 0), m.crust_rough, m.crust_wet, m.crust_from, m.crust_cuts)
		return
	if it.skin == null:
		return
	var over := it.skin.get_node_or_null("Crust") as MeshInstance3D
	if over == null:
		if m.crust.is_empty():
			return
		over = MeshInstance3D.new()                          # not material_overlay: that one shines when a hand points at it
		over.name = "Crust"
		over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		over.material_override = ShaderMaterial.new()
		(over.material_override as ShaderMaterial).shader = SHELL
		it.skin.add_child(over)
	over.visible = not m.crust.is_empty()
	over.mesh = it.skin.mesh
	over.layers = it.skin.layers
	var s := over.material_override as ShaderMaterial
	var l := m.crust_look.srgb_to_linear()
	s.set_shader_parameter("breaded", Vector4(l.r, l.g, l.b, m.crust_look.a))
	s.set_shader_parameter("breaded_as", Vector3(m.crust_rough, m.crust_wet, m.crust_from))
	s.set_shader_parameter("brown", m.brown)
