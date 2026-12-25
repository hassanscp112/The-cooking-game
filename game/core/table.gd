class_name Table
extends Node3D
## A place to work at. The cart's counter is the first one; more stand round the cart, see places.gd.
## A piece of the kitchen that needs room calls `kitchen.bring_table("back_right")` on every player's PC, also in a running game.
## Asked twice, it is still one table. Everything that lies on it is an Item like any other, so a late friend gets it anyway.

const SPOTS := Places.TABLES     # where a table may stand: middle (x, z), turned by
const HALF := Vector2(0.72, 0.36)
const HIGH := 0.88

var spot := ""                   # its name in SPOTS, "" is the cart
var at := Vector2.ZERO
var half := HALF
var top := HIGH
var turn := 0.0                  # round Y


static func cart() -> Table:
	var t := Table.new()
	t.half = Kitchen.TABLE
	t.top = Kitchen.TOP
	return t


static func on(place: String) -> Table:
	var t := Table.new()
	t.spot = place
	var line: Array = SPOTS[place]
	t.at = line[0]
	t.turn = line[1]
	if line.size() > 2:
		t.half = line[2]
	if line.size() > 3:
		var by := on(line[3])
		t.at = by.out(line[0])
		t.turn += by.turn
		by.free()
	t.name = "Table_" + place
	return t


func _ready() -> void:
	if spot == "":
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))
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


## how far away its edge is, 0 on it
func gap(p: Vector2) -> float:
	return (mine(p).abs() - half).max(Vector2.ZERO).length()


## the nearest place on it, this far from its edge
func nearest(p: Vector2, inside := 0.0) -> Vector2:
	var h := (half - Vector2(inside, inside)).max(Vector2.ZERO)
	return out(mine(p).clamp(-h, h))


## the same for a place in the world; it keeps its height
func keep(p: Vector3, inside := 0.0) -> Vector3:
	var q := nearest(Vector2(p.x, p.z), inside)
	return Vector3(q.x, p.y, q.y)


## where feet end up that wanted to go here: outside, sliding along it
func room_for(p: Vector2, more: float) -> Vector2:
	var q := mine(p)
	var h := half + Vector2(more, more)
	if absf(q.x) >= h.x or absf(q.y) >= h.y:
		return p
	if h.x - absf(q.x) < h.y - absf(q.y):
		q.x = h.x * signf(q.x)
	else:
		q.y = h.y * signf(q.y)
	return out(q)
