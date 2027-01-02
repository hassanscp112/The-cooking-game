class_name Patty
extends Item
## Minced meat for a burger: a ball, or whatever the smashing iron made of it. Its shape is a handful of numbers, see patty.gdshaderinc,
## so it goes from a ball to a thin disc without a step. Its weight stays: the thinner it gets, the further it reaches.
##
## Zero is under its middle. It lies in a pan like any other food; Frying gives it its heat and look() is what it makes of that.

const DENSE := 1.05e6            # grams in a cubic metre
const THIN := 0.0062             # thinner than this it is not pressed
const SPOKES := 36
const SIDE := [0.0, 0.10, 0.20, 0.28, 0.35, 0.41, 0.46, 0.50, 0.54, 0.59, 0.65, 0.72, 0.80, 0.90, 1.0]

static var _net: ArrayMesh
static var _room := PackedFloat32Array()      # how much of its box a shape fills, for each corner from 2 to 6

var mix := Mix.new({beef = 90.0, tail_fat = 10.0}, 1.0, 0.6)
var high := 0.0                  # metres
var broad := 0.03
var rag := 0.0
var lace := 0.0                  # how far the crisp skirt will reach
var tilt := Vector2.ZERO
var heats := Vector2.ZERO        # how far it is done from below and from above
var sides := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var done := 0.0
var lost := 0.0                  # how much of its juice is gone, 0 to 1: pressed out of it, or fried away
var frying := 0.0                # it lies on hot iron right now
var warm := 0.0                  # 0 cold .. 1 straight from the iron: cheese melts on it
var paint_ := ShaderMaterial.new()
var _was := 0.0

const CRUST := 0.24              # so brown a side has to be before one turns it over
const DARK := 0.68               # from here on the word warns
const TINGE := 0.14              # and so brown at least the other one, before it comes off
const THROUGH := 0.85            # and so far it has to be done in all


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.mesh = net()
	paint_.shader = preload("res://burger/patty.gdshader")
	paint_.set_meta("plain", true)
	paint_.set_shader_parameter("grains", preload("res://kebab/grains.png"))
	paint_.set_shader_parameter("seed", fposmod(id * 0.6180339, 1.0) * 6.283)
	skin.material_override = paint_
	add_child(skin)
	if high <= 0.0:
		high = ball_of(grams())
	reshape()


func grams() -> float:
	return mix.grams()


static func ball_of(g: float) -> float:
	return 2.0 * pow(g / DENSE * 0.75 / PI, 1.0 / 3.0)


## another handful of meat in it
func made_of(m: Mix) -> void:
	mix = m
	high = ball_of(grams())
	reshape()


func _corner() -> float:
	return lerpf(2.0, 6.0, smoothstep(0.92, 0.36, high / ball_of(maxf(grams(), 1.0))))


## what part of the box round it such a shape fills
static func room(corner: float) -> float:
	if _room.is_empty():
		for i in 17:
			var n := 2.0 + i * 0.25
			var s := 0.0
			for k in 64:
				s += pow(1.0 - pow((k + 0.5) / 64.0, n), 2.0 / n) / 64.0
			_room.append(s)
	var x := clampf((corner - 2.0) / 0.25, 0.0, 15.999)
	return lerpf(_room[int(x)], _room[int(x) + 1], fposmod(x, 1.0))


## so far it reaches when it is so high
func reach_at(h: float) -> float:
	var c := lerpf(2.0, 6.0, smoothstep(0.92, 0.36, h / ball_of(maxf(grams(), 1.0))))
	return sqrt(grams() / DENSE / (PI * h * room(c)))


## its numbers have changed
func reshape() -> void:
	mass = maxf(0.01, grams() * 0.001)
	broad = reach_at(high)
	_wide = broad
	holds_what = "Patty" if flat() else "Ball of meat"
	paint_.set_shader_parameter("tall", high)
	paint_.set_shader_parameter("broad", broad)
	paint_.set_shader_parameter("corner", _corner())
	paint_.set_shader_parameter("rag", rag)
	paint_.set_shader_parameter("lace", lace)
	paint_.set_shader_parameter("tilt", tilt)
	mix.paint(paint_)
	set_meta("shape", {from = Vector3(0, high * 0.5, broad), to = Vector3(0, high * 0.5, -broad), up = Vector3.UP, half = broad})      # for travelers/ware.gd
	var shape := get_child(0) as CollisionShape3D
	if shape and shape.shape is CylinderShape3D:
		if not shape.has_meta("own"):
			shape.shape = shape.shape.duplicate()
			shape.set_meta("own", true)
		shape.shape.radius = broad * 0.96
		shape.shape.height = high
		shape.position.y = high * 0.5


## half the box round it, and how that lies in it
func in_pan_box() -> Array:
	return [Vector3(broad * 0.94, high * 0.5, broad * 0.94), Transform3D(Basis(), Vector3(0, high * 0.5, 0))]


func flat() -> bool:
	return high < 0.55 * ball_of(maxf(grams(), 1.0))


## brown on both sides and done in between: off with it
func through() -> bool:
	return done >= THROUGH and maxf(sides[1], sides[4]) >= CRUST and minf(sides[1], sides[4]) >= TINGE


const WAITS := ["raw below", "pale below"]


## what a cook sees of it as soon as it has met a fire, for the small word under the dot: is it time to turn it, or to take it off?
func word() -> String:
	if done < 0.02 and frying <= 0.0:
		return ""
	var up := global_basis.y.y > 0.0
	var below := sides[4] if up else sides[1]
	if maxf(below, sides[1] if up else sides[4]) >= Browning.BURNT:
		return "burnt"
	var dark := below > DARK and frying > 0.0                 # it lies there for too long
	if through():
		return "done, getting dark" if dark else "done"
	if not flat() and below < CRUST:                           # as thick as it is, it takes for ever
		return "press it flat"
	if (heats.x if up else heats.y) < 0.30:
		return "raw below"
	return "pale below" if below < CRUST else "getting dark" if dark else "brown below" if (sides[1] if up else sides[4]) < TINGE else "pink inside"


## what a hand takes hold of: its size changes, so its grip does too
func grip_card() -> Dictionary:
	return {grips = [{edge = Vector2(broad, broad), y = high * 0.5}]} if high < broad else {grips = [{ball = Vector3(0, high * 0.5, 0), r = broad}]}


func round_part() -> float:
	return broad


func shapes_middle() -> Vector3:
	return Vector3(0, high * 0.5, 0)


func shapes() -> Array:
	return [{can = 0.0, to_y = high, r = broad}]


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return Grips.best(grip_card(), side, near, arm)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return Grips.under(grip_card(), side, was.origin, arm)


func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	return Grips.easy(grip_card(), side, near, arm, at.basis.inverse() * Vector3.UP)


## The pan says how done it is and how brown on each side of its box: +x +y +z -x -y -z
func look(now: float, brown: PackedFloat32Array) -> void:
	var more := maxf(0.0, now - done)
	done = now
	var up := global_basis.y.y > 0.0
	if more > 0.0:
		if up:
			heats.x += more * 1.55
			heats.y += more * 0.25 * smoothstep(0.7, 1.2, done)
		else:
			heats.y += more * 1.55
			heats.x += more * 0.25 * smoothstep(0.7, 1.2, done)
	sides = brown.duplicate()
	lost = maxf(lost, clampf((done - 1.05) * 0.8, 0.0, 1.0))
	show_it()


func show_it() -> void:
	var rim := (sides[0] + sides[2] + sides[3] + sides[5]) * 0.25
	paint_.set_shader_parameter("heats", heats)
	paint_.set_shader_parameter("brown", Vector3(sides[4], rim, sides[1]))
	paint_.set_shader_parameter("dry", smoothstep(0.35, 1.0, lost))
	paint_.set_shader_parameter("juicy", smoothstep(0.30, 0.65, done) * (1.0 - smoothstep(0.35, 0.9, lost)) * (1.0 - 0.4 * smoothstep(1.2, 1.6, done)))


func fries(now: float, dt := 0.0) -> void:
	frying = now
	warm = move_toward(warm, now * smoothstep(0.1, 0.5, done), dt * (0.30 if now > warm else 0.012))
	if absf(now - _was) > 0.05:
		_was = now
		paint_.set_shader_parameter("frying", now)


## a guest eats it, see travelers/ware.gd
func eaten_to(share: float) -> void:
	(Bite.of(self, share) if share > 0.0 else Bite.new()).paint(paint_)


func pack() -> PackedByteArray:
	return var_to_bytes([mix.pack(), high, rag, lace, tilt, heats, sides, done, lost, warm])


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var w: Array = bytes_to_var(data)
	mix = Mix.from(w[0])
	high = w[1]
	rag = w[2]
	lace = w[3]
	tilt = w[4]
	heats = w[5]
	sides = w[6]
	done = w[7]
	lost = w[8]
	warm = w[9] if w.size() > 9 else 0.0
	reshape()
	show_it()


## one round net for all of them: its places say only which way round and how far along the side
static func net() -> ArrayMesh:
	if _net:
		return _net
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for s: float in SIDE:
		for k in SPOKES + 1:
			var a := TAU * k / SPOKES
			var t := PI * s
			v.append(Vector3(cos(a) * sin(t), 1.0 - cos(t), sin(a) * sin(t)) * 0.03)
			n.append(Vector3(cos(a) * sin(t), -cos(t), sin(a) * sin(t)))
			uv.append(Vector2(float(k) / SPOKES, s))
			uv2.append(Vector2.ZERO)
	for i in SIDE.size() - 1:
		for k in SPOKES:
			var o := i * (SPOKES + 1) + k
			var p := o + SPOKES + 1
			if i > 0:
				idx.append_array([o, o + 1, p + 1])
			if i < SIDE.size() - 2:
				idx.append_array([o, p + 1, p])
	var from := v.size()
	for j in 3:
		for k in SPOKES + 1:
			var a := TAU * k / SPOKES
			v.append(Vector3(cos(a), 0.0, sin(a)) * 0.03)
			n.append(Vector3.UP)
			uv.append(Vector2(float(k) / SPOKES, 0.0))
			uv2.append(Vector2(0.01 + j * 0.62, 0.0))
	for j in 2:
		for k in SPOKES:
			var o := from + j * (SPOKES + 1) + k
			var p := o + SPOKES + 1
			idx.append_array([o, o + 1, p + 1, o, p + 1, p])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_TEX_UV] = uv
	m[Mesh.ARRAY_TEX_UV2] = uv2
	m[Mesh.ARRAY_INDEX] = idx
	_net = ArrayMesh.new()
	_net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	_net.custom_aabb = AABB(Vector3(-0.12, -0.01, -0.12), Vector3(0.24, 0.10, 0.24))
	return _net
