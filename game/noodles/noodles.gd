class_name Noodles
extends Node
## Looks after every bundle of noodles: makes them, and tells friends what the hands did with them.

var kitchen: Kitchen
var _puffs: Array[FlourPuff] = []
var _floured: Array[Floured] = []
var _next := 0
var _steam := Wisps.new()
var _flakes := Shells.new()
var garnish := BowlGreens.new()
var _in_water := {}              # number of a raw egg -> seconds it has been in hot water
var _look_at := 0.0
const STICKS := 38900            # their number, and the bowls' behind it: see Numbers in README.md
var toppings := Toppings.new()


func _ready() -> void:
	for i in 2:
		_puffs.append(FlourPuff.new())
		add_child(_puffs[-1])
	for i in 2:
		_floured.append(Floured.new())
		add_child(_floured[-1])
	kitchen.make("noodle_sticks", STICKS, Places.on_counter("sticks", 0.009))
	for i in 2:
		kitchen.make("noodle_bowl", STICKS + 1 + i, Places.on_counter("noodle_bowl_%d" % (i + 1), 0.002))
	toppings.name = "Toppings"
	toppings.kitchen = kitchen
	toppings.noodles = self
	add_child(toppings)
	add_child(_steam)
	_flakes.kitchen = kitchen
	add_child(_flakes)
	garnish.kitchen = kitchen
	garnish.noodles = self
	add_child(garnish)
	kitchen.left.connect(_out_of_pan)
	kitchen.make("scallions", STICKS + 3, Places.on_counter("scallions", 0.002))


func _process(dt: float) -> void:
	var hot := []
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	for it: NoodleBundle in kitchen.every(NoodleBundle):     # what comes out of hot water steams
		if not it.on:
			continue
		if it._how == "in" and it.out > 14.0 and soups and toppings.takes(kitchen.thing(it.on)) and soups.brews.has(it.on):      # hot broth over them
			var warm := smoothstep(50.0, 88.0, soups.brews[it.on].heat) * smoothstep(40.0, 160.0, soups.brews[it.on].amount())
			if warm > 0.0:
				hot.append([it.global_position + Vector3.UP * 0.05, 0.105, 1.1 * warm])
			continue
		if it.out > 14.0:
			continue
		if it._how == "sticks":
			hot.append([it.global_position + Vector3.DOWN * 0.03, 0.105, 1.7 * (1.0 - it.out / 14.0)])
			hot.append([it.global_position + Vector3.DOWN * 0.15, 0.105, 1.2 * (1.0 - it.out / 14.0)])
		elif it._how == "in" and toppings.takes(kitchen.thing(it.on)):
			hot.append([it.global_position + Vector3.UP * 0.05, 0.105, 1.1 * (1.0 - it.out / 14.0)])
	garnish.catch_up()
	_steam.visible = not hot.is_empty()
	if hot:
		_steam.frame(hot, dt)


# ---------------------------------------------------------------- eggs

const SETS := 9.0                # seconds in boiling water until the white of a raw egg is set
const OFTEN := 0.25

## The host watches the eggs in every pot: a raw one becomes a boiled one, and that goes on cooking in its shell
func _physics_process(dt: float) -> void:
	_look_at += dt
	if _look_at < OFTEN:
		return
	var step := _look_at
	_look_at = 0.0
	for b: NoodleBundle in kitchen.every(NoodleBundle):      # thrown in from afar: they lie in there like those somebody lowered
		if b.on == 0 and b.mine() and b.puller == 0 and b.holders.is_empty() and (not b.inside or b.afloat and not b.inside.card.has("pool")) and not b.shelved and b.linear_velocity.length() < 0.6:      # the soup may have caught them first
			for v in kitchen.items:
				if v != b and v.is_vessel() and v.round_part() > 0.055 and v.card.solid[0].has("wall") and kitchen._lies_in(v, b):
					say("into", [b.id, v.id])
					break
	if not kitchen.host():
		return
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var all := Morsels.at(kitchen)
	if soups == null or all == null:
		return
	_milk(soups, step)
	for it in kitchen.items.duplicate():
		var raw: bool = it.kind == "egg"
		if not raw and not (it is BoiledEgg and it.shell > 0.0) or it.shelved or it.holders:
			continue
		var hot := _heat_round(soups, it)
		if hot <= 0.0:
			continue
		if not raw:
			all.cook(it, hot, step, "pot")
			continue
		if it.get("cracked"):
			continue
		_in_water[it.id] = float(_in_water.get(it.id, 0.0)) + step * hot
		if _in_water[it.id] > SETS:
			_in_water.erase(it.id)
			var at_: Transform3D = it.global_transform
			kitchen.vanish(it)
			var id := kitchen.new_id()
			say("egg", [id, at_])
			all.tell(kitchen.thing(id), {done = BoiledEgg.WHITE_SET, how = "pot", mix = {egg_white = 60.0, egg_yolk = 33.0}, heat = 90.0})


const MILKY := 0.30              # millilitres that a gram of noodles gives to the water until it is done
var _gave := {}                  # number of a bundle -> millilitres so far

## what washes off the noodles makes their water milky
func _milk(soups: Liquids, step: float) -> void:
	for b in kitchen.items:
		if not b is NoodleBundle or not b.on or b.out < 14.0 and b._how == "sticks" or not Brew.KINDS.has("starch"):
			continue
		var v := kitchen.thing(b.on)
		if v == null or not soups.brews.has(v.id) or v.round_part() <= Toppings.WIDEST:
			continue
		var most: float = b.grams * MILKY * minf(b.cooked, 1.6)
		var more := minf(most - float(_gave.get(b.id, 0.0)), 6.0 * step)
		if more > 0.5:
			_gave[b.id] = float(_gave.get(b.id, 0.0)) + more
			soups.turn(v, "water", "starch", more)


## 0..1: how strongly the soup cooks what lies in it here
func _heat_round(soups: Liquids, it: Item) -> float:
	if it.afloat and it.inside:
		return Larder.boils(soups.brews[it.inside.id].heat) if soups.brews.has(it.inside.id) else 0.0
	for v in kitchen.items:
		if soups.brews.has(v.id) and v != it and v.is_vessel() and soups.wet(v) and kitchen._lies_in(v, it):
			return Larder.boils(soups.brews[v.id].heat)
	return 0.0


# ---------------------------------------------------------------- flour

## noodles hit the table: a slap, and flour flies
func slap(place: Vector3, hard: float, flour: float, across := Vector3.RIGHT) -> void:
	Sfx.play("flop", place, clampf(0.35 + hard * 0.3, 0.3, 1.0), 1.15)
	Sfx.play("slap", place, clampf(hard * 0.25, 0.1, 0.6), 1.2)
	Sfx.buzz(int(8 + hard * 10.0))
	if flour > 0.05:
		_puffs[_next].puff(place, minf(1.0, 0.35 + hard * 0.35) * smoothstep(0.0, 0.5, flour))
		_next = (_next + 1) % _puffs.size()
		strew(place, across, 0.12)


## there is flour on the table here
func strew(place: Vector3, across: Vector3, much: float) -> void:
	place.y = kitchen.top_at(Vector2(place.x, place.z))
	var best := _floured[0]
	for f in _floured:
		if f.here(place):
			best = f
			break
		if f.idle() > best.idle():
			best = f
	best.strew(place, across, much)


static func at(k: Kitchen) -> Noodles:
	return k.get_node_or_null("Noodles") as Noodles


## New noodles on the table, for everybody. what: {count, length_m, thick_m, wide_m, grams, salt, flour}, all optional.
## Cut noodles are the same thing as pulled ones, only wider than thick
static func make(k: Kitchen, place: Transform3D, what := {}) -> NoodleBundle:
	var n := at(k)
	var id := k.new_id()
	var thick: float = what.get("thick_m", 0.0025)
	var wide: float = maxf(what.get("wide_m", thick), thick)
	var long: float = what.get("length_m", 1.0)
	var grams: float = what.get("grams", 0.0)
	var count: int = what.get("count", 0)
	if count == 0:
		count = maxi(1, roundi((grams if grams > 0.0 else 150.0) / 1.15e6 / (thick * wide * long)))
	if grams == 0.0:
		grams = count * thick * wide * long * 1.15e6
	var with := [count, long, grams, float(what.get("salt", 0.0)), float(what.get("flour", 0.3)), wide / thick, 0.0, 0.0, 0, 0, NoodleBundle.HELD]
	n.say("make", [id, place, with])
	return k.thing(id)


# ---------------------------------------------------------------- the same for everybody

## what the hands do, here and at every friend's table
##   make   [number, place, what is packed in bundle.gd]
##   pull   [number, dough's number, the same]          a cook has it between both hands, the dough is gone
##   again  [number]                                    or a bundle that was pulled before
##   up     [number, how long]                          the rope is lifted off the table, an end in each hand
##   give   [number]                                    both ends are in the left hand, the right one goes for the loop
##   fold   [number, how many, how long]                and has it
##   hold   [number, how many, how long]                back in one hand
##   into   [number, what it goes into]
##   lift   [number, number of what comes out, the sticks, grams]
##   lay    [number, place]                             it lies there by itself
##   egg    [number, place]                             a raw egg has set in hot water: this one comes instead of it
##   peel   [number, 0..1]                              so much of its shell is off
##   strewn [the bowl, what, grams, x, z, seed]         spring onions and the like lie on it now, see garnish.gd
##   sip    [the bowl, 0..1]                           somebody has eaten of it, so much of what was in it is still there
##   top    [number of any food, the bowl, place in it]  it lies on the noodles now, see toppings.gd
func say(what: String, with: Array) -> void:
	_do(what, with, kitchen.me())
	if kitchen.linked() and multiplayer.get_peers():
		_hear.rpc(what, with)


const NEEDS := {make = 3, pull = 3, again = 1, up = 2, give = 1, fold = 3, hold = 3, into = 2, lift = 4, lay = 2, top = 3, egg = 2, peel = 2, strewn = 6, sip = 2}


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(what: String, with: Array) -> void:
	if with.size() == NEEDS.get(what, -1) and with[0] is int:
		_do(what, with, multiplayer.get_remote_sender_id())


func bundle(id: int) -> NoodleBundle:
	return kitchen.thing(id) as NoodleBundle


func _do(what: String, w: Array, who: int) -> void:
	if what == "strewn":
		var v := kitchen.thing(w[0])
		if v and w[1] is String and BowlGreens.shows(w[1]) and w[2] is float and w[3] is float and w[4] is float and w[5] is int and in_it(v):
			garnish.add(v, w[1], clampf(w[2], 0.0, 20.0), Vector2(w[3], w[4]), w[5])
		return
	if what == "sip":
		if who == 1 and kitchen.thing(w[0]) and w[1] is float:
			_less(kitchen.thing(w[0]), clampf(w[1], 0.0, 1.0))
		return
	if what in ["egg", "peel"]:
		_egg(what, w, who)
		return
	var b := bundle(w[0])
	match what:
		"make", "pull":
			if b or not w[2] is Array:
				return
			var at_ := Transform3D()
			if what == "make":
				at_ = w[1]
			elif kitchen.thing(w[1]):
				at_ = kitchen.thing(w[1]).global_transform
				kitchen.remove_item(w[1])
			b = kitchen.make("noodles", w[0], at_)
			b.set_boss(who)
			b.unpack(var_to_bytes(w[2]))
			b.puller = who if what == "pull" else 0
			b.settle()
		"again":
			if b and b.puller == 0 and b.on == 0:
				_let_go(b)
				b.set_boss(who)
				b.puller = who
				b.stage = NoodleBundle.HELD
				b.settle()
		"up":
			if b and b.puller == who:
				b.long = clampf(w[1], 0.1, 2.0)
				b.stage = NoodleBundle.HELD
				b._t = 0.0
		"give":
			if b and b.puller == who:
				b.stage = NoodleBundle.GIVEN
				b._t = 0.0
		"fold":
			if b and b.puller == who:
				b.folded()
				b.count = clampi(w[1], 1, 2048)
				b.long = clampf(w[2], 0.1, 2.0)
		"hold":
			if b and b.puller == who:
				b.count = clampi(w[1], 1, 2048)
				b.long = clampf(w[2], 0.1, 2.0)
				b.puller = 0
				b.settle()
		"into":
			var v := kitchen.thing(w[1])
			if b and v and v.card.solid[0].has("wall"):
				if Frying.fries(v):
					_to_fry(b, v, who)
				else:
					_into(b, v)
		"lift":
			var s := kitchen.thing(w[2])
			if b and s is NoodleSticks and b.on and w[3] is float:
				_lift(b, w[1], s, clampf(w[3], 1.0, 2000.0), who)
		"lay":
			if b and w[1] is Transform3D and b.on:
				b.on = 0
				b.inside = null
				b.global_transform = w[1]
				b.set_boss(who)
				b.settle()
				b.reset_physics_interpolation()
		"top":
			var bowl := kitchen.thing(w[1])
			var it := kitchen.thing(w[0])
			if it and bowl and w[2] is Transform3D and (w[2] as Transform3D).is_finite() and toppings.takes(bowl) and toppings.fits(bowl, it):
				toppings.lay(it, bowl, w[2])


func _egg(what: String, w: Array, who: int) -> void:
	if what == "egg":
		if kitchen.thing(w[0]) == null and w[1] is Transform3D and who == 1:
			var e: BoiledEgg = kitchen.make("boiled_egg", w[0], w[1])
			e.shell = 1.0
			e.set_boss(1)
			e.set_cooked(BoiledEgg.WHITE_SET)
		return
	var e := kitchen.thing(w[0]) as BoiledEgg
	if e == null or not w[1] is float:
		return
	var off := clampf(e.shell - 1.0 + w[1], 0.0, 1.0)
	e.shell = 1.0 - w[1]
	var at_ := e.drawn().origin
	_flakes.off(at_, Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4)), clampi(int(off * 34.0), 2, 8))
	Sfx.play("clay", at_, 0.10 + 0.4 * off, randf_range(2.0, 2.5))


func _let_go(b: NoodleBundle) -> void:
	for h in b.holders.duplicate():
		kitchen._unhold(h.cook.peer, h.number)


## it slides into a pot or a bowl. What is in there already gets more
func _into(b: NoodleBundle, v: Item) -> void:
	_let_go(b)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and b.on == 0 and b.afloat:                     # it swam there like a potato until now
		soups.bits.let_go(b.id)
	var old := in_it(v)
	splash(v, clampf(b.grams / 400.0, 0.25, 1.0) * (0.6 if b.wet > 0.0 else 1.0))
	if old and old != b:
		var share := b.grams / (b.grams + old.grams)
		old.cooked = lerpf(old.cooked, b.cooked, share)
		old.long = lerpf(old.long, b.long, share)
		old.count += b.count
		old.grams += b.grams
		old.salt += b.salt
		var by := old.strands.global_transform.affine_inverse() * b.strands.global_transform
		for g in old.strands.live:
			if (g + 0.5) / old.strands.live < share:
				for i in Strands.N:
					old.strands.p[g * Strands.N + i] = by * b.strands.p[(g % b.strands.live) * Strands.N + i]
		old._t = 0.0
		kitchen.remove_item(b.id)
		return
	b.on = v.id
	b.inside = v
	b.settle()


## onto hot iron: there they are a piece like any other, one can toss them
func _to_fry(b: NoodleBundle, pan: Item, who: int) -> void:
	_let_go(b)
	b.on = 0
	b.inside = null
	b.global_transform = pan.drawn() * Transform3D(Basis(), Vector3(0, 0.02, 0))
	b.set_boss(who)
	b.settle()
	b.reset_physics_interpolation()
	if b.mine():
		b.fly(Vector3.DOWN * 0.2, Vector3.ZERO)


## tipped out of the pan over a bowl
func _out_of_pan(o: Item, _pan: Item, into_: Item) -> void:
	if o is NoodleBundle and into_ and o.mine() and into_.card.solid[0].has("wall") and not Frying.fries(into_):
		say("into", [o.id, into_.id])


func _lift(b: NoodleBundle, id: int, s: Item, grams: float, who: int) -> void:
	if grams > b.grams * 0.7 or b.count < 2:                 # that is all there is
		b.on = s.id
		b.inside = null
		b.set_boss(who)
		b.settle()
		return
	var share := grams / b.grams
	var n: NoodleBundle = kitchen.make(b.kind, id, b.global_transform)
	var some := maxi(1, roundi(b.count * share))
	n.set_boss(who)
	n.unpack(var_to_bytes([some, b.long, grams, b.salt * share, 0.0, b.wide_, b.cooked, b.wet, 0, s.id, NoodleBundle.HELD]))
	n.strands.live = b.strands.live
	n.strands.p = b.strands.p.duplicate()
	n.strands.global_transform = b.strands.global_transform
	n._how = "in"
	b.count = maxi(1, b.count - some)
	b.grams -= grams
	b.salt *= 1.0 - share


## the noodles in this vessel, or null
func in_it(v: Item) -> NoodleBundle:
	for it: NoodleBundle in kitchen.every(NoodleBundle):
		if it.on == v.id and it.on != 0:
			return it
	return null


func splash(v: Item, strong: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null or not soups.wet(v) or not soups.tops.has(v.id):
		Sfx.play("flop", v.global_position + Vector3.UP * 0.03, 0.3 * strong, 1.3)
		return
	var top: Surface = soups.tops[v.id]
	for i in 3:
		var p := Vector2.from_angle(randf() * TAU) * randf() * 0.5
		var at_ := Vector3(top.global_position.x + p.x * top.wide, top.high, top.global_position.z + p.y * top.wide)
		top.ring(p, 0.05 + 0.08 * strong)
		soups.drops.splash(at_, soups._looks(v), 0.35 * strong, 0.03)
	Sfx.play("plop", top.global_position, 0.3 + 0.6 * strong, 0.8)


## Broth stands higher with noodles in it: how many millilitres they take up, and how high they reach
func displaces(v: Item) -> Vector2:
	var b := in_it(v)
	if b == null:
		return Vector2.ZERO
	var h := Hollow.of(v)
	return Vector2(b.room() * 0.9, h.level(minf(b.room() / 0.5, h.room), 0.0)) if h else Vector2.ZERO


## somebody strews something over noodles, see strew/strew.gd. Salt and the like melt, and go their usual way
func strewn(on: Item, what: String, grams: float, place: Vector3) -> bool:
	var v := on.inside if on.afloat and on.inside else on
	if not BowlGreens.shows(what) or not toppings.takes(v):
		return false
	if grams > 0.0:
		var p := v.global_transform.affine_inverse() * place
		say("strewn", [v.id, what, grams, p.x, p.z, randi() % 1000000])
	return true


## garnish.gd draws them where they lie, so the falling ones needn't stay
func keeps(on: Item, what: String) -> bool:
	return BowlGreens.shows(what) and toppings.takes(on.inside if on.afloat and on.inside else on)


# ---------------------------------------------------------------- for whoever judges it, see cooking/dish.gd

func eats(thing: Item) -> Dictionary:
	var b := thing as NoodleBundle if thing is NoodleBundle else in_it(thing)
	if b == null:
		return {}
	var all := Morsels.at(kitchen)
	var own := all.bite(b)
	own.tastes = (own.tastes as Dictionary).duplicate()
	own.tastes.salt = float(own.tastes.get("salt", 0.0)) + b.salt
	var bites := [own]
	var out := {what = "noodles", how = "pan" if own.get("how", "") == "pan" else "pot", bites = bites, chewy = smoothstep(0.55, 0.85, b.cooked) * (1.0 - smoothstep(1.05, 1.5, b.cooked)), pulled = b.count > 1 and b.wide_ < 1.5}
	if b == thing or thing.round_part() > Toppings.WIDEST and not Plates.is_one(thing):      # in a pot: what else is in there the soup says itself
		return out
	for o in toppings.on(thing):
		bites.append(all.bite(o))
	bites.append_array(garnish.bites(thing, all.now))
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		for id in soups.bits.of_things(thing.id):
			if kitchen.thing(id):
				bites.append(all.bite(kitchen.thing(id)))
		if soups.brews.has(thing.id) and not soups.brews[thing.id].empty():
			out.brew = soups.brews[thing.id]
	return out


const REST := 0.04               # nobody fishes for the last bit
var _gone := {}                  # number of a bowl -> how much of it is eaten, 0 to 1. Only for the host

## a traveler has drunk so much of a full bowl, see liquid/liquids.gd: noodles and what lies on them go the same way. Only the host is asked
func drunk(v: Item, part: float) -> void:
	if in_it(v) == null:
		_gone.erase(v.id)
	elif Ware.eaten(v) == 0.0:                               # with its fingers: eaten_from() has done it
		var was: float = _gone.get(v.id, 0.0)
		_gone[v.id] = was + part
		say("sip", [v.id, maxf(0.0, 1.0 - was - part) / maxf(1.0 - was, 0.001) if was + part < 1.0 - REST else 0.0])


## nothing wet is in the bowl, and it is eaten with the fingers: see travelers/ware.gd. On every device
func eaten_from(v: Item, share: float) -> void:
	var b := in_it(v)
	if b and share > 0.0:
		_less(v, maxf(0.0, 1.0 - share) / maxf(1.0 - b.eaten, 0.001) if share < 1.0 - REST else 0.0)
		b.eaten = share


## so much of what is in this bowl stays: noodles, herbs, and of the things on top the lowest ones
func _less(v: Item, keep: float) -> void:
	var b := in_it(v)
	if b == null:
		return
	garnish.less(v, keep)
	b.count = maxi(1, roundi(b.count * keep))
	b.grams = maxf(1.0, b.grams * keep)
	b.salt *= keep
	b.strands.visible = keep > 0.0
	if not kitchen.host():
		return
	var tops := toppings.on(v)
	tops.sort_custom(func(p: Item, q: Item) -> bool: return toppings.laid[p.id].at.origin.y < toppings.laid[q.id].at.origin.y)
	for o: Item in tops.slice(roundi(tops.size() * keep)):
		kitchen.vanish(o)
	if keep == 0.0:
		_gone.erase(v.id)
		kitchen.vanish(b)


## everything starts afresh. What lay on the noodles is loose then, and the pantry clears it away
func tidy() -> void:
	_gave.clear()
	_gone.clear()
	_in_water.clear()
	for b in kitchen.items.duplicate():
		if b is NoodleBundle:
			kitchen.vanish(b)


func pack() -> Dictionary:
	return {tops = toppings.pack(), strewn = garnish.pack()}


func unpack(w: Dictionary) -> void:
	toppings.unpack(w.get("tops", []))
	garnish.unpack(w.get("strewn", {}))
