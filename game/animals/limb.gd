class_name Limb
extends Food
## A part of an animal: a leg, a shoulder, half of the ribs. A food like any other, cut anywhere, thrown in any pot. As long as it sits on its animal
## it moves with that (Food.sit_on). What it doesn't share with other food is its crust: what the fire over the spit did to every place of it.

const LOOK := preload("res://animals/limb.gdshader")
const SHADE := Vector3(0.33, 0.29, 0.225)     # away from the lanterns a whole sheep is much to look at: the usual warm shade made an orange or a pink of it
const DICED := preload("res://animals/limb_diced.gdshader")

var crust: RoastCrust
var net: RoastCrust.Spots
var homing := 0.0                            # so many seconds more it is on its way through the air to
var _leap := []                              # [from, to, how far aside, seconds]
var had := 0.0                               # so done it was when it came off. What it got since then it got all over, see set_cooked()


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	super(l, at, mesh)
	net = RoastCrust.of(kind)
	if crust == null:
		crust = RoastCrust.new()
	_paint.shader = LOOK
	_paint.set_shader_parameter("warmth", SHADE)
	_paint.set_shader_parameter("crust", crust.picture())


func show_dice(d: Dice, arrays: Array, jump: bool) -> void:
	super(d, arrays, jump)
	_paint.shader = DICED


## what is cut off an animal that still turns over its fire has seen enough of it. Two pieces of a leg that lies on the board share one crust
func sprout() -> Food:
	var f := Limb.new()
	f.shrunk = shrunk
	f.had = had
	f.crust = crust.copy() if on_body else crust
	return f


## another crust, from a friend
func take_crust(c: RoastCrust) -> void:
	crust = c
	_paint.set_shader_parameter("crust", c.picture())


func set_cooked(much: float) -> void:
	if on_body:                                              # the crust shows it better
		had = much
		super(maxf(1.0, much) if much > 1.0 else 0.0)
	elif much <= had + 0.01:
		super(maxf(1.0, much) if much > 1.0 else 0.0)
	else:
		super(much if much > 1.0 else (much - had) / maxf(0.05, 1.0 - had))


## the blade is through: nothing pins it any more
func let_go() -> void:
	_still_until = 0
	_pinned = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	settle()


## a leg on an animal that is laid down flies nowhere: no hand shall catch it
func pace() -> Vector3:
	return Vector3.ZERO if on_body or homing > 0.0 else super.pace()


## A leap to somewhere, in an arc that nothing on the way can spoil. `aside`: so far it swings out at the half of it, not to fly past somebody's nose
func leap(to: Vector3, secs: float, aside: Vector3) -> void:
	homing = secs
	_leap = [global_position, to, aside + Vector3.UP * 0.35, secs]


func home_in(dt: float) -> void:
	homing -= dt
	if homing <= 0.0 or not mine() or holders:
		homing = 0.0
		linear_velocity = Vector3.DOWN * 0.3
		settle()
		return
	freeze = false
	collision_mask = 0
	var u: float = 1.0 - homing / _leap[3]
	linear_velocity = ((_leap[0] as Vector3).lerp(_leap[1], u) + _leap[2] * sin(u * PI) - global_position) / dt


## where it is going to lie
func goal() -> Vector3:
	return _leap[1] if homing > 0.0 else global_position


func set_fire(much: float) -> void:
	_paint.set_shader_parameter("fire", much)


## How done the crust makes it, and how brown: what is cut from the middle is rarer than the rim. [done, brown, black]
func by_crust() -> Array:
	if lump == Foods.whole(kind):
		return [crust.done_all(net), crust.brown_all(), crust.black_all()]
	var c := lump.middle
	var done := crust.done_at(net, c)
	var brown := 0.0
	var black := 0.0
	var step_ := maxi(1, _pts.size() / 10)
	var n := 0
	var back := form.inverse()
	for i in range(0, _pts.size(), step_):
		var p := back * _pts[i] + mid
		done += crust.done_at(net, c.lerp(p, 0.55)) + crust.done_at(net, c.lerp(p, 0.90))
		var b := crust.brown_at(net, p)
		brown += b
		black += float(b > Browning.DARK + 0.06)
		n += 1
	return [done / (1.0 + n * 2.0), brown / n, black / n]


## a whole leg is a thing one carries by its shank; nobody wants one that hangs on an animal in the way of the eye while that is carried
func settle() -> void:
	super.settle()
	if on_body and on_body.holders:
		collision_layer = CARRIED
