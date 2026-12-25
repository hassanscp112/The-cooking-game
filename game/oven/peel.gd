class_name Peel
extends Item
## The baker's long wooden shovel. Its zero is where the front hand holds it, the middle of its blade lies BLADE in front of that, at -z.
## One flat thing lies on it at a time, a dough or a pizza, and goes with it wherever it is carried. The motions are in input/jobs/oven_peel.gd.

const BLADE := 0.85
const HALF := 0.175                      # half as wide as its blade
const UNDER := 0.004                     # the blade reaches so far below its zero, and so far above it
const OVER := 0.009
const FRONT := -0.60                     # the hand may hold it from here, close behind the blade
const END := 0.36                        # to here

var dish: Dough                          # what lies on it, if it is in my hands


func wide() -> float:
	return 0.10


## where the hand goes when it is `s` behind the zero
func grip_at(s: float, side: float, arm: Vector3) -> Transform3D:
	return Grips.best(card, side, Vector3(0, 0.014, clampf(s, FRONT, END)), arm)


func use_grip(side: float, _was: Transform3D, arm: Vector3) -> Transform3D:
	return grip_at(0.0, side, arm)


## the peel, when the middle of its blade is here and its handle points that way; `up`: how much the handle rises, radians
static func posed(blade: Vector3, way: Vector3, up := 0.0) -> Transform3D:
	var z := (way * cos(up) + Vector3.UP * sin(up)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), blade + z * BLADE)


func blade() -> Vector3:
	return global_transform * Vector3(0, 0, -BLADE)


func empty_out() -> void:
	super()
	dish = null
	piled = false


func _physics_process(dt: float) -> void:
	if mine() and not freeze and global_position.y < 0.6:    # fell to the ground: back to its place at the oven
		_lost += dt
		if _lost > 1.6:
			_lost = 0.0
			lean()
		return
	super(dt)


## it leans at the oven again
func lean() -> void:
	global_transform = home
	shelve(true)
	reset_physics_interpolation()
	kitchen._still[id] = false
