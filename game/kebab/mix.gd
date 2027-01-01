class_name Mix
extends RefCounted
## What is worked together in a bowl: grams of this and that. Minced meat for kebab, or any other filling mixed by hand.
## `mixed`: 0 everything lies beside each other .. 1 evenly spread. `worked`: 0 crumbly .. 1 so kneaded that it sticks to the iron and to itself.
## `fine`: 0 as big as crumbs of bread .. 1 chopped to a paste.
## Names are those of cooking/larder.gd; a name that starts with ~ is a taste, not a weight. "onion_water" is what one squeezes out of an onion.

const JUICE := 0.18              # so much of a chopped onion runs out of it
const GREEN := ["parsley", "mint", "spinach", "dill"]
const RED := ["beef", "brisket", "venison", "camel"]            # darker than lamb
const PALE := ["onion", "garlic", "onion_water"]
## what a knife may turn into this: what it is called on the table, and in here
const CHOPS := {lamb = "lamb", meat = "beef", brisket = "brisket", venison = "venison", camel = "camel", tail_fat = "tail_fat", onion = "onion", garlic = "garlic", parsley = "parsley", mint = "mint", spinach = "spinach", dill = "dill", chili = "chili", pepper = "pepper"}

var parts := {}
var mixed := 1.0
var worked := 0.0
var fine := 0.5


func _init(what := {}, how_mixed := 1.0, how_worked := 0.0, how_fine := 0.5) -> void:
	parts = what.duplicate()
	mixed = how_mixed
	worked = how_worked
	fine = how_fine


func grams() -> float:
	var g := 0.0
	for k: String in parts:
		if not k.begins_with("~"):
			g += parts[k]
	return g


func share(kind: String) -> float:
	return parts.get(kind, 0.0) / maxf(grams(), 0.001)


## takes this many grams of all of it out, and gives back what that was
func take(g: float) -> Mix:
	var part := clampf(g / maxf(grams(), 0.001), 0.0, 1.0)
	var out := Mix.new({}, mixed, worked, fine)
	for k: String in parts.keys():
		out.parts[k] = parts[k] * part
		parts[k] -= out.parts[k]
		if parts[k] < 0.001:
			parts.erase(k)
	return out


func add(o: Mix) -> void:
	var a := grams()
	var b := o.grams()
	if a + b <= 0.0:
		return
	mixed = (mixed * a + o.mixed * b) / (a + b)
	worked = (worked * a + o.worked * b) / (a + b)
	fine = (fine * a + o.fine * b) / (a + b)
	for k: String in o.parts:
		parts[k] = parts.get(k, 0.0) + o.parts[k]


## Something new falls into it: it lies beside the rest until somebody mixes it
func put(kind: String, amount: float) -> void:
	var g := grams()
	if not kind.begins_with("~") and g > 0.0:
		mixed = mixed * g / (g + amount * 6.0)
	parts[kind] = parts.get(kind, 0.0) + amount


func copy() -> Mix:
	return Mix.new(parts, mixed, worked, fine)


## a piece of food, chopped small: what of it
static func of(kind: String, g: float) -> Mix:
	var what: String = CHOPS.get(kind, kind)
	if what == "onion":
		return Mix.new({onion = g * (1.0 - JUICE), onion_water = g * JUICE}, 1.0, 0.0, 0.0)
	return Mix.new({what: g}, 1.0, 0.0, 0.0)


## all of these together, 0..1
func shares(kinds: Array) -> float:
	var s := 0.0
	for k: String in kinds:
		s += share(k)
	return s


## the colour of a Mound: r tail fat, g pale, b green, a beef
func colour() -> Color:
	return Color(share("tail_fat"), shares(PALE), shares(GREEN), shares(RED))


## how much juice is in it that one could squeeze out, 0..1
func wet() -> float:
	return clampf(share("onion_water") / JUICE * 1.2, 0.0, 1.0)


func volume() -> float:
	return grams() / Meat.DENSE


func fat() -> float:
	return share("tail_fat") + 0.14 * share("lamb") + 0.10 * shares(RED)


## 0 falls to pieces .. 1 holds on to the iron. Kneading binds it; wet onions and too little or too much fat don't
func sticky() -> float:
	var f := fat()
	var s := 0.25 + 0.75 * worked
	s *= 1.0 - 0.45 * smoothstep(0.34, 0.55, f)
	s *= 1.0 - minf(0.7, 9.0 * maxf(0.0, share("onion_water") - 0.012))
	s *= 1.0 - 0.8 * smoothstep(0.30, 0.65, shares(PALE) + shares(GREEN))       # onions alone hold on to nothing
	s *= lerpf(0.72, 1.0, smoothstep(0.0, 0.30, fine))                            # nor do big lumps
	return clampf(s * lerpf(0.75, 1.0, mixed), 0.0, 1.0)


func pack() -> Array:
	return [parts, mixed, worked, fine]


static func from(w: Array) -> Mix:
	return Mix.new(w[0], w[1], w[2], w[3])


## the colours of kebab/mince.gdshaderinc
func paint(m: ShaderMaterial) -> void:
	m.set_shader_parameter("fatty", clampf(fat(), 0.0, 0.95))
	m.set_shader_parameter("onion", clampf(share("onion") + share("garlic"), 0.0, 1.0))
	m.set_shader_parameter("herbs", clampf(shares(GREEN), 0.0, 1.0))
	m.set_shader_parameter("beef", clampf(shares(RED) / maxf(shares(RED) + share("lamb"), 0.01), 0.0, 1.0))
	m.set_shader_parameter("mixed", mixed)
	m.set_shader_parameter("worked", worked)
	m.set_shader_parameter("grain", lerpf(0.172, 0.112, fine))
