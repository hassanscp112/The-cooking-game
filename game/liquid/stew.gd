class_name Stew
extends RefCounted
## What time and fire do to a soup. The pieces give off their juice, and later fall to mush that thickens it; bread and potatoes drink;
## green fades; the water goes off as steam, and what is left gets stronger.
## Only the host works this out, about twice a second. The others hear of it: Liquids.turn(), soak() and _hear_juice().

const STEAM := 60.0              # millilitres a second from every square metre of soup that boils wildly
const SHARE := 0.0004            # and never more than this part of what the pot holds: a very wide one would be dry in no time
const DEEP := 0.35               # fuller than this: full speed. The less there is the slower it goes, so nobody comes back to an empty pot at once
const LEFT := 0.2                # broth boils down to this much of itself, see "glaze" in Brew
const AT_ONCE := 15.0            # seconds in which something that comes in fried and done gives off its juice
## millilitres of thickening in a kilo of food that has cooked to pieces
const MUSH := {potato = 200.0, pumpkin = 150.0, lentils = 260.0, rice = 240.0, peas = 120.0, bread = 300.0, tomato = 60.0, carrot = 40.0, onion = 50.0, carp = 60.0, zucchini = 60.0, aubergine = 80.0}

## sticking
const STICKS := Vector2(0.42, 0.85)      # so thick it begins to, and so thick it does it fast
const BITES := Vector2(0.35, 0.90)       # over a gentle fire nothing burns, over a fierce one it does
const CATCHES := 55.0            # seconds until porridge on full fire has burned black, if nobody stirs
const CALM := 6.0                # a good stir lasts this long
const BLACK := 0.5               # from here on what sits there is burnt. Until then stirring brings it back
const FLAKES := 3500.0           # millilitres of "burnt" from a square metre of black bottom

var stuck := {}                  # vessel id -> how much sits on the bottom, 0..1. It belongs to the pot: the good top can be poured away
var _still := {}                 # vessel id -> seconds since somebody stirred
var _told := {}                  # what the others know of `stuck`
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
			_stick(v, b, dt)


static func name_of(o: Item) -> String:
	return o.kind if Brew.KINDS.has(o.kind) else String(Larder.SAME.get(o.kind, o.kind))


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
		var secs := Larder.time(food, all.thickness(o) if all else 0.03) if Larder.has(food) else 75.0
		secs = maxf(secs, 6.0) if secs > 0.0 else 30.0
		if done > had + 0.1:
			secs = minf(secs, AT_ONCE)
		var most := o.mass * Liquids.JUICE
		_tell(home, o.id, food if Brew.KINDS.has(food) else "food", minf(1.0 - had, dt / secs * strong) * most)
	elif MUSH.has(food) and done > had:
		_tell(home, o.id, "mush", (minf(done, 2.0) - had) * o.mass * float(MUSH[food]))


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
	ml = minf(ml, minf(h.room * SHARE * hard * dt, (water + broth * (1.0 - LEFT)) * 0.5))
	var of_broth := ml * broth / (water + broth)
	l.steam_off(v, "water", ml - of_broth)
	l.steam_off(v, "broth", of_broth)
	l.turn(v, "broth", "glaze", of_broth * LEFT / (1.0 - LEFT))


## Thick soup sits still at the bottom and burns there. Stirring in time brings it back, later the ladle scrapes black flakes off
func _stick(v: Item, b: Brew, dt: float) -> void:
	var f: Flow = l.flows.get(v.id)
	var had: float = stuck.get(v.id, 0.0)
	var moved := f != null and f.wild > 0.10 and f.spoon.x < 5.0
	_still[v.id] = 0.0 if moved else float(_still.get(v.id, CALM)) + dt
	var now := had
	if moved:
		var off := minf(had, dt * 0.16 * clampf(f.wild * 3.0, 0.4, 1.5))
		now -= off
		var black := off * smoothstep(BLACK - 0.1, BLACK + 0.2, had)
		if black > 0.0:
			_flakes(v, b, black)
	else:
		var fire := l.fire_under(v)
		if fire > 0.15 and b.heat > 80.0 and _still[v.id] >= CALM:
			var risk := smoothstep(STICKS.x, STICKS.y, b.thick()) * smoothstep(BITES.x, BITES.y, fire)
			now = minf(1.0, had + dt * risk / CATCHES)
		if had > BLACK + 0.2 and fire > 0.15 and float(b.parts.get("burnt", 0.0)) < b.amount() * 0.03:      # it can be tasted before anybody scrapes
			_flakes(v, b, dt * 0.004 * had)
	if now != had or now > 0.0:
		stuck[v.id] = now
	if absf(now - float(_told.get(v.id, 0.0))) > (0.02 if now > 0.0 else 0.0):
		_told[v.id] = now
		if l.kitchen.linked() and l.multiplayer.get_peers():
			l._hear_stuck.rpc(v.id, now)


func _flakes(v: Item, b: Brew, part: float) -> void:
	var r: float = Hollow.of(v).wall[0][0]
	l.fill(v, {burnt = part * FLAKES * PI * r * r * 1.3}, b.heat)
