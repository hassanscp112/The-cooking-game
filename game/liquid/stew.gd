class_name Stew
extends RefCounted
## What time and fire do to a soup. The pieces give off their juice, and later fall to mush that thickens it; bread and potatoes drink;
## green fades; the water goes off as steam, and what is left gets stronger.
## Only the host works this out, about twice a second. The others hear of it: Liquids.turn(), soak() and _hear_juice().

const STEAM := 110.0             # millilitres a second from every square metre of soup that boils wildly
const DEEP := 0.35               # fuller than this: full speed. The less there is the slower it goes, so nobody comes back to an empty pot at once
const LEFT := 0.2                # broth boils down to this much of itself, see "glaze" in Brew
const AT_ONCE := 15.0            # seconds in which something that comes in fried and done gives off its juice
## millilitres of thickening in a kilo of food that has cooked to pieces
const MUSH := {potato = 200.0, pumpkin = 150.0, lentils = 260.0, rice = 240.0, peas = 120.0, bread = 300.0, tomato = 60.0, carrot = 40.0, onion = 50.0, carp = 60.0, zucchini = 60.0, aubergine = 80.0}

var l: Liquids
var steams := true               # tests that count every millilitre turn it off


func _init(of: Liquids) -> void:
	l = of


func step(dt: float) -> void:
	var all := Morsels.at(l.kitchen)
	for id: int in l._swims:
		var o := l.kitchen.thing(id)
		var home: int = l._swims[id]
		if o and home >= 0 and l.brews.has(home) and l.brews[home].amount() >= Liquids.WET:
			_give(o, home, all, dt)
			if all:
				_drink(o, home, all, dt)
	for v in l._vessels:
		var b: Brew = l.brews.get(v.id)
		if b and b.amount() >= 1.0 and not v.card.has("pool"):
			_fade(v, b, dt)
			_steam(v, b, dt)


static func name_of(o: Item) -> String:
	return "bread" if o.kind.begins_with("loaf") else o.kind


## its juice, bit by bit until it is done; from then on it falls apart
func _give(o: Item, home: int, all: Morsels, dt: float) -> void:
	var b: Brew = l.brews[home]
	var strong := Larder.boils(b.heat)
	if strong <= 0.0:
		return
	var food := name_of(o)
	var had: float = l._given.get(o.id, 0.0)
	var done := all.of(o).done if all else 0.0
	if had < 1.0:
		var secs := Larder.time(food, o.thin() if o is Food else 0.03) if Larder.has(food) else 75.0
		secs = maxf(secs, 6.0) if secs > 0.0 else 30.0
		if done > had + 0.1:
			secs = minf(secs, AT_ONCE)
		var most := o.mass * Liquids.JUICE
		_tell(home, o.id, food if Brew.KINDS.has(food) else "food", minf(1.0 - had, dt / secs * strong) * most)
	elif MUSH.has(food) and done > had:
		_tell(home, o.id, "starch", (minf(done, 2.0) - had) * o.mass * float(MUSH[food]))


func _tell(home: int, id: int, kind: String, ml: float) -> void:
	if ml < 0.001:
		return
	l._hear_juice(home, id, kind, ml)
	if l.kitchen.linked() and l.multiplayer.get_peers():
		l._hear_juice.rpc(home, id, kind, ml)


## bread, potatoes and whatever else takes up soup, with the salt that is in it
func _drink(o: Item, home: int, all: Morsels, dt: float) -> void:
	var ml := all.thirst(o, dt) * (1.0 if l.brews[home].heat > 60.0 else 0.5)
	if ml > 0.05:
		all.soak(o, l.soak(l.kitchen.thing(home), ml))


func _fade(v: Item, b: Brew, dt: float) -> void:
	var hot := Larder.boils(b.heat)
	if hot <= 0.0:
		return
	for k: String in b.parts.keys():
		var card: Dictionary = Brew.KINDS[k]
		if card.has("fades"):
			l.turn(v, k, card.fades, float(b.parts[k]) * (1.0 - exp(-dt * hot / float(card.keeps))))


## the water goes, all else stays. What there is of broth goes with it, but leaves its best behind
func _steam(v: Item, b: Brew, dt: float) -> void:
	var hard := l.boils(v)
	var water: float = b.parts.get("water", 0.0)
	var broth: float = b.parts.get("broth", 0.0)
	if not steams or hard <= 0.01 or water + broth < 1.0:
		return
	var h := Hollow.of(v)
	var r := h.at(h.level(b.amount(), 0.0))
	var ml := PI * r * r * STEAM * hard * clampf(b.amount() / (h.room * DEEP), 0.25, 1.0) * dt
	ml = minf(ml, (water + broth * (1.0 - LEFT)) * 0.5)
	var of_broth := ml * broth / (water + broth)
	l.steam_off(v, "water", ml - of_broth)
	l.steam_off(v, "broth", of_broth)
	l.turn(v, "broth", "glaze", of_broth * LEFT / (1.0 - LEFT))
