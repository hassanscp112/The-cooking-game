class_name JourneyRoof
extends Node3D
## The cloth roof, in grey: hoops over the open cart and a sail that reaches over the fire. Rain touches neither the food nor the flames under it.
##   under(1.0)   a cloth lies over it all: it was finished in the night. pull 0..1 draws it away
##   sail(1.0)    1: it hangs over the fire, 0: it lies rolled up along the cart's roof with its two poles, ready for the road
##   toy()        the small one the wagon builder leaves: coins go into it

const SAIL := [Vector4(0, -4.3, 1.75, 3.5), Vector4(-0.45, -0.05, 2.30, 0.97)]      # what stays dry: x, z, half of it along x and z
const HIGH := 2.45
const RACK := Vector2(-2.19, 0.57)           # six more crates beside the back board, at the right hand of who cuts there: its middle. The horse's end stays free for the driver

var _cover: MeshInstance3D
var _new := Node3D.new()
var _sail := MeshInstance3D.new()            # sail, poles and ropes, built anew while it moves
var _out := -1.0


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
	g.on = Transform3D.IDENTITY
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:      # the rack
		g.box(Vector3(RACK.x, y - 0.015, RACK.y), Vector3(0.54, 0.015, 0.18), 0.40)
	for x: float in [-0.52, 0.52]:
		g.box(Vector3(RACK.x + x, OpenCart.TOP + 0.05, RACK.y + 0.15), Vector3(0.02, 0.42, 0.02), 0.30)
	for z: float in [-0.13, 0.13]:                           # two beams carry it, out from under the bed, and two props
		g.rod(Vector3(-1.30, OpenCart.TOP - 0.06, minf(RACK.y + z, 0.36)), Vector3(-1.66, OpenCart.TOP - 0.05, RACK.y + z), 0.026, 0.30, 6)
		g.rod(Vector3(-1.66, OpenCart.TOP - 0.05, RACK.y + z), Vector3(RACK.x - 0.52, OpenCart.TOP - 0.05, RACK.y + z), 0.026, 0.30, 6)
		g.rod(Vector3(-1.56, 0.62, minf(RACK.y + z, 0.36)), Vector3(RACK.x + 0.05, OpenCart.TOP - 0.06, RACK.y + z), 0.020, 0.27, 6)
	g.show_on(_new)
	add_child(_new)
	_sail.name = "Sail"
	_sail.material_override = Grey.mat()
	_new.add_child(_sail)
	var solid := StaticBody3D.new()
	solid.name = "Rack"
	solid.collision_layer = 1
	solid.collision_mask = 0
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.08, 0.03, 0.36)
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
			var x := -2.85 + 5.25 * k / 8.0
			var end := pow(absf((k - 4) / 4.0), 6.0)
			row.append(Vector3(x, maxf(0.35, 0.55 + 2.05 * pow(sin(a), 0.45) * (1.0 - 0.45 * end)) + 0.04 * sin(k * 2.1 + i), -0.10 - 1.06 * cos(a) + 0.03 * sin(k * 1.7)))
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


## The sail: how far it is out. First the poles come down from the ground, then it rolls up towards the cart; out again the other way round
func sail(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if k == _out:
		return
	_out = k
	var g := Grey.new()
	var far := smoothstep(0.0, 0.85, k)                      # how much of the cloth is unrolled
	var edge := -0.63 - 6.7 * far
	var thick := 0.035 + 0.075 * sqrt(1.0 - far)             # what is not out is on the roll
	var end := _on_sail(far, 0.0)
	var low := 0.25 * (1.0 - smoothstep(0.0, 0.3, k))        # on the road the roll lies beside the roof, not on it: the village's bridge is only 2.45 m high there
	if far > 0.02:
		var rows := []
		for i in 8:
			var row := []
			for q in 5:
				row.append(_on_sail(far * i / 7.0, (q - 2) / 2.0))
			rows.append(row)
		g.sheet(rows, 0.58)
	if far < 1.0:
		var y := end.y + thick * 0.4 - low
		g.rod(Vector3(-1.62, y, edge - 0.02), Vector3(1.62, y, edge - 0.02), thick, 0.56, 9)
	var tight := smoothstep(0.85, 1.0, k)                    # the poles stand and the ropes hold
	var ground := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for s: float in [-1.0, 1.0]:
		var top := Vector3(s * 1.70, 2.30, -7.32)
		var foot := _floor(ground, Vector3(s * 1.92, 0, -7.55))
		var lies := [Vector3(s * 1.45, 2.02, -0.78 - 0.07 * (s + 1.0)), Vector3(-s * 0.85, 2.02, -0.78 - 0.07 * (s + 1.0))]      # side by side along the roll
		var held := [Vector3(s * 1.70, lerpf(end.y + 0.1, 2.30, far), edge), Vector3(s * 1.70 - s * 0.6, end.y - 0.4, edge - 0.6)]
		var in_hand := smoothstep(0.0, 0.3, k)
		var a: Vector3 = (lies[0] as Vector3).lerp(held[0], in_hand).lerp(top, tight)
		var b: Vector3 = (lies[1] as Vector3).lerp(held[1], in_hand).lerp(foot, tight)
		g.rod(a + (b - a).normalized() * top.distance_to(foot), a, 0.035, 0.30, 7)      # a pole stays as long as it is
		if tight >= 1.0:
			g.rod(top - Vector3(0, 0.04, 0), _floor(ground, Vector3(s * 2.5, 0, -8.35)), 0.007, 0.5, 4)
	_sail.mesh = g.mesh()


static func _on_sail(v: float, s: float) -> Vector3:
	var i := v * 7.0
	return Vector3(s * lerpf(1.60, 1.72, v), 2.42 + 0.36 * sin(PI * minf(1.0, i / 5.5)) - 0.20 * s * s - 0.10 * sin(PI * v), -0.63 - 6.7 * v)


## the ground under a place, also where the cart stands somewhere else
func _floor(back: Transform3D, p: Vector3) -> Vector3:
	var at := back.affine_inverse() * p
	at.y = Clearing.high(Vector2(at.x, at.z))
	return back * at


## where six more crates stand, by the middle of the camp
static func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y: float in [OpenCart.TOP, OpenCart.TOP + 0.42]:
		for k in 3:
			out.append(Transform3D(Basis(), Vector3(RACK.x + 0.35 * (1 - k), y, RACK.y)))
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
