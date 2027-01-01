class_name JourneyRoof
extends Node3D
## The cloth roof of the open cart. Hassan, 2026-12-28: "the cloth roof doesnt make sense where did it come out from?"; 2026-12-30: "more easy and gamified",
## "i still want immersion in stuff that are effortless to the player". So one sees all of it arrive, and then it takes two moves: a traveler has it on the
## back, four hoops pushed together with the cloth folded on them, and a shelf, and sets it down by the cart. The rope is cut, and one takes the roof, sets it
## onto one end of the cart and pulls it along: hoop after hoop drops into its place, and the cloth opens behind them. The shelf one hangs up beside it.
##   wears(stands, from)    what of it is on the cart; `from`: -1 the roof was set onto the end where one cuts, 1 onto the horse's end
##   pull(0..1)             how far it is pulled. `shown` follows that calmly, for everybody
##   place(slot, from)      where a piece belongs, in the world as long as the cart stands
## All of it follows the size of the cart, OpenCart.HALF. No higher than now: the village's roofed bridge leaves only a few centimetres.

const PARKED := OpenCart.PARKED.origin       # the middle of the cart, on the ground
const LONG := OpenCart.HALF.x + 0.12         # half of the cloth, along the cart
const DRY := Vector4(-0.45, OpenCart.PARKED.origin.z + 0.12, OpenCart.HALF.x + 0.70, OpenCart.HALF.y + 0.39)      # what stays dry: x, z, half of it along x and z
const RACK := OpenCart.SHELF      # six more crates beside the back board, at the right hand of who cuts there: its middle. The horse's end stays free for the driver
const FAR := OpenCart.HALF.x - 0.05          # where the outer hoops stand
const NEAR := 0.98                           # and the inner ones: on the road three sit between them on the side of the bed, see SEAT in travel/travel.gd
const HOOPS: Array[float] = [-FAR, -NEAR, NEAR, FAR]       # none in the middle: there one stands and looks
const FOOT := OpenCart.HALF.y + 0.058        # half as wide as a hoop is at its feet: they stand in irons on the cart's sides, close to the planks that hang down there
const BENT := OpenCart.HALF.y + 0.02         # and where its bow begins
const LEG := OpenCart.TOP - 0.1              # so high begins a hoop,
const SIDE := 1.98                           # so high the bow begins,
const BOW := 0.44                            # and so much higher is its top
const HIGH := SIDE + BOW - LEG               # a whole hoop
const KIT := {bowl = [0.36, 0.0, -0.56], knot = [0.0, 0.30, -0.40], half = [0.62, 0.32], high = HIGH + 0.06}
const THICK := 0.022
const BOARD := OpenCart.UNDER                # so high above its feet is the lower board of the shelf,
const NEXT := 0.42                           # and the other one above that
const APART := 0.060                         # from hoop to hoop when they are pushed together
const LAST := 0.95                           # so far it is pulled when all hoops stand: then the last bit of cloth comes over the end
const FOLD := 0.070                          # so high the folds stand when all of it is folded
const TAKES := 3.4                           # seconds one cook pulls it from end to end
const HOOD := 0                              # what it is made of, and what `stands` counts: the roof itself,
const SHELF := 1                             # and the shelf
const SLOTS := 2

var stands := PackedByteArray([0, 0])        # 1: it is on the cart
var from_ := -1.0
var shown := 0.0                             # how far it is pulled, as one sees it
var _want := 0.0
var _hoops: Array[MeshInstance3D] = []
var _shelf: MeshInstance3D
var _t := 1.0                                # since the last piece came
var _cloth := MeshInstance3D.new()
var _drawn := -1.0
var _heard := 0.0                            # how far it was when the cloth was heard last
var _solid := StaticBody3D.new()


# ------------------------------------------------------------ the pieces, each in its own space, their zero on the ground they stand on

static func hoop_way(bends := 6) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(0, 0, -FOOT)])
	for i: int in range(1, bends + 1) if bends < 9 else range(0, bends + 2):      # finer for the eyes, simpler for what bumps into it
		var a: float = PI * i / (bends + 1.0)
		out.append(Vector3(0, SIDE - LEG + BOW * sin(a), -BENT * cos(a)))
	out.append(Vector3(0, 0, FOOT))
	return out


## What the hoops stand in, on both sides of the cart: an iron under each foot, bent up before it. Open to both ends, for they are pushed along there.
## They are there from the first day. In the cart's own space
static func irons(g: Grey) -> void:
	var low := LEG - 0.005
	for x in HOOPS:
		for s: float in [-1.0, 1.0]:
			g.box(Vector3(x, low + 0.012, s * (FOOT - THICK - 0.003)), Vector3(0.055, 0.021, 0.003), 0.8)      # against the plank
			g.box(Vector3(x, low - 0.004, s * (FOOT + 0.001)), Vector3(0.055, 0.005, THICK + 0.007), 0.85)
			g.box(Vector3(x, low + 0.012, s * (FOOT + THICK + 0.005)), Vector3(0.055, 0.021, 0.0035), 0.95)


static func hoop(g: Grey) -> void:
	var way := hoop_way(11)
	for i in way.size() - 1:
		g.rod(way[i], way[i + 1], THICK, 0.52, 6)


## Two boards on two posts, and under them two bars that reach out before it: those go in under the table at the back of the cart, into the irons there.
## On the ground it stands on them. Its back is at +z
static func shelf(g: Grey) -> void:
	for y: float in [BOARD, BOARD + NEXT]:
		g.box(Vector3(0, y - 0.015, 0), Vector3(0.54, 0.015, 0.18), 0.50)
	for x: float in [-0.52, 0.52]:
		g.box(Vector3(x, BOARD + 0.19, 0.15), Vector3(0.02, 0.215, 0.02), 0.40)
	g.box(Vector3(0, BOARD - 0.049, 0.132), Vector3(0.53, 0.019, 0.024), 0.38)      # there one has hold of it
	for b in OpenCart.BARS:
		var a := Vector3(b[0].x, 0.021, b[0].y)
		var e := Vector3(b[1].x, 0.021, b[1].y)
		var turn := Basis.looking_at(e - a)
		g.box((a + e) * 0.5, Vector3(0.019, 0.019, a.distance_to(e) * 0.5), 0.36, turn)
		e = a.lerp(e, 0.50)                                  # and under the board they are as high as there is room
		g.box((a + e) * 0.5 + Vector3(0, 0.0365, 0), Vector3(0.019, 0.0175, a.distance_to(e) * 0.5), 0.34, turn)


## The roof as it is brought and carried: four hoops side by side, and all the cloth folded on their bows. Its zero is between their feet
static func hood(g: Grey, l: Linen) -> void:
	for n in 4:
		g.on = Transform3D(Basis(), Vector3((n - 1.5) * APART, 0, 0))
		hoop(g)
	l.on = Transform3D(Basis(), -PARKED - Vector3(0, LEG, 0))
	RoofCloth.gather(l, -1.5 * APART - 0.035, 1.5 * APART + 0.035, -LONG, LONG, FOLD)
	l.on = Transform3D()


# ------------------------------------------------------------ as somebody brings it

## where piece `i` is in the bundle. The bundle's zero is on the ground under its middle, whoever unties it stands at its -z
static func in_kit(i: int) -> Transform3D:
	if i == SHELF:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0, -0.19))
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, THICK, 0.135))


## And where it is when the rope is gone: the shelf stands there, and the roof leans against it. `k`: 0 it still stands, 1 it leans
static func falls(i: int, at: Transform3D, k: float) -> Transform3D:
	var t := at * in_kit(i)
	if i == HOOD:
		t.basis = at.basis * Basis(Vector3.RIGHT, -0.066 * k) * Basis(Vector3.UP, PI * 0.5)
	return on_ground(t, THICK if i == HOOD else 0.0)


static func on_ground(t: Transform3D, up: float) -> Transform3D:
	t.origin.y = Clearing.high(Vector2(t.origin.x, t.origin.z)) + up + 0.002
	return t


static func kit() -> MeshInstance3D:
	var g := Joinery.new()
	g.on = in_kit(SHELF)
	shelf(g)
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Joinery.wood()
	for i in 2:
		var q := MeshInstance3D.new()
		q.name = ["Hoops", "Cloth"][i]
		q.mesh = RoofPart.look(HOOD) if i == 0 else RoofPart.cloth()
		q.transform = in_kit(HOOD)
		q.material_override = Joinery.wood() if i == 0 else Linen.mat()
		m.add_child(q)
	return m


## two ropes round it, one above the other and never across
static func kit_rope() -> MeshInstance3D:
	var l := Linen.new()
	for y: float in [0.24, 0.46]:
		var front := -0.375
		var wide := FOOT + 0.035
		var q := [Vector3(-0.56, y, front), Vector3(0.56, y, front), Vector3(wide, y, 0.02), Vector3(wide, y, 0.262), Vector3(-wide, y, 0.262), Vector3(-wide, y, 0.02)]
		q.append(q[0])
		l.rope(PackedVector3Array(q), 0.012, 0.92, 6)
		l.rope(PackedVector3Array([Vector3(-0.026, y + 0.014, front - 0.012), Vector3(0, y, front - 0.020), Vector3(0.026, y - 0.014, front - 0.012)]), 0.016, 0.98, 6)      # the knot
		l.rope(PackedVector3Array([Vector3(0.018, y - 0.008, front - 0.018), Vector3(0.034, y - 0.05, front - 0.026), Vector3(0.030, y - 0.13, front - 0.020)]), 0.009, 0.88, 5, 0.5)
	var m := MeshInstance3D.new()
	m.mesh = l.mesh()
	m.material_override = Linen.mat()
	return m


# ------------------------------------------------------------ on the cart

## The hoops in the order in which they come to stand
static func order(from: float) -> Array:
	return [0, 1, 2, 3] if from < 0.0 else [3, 2, 1, 0]


## Where every hoop is along the cart, by hoop, when it is pulled so far. What stands stays, the others go along pushed together
static func hoops_at(k: float, from: float) -> PackedFloat32Array:
	var o := order(from)
	var i := standing(k, from) - 1
	var out := PackedFloat32Array([0, 0, 0, 0])
	var gone := 2.0 * FAR * clampf(k / LAST, 0.0, 1.0)
	for n in 4:
		out[o[n]] = HOOPS[o[n]]
		if n > i:
			var a: float = absf(HOOPS[o[i]] - HOOPS[o[0]])
			var b: float = absf(HOOPS[o[i + 1]] - HOOPS[o[0]])
			var next := lerpf(a + APART, b, inverse_lerp(a, b, gone))
			out[o[n]] = HOOPS[o[0]] - from * (next + APART * (n - i - 1))
	return out


## so many of them stand
static func standing(k: float, from: float) -> int:
	var o := order(from)
	var gone := 2.0 * FAR * clampf(k / LAST, 0.0, 1.0) + 0.0005
	return o.filter(func(i: int) -> bool: return absf(HOOPS[i] - HOOPS[o[0]]) <= gone).size()


## how far that is for the ring, 0..1: a quarter for each hoop
static func part(k: float, from: float) -> float:
	if k >= 1.0:
		return 1.0
	var n := standing(k, from)
	if n == 4:
		return 0.999
	var o := order(from)
	var a: float = absf(HOOPS[o[n - 1]] - HOOPS[o[0]])
	var b: float = absf(HOOPS[o[n]] - HOOPS[o[0]])
	return minf(0.25 * (n + inverse_lerp(a, b, 2.0 * FAR * k / LAST)), 0.999)


## what goes there
static func kind_of(slot: int) -> String:
	return RoofPart.KINDS[slot]


static func place(slot: int, from := -1.0) -> Transform3D:
	if slot == SHELF:
		return Transform3D(Basis(), Vector3(RACK.x, OpenCart.TOP - BOARD, RACK.y))
	return Transform3D(Basis(), PARKED + Vector3(HOOPS[order(from)[0]] - from * 1.5 * APART, LEG, 0))


## The outline of what is still missing in this slot: the whole roof, or the shelf
static func outline(slot: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Outline_%d" % slot
	if slot == SHELF:
		m.mesh = RoofPart.look(slot)
		m.transform = place(slot)
	else:
		var l := Linen.new()
		RoofCloth.lay(l, -LONG, LONG, [])
		m.mesh = l.mesh()
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _init() -> void:
	name = "Roof"
	var g := Joinery.new()
	hoop(g)
	var one := g.mesh()
	for i in 5:
		var m := MeshInstance3D.new()
		m.name = "Hoop_%d" % (i + 1) if i < 4 else "Shelf"
		m.mesh = one if i < 4 else RoofPart.look(SHELF)
		m.material_override = Joinery.wood()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.transform = place(SHELF)
		m.visible = false
		add_child(m)
		if i < 4:
			_hoops.append(m)
		else:
			_shelf = m
	_cloth.name = "Cloth"
	_cloth.material_override = Linen.mat()
	_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloth.visible = false
	add_child(_cloth)
	_solid.name = "Shelf_Solid"
	_solid.collision_layer = 0
	_solid.collision_mask = 0
	for y: float in [OpenCart.TOP, OpenCart.TOP + NEXT]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.08, 0.03, 0.36)
		c.shape = b
		c.position = Vector3(RACK.x, y - 0.015, RACK.y)
		_solid.add_child(c)
	add_child(_solid)


func wears(stands_: PackedByteArray, from: float) -> void:
	stands = stands_.duplicate()
	if from_ != from:
		from_ = from
		_drawn = -1.0
	for m in _hoops:
		m.visible = stands[HOOD] > 0
	_cloth.visible = stands[HOOD] > 0
	_shelf.visible = stands[SHELF] > 0
	_solid.collision_layer = 1 if stands[SHELF] > 0 else 0


## a piece was just put there: the whole of it shakes a little, and one hears it
func lands(slot: int) -> void:
	_knock(place(slot, from_).origin + Vector3.UP * (0.6 if slot == HOOD else 0.1), 1)


func _knock(at: Vector3, nth: int) -> void:
	_t = 0.0
	Sfx.play("wood_knock", global_transform * at, 1.0, 0.80 + 0.07 * nth)
	Sfx.play("creak", global_transform * at, 0.35, 1.2)


func _process(dt: float) -> void:
	if Linen.wet != JourneyRain.now:                         # soon soaked, and slow to dry
		Linen.soak(move_toward(Linen.wet, JourneyRain.now, dt * (0.08 if JourneyRain.now > Linen.wet else 0.012)))
	if _t < 1.0:
		_t = minf(1.0, _t + dt / 0.4)
		position.y = 0.0 if _t >= 1.0 else -0.008 * sin(TAU * 2.0 * _t) * (1.0 - _t)
	if shown != _want:                                       # what one hears of comes in steps, what one sees doesn't
		var was := standing(shown, from_)
		shown = move_toward(shown, _want, dt * maxf(1.6 / TAKES, (_want - shown) * 9.0))
		var now := standing(shown, from_)
		if now > was:
			_knock(place(HOOD).origin * Vector3(0, 1, 1) + Vector3(HOOPS[order(from_)[now - 1]], 0.6, 0), now)
		if shown - _heard > 0.13:
			_heard = shown
			Sfx.play("rustle", global_transform * Vector3(lead().x, 2.1, PARKED.z), 0.55, 0.78)
		_draw()


## `at_once`: that is how it is, nobody pulls
func pull(k: float, at_once := false) -> void:
	_want = clampf(k, 0.0, 1.0)
	if at_once or _want < shown:
		shown = _want
		_heard = shown
		_draw()


func _draw() -> void:
	if shown == _drawn:
		return
	_drawn = shown
	var at := hoops_at(shown, from_)
	for i in 4:
		_hoops[i].transform = Transform3D(Basis(), PARKED + Vector3(at[i], LEG, 0))
	var l := Linen.new()
	var n := standing(shown, from_)
	var o := order(from_)
	var way := -from_                                        # 1: it is pulled towards +x
	var ties := o.slice(0, n)
	if shown >= 1.0:
		RoofCloth.lay(l, -LONG, LONG, ties)
	else:
		var over := smoothstep(LAST, 1.0, shown)             # the last bit comes over the end
		var first: float = at[o[0]] - way * (LONG - FAR) * smoothstep(0.0, 0.06, shown)      # and the first bit hangs over the other end
		var edge: float = at[o[n]] if n < 4 else at[o[3]] + way * (LONG - FAR) * over
		var end: float = at[o[3]] + way * 0.035 if n < 4 else edge + way * lerpf(0.050, 0.012, over)
		RoofCloth.lay(l, minf(first, edge), maxf(first, edge), ties)
		var rest := absf(way * LONG - edge) / (2.0 * LONG)      # how much is still folded
		RoofCloth.gather(l, edge - way * 0.035, end, edge, way * LONG, lerpf(0.012, FOLD, sqrt(rest)))
	_cloth.mesh = l.mesh()


## the hoop that goes ahead, where it is now: its foot on the side of the road is at +z
func lead() -> Vector3:
	return PARKED + Vector3(hoops_at(shown, from_)[order(from_)[3]], LEG, 0)


## and the last one of those that still go along
func trail() -> Vector3:
	return PARKED + Vector3(hoops_at(shown, from_)[order(from_)[mini(standing(shown, from_), 3)]], LEG, 0)


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + NEXT]:
		for k in 3:
			out.append(Transform3D(Basis(), Vector3(RACK.x + 0.35 * (1 - k), y, RACK.y)))
	return out
