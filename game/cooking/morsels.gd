class_name Morsels
extends Node
## Keeps a Morsel for every piece of food that something has happened to, by its number. The host decides, everybody sees the same.
##
## In a pot this looks after itself. Whoever cooks in another way calls it, on the host only:
##   cook(it, strength, dt, how)      it gets done
##   roast(it, heat, dt, how)         the same over fire, and it browns and dries. For food whose browning is one number
##   tell(it, {brown = .., black = ..})   for food that keeps its own places on the surface
##   soak(it, what)                   it drank this
## and anybody may call season(it, {salt = 2.0}): it finds its way to the host by itself.

const TELL := 0.5                # seconds between two bundles to the friends
const STEP := 0.25               # the pots are looked at this often
const THIN := 25.0               # millilitres: with less than this in it the bottom of a pot is dry
const HOTTEST := 0.86            # iron on a full fire, the same as in the frying pan
const WARMS := 0.055             # a second
const COOLS := 0.012
const DRY_FROM := 1.0            # done over fire it begins to dry
const NEWS := Vector4(0.03, 0.03, 5.0, 1.5)      # so much more done, brown, warm and full is worth telling
const SLOW := Vector4(0.15, 0.10, 20.0, 1.5)     # in a pot everybody works it out alike, that has to be told only now and then

var kitchen: Kitchen
var all := {}                    # number -> Morsel
var now := 0.0                   # seconds since the kitchen opened; not the clock, so that tests can run fast
var dusting := Dusting.new()     # what was strewn on it, to be seen
var crusts := Crusts.new()       # and what sticks to it all round: flour, batter, crumbs
var _crusted := {}               # number -> what of it one has seen last
var _new := {}                   # what the friends have not heard of
var _tell := 0.0
var _step := 0.0
var _shown := {}                 # number -> how done it looks
var _tanned := {}                # and how brown
var _dulled := {}                # the same for what is no Food and has no look of its own for it
var _fitted := {}                # and how wide it was when its soup last heard of it
var _owed := {}                  # number of a pot without soup -> what has run out of the food on its bottom and isn't in it yet
var _iron := {}                  # number of a pot without soup -> how hot its bottom is, 0 to 1
var _stirred := {}               # number of a pot -> when somebody last stirred in it


static func at(k: Kitchen) -> Morsels:
	return k.get_node_or_null("Morsels") as Morsels


func _ready() -> void:
	dusting.name = "Dusting"
	dusting.kitchen = kitchen
	add_child(dusting)
	crusts.name = "Crusts"
	crusts.kitchen = kitchen
	crusts.all = self
	add_child(crusts)
	kitchen.child_entered_tree.connect(_new_piece)
	kitchen.stirred.connect(func(v: Item, _by: Item, turn: float) -> void:
		if absf(turn) > 0.4:
			_stirred[v.id] = now)


## what is known of it. Ask as often as you like, a raw one costs nothing
func of(it: Item) -> Morsel:
	return all.get(it.id, _raw)


var _raw := Morsel.new()         # nobody writes into this one, see _own


func _own(it: Item) -> Morsel:
	if not all.has(it.id):
		all[it.id] = Morsel.new()
	return all[it.id]


## worth telling the friends?
func _look(it: Item, m: Morsel, least := NEWS) -> void:
	var d := (m.known() - m.told).abs()
	if d.x > least.x or d.y > least.y or d.z > least.z or d.w > least.w:
		_new[it.id] = true
	_show(it)


# ---------------------------------------------------------------- what can happen to it

func cook(it: Item, strength: float, dt: float, how: String) -> void:
	if strength > 0.0:
		var m := _own(it)
		m.done = Larder.cook(it.kind, m.done, thickness(it), strength, dt)
		m.how = how
		_ages(it, m, strength, dt)
		_look(it, m)


## it gives away its water, and cheese runs. Who counts that better tells it: tell(it, {gone = .., melted = ..})
func _ages(it: Item, m: Morsel, strength: float, dt: float) -> void:
	m.gone = maxf(m.gone, Nature.drained(it.kind, m.done, m.how))
	if m.melted < 1.0 and Nature.of(it.kind).runs > 0.0:
		m.melted = minf(1.0, m.melted + strength * dt / Nature.runs_in(thickness(it), it.kind))


## over coals, in a pan, beside a fire: hot from outside. `heat` 0 to 1 as in Heat.at, `wet` and `sugar` as in Browning
func roast(it: Item, heat: float, dt: float, how: String, wet := 0.0, sugar := 0.0) -> void:
	if heat <= 0.05:
		return
	cook(it, heat * 1.1, dt, how)
	var m := _own(it)
	m.brown = Browning.brown(m.brown, heat, wet, dt, sugar)
	m.black = maxf(m.black, smoothstep(Browning.DARK, Browning.COAL, m.brown))
	if m.done > DRY_FROM:
		m.dry = minf(1.0, m.dry + heat * dt / 60.0)
	m.set_heat(lerpf(m.heat(now), 20.0 + 75.0 * minf(heat * 1.3, 1.0), 1.0 - exp(-dt / 12.0)), now)
	_look(it, m)


## numbers of your own: done, brown, black, dry, gave, fine, gone, melted, how, mix, heat (degrees)
func tell(it: Item, what: Dictionary) -> void:
	var m := _own(it)
	for k: String in what:
		if k == "heat":
			m.set_heat(what.heat, now)
		else:
			if k in ["fine", "how", "mix", "gave"] and m.get(k) != what[k]:
				_new[it.id] = true
			m.set(k, what[k])
	_look(it, m)


## salt, pepper, lemon: amounts as in Flavour. Anybody may call it
func season(it: Item, tastes: Dictionary) -> void:
	if kitchen.host():
		Flavour.add(_own(it).tastes, tastes)
		_new[it.id] = true
	elif kitchen.linked():
		_please_season.rpc_id(1, it.id, tastes)


@rpc("any_peer", "reliable", "call_remote", 5)
func _please_season(id: int, tastes: Dictionary) -> void:
	var it := kitchen.thing(id)
	if not kitchen.host() or it == null or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	for t: Variant in tastes:
		if not t in Flavour.ALL or not (tastes[t] is float or tastes[t] is int) or not is_finite(tastes[t]) or tastes[t] < 0.0 or tastes[t] > 200.0:
			return
	season(it, tastes)


## Something dry was strewn or rubbed on it: one tastes it, and sees what it is. Anybody may call it
func rub(it: Item, what: String, much: float) -> void:
	if not kitchen.host():
		if kitchen.linked():
			_please_rub.rpc_id(1, it.id, what, much)
		return
	season(it, {salt = much} if what == "salt" else Flavour.of(what, much))
	if what != "salt":
		Flavour.add(_own(it).rubbed, {what: much})


@rpc("any_peer", "reliable", "call_remote", 5)
func _please_rub(id: int, what: String, much: float) -> void:
	var it := kitchen.thing(id)
	if kitchen.host() and it and kitchen.cooks.has(multiplayer.get_remote_sender_id()) and Larder.has(what) and is_finite(much) and much > 0.0 and much < 200.0:
		rub(it, what, much)


## Something dry falls on a piece here: over a few centimetres, so what lies close by gets some of it, too
func strew(on: Food, what: String, much: float, place: Vector3) -> void:
	var near := dusting.around(on, place)
	var all_ := 0.0
	for it: Food in near:
		all_ += near[it]
	for it: Food in near:
		rub(it, what, much * near[it] / all_)
		dusting.put(it, what, much * near[it] / all_)


## how many millilitres it would drink now, lying in something, in so many seconds
func thirst(it: Item, dt: float) -> float:
	var l := Larder.line(it.kind)
	if l.soaks <= 0.0 or not of(it).crust.is_empty():        # fat doesn't get through a crust
		return 0.0
	var most := grams(it) / 100.0 * float(l.soaks)
	var left := most - Brew.amount_of(of(it).soaked)
	return clampf(left, 0.0, most * dt / maxf(4.0, float(l.secs) * 0.8))


func soak(it: Item, what: Dictionary) -> void:
	if not what.is_empty():
		var m := _own(it)
		Flavour.add(m.soaked, what)
		_look(it, m)


# ---------------------------------------------------------------- what others ask

## its own weight, without what it drank
func grams(it: Item) -> float:
	return it.mass * 1000.0 - (it.more if it is Egg or it is Curd else 0.0)      # the milk in a batter weighs something, too, but it counts as what it drank


## how hot the bottom of a pot without soup is, 0 to 1
func iron_of(v: Item) -> float:
	return _iron.get(v.id, 0.0)


func thickness(it: Item) -> float:
	var t: float = it.call("thin") if it.has_method("thin") else 0.03
	return t * (1.0 - 0.7 * of(it).fine)


## the longest side, metres
func size(it: Item) -> float:
	if it is Food:
		var half: Vector3 = it.box()[0]
		return maxf(half.x, maxf(half.y, half.z)) * 2.0
	return it.wide() * 2.0


func bite(it: Item) -> Dictionary:
	var b := of(it).bite(it.kind, grams(it), size(it), now)
	if it.has_method("idea"):                                # what one would call it, see Spoken: a dumpling, a pancake
		b.form = it.idea()
	b.id = it.id                                             # so that nobody counts it twice, see cooking/one_dish.gd
	return b


# ---------------------------------------------------------------- by itself

func _process(_dt: float) -> void:
	Nature.frame()


func _physics_process(dt: float) -> void:
	now += dt
	_step += dt
	if _step >= STEP and _turn == 0:
		_turn = 1
		_took = _step
		_step = 0.0
	if _turn > 0 and Engine.get_process_frames() != _pic:    # one third in each picture: all of it at once is a hitch on a weak phone
		_pic = Engine.get_process_frames()
		_part(_turn, _took)
		_turn = (_turn + 1) % 4
	if not kitchen.host():
		_new.clear()
		return
	_tell += dt
	if _tell >= TELL:
		_tell = 0.0
		_say()


var _turn := 0                                             # which third comes next, 0: none is due
var _took := 0.0                                           # the seconds all three are about
var _pic := -1
var _dry := {}                                             # the pots with a dry bottom, as the first one found them


func _in_pots(dt: float) -> void:
	for n in 3:
		_part(n + 1, dt)


func _part(n: int, dt: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null:
		return
	match n:
		1: _dry = _dry_pots(soups, dt)
		2: Steaming.step(self, soups, dt)
		3: _in_soup(soups, _dry, dt)


func _in_soup(soups: Liquids, dry: Dictionary, dt: float) -> void:
	for it in kitchen.items:
		var body := _body(it)
		if not body.afloat or it is Animal or body.inside == null or not soups.brews.has(body.inside.id) or dry.has(body.inside.id) or body.inside.card.has("pool"):      # a frying pan tells by itself
			continue
		var b: Brew = soups.brews[body.inside.id]
		if it is Catch:                                      # a live fish in a bucket is no food yet
			continue
		var hot := Larder.boils(b.heat) * float(body.inside.card.get("gentle", 1.0))
		if hot <= 0.0 and b.heat < Morsel.AIR + 5.0:
			continue
		var m := _own(it)
		m.done = Larder.cook(it.kind, m.done, thickness(it), hot, dt)
		if m.how in ["", "none", "pot"] or m.how == "steam" and m.done < 0.3 or b.amount() > 300.0:      # fried meat that lies in the sauce of a bowl stays fried
			m.how = "pot"
		m.gave = maxf(m.gave, float(Larder.line(it.kind).gives) * clampf(m.done, 0.0, 1.0))
		_ages(it, m, hot, dt)
		if it is Handful:
			_runs_away(it, body.inside, soups)
		m.set_heat(lerpf(m.heat(now), b.heat, 1.0 - exp(-dt / 6.0)), now)
		_look(it, m, SLOW)


## what lies there: a leg that is still on its chicken lies where that does
static func _body(it: Item) -> Item:
	return it.on_body if it is Food and is_instance_valid(it.on_body) else it


## A pot with nothing in it, or only oil, is a pan with a high rim: what lies on its bottom browns, and burns if nobody stirs.
## As soon as there is soup again it can't. Gives back the numbers of these pots
func _dry_pots(soups: Liquids, dt: float) -> Dictionary:
	var out := {}
	for v in soups._vessels:
		if not is_instance_valid(v) or not soups.brews.has(v.id) or v.kind == "ladle" or v.card.has("pool"):
			continue
		var fire := soups.fire_under(v)
		var was: float = _iron.get(v.id, 0.0)
		if fire <= 0.0 and was <= 0.0:
			continue
		var b: Brew = soups.brews[v.id]
		if b.amount() - b.parts.get("oil", 0.0) - b.parts.get("dihn", 0.0) - b.parts.get("tail_fat", 0.0) > THIN:
			_iron[v.id] = minf(was, 0.30)                    # no hotter than boiling
			continue
		out[v.id] = true
		_iron[v.id] = move_toward(was, fire * HOTTEST, dt * (WARMS if fire * HOTTEST > was else COOLS))
		if not kitchen.host() or _iron[v.id] < 0.2 or kitchen.ask("bakes", v):
			continue
		var oil := smoothstep(2.0, 12.0, b.amount())
		var calm := smoothstep(4.0, 9.0, now - float(_stirred.get(v.id, -99.0)))
		var at := v.global_position
		var far := pow(Hollow.of(v).brim.length() + 0.6, 2.0)
		for it in kitchen.items:
			if it.global_position.distance_squared_to(at) > far:      # nearly all of them
				continue
			var o := _body(it)
			if it.card.get("food", false) and o.holders.is_empty() and (o.afloat and o.inside == v or not o.afloat and (o.inside == null or o.inside == v) and kitchen._lies_in(v, o)):
				var l := Larder.line(it.kind)
				_runs(it, v, _iron[v.id], dt)
				if it is Handful:
					_runs_away(it, v, soups)
				roast(it, _iron[v.id] * (0.62 + 0.09 * calm + 0.03 * oil), dt, "pan", Nature.damp(it.kind, of(it).gone) if Nature.melts(it.kind) > 0.0 else 0.0, 0.25 if l.tastes.get("sweet", 0.0) >= 3.0 else 0.0)
		_pay(v, soups)
	return out


## What runs out of it on the bottom of a hot pot stays in there: fat to fry in, and tomatoes become a sauce. Juice alone is steam at once
func _runs(it: Item, v: Item, iron: float, dt: float) -> void:
	var m := _own(it)
	var n := Nature.of(it.kind)
	if n.renders > 0.0:
		var fat: float = maxf(n.renders * it.mass * 10.0, 0.01)      # millilitres, all of it
		var more := minf(smoothstep(0.15, 1.35, m.done) - m.ran, dt * (0.25 / fat + 0.10))
		if more > 0.0:
			m.ran += more
			_owe(v, "dihn", more * fat)
	if n.melts > 0.0 and m.done > 0.55 and m.melted < 1.0:
		var share := minf(1.0 - m.melted, dt * 0.06 * iron * smoothstep(0.55, 1.3, m.done) * float(n.melts))
		var g := share * it.mass * 1000.0
		m.melted += share / float(n.melts)
		_owe(v, Broths.juice(it.kind), g * Liquids.JUICE / 1000.0)
		_owe(v, "water", g * float(n.wet) / 100.0 * 0.70)


## torn cheese by the handful melts into whatever it lies in
func _runs_away(it: Handful, v: Item, soups: Liquids) -> void:
	var m := of(it)
	it.wear(m.done, m.gone, m.melted)
	if kitchen.host() and it.ran > 0.0:
		_owe(v, it.kind, it.ran)
		_pay(v, soups, 2.5 if m.melted < 1.0 else 0.0)
		if m.melted >= 1.0:
			kitchen.vanish.call_deferred(it, true)
	it.ran = 0.0


func _owe(v: Item, what: String, ml: float) -> void:
	if not _owed.has(v.id):
		_owed[v.id] = {}
	_owed[v.id][what] = float(_owed[v.id].get(what, 0.0)) + ml


## the friends hear of it a few millilitres at a time
func _pay(v: Item, soups: Liquids, least := 2.5) -> void:
	var what: Dictionary = _owed.get(v.id, {})
	if Brew.amount_of(what) > least:
		_owed.erase(v.id)
		soups.fill(v, what, 90.0)


func _show(it: Item) -> void:
	var m := of(it)
	if m.crust or _crusted.has(it.id):
		var now_ := m.crust_look.a * 3.0 + m.crust_set + m.crust_rough + m.crust_wet + (0.0 if it is Food else m.brown * 2.0) + (10.0 if m.crust else 0.0)
		if absf(now_ - float(_crusted.get(it.id, 0.0))) > 0.02:
			_crusted[it.id] = now_
			Crusts.show(it, m)
	if m.brown > 0.0 and m.how in ["pan", "pot", "oven"] and not (it is Limb and m.how == "oven") and it.has_method("set_brown") and absf(m.brown - float(_tanned.get(it.id, 0.0))) > 0.01:
		if not kitchen.parts.any(func(k: Node) -> bool: return k.has_method("in_pan") and k.in_pan(it.id) >= 0):      # the pan paints each side by itself
			_tanned[it.id] = m.brown
			var sides := PackedFloat32Array()
			sides.resize(6)
			sides.fill(m.brown)
			it.call("set_brown", sides)
	var d := m.done
	var seen := d + m.melted + (Nature.soaked(it.kind, m, it.mass) if m.soaked and Nature.of(it.kind).sponge else 0.0)
	if not it is Food and it.skin and not (it.afloat and it.inside and it.inside.card.has("pool")) and absf(seen + m.brown - float(_dulled.get(it.id, 0.0))) > 0.01:
		_dulled[it.id] = seen + m.brown
		if it.has_method("look") and it.get_method_argument_count("look") == 2 and m.how != "":      # a burger's patty, a crumb of falafel. Dough has a look of its own
			var all_round := PackedFloat32Array()
			all_round.resize(6)
			all_round.fill(m.brown)
			it.call("look", d, all_round)
		else:
			Nature.tan(it, m.brown, d if m.how in ["pot", "steam"] else 0.0)
	if absf(seen - float(_shown.get(it.id, 0.0))) < 0.01:
		return
	_shown[it.id] = seen
	if not (it.afloat and it.inside and it.inside.card.has("pool")):      # a frying pan knows it better, and sooner
		Nature.wear(it, m)
		_swims_on(it)
	if it.has_method("set_cooked"):
		it.call("set_cooked", d)


## it got smaller in its soup, so it swims differently
func _swims_on(it: Item) -> void:
	if not it is Food or not it.afloat or it.inside == null:
		return
	var w: Vector3 = (it as Food).worn
	if absf(w.x - float(_fitted.get(it.id, 1.0))) < 0.05:
		return
	_fitted[it.id] = w.x
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		soups.bits.refit(it)


## a cut has gone through something: both halves have been through the same. The kitchen doesn't know the piece's number yet
func _new_piece(n: Node) -> void:
	if not n is Food or n.root == n.id or all.has(n.id):
		return
	var cuts := kitchen.get_node_or_null("Cuts")
	var cut: Array = cuts.last_cut() if cuts else []
	if cut.is_empty() or cut[3] != n.id or not all.has(cut[0]):
		return
	var from: int = cut[0]
	var food := kitchen.thing(from) as Food
	if food == null:
		return
	all[n.id] = (all[from] as Morsel).cut(clampf(n.lump.volume / maxf(food.lump.volume, 1e-9), 0.0, 1.0))
	_new[n.id] = true
	_new[from] = true
	if all[from].crust:
		crusts._has[n.id] = true
	_show(n)


# ---------------------------------------------------------------- playing together

func _say() -> void:
	for id: int in all.keys():
		if kitchen.thing(id) == null:
			all.erase(id)
			_shown.erase(id)
			_tanned.erase(id)
			_fitted.erase(id)
			_dulled.erase(id)
			_crusted.erase(id)
	var out := {}
	for id: int in _new:
		if all.has(id):
			out[id] = all[id].pack(now)
			all[id].told = all[id].known()
	if out and kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear.rpc(out)
	_new.clear()


@rpc("authority", "reliable", "call_remote", 5)
func _hear(what: Dictionary) -> void:
	for id: int in what:
		all[id] = Morsel.from(what[id], now)
		if kitchen.thing(id):                                # the news of a cut may come later than this
			_show(kitchen.thing(id))


func pack() -> Dictionary:
	var out := {}
	for id: int in all:
		if not all[id].fresh():
			out[id] = all[id].pack(now)
	if dusting.on:
		out["dust"] = dusting.pack()
	return out


func unpack(what: Dictionary) -> void:
	all.clear()
	_shown.clear()
	_tanned.clear()
	_iron.clear()
	what = what.duplicate()
	dusting.tidy()
	dusting.unpack(what.get("dust", {}))
	what.erase("dust")
	_hear(what)
	crusts._has.clear()
	for id: int in all:
		if all[id].crust:
			crusts._has[id] = true
	for it in kitchen.items:
		if _crusted.has(it.id) and of(it).crust.is_empty():
			_crusted.erase(it.id)
			Crusts.show(it, of(it))
		if it.has_method("set_cooked") and not all.has(it.id):
			it.call("set_cooked", 0.0)
			if it is Food:
				it.fresh_again()
			if it.has_method("set_brown"):
				it.call("set_brown", PackedFloat32Array([0, 0, 0, 0, 0, 0]))


func tidy() -> void:
	unpack({})
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_say_fresh.rpc()


@rpc("authority", "reliable", "call_remote", 5)
func _say_fresh() -> void:
	unpack({})
