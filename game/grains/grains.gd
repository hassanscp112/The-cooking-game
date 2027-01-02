class_name Grains
extends Node3D
## All loose stuff of the kitchen: which vessel holds how much of what, how it slides, runs over a lip, falls and heaps up.
##
## Any vessel with an inside can hold some (cards.gd: `heap`, `holds` or a solid with a wall). A card with `grains = {rice = 3000}` starts full,
## and with `refills = true` it is full again after a while: nobody has to fetch rice.
##
## Whoever moves a vessel decides what runs out of it and tells the others how much of what went where; everybody works out the sliding
## alone. The host now and then says what is really in everything.

signal turned(vessel: Item, how_much: float)             # somebody stirs or mixes in there

const LEAST := 3.0               # millilitres: less than this is nothing
const TELL := 0.1
const TRUTH := 3.0
const FLIES := -2                # no thing has this number: what falls while somebody joins
const NOWHERE := -1              # on the table, on the ground
const LIES := 22.0               # seconds spilled grains stay
const FULL := 1.22               # so much more than up to its rim can be heaped on a vessel

var kitchen: Kitchen
var lots := {}                   # item id -> Lot
var views := {}                  # item id -> HeapView
var rain := GrainRain.new()
var flat_rain := GrainRain.new(HeapView.bunch(HeapView.pip(0.0034, 0.0015, 0.0034, 5, 1), GrainRain.A_FEW))      # lentils: round and flat
var singles := {}                # "chickpeas", "peas" -> GrainRain: those in the air, one by one
var balls := {}                  # item id -> Balls: what lies in it each for itself, chickpeas or lentils ...
var _plops := []                 # [seconds left, where, in which vessel, how hard]: they fall into something wet
var steam := Wisps.new()
var _known := -1
var _open: Array[Item] = []      # whatever can hold something
var _was_up := {}                # item id -> which way was up, seen from it
var _falling := []               # [seconds left, to, handful, place in it, how wide]
var _out := {}                   # "from to" -> what goes to the friends with the next bundle
var _mixes := {}                 # item id -> steps of mixing for the friends
var _tell := 0.0
var _truth := 0.0
var _late := 0                  # so many more times everything is told, whether it changed or not: somebody has just come in
var _fresh := {}                 # item id -> seconds since something happened to it here
var _dirty := {}                 # what the host still has to tell
var _beat := 0
var _rng := RandomNumberGenerator.new()
var _still := {}                 # refilling ones: seconds they have been left alone
var _beds := {}                  # item id -> what other things lie on in there: a flat round piece as high as the heap
var _cook := 0.0
var _soup: Liquids
var _hot := []                   # where steam rises: [place, wide, strength]
var _held_in := {}               # item id -> seconds in which nothing runs out of it, see calm


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(rain)
	add_child(flat_rain)
	for k: String in Balls.KINDS:
		if Balls.KINDS[k].most > 0:
			var one := GrainRain.new(HeapView.single(Balls.KINDS[k].look), 320, preload("res://grains/ball_rain.gdshader"), 103)
			one.bunch = Balls.KINDS[k].ml
			one.shape(Balls.KINDS[k].r, k == "chickpeas")
			singles[k] = one
			add_child(one)
	add_child(steam)
	kitchen.went.connect(_lost)
	kitchen.cooks_changed.connect(func() -> void: _late = 3)      # what happened on the way in, a newcomer may have missed: the kitchen and the news come on two ways
	_look_round()


# ---------------------------------------------------------------- what others ask

static func at(k: Kitchen) -> Grains:
	return k.get_node_or_null("Grains") as Grains


## the inside of a vessel, [radius, height] from its floor to its rim. Empty: nothing can lie in it
static func inside(it: Item) -> Array:
	var c := it.card
	if c.get("heap") is Array:
		return c.heap
	if c.has("holds"):
		var most := 0.0
		for w: Array in c.holds:
			most = maxf(most, w[0])
		return c.holds if c.holds[-1][0] > most * 0.8 else []        # a jug's neck is too narrow
	var first: Dictionary = c.solid[0]
	return [[float(first.wall[0][0]), float(first.floor)]] + first.wall.slice(1) if first.has("wall") else []


func lot(it: Item) -> Lot:
	return lots.get(it.id)


func ml(it: Item) -> float:
	return lots[it.id].heap.ml if lots.has(it.id) else 0.0


## one or two words about the rice in this vessel, for the line under the dot (Names.inside): how much water, and how far it is
func tells(it: Item) -> String:
	var l := lot(it)
	if l == null or l.empty() or _soup == null:
		return ""
	var b: Brew = _soup.brews.get(it.id)
	var water := b.amount() if b else 0.0
	if not it.card.get("packs", false) and fire_under(it) < 0.02:      # a bowl to wash it in
		return "" if not washing(it) else "little water" if not covered(it) else "clean" if l.starch <= GrainCooking.DUSTY else "milky, pour it off" if milky(it) > 0.75 else "enough water"
	var s := GrainCooking.says(l, water, shut(it))
	return s if s else GrainCooking.says_water(l, water)


## Kitchen asks: does pressing over another vessel pour?
func pours(held: Item) -> bool:
	return ml(held) > LEAST


## how much fits in, heaped. Cooked rice stands on a turner or a scoop much higher than raw: its card says how much (`lifts`)
func room(it: Item, done := 0.0) -> float:
	if done > 0.5 and it.card.has("lifts"):
		return it.card.lifts
	if not _rooms.has(it.kind):
		var w := inside(it)
		var v := 0.0
		for i in range(1, w.size()):
			var a: float = w[i - 1][0]
			var b: float = w[i][0]
			v += PI / 3.0 * (a * a + a * b + b * b) * (float(w[i][1]) - float(w[i - 1][1])) * 1e6
		_rooms[it.kind] = v
	return _rooms[it.kind] * FULL + pow(float(inside(it)[-1][0]), 3.0) * 0.25e6


var _rooms := {}


# ---------------------------------------------------------------- things come and go

func _look_round() -> void:
	if _known == kitchen.comings:
		return
	_known = kitchen.comings
	_open.clear()
	for it in kitchen.items:
		if not inside(it).is_empty():
			_open.append(it)
			if it.card.has("grains") and not lots.has(it.id):
				_stock(it)
	for id: int in lots.keys():
		if kitchen.thing(id) == null:
			_forget(id)


## The vessel lies on its head on a tray, and all of it is on the tray now, its bottom on top. The same for everybody.
## What has burnt onto the pot stays in it
func turn_out(from: Item, to: Item, turn: Basis) -> void:
	var l := lot(from)
	if l == null or l.empty():
		return
	var d := _lot_of(to)
	d.clear()
	for k: String in Lot.KEEP:
		d.set(k, l.get(k))
	var stays := 0.16 * smoothstep(1.0, 1.2, l.crust)
	var much := l.heap.ml * (1.0 - stays)
	d.heap.mold(l.heap, turn, much, clampf(l.crust, 0.0, 1.25))
	var burnt := {}
	for k: String in l.parts:
		d.parts[k] = l.parts[k] * (1.0 - stays)
		burnt[k] = l.parts[k] * stays
	d.drunk = l.drunk * (1.0 - stays)
	d.oil = l.oil
	d.stands = 1.0
	d.whole = 1.0
	d.round = l.heap.rim.x
	d.sunk = 0.0
	d.heap.steep = d.steep()
	var heat := l.heat
	var wet := l.drunk * stays
	l.clear()
	if stays > 0.0:
		l.put(Lot.handful(burnt, {drunk = wet, done = d.done, loose = 0.0, heat = heat, crust = d.crust}), Vector2.ZERO, l.heap.rim.x)
		l.heap._wipe(l.heap.share[0], Color(0, 0, 0, 1.0))
		l.crust = d.crust
	for it: Item in [from, to]:
		_fresh[it.id] = 0.0
		_dirty[it.id] = true


## the pot is off: it stands that well now
func opened(it: Item, q: float) -> void:
	var l := lot(it)
	if l == null or l.empty():
		return
	l.stands = q
	l.whole = float(q > 0.62)
	l.heap.steep = l.steep()
	l.heap.awake = 2.0
	_fresh[it.id] = 0.0
	_dirty[it.id] = true


## somebody else's hot food steams too: ask every frame
func steams_there(place: Vector3, wide: float, much: float, cards := 0, smoke := 0.0) -> void:
	_guests.append([place, wide, much, cards if cards else 9 if wide > 0.1 else 4, smoke])


var _guests := []


## its picture sat on it, and went with it
func _lost(id: int) -> void:
	views.erase(id)
	balls.erase(id)
	_beds.erase(id)


func _forget(id: int) -> void:
	lots.erase(id)
	if views.has(id):
		if is_instance_valid(views[id]):
			views[id].queue_free()
		views.erase(id)
	if balls.has(id):
		if is_instance_valid(balls[id]):
			balls[id].queue_free()
		balls.erase(id)
	for m: Dictionary in [_was_up, _fresh, _dirty, _still, _mixes, _beds, _held_in, _bedded, _swirls, _aims, _meals]:
		m.erase(id)
	_falling = _falling.filter(func(f: Array) -> bool: return f[1] != id)


## its contents at the start
func _stock(it: Item) -> void:
	var l := _lot_of(it)
	l.clear()
	if Stock.empty.has(it.id):                               # bought, and nobody has filled it yet
		return
	var what: Dictionary = it.card.grains
	var r := l.heap.rim.x
	if it.card.get("layered", false):                        # a filling nobody has mixed yet: everything lies beside the other
		var n := 0
		for k: String in what:
			var a := TAU * n / what.size() + 0.4
			l.put(Lot.handful({k: what[k]}), Vector2(cos(a), sin(a)) * r * 0.36, r * 0.52)
			n += 1
	else:
		l.put(Lot.handful(what), Vector2.ZERO, r * 1.15)
	l.loose = 1.0
	for i in 70:
		l.heap.awake = 1.0
		l.heap.run(Vector3.UP, 0.033)
	l.heap.awake = 0.0
	_bed(it, l)


func _lot_of(it: Item) -> Lot:
	if not lots.has(it.id):
		lots[it.id] = Lot.new(inside(it))
		lots[it.id].clings = it.card.get("clings", 1.15 if Plates.is_one(it) else 0.0)      # a plate is carried askew, and a heap of rice stays where it is on it
	return lots[it.id]


## A scoop on its way through the rice doesn't spill
func calm(it: Item, secs: float) -> void:
	_held_in[it.id] = secs


## Things lie on the heap, not on the floor under it, and a look finds the heap
func _bed(it: Item, l: Lot) -> void:
	var w := inside(it)
	var low: float = w[0][1]
	var y := l.heap.high_at(0, 0) * 0.5 + (l.heap.high_at(l.heap.rim.x * 0.5, 0) + l.heap.high_at(-l.heap.rim.x * 0.5, 0)) * 0.25
	y = maxf(y, l.heap.high_at(0, 0) - 0.002)
	var c: CollisionShape3D = null
	if is_instance_valid(_beds.get(it.id)):                  # another table was laid: the pot with this number is a new one
		c = _beds[it.id]
	if l.empty() or y - low < 0.012:
		if c:
			c.disabled = true
		return
	if c == null:
		c = CollisionShape3D.new()
		c.shape = CylinderShape3D.new()
		c.shape.margin = 0.002
		it.add_child(c)
		_beds[it.id] = c
	c.disabled = false
	var tall := y - low
	if absf(tall - c.shape.height) > 0.003:
		var r: float = w[0][0]
		for p: Array in w:
			if float(p[1]) < y:
				r = maxf(r, float(p[0]) - 0.003)
		c.shape.radius = r
		c.shape.height = tall
		c.position.y = low + tall * 0.5


# ---------------------------------------------------------------- moving it

## so many millilitres out of `from`, there (in its own space), into the middle of `to`. For a scoop, a hand, a spoon
func scoop(from: Item, to: Item, where: Vector2, wide: float, much: float, to_where := Vector2.ZERO) -> float:
	var l := lot(from)
	if l == null or l.empty():
		return 0.0
	if balls.has(from.id):
		balls[from.id].where = where
	var h := l.take(minf(much, room(to, l.done) - ml(to)), where, wide)
	if h.ml <= 0.0:
		return 0.0
	_arrive(to.id, h, to_where, float(inside(to)[-1][0]) * 0.8)
	_note(from.id, to.id, h, where, wide, to_where, float(inside(to)[-1][0]) * 0.8, 0.0)
	return h.ml


## a handful comes from nowhere: out of a hand, a stream of salt
func give(to: Item, h: Dictionary, where: Vector2, wide: float) -> void:
	_arrive(to.id, h, where, wide)
	_note(NOWHERE, to.id, h, Vector2.ZERO, 0.0, where, wide, 0.0)


## and goes there: a handful into a leaf. Gives back what it was
func grab(from: Item, much: float, where: Vector2, wide: float) -> Dictionary:
	var l := lot(from)
	if l == null or l.empty():
		return {}
	var h := l.take(much, where, wide)
	_note(from.id, NOWHERE, h, where, wide, Vector2.ZERO, 0.0, 0.0)
	return h


func _arrive(id: int, h: Dictionary, where: Vector2, wide: float) -> void:
	var it := kitchen.thing(id)
	if it == null:
		return
	for p in kitchen.parts:                                  # a trough that makes dough of it: its part has takes() and pour_in(), as for liquids
		if p != self and p.has_method("grains_in") and p.takes(it) and not Plates.is_one(it):      # a bowl one works in: it wants to know how done they are
			p.grains_in(it, h, it.global_transform * Vector3(where.x, 0.03, where.y))
			return
		if p != self and p.has_method("pour_in") and p.takes(it) and not Plates.is_one(it):
			p.pour_in(it, h.parts, h.get("heat", 20.0), it.global_transform * Vector3(where.x, float(inside(it)[0][1]), where.y))
			return
	var l := _lot_of(it)
	if l.empty() and float(h.ml) > 2.0:                      # a new meal on it
		it.remove_meta("eaten")
		_meals.erase(id)
	l.put(h, where, maxf(wide, float(inside(it)[-1][0]) * 0.6) if _soup and _soup.wet(it) else wide)      # in water it spreads on its way down
	if balls.has(id):
		balls[id].where = where
	_fresh[id] = 0.0
	_dirty[id] = true


## for the friends: the bundles go out ten times a second
func _note(from: int, to: int, h: Dictionary, a: Vector2, wide: float, b: Vector2, wide_b: float, falls: float) -> void:
	_fresh[from] = 0.0
	_dirty[from] = true
	if not _friends():
		return
	var k := Vector2i(from, to)
	if not _out.has(k):
		_out[k] = [h.duplicate(true), a, wide, b, wide_b, falls]
		return
	var o: Array = _out[k]
	var t: float = h.ml / maxf(h.ml + o[0].ml, 0.001)
	for p: String in h.parts:
		o[0].parts[p] = o[0].parts.get(p, 0.0) + h.parts[p]
	for p: String in ["ml", "drunk", "oil"]:
		o[0][p] = o[0].get(p, 0.0) + h.get(p, 0.0)
	o[0].share = (o[0].share as Color).lerp(h.share, t)
	o[0].tint = (o[0].tint as Color).lerp(h.tint, t)
	o[1] = (o[1] as Vector2).lerp(a, t)
	o[3] = (o[3] as Vector2).lerp(b, t)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


## somebody mixes or stirs in there: a hand or a spoon at this place, going this way (metres since the last step)
func stir(it: Item, where: Vector2, wide: float, much: float, way: Vector2) -> void:
	_stir(it, where, wide, much, way)
	if _friends():
		var s: PackedFloat32Array = _mixes.get(it.id, PackedFloat32Array())
		s.append_array([where.x, where.y, wide, much, way.x, way.y])
		_mixes[it.id] = s


func _stir(it: Item, where: Vector2, wide: float, much: float, way: Vector2) -> void:
	var l := lot(it)
	if l == null or l.empty():
		return
	var len := way.length()
	if l.done > 0.5 and len > 0.0005:                        # turned with a feeling it comes loose, beaten it breaks
		var share_ := clampf(wide * wide / maxf(l.heap.rim.x * l.heap.rim.x, 0.0001), 0.02, 1.0)
		l.loose = minf(l.loosest(), l.loose + len * 4.4 * sqrt(share_))
		l.broken = minf(1.0, l.broken + maxf(0.0, len - 0.034) * 3.0 * clampf(l.done, 0.0, 1.5))
		l.stands = maxf(0.0, l.stands - len * 4.0)
		l.whole = 0.0
		if l.crust > 0.1 and l.heap.deep_at(where.x, where.y) < 0.03:                             # pieces of the crust are mixed in
			l.heap.plain = false
			var m := Color(0, 0, 0, minf(l.crust, 0.3))
			for i in l.heap.tint.size():
				if Vector2(l.heap._px[i % Mass.N] - where.x, l.heap._px[i / Mass.N] - where.y).length() < wide:
					l.heap.tint[i].a = lerpf(l.heap.tint[i].a, m.a, 0.06)
		l.fit()
	elif len > 0.0005 and _soup and _soup.wet(it) and not l.dry():
		_washes(it, l, where, way, len)
	if l.done > 0.5 and l.drunk > l.thirst() * 0.4 and len > 0.0005:      # what is kept moving over a fire is turned out of the heat before it burns
		l.secs = minf(l.secs, 1.5)
	if it.card.has("pool") and l.done > 0.5 and l.heat > 80.0 and l.sunk < 0.1 and len > 0.0005:      # cooked, and now it goes round in a hot pan: that is fried rice, wherever it is served
		l.parts["~fried"] = minf(l.grams(), float(l.parts.get("~fried", 0.0)) + l.grams() * len * 1.2)
	if (l.dry() or it.card.has("pool")) and l.crust > 0.01:
		l.mixes_toast(len * clampf(wide / maxf(l.heap.rim.x, 0.01), 0.1, 1.0))
	l.heap.steep = l.steep()
	l.heap.blend(where, wide, much, way)
	_fresh[it.id] = 0.0
	_dirty[it.id] = true
	turned.emit(it, way.length())


## how white the water in it is from washing: at 1 it takes no more, then it must go
func milky(it: Item) -> float:
	var b: Brew = _soup.brews.get(it.id) if _soup else null
	return float(b.parts.get("starch", 0.0)) / maxf(b.amount(), 1.0) / 0.095 if b else 0.0


## raw grains and enough water on them, not over a fire: that is washing
func washing(it: Item) -> bool:
	var l := lot(it)
	return l != null and not l.empty() and _soup != null and _soup.wet(it) and l.done < 0.3 and l.grains() > l.grams() * 0.8 and fire_under(it) < 0.02


## does water stand over what lies in it?
func covered(it: Item) -> bool:
	var l := lot(it)
	return l != null and _soup != null and _soup.wet(it) and _soup.brews[it.id].amount() + l.solid() > l.heap.ml * 1.06


## a hand goes round in rice and water: the starch comes off in white clouds. Milky water takes no more, clear water does
func _washes(it: Item, l: Lot, where: Vector2, way: Vector2, len: float) -> void:
	var b: Brew = _soup.brews[it.id]
	var f: Flow = _soup.flows.get(it.id)
	var wide: float = l.heap.rim.x
	if f:
		f.push(where / wide, way / wide / 0.042, 0.042)
		_swirls[it.id] = 0.15
	if l.done > 0.4 or l.grains() < 5.0:
		return
	var off := l.starch * (1.0 - exp(-len * 6.0)) * clampf((1.0 - milky(it)) * 1.6, 0.0, 1.0)
	var ml := off * l.grains() * 0.26 * (0.35 + 0.65 * l.starch)
	l.starch = maxf(0.0, l.starch - off)
	_soup.turn(it, "water", "starch", ml)
	if f and off > 0.002:
		var white := Color(0.97, 0.94, 0.86)
		f.drop(where / wide * 0.95 + Vector2(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.1, 0.1)), _rng.randf_range(0.10, 0.22), white, clampf(off * 14.0, 0.15, 0.8))
		for k in 2:                                          # and all of it gets cloudy
			f.drop(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.2, 0.9), _rng.randf_range(0.35, 0.60), white, clampf(off * 16.0, 0.12, 0.55))
		f.goal = b.colour()
	if f and milky(it) > 0.15:                               # and stirred it is soon the same everywhere
		f.drop(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.1, 0.8), 0.55, b.colour(), 0.22)


var _swirls := {}                # vessel id -> seconds until the hand is out of the water


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_beat += 1
	_look_round()
	var i := 0
	while i < _falling.size():
		_falling[i][0] -= dt
		if _falling[i][0] <= 0.0:
			var f: Array = _falling[i]
			_falling.remove_at(i)
			_lands(f[1], f[2], f[3], f[4])
		else:
			i += 1
	i = 0
	while i < _plops.size():
		_plops[i][0] -= dt
		if _plops[i][0] <= 0.0:
			_soup.plop_at(_plops[i][1], _plops[i][2], _plops[i][3], 0.0125, i % 3 == 0)
			_plops.remove_at(i)
		else:
			i += 1
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	var n := 0
	_hot.clear()
	for id: int in lots.keys():
		var it := kitchen.thing(id)
		if it:
			_one(it, lots[id], dt, eye, n)
		n += 1
	_hot.append_array(_guests)
	_guests.clear()
	steam.frame(_hot, dt)
	_cook += dt
	if _cook >= GrainCooking.STEP:
		_cooks(_cook)
		_sets(_cook)
		_cook = 0.0
	_tell += dt
	if _tell >= TELL:
		_tell = 0.0
		_say()


## everything that stands over a fire or in water, a few times a second
func _cooks(dt: float) -> void:
	if _soup == null:
		_soup = kitchen.get_node_or_null("Liquids") as Liquids
	for id: int in lots.keys():
		var it := kitchen.thing(id)
		var l: Lot = lots[id]
		if it == null or l.empty() or it.card.get("refills", false):
			continue
		var was := l.heap.ml
		var had := l.done
		GrainCooking.step(l, it, _soup, fire_under(it), shut(it), dt)
		if absf(l.heap.ml - was) > 0.05 or absf(had - l.done) > 0.001 or l.crust + l.toast > 0.02 and l.secs > 0.0:
			_dirty[id] = true
			l.heap.steep = l.steep()


## Dry grains on hot iron: here and there one jumps, and one hears it. Only to be seen, every table for itself
func _hops(it: Item, l: Lot, dt: float) -> void:
	if not l.dry() or l.heat < 96.0 or l.toast + l.crust > 1.3 or Grain.line(l.kind()).look == 2 or fire_under(it) < 0.25:
		return
	_hop_in -= dt * (0.5 + 1.4 * smoothstep(0.1, 0.5, l.toast + l.crust))
	if _hop_in > 0.0:
		return
	_hop_in = _rng.randf_range(0.10, 0.55)
	var a := _rng.randf() * TAU
	var r := l.heap.rim.x * 0.62 * sqrt(_rng.randf())
	var q := Vector2(cos(a), sin(a)) * r
	if l.heap.deep_at(q.x, q.y) < 0.002:
		return
	var from := it.drawn() * Vector3(q.x, l.heap.high_at(q.x, q.y) + 0.002, q.y)
	if balls.has(it.id) and is_instance_valid(balls[it.id]) and balls[it.id].visible and balls[it.id].most > 0:
		balls[it.id].hop()
		Sfx.play("grain_tick", from, _rng.randf_range(0.14, 0.32), _rng.randf_range(0.6, 0.9))
		return
	var c := (Grain.line(l.kind()).raw as Color).lerp(Color(0.55, 0.30, 0.10), smoothstep(0.1, 0.6, l.toast) * 0.8)
	rain.fling(from, Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.45, 0.95), _rng.randf_range(-0.12, 0.12)), 0.0, c, 0.0, 0.55 * float(Grain.line(l.kind()).size))
	Sfx.play("grain_tick", from, _rng.randf_range(0.10, 0.28), _rng.randf_range(0.85, 1.3))


var _hop_in := 0.0
var test_fire := -1.0            # for tests/behaves.gd: as if there were so much fire under everything


## 0..1.25, how hard a fire works on what stands on it
func fire_under(it: Item) -> float:
	if test_fire >= 0.0:
		return test_fire
	if Frying.fries(it):                                     # thick iron has its own heat, and keeps it for a while
		var fry := kitchen.get_node_or_null("Frying") as Frying
		return clampf(inverse_lerp(0.33, 0.86, fry.irons[it.id].heat), 0.0, 1.0) if fry and fry.irons.has(it.id) else 0.0
	var f := _soup.embers.under(it) if _soup and _soup.embers else 0.0
	for p in kitchen.parts:
		if p.has_method("heat_under"):
			f = maxf(f, p.heat_under(it))
	return f


## Liquids asks: water stands higher where rice lies in it
func displaces(v: Item) -> Vector2:
	var l: Lot = lots.get(v.id)
	return Vector2(minf(l.solid(), l.heap.ml * 0.92), l.heap.high_at(0, 0)) if l and not l.empty() else Vector2.ZERO      # water runs between raw grains, soft ones lie close


func _one(it: Item, l: Lot, dt: float, eye: Camera3D, n: int) -> void:
	_fresh[it.id] = float(_fresh.get(it.id, 99.0)) + dt
	if _held_in.has(it.id):
		_held_in[it.id] -= dt
		if _held_in[it.id] <= 0.0:
			_held_in.erase(it.id)
	if _aims.has(it.id):
		_aims[it.id][1] -= dt
		if _aims[it.id][1] <= 0.0:
			_aims.erase(it.id)
	if it.card.get("refills", false) and it.card.has("grains") and it.mine():
		_refill(it, l, dt)
	if (_beat + n) % 11 == 0 and it.holders.is_empty():
		_bed(it, l)
	if l.empty():
		if views.has(it.id):
			views[it.id].visible = false
		if balls.has(it.id):
			balls[it.id].none()
		_on_crust(it.id, 0.0)
		if _bedded.has(it.id):
			_bedded.erase(it.id)
			if _soup.tops.has(it.id):
				_soup.tops[it.id].bed = 0.0
				_soup.tops[it.id].dancing = {}
				_soup.tops[it.id].own_steam = false
				_soup.tops[it.id].slow = 0.0
		return
	if _swirls.has(it.id):
		_swirls[it.id] -= dt
		if _swirls[it.id] <= 0.0:
			_swirls.erase(it.id)
			if _soup.flows.has(it.id):
				_soup.flows[it.id].leave()
	var up := it.global_basis.inverse() * Vector3.UP
	if l.sunk > 0.0:                                         # water flattens it, but it doesn't float out with it
		l.heap.steep = l.steep() if up.y > 0.985 else 0.95
	var was: Vector3 = _was_up.get(it.id, Vector3.UP)
	if up.distance_squared_to(was) > 1e-6:
		_was_up[it.id] = up
		l.heap.awake = maxf(l.heap.awake, 0.4)
	var far := eye.global_position.distance_to(it.global_position) if eye else 1.0
	var b := _balls(it, l, far)
	if b and b.rolling():
		_rolls(it, l, b, dt)
		if l.empty():
			return
	var pours := up.y < 0.5 and not (b and b.rolling())
	if l.heap.awake > 0.0 and (pours or (_beat + n) % 2 == 0):      # every other frame is enough, and twice as cheap. But what pours is fast
		l.heap.shut = not it.mine() or _held_in.has(it.id) or b != null and b.rolling() or shut(it)
		var steps := 1 if not pours or dt < 0.025 else 2 if dt < 0.04 else 3      # it gets one column further in each, also where the pictures come slowly
		var step := dt / steps if pours else dt * 2.0
		for i in steps:
			l.heap.run(up, minf(step, 0.05))
			if l.heap.ran:
				_runs_out(it, l, step)
	if far < 9.0:
		_show(it, l, dt, far)
		_hops(it, l, dt)
	elif views.has(it.id):
		views[it.id].visible = false


## a lid is on it, or something else keeps everything in
func shut(it: Item) -> bool:
	return kitchen.ask("shuts", it)


func _show(it: Item, l: Lot, dt: float, far: float) -> void:
	var there: Variant = views.get(it.id)
	var v: HeapView = there if is_instance_valid(there) else null
	if v == null:
		v = HeapView.new(l.heap)
		it.add_child(v)
		views[it.id] = v
		l.heap.changed = true
	if l.heap.changed or _fresh[it.id] < 0.2 or (_beat + it.id) % 20 == 0:
		v.dress(l)
		v.both("holes", snappedf(GrainCooking.holes(l, _soup.brews[it.id].amount() if _soup and _soup.brews.has(it.id) else 0.0), 0.05))
	_under_water(it, l, v)
	_on_crust(it.id, l.heap.deep_at(l.heap.rim.x * 0.3, 0) + 0.001 if not _dives(it, l) else 0.0)
	_steams(it, l)
	v.show_lot(l, dt, far)
	var b: Balls = balls.get(it.id)
	var dives := _dives(it, l)                               # a moment later it swims, then no heap stands there in between
	if dives and b:
		b.visible = false
	v.top.visible = not dives and (b == null or not b.visible or not b.rolling())
	v.top.position.y = -b.r * 0.7 if b and b.visible and b.most > 0 else 0.0
	if b and b.visible and not b.rolling() and (l.heap.awake > 0.0 or b.n == 0 or _fresh[it.id] < 0.3 or b.browned()) and (_beat + it.id) % (2 if far < 1.6 else 5) == 0:
		b.lies_on(_slides(it, l, dt))


## what rises from it: steam, and smoke when it burns
func _steams(it: Item, l: Lot) -> void:
	if l.heat < 50.0 or shut(it):
		return
	var at_ := it.global_transform * Vector3(0, l.heap.high_at(0, 0), 0)
	var hard: float = _soup.tops[it.id].boil if _soup and _soup.wet(it) and _soup.tops.has(it.id) else 0.0
	var s := maxf(GrainCooking.steams(l) * (0.9 if fire_under(it) > 0.05 else 0.7), smoothstep(50.0, 100.0, l.heat) * 0.35 + hard * 0.3 if hard > 0.0 or _soup and _soup.wet(it) else 0.0)
	if s > 0.05:
		_hot.append([at_, l.heap.rim.x * 0.8, s, 7 if l.heap.rim.x > 0.09 else 3])
	if GrainCooking.smokes(l) > 0.05 and fire_under(it) > 0.05:
		_hot.append([at_, l.heap.rim.x * 0.6, GrainCooking.smokes(l), 4, 1.0])


# ---------------------------------------------------------------- each for itself

## the balls in this vessel, if it is a heap of them and somebody is near enough to see them
func _balls(it: Item, l: Lot, far: float) -> Balls:
	var b: Balls = balls.get(it.id)
	var k := Balls.made_of(l)
	var near: float = Balls.KINDS[k].near if k else 0.0
	if far > (near if b == null or not b.visible else near * 1.15) or k == "":
		if b:
			b.none()
		return null
	if b and b.kind != k:                                    # something else lies in it now
		b.queue_free()
		b = null
	if b == null:
		b = Balls.new(l, k)
		it.add_child(b)
		balls[it.id] = b
	b.visible = true
	b.wet = _soup != null and _soup.wet(it)
	return b


## `stays` for what falls into the soup in there: no deeper than to its bottom
func _sinks(v: Item) -> float:
	return -clampf(_soup.tops[v.id].high - v.global_position.y - float(inside(v)[0][1]) - 0.0096, 0.002, 0.05) if _soup.tops.has(v.id) else GrainRain.WET


## in so many seconds something small falls in there
func plop_later(secs: float, at: Vector3, into: Item, hard: float) -> void:
	_plops.append([secs, at, into.id, hard])


## how far what lies on top has come on since the last time, in the vessel, while it runs out
func _slides(it: Item, l: Lot, dt: float) -> Vector2:
	var up := it.global_basis.inverse() * Vector3.UP
	if up.y > 0.8 or l.heap.awake <= 0.0 or not it.mine() and _fresh[it.id] > 0.3:
		return Vector2.ZERO
	return -Vector2(up.x, up.z).normalized() * 0.55 * dt


## big ones are in it, and each of them rolls
func rolls(it: Item) -> bool:
	return balls.has(it.id) and balls[it.id].visible and balls[it.id].n > 0 and balls[it.id].rolling()


func _dives(it: Item, l: Lot) -> bool:
	return _soup != null and _soup.wet(it) and Stew.swims(l, _soup.brews[it.id])


## They roll, and who is over the lip falls from where it is, as fast as it is
func _rolls(it: Item, l: Lot, b: Balls, dt: float) -> void:
	b.frame(dt, _held_in.has(it.id) or shut(it))
	if b.over.is_empty():
		return
	var mine := it.mine()
	var many := b.over.size()
	var air: GrainRain = singles[b.kind]
	var h := {}
	var lip: Vector3 = b.over[0][0]
	if mine:
		h = l.take(l.heap.ml * many / (b.n + many), Vector2(lip.x, lip.z).limit_length(l.heap.rim.x), l.heap.rim.x * 2.0)
	var to: Variant = _aims[it.id][0] if _aims.has(it.id) else null
	var into := {}                                           # where they land: id -> [how many, places, seconds]
	for o: Array in b.over:
		var p := it.global_transform * (o[0] as Vector3)
		var v := (it.global_basis * (o[1] as Vector3) + b.pace()).limit_length(1.6)
		if is_instance_valid(to):                            # nobody has to hit a plate exactly
			var r: float = float(inside(to)[-1][0]) * 0.72
			var t := Balls.lasts(v.y, p.y - to.global_position.y - float(inside(to)[-1][1]) * 0.5)
			var miss := Vector2(p.x + v.x * t - to.global_position.x, p.z + v.z * t - to.global_position.z)
			var good := miss.limit_length(r * sqrt(_rng.randf_range(0.5, 1.0))) - miss
			v += Vector3(good.x, 0, good.y) / maxf(t, 0.05)
		var u := below(p, v, it)
		var item: Item = u.get("item")
		var wet: bool = item != null and _soup != null and _soup.wet(item) and _soup.tops.has(item.id)
		var t := air.fling(p, v, maxf(p.y - float(u.y) - b.r * 0.6, 0.0), o[2], _sinks(item) if wet else 0.0 if item else LIES * _rng.randf_range(0.6, 1.2))
		if wet:
			plop_later(t, p + v * t, item, _rng.randf_range(0.2, 0.6))
		var id := item.id if item else NOWHERE
		if not into.has(id):
			into[id] = [0, Vector2.ZERO, 0.0, u]
		var q: Vector3 = item.global_transform.affine_inverse() * Vector3(p.x + v.x * t, item.global_position.y, p.z + v.z * t) if item else Vector3.ZERO
		into[id][0] += 1
		into[id][1] += Vector2(q.x, q.z)
		into[id][2] += t
	b.over.clear()
	for id: int in into:
		var w: Array = into[id]
		var t: float = w[2] / w[0]
		_hear_fall(b.ml * w[0], w[3], t)
		if not mine or h.get("ml", 0.0) <= 0.0:
			continue
		var part := Lot.part_of(h, float(w[0]) / many)
		var from := Vector2(lip.x, lip.z).limit_length(l.heap.rim.x)
		if id == NOWHERE:
			_note(it.id, NOWHERE, part, from, 0.05, Vector2.ZERO, 0.0, 0.0)
		else:
			_falling.append([t, id, part, w[1] / w[0], 0.022])
			_note(it.id, id, part, from, 0.05, w[1] / w[0], 0.022, t)
	_fresh[it.id] = 0.0
	_dirty[it.id] = true


func _on_crust(id: int, deep: float) -> void:
	if _soup and _soup.crusts.has(id):
		_soup.crusts[id].under(deep)


## the water over it shows it: rice on the bottom, not copper
## The water over it, in it and round it: where it boils the heap heaves, some grains are thrown about, and bubbles come up through it
func _under_water(it: Item, l: Lot, v: HeapView) -> void:
	var top: Surface = _soup.tops.get(it.id) if _soup else null
	if top == null or _dives(it, l) or not _soup.wet(it) and not _bedded.has(it.id):
		v.boils(null, _dry_steam(it, l), -1.0)
		return
	_bedded[it.id] = true
	top.own_steam = true
	var water: bool = top.visible and _soup.wet(it)
	var level := top.high - it.global_position.y if water and it.global_basis.y.y > 0.98 else -1.0
	var heap := l.heap.high_at(l.heap.rim.x * 0.4, 0)
	var hard := top.boil if water else 0.0
	top.bed = maxf(0.0, heap - level) if water else 0.0
	top.slow = 0.25 + 0.35 * smoothstep(0.004, -0.008, level - heap) if water else 0.0
	var food := l.kind()
	top.dancing = {food = food, done = l.done, n = 190.0 * hard * smoothstep(-0.006, 0.004, level - heap)} if hard > 0.05 and Grain.line(food).look < 2 and l.heap.ml > 30.0 else {}
	v.boils(top.flow, maxf(hard * (1.0 - 0.5 * smoothstep(0.0, 0.03, level - heap)), _dry_steam(it, l)), level)


## the water is gone and steam still finds its way through it
func _dry_steam(it: Item, l: Lot) -> float:
	return 0.16 * GrainCooking.steams(l) * smoothstep(0.1, 0.4, fire_under(it)) * (1.0 - smoothstep(6.0, 16.0, l.secs)) if l.boiled and l.heat > 90.0 and not l.heap.skin else 0.0


var _bedded := {}                # vessel ids whose water knows there is rice in it


func _refill(it: Item, l: Lot, dt: float) -> void:
	if Stock.runs_out(it):
		return
	_still[it.id] = 0.0 if _fresh[it.id] < 0.1 or it.holders else float(_still.get(it.id, 0.0)) + dt
	if _still[it.id] < 3.0:
		return
	var due := {}
	var any := false
	for k: String in it.card.grains:
		due[k] = clampf(float(it.card.grains[k]) - l.parts.get(k, 0.0), 0.0, float(it.card.grains[k]) * dt * 0.25)
		any = any or due[k] > 0.2
	if any:
		l.put(Lot.handful(due), Vector2.ZERO, l.heap.rim.x)
		_dirty[it.id] = true


# ---------------------------------------------------------------- over the lip and down

func _runs_out(it: Item, l: Lot, dt: float) -> void:
	var h := l.lost()
	var at_lip: Vector2 = l.heap.ran.at
	var lip := it.global_transform * Vector3(at_lip.x, l.heap.rim.y, at_lip.y)
	var out := it.global_basis * Vector3(at_lip.x, 0, at_lip.y).normalized()
	var v := (Vector3(out.x, 0, out.z) * 0.22 + Vector3.DOWN * 0.12) * (1.0 + minf(h.ml / maxf(dt, 0.01) / 900.0, 1.2))
	var wide := minf(l.heap.rim.x * lerpf(0.52, 0.30, smoothstep(0.2, 0.6, it.global_basis.y.y)), 0.035)
	if h.get("done", 0.0) > 0.5:                             # it falls apart on its way, if it was washed
		h.loose = maxf(h.loose, 0.85 * (1.0 - 0.7 * float(h.starch)))
	var to: Variant = _aims[it.id][0] if _aims.has(it.id) else null
	if is_instance_valid(to) and (to.round_part() < 0.12 or Plates.is_one(to)):     # nobody has to hit a plate exactly
		var r: float = inside(to)[-1][0]
		var w := lots[to.id].heap.high_at(0, 0) as float if lots.has(to.id) else float(inside(to)[0][1])
		var t := sqrt(maxf(lip.y - to.global_position.y - w, 0.005) / 4.9)
		var a := Time.get_ticks_msec() * 0.0053
		var served: bool = h.get("done", 0.0) > 0.5          # cooked food is served as one heap, in the middle
		var way: Vector3 = (to.global_position + Vector3(cos(a), 0, sin(a * 1.31)) * r * (0.05 if served else 0.28) - lip) / t
		v = Vector3(way.x, 0, way.z).limit_length(1.1)
		wide = maxf(wide, minf(r * 0.45, 0.040) if served else r * 0.50)
	elif is_instance_valid(to):                              # and into a pot it falls well inside, wherever on the lip it runs over
		var r: float = inside(to)[-1][0] * 0.42
		var w := lots[to.id].heap.high_at(0, 0) as float if lots.has(to.id) else float(inside(to)[0][1])
		var t := sqrt(maxf(lip.y - to.global_position.y - w, 0.005) / 4.9)
		var off: Vector3 = lip + v * t - to.global_position
		off.y = 0.0
		if off.length() > r:
			var way: Vector3 = to.global_position + off.normalized() * r - lip
			v = Vector3(way.x, 0, way.z).limit_length(1.1 * t) / t
	drop(it.id, h, lip, v, at_lip, wide)


## whoever pours it means this one
func aim(it: Item, to: Item) -> void:
	_aims[it.id] = [to, 0.3]


var _aims := {}                  # item id -> [what it is poured into, seconds]


## it falls from here: into what stands below, or beside it. `from`: whose it was, for the friends
func drop(from: int, h: Dictionary, p: Vector3, v: Vector3, a := Vector2.ZERO, wide := 0.02) -> void:
	var but := kitchen.thing(from)
	var u := below(p, v, but)
	var fall: float = p.y - u.y
	var c := colours(h, true)
	var to: Item = u.get("item")
	var t := sqrt(maxf(fall, 0.0) / 4.9)
	falls_as(h).pour(h.ml, p, v, Vector3(minf(wide, 0.03) * 0.5, 0.004, minf(wide, 0.03) * 0.5), fall, c, _sinks(to) if to and _soup and _soup.wet(to) and not powder(h) else 0.0 if to else LIES, powder(h), sticks(h))
	_hear_fall(h.ml, u, t)
	if to:
		var q := to.global_transform.affine_inverse() * Vector3(p.x + v.x * t, to.global_position.y, p.z + v.z * t)
		var place := Vector2(q.x, q.z)
		_falling.append([t, to.id, h, place, wide * 1.3 + 0.012])
		_note(from, to.id, h, a, 0.05, place, wide * 1.3 + 0.012, t)
	else:
		_note(from, NOWHERE, h, a, 0.05, Vector2.ZERO, 0.0, 0.0)


func _hear_fall(much: float, u: Dictionary, t: float) -> void:
	var item: Item = u.get("item")
	var place := Vector3(u.x, u.y, u.z)
	var what := "grain_pour" if item == null or ml(item) < 30.0 else "grain_heap"
	Sfx.hold("grains", what, place, clampf(0.25 + much * 0.05, 0.25, 0.9))


func _lands(id: int, h: Dictionary, where: Vector2, wide: float) -> void:
	if balls.has(id):
		balls[id].falls = true
	_arrive(id, h, where, wide)


# ---------------------------------------------------------------- something is poured over it

## Liquids ask: cooked rice that no water stands on drinks by itself what is poured over it, and shows where that was
func takes(it: Item) -> bool:
	var l := lot(it)
	if l == null or l.empty() or l.done < 0.55 or l.thirst() <= 0.0 or it.kind == "":
		return false
	var b: Brew = _soup.brews.get(it.id) if _soup else null
	return (b == null or b.amount() < 12.0) and l.drunk < l.thirst() * 1.25


func pour_in(it: Item, what: Dictionary, degrees: float, place: Vector3) -> void:
	var l := lot(it)
	var p := it.global_transform.affine_inverse() * place
	var at_ := Vector2(p.x, p.z)
	var ml := Brew.amount_of(what)
	var was := l.heat
	l.heat = lerpf(l.heat, degrees, clampf(ml / maxf(l.grams() + l.drunk, 1.0), 0.0, 1.0))
	l.done = l.done if l.done > 1.0 else minf(1.0, l.done + ml / l.thirst() * 0.3)
	var egg := {}
	var mixed := Lot.dye_of_mix(what)
	for k: String in what:
		var much: float = what[k]
		if much <= 0.0:
			continue
		if k.begins_with("~"):
			if k not in [Brew.CREAM, Brew.COOKED]:
				l.parts[k] = l.parts.get(k, 0.0) + much
			continue
		if k.begins_with("%"):                               # lentils, peas, flakes of egg that swam in it: they lie among the grains now
			var kind := Brew.name_of(k)
			if k == "%" + kind and Grain.ALL.has(kind):
				l.put(Lot.handful({kind: much}, {drunk = what.get(k + ".w", 0.0), done = float(what.get(k + ".d", 0.0)) / much, heat = degrees, loose = l.loose, starch = l.starch}), at_, 0.05)
			continue
		if k.begins_with("#"):                               # and small pieces
			var kind := k.substr(1)
			if Grain.ALL.has(Larder.SAME.get(kind, kind)):
				l.put(Lot.handful({Larder.SAME.get(kind, kind): much * 6.0}, {done = l.done, heat = degrees, loose = l.loose, starch = l.starch}), at_, 0.05)
			continue
		if not Brew.KINDS.has(k):
			continue
		if k in ["egg_white", "egg_yolk"]:
			egg[k] = much
			continue
		if float(Larder.line(k).fat) > 50.0:
			l.oil += much
			continue
		var dyes: Array = DYES.get(k, [])
		if dyes:
			l.drunk += much
			l.parts[dyes[0]] = l.parts.get(dyes[0], 0.0) + much * float(dyes[1])
			l.heap.stain(at_, maxf(0.022, l.heap.cell * 1.1), (dyes[2] as Color) * minf(much * 0.20, 1.0))
		else:
			l.drinks(k, much)
			l.heap.stain(at_, maxf(0.022, l.heap.cell * 1.1), mixed * minf(much * 0.20, 1.0))
	if egg:                                                  # it runs between the grains, raw at first: see _sets()
		l.put(Lot.handful(egg, {done = l.done, heat = was, loose = l.loose, starch = l.starch, eggs = 0.0}), at_, 0.045)
	_fresh[it.id] = 0.0
	_dirty[it.id] = true


## Raw egg between the grains sets on a hot floor, or when they are hot enough themselves
func _sets(dt: float) -> void:
	for id: int in lots:
		var l: Lot = lots[id]
		if l.eggs < 1.0:
			var it := kitchen.thing(id)
			var hot := maxf(smoothstep(58.0, 80.0, l.heat), fire_under(it) if it else 0.0)
			l.eggs = minf(1.0, l.eggs + dt * 0.16 * hot)
			_dirty[id] = true


## liquids that leave their colour: [what is in them, grams of it in a millilitre, colour as in Mass, how strongly a millilitre colours each gram of rice that drinks it]
const DYES := {saffron_water = ["saffron", 0.008, Color(1.0, 0, 0, 0), 9.0], sour_red = ["tomato_paste", 0.05, Color(0, 0.6, 0.1, 0), 1.3]}


# ---------------------------------------------------------------- eating

var _meals := {}                 # vessel id -> millilitres that were there when somebody began to eat


## Dish asks. Rolls that lie there too speak for all of it, see DolmaStation.eats
func eats(it: Item) -> Dictionary:
	if it.card.get("refills", false) or lot(it) == null or lot(it).empty() or kitchen.ask("speaks_for", it):
		return {}
	var l := lot(it)
	var said := {how = "pot", bites = bites(it), loose = l.loose, starch = l.starch, golden = l.mean()[1].a, with = []}
	var all := Morsels.at(kitchen)
	for o in kitchen.riders(it):                             # meat on rice. `with`: whose bites are in here already, see cooking/one_dish.gd
		var has: int = said.bites.size()
		for p in kitchen.parts:
			var own: Dictionary = p.eats(o) if p.has_method("eats") else {}
			said.bites.append_array(own.get("bites", []))
		if all and o.card.get("food", false) and said.bites.size() == has:
			said.bites.append(all.bite(o))
		if said.bites.size() > has:
			said.with.append(o.id)
	var b: Brew = _soup.brews.get(it.id) if _soup and not it.card.has("pool") else null      # a frying pan tells of its sauce itself
	if b and not b.empty():
		said.brew = b
	said.what = "soup" if b and b.amount() > (l.grams() + l.drunk) * 0.5 else "rice"
	return said


## what lies loose in there as one bite, see Morsel.bite. Egg that ran into it is one of its own: that may still be raw. None if there is nothing
func bites(it: Item) -> Array:
	var l := lot(it)
	if l == null or l.empty():
		return []
	var mix := {}
	var tastes := {}
	var egg := {}
	for k: String in l.parts:
		if k == "~fried":
			continue
		if k.begins_with("~"):
			tastes[k.substr(1)] = l.parts[k]
		elif k in ["egg_white", "egg_yolk"]:
			egg[k] = l.parts[k]
		else:
			mix[k] = l.parts[k]
	if l.oil > 0.0:
		mix.dihn = l.oil * 0.92
	var soaked := {water = maxf(0.0, l.drunk - Brew.amount_of(l.with))}
	for k: String in l.with:
		soaked[k] = l.with[k]
	var brown: float = maxf(maxf(l.mean()[1].a, l.crust * 0.25), l.toast)
	var tossed := float(l.parts.get("~fried", 0.0)) > l.grams() * 0.3
	var fried := it.card.has("pool") or l.done > 0.5 and l.toast > 0.12 or tossed
	var out := []
	if mix:
		out.append({id = "lot", kind = l.kind(), grams = Lot.weigh(mix), size = 0.007, done = l.done, brown = brown, black = smoothstep(Browning.DARK, Browning.COAL, l.crust) * 0.6, dry = 1.0 - smoothstep(0.55, 0.9, l.drunk / maxf(l.thirst(), 0.1)) if l.thirst() > 0.0 else 0.0,
			gave = 0.0, fine = 0.0, how = "pan" if fried else "pot" if l.done > 0.05 else "", tastes = tastes, soaked = soaked, mix = mix, heat = l.heat, tossed = tossed})
	if egg:
		out.append({id = "lot_egg", kind = "fried_egg", grams = Lot.weigh(egg), size = 0.012, done = l.eggs, brown = brown * 0.5, black = 0.0, dry = 0.0, gave = 0.0, fine = 0.0, how = "pan" if fried else "pot", tastes = {}, soaked = {}, mix = egg, heat = l.heat})
	return out


## Somebody eats from it: 0 all is there, 1 all is gone. Called on every device
func eaten_from(it: Item, share: float) -> void:
	var l := lot(it)
	if l == null or l.empty():
		return
	if not _meals.has(it.id):
		_meals[it.id] = l.heap.ml
	var goes := l.heap.ml - float(_meals[it.id]) * (1.0 - clampf(share, 0.0, 1.0))
	if share > 0.97:
		l.clear()
	elif goes > 0.0:
		var r := l.heap.rim.x
		l.take(goes, Vector2(0.12 * r * sin(share * 21.0), r * (share * 1.3 - 0.75)), r * 0.6)      # from one side to the other
	_fresh[it.id] = 0.0
	_dirty[it.id] = true


## what fingers bring up from there: a few grains that stick together
func handful(it: Item) -> Node3D:
	var l := lot(it)
	if l == null or l.empty() or kitchen.ask("speaks_for", it):
		return null
	if _pinch == null:
		_pinch = HeapView.grain(4, 46, 8, 0.0062)
	var m := MeshInstance3D.new()
	m.mesh = _pinch
	var c := StandardMaterial3D.new()
	var look := l.mean()
	c.albedo_color = colours({parts = l.parts, share = look[0], tint = look[1], done = l.done})[4].linear_to_srgb()
	c.roughness = 0.8
	m.material_override = c
	return m


static var _pinch: ArrayMesh


## Several eat from one big tray, see travelers/feast.gd. Rolls that lie on it come first, their part answers then
func fish_on(tray: Item) -> HeapView:
	var l := lot(tray)
	return views.get(tray.id) if l and not l.empty() and tray.card.get("takes_flip", false) and not kitchen.ask("speaks_for", tray) else null


const FINGERS := 42.0            # millilitres they take at a time


func bite(food: HeapView, place: Vector2, _wide: float) -> void:
	var it := food.get_parent() as Item
	if it == null or lot(it) == null:
		return
	_eats(it, place)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_eats.rpc(it.id, place)


@rpc("authority", "reliable", "call_remote", 6)
func _hear_eats(id: int, place: Vector2) -> void:
	var it := kitchen.thing(id)
	if it and lots.has(id) and place.is_finite():
		_eats(it, place)


func _eats(it: Item, place: Vector2) -> void:
	var l := lot(it)
	if l.heap.ml < FINGERS * 1.5:
		l.clear()
	else:
		l.take(FINGERS, place, 0.030)
	_fresh[it.id] = 0.0
	_dirty[it.id] = true


## what something falls into that starts here and flies this way: {y, item (or none), x, z}
func below(p: Vector3, v: Vector3, but: Item) -> Dictionary:
	var y := kitchen.top_at(Vector2(p.x, p.z)) if kitchen.table_gap(Vector2(p.x, p.z)) < 0.01 else Clearing.high(Vector2(p.x, p.z))
	var best := {y = y, x = p.x, z = p.z}
	for turn in 2:
		var t := sqrt(maxf(p.y - float(best.y), 0.0) / 4.9)
		var q := p + Vector3(v.x, 0, v.z) * t
		var on := Vector2(q.x, q.z)
		best = {y = kitchen.top_at(on) if kitchen.table_gap(on) < 0.01 and p.y > kitchen.top_at(on) - 0.05 else Clearing.high(on), x = q.x, z = q.z}
		for o in _open:
			if o == but or o.global_basis.y.y < 0.8 or p.y < o.global_position.y:
				continue
			var w := inside(o)
			var d := Vector2(q.x - o.global_position.x, q.z - o.global_position.z)
			if d.length() < float(w[-1][0]) + 0.008:
				var l := lot(o)
				var r := d.rotated(o.global_rotation.y)
				var high := o.global_position.y + (l.heap.high_at(r.x, r.y) if l else float(w[0][1]))
				if _soup and _soup.tops.has(o.id) and _soup.wet(o):
					high = maxf(high, _soup.tops[o.id].high)
				if high > best.y - 0.002:
					best = {y = high, item = o, x = q.x, z = q.z}
	return best


## big ones fall one by one, lentils are flat, all the rest is like rice
func falls_as(h: Dictionary) -> GrainRain:
	var big := Balls.big_in(h.parts)
	return singles[big] if big else flat_rain if float(h.parts.get("lentils", 0.0)) + float(h.parts.get("bulgur", 0.0)) > Lot.weigh(h.parts) * 0.5 else rain


## how much the grains hold on to each other, 0..1: cooked ones do
static func sticks(h: Dictionary) -> float:
	return clampf(float(h.get("done", 0.0)) * 2.0 - 0.6, 0.0, 1.0) * (1.0 - 0.8 * clampf(float(h.get("loose", 1.0)), 0.0, 1.0))


## flour falls as a veil, not as grains
static func powder(h: Dictionary) -> bool:
	var fine := 0.0
	for k: String in h.parts:
		fine += h.parts[k] * (1.0 if Grain.line(k).look == 2 and not Grain.line(k).has("dye") else -1.0)
	return fine > 0.0


## a few colours as they are in this handful, for what flies
static func colours(h: Dictionary, flies := false) -> Array:
	var out := []
	var s: Color = h.share
	var t: Color = h.tint
	var cooked := clampf(h.get("done", 0.0), 0.0, 1.0)
	var col := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	for k: String in h.parts:
		if k.begins_with("~") or Grain.line(k).has("dye"):
			continue
		var g := Grain.line(k)
		var c: Color = (g.raw as Color).lerp(g.done, cooked)
		col[g.what] += Vector4(c.r, c.g, c.b, 1.0) * float(h.parts[k])
	for i in 9:
		var x := (i + 0.5) / 9.0 * (s.r + s.g + s.b + s.a)
		var w := 0 if x < s.r else 1 if x < s.r + s.g else 2 if x < s.r + s.g + s.b else 3
		var q: Vector4 = col[w] if col[w].w > 0.0 else col[0] if col[0].w > 0.0 else Vector4(0.8, 0.74, 0.6, 1.0)
		var c := Color(q.x / q.w, q.y / q.w, q.z / q.w)
		c = c.lerp(c * Color(1.0, 0.72, 0.2), clampf(t.r * (0.5 + i / 9.0), 0.0, 1.0))
		c = c.lerp(c * Color(0.70, 0.26, 0.12), clampf(t.g * (0.6 + i / 11.0), 0.0, 1.0))
		if (i * 4 % 9 + 0.5) / 9.0 < t.a * 2.2:              # golden ones among them
			c = Browning.colour(c, 0.45)
		out.append((Balls.paler(c) if flies else c).srgb_to_linear())
	return out


# ---------------------------------------------------------------- playing together

func _say() -> void:
	if not _friends():
		_out.clear()
		_mixes.clear()
		_dirty.clear()
		return
	for k: Vector2i in _out:
		var o: Array = _out[k]
		_hear_move.rpc(k.x, k.y, o[0], o[1], o[2], o[3], o[4], o[5])
	_out.clear()
	for id: int in _mixes:
		_hear_mix.rpc(id, _mixes[id])
	_mixes.clear()
	_truth += TELL
	if _truth >= TRUTH:
		_truth = 0.0
		if _late > 0 and kitchen.host():
			_late -= 1
			for id: int in lots:
				_dirty[id] = true
		if kitchen.host() and _dirty:
			var out := {}
			for id: int in _dirty.keys():
				if lots.has(id) and (float(_fresh.get(id, 99.0)) < 1.2 or _flies_to(id)):      # the friends wouldn't take it now, with hands or grains in it: a little later
					continue
				if lots.has(id):
					out[id] = lots[id].pack()
				_dirty.erase(id)
			if out:
				_hear_truth.rpc(out)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_move(from: int, to: int, h: Dictionary, a: Vector2, wide: float, b: Vector2, wide_b: float, falls: float) -> void:
	if not _fair(h) or not a.is_finite() or not b.is_finite() or not is_finite(wide) or not is_finite(wide_b):
		return
	var it := kitchen.thing(from)
	if it and lots.has(from):
		var l: Lot = lots[from]
		var got := l.take(h.ml, a, wide)
		h = h if got.is_empty() else h
		_fresh[from] = 0.0
		if falls > 0.0 or to == NOWHERE and l.heap.rim.y > 0.0 and a.length() > l.heap.rim.x * 0.7:
			var lip := it.global_transform * Vector3(a.x, l.heap.rim.y, a.y)
			var out := it.global_basis * Vector3(a.x, 0, a.y).normalized()
			var v := Vector3(out.x, 0, out.z) * 0.24 + Vector3.DOWN * 0.12
			var u := below(lip, v, it)
			if not (balls.has(from) and balls[from].visible and balls[from].rolls):      # those have gone over the lip here already
				falls_as(h).pour(h.ml, lip, v, Vector3(0.012, 0.004, 0.012), lip.y - u.y, colours(h, true), 0.0 if to >= 0 else LIES, powder(h), sticks(h))
			_hear_fall(h.ml, u, falls)
	if to >= 0:
		if falls > 0.0:
			_falling.append([falls, to, h, b, wide_b])
		else:
			_arrive(to, h, b, wide_b)
	if kitchen.host():
		_dirty[from] = true
		_dirty[to] = true


static func _fair(h: Dictionary) -> bool:
	if not h.get("parts") is Dictionary or not h.get("share") is Color or not h.get("tint") is Color or not h.get("ml") is float or not is_finite(h.ml) or h.ml < 0.0 or h.ml > 30000.0:
		return false
	for k: Variant in h.parts:
		if not (k is String or k is StringName) or not h.parts[k] is float or not is_finite(h.parts[k]) or h.parts[k] < 0.0 or h.parts[k] > 30000.0:
			return false
	for k: String in ["drunk", "oil", "done", "starch", "loose", "broken", "crust", "heat"]:
		if h.has(k) and not (h[k] is float and is_finite(h[k])):
			return false
	return true


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_mix(id: int, s: PackedFloat32Array) -> void:
	var it := kitchen.thing(id)
	if it == null or s.size() > 240:
		return
	for x in s:
		if not is_finite(x) or absf(x) > 2.0:
			return
	for i in range(0, s.size() - 5, 6):
		_stir(it, Vector2(s[i], s[i + 1]), s[i + 2], s[i + 3], Vector2(s[i + 4], s[i + 5]))


@rpc("authority", "reliable", "call_remote", 6)
func _hear_truth(w: Dictionary) -> void:
	for id: int in w:
		var it := kitchen.thing(id)
		if it and not inside(it).is_empty() and float(_fresh.get(id, 99.0)) > 0.8 and not _flies_to(id):
			_lot_of(it).unpack(w[id])


func _flies_to(id: int) -> bool:
	return _falling.any(func(f: Array) -> bool: return f[1] == id)


func pack() -> Dictionary:
	var out := {}
	for id: int in lots:
		if not lots[id].empty():
			out[id] = lots[id].pack()
	if _falling:                                             # and what is in the air just now
		out[FLIES] = _falling.map(func(f: Array) -> Array: return [f[0], f[1], (f[2] as Dictionary).duplicate(true), f[3], f[4]])
	return out


func unpack(w: Dictionary) -> void:
	_look_round()
	_falling.clear()
	for id: int in lots:
		lots[id].clear()
	for id: int in w:
		if id == FLIES:
			_falling = (w[id] as Array).duplicate(true)
			continue
		var it := kitchen.thing(id)
		if it and not inside(it).is_empty():
			_lot_of(it).unpack(w[id])


## everything back to the start. Only the host is asked
func tidy() -> void:
	_fresh_start()
	if _friends():
		_hear_tidy.rpc()


@rpc("authority", "reliable", "call_remote", 6)
func _hear_tidy() -> void:
	_fresh_start()


func _fresh_start() -> void:
	_falling.clear()
	_out.clear()
	for id: int in lots.keys():
		lots[id].clear()
		var it := kitchen.thing(id)
		if it and it.card.has("grains"):
			_stock(it)
