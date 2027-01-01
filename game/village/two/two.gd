class_name TwoHomes
extends Node3D
## The inside of the two neighbours' house, both homes, under one node in the frame of the house (zero on the floor in the middle, +z out of the front
## doors). Shape and light: tools/homes/two.py and make_two.py. The village makes it, places it and calls `lit(night)`; where feet may not go is in game/shops/two.json. What lives in here: the two
## fires, one in each home, and the boat, which swings when somebody walks into it. It goes by Night.people, so a friend or a neighbour moves it too.

const DIR := "res://village/two/two."
const SHOULDER := 0.24                                       # half as wide as somebody who walks past
const HEAVY := 0.55                                          # how fast a swing dies away
static var _kept := {}
var about := {}                                              # the house in village.json, from the village
var room := {}                                               # the json: marks, solid, lamps, doors
var paint := ShaderMaterial.new()                            # `lamps`, `embers`, `open` as in the shops
var boat := Node3D.new()
var marks := {}                                              # name -> Transform3D in the house's frame
var _flames := MultiMeshInstance3D.new()
var _ropes := MultiMesh.new()
var _ties := PackedVector3Array()                            # where the ropes are tied, seen from the boat
var _beams := PackedVector3Array()                           # and where they come from
var _home := Transform3D.IDENTITY
var _off := Vector2.ZERO                                     # how far the boat has swung, x and z, metres
var _goes := Vector2.ZERO
var _turn := 0.0
var _turns := 0.0
var _creaked := 0.0
var _look := 0.0
var _mine := 0                                               # on whose side the eye is: -1 the left home, 1 the right one
var _long := 2.6                                             # the ropes, metres


static func make() -> TwoHomes:
	return TwoHomes.new()


func _init() -> void:
	name = "Inside_two"
	_build()


func lit(night: Night) -> void:
	night.lit(paint)


## `plain`: its shape for weak phones, and for the home one only looks into
static func _mesh(part: String, plain := false) -> Mesh:
	if _kept.is_empty():
		var n: Node = (load(DIR + "glb") as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			_kept[String(c.name)] = c.mesh
		n.free()
	return _kept[part + "_Weak"] if plain and _kept.has(part + "_Weak") else _kept[part]


static func forget() -> void:
	_kept.clear()


func _build() -> void:
	room = (load(DIR + "json") as JSON).data
	paint.shader = preload("res://village/two/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	paint.set_shader_parameter("gleam", 1.0)
	for k: String in room.marks:
		marks[k] = Transform3D(Basis(Vector3.UP, deg_to_rad(room.marks[k][1])), _v(room.marks[k][0]))
	_skin(self, "Left")
	_skin(self, "Right")
	_home = marks.boat
	boat.name = "Boat"
	boat.transform = _home
	add_child(boat)
	_skin(boat, "Boat")
	_rig()
	_burn()
	for l: Dictionary in room.lamps:                        # only for what is real in there: hands, figures, food. The rooms have their own light
		var o := OmniLight3D.new()
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		add_child(o)
	_stop()


func _skin(to: Node3D, part: String) -> void:
	var m := MeshInstance3D.new()
	m.name = "Skin_" + part
	m.mesh = _mesh(part, Village.weak)
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	to.add_child(m)


func _rig() -> void:
	for k: String in ["tie_00", "tie_01", "tie_10", "tie_11"]:
		_ties.append(marks[k].origin)
		var at: Vector3 = _home * marks[k].origin
		var up := at + Vector3(0, 0, -at.z * 0.10)
		up.y = _under_roof(up.z) - 0.10
		_beams.append(up)
		_long = up.y - at.y
	var rope := CylinderMesh.new()
	rope.top_radius = 0.013
	rope.bottom_radius = 0.013
	rope.height = 1.0
	rope.radial_segments = 5
	rope.rings = 0
	_ropes.transform_format = MultiMesh.TRANSFORM_3D
	_ropes.mesh = rope
	_ropes.instance_count = 4
	var o := MultiMeshInstance3D.new()
	o.name = "Ropes"
	o.multimesh = _ropes
	o.material_override = Paint.mat("res://assets/scans/rope.png")
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.layers = 2
	o.custom_aabb = AABB(_home.origin - Vector3(2.4, 0.2, 1.2), Vector3(4.8, 4.6, 2.4))
	add_child(o)
	_hang()


func _under_roof(z: float) -> float:
	return room.high + (room.ridge[1] - room.high) * pow(1.0 - absf(z) / (room.inside[1] * 0.5), 0.92)


func _hang() -> void:
	var up := _long - sqrt(maxf(_long * _long - _off.length_squared(), 0.1))
	boat.transform = Transform3D(Basis(Vector3.UP, _turn) * _home.basis, _home.origin + Vector3(_off.x, up, _off.y))
	boat.rotate_object_local(Vector3.RIGHT, _off.y * 0.10)
	for i in 4:
		var a := boat.transform * _ties[i]
		var way := _beams[i] - a
		var y := way.normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		_ropes.set_instance_transform(i, Transform3D(Basis(x, way, x.cross(y)), (a + _beams[i]) * 0.5))


## whoever walks against it pushes it away and turns it a little; then it swings home by itself, more slowly than one thinks: it is heavy
func _swing(dt: float) -> void:
	var into := global_transform.affine_inverse()
	var push := Vector2.ZERO
	var twist := 0.0
	for p: Vector4 in Night.people:
		var q := boat.transform.affine_inverse() * (into * Vector3(p.x, p.y, p.z))
		if absf(q.x) > 1.85 + SHOULDER or absf(q.z) > 0.6 + SHOULDER:
			continue
		var side := 0.58 * pow(maxf(0.0, 1.0 - pow(minf(absf(q.x) / 1.85, 1.0), 2.6)), 0.72) + SHOULDER
		var deep := side - absf(q.z)
		if deep <= 0.0:
			continue
		var away := boat.transform.basis * Vector3(0, 0, -signf(q.z))
		push += Vector2(away.x, away.z) * deep
		twist += deep * q.x * signf(q.z)
	var still := push == Vector2.ZERO and _off.length() < 0.002 and _goes.length() < 0.004 and absf(_turn) < 0.002
	if still:
		return
	var pull := 9.81 / _long
	_goes += (push * 26.0 - _off * pull) * dt
	_goes *= exp(-HEAVY * dt)
	_off = (_off + _goes * dt).limit_length(0.42)
	_turns += (twist * 7.0 - _turn * pull * 1.6) * dt
	_turns *= exp(-HEAVY * 1.6 * dt)
	_turn = clampf(_turn + _turns * dt, -0.16, 0.16)
	_hang()
	_creaked -= dt
	if _creaked < 0.0 and _goes.length() > 0.10 and _off.dot(_goes) < 0.0:      # the ropes groan while it comes back
		_creaked = randf_range(0.7, 1.2)
		Sfx.play("creak", global_transform * (_beams[0].lerp(_beams[3], randf())), clampf(_goes.length() * 0.9, 0.1, 0.5), 0.8)


func _burn() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://fire/flame.gdshader")
	m.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 6
	for k in 6:
		var at: Vector3 = (marks.fire_l if k < 3 else marks.fire_r).origin
		var i := k % 3
		var z := (i - 1) * 0.17
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(0.56, 0.60 - 0.20 * absf(i - 1.0), 0.56)), at + Vector3(signf(at.x) * (0.17 - 0.05 * absf(i - 1.0)), -0.03, z)))
		mm.set_instance_custom_data(k, Color(0.85, fposmod(0.21 + 0.31 * i + 0.47 * floorf(k / 3.0), 1.0), 0.0, 0.0))
	_flames.name = "Flames"
	_flames.multimesh = mm
	_flames.material_override = m
	_flames.layers = 2
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flames.custom_aabb = AABB(marks.fire_l.origin - Vector3(0.4, 0.1, 0.7), Vector3(1.6, 1.0, 1.4))
	add_child(_flames)


func _process(dt: float) -> void:
	_look -= dt
	if _look < 0.0:
		_look = 0.25
		_is_near()
	if not is_visible_in_tree():
		return
	_swing(minf(dt, 0.05))
	var t := floorf(Time.get_ticks_msec() * 0.012) / 12.0     # as often as the flames: twelve times a second
	paint.set_shader_parameter("embers", 1.0 + 0.10 * sin(t * 5.3) + 0.07 * sin(t * 11.9 + 1.0))
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	_whose(to_local(eye.global_position))
	var fire: Vector3 = global_transform * (marks.fire_l if to_local(eye.global_position).x < 0.0 else marks.fire_r).origin
	if eye.global_position.distance_to(fire) < 11.0:
		Sfx.hold("two_fire", "oven_fire", fire, 0.5, 1.2)


## from further away one sees lit panes in its doors instead
func _is_near() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or Clearing.all_near:
		return
	visible = Village.sees_home(about, eye.global_position, visible)
	var v := get_parent() as Village
	if v and v._plugs.has("two"):
		v._plugs.two.visible = not visible


## Whoever is in one home sees nothing of the other: the wall between them is closed. From outside the nearer one is there in full, and the other one too as
## soon as one can look in through its door from less than 8 m away; from further off or from the side its plainer shape does
func _whose(eye: Vector3) -> void:
	if absf(eye.x) > 0.3 or _mine == 0:
		_mine = -1 if eye.x < 0.0 else 1
	var inside: bool = absf(eye.x) < room.inside[0] * 0.5 + 0.1 and absf(eye.z) < room.inside[1] * 0.5 + 0.1
	for part: String in ["Left", "Right"]:
		var own := (part == "Left") == (_mine < 0)
		var door: Vector3 = marks["door_0" if part == "Left" else "door_1"].origin
		var off := Vector2(eye.x - door.x, eye.z - door.z)
		var looks_in := off.y > 0.0 and absf(off.x) < off.y * 1.6 + 1.2 and off.length() < 8.0
		var skin := get_node("Skin_" + part) as MeshInstance3D
		skin.visible = own or (not inside and (looks_in or not Village.weak))
		var shape := _mesh(part, Village.weak or not (own or looks_in))
		if skin.mesh != shape:
			skin.mesh = shape
	boat.visible = (get_node("Skin_Right") as MeshInstance3D).visible
	get_node("Ropes").visible = boat.visible


func _stop() -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	for s: Array in room.solid:
		var c := CollisionShape3D.new()
		if s[0] == "box":
			c.shape = BoxShape3D.new()
			c.shape.size = _v(s[2]) * 2.0
			c.rotation.y = s[3]
		else:
			c.shape = CylinderShape3D.new()
			c.shape.radius = s[2]
			c.shape.height = s[3] * 2.0
		c.position = _v(s[1])
		b.add_child(c)
	add_child(b)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
