class_name Batter
## Anything wet that has enough flour or egg in it sets on hot iron: an omelette, a pancake, a crêpe, an egg sheet with herbs, whatever somebody mixed in
## a bowl and poured out. Nobody has to know what it is called: how much flour, egg and water are in it says how thick it lies there, how long it takes and
## how it looks. What has less of them stays a sauce, see pan_stew.gd.

const ENOUGH_FLOUR := Vector2(0.15, 0.78)    # grams of flour for each gram of flour, egg and liquid: less is a sauce, more is only wet flour
const ENOUGH_EGG := 0.25         # millilitres of egg for each of all of it: less than that binds a sauce, but doesn't set
const LEAST := 3.0               # millilitres. What drips after it belongs to it as well
const LEAVENS := 0.30            # so much higher it gets while it sets: flour holds the steam


static func flour_in(what: Dictionary) -> float:
	return float(what.get("flour", 0.0)) * Brew.DENSE + float(what.get("%flour", 0.0)) + float(what.get("%lump", 0.0))


static func egg_in(what: Dictionary) -> float:
	return float(what.get("egg_white", 0.0)) + float(what.get("egg_yolk", 0.0))


## Does that set? What of it belongs to it then: all but the fat it is fried in. {}: no. `more`: there is some of it already, so a drop will do
static func of(what: Dictionary, more := false) -> Dictionary:
	var flour := flour_in(what)
	var egg := egg_in(what)
	var wet := 0.0
	var pulp := 0.0
	var out := {}
	for k: String in what:
		if Brew.KINDS.has(k):
			var s := Skillet.sort(k)
			if s == Skillet.FATTY:
				continue
			if k != "flour" and not k.begins_with("egg_"):
				if s == Skillet.WATERY:
					wet += float(what[k])
				else:
					pulp += float(what[k])
			out[k] = what[k]
		elif k.begins_with("~") or Brew.name_of(k) in ["flour", "lump"] and k.begins_with("%"):
			out[k] = what[k]
	if egg + flour + wet + pulp < (0.2 if more else LEAST):
		return {}
	var dry := flour / maxf(flour + egg + wet, 0.01)
	var sets := dry >= ENOUGH_FLOUR.x and dry <= ENOUGH_FLOUR.y or egg / maxf(egg + flour + wet + pulp, 0.01) >= ENOUGH_EGG
	return out if sets else {}


## {white, yolk, flour, more: millilitres of all the rest, tone: its own colour, plain: how much that counts, 0 for nothing but egg,
## with: what else one tastes in it}
static func told(what: Dictionary) -> Dictionary:
	var out := {white = float(what.get("egg_white", 0.0)), yolk = float(what.get("egg_yolk", 0.0)), flour = flour_in(what), more = 0.0, with = {}}
	var own := 0.0
	var eggs := 0.01
	var parts := {}
	for k: String in what:
		if k.begins_with("~"):
			if k not in [Brew.CREAM, Brew.COOKED]:
				out.with[k] = what[k]
			continue
		if not Brew.KINDS.has(k):
			continue
		parts[k] = what[k]
		var t := float(what[k]) * float(Brew.KINDS[k].tint)
		if k.begins_with("egg_"):
			eggs += t * 2.0
			continue
		own += t
		if k != "flour":
			out.more += float(what[k])
			out.with[k] = what[k]
	if out.flour > 0.0:
		parts.flour = out.flour / Brew.DENSE
	out.tone = Brew.new(parts).colour()
	out.plain = maxf(floury(out), smoothstep(0.35, 0.75, own / (own + eggs)))
	return out


## 0 egg .. 1 batter: for whoever has white, yolk, flour and more
static func floury(e: Variant) -> float:
	return smoothstep(0.04, 0.15, dry(e))


static func dry(e: Variant) -> float:
	return e.flour / maxf(e.flour + e.white + e.yolk + e.more, 0.01)


## millilitres of all of it
static func room(e: Variant) -> float:
	return e.white + e.yolk + e.more + e.flour / Brew.DENSE


## so thick it lies there by itself when it has run as far as it wants to, metres
static func lies(e: Variant) -> float:
	return lerpf(Egg.FLAT, lerpf(0.0026, 0.0110, smoothstep(0.17, 0.56, dry(e))), floury(e))
