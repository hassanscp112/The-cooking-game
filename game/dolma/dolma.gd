class_name DolmaStation
extends Node3D
## Rice and dolma: the table behind the cart with everything on it, and the clay stove beside it. See core/plugs.gd

const FIRST := 38000             # numbers nobody else gives away
const STOVE := Vector2(-2.46, -2.16)
const SEAT := 0.664              # the pot stands so high on it
const BENCH := Vector2(-0.33, -2.33)
const BENCH_TOP := 0.72

var kitchen: Kitchen
var table: Table
var stove: Table                 # a pot stands on it, so it counts as a small table
var bench: Table
var fire := 0.6                  # 0 shut .. 1 the door wide open
var _bed := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _door: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	table = kitchen.bring_table("back_right")
	stove = _small_table(STOVE, 0.16, SEAT, 0.22)
	bench = _small_table(BENCH, 0.24, BENCH_TOP, 0.05)
	_build_stove()
	_build_bench()
	_lay()


func _small_table(at: Vector2, half: float, top: float, turn: float) -> Table:
	var t := Table.new()
	t.at = at
	t.half = Vector2(half, half)
	t.top = top
	t.turn = turn
	kitchen.add_child(t)
	kitchen.tables.append(t)
	return t


## everything in its place. Numbers follow the order here: only add at the end
func _lay() -> void:
	var on := func(x: float, z: float, turn := 0.0, y := 0.0) -> Transform3D:
		var p := table.out(Vector2(x, z))
		return Transform3D(Basis(Vector3.UP, table.turn + deg_to_rad(turn)), Vector3(p.x, table.top + 0.002 + y, p.y))
	var plan := [
		["rice_sack", on.call(-0.565, -0.185, 20)],
		["scoop", on.call(-0.565, -0.185, -38, 0.262)],
		["wash_bowl", on.call(-0.225, -0.165)],
		["filling_bowl", on.call(0.115, -0.170)],
		["water_jar", on.call(0.345, -0.215, -60)],
		["veg_basket", on.call(0.565, -0.175)],
		["pot_weight", on.call(-0.580, 0.205)],
		["rib_dish", on.call(-0.580, 0.205, 0, 0.018)],
		["roll_board", on.call(-0.085, 0.185)],
		["leaf_dish", on.call(0.395, 0.170)],
		["sauce_jug", on.call(0.610, 0.180, -50)],
		["saffron_cup", on.call(-0.385, 0.010)],
		["wide_pot", Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, SEAT + 0.002, STOVE.y))],
		["cloth_lid", Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, SEAT + 0.182, STOVE.y))],
		["big_tray", Transform3D(Basis(Vector3.UP, bench.turn), Vector3(BENCH.x, BENCH_TOP + 0.002, BENCH.y))],
		["turner", Transform3D(Basis(Vector3.UP, 0.7), Vector3(BENCH.x - 0.03, BENCH_TOP + 0.012, BENCH.y - 0.06))],
	]
	for i in plan.size():
		kitchen.make(plan[i][0], FIRST + i, plan[i][1])


func _build_stove() -> void:
	var at := Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, 0, STOVE.y))
	var root := Node3D.new()
	root.name = "Stove"
	root.transform = at
	add_child(root)
	var body := Paint.part("res://dolma/kit.glb", "Stove")
	body.material_override = Paint.mat("res://dolma/kit.png")
	root.add_child(body)
	_door = Paint.part("res://dolma/kit.glb", "Stove_Door")
	_door.material_override = Paint.mat("res://dolma/kit.png")
	root.add_child(_door)
	_bed.shader = preload("res://liquid/coals.gdshader")
	_bed.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var bed := MeshInstance3D.new()
	bed.mesh = Embers._heap()
	bed.scale = Vector3(0.82, 1.5, 0.82)
	bed.position.y = 0.095
	bed.material_override = _bed
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.9
	_light.omni_attenuation = 1.3
	_light.position = Vector3(0, 0.22, 0.20)
	root.add_child(_light)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	for s: Array in [[0.212, 0.0, 0.64], [0.165, 0.64, SEAT]]:
		var c := CollisionShape3D.new()
		var can := CylinderShape3D.new()
		can.radius = s[0]
		can.height = s[2] - s[1]
		can.margin = 0.004
		c.shape = can
		c.position.y = (s[1] + s[2]) * 0.5
		solid.add_child(c)
	root.add_child(solid)
	kitchen.blocks.append(Vector3(STOVE.x, STOVE.y, 0.46))


func _build_bench() -> void:
	var m := Paint.part("res://dolma/kit.glb", "Stump")
	m.material_override = Paint.mat("res://dolma/kit.png")
	m.transform = Transform3D(Basis(Vector3.UP, bench.turn), Vector3(BENCH.x, 0, BENCH.y))
	add_child(m)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	var c := CollisionShape3D.new()
	var can := CylinderShape3D.new()
	can.radius = 0.245
	can.height = BENCH_TOP
	can.margin = 0.004
	c.shape = can
	c.position.y = BENCH_TOP * 0.5
	solid.add_child(c)
	m.add_child(solid)


# ---------------------------------------------------------------- what others ask

## 0..1, how hard the fire works on what stands on it
func heat_under(v: Item) -> float:
	var d := v.global_position - Vector3(STOVE.x, SEAT, STOVE.y)
	if absf(d.y) > 0.05 or Vector2(d.x, d.z).length() > 0.10:
		return 0.0
	return lerpf(0.12, 1.25, fire)


## a pot goes right onto the fire, not a hand's width beside it
func seat(v: Item, at: Vector3) -> Vector3:
	if v.card.solid[0].has("wall") and v.round_part() > 0.10 and Vector2(at.x - STOVE.x, at.z - STOVE.y).length() < 0.16 + v.round_part() and kitchen.table_at(Vector2(at.x, at.z)) == stove:
		return Vector3(STOVE.x, SEAT, STOVE.y)
	return at


func _process(dt: float) -> void:
	_t += dt
	var flick := 0.86 + 0.10 * sin(_t * 9.0) + 0.06 * sin(_t * 23.7)
	_light.light_energy = (0.35 + 0.9 * fire) * flick
