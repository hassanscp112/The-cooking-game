class_name DolmaCooking
## What the pot does to what is packed in it: the leaves turn dark and soft, the rice in them drinks the sauce and swells, the meat gets done,
## what is too full or too loose opens, and the lowest ones brown and burn when no sauce is left under them. The same on every player's PC;
## the host alone takes sauce out of the pot, and tells the others now and then how it really is.

const STEP := 0.25
const SOFT := {leaf = 42.0, onion = 36.0, zucchini = 38.0, aubergine = 44.0, pepper = 40.0, tomato = 30.0, rib = 62.0}     # seconds in boiling sauce until it is soft
const MEAT := 36.0
const RICE := 44.0               # until the rice has drunk what it needs
const DRINKS := 1.5              # grams of sauce for a gram of rice
const BY_ITSELF := 0.42          # so far the rice gets with the juice of meat and onion alone
const JUICY := 220.0             # seconds until what lies raw in a pot without sauce has lost its own juice
const STEAMED := 0.80            # and so far in the steam under a lid
const SURGE := 0.022             # metres the boiling sauce comes up between them
const HOLDS := 70.0              # millilitres a leaf can hold when the rice is done; more, and it opens


static func step(p: Pack, v: Item, soup: Liquids, fire: float, lid: bool, weight: bool, dt: float) -> void:
	var b: Brew = soup.brews.get(v.id) if soup else null
	var sauce := b.amount() if b else 0.0
	if sauce > 25.0:
		p.heat = lerpf(p.heat, b.heat, 1.0 - exp(-dt / clampf(p.ml() / 500.0, 1.0, 6.0)))
		p.dry = 0.0
	else:
		if p.heat > 88.0:
			p.dry += dt
		if fire > 0.02:
			p.heat = move_toward(p.heat, 101.0, dt * fire * 3.2 * clampf(1500.0 / maxf(p.ml(), 100.0), 0.6, 4.0))
		else:
			p.heat += (20.0 - p.heat) * dt * (0.002 if lid else 0.0045)
	var hot := Larder.boils(p.heat)
	p.boil = (smoothstep(0.35, 1.0, fire) if sauce > 25.0 and b.heat > 97.0 else 0.0)
	if fire < 0.05 and p.done() > 0.7 and p.heat > 40.0:
		p.rested += dt
	elif fire >= 0.05:
		p.rested = 0.0
	if b and sauce > 1.0:
		p.sauce = v_level(v, soup, sauce) + SURGE * 0.4 * p.boil
		p.dye = b.colour()
	if p.cake or hot <= 0.0 and sauce < 1.0:
		return
	var level := v_level(v, soup, sauce) + (SURGE * p.boil if sauce > 1.0 else 0.0)
	var red := clampf(float(b.parts.get("sour_red", 0.0)) / maxf(sauce, 1.0) * 2.0, 0.0, 1.0) if b else 0.0
	var thirsty := 0.0
	var wants := PackedFloat32Array()
	wants.resize(p.what.size())
	for i in p.what.size():                                  # who drinks how much
		var w := p.what[i]
		var under := clampf((level - (p.at[i].origin.y - Pack.size(w).y)) / (Pack.size(w).y * 2.0), 0.0, 1.0)
		var warm := hot * maxf(under, 0.85 if lid else 0.30)
		w.skin = minf(2.0, w.skin + dt / float(SOFT[w.kind]) * warm * (1.0 if w.skin < 1.0 else 0.28))
		w.meat = minf(2.0, w.meat + dt / (MEAT if w.kind != "rib" else float(SOFT.rib)) * warm * (1.0 if w.meat < 1.0 else 0.3))
		if under > 0.05:
			w.sauce = move_toward(w.sauce, maxf(0.35, red), dt * 0.12 * hot)
		var rice := w.rice()
		if rice > 0.0:
			var due := rice * DRINKS
			if under > 0.05 and w.drunk < due * 1.35:
				wants[i] = minf(due * dt / RICE * (0.12 + 0.95 * hot) * under, due * 1.35 - w.drunk)
				thirsty += wants[i]
			var x := w.drunk / due
			var alone := STEAMED if lid and sauce > 25.0 else BY_ITSELF
			var far := alone + (1.0 - alone) * x if x < 1.0 else 1.0 + (x - 1.0) * 2.2
			w.done = maxf(w.done, move_toward(w.done, far, dt / 30.0 * warm))
		else:
			w.done = minf(1.0, w.done + dt / (MEAT if w.kind != "rib" else float(SOFT.rib)) * warm)
		_opens(w, p, weight, dt)
	if thirsty > 0.0 and sauce > 0.5:
		var f := minf(1.0, sauce / thirsty)
		var each := {}                                       # one millilitre of it
		for from: Dictionary in [b.parts, b.melted]:
			for k: String in from:
				if k.begins_with("~") or Brew.KINDS.has(k):
					each[k] = float(from[k]) / sauce
		if soup.kitchen.host():
			soup.soak(v, thirsty * f)
		for i in p.what.size():
			if wants[i] > 0.0:
				p.what[i].drink(wants[i] * f, each)
	if sauce > 1.0 and b.heat > 97.0 and fire > 0.0 and soup.kitchen.host():
		GrainCooking._boils_away(soup, v, (1.1 if lid else 7.0) * minf(fire, 1.0) * dt)
	# the bottom layer browns once it is dry down there, and burns: that is the top of the cake later
	if sauce < 60.0 and fire > 0.05 and p.heat > 88.0:
		var raw := 1.0 - smoothstep(0.6, 1.0, p.done())      # raw meat and onions lie in their own juice for minutes: time enough to roll the next leaves
		var wet := clampf(1.0 - p.dry / lerpf(5.0, JUICY, raw), 0.0, 1.0) if sauce < 25.0 else 0.75
		p.crust = Browning.brown(p.crust, lerpf(0.33, 0.86, clampf(fire, 0.0, 1.0)), wet, dt * lerpf(1.0, 0.5, raw), 0.3)
		p.stuck = maxf(p.stuck, smoothstep(0.75, 1.15, p.crust))
		for i in p.what.size():
			var by := p.at[i].origin.y - Pack.size(p.what[i]).y - p.low
			if by < 0.012:
				p.what[i].black = maxf(p.what[i].black, p.crust)
			elif by < 0.05:
				p.what[i].black = maxf(p.what[i].black, (p.crust - 0.55) * 0.8)
	p.grow(DolmaStation._rim(v) - 0.004)
	p.changed = true


## too full, too loose, or thrown about without a plate on top
static func _opens(w: Wrap, p: Pack, weight: bool, dt: float) -> void:
	var due := 0.0
	var full := w.ml() * (1.0 + 0.55 * clampf(w.done, 0.0, 1.0))
	if w.kind == "leaf":
		due = smoothstep(HOLDS, HOLDS + 26.0, full)
		if w.tight < 0.06 and w.skin > 0.4:
			due = maxf(due, 0.35 if weight else 0.8)
	elif w.kind == "onion":
		due = smoothstep(HOLDS * 0.62, HOLDS * 0.95, full)
	elif w.cup():                                            # the rice climbs out and lifts the cap
		due = smoothstep(1.02, 1.75, w.level())
	due = maxf(due, smoothstep(1.55, 2.0, w.skin))
	if not weight and w.rolled():                                           # the boil lifts them and they come undone
		due = maxf(due, p.boil * (1.0 - smoothstep(0.05, 0.30, w.tight)) * 0.9 * smoothstep(0.3, 0.8, w.skin))
	if due > w.burst:
		w.burst = move_toward(w.burst, due, dt * 0.10)


## how high the sauce stands in there, over the vessel's own zero
static func v_level(v: Item, soup: Liquids, ml: float) -> float:
	if ml < 1.0:
		return 0.0
	var h := Hollow.of(v)
	return h.level(ml + soup._taken(v, h, ml), 0.0)


## how much it steams, 0..1
static func steams(p: Pack) -> float:
	return smoothstep(55.0, 100.0, p.heat) * (0.75 if p.done() > 0.2 else 0.4)
