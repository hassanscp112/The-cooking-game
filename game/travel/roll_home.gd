class_name RollHome
extends RolledCart
## The first cart comes back to its place in the camp: the horses are let out and walk home, and you roll the cart in until it stands exactly where it stood.
## Hand moves: input/jobs/a_travel_home.gd

const NEAR := 10.0               # metres from its place: from there it can be rolled in,
const BESIDE := 18.0             # and from there when that is the one beside the kitchen, further away from where one drives in
const MAN := 3.70
const LIFTED := 0.80             # so high one has the shafts: 1 is a horse's collar


func _ready() -> void:
	super()
	_outline_of(["Bed", "Wheel_1", "Wheel_2", "Wheel_3", "Wheel_4"].map(func(n: String) -> Node: return t.cart.get_node(n)), t.cart.global_transform)


func here() -> Transform3D:
	return t._pose


func there() -> Transform3D:
	return t.base()


func man() -> float:
	return MAN


func longest() -> float:
	return 28.0 if t.train.two() else super()


func _is_near() -> bool:
	return t.way != null and not t.home() and Vector2(t._pose.origin.x - t.base().origin.x, t._pose.origin.z - t.base().origin.z).length() < (BESIDE if t.train.two() else NEAR)


## Is it near enough to be rolled in? The food cart goes first, as long as that one isn't at home
func near() -> bool:
	return _is_near() and not t.train.rolled() and not t.packing


func seeks() -> bool:
	return not on and not Travel.moving and near()


## it stands before its place, but the food cart still hangs on it, or is on its way home
func waits() -> bool:
	return _is_near() and not t.packing and t.train.rolled() and t.train.roll.goal() < 0 and not Travel.moving


## (while the food cart shall come to it one outline is enough)
func _shown() -> bool:
	return super() and (on or t.train.roll == null or t.train.roll.goal() == 0)


## (and the horses are in their stalls before you are there)
func _looks_round(_mid: Vector2) -> void:
	super(Vector2(t.base().origin.x, t.base().origin.z))
	var stalls: Array[Transform3D] = [Places.at("horse")]
	if t.train.two():
		stalls.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-75.0)), Train.STALL))
	for at in stalls:
		for z: float in [-1.25, -0.55, 0.05, 0.60]:
			var p := at * Vector3(0, 0, z)
			_eyes.others.append(Vector3(p.x, p.z, 0.40))


func _may_begin(_by: int) -> bool:
	return not on and near()


func _leaves() -> void:
	t.gait = 0
	if t.train.fast(1):
		t.train.let_out()
	if t.hitched:
		t._do_hitch(0, false)


func _arrives() -> void:
	begin()
	t.is_home()
	Sfx.play("thud", t.base().origin, 0.9)
	Sfx.play("wood_knock", t.base() * Vector3(OpenCart.HALF.x, 0.5, 0), 0.6, 0.9)
