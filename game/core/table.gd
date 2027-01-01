class_name Table
extends Node3D
## A place to work at. The cart's counter is the first one; more stand round the cart, see places.gd.
## A piece of the kitchen that needs room calls `kitchen.bring_table("back_right")` on every player's PC, also in a running game.
## Asked twice, it is still one table. Everything that lies on it is an Item like any other, so a late friend gets it anyway.
## What it looks like: a stump, a trough, a hearth, a wagon, see stations/stations.gd. A spot without a body of its own is a plain table.

const SPOTS := Places.TABLES     # where a table may stand: middle (x, z), turned by
const HALF := Vector2(0.72, 0.36)
const HIGH := 0.88

var spot := ""                   # its name in SPOTS, "" is the cart
var at := Vector2.ZERO
var half := HALF
var top := HIGH
var turn := 0.0                  # round Y
var more := Vector2.ZERO         # its shelves stand out so much further than its top: towards its -z, towards its +z
var tall := 0.0                  # and so much higher
var corner := 0.0                # so big are its round corners, 0: it has none
var feet: Array[Rect2] = []      # what else of it feet can't walk through, in its own x and z


static func cart() -> Table:
	var t := Table.new()
	t.half = Kitchen.TABLE
	t.top = Kitchen.TOP
	return t


static func on(place: String) -> Table:
	var t := Table.new()
	t.spot = place
	var line := Places.line(place)
	t.at = line[0]
	t.turn = line[1]
	if line.size() > 2:
		t.half = line[2]
	t.name = "Table_" + place
	if place in Places.TALL:
		t.top = Kitchen.TOP
	if Stations.has(place):
		t.corner = Stations.BODY[place].get("corner", 0.0)
		t.feet.assign(Stations.BODY[place].feet)
	return t


func _ready() -> void:
	if spot == "":
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))
	if Stations.has(spot):
		Stations.dress(self)
		return
	if half == HALF:                                         # one of another size is brought by a part, with a body of its own
		var m := Paint.part("res://assets/table/table.glb", "Table")
		m.material_override = Paint.mat("res://assets/table/table.png")
		m.position.y = top - HIGH
		add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	for s: Array in [[Vector3(half.x, 0.06, half.y), top - 0.06], [Vector3(half.x - 0.06, 0.02, 0.17), 0.27]].slice(0, 2 if half == HALF else 1):      # the top, and the boards low down
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.004
		c.shape = box
		c.position.y = s[1]
		b.add_child(c)
	add_child(b)


## a place on it, by its own middle and sides
func mine(p: Vector2) -> Vector2:
	return (p - at).rotated(turn)


func out(q: Vector2) -> Vector2:
	return at + q.rotated(-turn)


## its corners, by its own middle and sides
func low() -> Vector2:
	return -half - Vector2(0, more.x)


func high() -> Vector2:
	return half + Vector2(0, more.y)


## how far away its edge is, 0 on it
func gap(p: Vector2) -> float:
	var q := mine(p)
	return q.distance_to(_on(q, low(), high(), corner))


## the nearest place on it, this far from its edge
func nearest(p: Vector2, inside := 0.0) -> Vector2:
	var i := Vector2(minf(inside, half.x), minf(inside, half.y))
	return out(_on(mine(p), low() + i, high() - i, maxf(corner - inside, 0.0)))


## the nearest place in a rectangle with round corners
static func _on(q: Vector2, a: Vector2, b: Vector2, r: float) -> Vector2:
	var c := q.clamp(a, b)
	if r > 0.0:
		var mid := c.clamp(a + Vector2(r, r), b - Vector2(r, r))
		if mid.x != c.x and mid.y != c.y:
			c = mid + (q - mid).limit_length(r)
	return c


## the same for a place in the world; it keeps its height
func keep(p: Vector3, inside := 0.0) -> Vector3:
	var q := nearest(Vector2(p.x, p.z), inside)
	return Vector3(q.x, p.y, q.y)


## where feet end up that wanted to go here: outside, sliding along it
func room_for(p: Vector2, room: float) -> Vector2:
	var was := mine(p)
	var q := _off(was, Rect2(low(), high() - low()).grow(room))
	for r in feet:                                           # the end of a trough, the shafts of a wagon: one may stand closer to them
		q = _off(q, r.grow(room - 0.08))
	return out(q) if q != was else p


static func _off(q: Vector2, r: Rect2) -> Vector2:
	if q.x <= r.position.x or q.y <= r.position.y or q.x >= r.end.x or q.y >= r.end.y:
		return q
	var c := r.get_center()
	var h := r.size * 0.5
	var d := q - c
	if h.x - absf(d.x) < h.y - absf(d.y):
		d.x = h.x * (signf(d.x) if d.x else 1.0)
	else:
		d.y = h.y * (signf(d.y) if d.y else 1.0)
	return c + d
