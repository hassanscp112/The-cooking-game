class_name Flavour
## How things taste together. Tastes are AMOUNTS: they add up, mix and pour like the liquid they are in, and when water boils away
## they stay behind. In a Brew they are called "~salt", "~sour" and so on, everywhere else plainly salt, sour ...
##
## salt      grams
## the rest  units. One unit in 100 g is clearly there. How strong it feels grows slower than the amount: twice the honey is not
##           twice as sweet (see feel)

const ALL := ["salt", "sweet", "sour", "bitter", "savoury", "spicy", "fatty", "smoky", "fragrant"]

# salt, grams in 100 g
const BLAND := 0.4
const RIGHT := 0.6
const PLENTY := 1.2
const SWEET_CAKE := 5.5           # so sweet may be what is meant to be sweet and nothing else
const TOO_SALTY := 1.6
const SEA := 2.6                 # nobody eats that

const FAT := 5.0                 # so many millilitres of fat in 100 g are one unit of fatty
const CURVE := 0.6
const CLEAR := 0.6               # a taste this strong is noticed by itself
const CARRIES := ["fatty", "fragrant"]      # they go along with every other taste: butter, cumin
const CARRIED := 1.05            # unless there is so much of them
const MUDDY := 0.6


## adds `more` to `to`, `times` of it
static func add(to: Dictionary, more: Dictionary, times := 1.0) -> void:
	for t: String in more:
		to[t] = float(to.get(t, 0.0)) + float(more[t]) * times


static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	add(out, a, 1.0 - t)
	add(out, b, t)
	return out


## what so many grams of a food bring, fat included. `done` 0 to 2, `brown` see Browning. `fine`: 0 whole, 1 powder
static func of(kind: String, grams: float, done := 1.0, brown := 0.0) -> Dictionary:
	var l := Larder.line(kind)
	var here: Dictionary = l.tastes
	if l.secs > 0.0:
		if done < 1.0 and l.raw:
			here = mix(l.raw, l.tastes, clampf(done, 0.0, 1.0))
		elif done > 1.0 and l.over:
			here = mix(l.tastes, l.over, clampf(done - 1.0, 0.0, 1.0))
	var out := {}
	add(out, here, grams / 100.0)
	add(out, {fatty = float(l.fat) / FAT}, grams / 100.0)
	return browned(out, grams, brown)


## what the liquid in a Brew brings: {water = 900, carrot = 20, ~salt = 8 ...}
static func of_liquid(parts: Dictionary) -> Dictionary:
	var out := {}
	for k: String in parts:
		if k.begins_with("~"):
			add(out, {k.substr(1): parts[k]})
		elif not k.begins_with("#") and not k.begins_with("@"):
			add(out, of(k, float(parts[k]) * Larder.grams_in(k)))
	return out


## golden and brown taste good, black tastes of coal
static func browned(tastes: Dictionary, grams: float, brown: float) -> Dictionary:
	if brown <= 0.0:
		return tastes
	var good := smoothstep(0.1, Browning.BROWN, brown) * (1.0 - smoothstep(Browning.DARK, Browning.BURNT, brown))
	var black := smoothstep(Browning.DARK - 0.05, Browning.BURNT + 0.1, brown)
	add(tastes, {savoury = 4.0 * good, sweet = 1.0 * good, bitter = 22.0 * black, smoky = 5.0 * black}, grams / 100.0)
	return tastes


## a mix (minced meat, a filling, falafel): {beef = 600, onion = 150, salt = 8 ...} in grams
static func of_mix(what: Dictionary, done := 1.0, brown := 0.0) -> Dictionary:
	var out := {}
	var grams := 0.0
	for k: String in what:
		add(out, of(k, what[k], done))
		grams += float(what[k])
	return browned(out, grams, brown)


## a whole spice gives its taste slowly and never all of it; crushed it gives everything at once.
## what part of it has come out after so many seconds in hot soup
static func out_of(fine: float, secs: float) -> float:
	return lerpf(0.45 * (1.0 - exp(-secs / 90.0)), 1.0 - exp(-secs / 2.0), clampf(fine, 0.0, 1.0))


## how strong an amount feels in so many grams of food. Salt stays what it is, grams in 100 g
static func feel(tastes: Dictionary, grams: float) -> Dictionary:
	var out := {}
	for t: String in ALL:
		var much := maxf(0.0, float(tastes.get(t, 0.0))) * 100.0 / maxf(grams, 0.001)
		out[t] = much if t == "salt" else pow(much, CURVE)
	return out


## the same after they have met on the tongue: honey softens what is sour, lemon cuts through fat, cream cools chili,
## and without salt everything stays dull
static func together(feels: Dictionary) -> Dictionary:
	var f := feels
	var lift := lerpf(0.65, 1.0, clampf(f.salt / RIGHT, 0.0, 1.0))
	return {
		salt = f.salt,
		sweet = maxf(0.0, f.sweet - 0.25 * f.sour - 0.15 * f.spicy),
		sour = maxf(0.0, f.sour - 0.55 * f.sweet - 0.15 * f.fatty),
		bitter = maxf(0.0, f.bitter - 0.45 * f.sweet - 0.25 * minf(f.salt, PLENTY)),
		savoury = f.savoury * lift,
		spicy = maxf(0.0, f.spicy - 0.40 * f.fatty - 0.30 * f.sweet),
		fatty = maxf(0.0, f.fatty - 0.50 * f.sour),
		smoky = f.smoky,
		fragrant = f.fragrant * lift,
	}


## 0: one can tell what it is. 1: too many tastes shout at once and none of them leads. From what one feels, before it meets
static func muddy(feels: Dictionary) -> float:
	var loud: Array[float] = []
	for t: String in ALL:
		if t != "salt" and float(feels[t]) >= (CARRIED if t in CARRIES else CLEAR):
			loud.append(feels[t])
	if loud.size() <= 4:
		return 0.0
	loud.sort()
	var rest := 0.0
	for i in loud.size() - 1:
		rest += loud[i]
	var leads: float = loud[-1] / (rest / (loud.size() - 1))                # 1: all the same, 2: one is twice as loud as the others
	var base := float(feels.savoury) / maxf(maxf(feels.sweet, feels.sour), maxf(feels.bitter, feels.spicy))      # meat, onions, broth under it carry all the others: a curry is no mess
	return clampf((loud.size() - 4) * 0.35 + 0.3, 0.0, 1.0) * (1.0 - smoothstep(1.4, 2.4, leads)) * (1.0 - smoothstep(0.70, 1.0, base))


## sweet things need no salt: a carrot, honey. A steak does, however sweet its brown crust is
static func needs_salt(met: Dictionary) -> bool:
	return met.salt < BLAND and (met.get("sweet", 0.0) < 1.5 or met.get("sweet", 0.0) <= met.get("savoury", 0.0))


## the one thing somebody would say after the first spoon, the worst first. "good" when there is nothing to say
static func first_word(met: Dictionary, mud := 0.0) -> String:
	if met.salt > TOO_SALTY:
		return "salty"
	var worst := "good"
	var most := 1.0
	# fat goes well with meat, and what is sweet may be sweet. Honey cake isn't too sweet, a stew like that is
	var cake := smoothstep(1.2, 2.4, met.sweet) * (1.0 - smoothstep(0.4, 0.8, met.savoury / maxf(met.sweet, 0.001))) * (1.0 - smoothstep(0.35, 0.6, met.salt))
	for t: Array in [["bitter", 0.75], ["spicy", 1.4], ["sour", 1.5], ["sweet", lerpf(2.8, SWEET_CAKE, cake)], ["fatty", 1.9 + 0.35 * met.savoury + 0.35 * met.sweet * cake], ["smoky", 1.8]]:
		var over: float = met[t[0]] / t[1]
		if over > most:
			most = over
			worst = t[0]
	if worst != "good":
		return worst
	if needs_salt(met):
		return "bland"
	return "muddy" if mud > MUDDY else "good"
