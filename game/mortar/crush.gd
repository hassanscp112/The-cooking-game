class_name Crush
## How everything behaves under the pestle. A new thing to crush is one more line here.
##
## shape   its body, see Crumbs.SHAPES
## size    half its length, half its thickness, metres
## skin    which tile of art/skins.png
## colour  outside, inside    what it looks like whole and broken
## hard    how many good hits it takes until it breaks
## tender  a whole one gives in so many times faster: soft from the fire
## pulp    so soft that this part of it is a mass at once, full of strings.
## into    what it breaks into, one entry for each step: [shape, how many, how big against its parent]. After the last one it is powder or paste
## hop     how far it jumps when it is hit
## flat    it is squashed first, down to this part of its height
## water, oil    millilitres of it in a gram
## dense   grams in a millilitre once it is crushed
## one     grams that one of them stands for: small seeds are shown a little too big and too few
## grind   how well it gives in to rubbing instead of pounding (1 as well as the others)
## dyes    crushed it colours everything around it, so many times as strongly as its weight
## speck   dark bits of its skin stay in the powder, 0..1
## spills  another kind that falls out of it when it opens: [kind, how many]
## green   a herb: chopped, it falls apart into loose leaves that lie everywhere, see Mortars._scatter(). Pounded for too long it gets dark and bitter
## cracks  bread: crisp pieces break when they are tossed, until the dressing has made them soft
## coats   cut pieces of it fall into curved coats when a salad is tossed: {size, one, inside}, as above, and how the outer (colour) and the inner ones (pale) look
## loose   the same for anything else that comes as one heap of many small bodies: the seeds of a pomegranate

static var KINDS := {
	pepper = {shape = "ball", size = Vector2(0.0037, 0.0035), skin = 1, colour = Color("58463a"), inside = Color("cdbb97"), hard = 1.1, into = [["shard", 3, 0.66], ["shard", 2, 0.66]], hop = 1.0, water = 0.05, oil = 0.03, dense = 0.40, one = 0.14, speck = 0.42},
	cumin = {shape = "seed", size = Vector2(0.0046, 0.0015), skin = 2, colour = Color("8c6b3d"), inside = Color("a68650"), hard = 0.6, into = [["shard", 2, 0.42]], hop = 0.6, water = 0.05, oil = 0.05, dense = 0.38, one = 0.12, speck = 0.25},
	coriander = {shape = "ball", size = Vector2(0.0031, 0.0030), skin = 2, colour = Color("b08d57"), inside = Color("d2b884"), hard = 0.5, into = [["shard", 3, 0.66]], hop = 0.8, water = 0.05, oil = 0.02, dense = 0.34, one = 0.12, speck = 0.20},
	sesame = {shape = "seed", size = Vector2(0.0024, 0.0012), skin = 0, colour = Color("dcc48d"), inside = Color("c9a878"), hard = 0.5, into = [], hop = 0.3, water = 0.03, oil = 0.50, dense = 0.80, one = 0.16},
	sumac = {shape = "ball", size = Vector2(0.0028, 0.0025), skin = 1, colour = Color("84262a"), inside = Color("8f2a28"), hard = 0.5, into = [["shard", 2, 0.66]], hop = 0.5, water = 0.10, oil = 0.02, dense = 0.40, one = 0.12, speck = 0.35},
	sichuan_pepper = {shape = "half", size = Vector2(0.0032, 0.0028), skin = 1, colour = Color("7a3322"), inside = Color("b98a62"), hard = 0.5, into = [["shard", 3, 0.66], ["shard", 2, 0.66]], hop = 0.7, water = 0.08, oil = 0.06, dense = 0.34, one = 0.12, speck = 0.35},
	salt = {shape = "shard", size = Vector2(0.0026, 0.0024), skin = 0, colour = Color("e4e0d6"), inside = Color("eeebe4"), hard = 0.5, into = [], hop = 0.5, water = 0.0, oil = 0.0, dense = 1.10, one = 0.20},
	saffron = {shape = "seed", size = Vector2(0.0085, 0.0005), skin = 2, colour = Color("a3230f"), inside = Color("d4641c"), hard = 0.4, into = [], hop = 0.0, water = 0.08, oil = 0.0, dense = 0.30, one = 0.02, dyes = 60.0},
	cardamom = {shape = "seed", size = Vector2(0.0092, 0.0042), skin = 2, colour = Color("8a9659"), inside = Color("b9b483"), hard = 1.0, into = [["flake", 2, 0.75], ["flake", 2, 0.5]], hop = 0.6, water = 0.08, oil = 0.05, dense = 0.40, one = 0.22, spills = ["cardamom_seed", 5]},
	cardamom_seed = {shape = "shard", size = Vector2(0.0019, 0.0017), skin = 1, colour = Color("33241a"), inside = Color("6d5a45"), hard = 0.5, into = [], hop = 0.8, water = 0.08, oil = 0.05, dense = 0.50, one = 0.05},
	chili = {shape = "pod", size = Vector2(0.0200, 0.0052), skin = 1, colour = Color("8a1c10"), inside = Color("b8431c"), hard = 0.7, into = [["flake", 4, 0.34], ["flake", 2, 0.62]], hop = 0.3, water = 0.08, oil = 0.05, dense = 0.38, one = 0.55},
	lime = {shape = "ball", size = Vector2(0.0135, 0.0128), skin = 1, colour = Color("94703f"), inside = Color("70503a"), hard = 2.2, into = [["shell", 5, 0.72], ["shard", 2, 0.48], ["shard", 2, 0.6]], hop = 0.8, water = 0.08, oil = 0.0, dense = 0.42, one = 2.6},
	chickpea = {shape = "pea", size = Vector2(0.0076, 0.0070), skin = 0, colour = Color("e2c48c"), inside = Color("f0dcb0"), hard = 0.7, into = [["half", 2, 0.95], ["lump", 2, 0.62]], hop = 0.25, flat = 0.6, water = 0.46, oil = 0.02, dense = 1.05, one = 1.7},
	chickpea_raw = {shape = "pea", size = Vector2(0.0073, 0.0068), skin = 0, colour = Color("dcc286"), inside = Color("e2ca8c"), hard = 1.2, into = [["half", 2, 0.95], ["shard", 3, 0.62], ["shard", 2, 0.6]], hop = 0.7, water = 0.22, oil = 0.05, dense = 0.90, one = 1.5},
	garlic = {shape = "clove", size = Vector2(0.0125, 0.0066), skin = 0, colour = Color("e6dcc0"), inside = Color("eee8d2"), hard = 0.8, into = [["lump", 3, 0.66], ["lump", 2, 0.62]], hop = 0.0, flat = 0.38, water = 0.58, oil = 0.0, dense = 1.0, one = 3.0},
	walnut = {shape = "nut", size = Vector2(0.0120, 0.0075), skin = 1, colour = Color("b59c68"), inside = Color("ebe0bd"), hard = 0.8, into = [["lump", 3, 0.66], ["lump", 3, 0.6]], hop = 0.4, water = 0.04, oil = 0.42, dense = 0.75, one = 2.0},
	leaf = {shape = "leaf", size = Vector2(0.0125, 0.0080), skin = 4, colour = Color("6f9e40"), inside = Color("4c7a2a"), hard = 1.0, into = [["leaf", 2, 0.66], ["leaf", 2, 0.6]], hop = 0.0, dyes = 7.5, water = 0.72, oil = 0.0, dense = 0.90, one = 0.35, grind = 1.8, green = true},
	parsley = {shape = "leaf", size = Vector2(0.0078, 0.0062), skin = 4, colour = Color("4f7f2c"), inside = Color("3f6c22"), hard = 1.0, into = [["leaf", 2, 0.62], ["leaf", 2, 0.6]], hop = 0.0, dyes = 7.5, water = 0.74, oil = 0.0, dense = 0.90, one = 0.35, grind = 1.8, green = true},
	dill = {shape = "strand", size = Vector2(0.0110, 0.0016), skin = 2, colour = Color("6c8f3a"), inside = Color("54782a"), hard = 0.8, into = [["strand", 2, 0.60], ["strand", 2, 0.6]], hop = 0.0, dyes = 4.0, water = 0.74, oil = 0.0, dense = 0.90, one = 0.30, grind = 1.8, green = true},
	spinach = {shape = "leaf", size = Vector2(0.0130, 0.0100), skin = 4, colour = Color("3c6a26"), inside = Color("2f5a1c"), hard = 1.0, into = [["leaf", 2, 0.66], ["leaf", 2, 0.6]], hop = 0.0, dyes = 5.0, water = 0.82, oil = 0.0, dense = 0.95, one = 0.70, grind = 1.8, green = true},
	wild_garlic = {shape = "leaf", size = Vector2(0.0130, 0.0058), skin = 4, colour = Color("4c8434"), inside = Color("3d6f28"), hard = 1.0, into = [["leaf", 2, 0.66], ["leaf", 2, 0.6]], hop = 0.0, dyes = 5.0, water = 0.78, oil = 0.0, dense = 0.92, one = 0.40, grind = 1.8, green = true},
	sorrel = {shape = "leaf", size = Vector2(0.0125, 0.0066), skin = 4, colour = Color("6d9638"), inside = Color("5a7c28"), hard = 1.0, into = [["leaf", 2, 0.66], ["leaf", 2, 0.6]], hop = 0.0, dyes = 4.0, water = 0.82, oil = 0.0, dense = 0.94, one = 0.40, grind = 1.8, green = true},
	thyme = {shape = "leaf", size = Vector2(0.0040, 0.0024), skin = 4, colour = Color("667a48"), inside = Color("556a34"), hard = 1.0, into = [["leaf", 2, 0.66]], hop = 0.0, dyes = 4.0, water = 0.50, oil = 0.02, dense = 0.70, one = 0.16, grind = 1.8, green = true},
	# ---- pastes that are poured in: never whole
	tahini = {shape = "lump", size = Vector2(0.006, 0.004), skin = 7, colour = Color("cdb283"), inside = Color("cdb283"), hard = 0.1, into = [], hop = 0.0, water = 0.02, oil = 0.56, dense = 1.0, one = 1.0},
	yogurt = {shape = "lump", size = Vector2(0.006, 0.004), skin = 7, colour = Color("f2e8cf"), inside = Color("f2e8cf"), hard = 0.1, into = [], hop = 0.0, water = 0.62, oil = 0.04, dense = 1.0, one = 1.0},
	# ---- cut food that goes into the mortar
	star_anise = {shape = "shell", size = Vector2(0.0110, 0.0046), skin = 1, colour = Color("6b3a20"), inside = Color("8a5230"), hard = 1.6, into = [["shard", 3, 0.66], ["shard", 2, 0.66], ["shard", 2, 0.66]], hop = 0.7, water = 0.08, oil = 0.06, dense = 0.40, one = 0.4, speck = 0.30},
	ginger = {shape = "lump", size = Vector2(0.0085, 0.0060), skin = 3, colour = Color("b8935a"), inside = Color("dfc06e"), hard = 1.0, into = [["lump", 2, 0.66], ["strand", 3, 0.7]], hop = 0.1, flat = 0.5, water = 0.70, oil = 0.0, dense = 1.0, one = 1.2},
	cabbage = {shape = "leaf", size = Vector2(0.0140, 0.0100), skin = 4, colour = Color("b6bf76"), inside = Color("dadbb4"), hard = 1.1, into = [["leaf", 2, 0.66], ["leaf", 2, 0.6]], hop = 0.0, dyes = 0.6, water = 0.88, oil = 0.0, dense = 0.95, one = 0.9, grind = 1.5, green = true},
	tofu = {shape = "lump", size = Vector2(0.0090, 0.0072), skin = 7, colour = Color("e6e0cc"), inside = Color("ece7d6"), hard = 0.2, tender = 1.5, into = [["lump", 3, 0.66], ["lump", 2, 0.6]], hop = 0.0, flat = 0.5, water = 0.74, oil = 0.05, dense = 1.0, one = 1.2, pulp = 0.5},
	onion = {shape = "lump", size = Vector2(0.0085, 0.0062), skin = 0, colour = Color("e3d3b6"), inside = Color("e6dcc6"), hard = 0.9, into = [["lump", 2, 0.66], ["lump", 2, 0.6]], hop = 0.1, flat = 0.6, water = 0.85, oil = 0.0, dense = 1.0, one = 1.2,
		coats = {size = Vector2(0.0235, 0.0046), colour = Color("86324a"), inside = Color("efe4ce"), pale = Color("ae8482"), one = 5.0}},
	carrot = {shape = "lump", size = Vector2(0.0085, 0.0065), skin = 3, colour = Color("d2691e"), inside = Color("df8232"), hard = 1.6, into = [["shard", 3, 0.62], ["shard", 2, 0.6]], hop = 0.5, water = 0.80, oil = 0.0, dense = 1.0, one = 1.2},
	cucumber = {shape = "lump", size = Vector2(0.0090, 0.0066), skin = 0, colour = Color("3d5a22"), inside = Color("cbd39c"), hard = 0.7, into = [["lump", 2, 0.66], ["lump", 2, 0.6]], hop = 0.1, flat = 0.5, water = 0.88, oil = 0.0, dense = 1.0, one = 1.3},
	aubergine = {shape = "lump", size = Vector2(0.0095, 0.0070), skin = 0, colour = Color("2c1a2a"), inside = Color("cfc497"), hard = 0.9, into = [["lump", 2, 0.66], ["lump", 2, 0.6]], hop = 0.0, flat = 0.5, water = 0.62, oil = 0.0, dense = 1.0, one = 1.3},
	# out of its burnt skin: it falls into silky strings, and those into a cream
	aubergine_flesh = {shape = "strand", size = Vector2(0.0300, 0.0036), skin = 7, colour = Color("cdb788"), inside = Color("c8b282"), hard = 0.5, tender = 6.0, into = [["strand", 2, 0.72], ["strand", 2, 0.7]], hop = 0.0, flat = 0.6, water = 0.78, oil = 0.0, dense = 1.0, one = 2.4, pulp = 1.0, grind = 1.5},
	# only its seeds: they pop, and everything gets red
	pomegranate = {shape = "ball", size = Vector2(0.0064, 0.0052), skin = 0, colour = Color("8c0f18"), inside = Color("b02430"), hard = 0.5, into = [["lump", 1, 0.7]], hop = 0.5, dyes = 3.0, water = 0.80, oil = 0.0, dense = 1.0, one = 0.9, speck = 0.25, loose = true},
	# wheat groats, soaked until they are soft
	bulgur = {shape = "cluster", size = Vector2(0.0086, 0.0054), skin = 3, colour = Color("d2a257"), inside = Color("e0bd7c"), hard = 0.4, into = [], hop = 0.1, water = 0.50, oil = 0.01, dense = 1.0, one = 0.9},
	# torn by hand. A crisp piece cracks when the salad is tossed
	flatbread = {shape = "crust", size = Vector2(0.0200, 0.0034), skin = 3, colour = Color("c67d30"), inside = Color("e6c98f"), hard = 0.6, into = [["crust", 2, 0.72], ["shard", 3, 0.6]], hop = 0.7, water = 0.25, oil = 0.02, dense = 0.36, one = 3.4, cracks = true},
	bread = {shape = "lump", size = Vector2(0.0130, 0.0100), skin = 3, colour = Color("b57c40"), inside = Color("ead6aa"), hard = 0.6, into = [["lump", 2, 0.72], ["shard", 3, 0.6]], hop = 0.4, flat = 0.6, water = 0.30, oil = 0.02, dense = 0.36, one = 3.4, cracks = true},
	mushroom = {shape = "lump", size = Vector2(0.0090, 0.0065), skin = 0, colour = Color("9a7448"), inside = Color("c7ad84"), hard = 0.6, into = [["lump", 2, 0.66], ["lump", 2, 0.6]], hop = 0.0, flat = 0.5, water = 0.88, oil = 0.0, dense = 0.9, one = 1.0},
	meat = {shape = "lump", size = Vector2(0.0095, 0.0070), skin = 3, colour = Color("6e1d16"), inside = Color("84291e"), hard = 1.8, into = [["lump", 2, 0.72], ["lump", 2, 0.66]], hop = 0.0, flat = 0.5, water = 0.62, oil = 0.08, dense = 1.0, one = 1.5},
}


## what the shared larder calls it, see cooking/larder.gd; and how done it is before anybody cooks it
const LARDER := {pepper = "black_pepper", coriander = "coriander_seed", lime = "dried_lime", chickpea = "chickpeas", chickpea_raw = "chickpeas", leaf = "mint", cardamom_seed = "cardamom", meat = "beef", chili = "dried_chili", chili_fresh = "chili"}
## what is cooked or needs no cooking when it comes out of its bowl
const DONE := {bulgur = 1.0, flatbread = 1.0, bread = 1.0, chickpea = 1.0, walnut = 1.0, sesame = 1.0}
## poured in, these become part of the soft mass. Everything else that is poured is a liquid, also when a food has the same name: lemon juice
const PASTES := ["tahini", "yogurt"]
## this much of its taste is there at once although it is whole
const WHOLE := 0.35


static func larder(kind: String) -> String:
	return LARDER.get(kind, kind)


## the same amounts under the larder's names
static func as_food(mix: Dictionary) -> Dictionary:
	var out := {}
	for k: String in mix:
		var n := larder(k)
		out[n] = float(out.get(n, 0.0)) + float(mix[k])
	return out


## Any other food can be crushed too: its line is made from what the knife and the larder know about it
static func has(kind: String) -> bool:
	if KINDS.has(kind):
		return true
	var food := "chili" if kind == "chili_fresh" else kind
	if not Foods.has(food) and Grain.ALL.has(food) and Grain.ALL[food].what == 0 and Larder.has(food):
		KINDS[kind] = _of_grain(food)
		return true
	if not Foods.has(food) or not Larder.has(food):
		return false
	var c: Color = Foods.ALL[food].get("out", Color(0.62, 0.46, 0.30))
	var l := Larder.line(food)
	KINDS[kind] = {shape = "lump", size = Vector2(0.0090, 0.0065), skin = 0, colour = c.darkened(0.12), inside = c.lerp(Color.WHITE, 0.12), hard = 0.9, into = [["lump", 2, 0.66], ["lump", 2, 0.6]],
		hop = 0.1, flat = 0.6, water = clampf(float(l.wet) * 0.0115, 0.1, 0.88), oil = clampf(float(l.fat) * 0.01, 0.0, 0.6), dense = 1.0, one = 1.2}
	return true


## flour, rice, lentils: what comes as a heap of grains. Flour is powder at once, the others lie in small clusters
static func _of_grain(kind: String) -> Dictionary:
	var g: Dictionary = Grain.ALL[kind]
	var l := Larder.line(kind)
	var powder: bool = g.look == 2
	return {shape = "lump" if powder else "seed" if g.look == 0 else "pea", size = Vector2(0.004, 0.003) if powder else Vector2(0.0062, 0.0021) if g.look == 0 else Vector2(0.0036, 0.0030) * float(g.size), skin = 0, colour = g.raw if powder else g.done, inside = (g.raw if powder else g.done as Color).lightened(0.10),
		hard = 0.1 if powder else 0.5, into = [], hop = 0.05, water = 0.04 if powder else clampf(float(l.wet) * 0.0115, 0.1, 0.88), oil = clampf(float(l.fat) * 0.01, 0.0, 0.6), dense = 0.9 if powder else 1.0, one = 0.9 if powder else 0.45}


static func powder(kind: String) -> bool:
	return Grain.ALL.has(kind) and Grain.ALL[kind].look == 2


## a food from the table, under the name it has in here
static func of_item(kind: String) -> String:
	return {chili = "chili_fresh", loaf_1 = "bread", loaf_2 = "bread", bun_top = "bread", bun_bottom = "bread", mint = "leaf"}.get(kind, kind)


## A heap of loose small things: it lies about as single ones, not as one body
static func line(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func scatters(kind: String) -> bool:
	return has(kind) and (KINDS[kind].has("green") or KINDS[kind].has("loose"))


## what part of its taste a whole one gives right away
static func gives(kind: String) -> float:
	return 1.0 if (KINDS[kind].into as Array).is_empty() or kind in ["sumac", "pomegranate"] or KINDS[kind].has("green") else WHOLE


## millilitres that a gram of it takes up once it is crushed
static func room(kind: String) -> float:
	return 1.0 / float(KINDS[kind].dense)
