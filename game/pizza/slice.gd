class_name PizzaSlice
extends Item
## What the knife leaves of a pizza: a half of it, a slice, or whatever shape somebody cuts. It is a thing like any other: it can be taken by
## its crust, laid on a plate, given to somebody, or cut again. While it is hot its tip hangs down.

## what all slices of one pizza have in common
class Whole:
	extends RefCounted
	var id := 0                          # the number its dough had
	var looks := {}                      # what is drawn -> its paint
	var see: PizzaPiece.Sight
	var grams := 0.0                     # of the dough alone
	var area := 0.07
	var crust := {}                      # a bite of the dough, baked
	var hot := 1.0                       # how hot it was when it was first cut, 0 to 1
	var since := 0.0                     # and when that was, seconds
	var lines := []                      # the cuts, on the pizza: which way they went, radians, and how far beside the middle
	var start := {}                      # the whole pizza before the first cut, for friends who come later, see Pizzas.pack()
	var cuts := []                       # and every cut since: [what was cut, which way, how far beside the middle, the two that came of it]

	func warm() -> float:
		return hot * exp(-(Time.get_ticks_msec() * 0.001 - since) / 70.0)


var whole: Whole
var piece: PizzaPiece
var crust := Vector3.ZERO                # where fingers take it: the middle of its crust
var out := Vector3.BACK                  # and from there away from its tip
var _mats: Array[ShaderMaterial] = []
var sag := 0.0                           # so far it hangs down, a metre away from its crust
var clings := 0                          # so many strands of cheese still hold it back, see CheeseStrings
var _heavy := 0.1
var _all: PizzaPiece                     # as it was before somebody took a bite
var _bites := []                         # its tip and its crust then


func _dress() -> void:
	card = Cards.all[kind]
	skin = MeshInstance3D.new()
	add_child(skin)
	if piece:
		_be()


## takes on its shape
func _be() -> void:
	for c in skin.get_children():
		c.queue_free()
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()
	_mats.clear()
	for m: Array in piece.meshes():
		var n := skin
		if m[0] != "body":
			n = MeshInstance3D.new()
			skin.add_child(n)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.mesh = m[1]
		var look: Material = (whole.looks[m[0]] as Material).duplicate()
		n.material_override = look
		if look is ShaderMaterial:
			_mats.append(look)
	var h := ConvexPolygonShape3D.new()
	h.points = piece.hull()
	h.margin = 0.0008
	var b := CollisionShape3D.new()
	b.shape = h
	add_child(b)
	# the crust is what lies furthest from the middle of the pizza; a piece without any has its longest side there
	out = Vector3(piece.middle.x, 0, piece.middle.y).normalized() if piece.middle.length() > 0.02 else Vector3.BACK
	var far := 0.0
	_wide = 0.0
	for p in piece.rim:
		var q := p - piece.middle
		_wide = maxf(_wide, q.length())
		far = maxf(far, Vector3(q.x, 0, q.y).dot(out))
	crust = out * (far - 0.016) + Vector3.UP * 0.011
	_heavy = maxf(0.02, grams() * 0.001)
	mass = _heavy
	card = card.duplicate()
	card.mass = mass
	card.solid = [{box = crust, half = Vector3(minf(0.04, _wide * 0.6), 0.010, 0.014), turn = Basis(Vector3.UP.cross(out), Vector3.UP, out)}, {box = Vector3(0, 0.006, 0), half = Vector3(_wide * 0.5, 0.005, _wide * 0.5)}]
	card.grips = [{ball = crust, r = 0.010}]
	if _wide < 0.17:                                         # more than that is no slice yet
		card.eaten = {how = "bite", from = out * -_tip() + Vector3.UP * 0.008, to = out * far + Vector3.UP * 0.008, sound = "crust", loud = 0.5, first = 0.30}
	for m in _mats:
		m.set_shader_parameter("frozen", true)
		m.set_shader_parameter("held_at", crust)
		m.set_shader_parameter("sag", sag)


## how far its tip is from its middle
func _tip() -> float:
	var least := 0.0
	for p in piece.rim:
		least = minf(least, Vector3(p.x - piece.middle.x, 0, p.y - piece.middle.y).dot(out))
	return -least


## Bitten off from the tip on: its own cut makes the new end, so one sees dough, sauce and cheese there. The rest stays where it is in the hand
func eaten_to(share: float) -> void:
	if piece == null or share <= 0.0 or share >= 1.0:
		return
	if _all == null:
		_all = piece
		var s := Ware.shape(self)
		_bites = [s.from, s.to]
	var way := (_bites[1] - _bites[0]) as Vector3
	var from := _all.middle + Vector2(_bites[0].x, _bites[0].z) + Vector2(way.x, way.z) * share
	var dir := Vector2(way.x, way.z).normalized().rotated(0.30 * sin(share * 40.0))      # no mouth bites straight
	var two := _all.split(dir, dir.dot(from))
	if two.is_empty():
		return
	piece = two[0] if dir.dot((two[0] as PizzaPiece).middle - (two[1] as PizzaPiece).middle) > 0.0 else two[1]
	piece.middle = _all.middle
	_be()
	card.eaten.from = _bites[0]
	card.eaten.to = _bites[1]


func shapes_middle() -> Vector3:
	return Vector3(0, 0.008, 0)


func one_of_many() -> bool:
	return true


## in the hand: fingers under the crust, thumb on it, the tip away from you
func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	var y := (Vector3.DOWN + Vector3.UP.cross(out) * side * 0.30).normalized()
	var z := (out - y * out.dot(y)).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, crust - b * Vector3(-0.010 * side, -0.027, -0.058))


func _process(dt: float) -> void:
	if whole == null:
		return
	var pull := _heavy + (minf(34.0, 2.5 * clings) if holders else 0.0)      # the hand has to pull it off slowly
	if absf(mass - pull) > 0.001:
		mass = pull if pull > mass else maxf(pull, mass - dt * 45.0)
	var want := 0.0
	if holders:
		want = 0.35 + 1.05 * smoothstep(0.1, 0.8, whole.warm())
	if absf(want - sag) > 0.004:
		sag = lerpf(sag, want, 1.0 - exp(-dt * (5.0 if want > sag else 14.0)))
		for m in _mats:
			m.set_shader_parameter("sag", sag)


# ---------------------------------------------------------------- to be eaten

## grams of all of it
func grams() -> float:
	var g := whole.grams * piece.area / whole.area + piece.sauce
	for th: Array in piece.things:
		g += float(th[4].grams) * float(th[5])
	return g


## what is in it, for the Dish. The same food in many bits is one bite
func bites() -> Array:
	var all := {}
	var base: Dictionary = whole.crust.duplicate(true)
	var part := piece.area / whole.area
	base.grams = whole.grams * part
	for t: String in base.tastes:
		base.tastes[t] *= part
	base.soaked = {tomato_sauce = piece.sauce} if piece.sauce > 0.1 else {}
	for th: Array in piece.things:
		var b: Dictionary = th[4]
		var g := float(b.grams) * float(th[5])
		if g <= 0.0:
			continue
		if not all.has(b.kind):
			all[b.kind] = b.duplicate(true)
			all[b.kind].grams = 0.0
			for which: String in ["tastes", "soaked"]:
				all[b.kind][which] = {}
			for n: String in ["done", "brown", "black", "dry", "gave", "fine", "heat"]:
				all[b.kind][n] = 0.0
		var a: Dictionary = all[b.kind]
		for n: String in ["done", "brown", "black", "dry", "gave", "fine", "heat"]:      # by weight
			a[n] = (float(a[n]) * float(a.grams) + float(b[n]) * g) / (float(a.grams) + g)
		a.grams += g
		a.size = maxf(a.size, b.size)
		for which: String in ["tastes", "soaked"]:
			Flavour.add(a[which], b[which], th[5])
	return [base] + all.values()


func heat() -> float:
	return 20.0 + 72.0 * whole.warm()
