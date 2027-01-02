class_name Morsel
extends RefCounted
## What one piece of food has been through, whoever cooked it: pot, coals, pan, spit or oven. The pieces and their numbers
## are kept by Morsels; here is only what there is to know about one of them.

const AIR := 15.0                # degrees of an evening in the forest
const COOLS := 150.0             # seconds until it has lost most of its heat

var done := 0.0                  # 0 raw, 1 done, 2 overdone
var brown := 0.0                 # its outside on average, see Browning
var black := 0.0                 # and what part of the outside is burnt, 0 to 1
var dry := 0.0                   # 0 juicy, 1 like a shoe
var gave := 0.0                  # what part of its taste has gone into a soup
var fine := 0.0                  # 0 as it was cut, 1 crushed to a paste or a powder
var gone := 0.0                  # what part of its water it has lost: it sinks down and draws together, see Nature
var melted := 0.0                # and what part of it has become sauce or soup
var ran := 0.0                   # what part of its fat has run out. Only the host knows
var how := ""                    # what cooked it last: pot, coals, pan, fireside, spit, oven, stick, steam
var tastes := {}                 # what was strewn or rubbed on it, amounts for the whole piece, see Flavour
var rubbed := {}                 # the spices of `tastes` by name, grams: one sees them on it
var soaked := {}                 # what it drank: {broth = 3, oil = 1, "~salt" = 0.1 ...} as in a Brew
var crust := {}                  # what sticks to its outside, grams and "~tastes": {flour = 3, egg_white = 2, bread = 6}, see Crusts
var crust_set := 0.0             # and how firm that is: 0 raw flour and egg .. 1 baked on
var crust_look := Color(0, 0, 0, 0)      # its colour, a: how much of the food it hides
var crust_rough := 0.0           # 0 smooth like batter .. 1 crumbs
var crust_wet := 0.0
var crust_from := 0.0            # as brown as this the food was when it came on
var crust_cuts := 0              # how many cuts there were by then: a later one goes through it
var crust_said := 0.0            # only the host: as firm as the others know it
var mix := {}                    # minced meat, a filling: what is in it, {beef = 400, onion = 90 ...}. Empty: it is what its kind says
var warm := AIR                  # degrees when they were last looked at
var warm_at := 0.0               # and when that was, seconds
var told := Vector4(0, 0, AIR, 0)        # done, brown, warm and millilitres it drank, as the friends know them


## nothing has happened to it yet
func fresh() -> bool:
	return done <= 0.0 and brown <= 0.0 and fine <= 0.0 and tastes.is_empty() and rubbed.is_empty() and soaked.is_empty() and crust.is_empty() and mix.is_empty() and gave <= 0.0 and warm <= AIR + 1.0


func heat(now: float) -> float:
	return AIR + (warm - AIR) * exp(-maxf(0.0, now - warm_at) / COOLS)


func set_heat(degrees: float, now: float) -> void:
	warm = degrees
	warm_at = now


## a cut goes through: `share` of it is the new piece. What belongs to the whole surface or the inside is the same in both
func cut(share: float) -> Morsel:
	var m := Morsel.new()
	for p: String in ["done", "brown", "black", "dry", "gave", "fine", "gone", "melted", "ran", "how", "warm", "warm_at", "crust_set", "crust_look", "crust_rough", "crust_wet", "crust_from", "crust_cuts", "crust_said"]:
		m.set(p, get(p))
	m.mix = mix.duplicate()                                  # only the shares count in there
	for which: String in ["tastes", "rubbed", "soaked", "crust"]:
		var had: Dictionary = get(which)
		var goes := {}
		for k: String in had:
			goes[k] = float(had[k]) * share
			had[k] = float(had[k]) * (1.0 - share)
		m.set(which, goes)
	return m


func known() -> Vector4:
	return Vector4(done + melted, brown, warm, Brew.amount_of(soaked))


func pack(now: float) -> Array:
	return [snappedf(done, 0.01), snappedf(brown, 0.01), snappedf(black, 0.01), snappedf(dry, 0.01), snappedf(gave, 0.01), snappedf(fine, 0.01),
			how, tastes.duplicate(), soaked.duplicate(), mix.duplicate(), snappedf(heat(now), 0.5), snappedf(gone, 0.01), snappedf(melted, 0.01), rubbed.duplicate(),
			[crust.duplicate(), snappedf(crust_set, 0.01), crust_look, snappedf(crust_rough, 0.01), snappedf(crust_wet, 0.01), snappedf(crust_from, 0.01), crust_cuts] if crust else []]


static func from(a: Array, now: float) -> Morsel:
	var m := Morsel.new()
	if a.size() < 11:
		return m
	m.done = clampf(a[0], 0.0, 2.0)
	m.brown = clampf(a[1], 0.0, Browning.COAL)
	m.black = clampf(a[2], 0.0, 1.0)
	m.dry = clampf(a[3], 0.0, 1.0)
	m.gave = clampf(a[4], 0.0, 1.0)
	m.fine = clampf(a[5], 0.0, 1.0)
	m.how = a[6]
	m.tastes = a[7]
	m.soaked = a[8]
	m.mix = a[9]
	m.set_heat(a[10], now)
	if a.size() > 12:                                        # older games don't know it
		m.gone = clampf(a[11], 0.0, 1.0)
		m.melted = clampf(a[12], 0.0, 1.0)
	if a.size() > 13 and a[13] is Dictionary:
		m.rubbed = a[13]
	if a.size() > 14 and a[14] is Array and a[14].size() == 7 and a[14][0] is Dictionary and a[14][2] is Color:
		m.crust = a[14][0]
		m.crust_set = clampf(a[14][1], 0.0, 1.0)
		m.crust_look = a[14][2]
		m.crust_rough = clampf(a[14][3], 0.0, 1.0)
		m.crust_wet = clampf(a[14][4], 0.0, 1.0)
		m.crust_from = clampf(a[14][5], 0.0, Browning.COAL)
		m.crust_cuts = int(a[14][6])
	return m


## all there is to say about it for whoever eats it, see Dish
func bite(kind: String, grams: float, size: float, now: float) -> Dictionary:
	return {kind = kind, grams = grams, size = size, done = done, brown = brown, black = black, dry = dry, gave = gave, fine = fine,
			how = how, tastes = tastes, rubbed = rubbed, soaked = soaked, crust = crust, crust_set = crust_set, crust_brown = maxf(0.0, brown - crust_from), mix = mix, heat = heat(now)}
