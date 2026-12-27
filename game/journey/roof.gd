class_name JourneyRoof
extends Node3D
## The cloth roof, in grey: hoops over the open cart and a sail that reaches over the fire. Rain touches neither the food nor the flames under it.
##   under(1.0)   a cloth lies over it all: it was finished in the night. pull 0..1 draws it away
##   toy()        the small one the wagon builder leaves: coins go into it

const SAIL := [Vector4(0, -4.3, 1.75, 3.5), Vector4(0.25, -0.17, 2.25, 0.85)]      # what stays dry: x, z, half of it along x and z
const HIGH := 2.45
const RACK := Vector2(2.26, -0.17)           # six more crates at the horse's end, behind the baskets: its middle

var _cover: MeshInstance3D
var _new := Node3D.new()


static func shape(g: Grey) -> void:
	for x: float in [-1.55, 0.0, 1.55]:                      # hoops
		var was := Vector3(x, OpenCart.TOP - 0.1, -0.62)
		for i in 7:
			var a := PI * (i + 1) / 7.0
			var p := Vector3(x, 1.98 + 0.50 * sin(a), -0.60 * cos(a)) if i < 6 else Vector3(x, OpenCart.TOP - 0.1, 0.62)
			if x != 0.0 or i in range(1, 6):                 # the one in the middle has no legs: there one stands and looks
				g.rod(was, p, 0.020, 0.30, 5)
			was = p
	var rows := []
	for i in 9:
		var a := PI * (0.10 + 0.80 * i / 8.0)
		var row := []
		for k in 7:
			var x := -1.72 + 3.44 * k / 6.0
			row.append(Vector3(x, 2.01 + 0.50 * sin(a) - 0.03 * absf(sin(k * PI * 0.5)), -0.66 * cos(a)))
		rows.append(row)
	g.sheet(rows, 0.62)


func _init() -> void:
	name = "Roof"
	var g := Grey.new()
	g.on = OpenCart.PARKED
	shape(g)
	var rows := []                                           # the sail: from the cart's back over the fire
	for i in 8:
		var z := -0.80 - 6.7 * i / 7.0
		var row := []
		for k in 5:
			var s := (k - 2) / 2.0
			row.append(Vector3(s * lerpf(1.60, 1.72, i / 7.0), 2.42 + 0.36 * sin(PI * minf(1.0, i / 5.5)) - 0.20 * s * s - 0.10 * sin(PI * i / 7.0), z + 0.17))
		rows.append(row)
	g.on = Transform3D.IDENTITY
	g.sheet(rows, 0.58)
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 1.92, 0, -7.55)
		foot.y = Clearing.high(Vector2(foot.x, foot.z))
		g.rod(foot, Vector3(s * 1.70, 2.30, -7.32), 0.035, 0.30, 7)
		g.rod(Vector3(s * 1.70, 2.26, -7.32), Vector3(s * 2.5, foot.y, -8.35), 0.007, 0.5, 4)
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:      # the rack
		g.box(Vector3(RACK.x, y - 0.015, RACK.y), Vector3(0.18, 0.015, 0.56), 0.40)
	for z: float in [-0.54, 0.54]:
		g.box(Vector3(RACK.x + 0.15, OpenCart.TOP + 0.05, RACK.y + z), Vector3(0.02, 0.42, 0.02), 0.30)
	for z: float in [-0.42, 0.42]:                           # two beams carry it, out from under the bed
		g.rod(Vector3(1.40, OpenCart.TOP - 0.10, RACK.y + z), Vector3(RACK.x + 0.17, OpenCart.TOP - 0.05, RACK.y + z), 0.028, 0.30, 6)
	g.show_on(_new)
	add_child(_new)
	var solid := StaticBody3D.new()
	solid.name = "Rack"
	solid.collision_layer = 1
	solid.collision_mask = 0
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.36, 0.03, 1.12)
		c.shape = b
		c.position = Vector3(RACK.x, y - 0.015, RACK.y)
		solid.add_child(c)
	add_child(solid)
	var c := Grey.new()                                      # the cloth over it in the morning
	var over := []
	for i in 11:
		var a := PI * i / 10.0
		var row := []
		for k in 9:
			var x := -1.95 + 4.55 * k / 8.0
			var end := pow(absf((k - 4) / 4.0), 6.0)
			row.append(Vector3(x, maxf(0.35, 0.55 + 2.05 * pow(sin(a), 0.45) * (1.0 - 0.45 * end)) + 0.04 * sin(k * 2.1 + i), -0.17 - 0.98 * cos(a) + 0.03 * sin(k * 1.7)))
		over.append(row)
	c.sheet(over, 0.70)
	_cover = c.show_on(self, "Cover")
	_cover.visible = false


## 0: it lies there. 1: it is gone
func pull(k: float) -> void:
	_cover.visible = k < 1.0
	_new.visible = true
	var e := k * k
	_cover.position = Vector3(-3.4 * e, 0.45 * sin(PI * minf(1.0, k * 1.2)) - 0.9 * e, -0.6 * e)
	_cover.rotation = Vector3(0.12 * sin(k * 9.0) * k, 0, 0.55 * e)
	_cover.scale = Vector3(1.0 - 0.55 * e, 1.0 - 0.75 * e, 1.0 - 0.3 * e)


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		for k in 3:
			out.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(RACK.x, y, RACK.y + 0.36 * (k - 1))))
	return out


## a hand long, for the coins
static func toy() -> MeshInstance3D:
	var g := Grey.new()
	g.on = Transform3D(Basis.from_scale(Vector3.ONE * 0.13), Vector3(0, 0.0, 0))
	for z: float in [-0.7, 0.7]:
		g.box(Vector3(0, 0.95, z), Vector3(1.6, 0.42, 0.06), 0.42)
	for x: float in [-1.6, 1.6]:
		g.box(Vector3(x, 0.95, 0), Vector3(0.06, 0.42, 0.7), 0.38)
	g.box(Vector3(0, 0.55, 0), Vector3(1.6, 0.05, 0.7), 0.34)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.86, 0.86]:
			g.rod(Vector3(x, 0.42, z - 0.06), Vector3(x, 0.42, z + 0.06), 0.42, 0.26, 10)
	for x: float in [-1.5, 1.5]:
		for z: float in [-0.7, 0.7]:
			g.rod(Vector3(x, 1.3, z), Vector3(x, 2.35, z), 0.05, 0.3, 4)
	var rows := []                                           # its roof is folded back, so that coins fall in
	for i in 5:
		var row := []
		for k in 3:
			row.append(Vector3(-1.6 + 0.55 * k, 2.35 + 0.35 * sin(PI * i / 4.0), -0.75 + 1.5 * i / 4.0))
		rows.append(row)
	g.sheet(rows, 0.66)
	var m := MeshInstance3D.new()
	m.mesh = g.mesh()
	m.material_override = Grey.mat()
	return m
