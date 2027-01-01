class_name CampSign
extends Node3D
## A small board at the front end of the open cart, under the driver's bench, on the cooks' side. It says CAMP or ROAD, and it is the one thing that begins packing,
## and setting up, and stops both again (Hassan, 2027-01-01: "make it somehow that there is a trigger to start packing and unpacking"). While it says CAMP nothing
## can be packed and nobody sees anything about it; while it says ROAD nothing is set up. What it says is Travel.packing. By hand: input/jobs/a_sign.gd
## It hangs on an iron axle before a little wall, its other side is turned to that. One lifts its lower edge, and it tumbles over.

const SAYS := ["camp", "road"]   # its two sides, on the sheet of the labels (tools/labels)
const AT := Vector3(OpenCart.HALF.x + 0.37, 0.985, -0.632)      # the axle, on the cart: nothing of it comes further out than the bench when it hangs
const HALF := Vector2(0.235, 0.098)
const THICK := 0.011             # half of it
const WALL := -0.484             # the little wall behind it, the same at the other side: with it the bench is a box
const FREE := 0.64               # so far one lifts it, then it falls over by itself

var body: StaticBody3D           # what one points at: it doesn't turn
var _board := Node3D.new()
var _n := 0                      # how many half turns it has made, 0 or 1: 1 says ROAD
var _a := 0.0                    # where it is, in half turns
var _v := 0.0
var _hand := -1.0                # how far somebody here has turned it, 0..1. -1: nobody
var _was_v := 0.0


func _init(night: Night) -> void:
	name = "Sign"
	position = AT
	var g := Joinery.new()
	for s: float in [-1.0, 1.0]:
		for i in 2:
			g.box(Vector3(-0.02, 0.055 - 0.118 * i, (WALL * -s) - AT.z), Vector3(0.325, 0.056, 0.012), 0.34 + 0.05 * i)
	for s: float in [-1.0, 1.0]:                             # its two arms, and the axle between them
		g.box(Vector3(s * (HALF.x + 0.024), 0.0, 0.070), Vector3(0.014, 0.022, 0.078), 0.28)
		g.metal.rod(Vector3(s * (HALF.x - 0.02), 0, 0), Vector3(s * (HALF.x + 0.044), 0, 0), 0.009, 0.9, 7)
	g.show_on(self, "Arms")
	_board.name = "Board"
	add_child(_board)
	for s: float in [-1.0, 1.0]:                             # its two sides. The one behind stands on its head, until it has tumbled over
		g = Joinery.new()
		g.box(Vector3(0, 0, s * THICK * 0.5), Vector3(HALF.x, HALF.y, THICK * 0.5), 0.60)
		var m := g.show_on(_board, "Camp" if s < 0.0 else "Road")
		var own := m.material_override.duplicate() as ShaderMaterial
		if night:
			night.lit(own)
		m.material_override = own
		Labels.put(m, SAYS[0 if s < 0.0 else 1], {how = Labels.WOOD, on = Vector3(0, 0, s * THICK), out = Vector3(0, 0, s), up = Vector3(0, -s, 0)})
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(HALF.x * 2.0 + 0.06, HALF.y * 2.0 + 0.05, 0.05)
	body.add_child(shape)
	add_child(body)


## the lower edge, where a hand lifts it, and which way the board looks there
func edge() -> Transform3D:
	return _board.global_transform * Transform3D(Basis(), Vector3(0, HALF.y * (1.0 if _n else -1.0), 0))


## your own hand turns it so far
func lifted(k: float) -> void:
	_hand = k


## and lets go of it: it swings back, or over
func falls() -> void:
	_hand = -1.0


func jump(road: bool) -> void:
	_n = int(road)
	_a = _n
	_v = 0.0
	_hand = -1.0
	_board.rotation.x = PI * _a


func says(road: bool) -> void:
	if bool(_n) == road:
		return
	_n += 1
	if _n > 1:
		_n -= 2
		_a -= 2.0
	_hand = -1.0
	_v = maxf(_v, 3.0)
	Sfx.play("wood_knock", global_position, 0.7, 1.25)


## every picture. `v`: how fast the cart goes: it swings a little when that starts or stops
func goes(dt: float, v: float) -> void:
	if _hand >= 0.0:
		_a = _n + _hand * FREE
		_v = 0.0
	else:
		_v += ((_n - _a) * 190.0 - _v * 9.0) * dt + clampf(v - _was_v, -0.5, 0.5) * 0.9
		_a += _v * dt
		if absf(_v) < 0.004 and absf(_n - _a) < 0.0005:
			_a = _n
			_v = 0.0
	_was_v = v
	_board.rotation.x = PI * _a
