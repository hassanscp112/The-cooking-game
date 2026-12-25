class_name BigPot
extends Item
## The big pot itself. Ninety kilos of copper and a tub of soup: it stands where it stands, nobody lifts it or pushes it.


func _dress() -> void:
	super()
	skin.layers = 2                                      # its own fire is worked out in its picture, see bigpot.gd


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
