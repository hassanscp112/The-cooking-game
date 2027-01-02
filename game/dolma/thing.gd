class_name DolmaThing
extends Item
## A thing of the rice and dolma station: like any other, only painted from its own picture. `scale` in its card makes all of it smaller.

func _dress() -> void:
	card = Cards.all[kind]
	var s: float = card.get("scale", 1.0)
	if s != 1.0 and not card.has("scaled"):
		card = _smaller(card, s)
		Cards.all[kind] = card
	super._dress()
	if card.has("paint"):
		skin.material_override = Paint.mat(card.paint, 0.0, card.get("tint", Color.WHITE))
	skin.scale = Vector3.ONE * s
	_wide *= s
	if kind in ["leaf_dish", "rib_dish", "veg_basket"]:
		_heap_up()


# ---------------------------------------------------------------- the dishes one takes from

## On a journey they get empty, see Stock.pile(): so many leaves, boiled onions, vegetables and chops are in full ones. Elsewhere there are always more
const FULL := {leaf = 60, onion = 20, cup = 24, rib = 16}
const WARE := "dolma_basket"
static var FILLED := load("res://market/filled.gd")
## where the onions end and the vegetables begin in the basket, on its own x
const HALVES := 0.012
const LEAF := 0.0035             # one on top of the other
## how the vegetables lie in the basket: what, where, which way, how steep. None goes through another or through the wall
const HEAP := [["bulb", -.014, .040, .014, 1.35, -.29], ["bulb", -.051, .041, .073, 2.62, .30], ["bulb", -.080, .041, -.013, 2.58, .29], ["bulb", -.027, .041, -.072, 1.40, .26],
	["zucchini", .036, .029, -.014, 5.35, -.04], ["zucchini", .048, .033, -.071, 5.78, .15], ["pepper", .034, .041, .065, .33, .04], ["tomato", .029, .077, -.039, -.31, -.50], ["tomato", .024, .084, .020, 3.27, 1.08],
	["bulb", -.065, .079, .028, 3.71, -.01], ["bulb", -.076, .073, -.068, .91, -.22], ["aubergine", .036, .067, -.095, 2.77, -.19], ["pepper", .092, .059, .011, 4.54, .41], ["tomato", .024, .091, .097, 3.33, .13]]

var _pile: Node3D
var _lies := []                  # [which of them, where, what, its seed]: what one sees in it when it is full, the ones on top last
var _see := {}                 # which -> so many of these one sees now
var _stock: Stock
var _pours := 0.0


func _heap_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	if kind == "leaf_dish":                                  # a stack of leaves, out of salt water
		_pile = WrapsView.new(9, true)
		for i in 9:
			var s := float(i % 2) + rng.randf() * 0.98
			_lies.append(["leaf", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.03) * Basis.from_scale(Vector3(0.96, 1, 0.96)), Vector3(0, 0.017 + i * LEAF, 0)) * Transform3D(Basis(), Vector3(0, 0, Wrap.LONG * 0.5)), "leaf", s])
		_pile.room(AABB(Vector3(-0.13, 0, -0.13), Vector3(0.26, 0.12, 0.26)))
	elif kind == "rib_dish":
		_pile = VegView.new(8, true)
		for i in 8:
			var low := i < 5
			var a := (i - 2) * 0.035 if low else (i - 6) * 0.034
			_lies.append(["rib", Transform3D(Basis(Vector3.UP, (0.35 if low else -0.9) + rng.randf_range(-0.15, 0.15)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), Vector3(a * 0.35, 0.027 if low else 0.049, a)), "rib", rng.randf()])
	else:                                                    # boiled onions on one side, vegetables on the other
		_pile = VegView.new(14, true)
		for o: Array in HEAP:
			_lies.append(["onion" if o[0] == "bulb" else "cup", Transform3D(Basis(Vector3.UP, o[4]) * Basis(Vector3.BACK, o[5]) * Basis(Vector3.RIGHT, rng.randf() * TAU), Vector3(o[1], o[2], o[3])), o[0], rng.randf()])
	_pile.no_shade()
	add_child(_pile)
	_looks()


## only as many of them as there are, the ones on top go first
func _looks() -> void:
	var now := {}
	for l: Array in _lies:
		now[l[0]] = now.get(l[0], 0) + 1
	for what: String in now:
		now[what] = ceili(now[what] * (_stock.share(what) if _stock else 1.0) - 0.001)
	if now == _see:
		return
	_see = now
	var n := 0
	var so := {}
	for l: Array in _lies:
		so[l[0]] = so.get(l[0], 0) + 1
		if so[l[0]] > now[l[0]]:
			continue
		if _pile is WrapsView:
			var w := Wrap.new()
			w.seed = l[3]
			_pile.put(n, l[1], w, 0.0, 0.0)
		else:
			_pile.thing(n, l[1], l[2], l[3])
		n += 1
	_pile.count(n)


func _process(dt: float) -> void:
	if _pile == null:
		return
	if _stock == null and kitchen and is_inside_tree():
		_stock = kitchen.get_node_or_null("Stock")
		for what: String in FULL if _stock else {}:
			if _lies.any(func(l: Array) -> bool: return l[0] == what):
				_stock.pile(what, WARE, self, FULL[what])
	_looks()


func has(what: String) -> bool:
	return _stock == null or _stock.piled(what) > 0


## somebody pours a whole basket for dolma out over it: every dish gets its own
func gets_pieces(lip: Vector3, dt: float) -> void:
	_pours += dt
	while _pours > 0.055:
		_pours -= 0.055
		var all := _stock.piles_of(WARE)
		var to := (all.pick_random() as Stock.Pile).node as DolmaThing
		var l: Array = to._lies.pick_random()
		Toss.at(kitchen).go(FILLED.alone(l[2]), Transform3D(Basis(Vector3.UP, randf() * TAU), lip), func() -> Variant: return to.global_transform * (l[1] as Transform3D) if is_instance_valid(to) else null)


## what the hand takes out of the basket there: "onion" or "cup". Out of the others: always the same
func gives(place: Vector3) -> String:
	var what := "leaf" if kind == "leaf_dish" else "rib" if kind == "rib_dish" else ""
	if kind == "veg_basket":
		what = "onion" if (global_transform.affine_inverse() * place).x < HALVES else "cup"
	return what if what and has(what) else ""


## the top one of those that are left. Empty: as if it was full, for then nobody asks
func _top(what: String) -> Array:
	var so := 0
	var top := []
	for l: Array in _lies:
		if l[0] == what:
			so += 1
			if so <= maxi(_see.get(what, 0), 1):
				top = l
	return top


func _is_full(what: String) -> bool:
	return _see.get(what, 0) == _lies.filter(func(l: Array) -> bool: return l[0] == what).size()


## The one that a hand takes next: how it lies there, in the world. A leaf's zero is its stalk, of all others it is the middle
func next_one(what: String, see: Basis) -> Transform3D:
	if what == "leaf":                                       # its stalk towards whoever takes it
		return Transform3D(see, global_position + Vector3.UP * (0.052 - LEAF * (_lies.size() - maxi(_see.leaf, 1))) + see.z * Wrap.LONG * 0.5)
	if not _is_full(what):                                   # not so high any more
		var at: Vector3 = global_transform * ((_top(what)[1] as Transform3D).origin + Vector3.UP * 0.004)
		return Transform3D(global_basis * Basis(Vector3.UP, -0.9), at) if what == "rib" else Transform3D(see, at + see.z * 0.06) if what == "onion" else Transform3D(Basis(Vector3.UP, 0.4) * RollBoard.UPRIGHT, at)
	if what == "rib":
		return global_transform * Transform3D(Basis(Vector3.UP, -0.9), Vector3(0, 0.056, 0.0))
	if what == "onion":
		return Transform3D(see, global_transform * Vector3(-0.058, 0.085, -0.020) + see.z * 0.06)
	return Transform3D(Basis(Vector3.UP, 0.4) * RollBoard.UPRIGHT, global_transform * Vector3(0.058, 0.085, 0.004))


## the same words for everybody, see DolmaStation.tell
func does(what: String, a: Array, _who: int) -> void:
	if what == "rib" and kind == "rib_dish" and a.size() == 2 and a[0] is int and a[1] is float and is_finite(a[1]) and kitchen.thing(a[0]) == null:       # [number of the thing, its own]: the first of a handful
		var w := Wrap.new()
		w.kind = "rib"
		w.seed = clampf(a[1], 0.0, 0.999)
		w.tight = 0.4
		var it := kitchen.make("rolls", a[0], next_one("rib", Basis()).translated(Vector3.DOWN * w.girth())) as Rolls
		it.hold_these([w] as Array[Wrap])


## the same card for a smaller thing
static func _smaller(c: Dictionary, s: float) -> Dictionary:
	var out := c.duplicate(true)
	out.scaled = true
	for w: Array in out.get("holds", []) + out.get("heap", []):
		w[0] *= s
		w[1] *= s
	for o: Dictionary in out.solid + out.grips:
		for w: Array in o.get("wall", []):
			w[0] *= s
			w[1] *= s
		for k: String in ["thick", "floor", "to_y", "can", "r", "rim", "y", "bar", "to", "ball", "box", "half", "egg", "edge"]:
			if o.has(k):
				o[k] *= s
	if out.has("tray"):
		out.tray *= s
	return out
