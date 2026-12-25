class_name SpitWheel
extends Item
## The wooden wheel of the spit. A hand turns it, nobody carries it off. Which way it stands is the spit's business: it doesn't roll with the picture.

const PEG := Vector3(0.0, 0.1785, 0.0)       # the stub of a branch one turns it by, as it stands at zero
const PEG_LONG := Vector2(0.075, 0.190)      # from here to there out of the wheel's middle, along the bar

var spit: Turner


func _dress() -> void:
	super()
	skin.visible = false                                 # the spit draws it together with its bar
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


## the middle of the peg in the world, `a` radians further round
func peg(a := 0.0) -> Vector3:
	return global_transform * (PEG.rotated(Vector3.BACK, spit.angle + a) + Vector3(0, 0, -(PEG_LONG.x + PEG_LONG.y) * 0.5))
