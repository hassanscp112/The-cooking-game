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
const MUSH := {potato = 200.0, pumpkin = 150.0, lentils = 260.0, rice = 240.0, peas = 120.0, chickpeas = 120.0, bread = 300.0, tomato = 60.0, carrot = 40.0, onion = 50.0, carp = 60.0, zucchini = 60.0, aubergine = 80.0, aubergine_flesh = 120.0}

## sticking
const STICKS := Vector2(0.42, 0.85)      # so thick it begins to, and so thick it does it fast
const BITES := Vector2(0.35, 0.90)       # over a gentle fire nothing burns, over a fierce one it does
const CATCHES := 55.0            # seconds until porridge on full fire has burned black, if nobody stirs
const CALM := 6.0                # a good stir lasts this long
const BLACK := 0.5               # from here on what sits there is burnt. Until then stirring brings it back
const FLAKES := 3500.0           # millilitres of "burnt" from a square metre of black bottom

## what swims in it by the spoonful (rice, lentils, flour), see Brew.loose
const FEW := 0.35                # so much of it for the liquid that is there, and it swims. More, and it lies in it as a heap: that is what game/grains cooks
const FEW_RICE := 0.16           # rice is boiled in little water, that is no soup
const FEW_CHICKPEAS := 0.75      # and of these one wants the pot full
const DRINKS := 1.2              # it can drink a little more than it needs
const WHOLE := {chickpeas = 1.6} # done as much as this they begin to fall to pieces, the others soon after 1
const BREAKS := 45.0             # seconds in which most of the overdone ones fall to pieces
const JUICE := 0.4               # millilitres a gram of it gives away until it is done, see KINDS in Brew
const WETS := 0.022              # flour: what part of it a still soup wets in a second, and what part a stirred one
const STIRS := 1.6
const CLUMPS := 0.17             # and what part of the rest becomes lumps in a hot one

## cream
const SOUR := 1.1                # sourer than this (units in 100 g, see Flavour) and it splits
const LONG := 60.0               # and after so many seconds of boiling hard
const SPLITS := 5.0              # seconds until most of it has
const MILK := 0.10               # a little of it stays milky
## A broth that boils hard for long goes white, because its fat goes into it: bones, a fish, a chicken. Over a gentle fire it stays clear
const ROLLS := Vector2(0.55, 0.90)       # so hard, see Liquids.boils: a pot that stands half off its coals never does
const AFTER := 22.0              # seconds after the last bone and piece of meat has given what it had
const WHITENS := 50.0            # and in so many more it is white
const ROASTED := 1.5             # what is brown when it goes in makes a dark broth: so many millilitres of "glaze" for each of its juice
## eggs
const SETS := 62.0               # degrees: hotter than this a raw one sets
const RIBBONS := 1.0             # seconds until what is stirred in has become ribbons
## what falls to pieces when it is stirred and has cooked far too long: `falls` in the Larder says when
const MELTS := 0.50               # a tomato begins to melt when it is half done
const DISSOLVES := 45.0          # seconds in which all of it would be gone, if it all could
const LEAST := 7.0               # grams: a piece this small does not fall in two, it crumbles
const MANY := 24.0               # with more pieces than this in one soup bigger ones crumble, too: a phone has to draw all of them

var stuck := {}                  # vessel id -> how much sits on the bottom, 0..1. It belongs to the pot: the good top can be poured away
var _still := {}                 # vessel id -> seconds since somebody stirred
var _hard := {}                  # vessel id -> seconds that cream in it has boiled hard
var _boiled := {}                # vessel id -> seconds a broth has boiled hard since nothing in it had anything left to give
var _giving := {}                # vessel id -> true: something still has
var _next := {}                  # vessel id -> seconds until the next piece in it can fall apart
const COOKS := 68.0              # degrees: from here on it has been cooked, see Brew.cooked()

var _told := {}                  # what the others know of `stuck`
var l: Liquids
var steams := true               # tests that count every millilitre turn it off


func _init(of: Liquids) -> void:
	l = of


func step(dt: float) -> void:
	var all := Morsels.at(l.kitchen)
	_giving.clear()
	for id: int in l._swims:
		var o := l.kitchen.thing(id)
		var home: int = l._swims[id]
		if o and home >= 0 and l.brews.has(home) and l.brews[home].amount() >= Liquids.WET:
			if o is Animal:
				for l in (o as Animal).here():
					_give(l, home, all, dt)
				continue
			_give(o, home, all, dt)
			if all:
				_drink(o, home, all, dt)
				_dissolve(o, home, all, dt)
	_heaps()
	for v in l._vessels:
		if not is_instance_valid(v):                       # taken away since they were counted
			continue
		var b: Brew = l.brews.get(v.id)
		if b and b.amount() >= 1.0 and not v.card.has("pool"):
			if b.heat > COOKS and b.cooked() < 0.97:
				l.turn(v, "", Brew.COOKED, b.amount() - float(b.melted.get(Brew.COOKED, 0.0)))
			_swell(v, b, dt)
			_split(v, b, dt)
			_eggs(v, b, dt)
			_fall_apart(v, b, all, dt)
			_fade(v, b, dt)
			_whiten(v, b, dt)
			_steam(v, b, dt)
			_stick(v, b, dt)


static func name_of(o: Item) -> String:
	return "egg_white" if o.kind == "soft_egg" else o.kind if Brew.KINDS.has(o.kind) else String(Larder.SAME.get(o.kind, o.kind))


## its juice, bit by bit until it is done; from then on it falls apart
func _give(o: Item, home: int, all: Morsels, dt: float) -> void:
	var b: Brew = l.brews[home]
	var strong := Larder.boils(b.heat)
	if strong <= 0.0 or o is SoftEgg or o is Curd or o is Egg:              # an egg keeps its own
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
		var juice := Broths.juice(o.kind)
		var ml := minf(1.0 - had, dt / secs * strong * Nature.lets_out(o, done)) * most
		if o is Clump:                                         # a meatball gives what its meat and its onion give
			var of_ := _from((o as Clump).made.mix)
			for k: String in of_:
				_tell(home, o.id, k, ml * float(of_[k]))
		else:
			_tell(home, o.id, juice, ml)
		if Broths.line(juice).white > 0.0:
			_giving[home] = true
		var tan := all.of(o).brown if all else 0.0
		if tan > 0.2:                                          # seared or roasted before it went in
			l.turn(l.kitchen.thing(home), "broth", "glaze", ml * ROASTED * Broths.rich(juice) * smoothstep(0.2, Browning.BROWN, tan))
	elif MUSH.has(food) and done > had:
		_tell(home, o.id, "mush", (minf(done, 2.0) - had) * o.mass * float(MUSH[food]))


## the juices of a mix, the two that count most of it, and their shares
static func _from(mix: Dictionary) -> Dictionary:
	var out := {}
	for k: String in mix:
		if k in ["egg_white", "egg_yolk", "flour", "bread", "salt", "water", "oil", "sesame_oil"]:
			continue
		var j := Broths.juice(k)
		out[j] = float(out.get(j, 0.0)) + float(mix[k])
	var by := out.keys()
	by.sort_custom(func(a: String, b: String) -> bool: return out[a] > out[b])
	var sum := 0.0
	for k: String in by.slice(0, 2):
		sum += float(out[k])
	var best := {}
	for k: String in by.slice(0, 2):
		best[k] = float(out[k]) / maxf(sum, 0.01)
	return best if best else {food = 1.0}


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


## It goes away into the soup bit by bit: a tomato melts by itself, and whatever cooks to pieces wears off at its edges first, sooner where
## somebody stirs. Meat only gets tender. What is gone of it, its shape shows: see Nature.shape()
func _dissolve(o: Item, home: int, all: Morsels, dt: float) -> void:
	if not o is Food or o is SoftEgg or l.brews[home].heat < 70.0:
		return
	var n := Nature.of(o.kind)
	var most := maxf(float(n.melts), 0.45 if n.falls > 0.0 and not n.meat else 0.0)
	var from: float = MELTS if n.melts > 0.0 else n.falls - 0.30
	var m := all.of(o)
	if m.done < from or m.melted >= most:
		return
	var f: Flow = l.flows.get(home)
	var more := minf(most - m.melted, dt / DISSOLVES * smoothstep(from - 0.05, from + 0.6, m.done) * (1.0 + 2.0 * (f.wild if f else 0.0)))
	if not n.clean:
		_tell(home, o.id, "mush", more * o.mass * float(MUSH.get(name_of(o), 50.0)))
	all.tell(o, {melted = m.melted + more})


## A handful of rice or lentils in a pot of soup swims in it from now on. Too much of it lies there as a heap, and so does whatever swam
func _heaps() -> void:
	var g := Grains.at(l.kitchen)
	if g == null:
		return
	for id: int in g.lots.keys():
		var lot: Lot = g.lots[id]
		var it := l.kitchen.thing(id)
		if lot.empty() or it == null or not l.brews.has(id) or it.card.has("pool") or l._taker(it):
			continue
		var b: Brew = l.brews[id]
		var wet := b.liquid()
		if wet < 60.0:
			continue
		if swims(lot, b):
			_take_heap(it, lot.heat, g.grab(it, lot.heap.ml * 2.0, Vector2.ZERO, 1.0))
		elif b.loose:
			_lay_down(it, b, g)


static func swims(lot: Lot, b: Brew) -> bool:
	var kind := lot.kind()
	var share := (lot.heap.ml + b.swim_ml()) / maxf(b.liquid(), 1.0)
	if kind in ["flour", "lump"]:                            # with more of it that is no batter any more but a dough
		return share < 1.7
	if share > (FEW_RICE if kind == "rice" else FEW_CHICKPEAS if kind == "chickpeas" else FEW):
		return false
	return not b.loose.is_empty() or b.heat > 60.0 or b.cloud() > 0.3      # in cold water they only soak, or get washed


func _take_heap(it: Item, heat: float, h: Dictionary) -> void:
	if h.is_empty():
		return
	var what := {}
	var thirst := 0.0
	for k: String in h.parts:
		if Grain.ALL.has(k):
			thirst += float(h.parts[k]) * float(Grain.ALL[k].drinks)
	for k: String in h.parts:
		var much: float = h.parts[k]
		if k.begins_with("~"):
			what[k] = much
		elif Grain.ALL.has(k) and not Grain.ALL[k].has("dye"):
			what["%" + k] = much
			what["%" + k + ".d"] = much * float(h.done)
			what["%" + k + ".w"] = float(h.drunk) * much * float(Grain.ALL[k].drinks) / maxf(thirst, 0.001) if thirst > 0.0 else 0.0
		elif Brew.KINDS.has(k):
			what[k] = much
		elif k == "tomato_paste":
			what.tomato = much
	if h.oil > 0.0:
		what.oil = h.oil
	l.fill(it, what, heat)


func _lay_down(it: Item, b: Brew, g: Grains) -> void:
	var parts := {}
	var drunk := 0.0
	var done := 0.0
	var all := 0.0
	for k in b.swimmers():
		parts[k] = b.grams_of(k)
		drunk += b.water_in(k)
		done += b.grams_of(k) * b.done_of(k)
		all += b.grams_of(k)
	var what := b.loose.duplicate()
	b.add(what, b.heat, -1.0)
	l._send(it.id, Liquids.GONE, what, b.heat)
	g.give(it, Lot.handful(parts, {drunk = drunk, done = done / maxf(all, 0.001), heat = b.heat, loose = 0.3}), Vector2.ZERO, float(Grains.inside(it)[-1][0]))


## Grains drink, get soft, colour the soup and at last fall to pieces and thicken it. Flour does that at once, but only where somebody stirs:
## the rest of it becomes lumps
func _swell(v: Item, b: Brew, dt: float) -> void:
	if b.loose.is_empty():
		return
	var hot := Larder.boils(b.heat)
	var f: Flow = l.flows.get(v.id)
	var wild := f.wild if f else 0.3
	for food in b.swimmers():
		if food in ["cream", "burnt"]:
			continue
		var g := b.grams_of(food)
		var key := "%" + food
		if food == "flour":
			var off := 1.0 - exp(-dt * (WETS + STIRS * clampf(wild, 0.0, 1.0) + 2.0 / maxf(g, 1.0)))      # a pinch of it vanishes by itself
			l.turn(v, key, "flour", g * off)
			l.turn(v, key, "%lump", g * (1.0 - off) * (1.0 - exp(-dt * CLUMPS * maxf(hot, 0.12))))
			continue
		if food == "lump":
			l.turn(v, key, "flour", g * (1.0 - exp(-dt * 0.035 * clampf(wild - 0.15, 0.0, 1.0))))
		var thirst := g * float(Grain.line(food).drinks)
		var line := Larder.line("flour" if food == "lump" else food)
		var secs := maxf(float(line.secs), 5.0)
		var had := b.water_in(food)
		if thirst > 0.0:
			var most := thirst * lerpf(0.25, DRINKS, hot)
			var want := minf(most - had, thirst * dt / secs * (0.15 + 1.1 * hot))
			if want > 0.0:
				want -= l.turn(v, "water", key + ".w", want)
				if want > 0.001:
					l.turn(v, "broth", key + ".w", want)
		if hot <= 0.0:
			continue
		var done := b.done_of(food)
		var more := minf(2.0 - done, dt * hot / (secs * (1.0 if done < 1.0 else float(line.lasts))))
		if thirst > 0.0 and done < 1.0:
			more = minf(more, maxf(b.water_in(food) / thirst + 0.1 - done, 0.0))
		l.turn(v, "", key + ".d", g * more)
		if done < 1.0:
			if Brew.KINDS.has(food):
				l.turn(v, "water", food, g * JUICE * minf(more, 1.0 - done))
		elif done > float(WHOLE.get(food, 1.05)) and not food in ["lump", "egg_white", "egg_yolk"]:
			var gone := g * (1.0 - exp(-dt * hot / BREAKS / float(line.lasts) * 1.5))
			var tasty := minf(gone, gone * (1.0 - float(line.gives)) / Larder.grams_in(food)) if Brew.KINDS.has(food) else 0.0      # most of its taste is in the soup already
			l.turn(v, key, food, tasty)
			l.turn(v, key, "mush", (gone - tasty) * 0.5)
			l.turn(v, key, "water", (gone - tasty) * 0.5)


## Sour or boiled too hard, cream falls into white flakes and thin whey
func _split(v: Item, b: Brew, dt: float) -> void:
	var cream: float = b.parts.get("cream", 0.0)
	var wet := maxf(b.liquid(), 1.0)
	if cream < wet * 0.01 or b.liquid() - cream < wet * 0.1:      # a jug of cream, or a soup without any
		_hard.erase(v.id)
		return
	_hard[v.id] = maxf(0.0, float(_hard.get(v.id, 0.0)) + (dt if l.boils(v) > 0.7 else -dt * 0.5))
	var sour := (float(b.melted.get("~sour", 0.0)) + float(b.parts.get("lemon", 0.0)) * Larder.grams_in("lemon") * float(Larder.line("lemon").tastes.sour) / 100.0) * 100.0 / wet
	var how := smoothstep(SOUR, SOUR * 1.6, sour) * smoothstep(30.0, 65.0, b.heat) + smoothstep(LONG, LONG * 1.3, _hard[v.id])
	if how <= 0.0:
		return
	var left := MILK * (cream + b.grams_of("cream") * 2.0)
	var some := (cream - left) * (1.0 - exp(-dt * minf(how, 1.0) / SPLITS))
	if some > 0.0:
		l.turn(v, "cream", "%cream", some * 0.5)
		l.turn(v, "cream", "water", some * 0.5)


## A raw egg in hot soup sets at once. What was stirred in becomes ribbons; one that nobody touched stays whole, see SoftEgg
func _eggs(v: Item, b: Brew, dt: float) -> void:
	if b.heat < SETS or Clumps.could_set(b):                # so much of it that it sets as one piece, see Clumps
		return
	for k: String in ["egg_white", "egg_yolk"]:
		if b.parts.has(k):
			l.turn(v, k, "%" + k, maxf(float(b.parts[k]) * (1.0 - exp(-dt / RIBBONS)), 0.4))
	var f: Flow = l.flows.get(v.id)
	if f and f.wild > 0.22:
		for id in l.bits.of_things(v.id):
			var e := l.kitchen.thing(id) as SoftEgg
			if e and e.runs():
				l.crumble(e, v, {"%egg_white": Egg.WHITE, "%egg_yolk": Egg.YOLK, "%egg_white.d": Egg.WHITE * e.done, "%egg_yolk.d": Egg.YOLK * e.done})
				return


## What has cooked far too long holds together only as long as nobody stirs. Then it falls in two, and in two again, and what is
## small enough becomes crumbs that swim round and thicken the soup in the end
func _fall_apart(v: Item, b: Brew, all: Morsels, dt: float) -> void:
	_next[v.id] = float(_next.get(v.id, 0.0)) - dt
	var f: Flow = l.flows.get(v.id)
	if all == null or f == null or _next[v.id] > 0.0 or f.wild < 0.18 or b.heat < 40.0:
		return
	var some := l.bits.of_things(v.id)
	for id in some:
		var a := l.kitchen.thing(id) as Animal
		if a:                                                   # its legs come off the bone, the soup has them one by one
			var soft := a.here().filter(func(p: Limb) -> bool: return all.of(p).done >= maxf(float(Larder.line(p.kind).falls), 1.3))
			if soft and l._rng.randf() < 0.3 + f.wild:
				_next[v.id] = 0.8
				l.kitchen.get_node("Cuts").take_off(soft[l._rng.randi() % soft.size()])
				return
			continue
		var o := l.kitchen.thing(id) as Food
		var falls: float = Larder.line(o.kind).falls if o else 0.0
		if falls <= 0.0 or all.of(o).done < falls or l._rng.randf() > 0.35 + f.wild:
			continue
		_next[v.id] = 0.6 / clampf(f.wild * 2.0, 0.6, 2.0)
		if all.grams(o) > LEAST * maxf(1.0, pow(some.size() / MANY, 3.0)) and l.halve(o, v):
			return
		var m := all.of(o)
		var g := all.grams(o)
		var kind: String = "%" + str(Larder.SAME.get(o.kind, o.kind)).trim_prefix("marinated_")
		var what := {kind: g * 0.75, kind + ".d": g * 0.75 * m.done, "mush": g * 0.25 * (1.0 if MUSH.has(o.kind) else 0.4)}
		Flavour.add(what, _melted(m.tastes))
		Flavour.add(what, m.soaked)
		if o.kind.begins_with("cut_"):
			Flavour.add(what, {"~cut": Larder.cut_in(o.kind, g * 0.001) * (1.0 - m.gave)})
		l.crumble(o, v, what)
		return


static func _melted(tastes: Dictionary) -> Dictionary:
	var out := {}
	for t: String in tastes:
		out["~" + t] = tastes[t]
	return out


func _whiten(v: Item, b: Brew, dt: float) -> void:
	var made := b.broth()
	var hard := smoothstep(ROLLS.x, ROLLS.y, l.boils(v))
	if made.is_empty() or made.white <= 0.01 or hard <= 0.0:
		_boiled[v.id] = maxf(0.0, float(_boiled.get(v.id, 0.0)) - dt * 0.5)
		return
	_boiled[v.id] = 0.0 if _giving.has(v.id) else float(_boiled.get(v.id, 0.0)) + dt * hard
	if _boiled[v.id] < AFTER:
		return
	var most := (float(b.parts.get("broth", 0.0)) + float(b.parts.get("glaze", 0.0)) / LEFT) * float(made.white)
	var more := minf(most - float(b.melted.get(Brew.CREAM, 0.0)), most * dt * hard / WHITENS)
	if more > 0.5:
		l.turn(v, "", Brew.CREAM, more)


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
	var wet := 0.0                                           # everything that is mostly water boils down, and leaves behind what was in it
	var gives := 0.0
	for k: String in b.parts:
		if k == "water" or PanStew.LEAVES.has(k):
			wet += float(b.parts[k])
			gives += float(b.parts[k]) * (1.0 - float(PanStew.LEAVES[k][1]) if PanStew.LEAVES.has(k) else 1.0)
	if not steams or hard <= 0.01 or wet < 1.0:
		return
	var h := Hollow.of(v)
	var r := h.at(h.level(b.amount(), 0.0))
	var ml := PI * r * r * STEAM * hard * clampf(b.amount() / (h.room * DEEP), 0.25, 1.0) * dt
	ml = minf(ml, minf(h.room * SHARE * hard * dt, gives * 0.5))
	for k: String in b.parts.keys():
		if k == "water" or PanStew.LEAVES.has(k):
			PanStew.leaves(v, k, ml * float(b.parts[k]) / wet, l)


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
		var black := off * smoothstep(BLACK, BLACK + 0.25, had)
		if black > 0.0:
			_flakes(v, b, black)
	else:
		var fire := l.fire_under(v)
		if fire > 0.15 and b.heat > 80.0 and _still[v.id] >= CALM:
			var risk := smoothstep(STICKS.x, STICKS.y, b.thick()) * smoothstep(BITES.x, BITES.y, fire)
			now = minf(1.0, had + dt * risk / CATCHES)
		if had > BLACK + 0.2 and fire > 0.15 and float(b.parts.get("burnt", 0.0)) < b.amount() * 0.03:      # it can be tasted before anybody scrapes
			_flakes(v, b, dt * 0.004 * had, 0.0)
	if now != had or now > 0.0:
		stuck[v.id] = now
	if absf(now - float(_told.get(v.id, 0.0))) > (0.02 if now > 0.0 else 0.0):
		_told[v.id] = now
		if l.kitchen.linked() and l.multiplayer.get_peers():
			l._hear_stuck.rpc(v.id, now)


func _flakes(v: Item, b: Brew, part: float, big := 0.45) -> void:
	var r: float = Hollow.of(v).wall[0][0]
	var g := part * FLAKES * PI * r * r * 1.3
	l.fill(v, {"burnt": g * (1.0 - big), "%burnt": g * big, "%burnt.d": g * big} if big > 0.0 else {"burnt": g}, b.heat)
