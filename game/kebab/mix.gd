class_name Mix
extends RefCounted
## What is worked together in a bowl: grams of this and that. Minced meat for kebab, or any other filling mixed by hand.
## `mixed`: 0 everything lies beside each other .. 1 evenly spread. `worked`: 0 crumbly .. 1 so kneaded that it sticks to the iron and to itself.
## Names are those of cooking/larder.gd; a name that starts with ~ is a taste, not a weight.

var parts := {}
var mixed := 1.0
var worked := 0.0


func _init(what := {}, how_mixed := 1.0, how_worked := 0.0) -> void:
	parts = what.duplicate()
	mixed = how_mixed
	worked = how_worked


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
	var out := Mix.new({}, mixed, worked)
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
	for k: String in o.parts:
		parts[k] = parts.get(k, 0.0) + o.parts[k]


## Something new falls into it: it lies beside the rest until somebody mixes it
func put(kind: String, amount: float) -> void:
	var g := grams()
	if not kind.begins_with("~") and g > 0.0:
		mixed = mixed * g / (g + amount * 6.0)
	parts[kind] = parts.get(kind, 0.0) + amount


func copy() -> Mix:
	return Mix.new(parts, mixed, worked)


func fat() -> float:
	return share("tail_fat") + 0.14 * share("lamb") + 0.10 * share("beef")


## 0 falls to pieces .. 1 holds on to the iron. Kneading binds it; wet onions and too little or too much fat don't
func sticky() -> float:
	var f := fat()
	var s := 0.25 + 0.75 * worked
	s *= 1.0 - 0.45 * smoothstep(0.34, 0.55, f)
	s *= 1.0 - 1.6 * maxf(0.0, share("onion_water") - 0.02) * 4.0
	return clampf(s * lerpf(0.75, 1.0, mixed), 0.0, 1.0)


func pack() -> Array:
	return [parts, mixed, worked]


static func from(w: Array) -> Mix:
	return Mix.new(w[0], w[1], w[2])


## the colours of kebab/mince.gdshaderinc
func paint(m: ShaderMaterial) -> void:
	m.set_shader_parameter("fatty", clampf(fat(), 0.0, 0.7))
	m.set_shader_parameter("onion", clampf(share("onion") * 1.5, 0.0, 0.7))
	m.set_shader_parameter("herbs", clampf(share("parsley") * 5.0, 0.0, 0.6))
	m.set_shader_parameter("beef", clampf(share("beef") / maxf(share("beef") + share("lamb"), 0.01), 0.0, 1.0))
	m.set_shader_parameter("mixed", mixed)
	m.set_shader_parameter("worked", worked)
