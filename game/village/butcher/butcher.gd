extends Node3D
## What moves in the butcher's shop. Everything on a hook hangs there like a real weight: who walks into it pushes it aside, who hurries past makes it sway, and it
## comes to rest again. A mouse has a shop of its own at the foot of the right wall and pulls its tail in when somebody comes near. On the roof grazes the one sheep that
## has thought about it. Nothing of it is sent: every device sees the same people walk. Shapes from tools/shops/room_butcher.py and own() in tools/art/village/house_butcher.py.

const NEAR := 14.0                                           # metres from the eye: further away nothing swings
const ROOF := Vector3(0.20, 6.68, 5.80)                      # where the sheep stands
const BODY := 0.27                                           # how thick somebody is
var about := {}
var _paint := ShaderMaterial.new()
var _hooks := PackedVector3Array()
var _long := PackedFloat32Array()
var _out := PackedVector3Array()                             # how far each hangs out of the straight, see swung.gdshader
var _goes := PackedVector3Array()                            # and how fast that changes
var _were := {}                                              # who -> where they were a moment ago
var _heard := 0.0
var _skin: MeshInstance3D
var _embers := Vector3.ZERO
var _water := Vector3.ZERO
var _sheep: MeshInstance3D
var _head: MeshInstance3D
var _scared := 0.0                                           # how long the mouse still stays inside


func _ready() -> void:
	var room: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://shops/butcher.json"))
	for h: Array in room.get("hooks", []):
		_hooks.append(Vector3(h[0], h[1], h[2]))
		_long.append(h[3])
	_embers = _v(room.marks.embers[0])
	_water = _v(room.marks.water[0])
	_out.resize(_hooks.size())
	_goes.resize(_hooks.size())
	_paint.shader = preload("res://village/butcher/swung.gdshader")
	_paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	_paint.set_shader_parameter("hooks", _hooks)
	_paint.set_shader_parameter("tail", _hooks.size() - 1)
	_paint.set_shader_parameter("leans", _out)
	_skin = MeshInstance3D.new()
	_skin.name = "Swung"
	_skin.mesh = Shops._model("butcher", "Swung_Weak" if Village.weak and Shops._model("butcher", "Swung_Weak") else "Swung")
	_skin.material_override = _paint
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skin.layers = 2
	_skin.extra_cull_margin = 0.5
	_skin.visibility_range_end = 10.0 if Village.weak else 26.0
	add_child(_skin)
	var own: Node = (preload("res://village/butcher/own.glb") as PackedScene).instantiate()
	for n: MeshInstance3D in own.find_children("*", "MeshInstance3D", true, false):
		var one := MeshInstance3D.new()
		one.mesh = n.mesh
		one.name = n.name
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = 2
		one.visibility_range_end = 70.0
		add_child(one)
		if n.name == &"Head":
			_head = one
		else:
			_sheep = one
	own.free()
	_graze(0.0)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func lit(night: Night) -> void:
	night.lit(_paint)
	_sheep.material_override = get_parent()._paint            # they wear what the houses wear
	_head.material_override = get_parent()._paint


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var ears := to_local(eye.global_position)
	if ears.length() < 70.0:
		_graze(Time.get_ticks_msec() * 0.001)
	if ears.length() > NEAR:
		return
	if ears.distance_to(_embers) < 7.0:
		Sfx.hold("butcher_embers", "oven_fire", to_global(_embers), 0.30, 1.0)
	if ears.distance_to(Vector3(clampf(ears.x, -4.6, 4.6), _water.y, _water.z)) < 7.0:
		Sfx.hold("butcher_brook", "village_trickle", to_global(Vector3(clampf(ears.x, 1.4, 4.4), _water.y, _water.z)), 0.45, 1.1)
	_heard -= dt
	_swing(minf(dt, 0.1), _who(dt))


## it pulls at the grass, now here, now there, and shifts its weight. It does not look up
func _graze(t: float) -> void:
	var spot := floorf(t / 9.0)
	var into := smoothstep(0.0, 1.6, fmod(t, 9.0))
	var side := lerpf(sin((spot - 1.0) * 2.4), sin(spot * 2.4), into) * 0.42
	var bite := maxf(0.0, sin(t * 2.6)) * smoothstep(1.6, 2.4, fmod(t, 9.0)) * 0.10
	var lift := sin(clampf(fmod(t, 9.0) / 1.6, 0.0, 1.0) * PI) * 0.35
	_sheep.transform = Transform3D(Basis(Vector3.UP, 1.35 + side * 0.25) * Basis(Vector3.BACK, 0.02 * sin(t * 0.7)) * Basis(Vector3.RIGHT, 0.05), ROOF)
	_head.transform = _sheep.transform * Transform3D(Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, -lift + bite), Vector3(0, 0.68, 0.46))


## everybody in here: [where their feet are, how tall, how they move], in the house's own frame
func _who(dt: float) -> Array:
	var all := []
	var seen := {}
	var places := []
	for k in Night.people.size():
		var p := Night.people[k]
		places.append([k, to_local(Vector3(p.x, p.y, p.z)), p.w])
	for v: Villager in Villager.everybody:
		if v.is_inside_tree():
			places.append([v, to_local(v.global_position), 1.6])
	for q: Array in places:
		var at: Vector3 = q[1]
		if absf(at.x) > 5.5 or absf(at.z) > 5.6 or absf(at.y) > 2.0:
			continue
		var was: Vector3 = _were.get(q[0], at)
		var way := (at - was) / maxf(dt, 0.001)
		if way.length() > 9.0:                                   # another one now, or put somewhere else
			way = Vector3.ZERO
		seen[q[0]] = at
		all.append([at, q[2], way])
	_were = seen
	return all


func _swing(dt: float, who: Array) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var steps := maxi(1, ceili(dt / 0.02))
	var h := dt / steps
	var tail := _hooks.size() - 1
	_scared -= dt
	for w: Array in who:
		if Vector2(w[0].x - _hooks[tail].x, w[0].z - _hooks[tail].z).length() < 1.9 + 0.35 * (w[2] as Vector3).length():
			_scared = 6.0
	var goes := 0.17 if _scared > 0.0 else 0.0                # in at once, out again slowly
	_out[tail] = Vector3(move_toward(_out[tail].x, goes, dt * (1.1 if goes > 0.0 else 0.03)), 0.0, 0.16 * sin(t * 1.9) * maxf(0.0, sin(t * 0.37)))
	for i in tail:
		var a := _out[i]
		var v := _goes[i]
		var up := _hooks[i]
		var l := _long[i]
		var pull := 9.8 / (l * 0.62)                             # a short one swings faster than a long one
		var push := Vector3(0.010 * sin(t * 0.83 + up.x * 1.3), 0.012 * sin(t * 0.67 + up.x * 0.9 + 1.0), 0.05 * sin(t * 0.41 + i * 1.7)) * pull      # there is always some draught
		var held := []
		for w: Array in who:
			var off := Vector2(up.x + sin(a.x) * l * 0.7 - w[0].x, up.z + sin(a.y) * l * 0.7 - w[0].z)
			var far := off.length()
			if far > 1.3:
				continue
			var fast := Vector2(w[2].x, w[2].z)
			push += Vector3(fast.x, fast.y, 0.6 * (fast.x - fast.y)) * 0.55 * smoothstep(1.3, 0.3, far)       # the wind they make
			if w[0].y + w[1] > up.y - l + 0.04:
				held.append(Vector2(w[0].x, w[0].z))
		for s in steps:
			v += (push - a * Vector3(pull, pull, 9.0) - v * Vector3(0.9, 0.9, 0.7)) * h
			a += v * h
		for body: Vector2 in held:                              # it lies against them, they do not go through it
			var is_at := Vector2(up.x + sin(a.x) * l * 0.7, up.z + sin(a.y) * l * 0.7)
			var off := is_at - body
			var far := off.length()
			if far < BODY + 0.07 and far > 0.001:
				var to := body + off / far * (BODY + 0.07)
				var n := Vector2(asin(clampf((to.x - up.x) / (l * 0.7), -0.85, 0.85)), asin(clampf((to.y - up.z) / (l * 0.7), -0.85, 0.85)))
				var hit := (n - Vector2(a.x, a.y)) / maxf(dt, 0.001)
				if hit.length() > 1.2 and _heard <= 0.0:
					_heard = randf_range(0.35, 0.8)
					Sfx.play("ladles", to_global(up), clampf(hit.length() * 0.05, 0.08, 0.3), randf_range(0.75, 0.95))
				v = Vector3(clampf(hit.x, -4.0, 4.0), clampf(hit.y, -4.0, 4.0), v.z + clampf(hit.x - hit.y, -2.0, 2.0) * 0.3)
				a = Vector3(n.x, n.y, a.z)
		_out[i] = Vector3(clampf(a.x, -1.1, 1.1), clampf(a.y, -1.1, 1.1), clampf(a.z, -1.0, 1.0))
		_goes[i] = v
	_paint.set_shader_parameter("leans", _out)
