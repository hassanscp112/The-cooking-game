class_name WoodTool
extends Item
## The axe, and later the saw and the rake: tools that may lie on the ground or stick in the block.

var stuck := false                # in the block: it stays exactly there


func _dress() -> void:
	super()
	skin.material_override = WoodPiece.paint()


func _physics_process(dt: float) -> void:
	_lost = 0.0
	super(dt)
	if mine() and holders.is_empty() and global_position.y < -2.0:
		kitchen.go_home(self)
	if not stuck and kind != "axe" and mine() and holders.is_empty() and global_position.distance_to(home.origin) < 0.03 and global_basis.y.dot(home.basis.y) > 0.97:
		came_home()                                           # a hand has laid it back exactly there


func stick(at: Transform3D) -> void:
	stuck = true
	shelve(true)
	global_transform = at
	reset_physics_interpolation()


## it flew back to its place, see ease/homeward.gd: the axe into the block again, a saw to its trunk
func came_home() -> void:
	var w := kitchen.get_node_or_null("Woods") as Woods
	if kind == "axe" or w and w.rests(kind):
		stick(home)


func settle() -> void:
	super()
	if not holders.is_empty():
		stuck = false


func pack() -> PackedByteArray:
	return PackedByteArray([int(stuck)])


func unpack(data: PackedByteArray) -> void:
	if data.size() and data[0]:
		stick(global_transform)
