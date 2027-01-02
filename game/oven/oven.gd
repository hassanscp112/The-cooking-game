class_name Oven
extends Node3D
## The clay oven on its own two wheels. A small wood fire burns inside on the left, fire/hearth.gd; the dome stores its heat and shows it by its colour.
## The rake pulls embers out of it, through the gap before the mouth into the ash hole below. The door chokes the flames and keeps heat and steam in.

const MODEL := "res://oven/oven.glb"
const FLOOR := 1.02                  # the same numbers as in tools/art/oven.py
const BLAZE := Vector3(-0.24, 0.11, -0.02)
const SINGS := 22.0                    # seconds a loaf crackles once it is out
const LOOK := 0.34                           # how far one bends down to look in, for all that is done in there
const HEARTH := Vector3(-0.245, 0.0, -0.04)
const GAP := Vector3(0.0, 0.0, 0.58)             # the embers fall through here
const PIT := Vector3(0.0, -0.31, 0.50)           # and lie here
const PIT_HALF := Vector2(0.145, 0.115)
const LUMPS := 44
const SHUT := Vector3(0.0, 0.117, 0.553)         # the door's handle, when it stands in the mouth
const HEATS := 0.0042            # a second: from cold to hot in four minutes
const COOLS := 0.0036            # it stays hot for about three minutes when the flames have sunk
const KEEPS := 0.0009            # and much longer behind the door
const CHOKED := 0.10             # so much air the fire gets behind the door
const CLOSED := 0.10             # so much more heat there is on every side behind the door
const STAYS := 260.0             # seconds until only a third of the raked embers still glows
const AROUND := 24
const RINGS := 6

static var haste := 1.0

var kitchen: Kitchen
var hot := 0.8                       # what the clay has stored, 0 to 1
var burns := 1.0                     # how much burns in it now, flames above all
var hearth: Hearth
var door: OvenDoor
var ash := 0.6                      # how much lies in the ash hole, 0 to 1
var glow := 0.4                      # and how much that still glows
var room := Node3D.new()             # its zero is the middle of the floor inside
var _clay := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _lumps := MultiMeshInstance3D.new()
var _spots := PackedVector3Array()
var _riding: Array[Vector3] = []     # embers before the rake
var _fall: Array[Array] = []         # and those that fall into the ash hole: [from, seconds, how many of the heap]
var _look := 0.0
var _vapour_ := 0.0                  # steam in there, 0 to 1
var _white := Wisps.new()
var _blue := Wisps.new()
var _beat := 0.0
var _wet := 0.0
var _burnt := 0.0
var _t := 0.0
var peel: Peel
var roaster := Roaster.new()         # what cooks the meat in here
var body := StaticBody3D.new()       # so that one can point at it, and nothing falls through it
var _drops := {}                     # number of a thing -> [from, to, seconds, stays]: it comes down from the blade
var _turns := {}                     # number of a thing -> how it lies now, not told yet
var _tell := 0.0
var _loaves := {}                     # number of a loaf in here -> true
var _sings := {}                      # and of one that has just come out -> seconds: its crust cracks as it cools

const TELL := 0.1
const PEEL := 39850                  # its number
const DOOR := 39851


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
	for part in [["Wagon", ["wood", "burned", "mud"], Color(1.0, 0.80, 0.62)], ["Wagon_Ends", ["log_end", "burned", "mud"], Color.WHITE]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for i in 3:
			m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % part[1][i]))
		m.set_shader_parameter("tint", part[2])
		if night:
			night.lit(m)
		_put(part[0], m)
	hearth = Fire.light(kitchen, "oven", room, Transform3D(Basis(), HEARTH))
	hearth.housed = true
	hearth.mouth = Vector3(0.03, 0.13, 0.52) - HEARTH
	hearth.lick = Vector3(0.07, -0.02, 0.13)
	hearth.means = func(p: Vector3) -> bool: return not shut() and (inside(p) or before(p))
	_heap()
	_light.light_color = Color("ff8a3c")                      # on the bread in there, and out of the mouth on the peel, the hands, the cook's front
	_light.omni_range = 1.5
	_light.omni_attenuation = 1.2
	_light.light_cull_mask = 1
	_light.position = Vector3(0.06, 0.30, 0.34)
	room.add_child(_light)
	kitchen.blocks.append(Vector3(position.x, position.z, 0.85))
	roaster.oven = self
	roaster.name = "Roaster"
	add_child(roaster)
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
	if not kitchen.items.any(func(i: Item) -> bool: return i is OvenDoor):
		door = kitchen.make("oven_door", kitchen.new_id() if kitchen.by_id.has(DOOR) else DOOR, _leaning())
		door.shelve(true)
	add_child(_white)
	var sm: ShaderMaterial = _blue.material_override
	sm.shader = preload("res://pan/smoke.gdshader")
	sm.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_blue)


## the door on the ground, leaning on the wagon's leg
func _leaning() -> Transform3D:
	var p := room.to_global(Vector3(0.40, 0, 0.60))
	var foot := room.to_local(Vector3(0, Clearing.high(Vector2(p.x, p.z)), 0)).y + 0.004
	var b := Basis(Vector3.UP, 0.14) * Basis(Vector3.RIGHT, -0.20)
	return room.global_transform * Transform3D(b, Vector3(0.40, foot, 0.60) - b * Vector3(0, OvenDoor.LOW, OvenDoor.BACK))


func shut_place() -> Transform3D:
	return room.global_transform * Transform3D(Basis(), SHUT)


## does the door stand in the mouth?
func shut() -> bool:
	return is_instance_valid(door) and door.stands


func _put(part: String, m: Material) -> MeshInstance3D:
	var n := Paint.part(MODEL, part)
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	room.add_child(n)
	return n


## How hot it is at a place in the oven, for everything that browns (see cooking/heat.gd): the floor heats from below, the dome from
## above, and the fire from its side, much more when near; behind the door it hardly burns, so there all of the floor is alike. Outside the oven it is nothing
func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	var p := room.to_local(place)
	if p.y < -0.02 or p.y > 0.40 or p.z > 0.44 or Vector2(p.x / 0.47, p.z / 0.49).length() > 1.0:
		return 0.0
	var h := _even()
	var dome := h * 0.42 * Heat.seen(facing, Vector3.UP)
	var ground := h * 0.40 * Heat.seen(facing, Vector3.DOWN)
	var to := BLAZE - p
	var near := 0.030 / (0.030 + maxf(0.0, to.length_squared() - 0.02))
	var air := h * CLOSED if shut() else 0.0
	return clampf(dome + ground + air + (burns * 0.80 + hearth.embers * 0.20) * near * (0.35 if shut() else 0.82) * Heat.seen(facing, room.global_basis * to + Vector3.UP * 0.1), 0.0, 1.0)


## Behind the door the air stands still, hot all round and damp: a cool oven bakes better than open, a very hot one is gentler
func _even() -> float:
	return minf(hot * 1.25, 0.44 + 0.44 * hot) if shut() else hot


## who stands before it and looks into its mouth bends down to it (see input/flat_hands.gd), as low as when he works in there
func peeks(c: Cook, hit: Dictionary, already: bool) -> Dictionary:
	var p := room.to_local(hit.position)
	var me := room.to_local(Vector3(c.place.x, 0, c.place.y))
	var more := 0.08 if already else 0.0
	if shut() or me.z < 0.95 or me.z > 1.75 + more * 3.0 or absf(me.x) > 0.60 + more or absf(p.x) > 0.26 + more or p.y < -0.06 - more or p.y > 0.27 + more or p.z > 0.62 + more:
		return {}
	var pot := c.hands.any(func(h: Hand) -> bool: return h.held != null and not h.held is Peel and h.held.is_vessel())      # that needs room before the shelf
	return {at = room.to_global(Vector3(0, 0.10, 0.10)), near = clampf(me.z + 0.10, 1.25, 1.55) if pot else 1.25, low = LOOK}


## for whatever stands in there with a floor of its own: a pot, a pan. The dome cooks from above too, see pan/skillet.gd
func from_above(place: Vector3) -> float:
	return clampf(hot * 0.62 + burns * 0.10, 0.0, 1.0) if inside(place) and room.to_local(place).z < 0.46 else 0.0


func bakes(v: Item) -> bool:                                  # what lies in it gets its heat from all round, see Roaster
	return inside(v.global_position)


func heat_under(v: Item) -> float:
	var p := v.global_position
	return clampf(hot * 0.62 + (burns * 0.8 + hearth.embers * 0.2) * 0.12, 0.0, 1.0) if inside(p) and room.to_local(p).z < 0.46 else 0.0


## how full of steam it is, 0 to 1. With the door in the mouth it stays in there: a glossier, thinner crust, see dough/crusting.gd
func steam() -> float:
	return _vapour_


## how much of the fire's own light falls on what stands there
func glow_at(place: Vector3) -> float:
	var p := room.to_local(place)
	return minf(1.0, 0.75 * burns + 0.40 * hot) * smoothstep(0.62, 0.34, p.z) if absf(p.x) < 0.5 and p.z > -0.5 and p.y > -0.05 and p.y < 0.4 else 0.0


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


## Where a cook stands to reach in with the arm on this side: as far away as now, but with that shoulder before the mouth
func stands(c: Cook, side: float) -> Vector2:
	var p := room.to_local(Vector3(c.place.x, room.global_position.y, c.place.y))
	var to := room.to_global(Vector3(-0.20 * side, 0, maxf(p.z, 1.0)))
	return Vector2(to.x, to.z)


## its front counts too for whoever wants to put something in there
func before(place: Vector3) -> bool:
	var p := room.to_local(place)
	return absf(p.x) < 0.36 and p.y > -0.03 and p.y < 0.38 and p.z >= 0.45 and p.z < 0.74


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
	var others := there.map(func(it: Item) -> Array: return Roaster.print_of(it))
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
	for it in kitchen.items:                                 # and what is roasted here
		if it.shelved and it.inside == null and it.carrier == null and not it.afloat and (it is Food or it is Animal) and inside(it.global_position) and Roaster.takes(it):
			out.append(it)
	return out


## pots and pans in there
func standing() -> Array[Item]:
	var out: Array[Item] = []
	for it in kitchen.items:
		if it.holders.is_empty() and it.is_vessel() and inside(it.global_position):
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


## out of a hand: it comes to lie right there on the floor of the oven
func lay(d: Item, to: Transform3D) -> void:
	_lie(d, d.global_transform, to, true)
	if kitchen.linked():
		_say_off.rpc(d.id, to, true)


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
	if (Peel.carries(d) or Roaster.takes(d)) and to.is_finite():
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
	hearth.air = CHOKED if shut() else 1.0
	burns = hearth.flame
	var goal := clampf(hearth.flame * 0.80 + hearth.embers * 0.30, 0.0, 1.0)
	hot = move_toward(hot, goal, dt * haste * (HEATS if goal > hot else KEEPS if shut() else COOLS))
	glow = maxf(0.0, glow - glow / STAYS * dt)
	ash = maxf(0.4, ash - 0.0009 * dt)
	_look -= dt
	if _look <= 0.0 or _riding or _fall:
		_look = 0.15
		_show_embers(dt)
	_beat += dt
	if _beat > 0.4:
		_count_steam(_beat)
		_beat = 0.0
	_puffs(dt)
	_sounds(dt)
	var f := 0.88 + 0.08 * sin(_t * 7.0) + 0.06 * sin(_t * 17.0)
	_light.light_energy = (0.25 * hot + 0.75 * burns) * f * 0.75
	_clay.set_shader_parameter("hot", hot)
	_clay.set_shader_parameter("burns", burns)
	_clay.set_shader_parameter("ashes", glow)
	_light.visible = not shut()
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
	_word += dt
	if _word > 3.0 and kitchen.host():
		_word = 0.0
		if kitchen.linked() and not multiplayer.get_peers().is_empty():
			_so_it_is.rpc(PackedFloat32Array([hot, ash, glow, _vapour_, door.rests() if is_instance_valid(door) else 0]))


var _word := 0.0
var _odd := 0


## the host's word every few seconds, for whoever missed something: the heat, what lies in the ash hole, and where the door is
@rpc("authority", "unreliable")
func _so_it_is(w: PackedFloat32Array) -> void:
	if w.size() != 5 or Array(w).any(func(x: float) -> bool: return not is_finite(x)):
		return
	hot = clampf(w[0], 0.0, 1.0)
	ash = clampf(w[1], 0.0, 1.0)
	glow = clampf(w[2], 0.0, 1.0)
	_vapour_ = clampf(w[3], 0.0, 1.0)
	var mine_ := door.rests() if is_instance_valid(door) else 0
	_odd = _odd + 1 if w[4] > 0 and mine_ > 0 and int(w[4]) != mine_ else 0      # twice in a row: it is not just on its way
	if _odd > 1:
		_odd = 0
		door.put(shut_place() if int(w[4]) == 2 else door.home)


# ---------------------------------------------------------------- the rake: the same motion as at the camp fire, see input/jobs/ember_rake.gd

func rakes(p: Vector3) -> bool:
	return not shut() and (inside(p) or before(p))


## from behind the embers to the gap, 0 to 1
func way(s: float) -> Vector3:
	var a := Vector3(-0.215, 0.012, -0.17)
	var b := Vector3(-0.06, 0.012, 0.26)
	return room.to_global(a.lerp(b, s / 0.62) if s < 0.62 else b.lerp(GAP + Vector3(0, 0.012, 0.01), (s - 0.62) / 0.38))


## embers that come with the rake. `at`: the middle of its blade, `across`: along that
func ride(at: Vector3, across: Vector3, much: float) -> void:
	_riding.clear()
	var back := across.cross(Vector3.UP)
	for i in int(18 * much):
		var p := at + across * (fposmod(i * 0.618, 1.0) - 0.5) * 0.13 + Vector3.UP * (0.012 + 0.026 * fposmod(i * 0.37, 1.0)) + back * (0.012 + 0.075 * fposmod(i * 0.83, 1.0))
		if room.to_local(p).z < GAP.z + 0.03:
			_riding.append(p)
	_look = 0.0


func can_pull() -> bool:
	return hearth.embers > Hearth.LOW * 0.5


## one pull has arrived at the gap
func pull(much: float) -> void:
	if kitchen.linked():
		_hear_pull.rpc(much)
	_hear_pull(much)


@rpc("any_peer", "reliable", "call_remote", 5)
func _hear_pull(much: float) -> void:
	much = clampf(much, 0.0, Fire.PULL)
	var got := minf(much, hearth.embers)
	hearth.embers = maxf(Hearth.LOW * 0.4, hearth.embers - much * 0.9)
	ash = minf(1.0, ash + got * 0.5)
	glow = minf(1.0, glow + got * 1.3)
	for i in 9:
		_fall.append([Vector3((fposmod(i * 0.618, 1.0) - 0.5) * 0.15, -0.01, GAP.z + (fposmod(i * 0.37, 1.0) - 0.5) * 0.03), -0.03 * i, LUMPS - 1 - i])
	Sfx.play("ember", room.to_global(PIT), 0.7)


func _heap() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Hearth._lump()
	mm.instance_count = LUMPS
	_lumps.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://fire/coal.gdshader")
	_lumps.material_override = m
	_lumps.layers = 2
	_lumps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lumps.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lumps.custom_aabb = AABB(Vector3(-0.5, -0.4, -0.5), Vector3(1.0, 0.6, 1.2))
	room.add_child(_lumps)
	var g := RandomNumberGenerator.new()
	g.seed = 8
	for i in LUMPS:
		var f := sqrt((i + 0.5) / LUMPS)
		var a := i * 2.39996
		_spots.append(PIT + Vector3(cos(a) * PIT_HALF.x * f + g.randf_range(-0.01, 0.01), 0.014 + 0.060 * (1.0 - f * f), sin(a) * PIT_HALF.y * f + g.randf_range(-0.01, 0.01)))


## what lies in the ash hole, what the rake brings, and what is just falling. The last ones of the heap do that
func _show_embers(dt: float) -> void:
	var mm := _lumps.multimesh
	var n := int(LUMPS * ash)
	var away := {}
	for h in _fall.duplicate():
		h[1] += dt
		var y: float = h[0].y - 4.9 * maxf(h[1], 0.0) ** 2
		if y < PIT.y + 0.03:
			_fall.erase(h)
		else:
			away[h[2]] = Vector3(h[0].x, y, h[0].z)
	for i in _riding.size():
		away[LUMPS - 1 - i] = room.to_local(_riding[i])
	for i in LUMPS:
		var s := 0.046 * (0.65 + 0.5 * fposmod(i * 0.618, 1.0))
		var p := _spots[i]
		var f := sqrt((i + 0.5) / LUMPS)
		var h := clampf(1.5 * glow + 0.10 - 0.45 * f, 0.0, 1.0)
		if away.has(i):
			p = away[i]
			h = 0.9
			s = 0.026 + 0.014 * fposmod(i * 0.618, 1.0)
		elif i >= n:
			s = 0.0001
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.3 * sin(i * 1.9), i * 2.4, 0.3 * cos(i * 2.9))).scaled(Vector3.ONE * s), p))
		mm.set_instance_custom_data(i, Color(h, fposmod(i * 0.381, 1.0), 0, 0))


# ---------------------------------------------------------------- steam and smoke: what one smells and sees when the door is shut

func _count_steam(dt: float) -> void:
	_wet = 0.0
	_burnt = 0.0
	var pizzas := kitchen.get_node_or_null("Pizzas") as Pizzas
	var here := lying()
	for id: int in _loaves.keys():
		var l := kitchen.thing(id)
		if l == null or not inside(l.global_position):
			_loaves.erase(id)
			if l:
				_sings[id] = SINGS
	for it in here:
		if it is Loaf and it.baking.heart > Crusting.DONE:
			_loaves[it.id] = true
			_sings.erase(it.id)
		var c: Crusting = it.baking if it is ShapedDough or it is Loaf else null
		if c:
			var sum := c.sum_up()
			var damp := 0.3 * clampf(1.2 - c.heart, 0.0, 1.0)       # out of its middle, and more from its skin
			for x in c.wet:
				damp += x / c.wet.size() * 0.8
			_wet += damp * clampf(c.hot * 1.5, 0.0, 1.0)
			_burnt = maxf(_burnt, smoothstep(0.02, 0.25, sum.y))
		elif it is Dough and pizzas and pizzas.all.has(it.id):
			_wet += 0.35 * clampf(hot * 1.5, 0.0, 1.0)
	_wet += roaster.steams
	_burnt = maxf(_burnt, roaster.burnt)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		for v: Variant in soups._vessels:
			if is_instance_valid(v) and v.holders.is_empty() and inside(v.global_position):
				_wet += soups.boils(v) * 0.8
	_wet = minf(_wet, 1.5)
	if shut():
		_vapour_ = move_toward(_vapour_, minf(1.0, _wet * 1.4), dt * (0.10 if _wet * 1.4 > _vapour_ else 0.015))
	else:
		_vapour_ = move_toward(_vapour_, minf(0.15, _wet * 0.2), dt * 0.4)


## The fire under the dome, dull behind the door, and the loaves that have just come out: the crust shrinks faster than the crumb and cracks
func _sounds(dt: float) -> void:
	if burns > 0.04:
		Sfx.hold("oven fire", "oven_fire", hearth.global_position, clampf(0.08 + burns * 0.55, 0.0, 0.6) * (0.3 if shut() else 1.0))
	for id: int in _sings.keys():
		var it := kitchen.thing(id)
		_sings[id] -= dt
		if it == null or _sings[id] <= 0.0:
			_sings.erase(id)
		elif randf() < dt * (1.2 + 0.45 * _sings[id]):
			Sfx.play("crust_tick", it.global_position, randf_range(0.10, 0.22) * (1.0 + 0.05 * _sings[id]), randf_range(0.8, 1.35))


func _puffs(dt: float) -> void:
	var white := []
	var blue := []
	var top := room.to_global(Vector3(0, 0.70, 0.47))
	if _wet > 0.05:
		white.append([top, 0.10, minf(1.0, _wet) * 0.7, 6])
	if shut() and _vapour_ > 0.08:                              # round the edge of the door
		white.append([room.to_global(Vector3(-0.10, 0.23, 0.56)), 0.05, _vapour_ * 0.7, 3])
		white.append([room.to_global(Vector3(0.12, 0.21, 0.56)), 0.05, _vapour_ * 0.6, 3])
	if _burnt > 0.03:
		blue.append([top, 0.11, _burnt, 8])
		if shut():
			blue.append([room.to_global(Vector3(0.0, 0.25, 0.57)), 0.07, _burnt, 5])
	var smoulders := clampf((0.55 - burns) * 1.6, 0.0, 0.5) * clampf(hearth.wood.size() * 0.4, 0.0, 1.0) if shut() else 0.0
	if smoulders > 0.05:                                        # wood without air
		blue.append([top + Vector3(0.02, 0, 0), 0.10, smoulders, 5])
	_white.frame(white, dt)
	_blue.frame(blue, dt)


## water on the hot floor or on the embers: a cloud, and the oven is full of steam
func takes_pour(_from: Item, at: Vector3, ml: float, _hue: Color) -> bool:
	if not inside(at) or room.to_local(at).y > 0.03 or room.to_local(at).z > 0.50:
		return false
	_vapour_ = minf(1.0, _vapour_ + ml / 45.0 * clampf(hot * 1.4, 0.0, 1.0))
	hot = maxf(0.0, hot - ml * 0.00012)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and hot > 0.2:
		soups.puff(at, 0.12, clampf(ml / 20.0, 0.2, 1.0), 0.8)
	Sfx.hold("oven water", "hiss", at, clampf(0.1 + ml * 0.02, 0.0, 0.5) * hot)
	return true


# ---------------------------------------------------------------- the door

## pointed at the mouth the door goes into it, anywhere else on the oven back to its place
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it != door or hit.is_empty() or hit.collider != body and not inside(hit.position):
		return null
	return shut_place() if inside(hit.position) or before(hit.position) else _leaning()


func pack() -> Dictionary:
	return {hot = hot, ash = ash, glow = glow, steam = _vapour_, lying = lying().map(func(it: Item) -> int: return it.id)}


func unpack(w: Dictionary) -> void:
	hot = clampf(w.get("hot", 0.8), 0.0, 1.0)
	ash = clampf(w.get("ash", 0.3), 0.0, 1.0)
	glow = clampf(w.get("glow", 0.2), 0.0, 1.0)
	for id: Variant in w.get("lying", []):                       # without this the peel wouldn't know them, and they could be pushed about
		var it := kitchen.thing(id) if id is int else null
		if (Peel.carries(it) or Roaster.takes(it)) and it.holders.is_empty():
			it.shelve(true)
	_vapour_ = clampf(w.get("steam", 0.0), 0.0, 1.0)


func tidy() -> void:
	for it in lying():
		if it is Food and Roaster.takes(it):
			kitchen.vanish(it)
	hot = 0.8
	ash = 0.6
	glow = 0.4
	_vapour_ = 0.0
	if is_instance_valid(door) and door.holders.is_empty():
		door.lean()
	if peel and peel.holders.is_empty():
		peel.lean()
