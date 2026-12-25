class_name Limb
extends Food
## A part of an animal: a leg, a shoulder, half of the ribs. A food like any other, cut anywhere, thrown in any pot. As long as it sits on its animal
## it moves with that (Food.sit_on). What it doesn't share with other food is its crust: what the fire over the spit did to every place of it.

const LOOK := preload("res://animals/limb.gdshader")
const DICED := preload("res://animals/limb_diced.gdshader")

var crust: Crust
var net: Crust.Spots
var had := 0.0                               # so done it was when it came off. What it got since then it got all over, see set_cooked()


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	super(l, at, mesh)
	net = Crust.of(kind)
	if crust == null:
		crust = Crust.new()
	_paint.shader = LOOK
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
func take_crust(c: Crust) -> void:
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
