class_name GrainCooking
## What water and heat do to whatever lies loose in a pot: it drinks, swells, gets soft, gives its starch to the water, steams, and turns
## golden where it lies on the hot floor. Everybody works it out alike, only the host takes the water out of the pot (Liquids.soak).

const STEP := 0.25
const SECS := 46.0               # until rice in boiling water has drunk what it needs
const MOST := 1.38               # so much more than it needs it can drink: mush
const FULL_LID := 0.26           # steam finishes this much under a lid
const DRY := 25.0                # millilitres: less than this and the floor of the pot is dry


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
		far = minf(far, 1.06) if x < 1.0 else 1.0 + (x - 1.0) * 2.3
		if far > l.done:
			l.done = move_toward(l.done, far, dt / 34.0 * hot)
		if l.done > 0.55 and l.loose > 0.35 and hot > 0.5:   # it sets: one block until somebody turns it
			l.loose = move_toward(l.loose, 0.3, dt * 0.05)
		if water > thirst * 1.2 and hot > 0.4 and l.starch > 0.12:             # a lot of boiling water takes the starch along
			var gone := minf(l.starch - 0.12, dt * 0.012 * hot)
			l.starch -= gone
			soup.turn(it, "water", "starch", gone * l.grains() * 0.22)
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
		l.crust = Browning.brown(l.crust, lerpf(0.33, 0.86, clampf(fire, 0.0, 1.0)), wet, dt)
		if l.dry():                                          # a thin layer gets there by itself, a heap has to be stirred
			l.toast = move_toward(l.toast, l.crust, dt * 0.05 * smoothstep(0.45, 1.0, l.on_floor()))
			var n := Nature.of(l.kind())
			if n.toasts >= 0.9:                              # roasted chickpeas: crisp, and done without any water
				l.done = maxf(l.done, minf(1.0, l.toast * 2.0))
	l.fit()


static func hot_enough(l: Lot) -> bool:
	return l.heat > 90.0


## what boils away is water: salt, colour and taste stay
static func _boils_away(soup: Liquids, it: Item, ml: float) -> void:
	var b: Brew = soup.brews[it.id]
	var got := soup.soak(it, ml)
	var back := {}
	for k: String in got:
		if k.begins_with("~"):
			back[k] = got[k]
	if back:
		soup.fill(it, back, b.heat)


## what it drinks colours it: tomato red, broth golden
static func _colours(l: Lot, got: Dictionary) -> void:
	var red := float(got.get("sour_red", 0.0))
	var gold := float(got.get("broth", 0.0))
	if red > 0.0:
		l.parts.tomato_paste = l.parts.get("tomato_paste", 0.0) + red * 0.05
	if gold > 0.0:
		l.parts["~savoury"] = l.parts.get("~savoury", 0.0) + gold * 0.02
	if red > 0.0:
		var t := red * 0.05 / maxf(l.grams(), 1.0) * 100.0 * 0.16
		for i in l.heap.tint.size():
			l.heap.tint[i].g = minf(1.0, l.heap.tint[i].g + t)


## how much steam comes off it, 0..1
static func steams(l: Lot) -> float:
	return smoothstep(60.0, 100.0, l.heat) * clampf(l.drunk / maxf(l.grams() * 0.4, 1.0), 0.0, 1.0)


## little holes stand open in it when the water is gone: now the lid goes on
static func holes(l: Lot, water: float) -> float:
	if l.heap.skin or not l.boiled:                          # turned over: that is its smooth side. Or somebody put it here
		return 0.0
	return smoothstep(0.45, 0.7, l.done) * (1.0 - smoothstep(1.2, 1.4, l.done)) * (1.0 - smoothstep(20.0, 90.0, water)) * (1.0 - smoothstep(0.3, 0.6, l.loose)) if l.drunk > 0.0 else 0.0
