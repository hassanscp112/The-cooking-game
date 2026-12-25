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
const DRY_FROM := 1.0            # done over fire it begins to dry
const NEWS := Vector4(0.03, 0.03, 5.0, 1.5)      # so much more done, brown, warm and full is worth telling
const SLOW := Vector4(0.15, 0.10, 20.0, 1.5)     # in a pot everybody works it out alike, that has to be told only now and then

var kitchen: Kitchen
var all := {}                    # number -> Morsel
var now := 0.0                   # seconds since the kitchen opened; not the clock, so that tests can run fast
var _new := {}                   # what the friends have not heard of
var _tell := 0.0
var _step := 0.0
var _shown := {}                 # number -> how done it looks


static func at(k: Kitchen) -> Morsels:
	return k.get_node_or_null("Morsels") as Morsels


func _ready() -> void:
	kitchen.child_entered_tree.connect(_new_piece)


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
		_look(it, m)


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


## numbers of your own: done, brown, black, dry, fine, how, mix, heat (degrees)
func tell(it: Item, what: Dictionary) -> void:
	var m := _own(it)
	for k: String in what:
		if k == "heat":
			m.set_heat(what.heat, now)
		else:
			if k in ["fine", "how", "mix"] and m.get(k) != what[k]:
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


## how many millilitres it would drink now, lying in something, in so many seconds
func thirst(it: Item, dt: float) -> float:
	var l := Larder.line(it.kind)
	if l.soaks <= 0.0:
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
	return it.mass * 1000.0


func thickness(it: Item) -> float:
	var t: float = it.thin() if it is Food else 0.03
	return t * (1.0 - 0.7 * of(it).fine)


## the longest side, metres
func size(it: Item) -> float:
	if it is Food:
		var half: Vector3 = it.box()[0]
		return maxf(half.x, maxf(half.y, half.z)) * 2.0
	return it.wide() * 2.0


func bite(it: Item) -> Dictionary:
	return of(it).bite(it.kind, grams(it), size(it), now)


# ---------------------------------------------------------------- by itself

func _physics_process(dt: float) -> void:
	now += dt
	_step += dt
	if _step >= STEP:
		_in_pots(_step)
		_step = 0.0
	if not kitchen.host():
		_new.clear()
		return
	_tell += dt
	if _tell >= TELL:
		_tell = 0.0
		_say()


func _in_pots(dt: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null:
		return
	for it in kitchen.items:
		if not it.afloat or it.inside == null or not soups.brews.has(it.inside.id) or not it.card.get("food", false):
			continue                                         # a live fish in a bucket is no food yet
		var b: Brew = soups.brews[it.inside.id]
		var hot := Larder.boils(b.heat)
		if hot <= 0.0 and b.heat < Morsel.AIR + 5.0:
			continue
		var m := _own(it)
		m.done = Larder.cook(it.kind, m.done, thickness(it), hot, dt)
		m.how = "pot"
		m.gave = maxf(m.gave, float(Larder.line(it.kind).gives) * clampf(m.done, 0.0, 1.0))
		m.set_heat(lerpf(m.heat(now), b.heat, 1.0 - exp(-dt / 6.0)), now)
		_look(it, m, SLOW)


func _show(it: Item) -> void:
	var d := of(it).done
	if absf(d - float(_shown.get(it.id, 0.0))) < 0.01:
		return
	_shown[it.id] = d
	if it.has_method("set_cooked"):
		it.call("set_cooked", d)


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
	_show(n)


# ---------------------------------------------------------------- playing together

func _say() -> void:
	for id: int in all.keys():
		if kitchen.thing(id) == null:
			all.erase(id)
			_shown.erase(id)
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
	return out


func unpack(what: Dictionary) -> void:
	all.clear()
	_shown.clear()
	_hear(what)
	for it in kitchen.items:
		if it.has_method("set_cooked") and not all.has(it.id):
			it.call("set_cooked", 0.0)


func tidy() -> void:
	unpack({})
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_say_fresh.rpc()


@rpc("authority", "reliable", "call_remote", 5)
func _say_fresh() -> void:
	unpack({})
