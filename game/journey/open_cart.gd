class_name OpenCart
extends Node3D
## The first cart of a journey: a flat bed on four wheels, sides that fold down, a back board that is the cutting table. Out of dark wood and iron, see joinery.gd.
## Its zero is on the ground in the middle between the wheels, +x is where the horse goes. Whoever moves it moves this node.
##   Wheel_1 .. Wheel_4   zero on the axle, they turn round z          Shafts   zero at the hinge
##   Side_l, Side_r, Tail zero at the hinge                            Pull, Wedge   empty: where something belongs
##   parked(1.0)          1: it stands and is a kitchen, 0: everything folded up for the road
##   sag(0.7)             how full it is: the wheels lean out, and a pan hangs from it and swings
##   places()             where things lie on it, by itself

const TOP := 1.0                             # like every other place one works at, see Kitchen.TOP
const HALF := Vector2(1.72, 0.70)            # as long as the food cart that comes later, and wide (Hassan, 2026-12-29: "not longer but a bit wider / in a realstic way")
const EDGE := 0.41                           # so far to the road its front edge is as long as it is parked: there the travelers' slips hang
const PARKED := Transform3D(Basis.IDENTITY, Vector3(0, 0, EDGE - HALF.y))
const TAIL := Vector2(0.62, 0.34)            # half of the back board: along it, and how far it reaches out
const PROP := Vector2(0.45, 0.068)           # where the back board's props hang from it: so far out, and so far below its middle
const FOOT := Vector3(-HALF.x - 0.012, 0.592, 0.40)      # and where they stand when it lies open: on a block at a post under the end of the bed, left and right
const SHELF := Vector2(-HALF.x - 0.59, 0.57)  # the middle of the shelf that comes with the cloth roof, in the world: beside the table at the back, see JourneyRoof.shelf
const UNDER := 0.106                         # so far under the table's top its two bars lie,
const BARS: Array[Array] = [[Vector2(0.45, 0.108), Vector2(0.45, -0.42)], [Vector2(-0.43, 0.108), Vector2(0.10, -0.42)]]      # from where to where, x and z from its middle
const HELD: Array[float] = [0.735, 0.945]     # and where along them the irons are that carry them
const WHEEL := 0.42                          # half as high as a wheel
const AXLES := 1.05
const TRACK := 0.60                          # the wheels run under the edge of the bed, so that legs can hang over it
const TIP := Vector3(2.985, 0.05, 0.372)     # where the horse's collar holds the shafts, from their hinge
const APART := 0.36                          # each of them from the middle, at the rail they turn round
const JOINED := 0.035                        # and when they are one pole
const RAIL := Vector3(0.075, -0.050, 0)      # that one, from their hinge: under the bed, so that it can turn
const LIES := 0.245                          # radians they hang down when their ends lie on the ground

## where crates stand on it: x and z by the middle of the bed. The first four belong to what a journey begins with. The row along the cooks' edge ends 1 cm before it,
## and behind it lie salt and spoon, see Places.COUNTER
const CRATES: Array[Vector2] = [Vector2(-0.99, -0.545), Vector2(-0.64, -0.545), Vector2(-0.29, -0.545), Vector2(0.06, -0.545),
	Vector2(0.41, -0.545), Vector2(0.76, -0.545), Vector2(1.11, -0.545), Vector2(-0.99, -0.10), Vector2(-0.64, -0.10), Vector2(-0.29, -0.10)]

var wheels: Array[Node3D] = []
var _pan := Node3D.new()
var _full := 0.0
var _t := 0.0


func _init() -> void:
	name = "Open_Cart"
	var g := Joinery.new()
	for i in 6:                                              # the bed, six boards
		g.box(Vector3(0, TOP - 0.03, -HALF.y + HALF.y / 6.0 * (2 * i + 1)), Vector3(HALF.x, 0.03, HALF.y / 6.0 - 0.004), 0.40 + 0.035 * sin(i * 2.4))
	for z: float in [-0.40, 0.40]:
		g.box(Vector3(0, TOP - 0.12, z), Vector3(HALF.x - 0.05, 0.06, 0.045), 0.30)
	for x: float in [-1.58, -0.79, 0.0, 0.79, 1.58]:              # where the boards are nailed to what is under them
		for i in 6:
			for d: float in [-0.045, 0.045]:
				g.nail(Vector3(x + 0.006 * sin(i * 2.1), TOP - 0.004, -HALF.y + HALF.y / 6.0 * (2 * i + 1) + d), Vector3.UP)
	for x: float in [-1.0, 1.0]:                             # and an iron band along the front edge and the back one
		g.metal.box(Vector3(x * (HALF.x + 0.003), TOP - 0.03, 0), Vector3(0.004, 0.022, HALF.y - 0.01), 0.9)
		g.box(Vector3(x * (HALF.x - 0.035), TOP - 0.09, 0), Vector3(0.028, 0.03, HALF.y - 0.005), 0.29)      # a beam across under each end
	for x: float in [-AXLES, AXLES]:
		g.box(Vector3(x, 0.63, 0), Vector3(0.07, 0.21, 0.40), 0.27)
		g.rod(Vector3(x, WHEEL, -TRACK), Vector3(x, WHEEL, TRACK), 0.035, 0.22)
	for z: float in [-FOOT.z, FOOT.z]:                       # what carries the table at the back: a post under the end of each beam, held from behind by a rail to the axle's block
		g.box(Vector3(-HALF.x + 0.03, 0.735, z), Vector3(0.03, 0.205, 0.036), 0.31)
		g.box(Vector3((-HALF.x + 0.06 - AXLES - 0.07) * 0.5, 0.60, z * 0.94), Vector3((HALF.x - 0.06 - AXLES - 0.07) * 0.5, 0.034, 0.022), 0.28)
		g.box(Vector3(FOOT.x - 0.010, FOOT.y - 0.040, z), Vector3(0.022, 0.024, 0.036), 0.34)      # the block its prop stands on
		g.metal.box(Vector3(-HALF.x - 0.002, FOOT.y - 0.040, z), Vector3(0.0035, 0.010, 0.046), 0.9)
		for y: float in [0.72, 0.88]:
			g.nail(Vector3(-HALF.x, y, z), Vector3.LEFT)
		g.metal.rod(Vector3(-HALF.x - 0.021, TOP - 0.045, z - 0.06), Vector3(-HALF.x - 0.021, TOP - 0.045, z + 0.06), 0.011, 0.85, 7)      # the hinge the board turns round
	g.box(Vector3(HALF.x - 0.15, 0.87, 0), Vector3(0.07, 0.07, 0.06), 0.26)      # under its front a block with a bolt: round that the shafts turn
	g.metal.rod(Vector3(HALF.x - 0.10, 0.92, 0), Vector3(HALF.x, 0.92, 0), 0.012, 0.8, 7)
	g.metal.rod(Vector3(HALF.x, 0.925, 0), Vector3(HALF.x, 0.715, 0), 0.011, 0.8, 7)
	JourneyRoof.irons(g.metal)
	g.show_on(self, "Bed")
	for i in 4:
		var w := Node3D.new()
		w.name = "Wheel_%d" % (i + 1)
		w.position = Vector3(AXLES if i < 2 else -AXLES, WHEEL, TRACK if i % 2 else -TRACK)
		var q := Joinery.new()
		q.wheel(WHEEL, 0.035, 0.34)
		q.show_on(w)
		add_child(w)
		wheels.append(w)
	for s: float in [-1.0, 1.0]:
		var side := Node3D.new()
		side.name = "Side_l" if s < 0.0 else "Side_r"
		side.position = Vector3(0, TOP - 0.02, s * (HALF.y + 0.018))
		var q := Joinery.new()
		for i in 2:
			q.box(Vector3(0, 0.075 + 0.145 * i, 0), Vector3(HALF.x - 0.02, 0.068, 0.013), 0.37 + 0.04 * i)
		for x: float in [-1.40, -0.47, 0.47, 1.40]:
			q.box(Vector3(x, 0.14, s * 0.022), Vector3(0.03, 0.14, 0.010), 0.29)
			for y: float in [0.05, 0.10, 0.19, 0.24]:
				q.nail(Vector3(x, y, s * 0.032), Vector3(0, 0, s))
			q.metal.rod(Vector3(x - 0.05, -0.004, 0), Vector3(x + 0.05, -0.004, 0), 0.013, 0.9, 7)      # its hinge
		q.show_on(side)
		add_child(side)
	var tail := Node3D.new()                                 # standing up it closes the cart, lying it is the table for the knife
	tail.name = "Tail"
	tail.position = Vector3(-HALF.x - 0.04, TOP - 0.03, 0)
	var q := Joinery.new()
	for i in 4:
		q.box(Vector3(0, TAIL.y * 0.25 * (2 * i + 1), 0), Vector3(0.03, TAIL.y * 0.25 - 0.004, TAIL.x), 0.42 + 0.03 * sin(i * 2.0 + 1.0))
	for z: float in [-FOOT.z, FOOT.z]:                       # its boards are nailed to two strips, and on each of them hangs a prop
		q.box(Vector3(-0.042, TAIL.y * 0.97, z), Vector3(0.012, TAIL.y * 0.93, 0.036), 0.33)
		q.metal.rod(Vector3(-PROP.y, PROP.x, z - 0.034), Vector3(-PROP.y, PROP.x, z + 0.034), 0.009, 0.9, 7)
		for d: float in [-0.030, 0.030]:
			q.metal.box(Vector3(-PROP.y + 0.008, PROP.x, z + d), Vector3(0.016, 0.018, 0.0035), 0.85)
	for b: Array in BARS:                                    # two irons for each bar of the shelf: it is pushed in under the table, and hangs from it
		var way := Vector3(0, b[1].x - b[0].x, b[1].y - b[0].y).normalized()
		q.metal.on = Transform3D(Basis(way.cross(Vector3.RIGHT), Vector3.RIGHT, -way).orthonormalized())
		for k in HELD:
			var p: Vector2 = SHELF + b[0].lerp(b[1], k)
			q.metal.on.origin = Vector3(0, -(p.x + HALF.x + 0.04), p.y - PARKED.origin.z)
			var low := 0.03 - UNDER
			q.metal.box(Vector3(0, low - 0.003, 0), Vector3(0.0275, 0.004, 0.014), 0.9)
			for s: float in [-1.0, 1.0]:
				q.metal.box(Vector3(s * 0.0245, (low - 0.03) * 0.5, 0), Vector3(0.0035, (-0.03 - low) * 0.5 + 0.003, 0.014), 0.85)
	q.metal.on = Transform3D()
	q.show_on(tail)
	add_child(tail)
	var legs := Node3D.new()                                 # the props: open they stand on the blocks under the bed, and when the board goes up they hang down flat behind it
	legs.name = "Legs"
	legs.position = Vector3(-PROP.y, PROP.x, 0)
	q = Joinery.new()
	var long := _prop().length()
	for z: float in [-FOOT.z, FOOT.z]:
		q.box(Vector3(0, -long * 0.5, z), Vector3(0.020, long * 0.5 + 0.012, 0.022), 0.30)
		q.metal.box(Vector3(0, -long + 0.030, z), Vector3(0.0225, 0.014, 0.0245), 0.85)
	q.show_on(legs)
	tail.add_child(legs)
	var shafts := Node3D.new()                               # they turn round a rail before the cart, to the side and up and down
	shafts.name = "Shafts"
	shafts.position = Vector3(HALF.x, 0.80, 0)
	q = Joinery.new()
	q.box(RAIL, Vector3(0.032, 0.024, 0.55), 0.28)
	q.metal.rod(Vector3(0, RAIL.y, 0), Vector3(0.075, RAIL.y, 0), 0.022, 0.8, 8)
	q.show_on(shafts, "Rail")
	add_child(shafts)
	for s: float in [-1.0, 1.0]:                             # each its own piece, with its zero on the rail: for two horses they are pushed together and are one pole
		var one := Node3D.new()
		one.name = "Shaft_l" if s < 0.0 else "Shaft_r"
		q = Joinery.new()                                      # long enough for a horse to stand between them, and bent up a little at its shoulders
		var bow := [Vector3(0.02, 0, 0.36), Vector3(1.2, -0.012, 0.36), Vector3(2.2, 0.0, 0.362), Vector3(2.7, 0.025, 0.366), TIP, Vector3(3.10, 0.075, 0.385)]
		for i in bow.size() - 1:
			var from: Vector3 = bow[i] - Vector3(0, 0, APART)
			var to: Vector3 = bow[i + 1] - Vector3(0, 0, APART)
			q.rod(from * Vector3(1, 1, s), to * Vector3(1, 1, s), 0.034 - 0.0025 * i, 0.33, 8, 0.034 - 0.0025 * (i + 1))
		q.metal.rod(Vector3(0.025, 0, 0), Vector3(0.12, 0, 0), 0.038, 0.9, 9)
		q.show_on(one)
		shafts.add_child(one)
	join(0.0)
	for m: Array in [["Pull", Vector3(HALF.x + 1.95, 0.95, 0)], ["Wedge", Vector3(-AXLES - WHEEL * 0.8, 0.0, TRACK)]]:
		var n := Node3D.new()
		n.name = m[0]
		n.position = m[1]
		add_child(n)
	_pan.name = "Pan"
	_pan.position = Vector3(HALF.x - 0.20, TOP - 0.10, HALF.y - 0.06)
	q = Joinery.new()
	q.rod(Vector3(0, 0, 0), Vector3(0, -0.20, 0), 0.010, 0.16)
	q.rod(Vector3(0, -0.29, -0.018), Vector3(0, -0.29, 0.018), 0.11, 0.18, 12)
	q.show_on(_pan)
	_pan.visible = false
	add_child(_pan)
	parked(1.0)


## from where a prop hangs to where it stands, with the table open
static func _prop() -> Vector2:
	return Vector2(FOOT.x, FOOT.y) - Vector2(-HALF.x - 0.04 - PROP.x, TOP - 0.03 - PROP.y)


func parked(k: float) -> void:
	get_node("Side_l").rotation.x = -PI * 0.985 * k
	get_node("Side_r").rotation.x = PI * 0.985 * k
	get_node("Tail").rotation.z = PI * 0.5 * k
	var to := _prop()                                        # they hang straight down, until the board is nearly down: then their feet swing in and come down on the blocks
	get_node("Tail/Legs").rotation.z = atan2(to.x, -to.y) * smoothstep(0.55, 0.92, k) - PI * 0.5 * k
	get_node("Shafts").rotation.z = lerpf(0.0, -LIES, k)


## The two shafts pushed together in the middle: 0 a horse stands between them, 1 they are one pole, and a horse stands at each side of it. Their ends go first
func join(k: float) -> void:
	var tip := lerpf(TIP.z, JOINED - 0.007, smoothstep(0.0, 0.86, k))
	var foot := lerpf(APART, JOINED, smoothstep(0.14, 1.0, k))
	for s: float in [-1.0, 1.0]:
		var one := get_node("Shafts/Shaft_l" if s < 0.0 else "Shafts/Shaft_r") as Node3D
		one.position = Vector3(0, 0, foot * s)
		one.rotation.y = -s * (tip - foot - (TIP.z - APART)) / TIP.x


## there a hand has one of the two, `x` from the rail, wherever they are now. `side`: 1 the right one, -1 the left one
func on_shaft(x: float, side: float) -> Vector3:
	return (get_node("Shafts/Shaft_r" if side > 0.0 else "Shafts/Shaft_l") as Node3D).global_transform * Vector3(x, 0.062 if x > 2.9 else 0.03 if x > 2.6 else 0.008, (0.366 - APART) * side)


## 0: light, 1: as full as it can be, more: too full
func sag(full: float) -> void:
	_full = full


func _process(dt: float) -> void:
	_t += dt
	var f := smoothstep(0.35, 1.0, _full) + maxf(0.0, _full - 1.0) * 0.8
	for i in 4:
		var s := 1.0 if i % 2 else -1.0
		wheels[i].rotation.x = lerp_angle(wheels[i].rotation.x, -s * 0.17 * minf(f, 1.5), 1.0 - exp(-4.0 * dt))
	_pan.visible = _full > 0.78
	_pan.rotation.x = 0.10 * sin(_t * 1.7) * sin(_t * 0.31)


func places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p in CRATES:
		out.append(Transform3D(Basis(), Vector3(p.x, TOP, p.y)))
	return out


## its solid shapes: the bed that things lie on, and what is under it
static func solid(on: StaticBody3D) -> void:
	for b: Array in [[Vector3(0, TOP - 0.03, 0), Vector3(HALF.x, 0.03, HALF.y)], [Vector3(0, 0.62, 0), Vector3(HALF.x - 0.05, 0.30, 0.42)]]:
		var s := BoxShape3D.new()
		s.size = b[1] * 2.0
		s.margin = 0.004
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = b[0]
		on.add_child(c)
	for x: float in [-AXLES, AXLES]:
		for z: float in [-TRACK, TRACK]:
			var s := CylinderShape3D.new()
			s.radius = WHEEL
			s.height = 0.08
			var c := CollisionShape3D.new()
			c.shape = s
			c.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, WHEEL, z))
			on.add_child(c)
