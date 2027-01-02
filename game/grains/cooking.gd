class_name GrainCooking
## What water and heat do to whatever lies loose in a pot: it drinks, swells, gets soft, gives its starch to the water, steams, and turns
## golden where it lies on the hot floor. Everybody works it out alike, only the host takes the water out of the pot (Liquids.soak).

const STEP := 0.25
const SECS := 40.0               # until rice in boiling water has drunk what it needs
const MOST := 1.38               # so much more than it needs it can drink: mush
const FULL_LID := 0.26           # steam finishes this much under a lid
const DRY := 25.0                # millilitres: less than this and the floor of the pot is dry
const CALM := 0.30               # a heap of rice browns so much slower than a slice in a pan: it is damp, and nobody wants to run for it
const KEEPS := 0.34              # with less fire than this it only stays warm: its crust gets golden and no darker


## `fire` 0..1.25 under the vessel, `lid`: it is shut
static func step(l: Lot, it: Item, soup: Liquids, fire: float, lid: bool, dt: float) -> void:
	var b: Brew = soup.brews.get(it.id) if soup else null
	var water := b.amount() if b else 0.0
	if water > 0.0:                                          # fat is no water: it makes them shine, and they fry in it
		for k: String in b.parts.keys():
			if float(Larder.line(k).fat) > 50.0 and not k.begins_with("~"):
				var fat: float = b.parts[k]
				water -= fat
				var takes := minf(minf(fat, l.grams() * 0.12 - l.oil), dt * l.grams() * 0.02)
				if takes > 0.0:
					l.oil += takes
					if soup.kitchen.host():
						soup.turn(it, k, "", takes)
	if fire <= 0.0 and water < 3.0 and l.heat < 24.0 and l.drunk < 1.0:
		return
	l.sunk = smoothstep(0.25, 0.6, water / maxf(l.heap.ml, 1.0))
	if l.sunk > 0.1:
		l.heap.awake = maxf(l.heap.awake, 0.3)
		l.heap.level((1.0 - exp(-dt * 2.6)) * l.sunk)
	var thirst := l.thirst()
	var weight := maxf(l.grams() + l.drunk, 40.0)
	if water > DRY:
		l.heat = lerpf(l.heat, b.heat, 1.0 - exp(-dt / clampf(weight / 260.0, 1.0, 6.0)))
		l.secs = 0.0
		l.boiled = l.boiled or hot_enough(l)
	else:
		l.secs += dt
		if fire > 0.02:
			l.heat = move_toward(l.heat, 101.0, dt * fire * 3.2 * clampf(1500.0 / weight, 0.6, 5.0))
		else:
			l.heat += (20.0 - l.heat) * dt * (0.0022 if lid else 0.006)
	var hot := Larder.boils(l.heat)
	if thirst > 0.0:
		# it drinks: a little of cold water, all it can of boiling
		var most := thirst * lerpf(0.20, MOST, hot)
		if water > 0.5 and l.drunk < most:
			var want := minf(minf(thirst * dt / SECS * (0.18 + 0.92 * hot), most - l.drunk), water)
			if soup.kitchen.host():
				var got := soup.soak(it, want)
				_colours(l, got)
				l.parts["~salt"] = l.parts.get("~salt", 0.0) + float(got.get("~salt", 0.0))
			l.drunk += want
		elif water <= 0.5 and hot > 0.3 and not lid and l.secs > 8.0:        # open and dry over the fire: it dries out again
			l.drunk = minf(l.drunk, maxf(l.drunk - thirst * dt * 0.0022 * maxf(fire, 0.15), thirst * 0.25))      # what never drank stays dry
		# and gets soft, as far as the water goes; steam under a lid finds what is left between the grains
		var x := l.drunk / thirst
		var far := x + FULL_LID * hot * smoothstep(0.35, 0.7, x) if lid and x < 1.0 else x
		far = minf(far, 1.06) if x < 1.0 else 1.0 + (x - 1.0) * 1.5      # a little too much water only makes it softer
		if far > l.done:
			l.done = move_toward(l.done, far, dt / 34.0 * hot)
		if l.done > 0.55 and l.loose > 0.35 and hot > 0.5:   # it sets: one block until somebody turns it
			l.loose = move_toward(l.loose, 0.3, dt * (0.05 if water > 0.5 or l.done < 0.93 else 0.003))      # once it has drunk all, what was loosened stays loose
		if water > thirst * 1.2 and hot > 0.4 and l.starch > 0.12:             # a lot of boiling water takes the starch along
			var gone := minf(l.starch - 0.12, dt * 0.012 * hot)
			l.starch -= gone
			soup.turn(it, "water", "starch", gone * l.grains() * 0.22)
		if b and hot > 0.4 and water > DRY * 2.0:              # boiling rice makes its water white, however well it was washed
			var milk := lerpf(0.016, 0.050, l.starch) * smoothstep(0.0, 0.5, l.grains() / maxf(water, 1.0)) * water - float(b.parts.get("starch", 0.0))
			if milk > 0.0:
				soup.turn(it, "water", "starch", minf(milk, dt * 0.006 * water))
	elif hot > 0.0:                                          # meat, onions: only time and heat
		l.done = minf(2.0, l.done + dt / 70.0 * hot)
	if water > 1.0 and b.heat > 97.0 and fire > 0.0 and soup.kitchen.host():                      # it boils away
		_boils_away(soup, it, (1.2 if lid else 7.0) * minf(fire, 1.0) * dt)
	if fire < 0.05 and l.done > 0.7 and l.heat > 45.0:       # it rests: the crust lets go of the floor
		l.rested += dt
	elif fire >= 0.05:
		l.rested = 0.0
	# the floor: nothing burns while it is wet
	if water < DRY and fire > 0.05 and l.heat > 88.0:
		var wet := clampf(1.0 - l.secs / 5.0, 0.0, 1.0)
		if l.dry():
			wet = 0.0
		if l.dry():
			l.crust = Browning.brown(l.crust, lerpf(0.33, 0.86, clampf(fire, 0.0, 1.0)), wet, dt)
		elif fire > KEEPS or l.crust < Browning.GOLDEN + 0.1:
			l.crust = Browning.brown(l.crust, lerpf(0.40, 0.86, clampf(fire, 0.0, 1.0)), wet, dt * CALM)
		if l.dry():                                          # a thin layer gets there by itself, a heap has to be stirred
			l.toast = move_toward(l.toast, l.crust, dt * 0.05 * smoothstep(0.45, 1.0, l.on_floor()))
			var n := Nature.of(l.kind())
			if n.toasts >= 0.9:                              # roasted chickpeas: crisp, and done without any water
				l.done = maxf(l.done, minf(1.0, l.toast * 2.0))
	l.fit()


static func hot_enough(l: Lot) -> bool:
	return l.heat > 90.0


## what boils away is water: salt, colour and taste stay, and so does what a tomato or a broth is made of
static func _boils_away(soup: Liquids, it: Item, ml: float) -> void:
	var b: Brew = soup.brews[it.id]
	var wet := 0.0
	for k: String in b.parts:
		wet += float(b.parts[k]) * float(k == "water" or PanStew.LEAVES.has(k))
	if wet < 0.5:
		return
	for k: String in b.parts.keys():
		if k == "water" or PanStew.LEAVES.has(k):
			PanStew.leaves(it, k, ml * float(b.parts[k]) / wet, soup)


## what it drinks colours it, whatever that is: tomato red, saffron yellow, broth golden. And it is in there from then on
static func _colours(l: Lot, got: Dictionary) -> void:
	var tint := Color(0, 0, 0, 0)
	for k: String in got:
		var ml := float(got[k])
		if k == "water" or k.begins_with("~") or k.begins_with("%") or k.begins_with("#") or ml <= 0.0:
			continue
		if k == "broth":
			l.parts["~savoury"] = l.parts.get("~savoury", 0.0) + ml * 0.02
		elif Grains.DYES.has(k):
			var d: Array = Grains.DYES[k]
			var g := ml * float(d[1])
			l.parts[d[0]] = l.parts.get(d[0], 0.0) + g
			tint += (d[2] as Color) * (ml / maxf(l.grams(), 1.0) * float(d[3]))
		else:
			l.with[k] = float(l.with.get(k, 0.0)) + ml
			tint += Lot.dye_of(k) * (ml / maxf(l.grams(), 1.0) * 1.6 * maxf(1.0, float(Brew.KINDS.get(k, {}).get("tint", 1.0)) / 12.0))
	if tint.r + tint.g + tint.b > 0.0:
		l.heap.plain = false
		l.heap.changed = true
		for i in l.heap.tint.size():
			var a := l.heap.tint[i].a
			l.heap.tint[i] = (l.heap.tint[i] + tint).clamp()
			l.heap.tint[i].a = a


## how much it smokes, 0..1: it begins before all is lost
static func smokes(l: Lot) -> float:
	return smoothstep(0.86, 1.15, l.crust)


## how much water it has, where 1 is just what it needs: a lid on it and some of that will do, an open pot needs a little more
static func water_for(l: Lot, water: float) -> float:
	return (l.drunk + water) / maxf(l.thirst(), 1.0)


const DUSTY := 0.40              # so much of its starch still on it: washing it once more is worth it
const LITTLE := 0.82             # less than that and it stays hard, even under a lid
const MUCH := 1.50               # more, and it gets too soft, or somebody has to pour some off


## what one would say of the water in there, "" where that isn't the question: nothing in it, it is soup, or it is done anyway
static func says_water(l: Lot, water: float) -> String:
	if l == null or l.grains() < 30.0 or l.grains() < l.grams() * 0.6 or l.done > 0.6:
		return ""
	var w := water_for(l, water)
	return "no water yet" if w < 0.02 else "little water" if w < LITTLE else "enough water" if w < MUCH else "a lot of water" if w < 4.0 else ""


## and how far it is, for whoever looks into the pot: one or two words
static func says(l: Lot, water: float, lid: bool) -> String:
	if l == null or l.grains() < 30.0 or l.grains() < l.grams() * 0.6 or l.dry():
		return ""
	if l.crust > 1.0:
		return "burnt at the bottom"
	if l.crust > 0.80:
		return "burning"
	if l.done > 1.42:
		return "very soft"
	if l.done > 0.93:
		return "golden crust" if l.crust > 0.30 else "done"
	if l.heat < 80.0 or l.done < 0.05:
		return ""
	if water > DRY:
		return "still hard" if l.done < 0.55 else "nearly done"
	return "needs more water" if water_for(l, water) < 1.0 - FULL_LID - 0.05 else "nearly done" if lid else "needs its lid"


## how much steam comes off it, 0..1
static func steams(l: Lot) -> float:
	return smoothstep(60.0, 100.0, l.heat) * clampf(l.drunk / maxf(l.grams() * 0.4, 1.0), 0.0, 1.0)


## little holes stand open in it when the water is gone: now the lid goes on
static func holes(l: Lot, water: float) -> float:
	if l.heap.skin or not l.boiled:                          # turned over: that is its smooth side. Or somebody put it here
		return 0.0
	return smoothstep(0.45, 0.7, l.done) * (1.0 - smoothstep(1.2, 1.4, l.done)) * (1.0 - smoothstep(20.0, 90.0, water)) * (1.0 - smoothstep(0.3, 0.6, l.loose)) if l.drunk > 0.0 else 0.0
