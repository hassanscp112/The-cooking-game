class_name VillageBridges
extends Node3D
## What moves on the two bridges, and what is under one's feet there. In the world's own frame.
## At the unfinished bridge stands a wheel one walks in. Whoever goes into it and walks turns it, and its rope lifts a stone; whoever walks the other way lets the stone
## down. Nobody has to press anything and nothing is sent: every device sees the same people walk. Shapes and measures: tools/art/village/bridges_alone.py

const HERE := "res://village/bridges/"
const PULL := 3.4                                            # so fast the wheel turns, in metres a second for each metre one stands away from its middle
const FAST := 3.2                                            # metres a second its wall runs at most
const LIFTS := 0.16                                          # metres the stone rises for each metre one walks
const LOOK := 60.0                                           # metres from the eye: further away nothing moves

static var _m := {}

var _wheel: MeshInstance3D
var _stone: MeshInstance3D
var _basket: MeshInstance3D
var _rope := MeshInstance3D.new()
var _cook: Cook
var _runs := 0.0                                             # how fast the wheel's wall runs, plus: the stone rises
var _turned := 0.0
var _hangs := 0.0
var _swing := Vector2.ZERO                                   # of the stone, along the bridge and across
var _swing_v := Vector2.ZERO
var _look := 0.0


static func measures() -> Dictionary:
	if _m.is_empty():
		_m = JSON.parse_string(FileAccess.get_file_as_string(HERE + "bridges.json"))
	return _m


static func _own(b: Dictionary, p: Vector2) -> Vector2:
	var d := p - Vector2(b.at[0], b.at[b.at.size() - 1])
	var way := Vector2(b.way[0], b.way[1])
	return Vector2(d.dot(way), way.cross(d))


## "planks" where one walks on hollow wood, else "". For steps, hooves and wheels: the sounds are plank, plank_hoof and plank_wheels
static func underfoot(p: Vector2) -> String:
	if absf(p.x - 119.0) < 40.0:                             # quick for nearly every step in the village
		return ""
	var r: Dictionary = measures().roofed
	var q := _own(r, p)
	if q.x > 0.0 and q.x < r.long and (absf(q.y) < r.free + 0.1 or q.x > r.bay[0] and q.x < r.bay[1] and absf(q.y) < r.bay[2]):
		return "planks"
	var u: Dictionary = measures().ravine
	q = _own(u, p)
	if q.x > u.planks[0] and q.x < u.planks[1] + 0.2 and absf(q.y) < u.planks[2]:
		return "planks"
	return "planks" if not is_nan(_in_wheel(p)) else ""


## how far from its middle somebody stands in the wheel, along the bridge, or nan
static func _in_wheel(p: Vector2) -> float:
	var u: Dictionary = measures().ravine
	var at: Array = u.wheel.at
	var way := Vector2(u.way[0], u.way[1])
	var d := p - Vector2(at[0], at[2])
	var along := d.dot(way)
	return along if absf(along) < 1.35 and absf(way.cross(d)) < u.wheel.deep * 0.5 + 0.05 else NAN


func _ready() -> void:
	Sfx.learn(HERE + "sound/")
	var u: Dictionary = measures().ravine
	var place: Node = (load(HERE + "moving.glb") as PackedScene).instantiate()
	_wheel = _piece(place, "Wheel")
	_stone = _piece(place, "Stone")
	_basket = _piece(place, "Basket")
	place.free()
	var turn := Basis(Vector3.UP, -Vector2(u.way[0], u.way[1]).angle())
	_wheel.transform = Transform3D(turn, _v(u.wheel.at))
	_basket.transform = Transform3D(turn, _v(u.basket))
	_hangs = u.hangs[1]
	var line := CylinderMesh.new()                            # one metre of rope, drawn out as long as it has to be
	line.top_radius = 0.022
	line.bottom_radius = 0.022
	line.height = 1.0
	line.radial_segments = 5
	line.rings = 0
	line.cap_top = false
	line.cap_bottom = false
	_rope.mesh = line
	_rope.layers = 2
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.visibility_range_end = LOOK
	add_child(_rope)
	_show()


## the village's own paint, so that it all looks of one piece
func lit(night: Night) -> void:
	var v := get_parent() as Village
	for n: MeshInstance3D in [_wheel, _stone, _basket]:
		n.material_override = v._paint
	var hemp := ShaderMaterial.new()
	hemp.shader = preload("res://look/scan.gdshader")
	hemp.set_shader_parameter("tint", Color(0.62, 0.53, 0.38))
	_rope.material_override = hemp
	night.lit(hemp, Village.SPOT)


func _piece(place: Node, what: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = what
	n.mesh = (place.get_node(what) as MeshInstance3D).mesh
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 130.0
	add_child(n)
	return n


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(_wheel.position) > LOOK * LOOK:
		return
	dt = minf(dt, 0.05)
	var u: Dictionary = measures().ravine
	var push := 0.0
	for p: Vector4 in Night.people:
		var far := _in_wheel(Vector2(p.x, p.z))
		if not is_nan(far) and absf(p.y - _wheel.position.y) < 2.4:
			push += signf(far) * maxf(absf(far) - 0.12, 0.0) * PULL
	push = clampf(push, -FAST, FAST)
	if push > 0.0 and _hangs >= u.hangs[0] or push < 0.0 and _hangs <= u.hangs[2]:      # the rope is at its end, the wheel stands like a wall
		push = 0.0
	var was := _runs
	_runs = lerpf(_runs, push, 1.0 - exp(-6.0 * dt))
	if absf(_runs) < 0.01 and push == 0.0:
		_runs = 0.0
		if was != 0.0:
			Sfx.play("wood", _wheel.position, 0.5, 0.75)
	_turned = fposmod(_turned - _runs * dt / float(u.wheel.inside), TAU)
	_hangs = clampf(_hangs + _runs * LIFTS * dt, u.hangs[2], u.hangs[0])
	_carry(dt)
	if _runs != 0.0:
		Sfx.hold("walking_wheel", "walking_wheel", _wheel.position, clampf(absf(_runs) / FAST, 0.0, 1.0) * 0.9, 1.8)
	var long := maxf(float(u.rope[1]) - _hangs + 1.0, 0.6)      # the stone hangs like a pendulum: wind, and a jerk when the wheel starts
	var t := Time.get_ticks_msec() * 0.001
	var wind := Vector2(sin(t * 0.53), sin(t * 0.37 + 1.0)) * 0.035
	_swing_v += (-(_swing - wind) * 9.8 / long - _swing_v * 0.35) * dt + Vector2((_runs - was) * 0.05, 0.0)
	_swing += _swing_v * dt
	_show()


## the wall runs back under the one who walks in it: so one walks and walks and stays where one is
func _carry(dt: float) -> void:
	if _cook == null or not is_instance_valid(_cook):
		_look -= dt
		if _look > 0.0:
			return
		_look = 1.0
		var k := get_tree().root.find_children("*", "Kitchen", true, false)
		_cook = (k[0] as Kitchen).my_cook() if k else null
		return
	if _runs != 0.0 and _cook.air < 0.02 and not is_nan(_in_wheel(_cook.place)):
		var u: Dictionary = measures().ravine
		_cook.place -= Vector2(u.way[0], u.way[1]) * _runs * dt


func _show() -> void:
	var u: Dictionary = measures().ravine
	var turn := Basis(Vector3.UP, -Vector2(u.way[0], u.way[1]).angle())
	_wheel.basis = turn * Basis(Vector3.BACK, _turned)
	var top := _v(u.rope)
	var hang := Basis(turn.x, _swing.y) * Basis(turn.z, _swing.x)
	var down := top - hang.y * (top.y - _hangs)
	_stone.transform = Transform3D(hang * turn, down)
	_rope.transform = Transform3D(hang.scaled_local(Vector3(1, top.y - _hangs, 1)), (top + down) * 0.5)
	_basket.basis = turn * Basis(Vector3.RIGHT, _swing.y * 1.4) * Basis(Vector3.BACK, _swing.x)
