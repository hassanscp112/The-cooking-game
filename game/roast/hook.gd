class_name RoastHook
extends Item
## The iron hook at the end of the cord. What hangs on it hangs on this thing, so it swings and turns with it (Food.sit_on), and the knife knows that
## it is still held. Nobody carries it. See roast.gd

var roast: Roast


func _dress() -> void:
	super()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func settle() -> void:
	collision_layer = LAYER
	collision_mask = 0
	freeze = true


func empty_out() -> void:
	pass


func hear(_at: Transform3D, _v: Vector3) -> void:
	pass


func _physics_process(_dt: float) -> void:
	quiet = 9.0                                          # nothing to tell about its place


## the knife went through what hangs here: does the half on the side `dir` points to stay on the cord? It is the one the string is round
func keeps(food: Food, dir: Vector3, d: float) -> bool:
	return dir.dot(roast.shank(food)[0]) > d
