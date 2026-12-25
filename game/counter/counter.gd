class_name Counter
extends Node3D
## The second set of the cart's own table, so that friends can cook different things at the same time (Hassan: "add another pot in the table so we
## can cook multiple stuff"): a board, a pot over coals of its own (liquid/embers.gd), a ladle in each pot. And the wooden tray that keeps salt,
## butter and the tasting spoon together. It is part of the cart, no thing.

const FILE := "res://counter/counter.glb"
const FIRST := 6011                          # board, pot, and the two ladles after them. See "Numbers" in the README
const LEANS := {pot = Vector3(0.62, 0, 0.78), pot_2 = Vector3(0.42, 0, 0.90)}      # away from the boards and the slate, so no handle is in anybody's way

static var away := false                     # for tests that need the cart as it was before

var kitchen: Kitchen
var tray: Node3D


func _ready() -> void:
	if away:
		return
	var skin := Paint.part(FILE, "Tray")
	skin.material_override = Paint.mat(Cards.KIT_PAINT)
	tray = Node3D.new()
	add_child(tray)
	tray.global_transform = Places.on_counter("tray")
	tray.add_child(skin)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	for b: Array in [[Vector3(0, Places.TRAY_FLOOR * 0.5, 0), Vector3(0.372, Places.TRAY_FLOOR, 0.214)], [Vector3(0, 0.010, -0.101), Vector3(0.372, 0.020, 0.012)], [Vector3(0, 0.010, 0.101), Vector3(0.372, 0.020, 0.012)]]:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = b[1]
		c.position = b[0]
		body.add_child(c)
	tray.add_child(body)
	_lay("board", FIRST, Places.on_counter("board_2", 0.002))
	_lay("pot", FIRST + 1, Places.on_counter("pot_2", Embers.TALL + 0.002))
	for i in 2:
		var spot: String = LEANS.keys()[i]
		var l := _lay("ladle", FIRST + 2 + i, Places.on_counter(spot, Embers.TALL + 0.002) * _leaning(Places.on_counter(spot).basis.inverse() * LEANS[spot]))
		l.skin.material_override = Tripod.iron("res://assets/scans/wood.png")


## it can be moved, see moves/on_cart.gd
func counter_pieces() -> Dictionary:
	return {tray = {at = tray.global_transform, half = Vector2(0.186, 0.107), high = 0.020, body = tray.get_node("Body")}} if tray else {}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	tray.global_transform = to


func _lay(kind: String, id: int, at: Transform3D) -> Item:
	if kitchen.by_id.has(id):
		return kitchen.by_id[id]
	kitchen._laid.append([kind, id, at])
	return kitchen.make(kind, id, at)


## a ladle that waits in a pot: its bowl on the bottom, its long handle over the rim on the side of `arm`. In the pot's own space
static func _leaning(arm: Vector3) -> Transform3D:
	var ladle: Dictionary = Cards.all.ladle
	var pot: Dictionary = Cards.all.pot.solid[0]
	var rim := Vector2(pot.wall[-1][0], pot.wall[-1][1])
	var bar: Vector3 = ladle.solid[1].bar
	var stick: Vector3 = (ladle.solid[1].to - bar).normalized()
	arm = arm.normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	var low := arm * 0.030 + Vector3.UP * (float(pot.floor) + 0.050)
	var rest := arm * (rim.x - 0.004) + Vector3.UP * (rim.y + 0.013)
	var b := level
	for i in 4:                                              # the handle does not start in the middle of the bowl
		b = Basis(Quaternion(level * stick, (rest - (low + b * bar)).normalized())) * level
	return Transform3D(b, low)
