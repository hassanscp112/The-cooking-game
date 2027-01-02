class_name PanStew
## What flour, sugar, cream and broth do on hot iron when they are not a batter: flour goes into the fat and the liquid and thickens it, sugar melts and
## turns gold, cream and broth boil down and leave their best behind. The host works it out, a few times a second. The same for everything that is poured in there.

const INTO := 1.2                # what part of the flour that lies there goes into the sauce in a second
const COOKS := 9.0               # seconds until flour in hot fat has lost its raw taste, and twice as long in a sauce
const MELTS := 150.0             # degrees: sugar without water
const GOLD := 9.0                # seconds until what has melted is golden
const BURNS := Vector2(0.60, 0.85)       # so hot, and caramel turns black
const SUGAR := 2.0               # grams of it in one unit of sweet, see Larder
const HOLDS := 2.0               # and so many dissolve in a millilitre of water


static func step(fry: Frying, pan: Item, i: Skillet, soups: Liquids, dt: float) -> void:
	_flour(fry, pan, i, soups, dt)
	if i.brew == null or i.brew.everything().is_empty():
		return
	var hot := i.degrees()
	for k: String in ["flour"]:
		if i.brew.parts.has(k) and hot > 80.0:
			var wet := i.water() > 2.0
			soups.turn(pan, k, "roux", float(i.brew.parts[k]) * (1.0 - exp(-dt * smoothstep(80.0, 130.0, hot) / (COOKS * (2.0 if wet else 1.0)))) + 0.004)
	_sugar(pan, i, soups, hot, dt)
	if hot > Stew.SETS:                                      # too little egg to set by itself: it is flakes in the sauce
		for k: String in ["egg_white", "egg_yolk"]:
			if i.brew.parts.has(k):
				var ml := soups.turn(pan, k, "%" + k, float(i.brew.parts[k]))
				soups.turn(pan, "", "%" + k + ".d", ml)


## flour that was strewn into fat or into a sauce doesn't lie there dry for long
static func _flour(fry: Frying, pan: Item, i: Skillet, soups: Liquids, dt: float) -> void:
	var g := Grains.at(fry.kitchen)
	var l := g.lot(pan) if g else null
	if l and l.grams() > 0.0 and l.kind() == "flour" and i.brew and i.brew.amount() > 1.5:
		var h := g.grab(pan, maxf(l.heap.ml * INTO * dt, 3.0), Vector2.ZERO, 1.0)
		var what := {}
		for k: String in h.get("parts", {}):
			if k in ["flour", "lump"]:
				what.flour = float(what.get("flour", 0.0)) + float(h.parts[k]) / Brew.DENSE
			elif Brew.KINDS.has(k) or k.begins_with("~"):
				what[k] = h.parts[k]
		soups.fill(pan, what, i.brew.heat)
	if i.brew:
		for k: String in ["%flour", "%lump"]:
			if i.brew.loose.has(k):
				soups.turn(pan, k, "flour", maxf(float(i.brew.loose[k]) * INTO * dt, 0.5))


static func _sugar(pan: Item, i: Skillet, soups: Liquids, hot: float, dt: float) -> void:
	var b := i.brew
	var sweet := float(b.melted.get("~sweet", 0.0)) * SUGAR
	var room := i.water() * HOLDS
	if sweet > room + 0.3:                                   # more of it than water to hold it: one sees it lie there
		var out := (sweet - room) / SUGAR
		soups.out_of(pan, {"~sweet": out})
		soups.fill(pan, {sugar_grains = out * SUGAR / Larder.grams_in("sugar_grains")}, b.heat)
	elif b.parts.has("sugar_grains") and room - sweet > 0.3:
		var g := minf(float(b.parts.sugar_grains) * Larder.grams_in("sugar_grains"), (room - sweet) * dt)
		soups.out_of(pan, {sugar_grains = g / Larder.grams_in("sugar_grains")})
		soups.fill(pan, {"~sweet": g / SUGAR}, b.heat)
	if hot > MELTS - 15.0 and i.water() < 2.0:
		for k: String in ["sugar_grains", "honey"]:
			if b.parts.has(k):
				soups.turn(pan, k, "caramel", float(b.parts[k]) * (1.0 - exp(-dt * smoothstep(MELTS - 15.0, MELTS + 25.0, hot) / GOLD)) + 0.004)
	if b.parts.has("caramel") and i.water() < 2.0 and i.heat > BURNS.x:
		soups.turn(pan, "caramel", "burnt", float(b.parts.caramel) * (1.0 - exp(-dt * smoothstep(BURNS.x, BURNS.y, i.heat) / 14.0)))


## `off` millilitres of water have gone up as steam. Whatever there is of watery things gives its part of it, and leaves behind what was in it
static func steams_off(pan: Item, i: Skillet, soups: Liquids, off: float) -> void:
	var all := 0.0
	for k: String in i.brew.parts:
		if Skillet.sort(k) == Skillet.WATERY:
			all += float(i.brew.parts[k])
	if all <= 0.0:
		return
	for k: String in i.brew.parts.keys():
		if Skillet.sort(k) == Skillet.WATERY:
			var ml := minf(off * float(i.brew.parts[k]) / all, float(i.brew.parts[k]))
			leaves(pan, k, ml, soups)


## so much steam out of this: {cream: [what it becomes, what part of it that is]}
const LEAVES := {broth = ["glaze", Stew.LEFT], cream = ["thick_cream", 0.42], yogurt = ["thick_cream", 0.30], tomato_sauce = ["tomato", 0.22], starch = ["roux", 0.10]}

static func leaves(v: Item, k: String, ml: float, soups: Liquids) -> void:
	soups.steam_off(v, k, ml)
	if LEAVES.has(k):
		soups.turn(v, k, LEAVES[k][0], ml * float(LEAVES[k][1]) / (1.0 - float(LEAVES[k][1])))
