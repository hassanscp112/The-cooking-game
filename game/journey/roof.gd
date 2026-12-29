class_name JourneyRoof
extends Node3D
## The cloth roof of the open cart. Hassan, 2026-12-28: "the cloth roof doesnt make sense where did it come out from?", and 2026-12-29 about carrying:
## "must be real, not them flying into my hands". So one sees all of it arrive, and does all of it by hand: a traveler has four hoops, a shelf and a
## roll of cloth on the back and sets them down by the cart. The rope is cut, the bundle falls apart into six things (roof_part.gd), the cook takes them
## one by one, puts each where its outline is, and pulls the cloth over the hoops.
##   wears(stands, side)    what of it is on the cart; `side`: 1 the roll was hung up from the road, -1 from the camp
##   pull(0..1)             how far the cloth is: first it is folded open to both sides, then it goes over the hoops
##   place(slot, side)      where a piece belongs, in the world as long as the cart stands
## All of it follows the size of the cart, OpenCart.HALF. No higher than now: the village's roofed bridge leaves only a few centimetres.

const LONG := OpenCart.HALF.x + 0.12         # half of the cloth, along the cart
const DRY := Vector4(-0.45, OpenCart.PARKED.origin.z + 0.12, OpenCart.HALF.x + 0.70, OpenCart.HALF.y + 0.39)      # what stays dry: x, z, half of it along x and z
const RACK := Vector2(-OpenCart.HALF.x - 0.59, 0.57)      # six more crates beside the back board, at the right hand of who cuts there: its middle. The horse's end stays free for the driver
const FAR := OpenCart.HALF.x - 0.05          # where the outer hoops stand
const NEAR := 0.98                           # and the inner ones: on the road three sit between them on the side of the bed, see SEAT in travel/travel.gd
const HOOPS: Array[float] = [-FAR, -NEAR, NEAR, FAR]       # none in the middle: there one stands and looks
const FOOT := OpenCart.HALF.y + 0.04         # half as wide as a hoop is at its feet
const BENT := OpenCart.HALF.y + 0.02         # and where its bow begins
const LEG := OpenCart.TOP - 0.1              # so high begins a hoop,
const SIDE := 1.98                           # so high the bow begins,
const BOW := 0.44                            # and so much higher is its top
const HIGH := SIDE + BOW - LEG               # a whole hoop
const KIT := {bowl = [0.36, 0.0, -0.56], knot = [0.0, 0.30, -0.40], half = [0.62, 0.32], high = HIGH}
const THICK := 0.022
const BOARD := 0.082                         # so high above its feet is the lower board of the shelf,
const NEXT := 0.42                           # and the other one above that
const ROLL := 0.105                          # how thick the cloth is, folded in three and rolled up,
const HALF := 0.60                           # and half as long as that
const SPREAD := 0.28                         # so much of the pulling folds it open
const SLOTS := 6                             # four hoops, the shelf, the cloth

var stands := PackedByteArray([0, 0, 0, 0, 0, 0])      # by slot: 1 + the number of the piece that is there, 0: none
var side := 1.0
var _parts: Array[MeshInstance3D] = []       # the hoops, the shelf
var _t := 1.0                                # since the last piece came
var _cloth := MeshInstance3D.new()
var _far := -1.0
var _solid := StaticBody3D.new()


# ------------------------------------------------------------ the pieces, each in its own space, their zero on the ground they stand on

static func hoop_way(bends := 6) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(0, 0, -FOOT)])
	for i: int in range(1, bends + 1) if bends < 9 else range(0, bends + 2):      # finer for the eyes, simpler for what bumps into it
		var a: float = PI * i / (bends + 1.0)
		out.append(Vector3(0, SIDE - LEG + BOW * sin(a), -BENT * cos(a)))
	out.append(Vector3(0, 0, FOOT))
	return out


static func hoop(g: Grey) -> void:
	var way := hoop_way(11)
	for i in way.size() - 1:
		g.rod(way[i], way[i + 1], THICK, 0.52, 6)


## two boards on two posts, and two bent bars that go under the bed of the cart. Its back is at +z
static func shelf(g: Grey) -> void:
	for y: float in [BOARD, BOARD + NEXT]:
		g.box(Vector3(0, y - 0.015, 0), Vector3(0.54, 0.015, 0.18), 0.50)
	for x: float in [-0.52, 0.52]:
		g.box(Vector3(x, BOARD + 0.19, 0.15), Vector3(0.02, 0.215, 0.02), 0.40)
	for z: float in [-0.13, 0.13]:
		g.rod(Vector3(-0.52, 0.026, z), Vector3(0.50, 0.026, z), 0.026, 0.40, 6)
		g.rod(Vector3(0.50, 0.026, z), Vector3(0.84, 0.026, -0.27 if z < 0.0 else -0.20), 0.022, 0.36, 6)


# ------------------------------------------------------------ as somebody brings it

## where piece `i` is in the bundle. The bundle's zero is on the ground under its middle, whoever unties it stands at its -z
static func in_kit(i: int) -> Transform3D:
	match i:
		4: return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0, -0.19))
		5: return Transform3D(Basis(Vector3.UP, PI), Vector3(0, BOARD + NEXT, -0.19))
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, THICK, 0.045 + 0.046 * i))


## And where it lies when the rope is gone: the shelf stands there with the roll on it, the hoops tip over backwards, one after the other.
## `k`: 0 they still stand, 1 they lie
static func falls(i: int, at: Transform3D, k: float) -> Transform3D:
	if i > 3:
		return on_ground(at * in_kit(i), 0.0 if i == 4 else BOARD + NEXT)
	var turn: float = [0.10, -0.07, 0.05, -0.03][i]
	var foot := Vector3([-0.05, 0.06, -0.03, 0.0][i] * k, 0, lerpf(0.045 + 0.046 * i, [0.16, 0.30, 0.20, 0.36][i], k))
	var t := at * Transform3D(Basis(Vector3.UP, turn * k), foot)
	var ahead := (t.basis * Vector3(0, 0, 1)).normalized()
	var a := Vector2(t.origin.x, t.origin.z)
	var out := Vector2(ahead.x, ahead.z)
	var rise := (Clearing.high(a + out * HIGH) - Clearing.high(a)) / HIGH      # it lies as the ground lies, on whatever is highest there
	var up := 0.0
	for q: Vector2 in [Vector2(-FOOT, 0.0), Vector2(FOOT, 0.0), Vector2(-BENT, 0.6), Vector2(BENT, 0.6), Vector2(-0.54, 1.3), Vector2(0.54, 1.3), Vector2(0.0, HIGH - 0.02)]:
		up = maxf(up, Clearing.high(a + out * q.y + Vector2(out.y, -out.x) * q.x) - Clearing.high(a) - rise * q.y)
	t.origin.y = Clearing.high(a) + up * k + THICK + (3 - i) * 0.047 * k
	return t * Transform3D(Basis(Vector3.RIGHT, k * (PI * 0.5 - atan(rise))) * Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)


static func on_ground(t: Transform3D, up: float) -> Transform3D:
	t.origin.y = Clearing.high(Vector2(t.origin.x, t.origin.z)) + up + 0.002
	return t


static func kit() -> MeshInstance3D:
	var g := Joinery.new()
	for i in 5:
		g.on = in_kit(i)
		if i < 4:
			hoop(g)
		else:
			shelf(g)
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Joinery.wood()
	var cloth := MeshInstance3D.new()
	cloth.name = "Cloth"
	cloth.mesh = RoofPart.look(5)
	cloth.transform = in_kit(5)
	cloth.material_override = Linen.mat()
	m.add_child(cloth)
	return m


## two ropes round it, one above the other and never across
static func kit_rope() -> MeshInstance3D:
	var l := Linen.new()
	for y: float in [0.24, 0.60]:
		var front := -0.375 if y < 0.5 else -0.305
		var wide := FOOT + 0.035
		var q := [Vector3(-0.56, y, front), Vector3(0.56, y, front), Vector3(wide, y, 0.02), Vector3(wide, y, 0.215), Vector3(-wide, y, 0.215), Vector3(-wide, y, 0.02)]
		q.append(q[0])
		l.rope(PackedVector3Array(q), 0.012, 0.92, 6)
		l.rope(PackedVector3Array([Vector3(-0.026, y + 0.014, front - 0.012), Vector3(0, y, front - 0.020), Vector3(0.026, y - 0.014, front - 0.012)]), 0.016, 0.98, 6)      # the knot
		l.rope(PackedVector3Array([Vector3(0.018, y - 0.008, front - 0.018), Vector3(0.034, y - 0.05, front - 0.026), Vector3(0.030, y - 0.13, front - 0.020)]), 0.009, 0.88, 5, 0.5)
	var m := MeshInstance3D.new()
	m.mesh = l.mesh()
	m.material_override = Linen.mat()
	return m


# ------------------------------------------------------------ on the cart

## what goes there
static func kind_of(slot: int) -> String:
	return RoofPart.KINDS[slot]


static func place(slot: int, side_ := 1.0) -> Transform3D:
	if slot < 4:
		return Transform3D(Basis(), OpenCart.PARKED.origin + Vector3(HOOPS[slot], LEG, 0))
	if slot == 4:
		return Transform3D(Basis(), Vector3(RACK.x, OpenCart.TOP - BOARD, RACK.y))
	return Transform3D(Basis(Vector3.UP, 0.0 if side_ > 0.0 else PI), RoofCloth.smooth(0.0, 0.0 if side_ > 0.0 else 1.0) + Vector3(0, 0, side_) * ROLL - Vector3(0, ROLL, 0))


## The outline of what is still missing in this slot. For the cloth it is the whole roof
static func outline(slot: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Outline_%d" % slot
	if slot < 5:
		m.mesh = RoofPart.look(slot)
		m.transform = place(slot)
	else:
		var l := Linen.new()
		RoofCloth.lay(l, 1.0, 1.0)
		m.mesh = l.mesh()
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _init() -> void:
	name = "Roof"
	for i in 5:
		var m := MeshInstance3D.new()
		m.name = "Hoop_%d" % (i + 1) if i < 4 else "Shelf"
		m.mesh = RoofPart.look(i)
		m.material_override = RoofPart.mat(i)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.transform = place(i)
		m.visible = false
		add_child(m)
		_parts.append(m)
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


func wears(stands_: PackedByteArray, side_: float) -> void:
	stands = stands_.duplicate()
	if side != side_:
		side = side_
		_far = -1.0
	for i in 5:
		_parts[i].visible = stands[i] > 0
	_cloth.visible = stands[5] > 0
	_solid.collision_layer = 1 if stands[4] > 0 else 0


## a piece was just put there: the whole of it shakes a little, and one hears it
func lands(slot: int) -> void:
	_t = 0.0
	var at := global_transform * place(slot, side).origin + Vector3.UP * (0.6 if slot < 4 else 0.1)
	if slot < 5:
		Sfx.play("wood_knock", at, 1.0, 0.85 + 0.09 * slot)
		Sfx.play("creak", at, 0.35, 1.2)
	else:
		Sfx.play("soft", at, 1.0, 0.8)
		Sfx.play("rustle", at, 0.8, 0.8)


func _process(dt: float) -> void:
	if Linen.wet != JourneyRain.now:                         # soon soaked, and slow to dry
		Linen.soak(move_toward(Linen.wet, JourneyRain.now, dt * (0.08 if JourneyRain.now > Linen.wet else 0.012)))
	if _t < 1.0:
		_t = minf(1.0, _t + dt / 0.4)
		position.y = 0.0 if _t >= 1.0 else -0.008 * sin(TAU * 2.0 * _t) * (1.0 - _t)


static func _open(k: float) -> float:
	return clampf(k / SPREAD, 0.0, 1.0)


static func _over(k: float) -> float:
	return clampf((k - SPREAD) / (1.0 - SPREAD), 0.0, 1.0)


## 0: the cloth hangs rolled up at the side it came from. 1: it is over all the hoops, down to the other side
func pull(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if k == _far:
		return
	_far = k
	var l := Linen.new()
	if k <= 0.0:                                             # as it was brought
		l.on = place(5, side)
		RoofCloth.roll(l)
		l.on = Transform3D()
		RoofCloth.hang(l, side)
	else:
		var over := _over(k)
		RoofCloth.lay(l, over, side)
		if over < 1.0:                                       # what is not over the hoops is still rolled up, and first one draws that apart
			RoofCloth.rolled(l, _open(k), over, lerpf(ROLL, 0.022 + 0.046 * sqrt(1.0 - over), _open(k)), side)
	_cloth.mesh = l.mesh()


## where the edge of the cloth is, for a hand that has it `x` from the middle of the cart
func edge(k: float, x: float) -> Vector3:
	var half := lerpf(HALF, LONG, _open(k)) - 0.14
	return global_transform * RoofCloth.smooth(clampf(x, -half, half), _over(k) if side > 0.0 else 1.0 - _over(k))


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + NEXT]:
		for k in 3:
			out.append(Transform3D(Basis(), Vector3(RACK.x + 0.35 * (1 - k), y, RACK.y)))
	return out
