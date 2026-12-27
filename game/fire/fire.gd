class_name Fire
extends Acts
## All wood fires of the kitchen, the patch of raked embers beside the camp fire, and the rake.
##
## For other parts:
##   Fire.light(kitchen, "oven", node, place)    a small fire that belongs to `node` and moves with it; gives back its Hearth. A fifth value 1.5: broad enough for a big pot
##   Fire.patch                                  how much the raked patch glows, 0..1
##   heat_under(vessel), heat_at(place, facing)  what the patch gives to what stands on it

const RAKE := 39501
static var PATCH := Vector3(Places.EMBERS.get_center().x, 0.0, Places.EMBERS.get_center().y)      # the middle of the raked embers, x and z
const HALF := Vector2(0.25, 0.18)
const PULL := 0.34                           # so much one pull of the rake brings
const STAYS := 420.0                         # seconds until only a third of the patch still glows
const LEAST := 0.30
const COALS := 60

var hearths: Array[Hearth] = []
var camp: Hearth
static var patch := 0.75
var _bed := ShaderMaterial.new()
var _lumps := MultiMeshInstance3D.new()
var _spots := PackedVector3Array()
var _sliding: Array[Dictionary] = []         # embers on their way with the rake
var _tell := 0.0
var _look := 0.0
var _shown := 0.75
var _loose := 0.0


static func light(in_kitchen: Kitchen, title: String, on: Node3D, at := Transform3D(), wide := 1.0) -> Hearth:
	var f := in_kitchen.get_node("Fire") as Fire
	var h := Hearth.new()
	h.title = title
	h.small = true
	h.wide = wide
	h.number = f.hearths.size()
	h.name = "Hearth_" + title
	h.transform = at
	f.hearths.append(h)
	on.add_child(h)
	return h


func _ready() -> void:
	Acts.bring_sounds("res://wood/sound/")
	patch = 0.75
	camp = Hearth.new()
	camp.name = "Hearth_camp"
	camp.position = Clearing.FIRE
	hearths.append(camp)
	add_child(camp)
	_old_fire_out()
	_ash()
	_embers()
	kitchen.blocks.append(Vector3(PATCH.x, PATCH.z, 0.30))
	var body := StaticBody3D.new()                            # things may stand on it
	body.name = "Patch"
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF.x * 2.0, 0.10, HALF.y * 2.0)
	c.shape = box
	c.position = _ground(PATCH) + Vector3.UP * (0.045 - 0.05)
	body.add_child(c)
	add_child(body)
	kitchen.make("rake", RAKE, _rake_rest())


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z)


## it leans on a stone of the ring, the handle towards the cooks
func _rake_rest() -> Transform3D:
	var from := _ground(PATCH + Vector3(0.32, 0, 0.20)) + Vector3.UP * 0.022
	var to := _ground(PATCH + Vector3(0.95, 0, 0.70)) + Vector3.UP * 0.016
	var z := (to - from).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.BACK, PI * 0.5), from)


## what the camp drew for a fire that never changed, and for a stack that nobody could take from
func _old_fire_out() -> void:
	await get_tree().process_frame
	var land: Clearing = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			land = n
	if land == null:
		return
	for c in land.get_children():
		if c is GeometryInstance3D and (String(c.name).begins_with("Fire_") and not String(c.name).begins_with("Fire_Stones") or not String(c.name).begins_with("Camp_") and c.material_override is ShaderMaterial and c.material_override.shader.resource_path.get_file() in ["flame.gdshader", "spark.gdshader", "ember.gdshader"]):
			c.queue_free()
	var pile := Woods.spot("stack")
	var gone: Array[Vector3] = [Vector3(pile[0], pile[1], 0.60)]
	if not land.has_node("Fire_Wood"):                         # as long as its wood is part of a bigger shape
		gone.append(Vector3(Clearing.FIRE.x, Clearing.FIRE.z, 0.66))
	for what in ["Logs", "Log_Ends"]:
		if land.has_node(what):
			land.get_node(what).mesh = _without(land.get_node(what).mesh, gone)
	for s: CollisionShape3D in land.find_children("*", "CollisionShape3D", true, false):
		if s.shape is CylinderShape3D and s.shape.radius < 0.25 and Vector2(s.global_position.x - gone[0].x, s.global_position.z - gone[0].y).length() < gone[0].z:
			s.queue_free()                                     # the hand would only ever touch that


## the shape without what lies in these rounds (x, z, radius)
static func _without(m: Mesh, gone: Array[Vector3]) -> Mesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		var p := v[ix[i]]
		var stays := true
		for g in gone:
			stays = stays and Vector2(p.x - g.x, p.z - g.y).length() > g.z
		if stays:
			out.append_array([ix[i], ix[i + 1], ix[i + 2]])
	a[Mesh.ARRAY_INDEX] = out
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	for h in hearths:
		if is_instance_valid(h):
			h.burn(dt)
	patch = maxf(LEAST, patch - (patch - LEAST * 0.6) / STAYS * dt)
	if camp.cold:
		patch = 0.0
	Clearing.fire = Vector2(camp.flame, camp.embers)
	_slide(dt)
	_look -= dt
	if _look <= 0.0:
		_look = 0.1
		_shown = lerpf(_shown, patch, 0.2)
		_bed.set_shader_parameter("power", Vector2(camp.embers, _shown))
		_bed.set_shader_parameter("shine", Vector3.ONE * lerpf(0.7, 1.0, camp.flame))
		_set_lumps()
	if not kitchen.host():
		return
	_loose += dt
	if _loose > 0.5:                                          # wood somebody threw or kicked in
		_loose = 0.0
		for w in (kitchen.get_node("Woods") as Woods).pieces():
			if Woods.loose(w) and Vector2(w.global_position.x - Clearing.FIRE.x, w.global_position.z - Clearing.FIRE.z).length() < 0.5 and w.global_position.y < 0.7 and camp.takes(w.shape):
				act("swallow", [0, w.id])
	_tell += dt
	if _tell > 5.0:
		_tell = 0.0
		if kitchen.linked() and not multiplayer.get_peers().is_empty():
			_so_it_is.rpc(hearths.map(func(h: Variant) -> PackedFloat32Array: return h.pack() if is_instance_valid(h) else PackedFloat32Array()), patch)


@rpc("authority", "unreliable")
func _so_it_is(all: Array, p: float) -> void:
	patch = p
	for i in mini(all.size(), hearths.size()):
		if is_instance_valid(hearths[i]) and all[i].size() > 1:
			hearths[i].put_right(all[i])


# ---------------------------------------------------------------- wood goes in

## the fire this pointer means, or null. A fire is big: the stones round it and the air over it count too
func meant(p: Vector3) -> Hearth:
	for h in hearths:
		if not is_instance_valid(h) or not h.is_visible_in_tree():
			continue
		if h.means.is_valid():
			if h.means.call(p):
				return h
			continue
		var d := h.global_transform.affine_inverse() * p
		if Vector2(d.x, d.z).length() < ((0.24 + 0.08 * float(h.well > 0.0)) * h.wide if h.small else 0.80) and d.y > -0.1 and d.y < (maxf(0.30, h.well) if h.small else 0.80):
			return h
	return null


func _may_feed(_who: int, n: int, id: int) -> bool:
	var a := kitchen.thing(id) as Armful
	return n >= 0 and n < hearths.size() and is_instance_valid(hearths[n]) and a != null and not a.parts.is_empty() and hearths[n].takes(a.parts[-1])


func _do_feed(_who: int, n: int, id: int) -> void:
	if not _may_feed(_who, n, id):
		return
	var w := kitchen.get_node("Woods") as Woods
	var a := kitchen.thing(id) as Armful
	var from := a.drawn() * a.place(a.parts.size() - 1)
	var t := w.pop(a)
	w._throw(t.mesh(t.middle()), from, hearths[n], t)


func _may_swallow(_who: int, n: int, id: int) -> bool:
	return n >= 0 and n < hearths.size() and kitchen.thing(id) is WoodPiece and hearths[n].takes((kitchen.thing(id) as WoodPiece).shape)


func _do_swallow(_who: int, n: int, id: int) -> void:
	if not _may_swallow(_who, n, id):
		return
	var p := kitchen.thing(id) as WoodPiece
	(kitchen.get_node("Woods") as Woods)._throw(p.shape.mesh(p.mid), p.global_transform, hearths[n], p.shape)
	kitchen.remove_item(id)


## a traveler puts a stick on it. For the travelers' thread: only the host calls it
func gift(from: Vector3) -> void:
	act("gift", [from, randi() % 1000])


func _may_gift(who: int, _from: Vector3, _n: int) -> bool:
	return who == 1


func _do_gift(_who: int, from: Vector3, n: int) -> void:
	var t := Timber.whole(n, 0.026, 0.42, true)
	if camp.takes(t):
		(kitchen.get_node("Woods") as Woods)._throw(t.mesh(t.middle()), Transform3D(Basis(Vector3.RIGHT, 1.2), from), camp, t)


# ---------------------------------------------------------------- the raked patch

## from the fire to the patch, 0 to 1
func way(s: float) -> Vector3:
	var a := Vector3(Clearing.FIRE.x, 0, Clearing.FIRE.z).lerp(PATCH, lerpf(0.16, 1.0, s))
	return _ground(a) + Vector3.UP * lerpf(0.055, 0.03, s)


# the rake asks every part of the kitchen that has these: rakes(place), way(0..1), can_pull(), ride(), pull(). The oven has them too

func rakes(p: Vector3) -> bool:
	return Vector2(p.x - PATCH.x, p.z - PATCH.z).length() < 0.42 or meant(p) == camp


func can_pull() -> bool:
	return true


func pull(much: float) -> void:
	act("pull", [much])


## one pull has arrived
func _may_pull(_who: int, _much: float) -> bool:
	return camp.embers > Hearth.LOW + 0.02 or patch < 0.5


func _do_pull(_who: int, much: float) -> void:
	much = clampf(much, 0.0, PULL)
	camp.embers = maxf(Hearth.LOW, camp.embers - much * 0.45)
	patch = minf(1.0, patch + much)
	Sfx.play("ember", _ground(PATCH), 0.7)


## how hot it is on the patch, 0..1: its middle is the hottest, its rim gentle
func on_patch(p: Vector3) -> float:
	var d := Vector2((p.x - PATCH.x) / HALF.x, (p.z - PATCH.z) / HALF.y).length()
	return patch * lerpf(1.0, 0.3, smoothstep(0.25, 1.0, d)) if d < 1.25 else 0.0


func heat_under(v: Item) -> float:
	var p := v.global_position
	return on_patch(p) if p.y < _ground(PATCH).y + 0.22 else 0.0


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	var sum := 0.0
	var y := place.y - _ground(PATCH).y
	if y > -0.05 and y < 0.6:
		sum = on_patch(place) * (1.0 - smoothstep(0.10, 0.55, y)) * (1.0 if facing == Vector3.ZERO else clampf(-facing.normalized().y * 0.8 + 0.25, 0.04, 1.0))
	for h in hearths:
		if is_instance_valid(h) and h.small and not h.housed:
			sum += h.heat_at(place, facing)
	return sum


# ---------------------------------------------------------------- ash and embers

## one skin of ash for the fire, the gap and the patch
func _ash() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var disc := func(mid: Vector3, r: Vector2, high: float, which: float, tile: Vector2, cold := 0.0) -> void:
		var rings := [0.0, 0.35, 0.7, 1.0]
		for k in 3:
			for i in 20:
				var q := [[k, i], [k + 1, i], [k, i + 1], [k, i + 1], [k + 1, i], [k + 1, i + 1]]
				for e: Array in q:
					var a: float = TAU * e[1] / 20.0
					var f: float = rings[e[0]]
					var p := _ground(mid + Vector3(cos(a) * r.x, 0, sin(a) * r.y) * f)
					st.set_uv(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.5 * f * tile)
					st.set_uv2(Vector2(which, lerpf(cold, 1.0, f)))
					st.set_normal(Vector3.UP)
					st.add_vertex(p + Vector3.UP * (0.006 + high * (1.0 - f * f)))
	disc.call(Vector3(Clearing.FIRE.x, 0, Clearing.FIRE.z), Vector2(0.52, 0.52), 0.045, 0.0, Vector2.ONE)
	disc.call(PATCH, HALF * 1.18, 0.030, 1.0, Vector2(0.55, 0.42))
	disc.call(way(0.48), Vector2(0.20, 0.17), 0.014, 0.6, Vector2(0.4, 0.4), 0.62)        # what falls off the rake on the way
	disc.call(way(0.70), Vector2(0.19, 0.17), 0.010, 0.6, Vector2(0.4, 0.4), 0.68)
	_bed.shader = preload("res://fire/bed.gdshader")
	_bed.set_shader_parameter("tile_a", load("res://assets/scans/ash.png"))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _bed
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _embers() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Hearth._lump()
	mm.instance_count = COALS
	_lumps.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://fire/coal.gdshader")
	_lumps.material_override = m
	_lumps.layers = 2
	_lumps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lumps.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_lumps)
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in COALS:
		var f := sqrt((i + 0.5) / COALS)
		var a := i * 2.39996
		var p := _ground(PATCH + Vector3(cos(a) * HALF.x, 0, sin(a) * HALF.y) * f * 0.92 + Vector3(g.randf_range(-0.01, 0.01), 0, g.randf_range(-0.01, 0.01)))
		_spots.append(p + Vector3.UP * (0.014 + 0.024 * (1.0 - f * f)))


## the last ones of the patch are those that come with the rake
func ride(at: Vector3, across: Vector3, much: float) -> void:
	_sliding.clear()
	for i in int(14 * much):
		var x := (fposmod(i * 0.618, 1.0) - 0.5) * 0.15
		_sliding.append({p = at + across * x + Vector3.UP * (0.012 + 0.020 * fposmod(i * 0.37, 1.0)) + across.cross(Vector3.UP) * 0.03 * fposmod(i * 0.83, 1.0), i = i})
	_look = 0.0


func _slide(_dt: float) -> void:
	pass


func _set_lumps() -> void:
	var mm := _lumps.multimesh
	var n := int((COALS - _sliding.size()) * lerpf(0.35, 1.0, _shown))
	for i in COALS:
		var s := 0.052 * (0.65 + 0.5 * fposmod(i * 0.618, 1.0))
		var p := _spots[i]
		var f := sqrt((i + 0.5) / COALS)
		var hot := clampf(0.30 + 0.80 * _shown - 0.60 * f, 0.0, 1.0)
		var k := COALS - 1 - i
		if k < _sliding.size():
			p = _sliding[k].p
			hot = 0.85
		elif i >= n:
			s = 0.0001
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.3 * sin(i * 1.9), i * 2.4, 0.3 * cos(i * 2.9))).scaled(Vector3.ONE * s), p))
		mm.set_instance_custom_data(i, Color(hot, fposmod(i * 0.381, 1.0), 0, 0))


# ---------------------------------------------------------------- starting over, late friends

func tidy() -> void:
	act("fresh", [])


func _may_fresh(who: int) -> bool:
	return who == 1


func _do_fresh(_who: int) -> void:
	patch = 0.75
	for h in hearths:
		if is_instance_valid(h) and not h.cold:              # tidying up lights nothing that nobody has lit
			h.start()


func pack() -> Dictionary:
	var out := {}
	for h in hearths:
		if is_instance_valid(h):
			out[h.title] = h.pack_wood()
	return {fires = out, patch = patch}


func unpack(w: Dictionary) -> void:
	patch = w.patch
	for h in hearths:
		if is_instance_valid(h) and w.fires.has(h.title):
			h.unpack_wood(w.fires[h.title])
