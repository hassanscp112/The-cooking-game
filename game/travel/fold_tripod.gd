class_name FoldTripod
extends Node3D
## The tripod that travels: three poles tied at one end. Twist them and it opens like an umbrella, then its chain runs down and the pot goes on
## the hook. Zero is on the ground in its middle. `open`: 0 a bundle, 1 it stands, exactly like the real one over the fire (tripod/tripod.gd), which
## takes over then.

const LONG := 2.259              # a pole from its foot to where all are tied
const PAST := 0.14               # and so much more above that
const FOOT := Tripod.FOOT
const SLIM := 0.075              # how far the feet are apart in the bundle
const TWIST := 2.1               # radians it goes round while it opens
const CHAIN := 0.92
const LINKS := 13

var open := 0.0
var chain := 0.0                 # 0 up, 1 all the way down
var _legs: Array[Node3D] = []
var _links: Array[Node3D] = []
var _knot := Node3D.new()
var _sway := Soft.new(Vector2.ZERO, 0.75, 0.16)      # how the chain hangs: it swings twice and is still


func _init(wood: Planks) -> void:
	name = "FoldTripod"
	for i in 3:
		var l := Node3D.new()
		add_child(l)
		_legs.append(l)
		var c := CylinderMesh.new()
		c.top_radius = 0.028
		c.bottom_radius = 0.038
		c.height = LONG + PAST
		c.radial_segments = 7
		c.rings = 1
		wood.put(l, c, Vector3(0, (LONG + PAST) / 2, 0), [0.62, 0.78, 0.70][i])
	add_child(_knot)
	var rope := CylinderMesh.new()                           # goes round and round, never across
	rope.top_radius = 0.085
	rope.bottom_radius = 0.085
	rope.height = 0.10
	rope.radial_segments = 9
	wood.put(_knot, rope, Vector3.ZERO, 1.25)
	for i in LINKS:
		var t := TorusMesh.new()
		t.inner_radius = 0.011
		t.outer_radius = 0.024
		t.rings = 7
		t.ring_segments = 4
		var n := Node3D.new()
		add_child(n)
		_links.append(n)
		wood.put(n, t, Vector3.ZERO, 0.30).rotation = Vector3(PI / 2, 0, 0) if i % 2 else Vector3(PI / 2, PI / 2, 0)


## which way leg `i` goes when it stands, as seen from above
static func angle(i: int) -> float:
	return PI - deg_to_rad(Tripod.TURN[i])


func high() -> float:
	return sqrt(LONG * LONG - pow(lerpf(SLIM, FOOT, open), 2))


## where the pot's handle hangs, in the world
func hook() -> Vector3:
	return _links[-1].global_position if chain > 0.02 else to_global(Vector3(0, high(), 0))


func nudge(push: Vector2) -> void:
	_sway.speed += push


func _process(dt: float) -> void:
	var top := Vector3(0, high(), 0)
	var foot := lerpf(SLIM, FOOT, open)
	for i in 3:
		var a := angle(i) + TWIST * (open - 1.0)
		var p := Vector3(sin(a), 0, cos(a)) * foot
		var y := (top - p).normalized()
		var z := (Vector3(cos(a), 0, -sin(a))).cross(y).normalized()
		_legs[i].transform = Transform3D(Basis(y.cross(z), y, z), p + Vector3(cos(a), 0, -sin(a)) * 0.035)
	_knot.position = top
	_sway.follow(Vector2.ZERO, dt)
	var s: Vector2 = _sway.now
	for i in LINKS:
		var k := (i + 1.0) / LINKS * chain
		_links[i].visible = chain > 0.02
		_links[i].position = top + Vector3(s.x * k, -CHAIN * k, s.y * k)
