class_name TravelGear
extends Item
## What travels with the cart and has places of its own: the poles and the wedge. In a hand, or where somebody put it down, it is a thing like any other.
## At one of its places (`where`) it is exactly where that place is, for everybody, also while the cart rolls. Taking it off there is told by
## itself, because everybody hears who holds what; laying it there is told by Travel ("lay").

var where := ""                  # the name of its place, "": in somebody's hands, or it lies about
var place := Callable()          # place.call(where) says where that is
var turn := 0.0                  # how it lies there, as the hands brought it
var _came := Transform3D()       # where the hands let go of it, a finger's breadth away: it slides that far
var _slides := 0.0


func lay(to: String, how := 0.0) -> void:
	where = to
	turn = how if is_finite(how) else 0.0
	_came = global_transform if is_inside_tree() else Transform3D()
	_slides = SLIDES
	settle()


func settle() -> void:
	if where == "":
		super()
		return
	collision_layer = LAYER
	collision_mask = 0
	freeze = true
	set_physics_process(true)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func hold_changed() -> void:
	if holders:
		where = ""
	mass = card.get("light", card.mass) if holders else card.mass      # what a hand can still move about without lagging behind
	super()


func hear(at: Transform3D, v: Vector3) -> void:
	if where == "":
		super(at, v)


func _physics_process(dt: float) -> void:
	if where == "":
		super(dt)
	else:
		quiet = 9.0                                          # nothing to tell about its place


func _process(dt: float) -> void:
	if where != "" and place.is_valid() and not is_queued_for_deletion():      # put away with the journey, its cart is gone already
		global_transform = slid(_came, place.call(where), _slides)
		_slides = maxf(0.0, _slides - dt)


const SLIDES := 0.16

## between where it was let go and where it belongs. `left`: so many seconds of it are left
static func slid(from: Transform3D, to: Transform3D, left: float) -> Transform3D:
	if left <= 0.0 or from.origin.distance_to(to.origin) > 0.30:
		return to
	return from.orthonormalized().interpolate_with(to.orthonormalized(), smoothstep(0.0, 1.0, 1.0 - left / SLIDES))


## nobody forgets it, and it never hops anywhere by itself
func stays() -> float:
	return INF


func one_of_many() -> bool:
	return false


func pack() -> PackedByteArray:
	return var_to_bytes([where, turn])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data) if data.size() >= 4 else null
	if w is Array and w.size() >= 2 and w[0] in card.places and (w[1] is float or w[1] is int):
		lay(w[0], w[1])
