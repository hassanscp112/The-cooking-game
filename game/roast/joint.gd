class_name Joint
extends Item
## A piece of meat on the hook. Like the big pot it is never carried while it hangs: a hand turns it, see input/jobs/roast_spin.gd.

var roast: Node3D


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


func _dress() -> void:
	super()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
