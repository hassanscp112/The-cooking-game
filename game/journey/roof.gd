class_name JourneyRoof
extends Node3D
## The cloth roof of the open cart. Hassan, 2026-12-28: "the cloth roof doesnt make sense where did it come out from?" So one sees all of it arrive:
## a traveler has four hoops, two boards and a roll of cloth on the back, sells them by the road, the cook carries them to the cart, where an outline
## shows what they will be, throws them on, and pulls the cloth over the hoops by hand.
##   outline(true)      what it will be, like chalk on glass
##   comes_from(at)     hoops, boards and roll fly from there to their places; settled() says when they are there
##   pull(0..1)         how far the cloth is over the hoops
## No higher than 2.49 m: the village's roofed bridge leaves only 4 cm.

const DRY := Vector4(-0.45, -0.05, 2.30, 0.97)                 # what stays dry: x, z, half of it along x and z
const RACK := Vector2(-2.19, 0.57)           # six more crates beside the back board, at the right hand of who cuts there: its middle. The horse's end stays free for the driver
const HOOPS: Array[float] = [-1.55, -0.52, 0.52, 1.55]       # none in the middle: there one stands and looks
const KIT := {bowl = [0.36, 0.0, -0.34], knot = [0.0, 0.2, -0.12], half = [0.62, 0.15], high = 1.58}
const LEG := OpenCart.TOP - 0.1              # so high begins a hoop
const LAST := 0.90                           # the cloth lies over the hoops from this part of the half circle to 1 - this

var _parts: Array[MeshInstance3D] = []       # the hoops, the rack
var _there := [true, true, true, true, true, true]
var _t := 1.0                                # since the last piece landed
var _cloth := MeshInstance3D.new()
var _cloth_mat: Material
var _far := -1.0
var _solid := StaticBody3D.new()


## one hoop, standing on z, its legs where they are on the cart
static func hoop(g: Grey, x: float) -> void:
	var was := Vector3(x, LEG, -0.62)
	for i in 7:
		var a := PI * (i + 1) / 7.0
		var p := Vector3(x, 1.98 + 0.50 * sin(a), -0.60 * cos(a)) if i < 6 else Vector3(x, LEG, 0.62)
		g.rod(was, p, 0.022, 0.52, 6)
		was = p


static func rack(g: Grey) -> void:
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		g.box(Vector3(RACK.x, y - 0.015, RACK.y), Vector3(0.54, 0.015, 0.18), 0.50)
	for x: float in [-0.52, 0.52]:
		g.box(Vector3(RACK.x + x, OpenCart.TOP + 0.05, RACK.y + 0.15), Vector3(0.02, 0.42, 0.02), 0.40)
	for z: float in [-0.13, 0.13]:                           # two beams carry it, out from under the bed, and two props
		g.rod(Vector3(-1.30, OpenCart.TOP - 0.06, minf(RACK.y + z, 0.36)), Vector3(-1.66, OpenCart.TOP - 0.05, RACK.y + z), 0.026, 0.40, 6)
		g.rod(Vector3(-1.66, OpenCart.TOP - 0.05, RACK.y + z), Vector3(RACK.x - 0.52, OpenCart.TOP - 0.05, RACK.y + z), 0.026, 0.40, 6)
		g.rod(Vector3(-1.56, 0.62, minf(RACK.y + z, 0.36)), Vector3(RACK.x + 0.05, OpenCart.TOP - 0.06, RACK.y + z), 0.020, 0.36, 6)


## on the cart, `a`: which part of the half circle, `k`: 0..1 along it
static func _on_cloth(a: float, k: float) -> Vector3:
	var q := PI * a
	return Vector3(lerpf(-1.72, 1.72, k), 2.01 + 0.50 * sin(q) - 0.03 * absf(sin(k * 6.0 * PI * 0.5)), -0.17 - 0.66 * cos(q))


## as somebody has it on the back: the hoops flat one behind the other, boards and roll across their feet. Its zero is on the ground under its middle
static func kit() -> MeshInstance3D:
	var g := Grey.new()
	g.row = 3
	for i in 4:
		g.on = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.02 - LEG, 0.045 * (i - 1.5)))      # across, not along
		hoop(g, 0.0)
	g.on = Transform3D.IDENTITY
	for i in 2:
		g.box(Vector3(0, 0.20, -0.075 - 0.032 * i), Vector3(0.54, 0.16, 0.013), 0.48 + 0.06 * i)
	g.row = 2
	g.rod(Vector3(-0.60, 0.17, 0.155), Vector3(0.60, 0.17, 0.155), 0.105, 0.62, 10)
	g.rod(Vector3(-0.605, 0.17, 0.155), Vector3(0.605, 0.17, 0.155), 0.050, 0.45, 8)
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Grey.mat()
	return m


## two ropes round it, one beside the other and never across
static func kit_rope() -> MeshInstance3D:
	var g := Grey.new()
	g.row = 3
	for x: float in [-0.30, 0.30]:
		var q := [Vector3(x, 0.02, -0.12), Vector3(x, 0.38, -0.12), Vector3(x, 0.38, 0.06), Vector3(x, 0.29, 0.22), Vector3(x, 0.05, 0.22), Vector3(x, 0.02, 0.06)]
		for i in q.size():
			g.rod(q[i], q[(i + 1) % q.size()], 0.012, 0.80, 5)
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Grey.mat()
	return m


## all of it at once, for the outline
static func outline() -> MeshInstance3D:
	var g := Grey.new()
	g.on = OpenCart.PARKED
	for x in HOOPS:
		hoop(g, x)
	g.on = Transform3D.IDENTITY
	rack(g)
	_sheet(g, 1.0)
	var m := MeshInstance3D.new()
	m.name = "Outline"
	m.mesh = g.mesh()
	m.material_override = Grey.ghost()
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _sheet(g: Grey, k: float) -> void:
	var rows := []
	for i in 10:
		var a := lerpf(LAST, lerpf(LAST, 1.0 - LAST, k), i / 9.0)
		rows.append(range(7).map(func(q: int) -> Vector3: return _on_cloth(a, q / 6.0)))
	g.row = 2
	g.sheet(rows, 0.72)


func _init() -> void:
	name = "Roof"
	for x in HOOPS:
		var g := Grey.new()
		g.row = 3
		g.on = Transform3D(Basis(), OpenCart.PARKED.origin)
		hoop(g, x)
		_parts.append(g.show_on(self, "Hoop"))
	var g := Grey.new()
	g.row = 3
	rack(g)
	_parts.append(g.show_on(self, "Rack"))
	_cloth.name = "Cloth"
	_cloth.material_override = Grey.mat()
	_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloth)
	_solid.name = "Rack_Solid"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.08, 0.03, 0.36)
		c.shape = b
		c.position = Vector3(RACK.x, y - 0.015, RACK.y)
		_solid.add_child(c)
	add_child(_solid)
	pull(0.0)


## the pieces of the kit fly to their places one after the other, the roll of cloth last
func comes_from(at: Transform3D, fire: CampFire) -> void:
	for i in 6:
		_there[i] = false
		var n: MeshInstance3D = _parts[i] if i < 5 else _cloth
		n.visible = false
		var mid: Vector3 = Vector3(HOOPS[i], 1.7, -0.17) if i < 4 else Vector3(RACK.x, 1.2, RACK.y) if i < 5 else _on_cloth(LAST, 0.5)
		var from := Transform3D(at.basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5) if i < 4 else at.basis.orthonormalized(), at.origin)
		from.origin += from.basis * -Vector3(mid.x, mid.y - 0.7, mid.z)      # so that its middle leaves your arms
		fire.fly({mesh = n.mesh, mat = Grey.mat(), grow = Vector3(0.35, 1.0, 1.0) if i == 5 else Vector3.ONE}, from, func() -> Transform3D: return global_transform, 0.48, 0.45, _lands.bind(i, mid, fire), 0.26 * i, 0.0)


func _lands(i: int, mid: Vector3, fire: CampFire) -> void:
	_there[i] = true
	(_parts[i] if i < 5 else _cloth).visible = true
	_t = 0.0
	var at := global_transform * mid
	if i < 5:
		Sfx.play("wood_knock", at, 1.0, 0.85 + 0.09 * i)
		Sfx.play("creak", at, 0.35, 1.2)
	else:
		Sfx.play("soft", at, 1.0, 0.8)
		Sfx.play("rustle", at, 0.8, 0.8)
	fire._dust(at, 8, 0.8)
	Sfx.buzz(20)


func settled() -> bool:
	return not false in _there


func at_once() -> void:
	for i in 6:
		_there[i] = true
		(_parts[i] if i < 5 else _cloth).visible = true


func _process(dt: float) -> void:                            # everything shakes a little when something lands on it
	if _t < 1.0:
		_t = minf(1.0, _t + dt / 0.4)
		position.y = 0.0 if _t >= 1.0 else -0.012 * sin(TAU * 2.0 * _t) * (1.0 - _t)


## 0: the cloth lies rolled up along the side by the road. 1: it is over all the hoops, down to the side of the fire
func pull(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if k == _far:
		return
	_far = k
	var g := Grey.new()
	if k > 0.01:
		_sheet(g, k)
	if k < 1.0:
		var r := 0.035 + 0.075 * sqrt(1.0 - k)               # what is not over the hoops is still on the roll
		var a := lerpf(LAST, 1.0 - LAST, k)
		var out := Vector3(0, sin(PI * a), -cos(PI * a)) * r * 0.9
		g.row = 2
		g.rod(_on_cloth(a, 0.0) + out, _on_cloth(a, 1.0) + out, r, 0.66, 10)
	_cloth.mesh = g.mesh()


## where the edge of the cloth is, for a hand
func edge(k: float, x: float) -> Vector3:
	return global_transform * _on_cloth(lerpf(LAST, 1.0 - LAST, k), clampf(x / 3.44 + 0.5, 0.05, 0.95))


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		for k in 3:
			out.append(Transform3D(Basis(), Vector3(RACK.x + 0.35 * (1 - k), y, RACK.y)))
	return out
