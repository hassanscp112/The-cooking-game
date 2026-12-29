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
const DRY := Vector4(-0.45, -0.05, OpenCart.HALF.x + 0.70, 0.97)      # what stays dry: x, z, half of it along x and z
const RACK := Vector2(-OpenCart.HALF.x - 0.59, 0.57)      # six more crates beside the back board, at the right hand of who cuts there: its middle. The horse's end stays free for the driver
const FAR := OpenCart.HALF.x - 0.05          # where the outer hoops stand
const NEAR := 0.98                           # and the inner ones: on the road three sit between them on the side of the bed, see SEAT in travel/travel.gd
const HOOPS: Array[float] = [-FAR, -NEAR, NEAR, FAR]       # none in the middle: there one stands and looks
const LEG := OpenCart.TOP - 0.1              # so high begins a hoop,
const SIDE := 1.98                           # so high the bow begins,
const BOW := 0.44                            # and so much higher is its top
const HIGH := SIDE + BOW - LEG               # a whole hoop
const KIT := {bowl = [0.36, 0.0, -0.56], knot = [0.0, 0.30, -0.40], half = [0.62, 0.32], high = HIGH}
const THICK := 0.022
const BOARD := 0.082                         # so high above its feet is the lower board of the shelf,
const NEXT := 0.42                           # and the other one above that
const LAST := 0.95                           # the cloth lies over the hoops from this part of the half circle to 1 - this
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

static func hoop_way() -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(0, 0, -0.62)])
	for i in 6:
		var a := PI * (i + 1) / 7.0
		out.append(Vector3(0, SIDE - LEG + BOW * sin(a), -0.60 * cos(a)))
	out.append(Vector3(0, 0, 0.62))
	return out


static func hoop(g: Grey) -> void:
	var way := hoop_way()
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


static func roll(g: Grey) -> void:
	var at := Vector3(0, ROLL, 0)
	g.rod(at - Vector3(HALF, 0, 0), at + Vector3(HALF, 0, 0), ROLL, 0.62, 12)
	for x: float in [-1.0, 1.0]:                             # one looks into the end of the roll
		g.rod(at + Vector3(x * HALF, 0, 0), at + Vector3(x * (HALF + 0.004), 0, 0), 0.052, 0.42, 8)
		g.rod(at + Vector3(x * 0.42 - 0.012, 0, 0), at + Vector3(x * 0.42 + 0.012, 0, 0), ROLL + 0.006, 0.40, 12)


# ------------------------------------------------------------ as somebody brings it

## where piece `i` is in the bundle. The bundle's zero is on the ground under its middle, whoever unties it stands at its -z
static func in_kit(i: int) -> Transform3D:
	match i:
		4: return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0, -0.19))
		5: return Transform3D(Basis(), Vector3(0, BOARD + NEXT, -0.19))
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
	for q: Vector2 in [Vector2(-0.62, 0.0), Vector2(0.62, 0.0), Vector2(-0.6, 0.6), Vector2(0.6, 0.6), Vector2(-0.54, 1.3), Vector2(0.54, 1.3), Vector2(0.0, HIGH - 0.02)]:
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
	cloth.material_override = Grey.mat()
	m.add_child(cloth)
	return m


## two ropes round it, one above the other and never across
static func kit_rope() -> MeshInstance3D:
	var g := Grey.new()
	g.row = 3
	for y: float in [0.24, 0.60]:
		var front := -0.375 if y < 0.5 else -0.305
		var wide := 0.655
		var q := [Vector3(-0.56, y, front), Vector3(0.56, y, front), Vector3(wide, y, 0.02), Vector3(wide, y, 0.215), Vector3(-wide, y, 0.215), Vector3(-wide, y, 0.02)]
		for i in q.size():
			g.rod(q[i], q[(i + 1) % q.size()], 0.012, 0.80, 5)
		g.box(Vector3(0, y, front - 0.012), Vector3(0.030, 0.018, 0.014), 0.72)      # the knot
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Grey.mat()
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
	return Transform3D(Basis(), (_on_cloth(LAST, 0.32, side_) + _on_cloth(LAST, 0.68, side_)) * 0.5 + _out(LAST, side_) * ROLL - Vector3(0, ROLL, 0))


## on the hoops, `a`: which part of the half circle, `k`: 0..1 along the cart
static func _on_cloth(a: float, k: float, side_ := 1.0) -> Vector3:
	var q := PI * a
	var x := lerpf(-LONG, LONG, k)
	return Vector3(x, SIDE + 0.03 + BOW * sin(q) - _sag(x), -0.17 - 0.66 * cos(q) * side_)


## between two hoops it hangs down a bit, the further they are from each other the more
static func _sag(x: float) -> float:
	for i in HOOPS.size() - 1:
		if x > HOOPS[i] and x < HOOPS[i + 1]:
			var wide := HOOPS[i + 1] - HOOPS[i]
			return 0.024 * wide * sin(PI * (x - HOOPS[i]) / wide)
	return 0.0


static func _out(a: float, side_: float) -> Vector3:
	return Vector3(0, sin(PI * a), -cos(PI * a) * side_)


static func _sheet(g: Grey, k: float, side_ := 1.0) -> void:
	var rows := []
	var at: Array[float] = [-LONG]                           # a fold over every hoop, or the wood would look through between two of them
	for i in HOOPS.size():
		at.append(HOOPS[i])
		if i < HOOPS.size() - 1:
			for part: float in [0.25, 0.5, 0.75] if HOOPS[i + 1] - HOOPS[i] > 1.5 else [0.5]:
				at.append(lerpf(HOOPS[i], HOOPS[i + 1], part))
	at.append(LONG)
	for i in 10:
		var a := lerpf(LAST, lerpf(LAST, 1.0 - LAST, k), i / 9.0)
		rows.append(at.map(func(x: float) -> Vector3: return _on_cloth(a, x / (2.0 * LONG) + 0.5, side_)))
	g.row = 2
	g.sheet(rows, 0.72)


## The outline of what is still missing in this slot. For the cloth it is the whole roof
static func outline(slot: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Outline_%d" % slot
	if slot < 5:
		m.mesh = RoofPart.look(slot)
		m.transform = place(slot)
	else:
		var g := Grey.new()
		_sheet(g, 1.0)
		m.mesh = g.mesh()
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
	_cloth.material_override = Grey.mat()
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
	var g := Grey.new()
	g.row = 2
	var over := _over(k)
	var open := _open(k)
	if k <= 0.0:                                             # as it was brought
		g.on = place(5, side)
		roll(g)
		g.on = Transform3D()
	elif k < 1.0:                                            # what is not over the hoops is still on the roll. Its two ends fold out first
		var a := lerpf(LAST, 1.0 - LAST, over)
		var thin := 0.022 + 0.046 * sqrt(1.0 - over)
		var thick := lerpf(ROLL, thin, open)
		var half := HALF / (2.0 * LONG)
		g.rod(_on_cloth(a, 0.5 - half, side) + _out(a, side) * thick, _on_cloth(a, 0.5 + half, side) + _out(a, side) * thick, thick, 0.64, 12)
		if open > 0.02:
			for s: float in [-1.0, 1.0]:
				g.rod(_on_cloth(a, 0.5 + s * half, side) + _out(a, side) * thin, _on_cloth(a, 0.5 + s * lerpf(half, 0.5, open), side) + _out(a, side) * thin, thin, 0.66, 10)
	if over > 0.01:
		_sheet(g, over, side)
	_cloth.mesh = g.mesh()


## where the edge of the cloth is, for a hand that has it `x` from the middle of the cart
func edge(k: float, x: float) -> Vector3:
	var half := lerpf(HALF / (2.0 * LONG), 0.5, _open(k)) - 0.03
	return global_transform * _on_cloth(lerpf(LAST, 1.0 - LAST, _over(k)), clampf(x / (2.0 * LONG) + 0.5, 0.5 - half, 0.5 + half), side)


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + NEXT]:
		for k in 3:
			out.append(Transform3D(Basis(), Vector3(RACK.x + 0.35 * (1 - k), y, RACK.y)))
	return out
