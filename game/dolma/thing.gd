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


# ---------------------------------------------------------------- the dishes one takes from never get empty

## where the onions end and the vegetables begin in the basket, on its own x
const HALVES := 0.012
var _pile: Node3D


func _heap_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	if kind == "leaf_dish":                                  # a stack of leaves, out of salt water
		var v := WrapsView.new(9, true)
		for i in 9:
			var w := Wrap.new()
			w.seed = float(i % 2) + rng.randf() * 0.98
			v.put(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.03) * Basis.from_scale(Vector3(0.96, 1, 0.96)), Vector3(0, 0.017 + i * 0.0035, 0)) * Transform3D(Basis(), Vector3(0, 0, Wrap.LONG * 0.5)), w, 0.0, 0.0)
		v.count(9)
		v.room(AABB(Vector3(-0.13, 0, -0.13), Vector3(0.26, 0.12, 0.26)))
		_pile = v
	elif kind == "rib_dish":
		var v := VegView.new(8, true)
		for i in 8:
			var low := i < 5
			var a := (i - 2) * 0.035 if low else (i - 6) * 0.034
			v.thing(i, Transform3D(Basis(Vector3.UP, (0.35 if low else -0.9) + rng.randf_range(-0.15, 0.15)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), Vector3(a * 0.35, 0.027 if low else 0.049, a)), "rib", rng.randf())
		v.count(8)
		_pile = v
	else:                                                    # boiled onions on one side, vegetables on the other
		var v := VegView.new(16, true)
		var plan := [["bulb", -.080, -.038, 0], ["bulb", -.034, -.074, 0], ["bulb", -.086, .030, 0], ["bulb", -.030, -.006, 0], ["bulb", -.036, .060, 0], ["bulb", -.060, .000, 1], ["bulb", -.048, -.045, 1],
			["zucchini", .070, -.066, 0], ["aubergine", .074, -.012, 0], ["zucchini", .078, .034, 0], ["pepper", .030, -.052, 0], ["tomato", .040, .070, 0], ["tomato", .084, .072, 0], ["pepper", .052, .010, 1], ["tomato", .060, -.044, 1], ["zucchini", .056, .052, 1]]
		for i in plan.size():
			var o: Array = plan[i]
			var r: float = Wrap.BODY[o[0]][0].y if Wrap.BODY.has(o[0]) else 0.029
			v.thing(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.6, 0.6) + (0.0 if o[0] == "zucchini" else rng.randf() * TAU)) * Basis(Vector3.BACK, 0.0 if r < 0.028 else rng.randf_range(0.2, 1.1)) * Basis(Vector3.RIGHT, rng.randf() * TAU), Vector3(o[1], 0.013 + r + (0.040 if o[3] else 0.0), o[2])), o[0], rng.randf())
		v.count(plan.size())
		_pile = v
	_pile.no_shade()
	add_child(_pile)


## what the hand takes out of the basket there: "onion" or "cup". Out of the others: always the same
func gives(place: Vector3) -> String:
	if kind == "veg_basket":
		return "onion" if (global_transform.affine_inverse() * place).x < HALVES else "cup"
	return "leaf" if kind == "leaf_dish" else "rib" if kind == "rib_dish" else ""


## The one that a hand takes next: how it lies there, in the world. A leaf's zero is its stalk, of all others it is the middle
func next_one(what: String, see: Basis) -> Transform3D:
	if what == "leaf":                                       # its stalk towards whoever takes it
		return Transform3D(see, global_position + Vector3.UP * 0.052 + see.z * Wrap.LONG * 0.5)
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
