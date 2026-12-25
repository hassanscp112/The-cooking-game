class_name Topping
extends Node
## What comes on to the food in a flatbread, by hand: pickles and onion strewn out of their bowls (strew/strew.gd lets them fall), and sauce off the
## spoon. It lies where it fell, goes with the bread, is closed up with it and bitten off with it. A child of Shawarma.
##
## Whoever does it sees every piece at once. A moment after the last one it becomes one more entry in the bread's list, and so everybody has it.

const LATE := 0.30                       # seconds after the last piece
const MOST := 60.0                       # grams of one kind in one bread. What comes after that only seasons it
const ROOM := Vector2(0.026, 0.100)      # half of where it lies in the bread: across, along
const FIST := 0.030                      # and a hand that holds the bread closes it from here on
const DOTS := 0.0050                     # metres between two dabs of sauce
const THIN := 0.55                       # a spoon lays it on this much thinner here than on a whole fish

var kitchen: Kitchen
var shawarma: Shawarma
var _drafts := {}                        # "number kind" -> what I have put there just now, and nobody knows yet
var _due := 0.0


## the bread this belongs to, if it is open: it lies on that bread, in it, or is it
func bread_of(on: Item) -> Flatbread:
	var b := on as Flatbread
	if b == null and on:
		b = on.inside as Flatbread
	return b if b and b.roll.w < 0.9 and b.eaten <= 0.0 and not b.shelved else null


func is_piece(what: String) -> bool:
	return Garnish.KINDS.has(what)


func grams_of(b: Flatbread, what: String) -> float:
	var g := 0.0
	for e in b.filling:
		if e.get("what", "") == what:
			g += float(e.get("grams", 0.0))
	return g + float(_drafts.get(_key(b, what), {}).get("grams", 0.0))


func _key(b: Flatbread, what: String) -> String:
	return "%d %s" % [b.id, what]


func _draft(b: Flatbread, what: String) -> Dictionary:
	var k := _key(b, what)
	if not _drafts.has(k):
		_drafts[k] = {bread = b, what = what, grams = 0.0, own = PackedFloat32Array(), hue = Color.WHITE, tastes = {}, t = 0.0}
	_drafts[k].t = 0.0
	return _drafts[k]


## how far down along the bread one gets at what is in it
static func open_to(b: Flatbread) -> float:
	return ROOM.y if b.holders.is_empty() else FIST


## The other hand holds the open bread before you, across, so that one sees into it and strews along it. Says where the
## middle of what is open is
static func before_you(f: FlatHands) -> Vector3:
	var see := f.cook.facing()
	var p := f.cook.head + see * Vector3(-0.05, -0.28, -0.39)
	f._meet = Transform3D(see * Basis(Vector3.RIGHT, 0.50) * Basis(Vector3.UP, (PI * 0.5 - 0.30) * f.other().side), p)
	return f._meet * Vector3(0, 0, -0.035)


## see strew/strew.gd. With 0 grams the question is only whether it may
func strewn(on: Item, what: String, grams: float, place: Vector3) -> bool:
	var b := bread_of(on)
	if b == null or on != b and not is_piece(what):          # salt on the meat of a kebab is for the kebab
		return false
	if grams <= 0.0:
		return true
	if not is_piece(what) or grams_of(b, what) >= MOST:
		if Morsels.at(kitchen):
			Morsels.at(kitchen).season(b, {salt = grams} if what == "salt" else Flavour.of(what, grams))
		return true
	var d := _draft(b, what)
	d.grams += grams
	_due += grams * Garnish.A_GRAM
	var p := b.global_transform.affine_inverse() * place
	var more := PackedFloat32Array()
	while _due >= 1.0:
		_due -= 1.0
		var a := randf() * TAU
		var r := sqrt(randf())
		more.append_array([snappedf(clampf(p.x + cos(a) * r * 0.026, -ROOM.x, ROOM.x), 0.001), snappedf(clampf(p.z + sin(a) * r * 0.040, -ROOM.y, open_to(b)), 0.001), snappedf(randf_range(-1.0, 1.0) * PI * 0.5, 0.01)])
	d.own.append_array(more)
	shawarma.bundle_of(b).draft(what, more, d.hue)
	return true


## One stroke of the spoon over what is in the bread, from here to there: across and along it, metres. The same amount as on a fish, only thinner
func stroke(tool: SauceTool, b: Flatbread, from: Vector2, to: Vector2) -> void:
	var far := from.distance_to(to)
	var some := minf(tool.ml, float(tool.card.coat) * THIN * 2.0 * float(tool.card.wide) * far * 1000.0)
	if some < 0.05:
		return
	var d := _draft(b, "sauce")
	d.hue = tool.hue
	Flavour.add(d.tastes, Flavour.of_liquid(tool.give(some)))
	d.grams += some
	var n := maxi(1, roundi(far / DOTS))
	var way := atan2(to.x - from.x, to.y - from.y)
	var more := PackedFloat32Array()
	for i in n:
		var p := from.lerp(to, (i + 0.5) / n)
		more.append_array([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(way, 0.01), snappedf(some / n, 0.01)])
	d.own.append_array(more)
	d.tool = tool
	shawarma.bundle_of(b).draft("sauce", more, d.hue)


func _process(dt: float) -> void:
	for k: String in _drafts.keys():
		var d: Dictionary = _drafts[k]
		d.t += dt
		if not is_instance_valid(d.bread):
			_drafts.erase(k)
		elif d.t > LATE or d.own.size() > 280:
			_drafts.erase(k)
			_done(d)


## it is enough for now: into the list it goes
func _done(d: Dictionary) -> void:
	var b: Flatbread = d.bread
	shawarma.bundle_of(b).no_draft(d.what)
	var own: PackedFloat32Array = d.own
	var step := 4 if d.what == "sauce" else 3
	if own.size() < step:                                    # too little to be seen, but one tastes it
		if Morsels.at(kitchen) and is_piece(d.what):
			Morsels.at(kitchen).season(b, Flavour.of(d.what, d.grams))
		return
	var from := INF
	var to := -INF
	for i in range(1, own.size(), step):
		from = minf(from, own[i])
		to = maxf(to, own[i])
	var long := maxf(0.04, to - from)
	var e := {place = Vector3(0, 0, snappedf((from + to) * 0.5, 0.001)), length = snappedf(long, 0.001), width = ROOM.x * 2.0, thick = snappedf(d.grams * 1.3e-6 / (long * ROOM.x * 2.0), 0.0001),
			turn = 0.0, grams = snappedf(d.grams, 0.1), own = own, by = "shawarma", what = d.what}
	if d.what == "sauce":
		e.hue = d.hue
		if Morsels.at(kitchen):
			Morsels.at(kitchen).season(b, d.tastes)
		if is_instance_valid(d.get("tool")) and shawarma._friends():
			_say_spent.rpc(d.tool.id, d.tool.ml)
	else:
		e.bites = [Morsel.new().bite(d.what, snappedf(d.grams, 0.1), 0.03, 0.0)]
	b.put_in(e)


## the others see that there is less on the spoon
@rpc("any_peer", "reliable", "call_remote", 4)
func _say_spent(id: int, ml: float) -> void:
	var t := kitchen.thing(id) as SauceTool
	if t and is_finite(ml) and ml >= 0.0 and ml < t.ml:
		t.give(t.ml - ml)
