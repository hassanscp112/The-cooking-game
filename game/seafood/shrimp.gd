class_name Shrimp
extends Food
## A shrimp without its head, or a piece of one. It curls as it gets done: a loose C is juicy, a tight O was too long over the fire.
## On an iron it is bent from the start, so that the iron goes through it twice, see threads.gd.

const LONG := 0.086
const RAW := 14.0                # radians a metre: how it lies there raw
const BENT := 38.0               # pushed on to an iron
const JUST := 46.0               # done
const TIGHT := 66.0              # and overdone

const SHADER := preload("res://seafood/shrimp.gdshader")

var bent := 0.0                  # 1: it is on an iron
var much := 0.0                  # how done it looks, as set_cooked() says
var _shown := -1.0


## raw ones in a heap
static func lying() -> ShaderMaterial:
	var m := Foods.look("shrimp")
	m.shader = SHADER
	m.set_shader_parameter("curl", 20.0)
	return m


func sprout() -> Food:
	var s := Shrimp.new()
	s.much = much
	return s


## how strongly it is bent now, radians a metre
func curl() -> float:
	var c := lerpf(RAW, JUST, smoothstep(0.1, 1.0, much))
	c = lerpf(c, TIGHT, smoothstep(1.15, 1.9, much))
	return maxf(c, BENT * bent)


## half of the round it makes, radians
func _round() -> float:
	return LONG * 0.5 * curl() * (1.0 - 0.10 * minf(much, 1.0) - 0.10 * maxf(much - 1.0, 0.0))


## where an iron goes through, in its own space: across the round, near enough to its back that it meets the meat twice
func eye() -> Vector3:
	var r := 1.0 / curl()
	return Vector3(0, r * cos(0.72 * _round()) - r, 0) - mid if lump == Foods.whole(kind) else heart()


## half the length of iron it takes
func takes_up() -> float:
	return sin(minf(_round(), PI * 0.5)) / curl() + 0.009


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	if _paint == null:
		_paint = lying()
	super.reshape(l, at, mesh)
	if dice == null:
		_paint.shader = SHADER                               # chips have the shader all chips have
	skin.custom_aabb = AABB(Vector3.ONE * -0.07, Vector3.ONE * 0.14)
	_shown = -1.0
	show_curl()


func show_curl() -> void:
	var c := curl()
	if absf(c - _shown) > 0.2:
		_shown = c
		_paint.set_shader_parameter("curl", c)


func set_cooked(m: float) -> void:
	much = m
	super.set_cooked(m)
	show_curl()
