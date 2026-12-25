class_name Oven
extends Node3D
## The clay oven on its own two wheels. A small wood fire burns inside on the left; the dome stores its heat and shows it by its colour.

const MODEL := "res://oven/oven.glb"
const FLOOR := 1.02                  # the same numbers as in tools/art/oven.py
const AT := Vector2(3.35, 1.55)
const YAW := -63.0
const BLAZE := Vector3(-0.24, 0.11, -0.02)
const AROUND := 24
const RINGS := 6

static var haste := 1.0

var kitchen: Kitchen
var hot := 0.0                       # what the clay has stored, 0 to 1
var burns := 1.0                     # how much burns in it now
var room := Node3D.new()             # its zero is the middle of the floor inside
var _clay := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _flames: Array[Node3D] = []
var _t := 0.0
# the pizza of the test
var pizza: MeshInstance3D
var peel: MeshInstance3D
var brown := PackedFloat32Array()
var wet := PackedFloat32Array()
var melt := PackedFloat32Array()
var _look := ShaderMaterial.new()
var _state: ImageTexture
var _due := 0.0


func _ready() -> void:
	position = Vector3(AT.x, Clearing.high(AT), AT.y)
	room.position.y = FLOOR
	rotation.y = deg_to_rad(YAW)
	add_child(room)
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	_clay.shader = preload("res://oven/clay.gdshader")
	_clay.set_shader_parameter("paint", preload("res://oven/clay.png"))
	night.lit(_clay)
	_put("Dome", _clay)
	for part in [["Wagon", ["wood", "burned", "mud"], Color(1.0, 0.80, 0.62)], ["Wagon_Ends", ["log_end", "burned", "mud"], Color.WHITE], ["Peel", ["wood", "burned", "bark"], Color(1.25, 1.02, 0.78)], ["Logs", ["bark", "burned", "bark"], Color(0.8, 0.5, 0.35)]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for i in 3:
			m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % part[1][i]))
		m.set_shader_parameter("tint", part[2])
		if part[0] == "Logs":                                # lit by the oven's own fire
			m.set_shader_parameter("fire_at", to_global(room.position + Vector3(-0.1, 0.25, 0.25)))
			m.set_shader_parameter("fire_light", Vector3(1.0, 0.42, 0.14) * 3.0)
		else:
			night.lit(m)
		_put(part[0], m)
	peel = room.get_node("Peel")
	peel.layers = 1
	var bed := ShaderMaterial.new()
	bed.shader = preload("res://look/ember.gdshader")
	bed.set_shader_parameter("tile_a", preload("res://assets/scans/ash.png"))
	_put("Embers", bed)
	for f in [[Vector3(-0.27, 0.02, -0.12), Vector2(0.30, 0.34)], [Vector3(-0.22, 0.01, 0.09), Vector2(0.24, 0.17)], [Vector3(-0.31, 0.03, 0.00), Vector2(0.24, 0.27)]]:
		var q := QuadMesh.new()
		var n := MeshInstance3D.new()
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/flame.gdshader")
		m.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
		m.set_shader_parameter("dots", Vector2(26, 26))
		n.mesh = q
		n.material_override = m
		n.position = f[0]
		n.scale = Vector3(f[1].x, f[1].y, f[1].x)
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		room.add_child(n)
		_flames.append(n)
	_light.light_color = Color("ff8a3c")                      # what comes out of the mouth: on the peel, the hands, the cook's front
	_light.omni_range = 1.5
	_light.omni_attenuation = 1.2
	_light.light_cull_mask = 1
	_light.position = Vector3(-0.05, 0.24, 0.26)
	room.add_child(_light)
	_look.shader = preload("res://oven/pizza.gdshader")
	_look.set_shader_parameter("paint", preload("res://oven/pizza.png"))
	_look.set_shader_parameter("melt", preload("res://oven/pizza_melt.png"))
	_look.set_shader_parameter("blaze", room.to_global(BLAZE) if is_inside_tree() else Vector3.ZERO)
	pizza = _put("Pizza", _look)
	pizza.layers = 1
	for p: PackedFloat32Array in [brown, wet, melt]:
		p.resize(AROUND * RINGS)
	wet.fill(0.5)
	pizza.visible = false
	_picture()
	kitchen.blocks.append(Vector3(position.x, position.z, 0.85))


func _put(part: String, m: Material) -> MeshInstance3D:
	var n := Paint.part(MODEL, part)
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	room.add_child(n)
	return n


## How hot it is at a place in the oven, for everything that browns (see cooking/heat.gd): the floor heats from below, the dome from
## above, and the fire from its side, much more when near. Outside the oven it is nothing
func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	var p := room.to_local(place)
	if p.y < -0.02 or p.y > 0.40 or p.z > 0.44 or Vector2(p.x / 0.47, p.z / 0.49).length() > 1.0:
		return 0.0
	var dome := hot * 0.42 * Heat.seen(facing, Vector3.UP)
	var ground := hot * 0.40 * Heat.seen(facing, Vector3.DOWN)
	var to := BLAZE - p
	var near := 0.030 / (0.030 + maxf(0.0, to.length_squared() - 0.02))
	return clampf(dome + ground + burns * near * 0.82 * Heat.seen(facing, room.global_basis * to + Vector3.UP * 0.1), 0.0, 1.0)


## how much of the fire's own light falls on what stands there
func glow_at(place: Vector3) -> float:
	var p := room.to_local(place)
	return burns * smoothstep(0.62, 0.34, p.z) if absf(p.x) < 0.5 and p.z > -0.5 and p.y > -0.05 and p.y < 0.4 else 0.0


func _picture() -> void:
	var b := PackedByteArray()
	b.resize(AROUND * RINGS * 3)
	for i in AROUND * RINGS:
		b[i * 3] = int(clampf(brown[i] / Browning.COAL, 0.0, 1.0) * 255.0)
		b[i * 3 + 1] = int(clampf(melt[i], 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(AROUND, RINGS, false, Image.FORMAT_RGB8, b)
	if _state:
		_state.update(img)
	else:
		_state = ImageTexture.create_from_image(img)
		_look.set_shader_parameter("state", _state)


func _bake(dt: float) -> void:
	var heats := PackedFloat32Array()
	var all := 0.0
	for j in RINGS:
		for i in AROUND:
			var a := TAU * (i + 0.5) / AROUND
			var r := (j + 0.5) / RINGS
			var d := Vector3(cos(a), 0, sin(a))
			var p := pizza.global_transform * (d * r * 0.165 + Vector3.UP * 0.01)
			var h := heat_at(p, (pizza.global_basis * (d * smoothstep(0.75, 1.0, r) * 0.8 + Vector3.UP)).normalized())
			heats.append(h)
			var k := j * AROUND + i
			melt[k] = minf(1.0, melt[k] + h * 0.075 * dt)
			all += melt[k] / (AROUND * RINGS)
	Browning.step(brown, wet, heats, dt * 0.75)
	_look.set_shader_parameter("puff", smoothstep(0.05, 0.75, all))
	_picture()


func _process(dt: float) -> void:
	_t += dt
	hot = move_toward(hot, burns, dt * haste * 0.004)
	var f := 0.88 + 0.08 * sin(_t * 7.0) + 0.06 * sin(_t * 17.0)
	_light.light_energy = (0.25 * hot + 0.75 * burns) * f * 0.75
	_clay.set_shader_parameter("hot", hot)
	_clay.set_shader_parameter("burns", burns)
	for i in _flames.size():
		_flames[i].visible = burns > 0.2 + 0.2 * i
	var inside := room.to_local(pizza.global_position)
	_look.set_shader_parameter("blaze", room.to_global(BLAZE))
	_look.set_shader_parameter("burns", burns * smoothstep(0.62, 0.34, inside.z))
	_due += dt
	if _due > 0.12 and pizza.visible:
		_bake(_due * haste)
		_due = 0.0
