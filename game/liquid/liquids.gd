class_name Liquids
extends Node3D
## All soup, water, cream and what else flows: what is in which vessel, how it moves, pours, splashes, boils and mixes.
##
## Who moves a vessel decides what runs out of it, and tells the others how much of what went where. Everybody works out
## the picture alone (the swirl from the ladle they see, the stream from the tip they see), so little has to travel.
## The host looks after the heat and what the food gives away, and now and then says how much is really in everything.

const START := {pot = [{water = 6400.0}, 86.0], pot_2 = [{water = 6400.0}, 86.0],      # every meal on the cart starts fresh (Hassan). The coals have been warming both
	cauldron = [{}, 20.0],       # the cooks' own over their fire is empty: they make in it what they like. In the travelers' one, before the cart, is soup for everybody (Hassan)
	cauldron_2 = [{"broth": 17000.0, "~salt": 136.0, "#carrot": 40, "#potato": 44, "#meat": 38, "#green": 32}, 97.0], jug = [{cream = 3060.0}, 18.0], jug_2 = [{water = 3060.0}, 14.0]}
const LOOK := {pot = Vector3(0.23, 0.085, 0.035), cauldron = Vector3(0.055, 0.045, 0.04), bowl = Vector3(0.16, 0.10, 0.06), jug = Vector3(0.045, 0.095, 0.060), ladle = Vector3(0.10, 0.06, 0.03), bucket = Vector3(0.25, 0.115, 0.048)}
const MOST := {ladle = 230.0, bowl = 300.0, jug = 330.0, pot = 900.0, cauldron = 1200.0, bucket = 1100.0}      # millilitres a second
const BUCKET := 39804            # the number of the water bucket, the same for everybody; nobody else gives it away
const TELL := 0.1
const NAP := 0.25
const JUICE := 260.0             # millilitres of colour in a kilo of food
const RICH := 25.0               # so much water becomes golden broth with every millilitre of that
const POOL := -3                 # where water comes from: the stream behind the cart
const HAND := -4                 # where a real piece of food comes from: somebody threw it in
const GONE := -2                 # eaten, or washed away
const COLD := 11.0
const HURRY := 3.4               # so many times faster it runs out where somebody only wants to be rid of it
const REFILL := 700.0            # millilitres a second that come into a jug nobody uses
const WAVE := 0.15               # seconds a wave takes to go over the rim
const SIMMERS := 0.4             # with this much fire under it a pot just gets to boiling. Less only keeps it warm
const BURNS := Vector2(0.45, 0.9)        # what sits on the bottom begins to smoke, and smokes a lot
const WET := 30.0                # less than this in a vessel is not worth swimming in

var kitchen: Kitchen
var brews := {}                  # id -> Brew
var tops := {}                   # id -> Surface
var flows := {}                  # id -> Flow
var streams := {}                # id -> Stream
var drops := Drops.new()
var steam := Wisps.new()
var slop := Slop.new()
var stew := Stew.new(self)
var fritters := Fritters.new(self)
var iron := HotIron.new(self)
var bits := Bits.new()
var embers: Embers
var sounds := LiquidSounds.new()
var _vessels: Array[Item] = []
var _known := -1                     # Kitchen.comings
var _fires := []                 # whatever else warms a pot: it has heat_under(vessel) -> 0..1. Open coals may also have high(place): how high they lie on the table,
# and wetted(place, millilitres): true if that fell onto them
var _solids := []                # whatever stands in a pot like stones: it has displaces(vessel) -> Vector2(millilitres, how high it reaches above the pot's zero)
var _bubbles := {}               # id -> Bubbles
var _rate := {}                  # id -> [millilitres a second now, seconds until it is old news]
var _falling := []               # [seconds left, to, parts, heat]
var _out := {}                   # "from to" -> [parts, heat]
var _went := {}                  # real piece -> [from, to, heat]: only the whole way of each, pot to ladle to table is pot to table
var _said := 0                   # my bundles so far
var _unheard := []               # and those the host may not have counted yet: [number, from, to, parts, heat]
var _heard := {}                 # friend -> the last of their bundles that arrived here
var _tell := 0.0
var _whole := 0.0
var _changed := false
var _puffs := []                 # [place, wide, strength, seconds left], see puff
var _dipped := {}                # ladle id -> vessel id
var _spoon := {}                 # ladle id -> [last place, speed]
var _calm := {}                  # ladle id -> seconds in which it doesn't run over yet: it is still turning upright
var _loose := {}                 # vessel id -> pieces that are due to go over the lip
var _drip := {}                  # id -> seconds it still drips
var _swims := {}                 # real piece of food -> the vessel it swims in, or GONE. The same for everybody, see _go
var _bobs := {}                  # what is no food (a knife, a ball of dough): item id -> vessel id. The physics keeps moving it
var _given := {}                 # item id -> how much of its juice it gave away, 0..1
var _give := 0.0
var _under := {}                 # vessel id -> how deep its lip is under the pool's water, metres
var _runs_off := {}              # vessel id -> seconds in which it still runs off its outside
var _in_pot := {}                # vessel id -> the pot it is being dipped into
var _wet_with := {}              # and what: its colour
var _gush := {}                  # vessel id -> seconds in which it is only being emptied, see hurry
var _tapped := 0.0                # seconds since somebody looked whether a jug wants filling up
var _tapping := false
var _naps := {}                  # vessel id -> [seconds, and what it was like when it was laid to rest], see _rests_there
var _over := {}                  # vessel id -> [seconds left, millilitres a second, where to, speed]: a wave on its way over the rim
var _over_there := {}            # vessel id -> where the last one went over: there it drips
var _slopped := {}               # way -> the direction: what went there in this bundle went over the rim of a vessel that stands upright
var _hissed := 0.0
var really := {}                 # vessel id -> Brew: what is in there while the title shows a soup of its own. This is what gets saved
var _smoke := []                 # like steam, but from what burns
var _whose := {}                 # vessel id -> which one it is, get_instance_id()
var crusts := {}                 # vessel id -> Crust: what dried on its wall and burned on its bottom
var _rolls := {}                 # vessel id -> how hard the fire makes it boil, 0..1: it dies down quickly when the pot is taken off
var _turned := {}                # [vessel, from, to] -> millilitres that became something else, the others don't know yet
var _quiet := {}                 # way -> true: what went there in this bundle did not fall, it was dipped out
var _stood := {}                 # jug id -> seconds it has been standing on the table by itself
var _own := {}                   # jug id -> what belongs into it: {cream = 3060}
var _lost := {}                  # number of a piece that is nowhere -> how often it was looked for
var _ringed := 0.0
var _owed := {}                  # vessel id -> seconds since its picture was worked out
var _eye: Camera3D               # who looks, null: nobody knows, so everything is worked out all the time
var _sees := Vector2.ONE         # how wide
var _open := []                  # where something can fall into: [x, z, radius squared, item]
var _open_at := -1
var _rng := RandomNumberGenerator.new()


## the fires under the pots can be moved, see moves/on_cart.gd
func counter_pieces() -> Dictionary:
	var out := {}
	for i in embers.beds.size():
		if embers.beds[i].visible:
			out[["pot", "pot_2"][i]] = {at = embers.beds[i].transform, round = Embers.WIDE, high = Embers.TALL, body = embers.beds[i].get_node("Body")}
	return out


## a splash on it would hang in the air
func station_lifted(station: String) -> void:
	drops.wiped(func(p: Vector3) -> bool: return p.y > 0.2 and Moves.at(kitchen)._on_it(station, p))


func counter_piece_at(piece: String, to: Transform3D) -> void:
	embers.stands(["pot", "pot_2"].find(piece), to)


func _ready() -> void:
	embers = Embers.new()
	add_child(embers)
	add_child(drops)
	add_child(steam)
	bits.liquids = self
	add_child(bits)
	add_child(sounds)
	drops.into = func(p: Vector3) -> Dictionary: return under(p, null)
	drops.hit = _drop_in
	var b := Bucket.new()
	b.setup("bucket", BUCKET, _bucket_place(), kitchen)
	kitchen.add_item(b)
	kitchen.child_entered_tree.connect(_new_piece)
	kitchen.went.connect(_vessel_gone)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look_round()
	_fill()


## What never runs out here, because it stands in a jug that is full again by itself: cream, oil, sauces ... See can() in evening/evening.gd.
## On a journey, where it does run out: what there is still enough of
func stocked() -> Array:
	var out := {}
	for id: int in _own:
		if kitchen.thing(id) and (not Stock.runs_out(kitchen.thing(id)) or Brew.amount_of(own_in(id)) > Brew.amount_of(_own[id]) * Stock.ENOUGH):
			for k: String in _own[id]:
				if not k.begins_with("~") and k != "water":
					out[k] = true
	return out.keys()


## what is left in it of what belongs into it: {oil = 120.0}
func own_in(id: int) -> Dictionary:
	var out := {}
	for k: String in _own.get(id, {}):
		out[k] = float(brews[id].parts.get(k, 0.0)) if brews.has(id) else 0.0
	return out


## it waits beside the place where you dip it
func _bucket_place() -> Transform3D:
	var p: Vector2 = Places.ground("trough").at + Vector2(0.95, 0.10)
	return Transform3D(Basis(Vector3.UP, 0.5), Vector3(p.x, Clearing.high(p) + 0.004, p.y))


## a station has gone, and with it perhaps a fire: nobody may ask that one any more, see Kitchen.drop_part()
func look_again() -> void:
	_known = -1
	_look_round()


## At once, not only with the next look round: between the two somebody asks every vessel, and this one is no more by then.
## A new list, because somebody may be going through the old one right now
func _vessel_gone(id: int) -> void:
	_vessels = _vessels.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.id != id)


## new things on the table?
func _look_round() -> void:
	if _known == kitchen.comings:
		return
	_known = kitchen.comings
	_fires = kitchen.get_children().filter(func(n: Node) -> bool: return n.has_method("heat_under"))
	_solids = kitchen.get_children().filter(func(n: Node) -> bool: return n.has_method("displaces"))
	_vessels.clear()
	for it in kitchen.items:
		if Hollow.of(it):
			_vessels.append(it)
			if it.kind == "pot" and not it.skin.has_meta("tinned"):
				it.skin.set_meta("tinned", true)
				it.skin.material_override = _tin()
			if _whose.get(it.id, it.get_instance_id()) != it.get_instance_id():
				_other_one(it.id)
			_whose[it.id] = it.get_instance_id()
			if not brews.has(it.id):
				var s := _at_first(it)
				brews[it.id] = Brew.new({} if Stock.empty.has(it.id) else s[0], s[1])
				if it.kind == "jug" or it.card.has("refills"):
					_own[it.id] = s[0]
	for id: int in brews.keys():
		if kitchen.thing(id) == null:
			_forget(id)


static var _tinned: ShaderMaterial

## the inside of a copper pot
static func _tin() -> ShaderMaterial:
	if _tinned == null:
		_tinned = ShaderMaterial.new()
		_tinned.shader = preload("res://liquid/tinned.gdshader")
		_tinned.set_shader_parameter("paint", load(Cards.KIT_PAINT))
		_tinned.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	return _tinned


## Its vessel went and came again with the same number between two pictures, when a kitchen is built anew: what one sees of its soup
## belonged to the old one, and went with it
func _other_one(id: int) -> void:
	for m: Dictionary in [tops, flows, streams, _bubbles, crusts]:
		if m.has(id) and is_instance_valid(m[id]):
			m[id].queue_free()
		m.erase(id)
	_naps.erase(id)
	bits._were.erase(id)


## this vessel is gone, and its soup with it
func _forget(id: int) -> void:
	for food: int in _swims.keys():
		if _swims[food] == id:
			_free(food)
	bits.leave(id)
	for m: Dictionary in [tops, flows, streams, _bubbles, crusts]:
		if m.has(id) and is_instance_valid(m[id]):           # the crust sits on the vessel and goes with it
			m[id].queue_free()
	for m: Dictionary in [brews, tops, flows, streams, _bubbles, _rate, _dipped, _spoon, _calm, _loose, _drip, _under, _runs_off, _wet_with, _in_pot, _was_wet, _gush, _stood, _own, _owed, _over, _over_there, _last_colour, _last_tint, _fell_at, fell, _rolls, _felt, crusts, _naps]:
		m.erase(id)
	slop.forget(id)
	iron.forget(id)
	for l: int in _dipped.keys():
		if _dipped[l] == id:
			_dipped.erase(l)
	for l: int in _spoon:
		if not is_instance_valid(_spoon[l][2]) or _spoon[l][2].id == id:
			_spoon[l][2] = null
	for m: Dictionary in [_out, _quiet, _slopped]:
		for k: Vector2i in m.keys():
			if k.x == id or k.y == id:
				m.erase(k)
	for food: int in _went.keys():
		if id in [_went[food][0], _went[food][1]]:
			_went.erase(food)
	_falling = _falling.filter(func(f: Array) -> bool: return f[1] != id)
	_unheard = _unheard.filter(func(m: Array) -> bool: return m[1] != id and m[2] != id)


## what is in it in the morning. The second one of its kind, by its number, may have a line of its own in START. The table's second jug has water in it, also
## on a cart where the first one hasn't come yet
func _at_first(v: Item) -> Array:
	if v.id == 3 and v.kind == "jug":
		return START.jug_2
	var before := kitchen.items.filter(func(o: Item) -> bool: return o.kind == v.kind and o.id < v.id).size() if START.has(v.kind) else 0
	return START.get(v.kind if before == 0 else "%s_%d" % [v.kind, before + 1], v.card.get("filled", [{}, 20.0]))


func _fill() -> void:
	for v in _vessels:
		var s := _at_first(v)
		brews[v.id] = Brew.new(s[0], s[1])
		if v.kind == "jug" or v.card.has("refills"):
			_own[v.id] = s[0]
		if flows.has(v.id):
			flows[v.id].begin(brews[v.id].colour())
	_falling.clear()
	_given.clear()
	_loose.clear()
	for id: int in _swims.keys():
		_free(id)
	drops.dry()
	bits.clear()
	stew.stuck.clear()
	iron.clear()
	for id: int in crusts:
		crusts[id].clean()


# ---------------------------------------------------------------- what the others ask

func wet(vessel: Item) -> bool:
	return brews.has(vessel.id) and brews[vessel.id].amount() > WET


func pours(held: Item) -> bool:
	return brews.has(held.id) and brews[held.id].amount() > 3.0


## the one liquid that is nearly all there is in it, "" if it is a mix. Empty: what it will be full of again by itself
func mostly(vessel: Item) -> String:
	var b: Brew = brews.get(vessel.id)
	if b == null or b.pieces() > 0:
		return ""
	var what: Dictionary = b.parts if b.amount() > WET else _own.get(vessel.id, {})
	var all := 0.0
	var most := ""
	for k: String in what:
		all += what[k]
		if most == "" or what[k] > what[most]:
			most = k
	return most if most and what[most] > all * 0.9 else ""


## Somebody puts something in there by hand, or lets it draw: millilitres of a liquid ("cream"), grams of what dissolves ("~salt").
## Only the one who does it calls this, once for every bit of it, and everybody gets it
func fill(vessel: Item, what: Dictionary, degrees: float) -> void:
	if not brews.has(vessel.id) or what.is_empty() or not _fair(what) or what.keys().any(func(k: String) -> bool: return k[0] in "@#"):
		return
	_arrive(vessel.id, what, degrees)
	_send(HAND, vessel.id, what, degrees)


## An egg is opened over this vessel. If hot soup that nobody stirs is in it, it stays an egg (SoftEgg) and swims, and this is true.
## Otherwise it runs into the soup like anything else: fill() it in
func egg_in(vessel: Item, at: Vector3) -> bool:
	var b: Brew = brews.get(vessel.id)
	var f: Flow = flows.get(vessel.id)
	if b == null or vessel.card.has("pool") or b.liquid() < 250.0 or b.heat < Stew.SETS or f and f.wild > 0.3 or _taker(vessel):
		return false
	var id := kitchen.new_id()
	var yaw := _rng.randf() * TAU
	_egg_now(vessel.id, id, at, yaw)
	if kitchen.linked() and multiplayer.get_peers():
		_hear_egg.rpc(vessel.id, id, at, yaw)
	return true


func _egg_now(vessel: int, id: int, at: Vector3, yaw: float) -> void:
	kitchen.make("soft_egg", id, Transform3D(Basis(Vector3.UP, yaw), at)).reset_physics_interpolation()
	_given[id] = 0.0
	_go(id, vessel, at, Vector3.DOWN * 0.4)


@rpc("any_peer", "reliable", "call_remote", 5)
func _hear_egg(vessel: int, id: int, at: Vector3, yaw: float) -> void:
	if brews.has(vessel) and at.is_finite() and is_finite(yaw) and kitchen.thing(id) == null:
		_egg_now(vessel, id, at, yaw)


## A piece in this vessel falls in two, because it is soft and somebody stirs. Only the host is asked
func halve(o: Food, vessel: Item) -> bool:
	var cuts := kitchen.get_node_or_null("Cuts")
	var b: Bits.Bit = bits.things.get(o.id)
	if cuts == null or b == null or b.falls:
		return false
	var half: Vector3 = o.box()[0]
	var side := o.global_basis * (o.box()[1] as Basis)[half.max_axis_index()] + Vector3(_rng.randfn(0, 0.25), _rng.randfn(0, 0.25), _rng.randfn(0, 0.25))
	var at := o.global_transform * o.heart() + side * half[half.max_axis_index()] * _rng.randf_range(-0.25, 0.25)
	var piece: Food = cuts.part(o, side.normalized(), at)
	if piece == null:
		return false
	_go(piece.id, vessel.id)
	_send(HAND, vessel.id, {_name(piece.id): 1}, 20.0)
	return true


## A piece in this vessel is gone, and this is what it leaves in the soup
func crumble(o: Item, vessel: Item, what: Dictionary) -> void:
	fill(vessel, what, brews[vessel.id].heat)
	kitchen.vanish(o)


## the same for salt, sugar and spice, which are as warm as what they fall into
func season(vessel: Item, what: Dictionary) -> void:
	if brews.has(vessel.id):
		fill(vessel, what, brews[vessel.id].heat)


## Rice, bread and the like drink so much of it, with the salt and the colour that are in there: this is what they got.
## Only the host is asked, everybody sees it
func soak(vessel: Item, ml: float) -> Dictionary:
	if not kitchen.host() or not brews.has(vessel.id) or ml <= 0.0:
		return {}
	var b: Brew = brews[vessel.id]
	var what := b.drain(ml)
	_send(vessel.id, GONE, what, b.heat)
	return what


## This share of all that stands in there is gone, flour and crumbs that swim in it too: a hand took it out. Only the host is asked
func scoop_out(vessel: Item, share: float) -> void:
	if kitchen.host() and brews.has(vessel.id):
		var b: Brew = brews[vessel.id]
		_send(vessel.id, GONE, b.take(b.amount() * clampf(share, 0.0, 1.0)), b.heat)


## where in the world the last stream hit each vessel, by its number
func fell_at() -> Dictionary:
	return _fell_at


## something is on its way into this one
func streams_into(vessel: int) -> bool:
	return _falling.any(func(f: Array) -> bool: return f[1] == vessel)


## so much of this and that is no longer in there, because it has become something else that lies in the same pan. Only the host is asked
func out_of(vessel: Item, what: Dictionary) -> void:
	if kitchen.host() and brews.has(vessel.id):
		brews[vessel.id].add(what, brews[vessel.id].heat, -1.0)
		_send(vessel.id, GONE, what, brews[vessel.id].heat)


## so much of one liquid in there becomes another: water becomes tea, tea becomes stewed. Only the host is asked, everybody sees it.
## Gives back how much it was. What else it can do: Brew.turn()
func turn(vessel: Item, from: String, to: String, ml: float) -> float:
	if not kitchen.host() or not brews.has(vessel.id) or not (from == "" or Brew.knows(from)) or not (to == "" or Brew.knows(to)):
		return 0.0
	var some := brews[vessel.id].turn(from, to, ml) as float
	if some > 0.0:
		var k := [vessel.id, from, to]
		_turned[k] = float(_turned.get(k, 0.0)) + some
	return some


## so much of one liquid goes off as steam. What was dissolved in it stays, and gets stronger
func steam_off(vessel: Item, what: String, ml: float) -> void:
	turn(vessel, what, "", ml)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_turn(vessel: int, from: String, to: String, ml: float) -> void:
	if brews.has(vessel) and (from == "" or Brew.knows(from)) and (to == "" or Brew.knows(to)) and is_finite(ml) and ml >= 0.0:
		brews[vessel].turn(from, to, ml)


## the top of what is in a vessel, over or under this place in the world: y how high it stands, waves and all, x and z how fast it
## goes there, metres a second. y is -INF where there is none. Everybody works out their own waves: only for the looks, never for rules
func top_at(vessel: Item, place: Vector3) -> Vector3:
	var t: Surface = tops.get(vessel.id)
	if t == null or not wet(vessel):
		return Vector3(0, -INF, 0)
	var p := t.spot(place).limit_length(1.0)
	var goes := t.flow.at(p) * t.wide if t.flow else Vector2.ZERO
	return Vector3(goes.x, t.high + t.high_at(p, t.flow) * t.wide, goes.y)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_stuck(vessel: int, much: float) -> void:
	stew.stuck[vessel] = clampf(much, 0.0, 1.0)


## what is in there, for whoever eats it: `parts` 0..1 of each liquid, `melted` grams in a litre. Nothing in it: an empty answer
func taste(vessel: Item) -> Dictionary:
	if not brews.has(vessel.id) or brews[vessel.id].empty():
		return {}
	var b: Brew = brews[vessel.id]
	var what := {}
	for k: String in b.parts:
		if k != "water":                                     # nobody tastes that
			what[k] = float(b.parts[k]) / b.amount()
	var bite := {}
	for k in b.swimmers():
		what[k] = float(what.get(k, 0.0)) + (b.grams_of(k) / Brew.DENSE + b.water_in(k)) / b.amount()
	for k: String in b.bits:
		bite[k.substr(1)] = b.bits[k]
		what[k.substr(1)] = float(what.get(k.substr(1), 0.0)) + 0.06 * int(b.bits[k])
	for id in bits.of_things(vessel.id):
		var o := kitchen.thing(id)
		bite[o.kind] = int(bite.get(o.kind, 0)) + 1
		what[o.kind] = float(what.get(o.kind, 0.0)) + 0.2
	var grams := {}
	for k: String in b.melted:
		grams[k.substr(1)] = b.strong(k)
	return {pieces = bite, melted = grams, amount = clampf(b.amount() / Hollow.of(vessel).room, 0.0, 1.0), heat = clampf((b.heat - 20.0) / 80.0, 0.0, 1.0),
		thick = clampf(b.thick(), 0.0, 1.0), fat = clampf(b.fat(), 0.0, 1.0), colour = b.colour(), parts = what}


## it may be tipped for so long without anything running over: somebody drinks from it. Say it again as long as it goes on
func calm(vessel: Item, secs: float) -> void:
	_calm[vessel.id] = secs


## it is only being emptied: everything in it is out in a moment. Say it again as long as it goes on
func hurry(vessel: Item, secs: float) -> void:
	_gush[vessel.id] = secs


## Eats this share of a full vessel out of it. Only the host is asked, everybody sees it. `luck`, 0 to 1: with a random one, small shares
## of a big pot take a piece along now and then
func drink(vessel: Item, part: float, luck := 0.5) -> void:
	if not kitchen.host() or not brews.has(vessel.id):
		return
	var b: Brew = brews[vessel.id]
	var share := clampf(part * Hollow.of(vessel).room / maxf(b.amount(), 1.0), 0.0, 1.0)
	var what := b.take(b.amount() * share)
	var real := bits.of_things(vessel.id)
	var all := b.pieces() + real.size()
	var n := floori(all * share + luck) if share < 0.99 else all
	for id in real:
		if n > 0:
			what[_name(id)] = 1
			n -= 1
	for k: String in b.bits:
		var some := mini(n, b.bits[k])
		if some > 0:
			what[k] = some
			n -= some
	_send(vessel.id, -2, what, b.heat)
	_lose_bits(vessel, -2, what, vessel.global_position)
	for p in kitchen.parts:                                   # what else is in there: noodles
		if p.has_method("drunk"):
			p.drunk(vessel, part)


## what is on its way counts as arrived. `heard`: up to which of each friend's bundles this is counted
func pack() -> Dictionary:
	var out := {}
	for id: int in brews:
		var is_in: Brew = really.get(id, brews[id])
		var b := Brew.new(is_in.everything(), is_in.heat)
		for f: Array in _falling:
			if f[1] == id:
				b.add(f[2], f[3])
		out[id] = [b.everything(), snappedf(b.heat, 0.1)]
	return {brews = out, given = _given.duplicate(), swims = _swims.duplicate(), heard = _heard.duplicate(), stuck = stew.stuck.duplicate()}


func unpack(w: Dictionary) -> void:
	_look_round()
	_take_over(w, true)


func _take_over(w: Dictionary, fresh: bool) -> void:
	_falling.clear()
	for id: int in w.brews:
		if brews.has(id):
			brews[id] = Brew.new(w.brews[id][0], w.brews[id][1])
	_given = w.given.duplicate()
	stew.stuck = w.get("stuck", {}).duplicate()
	for id: int in _given:
		_show_done(id)
	if fresh:
		_unheard.clear()
		_out.clear()
		_went.clear()
	# what you poured since then the host didn't know yet
	var upto: int = w.get("heard", {}).get(kitchen.me(), 0)
	_unheard = _unheard.filter(func(m: Array) -> bool: return m[0] > upto)
	var there: Dictionary = w.get("swims", {}).duplicate()
	for m: Array in _unheard:
		for p: String in m[3]:
			if p.begins_with("@"):
				_note(there, _number(p), m[2])
	for id: int in _went:
		_note(there, id, _went[id][1])
	for id: int in _swims.keys():
		if not there.has(id):
			_free(id)
	for id: int in there:
		if _swims.get(id) != there[id]:
			_go(id, there[id])
	for m: Array in _unheard:
		_do_again(m[1], m[2], m[3], m[4])
	for k: Vector2i in _out:
		_do_again(k.x, k.y, _out[k][0], _out[k][1])
	if fresh:
		for id: int in flows:
			flows[id].begin(brews[id].colour())


func _do_again(from: int, to: int, what: Dictionary, degrees: float) -> void:
	if from >= 0 and brews.has(from):
		brews[from].add(what, degrees, -1.0)
	if to >= 0 and brews.has(to):
		brews[to].add(what, degrees)


static func _note(there: Dictionary, id: int, to: int) -> void:
	if to == -1:
		there.erase(id)
	else:
		there[id] = to


## everything back to the start. Only the host is asked
func tidy() -> void:
	_fill()
	if kitchen.linked():
		_hear_all.rpc(pack(), true)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_all(w: Dictionary, fresh: bool) -> void:
	if fresh:
		drops.dry()
	_take_over(w, fresh)


# ---------------------------------------------------------------- from here to there

## the one who moves it decides. Nobody has it (a traveler eats from it): the host
func _mine(it: Item) -> bool:
	return it.mine() or (it.boss == 0 and kitchen.host())


## so much of it leaves `from`. `to`: a vessel, -1 the table, -2 gone. Told to the others in small bundles
func _send(from: int, to: int, what: Dictionary, degrees: float) -> void:
	if what.is_empty():
		return
	_changed = true
	var k := Vector2i(from, to)
	if not _out.has(k):
		_out[k] = [{}, degrees]
	for p: String in what:
		if p.begins_with("@"):
			var id := _number(p)
			_went[id] = [_went[id][0] if _went.has(id) else from, to, degrees]
			continue
		_out[k][0][p] = float(_out[k][0].get(p, 0.0)) + float(what[p])


## pieces leave this vessel: take them out of its Brew and show it
func _lose_bits(v: Item, to: int, what: Dictionary, at: Vector3, speed := Vector3.INF) -> void:
	var some := {}
	for k: String in what:
		if k.begins_with("#"):
			some[k] = what[k]
	if some:
		brews[v.id].add(some, 0.0, -1.0)
		bits.move(v, to, some, at, speed)
	_pieces_go(v.id, to, what, at, speed)


# A real piece of food travels between the vessels under its number, "@17", in the same bundles as the soup.

static func _name(id: int) -> String:
	return "@%d" % id


static func _number(k: String) -> int:
	return k.substr(1).to_int() if k.begins_with("@") else -1


func _pieces_go(from: int, to: int, what: Dictionary, at: Vector3, speed := Vector3.INF) -> void:
	for k: String in what:
		if k.begins_with("@") and (from == HAND or _swims.get(_number(k)) == from):
			_go(_number(k), to, at, speed)


## from now on it is in this vessel (-1: on the table, a thing like any other. GONE: nowhere)
func _go(id: int, to: int, at := Vector3.INF, speed := Vector3.INF) -> void:
	var o := kitchen.thing(id)
	var had: int = _swims.get(id, HAND)
	if to == -1:
		_free(id)
		if o and had != HAND and at != Vector3.INF:
			o.global_position = at + Vector3(_rng.randfn(0, 0.008), 0.01, _rng.randfn(0, 0.008))
			o.reset_physics_interpolation()
			if o.mine() and speed != Vector3.INF:
				var wild := 0.05 + 0.2 * maxf(0.0, speed.length() - 0.5)
				o.fly(speed + Vector3(_rng.randfn(0, wild), 0.0, _rng.randfn(0, wild)), Vector3(_rng.randfn(0, 4), 0, _rng.randfn(0, 4)))
		return
	_swims[id] = to
	if o == null:
		return                                               # it is still being cut here: _who_swims looks again
	if not o.holders.is_empty():
		_swims.erase(id)
		return
	if to == GONE:
		bits.let_go(id)
		o.visible = false
	else:
		var falls := speed != Vector3.INF
		if falls or had == HAND or at == Vector3.INF:
			bits.adopt(o, to, falls, at, speed if falls else o.pace())
		else:                                                # the ladle takes it along
			bits.adopt(o, to)
	o.ride(null)
	o.inside = kitchen.thing(to) if to >= 0 else null
	o.afloat = true
	o.settle()
	if o.has_method("set_wet"):
		o.call("set_wet", true)


## it is a loose thing again
func _free(id: int) -> void:
	_swims.erase(id)
	bits.let_go(id)
	var o := kitchen.thing(id)
	if o and o.afloat:
		o.afloat = false
		if o.holders.is_empty():
			o.inside = null
		o.visible = true
		o.settle()
		o.reset_physics_interpolation()


## tells everybody, and remembers it until the host has counted it
func _say_move(from: int, to: int, what: Dictionary, degrees: float, secs: float) -> void:
	if not kitchen.linked() or not multiplayer.get_peers():
		return
	_said += 1
	if not kitchen.host():
		_unheard.append([_said, from, to, what, degrees])
	_hear_move.rpc(_said, from, to, what, degrees, secs)


@rpc("any_peer", "reliable", "call_remote", 5)
func _hear_move(number: int, from: int, to: int, what: Dictionary, degrees: float, secs: float) -> void:
	_heard[multiplayer.get_remote_sender_id()] = number
	if not (brews.has(from) or from == POOL or from == HAND) or (to >= 0 and not brews.has(to)) or not _fair(what):
		return
	_changed = true
	if from == POOL:                                         # a friend dips something into the pool
		if to >= 0:
			_arrive(to, what, degrees)
		return
	if from == HAND:
		var loose := {}
		for k: String in what:
			if not k.begins_with("@"):
				loose[k] = what[k]
				continue
			var o := kitchen.thing(_number(k))
			if o and to >= 0 and not _swims.has(o.id):
				_plop(o, to)
				_go(o.id, to)
		if loose and to >= 0:
			_arrive(to, loose, degrees)
		return
	var v := kitchen.thing(from)
	if v == null:
		return
	brews[from].add(what, degrees, -1.0)
	if secs != 0.0:                                          # less than nothing: a wave went over the rim, and this way
		_over_there.erase(from)
		if secs < 0.0:
			_throw(v, Vector3.RIGHT.rotated(Vector3.UP, -1.0 - secs), Vector3.ZERO, Brew.amount_of(what))
		var l := lip_of(v)
		_pieces_go(from, to, what, l[0], l[1])
		bits.move(v, to, what, l[0], l[1])
		_rate[from] = [Brew.amount_of(what) / (maxf(secs, 0.05) if secs > 0.0 else TELL), 0.2]
		if to >= 0:
			_falling.append([0.16, to, what, degrees])
	else:
		bits.move(v, to, what, v.global_position)
		_pieces_go(from, to, what, v.global_position)
		if to >= 0:
			_arrive(to, what, degrees)


func _fair(what: Dictionary) -> bool:
	for k in what:
		if not ((k is String or k is StringName) and Brew.knows(k) or k in Bits.KINDS or k is String and (k.begins_with("@") and k.substr(1).is_valid_int() or k.begins_with("~") and k.length() < 20 and k.substr(1).is_valid_identifier())) or not (what[k] is float or what[k] is int) or not is_finite(what[k]) or what[k] < 0.0 or what[k] > 60000.0:
			return false
	return true


## a part of the kitchen that has something else in this vessel than liquid (a paste, a salad) takes over what is poured on it:
## takes(vessel) -> bool, pour_in(vessel, what, degrees, place in the world). Everybody works that out alike, nobody has to tell
func _taker(v: Item) -> Node:
	for p in kitchen.parts:
		if p.has_method("takes") and p.takes(v):
			return p
	return null


func _arrive(to: int, what: Dictionary, degrees: float) -> void:
	if not brews.has(to):
		return
	var other := _taker(kitchen.thing(to))
	if other:
		other.pour_in(kitchen.thing(to), what, degrees, _fell_at.get(to, kitchen.thing(to).global_position))
		return
	var b: Brew = brews[to]
	var first := b.amount() < 6.0
	b.add(what, degrees)
	if kitchen.host():
		fritters.came(to, what)
	if first and flows.has(to):
		flows[to].begin(b.colour())


## batter that fell into hot oil or boiling water is lumps of its own from now on, see Fritters
func _lumps_now(vessel: int, ids: PackedInt32Array, places: PackedVector3Array, got: Dictionary) -> void:
	Fritters.make(kitchen, ids, places, got)
	if kitchen.thing(vessel):
		_sizzle(places[0], 0.8)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_lumps(vessel: int, ids: PackedInt32Array, places: PackedVector3Array, got: Dictionary) -> void:
	if ids.size() == places.size() and ids.size() in range(1, Fritters.MOST + 1) and Array(places).all(func(p: Vector3) -> bool: return p.is_finite()) \
			and got.get("tone") is Color and got.get("with") is Dictionary and ["white", "yolk", "flour", "more", "plain"].all(func(k: String) -> bool: return got.get(k) is float and is_finite(got[k]) and got[k] >= 0.0 and got[k] < 5000.0):
		_lumps_now(vessel, ids, places, got)


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_look_round()
	_look_out()
	_ringed += dt
	for f in _falling:
		f[0] -= dt
	while _falling and _falling[0][0] <= 0.0:
		var f: Array = _falling.pop_front()
		_arrive(f[1], f[2], f[3])
	for v in _vessels:
		if v.card.has("dips"):
			_dip(v, dt)
		if v.holders or _runs_off.has(v.id) or _under.has(v.id):
			_fetch(v, dt)
	for it: Item in kitchen.having("stirs"):
		_goes_round(it, dt)
	if kitchen.host():
		_refill(dt)
	var hot := []
	iron.frame(dt, hot)
	for v in _vessels:
		var slept := _rests_there(v, dt, hot)
		if slept >= 0.0:
			var n := hot.size()
			_vessel(v, dt, hot, slept)
			_lay_down(v, hot.slice(n))
	_hissed += dt
	for id: int in streams:
		streams[id].frame(dt)
	bits.frame(dt)
	drops.frame(dt)
	for p: Array in _puffs.duplicate():
		p[3] -= dt
		if p[3] <= 0.0:
			_puffs.erase(p)
		else:
			hot.append([p[0], p[1], p[2] * minf(1.0, p[3] * 0.7), 5])
	hot = _smoke + hot
	_smoke = []
	steam.frame(hot, dt)
	embers.frame(dt)
	sounds.frame(dt)
	_tell += dt
	if _tell >= TELL:
		_tell = 0.0
		_tell_moves()


## Fifty jugs, cups and pots stand on the tables, and a phone has other things to do: one that is left alone, with nothing going on
## in it, is only looked at a few times a second. Says how long it has slept when it is its turn, -1 when it isn't
func _rests_there(v: Item, dt: float, hot: Array) -> float:
	var b: Brew = brews[v.id]
	if b.amount() < 0.5 and not (tops.has(v.id) or streams.has(v.id) or crusts.has(v.id)):      # empty since it was put there
		return -1.0
	var nap: Array = _naps.get(v.id, [])
	if nap.is_empty():
		return 0.0
	var top: Surface = tops[v.id]
	if nap[0] < NAP and v.holders.is_empty() and b.heat == nap[3] and b.amount() == nap[2] and v.global_transform == nap[1] and b.colour() == nap[4] and not top.called and not (top.flow and top.flow.called):
		nap[0] += dt
		hot.append_array(nap[5])
		return -1.0
	_naps.erase(v.id)
	return minf(nap[0], NAP)


func _lay_down(v: Item, steams: Array) -> void:
	var top: Surface = tops.get(v.id)
	if top == null or not top.visible or not v.holders.is_empty() or v.card.has("dips") or v.card.has("pool") or not top.still(_pause(top, false) < 0.5) or not bits.still(v.id):
		return
	for m: Dictionary in [_drip, _rate, _over, _under, _dipped, _gush, _runs_off, _calm]:
		if m.has(v.id):
			return
	if stew.stuck.get(v.id, 0.0) > 0.02 or _bubbles.has(v.id) and _bubbles[v.id].multimesh.visible_instance_count > 0:
		return
	var b: Brew = brews[v.id]
	var h := Hollow.of(v)
	if _taken(v, h, b.amount()) > 0.0:            # noodles, rolls: somebody may lift them out bit by bit
		return
	if b.amount() > h.keeps(v.global_basis.y.angle_to(Vector3.UP), h.way(v)) + 1.0:      # still running over: asleep it would only drip
		return
	top.called = false
	if top.flow:
		top.flow.called = false
	_naps[v.id] = [_rng.randf() * NAP * 0.3, v.global_transform, b.amount(), b.heat, b.colour(), steams]


## a cloud of steam where water met something very hot
func puff(at: Vector3, wide: float, strong: float, secs: float) -> void:
	for p: Array in _puffs:
		if (p[0] as Vector3).distance_to(at) < 0.05:
			p[2] = maxf(p[2], strong)
			p[3] = maxf(p[3], secs)
			return
	if _puffs.size() < 3:
		_puffs.append([at, wide, strong, secs])


func _tell_moves() -> void:
	var on: bool = kitchen.linked() and multiplayer.get_peers()
	for id: int in _went:
		var from: int = _went[id][0]
		var to: int = _went[id][1]
		if from != to and not (from == HAND and to == -1):       # fished up and dropped again: nobody has to know
			var b: Array = _out.get_or_add(Vector2i(from, to), [{}, _went[id][2]])
			b[0][_name(id)] = 1
	_went.clear()
	for k: Vector2i in _out:
		_say_move(k.x, k.y, _out[k][0], _out[k][1], 0.0 if k.y == -2 or _quiet.has(k) else -1.0 - _slopped[k] if _slopped.has(k) else TELL)
	_out.clear()
	_slopped.clear()
	_quiet.clear()
	_whole += TELL
	if not kitchen.host():                                    # what cooked here before you came to a friend is nobody's business
		_turned.clear()
	if fmod(_whole, 0.5) < TELL * 0.9 or _whole > 3.0:
		for k: Array in _turned:
			_changed = true
			if on and kitchen.host():                          # what was before joining somebody is nobody's business
				_hear_turn.rpc(k[0], k[1], k[2], _turned[k])
		_turned.clear()
	if _whole > 3.0:
		_whole = 0.0
		if on and kitchen.host() and _changed:
			_changed = false
			_hear_all.rpc(pack(), false)


## what it looks like by now: colours take a while to spread, and what flies out of a pot must not be further than the pot
func _looks(v: Item) -> Color:
	return flows[v.id].shown if flows.has(v.id) else brews[v.id].colour()


func top_of(v: Item) -> Surface:
	if not tops.has(v.id):
		var big := Hollow.of(v).brim.x > 0.06
		var s := Surface.new(big)
		s.mat.set_shader_parameter("pot", LOOK.get(v.kind, v.card.get("look", LOOK.bowl)))
		s.mat.set_shader_parameter("wall", 0.12 if v.kind == "pot" else 0.26 if big else 0.16)      # bright tin, dark iron, wood
		if v.card.has("own_top"):                            # a glass looks different from a bowl of soup
			s.mat.shader = load(v.card.own_top)
			s.visibility_range_end = 3.2                         # small, and seen through the side anyway
		add_child(s)
		tops[v.id] = s
		if big:
			var f := Flow.new()
			f.dots = v.card.get("dots", 128 if Hollow.of(v).brim.x > 0.1 else 64)
			f.heavy = v.card.get("heavy_soup", 1.0)
			f.begin(brews[v.id].colour())
			s.flow = f
			add_child(f)
			flows[v.id] = f
	return tops[v.id]


## The sums (heat, what runs over) are done every frame. The picture is only worked out as often as somebody can see it:
## every frame where one stirs or pours, half as often where it only simmers, less from afar, and not at all behind your back.
func _vessel(v: Item, dt: float, hot: Array, slept := 0.0) -> void:
	var b: Brew = brews[v.id]
	var h := Hollow.of(v)
	_warm(v, b, dt + slept)
	var ml := b.amount()
	if ml < 0.5 and not streams.has(v.id):
		if tops.has(v.id):
			_shake_out(v, b, dt)
			if tops[v.id].visible:
				tops[v.id].visible = false
			elif bits.of_things(v.id):                           # what is left lies on the bottom, and moves with it
				tops[v.id].place(v, h, 20.0, dt)
				tops[v.id].visible = false
			bits.swim(v, b, dt)
		if crusts.has(v.id):
			crusts[v.id].stands(-1.0, 0.0, Color.BLACK, stew.stuck.get(v.id, 0.0), dt)
		return
	if v.card.has("pool"):                                   # a thin film in a hot pan: whoever owns the pan heats and draws it
		_overflow(v, b, h, dt)
		return
	var top := top_of(v)
	var under_soup := _dipped.has(v.id)
	top.visible = ml > 0.5 and not under_soup
	_overflow(v, b, h, dt)
	if not top.visible or b.amount() < 0.5:
		bits.swim(v, b, dt)
		return
	var stands := b.amount() + _taken(v, h, b.amount())
	var moved := not top.rests(v, stands)
	if moved:
		top.place(v, h, stands, dt)
	else:
		top.light(dt + slept)
	var f := top.flow
	var boil := boils(v) if f and (ml > 200.0 or ml > 20.0 and stands > ml + 200.0) else 0.0      # between rice and noodles it boils to the last spoonful
	if f and HotIron.dry_part(b) < ml * 0.1:                 # hot oil only bubbles round what fries in it
		boil = iron.in_oil(v)
	elif f:
		boil = maxf(boil, iron.wild(v))
	var lid: bool = (boil > 0.01 or b.heat > 45.0) and kitchen.ask("shuts", v)
	if boil > 0.01:
		var slow := smoothstep(0.35, 0.8, b.thick())         # thick soup plops
		var loud := 0.55 if lid else 1.0                     # under a lid it only mumbles
		sounds.keep("simmer", v.id, top.global_position, (0.25 + 0.5 * boil) * (1.0 - 0.8 * slow) * loud, (0.92 + 0.12 * boil) * (0.84 if lid else 1.0))
		sounds.keep("roll", v.id, top.global_position, 0.55 * boil * boil * (1.0 - slow) * loud, 0.80 if lid else 0.95)
		sounds.keep("glop", v.id, top.global_position, 0.7 * boil * slow * loud, 0.8)
	if b.heat > 45.0 and not lid and not top.own_steam:      # a lid lets it out at its edge, see dolma/lid_talk.gd
		var strong := smoothstep(45.0, 100.0, b.heat)
		if f:                                                  # a pot that only stands there hot gives off a thin thread, rolling soup a cloud, resting oil next to nothing
			strong *= lerpf(0.42 if HotIron.dry_part(b) >= ml * 0.1 else 0.10, 1.0, smoothstep(0.0, 0.4, boil))
		if h.spout != Vector3.INF:                             # it comes out of the spout
			hot.append([v.global_transform * h.spout, 0.012, strong * 0.8])
		else:
			hot.append([Vector3(top.global_position.x, top.high, top.global_position.z), top.wide, strong * (1.0 if f else 0.55), 9 if top.wide > 0.1 else 4 if top.wide > 0.04 else 2])
	if f:
		_bottom(v, b, h, stands, boil, dt)
	var wild := moved or f != null and f.wild > 0.10
	var owed: float = float(_owed.get(v.id, v.id * 0.007)) + dt + slept
	if owed < _pause(top, wild) - 0.002:
		_owed[v.id] = minf(owed, 5.0)
		return
	_owed[v.id] = 0.0
	if f:
		f.goal = b.colour()
		f.thick = clampf(b.thick(), 0.0, 1.0)
		f.clear = 1.0 - smoothstep(0.15, 0.55, b.cloud())
		_roll(f, boil, owed)
		f.frame(owed)
		top.alive = clampf(f.busy * 0.5 + boil * 0.8, 0.0, 1.0)
	owed = minf(owed, 0.12)                                  # back in sight: it goes on from where it was
	if f and (boil > 0.01 or _bubbles.has(v.id) and _bubbles[v.id].multimesh.visible_instance_count > 0):
		_bubbles_of(v).frame(top, f, shows(boil), f.shown, maxf(f.thick, top.slow), owed)
	top.boil = shows(boil)
	top.show_brew(b, owed)
	bits.swim(v, b, owed, boil)


## what one sees and hears of thick soup, of what dries on the wall and of what burns at the bottom
func _bottom(v: Item, b: Brew, h: Hollow, stands: float, boil: float, dt: float) -> void:
	var stuck: float = stew.stuck.get(v.id, 0.0)
	var top: Surface = tops[v.id]
	if boil > 0.01 or stuck > 0.02 or crusts.has(v.id):
		if not crusts.has(v.id):
			var c := Crust.new(v, h)
			v.add_child(c)
			crusts[v.id] = c
		if v.global_basis.y.y > 0.99:
			crusts[v.id].stands(h.level(stands, 0.0), boil, b.colour(), stuck, dt)
	if stuck < 0.05:
		return
	var f := top.flow
	var fire := smoothstep(0.1, 0.5, fire_under(v))
	sounds.keep("crackle", v.id, v.global_position, 0.75 * smoothstep(0.08, 0.5, stuck) * fire, 0.95)
	var smoke := smoothstep(BURNS.x, BURNS.y, stuck) * fire
	if smoke > 0.03:
		_smoke.append([Vector3(top.global_position.x, top.high, top.global_position.z), top.wide * 0.8, smoke, 6, 1.0])
	if f.spoon.x < 5.0 and f.wild > 0.10:                    # the ladle scrapes it off
		var p := Vector2(f.spoon.x, f.spoon.y)
		sounds.keep("scrape", v.id, top.global_position, 0.6 * smoothstep(0.05, 0.4, stuck), 0.8)
		if stuck > Stew.BLACK - 0.1 and _rng.randf() < dt * 14.0:
			f.drop(p + Vector2(_rng.randfn(0, 0.06), _rng.randfn(0, 0.06)), _rng.randf_range(0.03, 0.08), Color(0.05, 0.03, 0.02), 0.9)


## So much room is taken by what stands in there: the same sauce stands higher between the rolls. Only what is under it counts
func _taken(v: Item, h: Hollow, ml: float) -> float:
	var s := 0.0
	for p: Node in _solids:
		var d: Vector2 = p.displaces(v)
		if d.x > 0.0:
			var own := 0.0
			for i in 4:
				own = d.x * clampf(inverse_lerp(h.bottom, maxf(d.y, h.bottom + 0.005), h.level(ml + s + own, 0.0)), 0.0, 1.0)
			s += own
	return s


## the ladles that are in this vessel now, for Bits
func ladles_in(v: Item) -> Array:
	var out := []
	for id: int in _spoon:
		if is_same(_spoon[id][2], v):
			var l := kitchen.thing(id) as Item
			if l:
				var grip: Dictionary = l.card.grips[0]
				var from := l.global_transform * (grip.get("bar", Vector3.ZERO) as Vector3) - v.global_position
				var to := l.global_transform * (grip.get("to", Vector3.UP) as Vector3) - v.global_position
				out.append([l.global_position - v.global_position, from, from.direction_to(to), (Hollow.of(l).brim.x if Hollow.of(l) else 0.026) * 0.8])
	return out


## how many seconds may lie between two pictures of this one
func _pause(top: Surface, wild: bool) -> float:
	if _eye == null:
		return 0.0
	var p := _eye.global_transform.affine_inverse() * top.global_position
	var room := top.wide * 1.7 + 0.05
	var far := -p.z
	if far < -room or absf(p.x) > maxf(far, 0.0) * _sees.x + room or absf(p.y) > maxf(far, 0.0) * _sees.y + room:
		return 0.5                                           # out of sight
	if far < 1.8:
		return 0.0 if wild else 0.033
	return (0.033 if wild else 0.066) if far < 3.2 else 0.1


func _look_out() -> void:
	_eye = get_viewport().get_camera_3d() if is_inside_tree() and DisplayServer.get_name() != "headless" else null
	if _eye == null:
		return
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(_eye.fov * 0.5))
	_sees = Vector2(half * size.x / maxf(size.y, 1.0), half) * 1.2
	if _eye is XRCamera3D:
		_sees = Vector2(2.0, 2.0)


func _bubbles_of(v: Item) -> Bubbles:
	if not _bubbles.has(v.id):
		var n := Bubbles.new()
		n.burst = func(p: Vector2, size: float) -> void:
			var t: Surface = tops[v.id]
			if size > 0.05:
				t.ring(p, size * 0.35)
				if _rng.randf() < 0.35:
					drops.splash(t.global_transform * Vector3(p.x, 0.02, p.y), flows[v.id].shown, 0.18, size * t.wide * 0.5)
		add_child(n)
		_bubbles[v.id] = n
	return _bubbles[v.id]


## where hot soup comes up: the places wander, and take turns
func _roll(f: Flow, boil: float, dt: float) -> void:
	for i in Flow.WELLS - 1:
		var w := f.wells[i]
		var calm := 1.0 - smoothstep(0.45, 0.8, boil)         # a gentle boil goes on and on in the same place, a hard one is here and there
		w.z = move_toward(w.z, 0.0, dt * lerpf(0.9, 0.10, calm))
		if w.z <= lerpf(0.01, 0.35 * boil, calm) and boil > 0.05 and _rng.randf() < dt * lerpf(3.0 * boil, 2.5, calm):
			var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 0.72
			p = p.lerp(Vector2.from_angle(i * 2.4 + 0.7) * (0.50 + 0.10 * i), 0.8 * calm)
			w = Vector4(p.x, p.y, _rng.randf_range(0.9, lerpf(2.2, 1.5, calm)) * boil, _rng.randf_range(0.16, 0.30))
		f.wells[i] = w
	var l := f.wells[Flow.WELLS - 1]                       # the last one is where a stream goes in
	l.z = move_toward(l.z, 0.0, dt * 9.0)
	f.wells[Flow.WELLS - 1] = l


## Aimed at the coals the pot goes right onto them. Aimed at the table just beside them it stands half over them, where it only simmers
func seat(v: Item, at: Vector3) -> Vector3:
	var bed := Embers.nearest(at)
	var off := Vector2(at.x - bed.x, at.z - bed.z)
	if v.kind != "pot" or off.length() > Embers.WIDE + v.round_part():
		return at
	var eye := kitchen.my_cook().camera.global_position
	var past := at.lerp(eye, clampf((bed.y + Embers.TALL + 0.03 - at.y) / maxf(eye.y - at.y, 0.1), 0.0, 1.0))      # looking over them at the table behind is meant for them
	if minf(off.length(), Vector2(past.x - bed.x, past.z - bed.z).length()) < Embers.WIDE + 0.02:
		return bed
	off = off.normalized() * Embers.ASIDE
	return bed + Vector3(off.x, 0, off.y)


## how hot it is under a vessel, 0..1: over the coals or whatever else there is that warms
func fire_under(v: Item) -> float:
	var fire := embers.under(v)
	for f in _fires:
		fire = maxf(fire, f.heat_under(v))
	if fire > 0.0:
		var round_it := stands_in(v)
		if round_it and not round_it.has_meta("shut"):       # a bowl in a pot gets no fire, only what the pot has: see Steaming. The small pot on the kettle is its lid, Tea warms it
			return 0.0 if brews.has(round_it.id) and brews[round_it.id].liquid() > 30.0 else fire * 0.6
	return fire


## the bigger vessel this one stands in, if it does
func stands_in(v: Item) -> Item:
	for w in _vessels:
		if is_instance_valid(w) and w != v and _stands_within(v, w):
			return w
	return null


## Asked for every pot and everything beside it in every picture, so what is far apart is told apart first
static func _stands_within(v: Item, w: Item) -> bool:
	var to := v.global_position - w.global_position
	if to.y <= 0.004 or to.y > 0.6 or absf(to.x) > 0.5 or absf(to.z) > 0.5 or w.card.has("dips"):
		return false
	var h := Hollow.of(v)
	var g := Hollow.of(w)
	return h != null and g != null and to.y < g.brim.y and g.brim.x > h.brim.x and Vector2(to.x, to.z).length() < g.brim.x - h.brim.x * 0.4


## how hard it boils, 0..1: hot enough, and fire under it
func boils(v: Item) -> float:
	return smoothstep(84.0, 99.0, brews[v.id].heat) * float(_rolls.get(v.id, 0.0)) if brews.has(v.id) else 0.0


## a soup that only simmers is no dead one: there is more to see of a gentle boil than there is of it
static func shows(boil: float) -> float:
	return pow(boil, 0.55)


var _felt := {}                                               # number of a vessel -> [seconds since it was asked, how hot it is under it]


func _warm(v: Item, b: Brew, dt: float) -> void:
	if b.amount() < 1.0 or v.card.has("pool"):
		return
	var felt: Array = _felt.get_or_add(v.id, [99.0, 0.0])
	felt[0] += dt
	if felt[0] > 0.08:                                       # every fire in the camp is asked for that, and none changes faster
		felt[0] = float(v.id % 5) * 0.004                       # not all of them in the same picture
		felt[1] = fire_under(v)
	var fire: float = felt[1]
	_rolls[v.id] = move_toward(float(_rolls.get(v.id, fire)), smoothstep(SIMMERS * 0.7, 1.0, fire) * 0.85 + 0.15 if fire >= SIMMERS * 0.7 else 0.0, dt * 0.7)
	var goal := lerpf(20.0, 100.0, pow(clampf(fire / SIMMERS, 0.0, 1.0), 0.4)) if fire > 0.0 else 20.0
	if fire > 0.0 and b.heat < goal:
		b.heat = move_toward(b.heat, goal, dt * maxf(fire, 0.2) * 3.2 * clampf(4000.0 / maxf(b.amount(), 400.0), 0.6, 4.0))
	elif fire > 0.0:                                         # hung higher: it calms down to what the fire can keep
		b.heat += (goal - b.heat) * dt * 0.03
	else:
		b.heat += (20.0 - b.heat) * dt * (0.0016 if b.amount() > 1500.0 else 0.006)


# ---------------------------------------------------------------- pouring

func _overflow(v: Item, b: Brew, h: Hollow, dt: float) -> void:
	var tip := v.global_basis.y.angle_to(Vector3.UP)
	var to_spout := h.way(v)
	var rate := 0.0
	var most: float = MOST.get(v.kind, v.card.get("most", 300.0))
	var haste := 1.0
	if _gush.has(v.id):
		haste = HURRY
		_gush[v.id] -= dt
		if _gush[v.id] <= 0.0:
			_gush.erase(v.id)
	if _mine(v):
		_rate.erase(v.id)
		var ml := b.amount()
		if ml < 25.0 and tip > 0.6:
			_shake_out(v, b, dt * haste)
		var more := minf(ml + _taken(v, h, ml) - h.keeps(tip, to_spout), ml) if ml > 0.0 else 0.0
		if _calm.has(v.id):
			_calm[v.id] -= dt
			if _calm[v.id] <= 0.0:
				_calm.erase(v.id)
			more = 0.0
		if _dipped.has(v.id) or _under.has(v.id):
			more = 0.0
		if tip < 0.35 and not v.card.has("dips") and not (_calm.has(v.id) or _dipped.has(v.id) or _under.has(v.id)):
			var w := slop.wave(v, h, flows.get(v.id), ml + _taken(v, h, ml), dt)
			if w:
				_over[v.id] = [WAVE, float(w[0]) / WAVE * 1.57, w[1], w[2]]
				_throw(v, w[1], w[2], w[0])
		if tip < 0.12:
			if more > 1.0:                                   # too full: it runs down all round
				var gone := minf(more, dt * 60.0)
				var a := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * (v.round_part() + 0.012)
				if tip > 0.03:                               # on the low side, once there is one
					a = Vector3(v.global_basis.y.x, 0, v.global_basis.y.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * a.length()
				var u := under(v.global_position + a, v)
				var to: int = u.item.id if u.has("item") else -1             # a brimful ladle over a bowl loses nothing beside it
				var what := b.take(gone)
				_send(v.id, to, what, b.heat)
				if to >= 0:
					_falling.append([0.16, to, what, b.heat])
				elif u.has("hot"):
					_sizzle(Vector3(v.global_position.x + a.x, u.y, v.global_position.z + a.z), 0.3)
				else:
					drops.spill(Vector3(v.global_position.x + a.x, u.y, v.global_position.z + a.z), _looks(v), gone)
		elif more > 0.3:
			rate = minf(more * lerpf(4.2, 2.4, clampf(b.thick(), 0.0, 1.0)) * haste + 5.0 * haste * haste, most * haste)
	elif _rate.has(v.id):
		_rate[v.id][1] -= dt
		rate = _rate[v.id][0]
		if _rate[v.id][1] <= 0.0:
			_rate.erase(v.id)
	var o: Array = _over.get(v.id, [])
	if o:
		o[0] -= dt
		rate = maxf(rate, o[1] * sin(PI * clampf((o[0] + dt * 0.5) / WAVE, 0.0, 1.0)))      # it swells and thins out again
		if o[0] <= 0.0:
			_over.erase(v.id)
	elif tip > 0.35:
		_over_there.erase(v.id)
	if rate <= 0.0 and not _drip.has(v.id):
		return
	var edge := lip_of(v, minf(sqrt(rate / most), 1.4))
	if o:
		edge[1] += o[3]
	var lip: Vector3 = edge[0]
	var meets := _goes_to(lip, edge[1], v) if tip > 0.35 else -1
	if meets >= 0:                                           # whoever takes it over wants to know where, see _taker
		_fell_at[meets] = lip
	if rate < 9.0:
		if rate > 0.0 or _drip.has(v.id):
			_dribble(v, b, lip, rate, dt)
		return
	_drip[v.id] = 1.6
	if not streams.has(v.id):
		var s := Stream.new()
		s.floor_y = func(p: Vector3) -> float: return under(p, v).y
		s.landed.connect(func(at: Vector3, speed: Vector3, n: float) -> void: _land(v, at, speed, n))
		add_child(s)
		streams[v.id] = s
	var s: Stream = streams[v.id]
	var full := minf(sqrt(rate / most), 1.4)
	var speed: Vector3 = (edge[1] as Vector3) * lerpf(1.0, 2.6, clampf((rate / most - 1.0) / 1.2, 0.0, 1.0))      # thrown out, not poured
	var across: Vector3 = edge[2]
	s.folds = b.folds()
	s.dye(_looks(v) if b.thin().is_equal_approx(b.colour()) else b.thin(), lerpf(b.cloud(), 0.75, s.folds), tops[v.id].murk if tops.has(v.id) else 340.0)      # tea lets the light through
	s.mat.set_shader_parameter("chalk", smoothstep(0.72, 0.84, b.pure().b) * smoothstep(0.12, 0.42, b.cloud()))
	var swim := b.swim_ml() / maxf(b.amount(), 1.0)
	var gr: Color = Swarm.colours(b)[0] if swim > 0.002 else Color.BLACK
	var balls := _mostly_balls(b)
	s.mat.set_shader_parameter("grain", Vector4(gr.r, gr.g, gr.b, 0.0 if balls else minf(swim * 1.5, 0.7)))
	if balls:
		_balls_fall(v, lip, speed, rate * dt * swim, across * h.brim.x * lerpf(0.22, 0.62, full))
	if s.folds < 0.3 and not h.by_spout(tip, to_spout) and _rng.randf() < dt * 22.0 * full:      # a few drops fly beside it
		var off := across * h.brim.x * _rng.randf_range(-0.45, 0.45) * full
		drops.drop(lip + off, speed * _rng.randf_range(0.7, 1.5) + off * 2.5 + Vector3.DOWN * 0.2, _rng.randf_range(0.0014, 0.0030), _looks(v))
	var fuller := 0.5
	var goal := _goes_to(lip, speed, v)
	if goal >= 0:
		fuller = clampf(brews[goal].amount() / Hollow.of(kitchen.thing(goal)).room, 0.0, 1.0)
	var thin := h.by_spout(tip, to_spout)
	var fall := clampf(float(fell.get(goal, 0.0)), 0.0, 0.8) if thin else 0.0      # from high up one hears it more
	sounds.keep("thin" if thin else "pour", v.id, lip + Vector3.DOWN * (0.12 + fall), minf(1.0, 0.35 + 0.6 * full + fall * 0.5), (1.12 - 0.22 * full) * lerpf(0.88, 1.18, fuller))      # a vessel sounds higher the fuller it gets
	s.pour(lip + Vector3.UP * 0.001, speed, rate, float(v.card.get("mouth", 0.006)) if h.by_spout(tip, to_spout) else h.brim.x * lerpf(0.22, 0.62, full), across, dt)
	if _mine(v):
		var to := goal
		var had := b.amount()
		var what := b.take(rate * dt)
		var real := bits.of_things(v.id)
		if b.bits or real:                                       # pieces go over with it, the last ones at the end
			_loose[v.id] = float(_loose.get(v.id, 0.4)) + (b.pieces() + real.size()) * minf(1.0, rate * dt / maxf(had, 1.0)) * 1.1
			if _loose[v.id] >= 1.0:
				_loose[v.id] -= 1.0
				var k := _any_piece(b, real)
				what[k] = 1
				_lose_bits(v, to, {k: 1}, lip, speed)
		_send(v.id, to, what, b.heat)
		if o:
			_slopped[Vector2i(v.id, to)] = fposmod(-atan2(o[2].z, o[2].x), TAU)
		if to >= 0:
			_falling.append([0.16, to, what, b.heat])


## a wave goes over the rim: the soup rises there, and drops fly
func _throw(v: Item, way: Vector3, speed: Vector3, ml: float) -> void:
	_over_there[v.id] = way
	if ml < 3.0 or not tops.has(v.id):
		return
	tops[v.id].throw_over(Vector2(way.x, way.z))
	var h := Hollow.of(v)
	var c := _looks(v)
	for i in clampi(int(ml / 7.0), 3, 11):
		var out := way.rotated(Vector3.UP, _rng.randfn(0.0, 0.32))
		drops.drop(v.global_position + out * h.brim.x + v.global_basis.y * (h.brim.y + 0.006),
				out * _rng.randf_range(0.10, 0.55) + speed * _rng.randf_range(0.4, 1.1) + Vector3.UP * _rng.randf_range(0.3, 1.15), _rng.randf_range(0.0032, 0.0078), c)


## something wet falls on hot coals
func _sizzle(at: Vector3, strong: float) -> void:
	if _hissed < 0.22:
		return
	_hissed = 0.0
	Sfx.play("hiss", at, 0.35 + 0.5 * strong)
	puff(at, 0.06, 0.8 + 1.0 * strong, 2.6)


func _any_piece(b: Brew, real: Array[int]) -> String:
	if real and _rng.randi() % (b.pieces() + real.size()) < real.size():
		return _name(real[_rng.randi() % real.size()])
	return b.bits.keys()[_rng.randi() % b.bits.size()]


## next to nothing liquid left in it, but pieces: turned over far enough, they fall out one by one
func _shake_out(v: Item, b: Brew, dt: float) -> void:
	if not v.being_tipped() or not _mine(v) or v.global_basis.y.angle_to(Vector3.UP) < 0.6 or _dipped.has(v.id) or _under.has(v.id):
		return
	var real := bits.of_things(v.id)
	if not (b.bits or real):
		return
	_loose[v.id] = float(_loose.get(v.id, 0.5)) + dt * 16.0
	if _loose[v.id] < 1.0:
		return
	_loose[v.id] = 0.0
	var l := lip_of(v)
	var what := {_any_piece(b, real): 1}
	var to := _goes_to(l[0], l[1], v)
	_send(v.id, to, what, b.heat)
	_lose_bits(v, to, what, l[0], l[1])
	if to >= 0:
		_falling.append([0.16, to, what, b.heat])


## the lowest point of the rim: [place, how fast it runs over there, along the rim]
func lip_of(v: Item, full := 0.6) -> Array:
	var h := Hollow.of(v)
	var up := v.global_basis.y.normalized()
	var low := v.global_basis.inverse() * Vector3.DOWN
	low.y = 0.0
	low = low.normalized() if low.length() > 0.02 else Vector3.RIGHT
	var out := Vector3(up.x, 0, up.z).normalized()
	if h.by_spout(up.angle_to(Vector3.UP), h.way(v)):        # a thin stream that shoots out a little
		var along := v.global_basis * Vector3(h.spout.x, 0, h.spout.z).normalized()
		var flat := Vector3(along.x, 0, along.z).normalized()
		return [v.global_transform * h.spout, (flat * 0.85 + Vector3.UP * minf(along.y, 0.0) * 0.5) * lerpf(0.10, 0.34, full), flat.cross(Vector3.UP)]
	if _over_there.has(v.id) and up.y > 0.93:                # it stands upright: over there a wave went over
		out = _over_there[v.id]
		low = (v.global_basis.inverse() * out * Vector3(1, 0, 1)).normalized()
	return [v.global_transform * (low * h.brim.x + Vector3.UP * h.brim.y), (out * 0.75 + up * 0.25) * lerpf(0.16, 0.46, full),
		(v.global_basis * low.cross(Vector3.UP)).normalized()]


func bit_lands(at: Vector3, u: Dictionary) -> void:
	if u.has("surface"):
		var t: Surface = u.surface
		t.ring(t.spot(at), 0.05)
		drops.splash(at, _looks(u.item), 0.45, 0.010)
	sounds.shot("plop" if u.has("surface") else "drip", at, 0.22, 1.35)


## which vessel it runs into: the first one whose opening it falls through on its way down, also one that somebody holds in the air
func _goes_to(lip: Vector3, speed: Vector3, from: Item) -> int:
	under(lip, from)                                         # so that _open is up to date
	var soon := INF
	var to := -1
	for o: Array in _open:
		var v: Item = o[3]
		if v == from or lip.y < v.global_position.y - 0.02:
			continue
		var fall := maxf(0.0, lip.y - v.global_position.y - Hollow.of(v).brim.y)
		var t := (speed.y + sqrt(speed.y * speed.y + 19.6 * fall)) / 9.8 if fall > 0.0 else 0.0
		var x: float = lip.x + speed.x * t - o[0]
		var z: float = lip.z + speed.z * t - o[1]
		if t < soon and x * x + z * z < o[2]:
			soon = t
			to = v.id
	return to


## the last of it: single drops from the lip
func _dribble(v: Item, b: Brew, lip: Vector3, rate: float, dt: float) -> void:
	var left: float = _drip.get(v.id, 0.4)
	left -= dt
	if v.card.has("spout") and left > 0.4:                   # a spout that was pouring and comes up again keeps its last drops
		left = 0.0
	if rate > 0.0:
		left = maxf(left, 0.3)
	if left <= 0.0:
		_drip.erase(v.id)
		return
	_drip[v.id] = left
	if _rng.randf() < dt * (4.0 + 9.0 * left):
		drops.drop(lip, Vector3(0, -0.05, 0), _rng.randf_range(0.0032, 0.0050), _looks(v) if b.thin().is_equal_approx(b.colour()) else b.thin())
		if _mine(v) and rate > 0.0:
			var u := under(lip, v)
			var to: int = u.item.id if u.has("item") else -1
			var what := b.take(minf(1.2, b.amount()))
			_send(v.id, to, what, b.heat)
			if to >= 0:
				_falling.append([0.16, to, what, b.heat])


## what a falling drop meets: soup, a bowl, the board, the table, the ground
func under(p: Vector3, but: Item) -> Dictionary:
	var now := Engine.get_process_frames()
	if now != _open_at:
		_open_at = now
		_open.clear()
		for v in _vessels:
			if not v.card.has("dips") and v.global_basis.y.y >= 0.8 and not v.has_meta("shut"):      # shut: something sits on it like a lid
				var r := Hollow.of(v).brim.x + 0.004
				_open.append([v.global_position.x, v.global_position.z, r * r, v])
		_open.sort_custom(func(a: Array, b: Array) -> bool: return a[3].global_position.y > b[3].global_position.y)      # the upper one of two plates that stand in each other
	for o: Array in _open:
		var x: float = p.x - o[0]
		var z: float = p.z - o[1]
		if x * x + z * z < o[2]:
			var v: Item = o[3]
			var y := v.global_position.y
			if v == but or p.y < y - 0.02:
				continue
			if brews[v.id].amount() > 3.0 and tops.has(v.id) and tops[v.id].visible:
				return {y = tops[v.id].high, item = v, surface = tops[v.id]}
			var floor_ := {y = y + Hollow.of(v).bottom + 0.002, item = v}
			if v.card.has("pool"):                             # its owner shows what is wet in there
				floor_.clean = true
			return floor_
	var on := kitchen.table_at(Vector2(p.x, p.z))
	if on.gap(Vector2(p.x, p.z)) == 0.0 and p.y > on.top - 0.03:
		var coals := embers.high(p) if on.spot == "" else 0.0
		for f in _fires:
			if f.has_method("high") and f.high(p) > 0.0:
				return {y = on.top + f.high(p), hot = true, fire = f}
		return {y = on.top + coals, hot = true} if coals > 0.0 else {y = on.top}
	var pool := water_at(p)
	if pool > -INF:
		return {y = pool, pool = true}
	for f: Vector3 in [Clearing.FIRE, Clearing.CAMP]:
		if Vector2(p.x - f.x, p.z - f.z).length() < 0.34 and (f == Clearing.CAMP or Clearing.fire_power() > 0.1):
			return {y = f.y + 0.10, hot = true}
	return {y = Clearing.high(Vector2(p.x, p.z))}


## rice and lentils that went beside lie there for a while
## what most of that is that swims in it, if it is so big that one sees them fall one by one: chickpeas, peas. Else ""
func _mostly_balls(b: Brew) -> String:
	var all := b.swim_ml()
	for k: String in ["chickpeas", "peas"]:
		if all > 1.0 and b.grams_of(k) / Brew.DENSE + b.water_in(k) > all * 0.5 and b.done_of(k) < (1.7 if k == "chickpeas" else 1.3):
			return k
	return ""


func _balls_fall(v: Item, lip: Vector3, speed: Vector3, ml: float, wide: Vector3) -> void:
	var g := Grains.at(kitchen)
	if g == null:
		return
	var kind := _mostly_balls(brews[v.id])
	var r: float = Balls.KINDS[kind].r
	_balls_due = minf(_balls_due + ml / (float(Balls.KINDS[kind].ml) * 0.7), 9.0)
	while _balls_due >= 1.0:
		_balls_due -= 1.0
		var p := lip + wide * _rng.randf_range(-0.5, 0.5) + Vector3.UP * r * _rng.randf_range(0.0, 1.2)
		var q := speed + Vector3(_rng.randfn(0, 0.03), _rng.randfn(0, 0.04), _rng.randfn(0, 0.03))
		var u := under(p, v)
		var t := Balls.lasts(q.y, p.y - float(u.y))
		u = under(p + Vector3(q.x, 0, q.z) * t, v)
		var wet := u.has("surface") or u.has("pool")
		t = g.singles[kind].fling(p, q, maxf(p.y - float(u.y) - r * 0.6, 0.0), Balls.colour(kind, brews[v.id].done_of(kind), _rng.randf()), (g._sinks(u.item) if u.has("item") else GrainRain.WET) if wet else 0.15 if u.has("item") else Grains.LIES * _rng.randf_range(0.6, 1.2))
		if wet and u.has("item") and _rng.randf() < 0.3:
			g.plop_later(t, p + Vector3(q.x, 0, q.z) * t, u.item, 0.25)


var _balls_due := 0.0


func _stay_there(b: Brew, at: Vector3, ml: float) -> void:
	var g := Grains.at(kitchen)
	var some := ml * b.swim_ml() / maxf(b.amount(), 1.0)
	if g and some > 0.0 and not _mostly_balls(b):            # those have fallen there themselves
		g.rain.pour(some * 0.7, at + Vector3.UP * 0.012, Vector3.ZERO, Vector3(0.016, 0.0, 0.016), 0.012, Swarm.colours(b), Grains.LIES)


func _land(from: Item, at: Vector3, speed: Vector3, ml: float) -> void:
	var u := under(at, from)
	if u.has("item"):
		_fell_at[u.item.id] = at
	if brews[from.id].amount() > 0.1:
		_last_colour[from.id] = _looks(from)
		_last_tint[from.id] = brews[from.id].tint()
	var c: Color = _last_colour.get(from.id, WATER)
	var strong := clampf(ml / Stream.BEAT / 200.0, 0.1, 1.6)
	for p in kitchen.parts:                                  # a pizza, a roast: what is poured over them stays there
		if p.has_method("takes_pour") and p.takes_pour(from, at, ml, c):
			if _rng.randf() < 0.3:
				drops.splash(at + Vector3.UP * 0.012, c, 0.12 * strong, 0.012)
			return
	if u.has("item"):
		fell[u.item.id] = speed.y * speed.y / 19.6
	if u.has("pool"):
		if _ringed > 0.10:
			_ringed = 0.0
			_touch(at, 0.3 + 0.4 * strong)
			drops.splash(at + Vector3.UP * 0.003, c, 0.4 * strong)
			sounds.shot("drip", at, 0.3 * strong, 0.8)
		return
	if u.has("hot"):
		if not (u.has("fire") and u.fire.wetted(at, ml)):
			_sizzle(at, strong)
		return
	if not u.has("item"):
		drops.spill(at, c, ml)
		_stay_there(brews[from.id], at, ml)
		if _ringed > 0.35:
			_ringed = 0.0
			sounds.shot("spill", at, 0.35 * strong)
		if _rng.randf() < 0.3:
			drops.splash(at + Vector3.UP * 0.002, c, (0.4 if Item.near_ground(at, 0.5) else 0.15) * strong, 0.012 + 0.03 * strong)
		return
	if not u.has("surface"):
		if _rng.randf() < 0.25:
			drops.splash(at + Vector3.UP * 0.004, c, 0.2 * strong, 0.012, clampf(Hollow.of(u.item).brim.x * 14.0, 0.36, 1.0))
		return
	var top: Surface = u.surface
	var p := top.spot(at).limit_length(0.92)
	var size := 0.010 / top.wide
	if _ringed > 0.07:
		_ringed = 0.0
		top.ring(p, (0.05 + 0.05 * strong) * minf(1.0, 0.09 / top.wide + 0.35))
		if _rng.randf() < 0.7:
			drops.splash(at + Vector3.UP * 0.003, c, 0.25 + 0.25 * strong, 0.012 if top.wide > 0.04 else 0.004, clampf(top.wide * 14.0, 0.36, 1.0))
	var f := top.flow
	if f:
		var side := Vector2(speed.x, speed.z) / top.wide
		var q := p + Vector2(_rng.randfn(0, 1), _rng.randfn(0, 1)) * size * 0.8
		var dye := c
		var b: Brew = brews[u.item.id]
		var weak := clampf(1.0 - float(_last_tint.get(from.id, 1.0)) / maxf(b.tint(), 0.1), 0.0, 1.0)
		if weak > 0.0:                                       # water in soup: only a paler, clearer patch
			dye = c.lerp(b.colour().lightened(0.16), weak)
		f.drop(q, size * _rng.randf_range(1.2, 2.4) * (0.7 + 0.5 * strong), dye, 0.85)
		top.froths(p, strong)
		f.wells[Flow.WELLS - 1] = Vector4(p.x + side.x * 0.02, p.y + side.y * 0.02, 3.0 * strong, 0.14 + size)
		if _rng.randf() < 0.25:
			_bubbles_of(u.item).froth(p, 1, 0.10)


var fell := {}                   # vessel id -> how far the last stream into it fell, metres
var _fell_at := {}               # vessel id -> where the last stream hit it
var _last_colour := {}
var _last_tint := {}


func _drop_in(p: Vector3, u: Dictionary) -> void:
	if u.has("hot"):
		_sizzle(p, 0.15)
		return
	if _rng.randf() < 0.5:
		sounds.shot("drip", p, 0.30 if u.has("surface") else 0.14)
	if u.has("surface"):
		var t: Surface = u.surface
		t.ring(t.spot(p), 0.014 * minf(1.0, 0.09 / t.wide + 0.3))


# ---------------------------------------------------------------- the ladle

## on the bottom of a pot with little in it: it scoops there what there is
func _scrapes(l: Item, v: Item) -> bool:
	return v.global_basis.y.y > 0.9 and l.global_position.y - l.deep() - (v.global_position.y + Hollow.of(v).bottom) < 0.022


func _dip(l: Item, dt: float) -> void:
	var p := l.global_position
	if l.holders.is_empty() and not _dipped.has(l.id) and _spoon.has(l.id) and _spoon[l.id][2] == null and p.distance_squared_to(_spoon[l.id][0]) < 1e-8:
		return                                                # it hangs or lies somewhere
	var v: Item = null
	var top: Surface = null
	for o in _vessels:
		if absf(o.global_position.x - p.x) > 0.6 or absf(o.global_position.z - p.z) > 0.6:
			continue
		if o != l and not o.card.has("dips") and tops.has(o.id) and tops[o.id].visible and Hollow.of(o).brim.x > Hollow.of(l).brim.x:      # it doesn't fit into a jug it only passes
			var d := Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length()
			if d < Hollow.of(o).brim.x and p.y > o.global_position.y - 0.01 and p.y - (0.045 if _scrapes(l, o) else 0.018) < tops[o.id].high:
				v = o
				top = tops[o.id]
		elif o != l and o.card.has("pool") and brews[o.id].amount() > 20.0 and (_dipped.has(l.id) or brews[l.id].amount() < 20.0 and bits.of_things(l.id).is_empty()) and Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < Hollow.of(o).brim.x - 0.02 and _scrapes(l, o):      # the sauce in a pan is drawn in another way
			v = o
	# it takes the soup along
	var was: Array = _spoon.get(l.id, [p, Vector3.ZERO, null])
	var vel := ((p - (was[0] as Vector3)) / maxf(dt, 0.001)).limit_length(3.0)
	vel = (was[1] as Vector3).lerp(vel, 1.0 - exp(-24.0 * dt))
	if was[2] and was[2] != v and is_instance_valid(was[2]) and flows.has(was[2].id):
		flows[was[2].id].leave(l.id)
	_spoon[l.id] = [p, vel, v]
	if v and flows.has(v.id):
		flows[v.id].push(top.spot(p), Vector2(vel.x, vel.z) / top.wide, dt, l.id)
		var quick := Vector2(vel.x, vel.z).length()
		if quick > 0.04:
			var stiff := smoothstep(0.3, 0.7, brews[v.id].thick())
			sounds.keep("stir", v.id, p, clampf(quick * 0.9, 0.0, 0.8) * (1.0 - stiff), clampf(0.78 + quick * 0.28, 0.75, 1.15) * float(l.card.get("deep", 1.0)))
			sounds.keep("mush", v.id, p, clampf(quick * 0.9, 0.0, 0.7) * stiff, clampf(0.8 + quick * 0.2, 0.8, 1.1) * float(l.card.get("deep", 1.0)))
	# under: it gives back what it had. Out again: it comes up full
	var in_soup: bool = v != null and (top != null and p.y + 0.010 < top.high or _scrapes(l, v))
	if in_soup and not _dipped.has(l.id):
		_dipped[l.id] = v.id
		if top:
			top.ring(top.spot(p), 0.08)
		sounds.shot("plop", p, 0.35, 0.8)
		var real := bits.of_things(l.id)
		if _mine(l) and (not brews[l.id].empty() or brews[l.id].bits or real):
			var back := brews[l.id].take(9999.0).merged(brews[l.id].bits) as Dictionary
			for id in real:
				back[_name(id)] = 1
			_pass(l.id, v.id, back, brews[l.id].heat)
	elif _dipped.has(l.id) and not in_soup:
		var from: int = _dipped[l.id]
		_dipped.erase(l.id)
		_drip[l.id] = 1.1
		if tops.has(from):
			tops[from].ring(tops[from].spot(p), 0.07)
		if _mine(l) and l.global_basis.y.y > 0.45:
			var b: Brew = brews[from]
			var full := minf(Hollow.of(l).room * minf(0.94, b.amount() / 1200.0 + 0.2), b.amount())       # the last of it is hard to get
			_calm[l.id] = 0.45
			var real := bits.things_near(kitchen.thing(from), p, 4, Hollow.of(l).brim.x)      # your own pieces first
			var some := b.pieces() * full / maxf(b.amount(), 1.0) * 1.35
			var n := clampi(int(some + _rng.randf()), 0, 5 - real.size())
			var what := b.take(full).merged(bits.near(kitchen.thing(from), p, n, b)) as Dictionary
			for id in real:
				what[_name(id)] = 1
			_pass(from, l.id, what, b.heat)
			if kitchen.thing(from).card.has("pool"):
				_up_from_pan(kitchen.thing(from), l, b.heat)


## The small pieces that lie in the sauce where the ladle goes through come along. Whoever holds the ladle says so
func _up_from_pan(pan: Item, l: Item, degrees: float) -> void:
	var fry := kitchen.get_node_or_null("Frying") as Frying
	if fry == null or not fry.pans.has(pan.id):
		return
	var some: Array[Item] = []
	for b: Tumble.Bit in fry.pans[pan.id].bits:
		var o := kitchen.thing(b.id)
		if o is Food and o.wide() < Hollow.of(l).brim.x and Vector2(b.at.origin.x - l.global_position.x, b.at.origin.z - l.global_position.z).length() < 0.085:
			some.append(o)
	some.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_squared_to(l.global_position) < b.global_position.distance_squared_to(l.global_position))
	var space: float = Hollow.of(l).room * 1.3 - brews[l.id].amount()
	for o in some.slice(0, 6):
		var big := (o as Food).volume() * 1e6
		if big > space:
			continue
		space -= big
		fry.spoon_up(pan, o, l)
		_go(o.id, l.id)
		_send(HAND, l.id, {_name(o.id): 1}, degrees)


## a spoon that takes nothing out: what it goes through it only stirs. Everybody sees that from where it is
func _goes_round(l: Item, dt: float) -> void:
	var was: Array = _spoon.get(l.id, [])
	if l.holders.is_empty():
		if was:
			if was[2] and is_instance_valid(was[2]) and flows.has(was[2].id):
				flows[was[2].id].leave(l.id)
			_spoon.erase(l.id)
		return
	var p := l.global_position
	var v: Item = null
	for o in _vessels:
		if tops.has(o.id) and tops[o.id].visible and not o.card.has("dips") and absf(o.global_position.x - p.x) < 0.5:
			if Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < Hollow.of(o).brim.x and p.y > o.global_position.y - 0.01 and p.y - 0.006 < tops[o.id].high:
				v = o
	var vel := ((p - (was[0] as Vector3)) / maxf(dt, 0.001)).limit_length(3.0) if was else Vector3.ZERO
	vel = (was[1] as Vector3).lerp(vel, 1.0 - exp(-24.0 * dt)) if was else vel
	if was and was[2] and was[2] != v and is_instance_valid(was[2]) and flows.has(was[2].id):
		flows[was[2].id].leave(l.id)
	_spoon[l.id] = [p, vel, v]
	if v and flows.has(v.id):
		flows[v.id].push(tops[v.id].spot(p), Vector2(vel.x, vel.z) / tops[v.id].wide, dt, l.id)
		var quick := Vector2(vel.x, vel.z).length()
		if quick > 0.04:
			var stiff := smoothstep(0.3, 0.7, brews[v.id].thick())
			sounds.keep("stir", v.id, p, clampf(quick * 0.9, 0.0, 0.7) * (1.0 - stiff), clampf(0.9 + quick * 0.28, 0.85, 1.25))
			sounds.keep("mush", v.id, p, clampf(quick * 0.9, 0.0, 0.6) * stiff, clampf(0.9 + quick * 0.2, 0.9, 1.2))


# ---------------------------------------------------------------- water from the stream

## How high the water stands at this place, -INF: there is none. The place has the water, as nodes in the group "water":
##   water_at(p) -> float         the same for everybody
##   touched(p, strength)         something moves in it: rings
func water_at(p: Vector3) -> float:
	var y := -INF
	for n in get_tree().get_nodes_in_group("water"):
		y = maxf(y, n.water_at(p))
	return y


func _touch(p: Vector3, strength: float) -> void:
	for n in get_tree().get_nodes_in_group("water"):
		if n.has_method("touched") and n.water_at(p) > -INF:
			n.touched(p, strength)


## the pot of soup it is held over, or in, if it goes in there
func _pot_under(v: Item, lip: Vector3) -> Item:
	if v.holders.is_empty() or v.card.has("dips"):
		return null
	var p := v.global_position
	for o in _vessels:
		if o == v or o.card.has("dips") or not tops.has(o.id) or not tops[o.id].visible or p.y < o.global_position.y - 0.05:
			continue
		var r := Hollow.of(o).brim.x
		if r > v.round_part() + 0.02 and Vector2(lip.x - o.global_position.x, lip.z - o.global_position.z).length() < r and Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < r:
			return o
	return null


## Whatever is dipped in with its lip under the water, or under the soup in a big pot, fills up. Its holder says how much, everybody sees it
func _fetch(v: Item, dt: float) -> void:
	var h := Hollow.of(v)
	var b: Brew = brews[v.id]
	var lip: Vector3 = lip_of(v)[0]
	var pot := _pot_under(v, lip)
	var y: float = tops[pot.id].high if pot else water_at(lip)
	var c: Color = brews[pot.id].colour() if pot else WATER
	var at := Vector3(v.global_position.x, y, v.global_position.z)
	var wet_side := v.global_position.y - v.deep() < y                     # its foot is in there, or more of it
	if wet_side:
		var go: Vector3 = (v.global_position - (_was_wet.get(v.id, v.global_position) as Vector3)) / maxf(dt, 0.001)
		if not _runs_off.has(v.id):
			_moves(pot, at, 0.7)
			sounds.shot("dip", at, 0.55, clampf(1.25 - h.brim.x * 2.5, 0.85, 1.2))
			for i in 5:
				var a := _rng.randf() * TAU
				drops.splash(at + Vector3(cos(a), 0, sin(a)) * h.brim.x * 1.1, c, 0.45, 0.012)
			go = Vector3.ZERO
		_runs_off[v.id] = 2.2
		_wet_with[v.id] = c
		_was_wet[v.id] = v.global_position
		_rings += dt * clampf(0.6 + go.length() * 7.0, 0.0, 6.0)
		if _rings > 1.0:
			_rings = 0.0
			_moves(pot, at, clampf(0.12 + go.length() * 0.8, 0.0, 0.8))
		if pot and flows.has(pot.id):
			var top: Surface = tops[pot.id]
			flows[pot.id].push(top.spot(at), Vector2(go.x, go.z).limit_length(1.0) / top.wide, dt, v.id)
	elif _runs_off.has(v.id):                                # out again: it runs off its outside
		var left: float = _runs_off[v.id] - dt
		_runs_off[v.id] = left
		if left <= 0.0:
			_runs_off.erase(v.id)
		elif _rng.randf() < dt * 26.0 * left * left / 4.0:
			var a := _rng.randf() * TAU
			var foot := v.global_transform * Vector3(cos(a) * h.brim.x * 0.86, 0.004 - v.deep(), sin(a) * h.brim.x * 0.86)
			drops.drop(foot, Vector3(0, -0.1, 0), _rng.randf_range(0.0026, 0.0046), _wet_with.get(v.id, WATER))
	var deep := y - lip.y
	if deep < 0.002:
		if _under.has(v.id):
			_under.erase(v.id)
			_calm[v.id] = 0.8 if _in_pot.has(v.id) else 0.12       # out of a shallow pot it comes up on its side
			if flows.has(_in_pot.get(v.id, -1)):
				flows[_in_pot[v.id]].leave(v.id)
			_in_pot.erase(v.id)
		return
	_under[v.id] = deep
	if pot:
		_in_pot[v.id] = pot.id
	var tip := v.global_basis.y.angle_to(Vector3.UP)
	var all_under := 1.0 if pot else clampf(deep / maxf(2.0 * h.brim.x * sin(tip), 0.004), 0.0, 1.0)      # a pot is narrow: be kind
	var goal := minf(lerpf(h.keeps(tip), h.room, all_under) * 0.97, h.room * h.fit) - b.amount() - _taken(v, h, b.amount())
	var fast := maxf(clampf(h.brim.x * h.brim.x * 2.6e5, 420.0, 3400.0), h.room / 1.8) * clampf(0.35 + deep / 0.03, 0.0, 1.0)
	if pot == null and (goal > 2.0 and (b.bits or bits.of_things(v.id)) or b.amount() > b.parts.get("water", 0.0) + 1.0 or b.melted):
		_wash(v, b, minf(b.amount(), fast * 0.8 * dt))
	if goal > 1.0:
		var full := b.amount() / h.room
		sounds.keep("fill", v.id, lip, 0.85, lerpf(0.86, 1.22, full) * clampf(1.2 - h.brim.x * 1.6, 0.9, 1.15))
		if _rng.randf() < dt * 9.0:
			drops.splash(Vector3(lip.x, y, lip.z), c, 0.25, h.brim.x * 0.3)
		if _mine(v):
			var ml := minf(goal, fast * dt)
			if pot:
				_gulp(pot, v, ml, lip)
			else:
				_arrive(v.id, {water = ml}, COLD)
				_send(POOL, v.id, {water = ml}, COLD)


## something moves in the pool, or in this pot
func _moves(pot: Item, at: Vector3, strength: float) -> void:
	if pot:
		tops[pot.id].ring(tops[pot.id].spot(at), 0.16 * strength)
	else:
		_touch(at, strength)


## so much soup runs from the pot into what is dipped in there, and its share of the pieces with it
func _gulp(pot: Item, v: Item, ml: float, lip: Vector3) -> void:
	var b: Brew = brews[pot.id]
	var had := b.amount()
	ml = minf(ml, had)
	if ml < 0.01:
		return
	var due := float(_loose.get(v.id, 0.5)) + (b.pieces() + bits.of_things(pot.id).size()) * ml / had * 1.1
	var n := int(due)
	_loose[v.id] = due - n
	var what := b.take(ml)
	top_of(v)
	if n > 0:
		var real := bits.things_near(pot, lip, n, v.round_part() * 1.6, Hollow.of(v).room * 0.45 - bits.bulk(v.id))
		what.merge(bits.near(pot, lip, n - real.size(), b))
		for id in real:
			what[_name(id)] = 1
		_lose_bits(pot, v.id, what, lip)
	_arrive(v.id, what, b.heat)
	_send(pot.id, v.id, what, b.heat)
	_quiet[Vector2i(pot.id, v.id)] = true


## A jug on the table fills up again by itself while nobody uses it. One that somebody filled with something else stays as it is
func _refill(dt: float) -> void:
	_tapped += dt
	if not _tapping and _tapped < NAP:                       # all are full: a look now and then will do
		return
	dt = _tapped
	_tapped = 0.0
	_tapping = false
	for id: int in _own:
		var v := kitchen.thing(id)
		if v == null or Stock.runs_out(v):
			continue
		var stands := v.holders.is_empty() and v.inside == null and v.global_basis.y.y > 0.98 and absf(v.global_position.y - kitchen.top_at(Vector2(v.global_position.x, v.global_position.z))) < 0.06
		_stood[id] = float(_stood.get(id, 0.0)) + dt if stands else 0.0
		if _stood[id] < 2.0:
			continue
		var b: Brew = brews[id]
		var due := {}
		var own := 0.0
		for k: String in _own[id]:
			own += float(b.parts.get(k, 0.0))
			due[k] = minf(float(_own[id][k]) - float(b.parts.get(k, 0.0)), REFILL * dt)
		if b.amount() - own > 30.0 or b.pieces() > 0 or bits.of_things(id) or Brew.amount_of(due) < 0.01:
			continue
		_tapping = true
		_arrive(id, due, 18.0)
		_send(POOL, id, due, 18.0)


## what was in there before is washed out
func _wash(v: Item, b: Brew, ml: float) -> void:
	if not _mine(v):
		return
	var old: float = b.amount() - b.parts.get("water", 0.0)         # the old goes first, the water stays
	var gone := {}
	for p: String in b.parts:
		if p != "water":
			gone[p] = float(b.parts[p]) * minf(1.0, ml / maxf(old, 0.01))
	for p: String in b.melted:
		gone[p] = float(b.melted[p]) * minf(1.0, ml / maxf(b.amount() * 0.25, 0.01))
	if gone:
		if _rng.randf() < ml * 0.02:                         # and is seen going: a cloud of its colour at the lip
			drops.splash(lip_of(v)[0], _looks(v), 0.3, Hollow.of(v).brim.x * 0.4)
		b.add(gone, b.heat, -1.0)
		_send(v.id, -2, gone, b.heat)
	var real := bits.of_things(v.id)
	if (b.bits or real) and b.amount() - b.parts.get("water", 0.0) < 40.0:
		var rest := b.bits.duplicate()
		for id in real:
			rest[_name(id)] = 1
		_send(v.id, -2, rest, b.heat)
		_lose_bits(v, -2, rest, v.global_position)


const WATER := Color(0.60, 0.68, 0.66)
var _was_wet := {}
var _rings := 0.0


## without a stream, at once
func _pass(from: int, to: int, what: Dictionary, degrees: float) -> void:
	if what.is_empty():
		return
	_changed = true
	_lose_bits(kitchen.thing(from), to, what, kitchen.thing(from).global_position)
	_arrive(to, what, degrees)
	_say_move(from, to, what, degrees, 0.0)


# ---------------------------------------------------------------- what swims in it

func _physics_process(dt: float) -> void:
	if Engine.get_physics_frames() % 4 == 0:
		_who_swims()
	for id: int in _bobs:
		var o := kitchen.thing(id)
		var v := kitchen.thing(_bobs[id])
		if o and v and o.mine() and o.holders.is_empty() and o.inside == null and tops.has(v.id):
			_float(o, v, dt)
	if Engine.get_physics_frames() % 60 == 7:
		_look_for_lost()
	if kitchen.host():
		_give += dt
		if _give > 0.4:
			_cook(_give)
			_give = 0.0


## Things may be taken away at any time, and the news of a cut may come later than the news that its pieces swim.
## So a number that belongs to nothing is only forgotten after a while
func _look_for_lost() -> void:
	var now := {}
	for m: Dictionary in [_swims, _given]:
		for id: int in m:
			if kitchen.thing(id) == null:
				now[id] = int(_lost.get(id, 0)) + 1
	for id: int in now.keys():
		if now[id] > 6:
			_swims.erase(id)
			_given.erase(id)
			bits.let_go(id)
			now.erase(id)
	_lost = now


const SQUARES := 3.0                                          # to a metre

## what has fallen into a soup? Food swims from then on without any physics (Bits moves it, and a hundred pieces cost next to nothing)
func _who_swims() -> void:
	for id: int in _swims.keys():                            # by number: cut pieces come and go
		var o := kitchen.thing(id)
		if o == null:                                        # not cut yet here, or gone for good
			bits.let_go(id)
		elif o.holders:                                      # somebody was quicker
			_free(id)
		elif not o.afloat:
			_go(id, _swims[id])
	var loose := {}                                          # squares of the ground plan -> what lies there
	for o: Item in kitchen.free_ones():
		if o.holders.is_empty() and o.inside == null and not o.freeze and not brews.has(o.id) and not o.card.has("covers"):
			var k := Vector2i((Vector2(o.position.x, o.position.z) * SQUARES).floor())
			if loose.has(k):
				loose[k].append(o)
			else:
				loose[k] = [o]
	var now := {}
	for v in _vessels:
		if not is_instance_valid(v) or v.card.has("dips") or v.being_tipped() or not tops.has(v.id):
			continue
		var dry := not wet(v)
		if dry and v.wide() < 0.10:                          # no ladle stands in a bowl
			continue
		var top: Surface = tops[v.id]
		var r := v.wide() + 0.05
		var mid := Vector2(v.global_position.x, v.global_position.z)
		var from := Vector2i(((mid - Vector2.ONE * r) * SQUARES).floor())
		var to := Vector2i(((mid + Vector2.ONE * r) * SQUARES).floor())
		var near: Array[Item] = []
		for kx in range(from.x, to.x + 1):
			for kz in range(from.y, to.y + 1):
				if loose.has(Vector2i(kx, kz)):
					near.append_array(loose[Vector2i(kx, kz)])
		var bowls: Array[Item] = []                          # that stand in this pot
		for w in _vessels if near and not dry else []:
			if is_instance_valid(w) and w != v and w.holders.is_empty() and _stands_within(w, v):
				bowls.append(w)
		for o in near:
			var p := o.global_position
			if bowls.any(func(w: Item) -> bool: return kitchen._lies_in(w, o)):      # it lies in a bowl that stands in this pot
				continue
			if (dry or p.y > top.high) and o is Food and not _slipping.has(o.id) and Vector2(p.x - mid.x, p.z - mid.y).length() < v.round_part():      # it must not end up dry on the ladle that stands in there
				var lies := _on_ladle(o)
				if lies or not dry:
					_slipping[o.id] = true
					_apart(o, true)
				if lies:
					o.sleeping = false
			if dry:
				continue
			if p.y > top.high + 0.10 or absf(p.x - v.global_position.x) > r or absf(p.z - v.global_position.z) > r \
					or p.y > top.high + 0.004 and not _stands_in(o, top.high, v.wide() * 2.0) or not kitchen._lies_in(v, o):
				continue
			if o.card.get("food", false) and not o is Dough:
				_plop(o, v.id)
				_go(o.id, v.id)
				_send(HAND, v.id, {_name(o.id): 1}, 20.0)
				continue
			if o is Dough and o.mine() and not (o as Dough).taken() and brews[v.id].heat > 75.0 and brews[v.id].amount() > 50.0:      # from then on it is a food that boils or fries, see Turnovers
				(kitchen.get_node("Bakery/Turnovers") as Turnovers).let_in(o)
				continue
			now[o.id] = v.id
			if not _bobs.has(o.id):
				_apart(o, true)
				_plop(o, v.id)
	for id: int in _bobs:
		if not now.has(id) and kitchen.thing(id):
			kitchen.thing(id).gravity_scale = 1.0
			_apart(kitchen.thing(id), false)
	_bobs = now
	for id: int in _slipping.keys():
		var o := kitchen.thing(id)
		if o == null or not o.afloat and (o.holders or o.sleeping):      # it went somewhere else
			_slipping.erase(id)
			if o:
				_apart(o, false)


var _slipping := {}                                       # food on its way down into a pot


## it came to rest on a ladle that stands in a pot
func _on_ladle(o: Item) -> bool:
	for one: Variant in _vessels:
		if not is_instance_valid(one):                       # packed away in this very moment
			continue
		var l: Item = one
		if l.card.has("dips") and l.holders.is_empty():
			var d := o.global_position - l.global_position
			if d.y > 0.0 and d.y < 0.10 and Vector2(d.x, d.z).length() < l.wide() + 0.02:
				return true
	return false


## a big steak that came to rest leaning on the wall, its lower end in the soup, slides in as well. A whole carp is too long for that
func _stands_in(o: Item, high: float, room: float) -> bool:
	if not o is Food or o is Dough or o.linear_velocity.length_squared() > 0.01:
		return false
	var lump: Lump = o.lump
	for side: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var s := lump.along(side)
		if s.y - s.x > room:
			return false
	return o.global_position.y + lump.along(o.global_basis.inverse() * Vector3.UP).x < high - 0.012


## a small thing falls in there that is no piece of its own yet: rings, a splash and its sound
func plop_at(at: Vector3, home: int, hard: float, size: float, rings := true) -> void:
	if not tops.has(home) or kitchen.thing(home) == null:
		return
	var top: Surface = tops[home]
	top.rises = 1.2
	at.y = top.high
	if rings:                                                # too many at one place dig a hole
		top.ring(top.spot(at), 0.03 + 0.05 * hard)
	drops.splash(at, _looks(kitchen.thing(home)), hard, size)
	var now := Time.get_ticks_msec()
	if now - _plopped > 45:
		_plopped = now
		sounds.shot("plop", at, 0.25 + 0.4 * hard, _rng.randf_range(1.05, 1.3))


func _plop(o: Item, home: int) -> void:
	if not tops.has(home):
		return
	var top: Surface = tops[home]
	var at := Vector3(o.global_position.x, top.high, o.global_position.z)
	var hard := clampf(-o.pace().y * 0.5, 0.15, 1.0)
	top.ring(top.spot(at), 0.05 + 0.10 * hard)
	drops.splash(at, _looks(kitchen.thing(home)), hard, minf(o.wide(), 0.04) * 0.7)
	var now := Time.get_ticks_msec()
	if now - _plopped > 45:                                  # a whole board of pieces is a patter, not a bang
		_plopped = now
		sounds.shot("plop", at, 0.35 + 0.5 * hard, clampf(1.25 - o.wide() * 5.0, 0.75, 1.2))


var _plopped := 0


## What swims gives way to a ladle by the soup's own push. A ladle that comes to rest right on top of an onion must not shoot it out of the pot
func _apart(o: Item, on: bool) -> void:
	for l: Variant in _vessels:                              # one of them may just have been taken away
		if is_instance_valid(l) and l.card.has("dips") and l != o:
			if on:
				o.add_collision_exception_with(l)
			else:
				o.remove_collision_exception_with(l)


## it hangs in the soup a little under the top, and goes where the soup goes. Only its speed is set, the pot's wall is still a wall
func _float(o: Item, v: Item, dt: float) -> void:
	var top: Surface = tops[v.id]
	var box := o.skin.mesh.get_aabb() if o.skin and o.skin.mesh else AABB(Vector3.ZERO, Vector3.ONE * 0.03)
	var half := minf(minf(box.size.x, box.size.y), box.size.z) * 0.5
	var mid := o.global_transform * box.get_center()
	var p := top.spot(mid)
	var y := top.high + top.high_at(p, top.flow) * top.wide - half * 0.50
	var ground := v.global_position.y + Hollow.of(v).bottom + half
	var aground := y < ground + 0.003
	o.gravity_scale = 1.0 if aground else 0.0
	var go := Vector2.ZERO
	if top.flow:
		go = top.flow.at(p) * top.wide
		if p.length() > 0.7:                                 # not glued to the wall
			go -= p * 0.012
	for l: int in _spoon:                                    # it slides off the ladle
		var d := mid - (_spoon[l][0] as Vector3)
		var near := 0.035 + half
		d.y = 0.0
		if _dipped.get(l, -1) == v.id and d.length() < near:
			d = d.normalized() if d.length() > 0.002 else Vector3.RIGHT
			go += Vector2(d.x, d.z) * 0.22
	var grip := (1.0 - exp(-dt * 7.0)) * (0.35 if aground else 1.0)
	var u := o.linear_velocity
	u.x = lerpf(u.x, go.x, grip)
	u.z = lerpf(u.z, go.y, grip)
	if not aground:
		u.y = lerpf(u.y, clampf((y - mid.y) * 9.0, -0.5, 0.35), 1.0 - exp(-dt * 12.0))
	var goes := minf(go.length() * 9.0, 1.0)                 # it never turns by itself: only what the soup carries along turns a little
	var spin := Vector3(sin(o.id * 1.7) * 0.5, -top.flow.turn * 0.25 if top.flow else 0.0, cos(o.id * 2.3) * 0.5) * goes
	if top.flow and (top.flow.busy > 0.03 or go.length() > 0.004) or absf(y - mid.y) > 0.004:
		o.sleeping = false
	if not o.sleeping:
		o.linear_velocity = u.limit_length(1.3)
		o.angular_velocity = o.angular_velocity.lerp(spin, 1.0 - exp(-dt * 5.0))


## food in hot soup gives its colour away, bit by bit. Only the host works it out
func _cook(dt: float) -> void:
	stew.step(dt)
	fritters.step(dt)


## the juice alone doesn't say how well done it is: Morsels does, where there is one
func _show_done(id: int) -> void:
	var o := kitchen.thing(id)
	if o and o.has_method("set_cooked") and Morsels.at(kitchen) == null:
		o.call("set_cooked", _given[id])


## a piece is as well done as what it was cut from
func _new_piece(n: Node) -> void:
	if not n is Food or n.root == n.id:
		return
	var story: Array = kitchen.get_node("Cuts").pack()
	if not _given.has(n.id):                                 # a raw one is written down as well: who comes later must not guess
		_given[n.id] = _given.get(story[-1][0], 0.0) if story and story[-1][3] == n.id else 0.0
	if story and story[-1][3] == n.id and bits.things.has(story[-1][0]):      # it fell apart in the soup
		_refit.call_deferred(story[-1][0])
	if Morsels.at(kitchen) == null:
		n.call("set_cooked", _given[n.id])                   # the kitchen doesn't know its number yet


func _refit(id: int) -> void:
	if kitchen.thing(id):
		bits.refit(kitchen.thing(id))


@rpc("authority", "reliable", "call_remote", 5)
func _hear_juice(vessel: int, id: int, kind: String, ml: float) -> void:
	var o := kitchen.thing(id)
	if not brews.has(vessel) or o == null:
		return
	brews[vessel].add({kind: ml}, brews[vessel].heat)
	if kind == "mush":                                     # it is falling to pieces
		_given[id] = minf(float(_given.get(id, 1.0)) + ml / (o.mass * float(Stew.MUSH.get(Stew.name_of(o), 100.0))), 2.0)
		return
	_given[id] = minf(float(_given.get(id, 0.0)) + ml / (o.mass * JUICE), 1.0)
	if o.kind.begins_with("cut_"):                         # of today's cut the soup has as much as the meat in it
		brews[vessel].add({"~cut": Larder.cut_in(o.kind, ml / JUICE) * float(Larder.line(o.kind).gives)}, brews[vessel].heat)
	brews[vessel].enrich(ml * RICH * Broths.rich(kind))
	_show_done(id)
	if flows.has(vessel):
		# a cloud of its colour around it, as strong as its juice really is
		var juice: Dictionary = Brew.KINDS[kind]
		flows[vessel].drop(tops[vessel].spot(o.global_position), 0.06 + o.wide() / tops[vessel].wide * 0.6,
				brews[vessel].colour().lerp(juice.colour, 0.6), minf(ml * juice.tint * 0.005, 0.04))
