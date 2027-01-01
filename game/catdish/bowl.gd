class_name CatBowl
extends Item
## The cats' dish itself. It sits fast in its slice of wood: whatever is thrown or poured into it stays in it, and nobody carries it off without the wood (moves/).


## nobody's hand empties it
func empty_out() -> void:
	pass


func settle() -> void:
	collision_layer = LAYER
	collision_mask = 0
	freeze = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func hear(_at: Transform3D, _v: Vector3) -> void:
	pass


func ride(_v: Item) -> void:
	pass


func _physics_process(_dt: float) -> void:
	quiet = 9.0                                          # nothing to tell about its place


func is_vessel() -> bool:
	return true
