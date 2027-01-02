extends "res://travelers/tests/whole_day.gd"
## Real amounts and fair prices? The stand-in cook of travelers/tests/whole_day.gd on a journey, whose soups eat the crates empty: each pot takes VEG vegetables (of
## what the camp has most of) and MEAT pieces of meat. Before a pot that can't be cooked any more, or early in the day when little is left, one of the cooks runs to the
## village with one basket and buys what is missing, out of the shops' real stock, and the farmer fills that again:
##   godot --headless --fixed-fps 20 res://stock/tests/days.tscn -- 2 170 6 14 COOKS DAYS      (the same numbers as there: day, seconds for a pot, bowls in it, seconds a bowl)
## With each pot it also uses what stands at the stations: EGGS eggs, one lump of butter, a pinch of three spices for each of its eaters. The coals glow all day.
## EGGS=4    eggs that go with one pot. 0: no stations in the camp        BASKETS=3   one on the arm and two on the saddle
## VEG=7 MEAT=1    what goes into a pot of six bowls        WALK=75   seconds to the grocer and back        EACH=2.5   seconds for each kilo one takes

var _log := {}
var _trip := 0.0
var _home := []
var _pot_waits := {}
var veg := int(OS.get_environment("VEG")) if OS.has_environment("VEG") else 7
var meat := int(OS.get_environment("MEAT")) if OS.has_environment("MEAT") else 1

var eggs := int(OS.get_environment("EGGS")) if OS.has_environment("EGGS") else 4
const AT_STATIONS := {egg = "pan", dihn = "pan", mortar_box = "mortar", charcoal = "manqal"}


func _ready() -> void:
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	Saved.start_new(true, true)
	await super()


## what one pot takes at the stations. Nothing there: it does without
func _uses() -> void:
	if not eggs or not k.has_node("Mortars"):
		return
	st().gets("egg", -minf(eggs, st().has("egg")))
	st().gets("dihn", -minf(1, st().has("dihn")))
	var bowls := st().vessels("mortar_box").filter(func(it: Item) -> bool: return it.card.has("stocked") and it.kind == "spice_bowl")
	for n in 3:
		var it: Item = bowls[(_log.pots * (n + 1)) % 4 + n]   # some more often than others
		st().strewed(it, minf(st().left(it), 9.0))


## the coals are fed when they are down by half
func _glows() -> void:
	var mq := k.get_node_or_null("Manqal") as Manqal
	if mq == null or mq.coals == null:
		return
	var bed := Array(mq.coals.amount).reduce(func(a: float, b: float) -> float: return a + b, 0.0) / mq.coals.cells as float
	var it := k.of("charcoal")[0] as Item
	if bed < 0.5 and st().left(it) > 5.0:
		st().strewed(it, 5.0)
		for x in 5:
			mq.coals.tip((x - 2.0) * 0.28, 0.0, 1.0, 0.6)


func _low(id: String) -> bool:
	return eggs and st().place(id) != null and st().has(id) < {egg = eggs, dihn = 1, mortar_box = 0.15, charcoal = 5.0}[id]


func st() -> Stock:
	return Stock.at(k)


func m() -> Market:
	return k.get_node("Market")


func _sorted(list: Array) -> Array:
	var out := list.filter(func(id: String) -> bool: return m().has(id) and Foods.has(id) and not AT_STATIONS.has(id) and not Worth.vessel(id) and id not in ["lemon", "chili", "dill", "parsley", "garlic", "pomegranate"])
	out.sort_custom(func(a: String, b: String) -> bool: return st().has(a) > st().has(b))
	return out


func _veg() -> Array:
	return _sorted(Worth.for_sale("grocery") + ["aubergine"])


func _meats() -> Array:
	return _sorted(Worth.for_sale("butcher").filter(func(id: String) -> bool: return id not in ["bone", "tail_fat"]))


func _sum(list: Array) -> int:
	return list.reduce(func(n: int, id: String) -> int: return n + int(st().has(id)), 0)


func _process(dt: float) -> void:
	super(dt)
	if e == null or _pots.is_empty() or st() == null:
		return
	if _log.get("day", 0) != Day.number:
		if _log:
			print("STOCK day %d: cooked %d pots, %d waited for food. Spent %d coins (%d of them for the stations) on %d kilos in %d walks of %d s together. At dawn %d vegetables and %d pieces of meat are left" % [_log.day, _log.pots, _log.waited, _log.spent, _log.get("stations", 0), _log.lots, _log.walks, _log.away, _sum(_veg()), _sum(_meats())])
		_log = {day = Day.number, pots = 0, waited = 0, spent = 0, lots = 0, walks = 0, away = 0.0}
	for i in _pots.size():
		var p: Dictionary = _pots[i]
		if p.left == 0 and p.ready <= dt + 0.01 and not p.get("paid", false):      # this pot would be ready now: was there something for it?
			if _sum(_veg()) >= veg and (_sum(_meats()) >= meat or _sum(_veg()) >= veg + 2):
				var n := veg + (0 if _sum(_meats()) >= meat else 2)
				for q in n:
					st().gets(_veg()[0], -1)
				for q in meat:
					if _sum(_meats()):
						st().gets(_meats()[0], -1)
				p.paid = true
				_uses()
				_log.pots += 1
			else:
				p.ready = 1.0
				if not _pot_waits.has(i):
					_pot_waits[i] = true
					_log.waited += 1
		elif p.left > 0:
			p.paid = false
			_pot_waits.erase(i)
	if eggs and not k.has_node("Mortars"):
		for id: String in ["pan", "mortar", "manqal"]:
			e.gifts.give(Worth.gift(id), PackedInt32Array())
	_glows()
	if _trip > 0.0:
		_trip -= dt
		if _trip <= 0.0:
			for b: Array in _home:
				st().gets(b[0], b[1])
			_home = []
	elif m().hours("grocery") > 0.9 and (_sum(_veg()) < veg * (1 + _pots.size()) or AT_STATIONS.keys().any(_low)):
		_shops()


## what they carry it in
class Baskets:
	var all: Array[Trug] = []

	func _init(k: Kitchen, many: int) -> void:
		for i in many:
			var t := Trug.new()
			t.kind = "trug"
			t.kitchen = k
			all.append(t)

	## into the first one that has room for all of these
	func takes(kind: String, n: int) -> bool:
		for t in all:
			if t.things.size() < Trug.MOST and t.holds(kind, n):
				for q in n:
					t.add(kind)
				return true
		return false

	func full() -> bool:
		return all.all(func(t: Trug) -> bool: return t.things.size() >= Trug.MOST)

	func free_all() -> void:
		for t in all:
			t.free()


## with their baskets: of all of which there is least, a kilo each, as long as there is room, coins and something on the shelf
func _shops() -> void:
	var t := Baskets.new(k, int(OS.get_environment("BASKETS")) if OS.has_environment("BASKETS") else 1)
	var took := {}
	var cost := 0
	var lots := 0
	for id: String in AT_STATIONS:                               # these first, a little before they are empty
		var lot: float = Worth.ware(id).lot
		var n := int(lot) if id == "egg" else 1
		for press in 2 if id == "egg" else 1:
			if st().place(id) == null or st().has(id) + took.get(id, 0.0) > st().most(id) * (0.5 if id != "charcoal" else 0.4) or cost + Worth.cost(id, n) > e.coins:
				continue
			var at := _place(id, n)
			if at == "" or not t.takes("ware_" + id, n):
				continue
			m().stalls[Worth.ware(id).shop].on_filled({at: -n})
			took[id] = took.get(id, 0.0) + (1.0 if Stock.is_set(id) else lot)
			cost += Worth.cost(id, n)
			_log.stations = _log.get("stations", 0) + Worth.cost(id, n)
			lots += 1
	for round_ in 6:
		for id: String in _reversed(_meats()).slice(0, 2) + _reversed(_veg()):
			var lot := Worth.pieces(id)
			var place := _place(id, lot)
			if t.full() or place == "" or cost + Worth.cost(id, lot) > e.coins or st().has(id) + took.get(id, 0) + lot > st().most(id) or not t.takes("ware_" + id, lot):
				continue
			m().stalls[Worth.ware(id).shop].on_filled({place: -lot})
			took[id] = took.get(id, 0) + lot
			cost += Worth.cost(id, lot)
			lots += 1
	t.free_all()
	if took.is_empty():
		return
	e.coins -= cost
	_log.spent += cost
	_log.lots += lots
	_log.walks += 1
	_trip = (float(OS.get_environment("WALK")) if OS.has_environment("WALK") else 75.0) + 2.5 * lots + 8.0
	_log.away += _trip
	for id: String in took:
		_home.append([id, took[id]])
	_pots[0].busy = maxf(_pots[0].busy, 0.0) + _trip
	print("       %4.1f o'clock: %d coins for %s" % [Day.hour, cost, took])


func _reversed(a: Array) -> Array:
	a.reverse()
	return a


func _place(id: String, lot: int) -> String:
	var s: Stall = m().stalls.get(Worth.ware(id).shop)
	for place: String in s.counts() if s else {}:
		if s.at_place(place).id == id and s.at_place(place).left >= lot:
			return place
	return ""
