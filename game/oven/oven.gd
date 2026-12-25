class_name Oven
extends Node3D
## The clay oven on its own two wheels. A small wood fire burns inside on the left; the dome stores its heat and shows it by its colour.

const MODEL := "res://oven/oven.glb"
const FLOOR := 1.02                  # the same numbers as in tools/art/oven.py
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
var peel: Peel
var body := StaticBody3D.new()       # so that one can point at it, and nothing falls through it
var _drops := {}                     # number of a thing -> [from, to, seconds, stays]: it comes down from the blade
var _turns := {}                     # number of a thing -> how it lies now, not told yet
var _tell := 0.0

const TELL := 0.1
const PEEL := 39850                  # its number


func _ready() -> void:
	transform = Places.at("oven")
	Stations.bring_post(kitchen)
	room.position.y = FLOOR
	add_child(room)
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	_clay.shader = preload("res://oven/clay.gdshader")
	_clay.set_shader_parameter("paint", preload("res://oven/clay.png"))
	if night:
		night.lit(_clay)
	_put("Dome", _clay)
	for part in [["Wagon", ["wood", "burned", "mud"], Color(1.0, 0.80, 0.62)], ["Wagon_Ends", ["log_end", "burned", "mud"], Color.WHITE], ["Logs", ["bark", "burned", "bark"], Color(0.8, 0.5, 0.35)]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for i in 3:
			m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % part[1][i]))
		m.set_shader_parameter("tint", part[2])
		if part[0] == "Logs":                                # lit by the oven's own fire
			m.set_shader_parameter("fire_at", to_global(room.position + Vector3(-0.1, 0.25, 0.25)))
			m.set_shader_parameter("fire_light", Vector3(1.0, 0.42, 0.14) * 3.0)
		else:
			if night:
				night.lit(m)
		_put(part[0], m)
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
	kitchen.blocks.append(Vector3(position.x, position.z, 0.85))
	_make_solid()
	if not kitchen.items.any(func(i: Item) -> bool: return i is Peel):
		# on the side of the flour table: its end on the ground, leaning on the edge of the wagon
		var foot := room.to_local(Vector3(0, Clearing.high(Vector2(position.x, position.z)), 0)).y
		var low := Vector3(-0.93, foot + 0.015, 0.50)
		var high := Vector3(-0.49, foot + 1.37, 0.46)
		var z := (low - high).normalized()
		var y := (Vector3(-0.9, 0.0, 0.45) - z * Vector3(-0.9, 0.0, 0.45).dot(z)).normalized()
		var b := Basis(y.cross(z), y, z)
		peel = kitchen.make("peel", kitchen.new_id() if kitchen.by_id.has(PEEL) else PEEL, room.global_transform * Transform3D(b, low - z * 0.39))
		peel.shelve(true)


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


func _make_solid() -> void:
	body.collision_layer = 1
	body.collision_mask = 0
	room.add_child(body)
	for part in ["Dome", "Wagon"]:
		var c := CollisionShape3D.new()
		var q := (room.get_node(part) as MeshInstance3D).mesh.create_trimesh_shape()
		q.backface_collision = true
		c.shape = q
		body.add_child(c)


## is this place in the oven, or in its mouth?
func inside(place: Vector3) -> bool:
	var p := room.to_local(place)
	return absf(p.x) < 0.44 and p.y > -0.05 and p.y < 0.36 and p.z > -0.48 and p.z < 0.70


## the nearest place on its floor where something so wide can lie: not in the fire, not in the wall
func spot(place: Vector3, r: float) -> Vector3:
	var p := room.to_local(place)
	p.x = clampf(p.x, minf(-0.09 + r, 0.12), maxf(0.40 - r, 0.12))
	p.z = clampf(p.z, -0.42 + r, 0.40 - r)
	return room.to_global(Vector3(p.x, 0.0, p.z))


## The nearest place in there for something so wide where nothing else lies, or null if the oven is full
func free_spot(place: Vector3, r: float) -> Variant:
	var first := spot(place, r)
	var there := lying()
	if there.is_empty():
		return first
	var others := there.map(func(it: Item) -> Array: return Peel.print_of(it, it.global_transform))
	for by in around():
		var at := spot(first + room.global_basis * by, r)
		var mine := [Vector2(at.x, at.z), Vector2(at.x, at.z), r]
		if others.all(func(o: Array) -> bool: return Peel.between(mine, o) > 0.0):
			return at
	return null


## steps away from a place, the shortest first
static func around() -> Array[Vector3]:
	if _around.is_empty():
		for i in range(-14, 15):
			for j in range(-14, 15):
				_around.append(Vector3(i, 0, j) * 0.03)
		_around.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length_squared() < b.length_squared())
	return _around


static var _around: Array[Vector3] = []


## what lies on its floor
func lying() -> Array[Item]:
	var out: Array[Item] = []
	for list: Array in [kitchen.of("dough"), kitchen.of("shaped_dough"), kitchen.of("loaf")]:
		for it: Item in list:
			if it.shelved and it.inside == null and it.carrier == null and inside(it.global_position):
				out.append(it)
	return out


# ---------------------------------------------------------------- the peel: who carries what, for everybody

## it lies on my blade from now on
func take_on(p: Peel, d: Item) -> void:
	d.set_boss(kitchen.me())
	d.shelved = false
	_drops.erase(d.id)
	p.piled = true
	p.fill([d] as Array[Item])
	if kitchen.linked():
		_say_on.rpc(p.id, d.id, d.seat)


## and off it: it comes to lie right there. `stays`: in the oven, where only the peel moves it
func let_off(p: Peel, d: Item, to: Transform3D, stays: bool) -> void:
	p.cargo.erase(d)
	d.inside = null
	p.piled = not p.cargo.is_empty()
	_lie(d, d.global_transform, to, stays)
	if kitchen.linked():
		_say_off.rpc(d.id, to, stays)


func _lie(d: Item, from: Transform3D, to: Transform3D, stays: bool) -> void:
	d.ride(null)
	d.shelve(true)
	d.global_transform = from
	d.reset_physics_interpolation()
	_drops[d.id] = [from, to, 0.0, stays]


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_on(p_id: int, id: int, seat: Transform3D) -> void:
	var p := kitchen.thing(p_id) as Peel
	var d := kitchen.thing(id)
	if p == null or not Peel.carries(d) or not seat.is_finite() or seat.origin.length() > 1.5:
		return
	_drops.erase(id)
	d.shelved = false
	d.set_boss(multiplayer.get_remote_sender_id())
	d.ride(p)
	d.seat = seat


@rpc("any_peer", "reliable", "call_remote", 5)
func _say_off(id: int, to: Transform3D, stays: bool) -> void:
	var d := kitchen.thing(id)
	if Peel.carries(d) and to.is_finite():
		_lie(d, d.global_transform, to.orthonormalized(), stays)


## the peel turns what lies in the oven, round this place
func turn(d: Item, by: float, round_: Vector3) -> void:
	var b := Basis(Vector3.UP, by)
	d.global_transform = Transform3D(b * d.global_basis, round_ + b * (d.global_position - round_))
	_turns[d.id] = d.global_transform


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_turn(id: int, to: Transform3D) -> void:
	var d := kitchen.thing(id)
	if Peel.carries(d) and to.is_finite() and d.shelved:
		_drops[id] = [d.global_transform, to.orthonormalized(), 0.0, true]


func _process(dt: float) -> void:
	_t += dt
	hot = move_toward(hot, burns, dt * haste * 0.004)
	var f := 0.88 + 0.08 * sin(_t * 7.0) + 0.06 * sin(_t * 17.0)
	_light.light_energy = (0.25 * hot + 0.75 * burns) * f * 0.75
	_clay.set_shader_parameter("hot", hot)
	_clay.set_shader_parameter("burns", burns)
	for i in _flames.size():
		_flames[i].visible = burns > 0.2 + 0.2 * i
	for id: int in _drops.keys():
		var d := kitchen.thing(id)
		var h: Array = _drops[id]
		if d == null or d.holders or d.inside or d.carrier:
			_drops.erase(id)
			continue
		h[2] += dt / 0.12
		d.global_transform = (h[0] as Transform3D).interpolate_with(h[1], minf(1.0, h[2])).orthonormalized()
		if h[2] >= 1.0:
			_drops.erase(id)
			d.shelve(h[3])
			d.quiet = 0.0
			d.reset_physics_interpolation()
			kitchen._still[id] = false
	_tell += dt
	if _tell > TELL:
		_tell = 0.0
		for id: int in _turns:
			if kitchen.linked():
				_say_turn.rpc(id, _turns[id])
		_turns.clear()


func tidy() -> void:
	if peel and peel.holders.is_empty():
		peel.lean()
