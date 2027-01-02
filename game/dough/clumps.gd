class_name Clumps
extends Node
## Shapes things by hand out of whatever lies in a bowl, as long as that holds together: minced meat, mashed potato, rice, soaked chickpeas, with egg, flour or
## crumbs to bind them. Whether it holds follows from what is in there and how wet and how coarse it is. No dish is known here. input/jobs/clump_shape.gd is
## the motion, a Clump is what comes of it.

const LEAST := 12.0              # grams: less than this nobody shapes
const MOST := 170.0              # a big patty
const HOLDS := 0.35              # holds less than this: it falls apart between the hands
const COOL := 52.0               # degrees: hotter than this nobody puts a hand in
## How well a gram of it makes other things stick, where that isn't clear from the larder's line. [raw, cooked]
const STICKS := {egg_white = [1.9, 0.1], egg_yolk = [1.7, 0.1], egg = [1.8, 0.1], flour = [1.7, 1.2], bread = [0.9, 0.9], flatbread = [0.6, 0.6], potato = [0.25, 1.0], rice = [0.0, 0.95], bulgur = [0.3, 0.8],
	chickpeas = [0.95, 0.5], lentils = [0.3, 0.7], cheese = [0.6, 0.6], mozzarella = [0.7, 0.7], melting_cheese = [0.7, 0.7], pumpkin = [0.0, 0.5], aubergine_flesh = [0.3, 0.3], noodles = [0.1, 0.4],
	tahini = [0.5, 0.5], walnut = [0.25, 0.25], honey = [0.9, 0.9], date_syrup = [0.9, 0.9], roux = [1.3, 1.3], tail_fat = [0.4, 0.1]}

const TONES := {shrimp = Color(0.80, 0.69, 0.60), egg_white = Color(0.90, 0.86, 0.72), egg_yolk = Color(0.94, 0.72, 0.28), egg = Color(0.93, 0.78, 0.42), flour = Color(0.90, 0.86, 0.76)}
const DONE_TONES := {shrimp = Color(0.92, 0.68, 0.52), egg_white = Color(0.94, 0.90, 0.80), egg_yolk = Color(0.92, 0.76, 0.40), egg = Color(0.92, 0.80, 0.50), flour = Color(0.86, 0.78, 0.60)}

const CRUMB := 13.0              # grams: into such lumps a heap of mince falls
const CRUMBS := 18               # and never into more than that
const SETS := 76.0               # degrees: enough egg or flour in it, and nobody stirs, and it is one soft piece
const CALM := 3.0                # seconds
const SET_MOST := 700.0          # grams

var kitchen: Kitchen
var turnovers: Turnovers
var _known := {}                 # number of a vessel -> [time, what inside() said]
var _from := {}                  # number of one that is just coming -> the vessel it was made in
var _calm := {}                  # number of a vessel -> seconds since something moved in there
var _look_in := 0.0
var _owes := {}                  # number of a vessel -> {kind: grams that were taken from pieces which still lie there}


func set_up(in_bakery: Bakery) -> void:
	kitchen = in_bakery.kitchen
	turnovers = in_bakery.turnovers
	name = "Clumps"


static func at(k: Kitchen) -> Clumps:
	return k.get_node_or_null("Bakery/Clumps") as Clumps


## How well a gram of this sticks to what is beside it
static func sticks(kind: String, done: float, size: float, fine: float) -> float:
	var l := Larder.line(kind)
	var s := 0.05
	if STICKS.has(kind):
		s = lerpf(STICKS[kind][0], STICKS[kind][1], smoothstep(0.5, 0.95, done))
	elif l.risky:                                            # raw meat and fish
		s = lerpf(1.0, 0.2, smoothstep(0.25, 0.7, done))
	elif not l.fresh and fine > 0.6:                         # a purée of something
		s = 0.25
	return s * lerpf(1.0 - 0.9 * smoothstep(0.011, 0.028, size), 1.0, fine)


## Everything in this vessel as one mix: {} or {all (as Turnovers.filling tells it), grams, holds, mix, colours, coarse, done, tastes, heat}
func inside(v: Item) -> Dictionary:
	if v == null or not v.is_vessel() or v.card.has("pool") or v.card.get("refills", false) or v.round_part() > 0.18 or v.round_part() < 0.045 or v is Basin or kitchen.ask("speaks_for", v):
		return {}
	var now := Time.get_ticks_msec()
	if _known.has(v.id) and now - int(_known[v.id][0]) < 220:
		return _known[v.id][1]
	var w := _inside(v)
	_known[v.id] = [now, w]
	return w


func _inside(v: Item) -> Dictionary:
	var morsels := Morsels.at(kitchen)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var mortars := kitchen.get_node_or_null("Mortars") as Mortars
	var grains := Grains.at(kitchen)
	if morsels == null:
		return {}
	var all := []
	var tastes := {}
	var heat := 0.0
	var free := 0.0
	for it in _loose(v):
		if it is Dough or it is Animal:
			return {}
		var b := morsels.bite(it)
		var size := b.size as float
		if it is Food and (it as Food).dice:                 # a heap of chips: each of them counts
			size = pow((it as Food).lump.volume / maxi((it as Food).dice.chips.size(), 1), 1.0 / 3.0)
		b.size = size
		b.grams = maxf(0.0, float(b.grams) - float(_owes.get(v.id, {}).get(b.kind, 0.0)))
		if it is Clump and not it.crumb() or it is Falafel:                     # shaped ones lie in it: that is a bowl of them
			return {}
		all.append([b, Turnovers._colour(it, b), Vector2.ZERO] + Turnovers._hues(it))
	if mortars and mortars.bed(v):
		var bed := mortars.bed(v)
		for b: Dictionary in bed.bites():
			for k: String in b.soaked:                       # egg, oil, water that was worked in
				free += float(b.soaked[k]) * _wets(k)
				if Larder.has(k):
					var drop := _bite(k, float(b.soaked[k]) * Crusts.dense(k), b.heat)
					all.append([drop, Color(), Vector2.ZERO, _tones(drop)])
			b.soaked = {}
			var tones := _tones(b)
			var dyed := _light(bed.colour())                  # herbs and saffron colour everything round them
			tones[0][0] = (tones[0][0] as Color).lerp(dyed, 0.5 * float(b.fine))
			tones[0][1] = (tones[0][1] as Color).lerp(dyed * Color(0.93, 0.88, 0.76), 0.3 * float(b.fine))
			all.append([b, Color(), Vector2.ZERO, tones])
	if grains:
		for b: Dictionary in grains.bites(v):
			if b.done < 0.5 and b.kind in ["rice", "lentils"] and float(b.grams) > 8.0:      # raw rice, hard as sand
				return {}
			all.append([b, Color(), Vector2.ZERO, _tones(b)])
	if soups and soups.brews.has(v.id):
		var b: Brew = soups.brews[v.id]
		heat = b.heat
		var drops := []
		var raw := Vector3.ZERO                              # what is stirred into each other has one colour
		var hot := Vector3.ZERO
		var g_all := 0.0
		for k: String in b.parts:
			var g := float(b.parts[k]) * Crusts.dense(k)
			free += float(b.parts[k]) * _wets(k)
			var drop := _bite(k, g, b.heat)
			drops.append(drop)
			var tone: Array = _tones(drop)[0]
			var strong := g * (0.15 if k in ["water", "broth", "egg_white"] else 1.0)
			raw += Vector3(tone[0].r, tone[0].g, tone[0].b) * strong
			hot += Vector3(tone[1].r, tone[1].g, tone[1].b) * strong
			g_all += strong
		if drops:
			raw /= maxf(g_all, 0.001)
			hot /= maxf(g_all, 0.001)
			for drop: Dictionary in drops:
				all.append([drop, Color(), Vector2.ZERO, [[Color(raw.x, raw.y, raw.z), Color(hot.x, hot.y, hot.z), 1.0]]])
		for k: String in b.loose:                            # flour that nobody has stirred in yet
			if k in ["%flour", "%lump"]:
				var drop := _bite("flour", b.loose[k], b.heat)
				all.append([drop, Color(), Vector2.ZERO, _tones(drop)])
		for k: String in b.melted:
			tastes[k.substr(1)] = b.melted[k]
	return _summed(all, tastes, heat, free)


## What a spoon carries (see Loads), as inside() tells of a vessel
func of_load(l: Loads.Load) -> Dictionary:
	var all := []
	var free := 0.0
	for e: Array in [[l.what.mix, l.what.mill], [l.what.raw, 0.1]]:
		for k: String in e[0]:
			if k != "salt":
				var b := _bite(Crush.larder(k), e[0][k], 15.0)
				b.fine = 0.55 + 0.45 * float(e[1])
				b.done = float(Crush.DONE.get(k, 0.0))
				all.append([b, Color(), Vector2.ZERO, _tones(b)])
	for g in l.pieces:
		var b := _bite(Crush.larder(g.kind), g.grams, 15.0)
		b.fine = minf(0.5, 0.2 * g.step)
		b.size = g.size.x * 2.0
		b.done = float(Crush.DONE.get(g.kind, 0.0))
		all.append([b, Color(), Vector2.ZERO, _tones(b)])
	for k: String in l.what.wets:
		free += float(l.what.wets[k]) * _wets(k)
		if Larder.has(k):
			var drop := _bite(k, float(l.what.wets[k]) * Crusts.dense(k), 15.0)
			all.append([drop, Color(), Vector2.ZERO, _tones(drop)])
	return _summed(all, {salt = float(l.what.mix.salt)} if l.what.mix.has("salt") else {}, 15.0, free, 6.0)


## So many grams of this mix (the larder's names -> grams), worked through like that. Everybody gets the same out of it
func of_mix(mix: Dictionary, grams: float, fine: float) -> Dictionary:
	var all := []
	var sum := 0.0
	for k: String in mix:
		sum += float(mix[k])
	for k: String in mix:
		if k != "salt":
			var b := _bite(k, float(mix[k]) * grams / maxf(sum, 0.01), 20.0)
			b.fine = fine
			all.append([b, Color(), Vector2.ZERO, _tones(b)])
	return _summed(all, {salt = float(mix.salt) * grams / sum} if mix.has("salt") else {}, 20.0, 0.0, 1.0)


## one comes to lie here, and everybody does that for themselves, with the same number
func put_down(id: int, here: Transform3D, w: Dictionary, who: int) -> Item:
	_now(id, here, made_of(w, w.grams, 0.5, 0.0), {mix = {}, tastes = w.tastes, heat = 20.0, done = 0.0}, who)
	return kitchen.thing(id)


func _summed(all: Array, tastes: Dictionary, heat: float, free: float, least := LEAST) -> Dictionary:
	var w := Turnovers.mixed(all)
	if w.grams < least:
		return {}
	var stick := 0.0
	var size := 0.0
	var moist := free
	var hot := 0.0
	var fine := 0.0
	var food := 0.0                                          # without what it drank
	var flour := 0.0
	for e: Array in all:
		var b: Dictionary = e[0]
		var own: Dictionary = Dish._scaled(b.mix, b.grams) if b.mix else {b.kind: b.grams}
		for k: String in own:
			stick += sticks(k, b.done, b.size, b.fine) * float(own[k])
			moist += float(own[k]) * (0.6 if Larder.line(k).flows else float(Larder.line(k).wet) * 0.01)      # honey and oil wet it as well
			flour += float(own[k]) if k == "flour" else 0.0
		for k: String in b.soaked:
			if k.begins_with("~"):                            # "~cooked" and the like say something about a soup, they are nothing in it
				continue
			moist += float(b.soaked[k]) * float(Larder.line(k).wet) * 0.01
		size += float(b.size) * (1.0 - float(b.fine)) * float(b.grams)
		fine += float(b.fine) * float(b.grams)
		food += float(b.grams)
		hot = maxf(hot, float(b.heat) if float(b.grams) > w.grams * 0.1 else 0.0)
		Flavour.add(tastes, b.tastes)
	w.coarse = clampf(w.coarse, lerpf(0.0042, 0.0018, fine / maxf(food, 0.01)), 0.010)      # worked through like this, one still sees that much of it
	w.all = all
	w.tastes = tastes
	w.heat = maxf(heat, hot)
	w.stick = stick / maxf(food, 0.01)
	w.free = free / w.grams
	w.holds = 0.0 if hot > COOL or heat > COOL else smoothstep(0.14, 0.42, w.stick) * (1.0 - smoothstep(0.26, 0.42, w.free)) * (1.0 - smoothstep(0.014, 0.030, size / maxf(food, 0.01))) * smoothstep(0.08, 0.20, moist / w.grams)
	if flour > w.grams * 0.55:                               # that is a dough, and has its own trough
		w.holds = 0.0
	return w


## what it looks like in a mix, raw and cooked through: [[raw, cooked, share]]
static func _tones(b: Dictionary) -> Array:
	var k: String = b.kind
	var c: Color
	if TONES.has(k):
		c = TONES[k]
	elif Turnovers.COLOURS.has(k):
		c = Turnovers.COLOURS[k]
	elif Grain.ALL.has(k) and not Brew.KINDS.has(k):
		c = (Grain.ALL[k].raw as Color).lerp(Grain.ALL[k].done, clampf(b.done, 0.0, 1.0))
	elif Brew.KINDS.has(k) and not Foods.has(k):
		c = Brew.KINDS[k].colour
	elif Crush.has(k):
		c = Crush.line(k).inside
	else:
		c = Foods.ALL[k].out if Foods.has(k) else Color(0.80, 0.68, 0.46)
	var hot: Color = DONE_TONES[k] if DONE_TONES.has(k) else Turnovers.cooked_colour(k, c)
	if Larder.line(k).risky and Foods.has(k) and not TONES.has(k):      # minced, its fat is all through it
		c = c.lerp(Color(0.84, 0.58, 0.52), 0.45 * float(b.fine))
		hot = hot.lerp(Color(0.66, 0.54, 0.42), 0.35 * float(b.fine))
	if b.done >= 0.9:
		c = hot if Larder.line(k).risky else c
	return [[_light(c), _light(hot), 1.0]]


static func _light(c: Color) -> Color:
	return Color(pow(clampf(c.r, 0.0, 1.0), 0.8), pow(clampf(c.g, 0.0, 1.0), 0.8), pow(clampf(c.b, 0.0, 1.0), 0.8))


## how much of a millilitre of it is water that makes a mix run
static func _wets(k: String) -> float:
	return {egg_white = 0.55, egg_yolk = 0.30, yogurt = 0.55, cream = 0.6, tahini = 0.1, flour = 0.0, roux = 0.0, tomato_paste = 0.3}.get(k, float(Larder.line(k).wet) * 0.01 if Larder.line(k).flows or not Foods.has(k) else 0.8) as float


static func _bite(kind: String, grams: float, degrees: float) -> Dictionary:
	return {kind = kind, grams = grams, size = 0.0, done = 0.0, brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0, fine = 1.0, how = "", tastes = {}, soaked = {}, mix = {}, heat = degrees}


func _loose(v: Item) -> Array[Item]:
	var out: Array[Item] = []
	for it in kitchen.riders(v):
		if it.card.get("food", false):
			out.append(it)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		for id in soups.bits.of_things(v.id):
			var it := kitchen.thing(id)
			if it and not it in out:
				out.append(it)
	return out


## what a handful of it looks like, `grams` of it
static func made_of(w: Dictionary, grams: float, flat: float, long: float) -> Dictionary:
	var mix := {}
	for k: String in w.mix:
		mix[k] = snappedf(float(w.mix[k]) * grams / maxf(w.grams, 0.01), 0.01)
	return {form = TurnoverForm.ball(grams / 1.05 * 1e-6, flat, long).pack(), mix = mix, puff = 0.0, kneaded = 1.0, specks = {}, colours = w.colours, coarse = w.coarse, grams = grams}


# ---------------------------------------------------------------- it sets in its vessel

func _physics_process(dt: float) -> void:
	_look_in += dt
	if _look_in < 0.5:
		return
	if kitchen and kitchen.host():
		_let_set(_look_in)
		_let_crumble()
	_look_in = 0.0


## Is that something that sets in the heat as one piece, when it is left alone? Beaten egg, batter, a cake. Not a soup with an egg in it
static func could_set(b: Brew) -> bool:
	if b.amount() < LEAST or b.amount() > SET_MOST:
		return false
	var what := b.parts.merged(b.loose)
	var set_ := Batter.of(what)
	return not set_.is_empty() and Batter.egg_in(what) + Batter.flour_in(what) > b.amount() * 0.2


func _let_set(dt: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null:
		return
	for id: int in soups.brews:
		var b: Brew = soups.brews[id]
		if b.heat < SETS or not could_set(b):
			_calm.erase(id)
			continue
		var v := kitchen.thing(id)
		var f: Flow = soups.flows.get(id)
		if v == null or v.card.has("pool") or not v.holders.is_empty() or f and f.wild > 0.3:
			_calm[id] = 0.0
			continue
		_calm[id] = float(_calm.get(id, 0.0)) + dt
		if _calm[id] > CALM:
			_calm.erase(id)
			_sets(v, b)


func _sets(v: Item, b: Brew) -> void:
	_known.erase(v.id)
	var w := inside(v)
	if w.is_empty() or w.grams > SET_MOST:
		return
	var h := Hollow.of(v)
	var made := made_of(w, w.grams, 1.0, 0.0)
	var ml: float = w.grams / 1.05
	var high := h.level(minf(ml, h.room), 0.0)
	var f := TurnoverForm.cake(ml * 1e-6, h.at((h.floor_at(0.0) + high) * 0.5) - 0.003)
	made.form = f.pack()
	made.puff = 0.5 * smoothstep(0.1, 0.3, Batter.flour_in(b.parts) / maxf(b.amount(), 1.0))
	_out(v, w, 1.0)
	_known.erase(v.id)
	var id := kitchen.new_id()
	_from[id] = v.id
	_born(id, Transform3D(Basis(), v.global_transform * Vector3(0, h.floor_at(0.0) + f.high * 0.5 + 0.002, 0)), made, {tastes = w.tastes, heat = w.heat, done = 0.55}, kitchen.me())


# ---------------------------------------------------------------- a heap of mince somewhere else than on its block

## Chopped meat from the butcher's block that was thrown into a pan, a pot or a bowl falls apart into lumps, and those cook like anything else. On a plate
## it stays one heap, for those who like it raw
func _let_crumble() -> void:
	for p: Mince in kitchen.every(Mince).duplicate():
		if not p.holders.is_empty() or p.carrier or p.is_queued_for_deletion() or p.mix.grams() < 1.0:
			continue
		for v in kitchen.items:
			if v is Basin or v == p or not v.is_vessel() and not _flat_dough(v, p) or v.global_position.distance_squared_to(p.global_position) > 0.16 or not (v is Dough or p.inside == v or kitchen._lies_in(v, p)):
				continue
			crumble(p, v)
			break


## minced meat on a flat dough: lahmacun, a pizza. It goes all over it
func _flat_dough(v: Item, p: Mince) -> bool:
	if not v is Dough or not v.holders.is_empty() or (v as Dough).tall > 0.02 or p.linear_velocity.length() > 0.2:
		return false
	var q := v.global_transform.affine_inverse() * p.global_position
	return q.y > -0.005 and q.y < 0.08 and Vector2(q.x, q.z).length() < (v as Dough).radius * 0.9


func crumble(p: Mince, v: Item) -> void:
	var mix := {}
	var tastes := {}
	for k: String in p.mix.parts:
		if k.begins_with("~"):
			tastes[k.substr(1)] = float(p.mix.parts[k])
		else:
			var what: String = "onion" if k == "onion_water" else k
			mix[what] = float(mix.get(what, 0.0)) + float(p.mix.parts[k])
	var grams := p.mix.grams()
	var whole: bool = v.card.has("heaped") and grams < 400.0
	var n := 1 if whole else clampi(roundi(grams / (CRUMB if not v is Dough else CRUMB * 0.45)), 1, CRUMBS)
	var here := p.global_position if not v is Dough else v.global_position.lerp(p.global_position, 0.4)
	here.y = p.global_position.y
	var r := minf(p.wide() * 0.75, v.round_part() * 0.6) if not v is Dough else (v as Dough).radius * 0.78
	var chance := RandomNumberGenerator.new()
	chance.seed = p.id
	var shares: Array[float] = []
	var sum := 0.0
	for i in n:
		shares.append(chance.randf_range(0.6, 1.4))
		sum += shares[-1]
	for i in n:
		var g := grams * shares[i] / sum
		var w := of_mix(mix, g, 0.6 + 0.4 * p.mix.fine)
		if w.is_empty():
			continue
		var made := made_of(w, g, 0.75, 0.0)
		if not whole:
			made.kneaded = 0.0                               # see Clump.crumb()
			made.form = TurnoverForm.ragged(g / 1.05 * 1e-6, chance.randf_range(0.1, 0.6), chance.randf_range(0.0, 0.35), chance.randf_range(1.0, 38.0)).pack()
		var part := {}
		for k: String in tastes:
			part[k] = float(tastes[k]) * shares[i] / sum
		var at_ := here + Vector3.UP * (0.012 + 0.006 * (i % 3)) + Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * r * sqrt(i / float(n))
		_born(kitchen.new_id(), Transform3D(Basis.from_euler(Vector3(0.0 if whole else chance.randf_range(-0.6, 0.6), chance.randf() * TAU, 0.0)), at_), made, {tastes = part, heat = Morsel.AIR, done = 0.0}, kitchen.me())
	_known.erase(v.id)
	kitchen.vanish(p, false)


# ---------------------------------------------------------------- one is made

## I have shaped one over this vessel. It comes when the host has taken that much out of it; its number is given back at once
func shape(v: Item, grams: float, flat: float, long: float, here: Transform3D) -> int:
	var id := kitchen.new_id()
	if kitchen.host():
		_shape(v.id, id, grams, flat, long, here, kitchen.me())
	else:
		_please.rpc_id(1, v.id, id, grams, flat, long, here)
	return id


@rpc("any_peer", "reliable", "call_remote", 4)
func _please(v: int, id: int, grams: float, flat: float, long: float, here: Transform3D) -> void:
	if kitchen.host() and kitchen.thing(v) and kitchen.thing(id) == null and is_finite(grams + flat + long) and here.is_finite():
		_shape(v, id, clampf(grams, LEAST, MOST), clampf(flat, 0.0, 1.0), clampf(long, 0.0, 1.0), here.orthonormalized(), multiplayer.get_remote_sender_id())


func _shape(vessel: int, id: int, grams: float, flat: float, long: float, here: Transform3D, who: int) -> void:
	var v := kitchen.thing(vessel)
	_known.erase(vessel)
	var w := inside(v)
	if w.is_empty() or w.holds < HOLDS:
		return
	grams = minf(grams, w.grams)
	if w.grams - grams < LEAST:
		grams = w.grams
	var f := grams / maxf(w.grams, 0.01)
	var made := made_of(w, grams, flat, long)
	var tastes := {}
	for k: String in w.tastes:
		tastes[k] = float(w.tastes[k]) * f
	var risky := 0.0
	for k: String in w.mix:
		risky += float(w.mix[k]) if Larder.line(k).risky or k == "flour" else 0.0
	_out(v, w, f)
	_known.erase(vessel)
	_from[id] = vessel
	_born(id, here, made, {mix = made.mix, tastes = tastes, heat = maxf(Morsel.AIR, w.heat), done = _done(w, risky)}, who)


## Something sticky falls off a spoon here. Whoever holds the spoon calls it
func drop(w: Dictionary, place: Vector3) -> Item:
	var id := kitchen.new_id()
	var risky := 0.0
	for k: String in w.mix:
		risky += float(w.mix[k]) if Larder.line(k).risky or k == "flour" else 0.0
	_born(id, Transform3D(Basis(Vector3.UP, id * 1.7), place), made_of(w, w.grams, 0.35, 0.15), {tastes = w.tastes, heat = maxf(Morsel.AIR, w.heat), done = _done(w, risky)}, kitchen.me())
	return kitchen.thing(id)


static func _done(w: Dictionary, risky: float) -> float:
	return minf(w.done, 0.15) if risky > w.grams * 0.08 else w.done


func _born(id: int, here: Transform3D, made: Dictionary, said: Dictionary, who: int) -> void:
	said.mix = made.mix
	if turnovers.bakery._friends():
		_hear.rpc(id, here, made, said, who)
	_now(id, here, made, said, who)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(id: int, here: Transform3D, made: Dictionary, said: Dictionary, who: int) -> void:
	var from := multiplayer.get_remote_sender_id()
	if kitchen.thing(id) == null and Turnover.good(made) and here.is_finite() and (from == 1 or from == who) and said.get("tastes") is Dictionary and said.get("heat") is float and said.get("done") is float:
		_now(id, here.orthonormalized(), made, {mix = made.mix, tastes = said.tastes, heat = said.heat, done = said.done}, who)


func _now(id: int, here: Transform3D, made: Dictionary, said: Dictionary, who: int) -> void:
	Turnover.grown[id] = made
	var o := kitchen.make(Clump.CLUMP, id, here)
	o.set_boss(who)
	o.reset_physics_interpolation()
	if kitchen.host():
		if _from.has(id):
			o.set_meta("out_of", _from[id])
			_from.erase(id)
		said.mix = made.mix
		Morsels.at(kitchen).tell(o, said)


## this share of everything in there is gone. Only the host does it, and everybody hears it from those who look after each of them
func _out(v: Item, w: Dictionary, f: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var mortars := kitchen.get_node_or_null("Mortars") as Mortars
	var grains := Grains.at(kitchen)
	var all := f > 0.985
	var owes: Dictionary = _owes.get_or_add(v.id, {})
	var loose := _loose(v)
	var has := {}
	for it in loose:
		has[it.kind] = float(has.get(it.kind, 0.0)) + it.mass * 1000.0
	var morsels := Morsels.at(kitchen)
	for kind: String in has:                                 # whole pieces go, until it is about as much as was taken
		var mine := loose.filter(func(o: Item) -> bool: return o.kind == kind)
		var key: String = morsels.bite(mine[0]).kind
		var left := float(has[kind]) - float(owes.get(key, 0.0))
		owes[key] = float(owes.get(key, 0.0)) + left * f
		mine.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.y > b.global_position.y)
		for o: Item in mine:
			if all or owes[key] > o.mass * 1000.0 * 0.55:
				owes[key] = maxf(0.0, owes[key] - o.mass * 1000.0) if not all else 0.0
				kitchen.vanish(o, false)
	if all:
		_owes.erase(v.id)
	if mortars and mortars.bed(v):
		var bed := mortars.bed(v)
		if bed.grains:                                        # single pieces that roll about in it are worked in as well
			var n := ceili(bed.grains.size() * f)
			for i in n:
				bed._gone(bed.grains[-1])
		if all:
			bed.wipe()
		elif bed.soft() > 0.0:
			bed.scoop(bed.volume() * f, Vector2.ZERO)
		mortars.worked(v)
	if grains and grains.ml(v) > 0.0:
		grains.grab(v, grains.ml(v) * (1.0 if all else f), Vector2.ZERO, 0.06)
	if soups and soups.brews.has(v.id) and not soups.brews[v.id].empty():
		soups.scoop_out(v, 1.0 if all else f)
