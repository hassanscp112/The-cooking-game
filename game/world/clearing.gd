class_name Clearing
extends Node3D
## The place: a cart that pulled off a forest road for the evening, a camp fire before it, two logs to sit on, and the way through the mist.
## Everything stands where tools/art/place/layout.json says; build.py there turns it into place.glb (shapes) and camp.json (numbers).

const LANTERNS := [Vector3(-0.78, 2.16, 0.63), Vector3(0.78, 2.16, -0.63)]
const SHOULDER := 0.30                                       # so near a cook gets to a trunk or a log
static var _camp := {}
static var _high := PackedByteArray()
static var FIRE := _v(camp().fire)                           # the ground in the middle of the camp fire
var water: Water                                             # the stream and its pool, see world/water.gd
var night := Night.new()                                     # all light, see look/night.gd
static var plain := "plain" in OS.get_cmdline_user_args()     # the grey version: shapes and distances only


# ------------------------------------------------------------ what others may ask

## seats (at, high, face: turn round Y, stand: where one gets up to), path_in (from the road to the fire), road, road_half ... as in camp.json
static func camp() -> Dictionary:
	if _camp.is_empty():
		_camp = (load("res://assets/place/camp.json") as JSON).data
		_high = Marshalls.base64_to_raw(_camp.ground.mm)
	return _camp


## what burns in the camp fire: x flames, y embers, both 0 to 1. The wood in it decides, see fire/fire.gd
static var fire := Vector2.ONE


## how strong the fire burns, 0 to 1. The soup takes its heat from here
static func fire_power() -> float:
	return clampf(maxf(fire.x, fire.y * 0.55), 0.3, 1.0)


## and how much light it gives
static func fire_glow() -> float:
	return 0.30 + 0.70 * fire.x


## how high the water stands at x and z, -INF where it is dry. The pool behind the cart is the same height all over
static func water_at(p: Vector2) -> float:
	var w: Dictionary = camp().water
	if Vector2((p.x - w.pool[0]) / w.pool[2], (p.y - w.pool[1]) / w.pool[3]).length() <= 1.0:
		return w.level
	var best := -INF
	var near: float = w.half
	for i in w.line.size() - 1:
		var a := Vector2(w.line[i][0], w.line[i][1])
		var b := Vector2(w.line[i + 1][0], w.line[i + 1][1])
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(on) < near:
			near = p.distance_to(on)
			best = lerpf(w.line[i][2], w.line[i + 1][2], a.distance_to(on) / maxf(a.distance_to(b), 0.001))
	return best


## how high the ground is, for feet: x and z. On the water it is just under the surface, so what falls in floats
static func high(p: Vector2) -> float:
	var g: Dictionary = camp().ground
	var u := clampf((p.x - g.x) / g.cell, 0.0, g.wide - 1.001)
	var w := clampf((p.y - g.z) / g.cell, 0.0, g.long - 1.001)
	var i := int(w) * int(g.wide) + int(u)
	var row := int(g.wide)
	var a := lerpf(_high.decode_s16(i * 2), _high.decode_s16(i * 2 + 2), fposmod(u, 1.0))
	var b := lerpf(_high.decode_s16((i + row) * 2), _high.decode_s16((i + row) * 2 + 2), fposmod(u, 1.0))
	return lerpf(a, b, fposmod(w, 1.0)) * 0.001


## the top of a log under these feet, if they are high enough to stand on it, or -INF
static func log_top(p: Vector2, feet: float) -> float:
	var best := -INF
	for b: Dictionary in camp().bars:
		var t := _along(b, p)
		var top := lerpf(b.a[1], b.b[1], t.x) + float(b.r)
		if t.y < b.r + 0.09 and feet > top - STEP:
			best = maxf(best, top)
	return best


## how far along a log this place is (0 to 1), and how far from its middle
static func _along(b: Dictionary, p: Vector2) -> Vector2:
	var from := Vector2(b.a[0], b.a[2])
	var way := Vector2(b.b[0], b.b[2]) - from
	var t := clampf((p - from).dot(way) / way.length_squared(), 0.0, 1.0)
	return Vector2(t, p.distance_to(from + way * t))


const STEP := 0.14                                           # so high a foot gets by itself


## keeps a pair of feet (x and z) out of trunks, logs and the fire, and in the camp or on the road. `feet`: how high they are, over a log they may pass
static func room_for(to: Vector2, feet := -INF) -> Vector2:
	var c := camp()
	var q := _in_bounds(to)
	for turn in 2:
		q = _off(q, Vector2(c.fire[0], c.fire[2]), c.ring + 0.12)
		for r: Array in c.circles:
			q = _off(q, Vector2(r[0], r[1]), r[2] + SHOULDER)
		for b: Dictionary in c.bars:
			if feet > lerpf(b.a[1], b.b[1], _along(b, q).x) + float(b.r) - STEP:
				continue
			var from := Vector2(b.a[0], b.a[2])
			var on := Geometry2D.get_closest_point_to_segment(q, from, Vector2(b.b[0], b.b[2]))
			q = _off(q, on, b.r + SHOULDER * 0.8)
	return q


static func _off(q: Vector2, from: Vector2, r: float) -> Vector2:
	var d := q - from
	var l := d.length()
	return q if l >= r else from + (d / l if l > 0.001 else Vector2.UP) * r


const WALK := 21.0                                           # how far one may follow the road before the mist sends one back
static var _yard := PackedVector2Array()
static var _ways := []


static func _in_bounds(p: Vector2) -> Vector2:
	if _yard.is_empty():
		for v: Array in camp().clearing:
			_yard.append(Vector2(v[0], v[1]))
		for w: String in ["road", "track"]:
			var line := PackedVector2Array()
			for v: Array in camp()[w]:
				if Vector2(v[0], v[1] - 6.0).length() < WALK:
					line.append(Vector2(v[0], v[1]))
			_ways.append([line, float(camp()[w + "_half"]) + (0.35 if w == "road" else 0.0)])
	if Geometry2D.is_point_in_polygon(p, _yard):
		return p
	var best := p
	var near := INF
	for w: Array in _ways:
		var line: PackedVector2Array = w[0]
		for i in line.size() - 1:
			var on := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var d := p.distance_to(on)
			if d <= w[1]:
				return p
			if d - w[1] < near:
				near = d - w[1]
				best = on + (p - on) / d * float(w[1])
	for i in _yard.size():
		var on := Geometry2D.get_closest_point_to_segment(p, _yard[i], _yard[(i + 1) % _yard.size()])
		if p.distance_to(on) < near:
			near = p.distance_to(on)
			best = on
	return best


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ------------------------------------------------------------ building it

func _ready() -> void:
	_light()
	_cart()
	_forest()
	_fire()
	_solid()
	if plain:
		StandIns.add(self, night)


func _light() -> void:
	night.lanterns = LANTERNS
	night.fire_at = FIRE
	add_child(night)


func _cart() -> void:
	var file := "res://assets/cart/cart.glb"
	var wood := Paint.mat("res://assets/cart/cart.png")
	for part in [["Cart", wood], ["Lanterns", Paint.mat(Cards.KIT_PAINT)], ["Lantern_Glow", Paint.mat(Cards.KIT_PAINT, 1.6, Color(1.0, 0.70, 0.34))]]:
		var m := Paint.part(file, part[0])
		m.material_override = part[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # its shade is painted on the ground
		add_child(m)


## what each shape wears: three photo tiles, see look/scan.gdshader
const EVENING_LIGHT := [2.2, 4.8]                            # what the sky gives the forest at Night's 0 and at its 1
const WEARS := {"Ground": ["earth", "leaves", "moss", "mud"], "Roots": ["bark", "moss", "moss"], "Tree": ["bark", "moss", "moss"], "Rocks": ["stone", "moss", "moss"],
	"Paving": ["stone", "mud", "moss"], "Water_Stones": ["stone", "mud", "moss"],
	"Fire_Stones": ["stone", "burned", "moss"], "Logs": ["bark", "burned", "moss"], "Seats": ["bark", "wood", "moss"], "Log_Ends": ["log_end", "burned", "moss"]}
const GREYS := {"earth": 0.24, "leaves": 0.21, "moss": 0.21, "mud": 0.40, "bark": 0.30, "stone": 0.36, "burned": 0.10, "log_end": 0.46, "wood": 0.38}


func _tile(what: String) -> Texture2D:
	if not plain:
		return load("res://assets/scans/%s.png" % what)
	var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(GREYS[what], GREYS[what], GREYS[what]))
	return ImageTexture.create_from_image(i)


func _wear(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/ground.gdshader") if kind == "Ground" else preload("res://look/scan.gdshader")
	var tiles: Array = WEARS[kind.get_slice("_", 0) if kind.begins_with("Tree") or kind.begins_with("Paving") else kind]
	for i in tiles.size():
		m.set_shader_parameter("tile_" + "abcd"[i], _tile("bark" if plain and tiles[0] == "bark" and tiles[i] == "moss" else tiles[i]))
	if kind == "Ground":
		var at: Array = camp().map
		m.set_shader_parameter("map", load("res://assets/place/map.png"))
		if not plain:
			m.set_shader_parameter("wet", load("res://assets/place/wet.png"))
			m.set_shader_parameter("mist", Night.dial(Night.AIR))
		m.set_shader_parameter("map_at", Vector4(at[0], at[1], at[2], at[2]))
	if kind.begins_with("Paving") or kind == "Water_Stones":
		m.set_shader_parameter("tint", Color(1.55, 1.50, 1.42))      # worn bare by wheels and feet: the palest thing on the ground, so the road shows from the cart
	night.lit(m)
	m.set_shader_parameter("evening", Night.dial(EVENING_LIGHT))
	return m


func _leafy(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/leaf.gdshader")
	m.set_shader_parameter("tile_a", load("res://assets/place/leaves.png"))
	m.set_shader_parameter("sway", {"Leaves": 0.045, "Fern": 0.02, "Bush": 0.02, "Litter": 0.0}[kind])
	night.lit(m)
	m.set_shader_parameter("evening", Night.dial(EVENING_LIGHT))
	return m


func _forest() -> void:
	var place: Node = (load("res://assets/place/place.glb") as PackedScene).instantiate()
	var many := {}
	for n: Node3D in place.get_children():
		var kind := String(n.name).get_slice("_AT_", 0)
		if n.name != kind:
			if not many.has(kind):
				many[kind] = []
			many[kind].append(n.transform)
	var bark := _wear("Tree")
	var green := {}
	for kind: String in ["Leaves", "Fern", "Bush", "Litter"]:
		green[kind] = _leafy(kind)
	for n: Node3D in place.get_children():
		var kind := String(n.name)
		if "_AT_" in kind:
			continue
		var mesh: Mesh = (n as MeshInstance3D).mesh
		var leafy: Material = green.get(kind.get_slice("_", 0))
		if plain and leafy:
			continue
		if many.has(kind):
			_many(mesh, leafy if leafy else bark, many[kind])
			continue
		if kind == "Water":
			water = Water.new()
			water.mesh = mesh
			water.dress(night, plain)
			_still(water)
			continue
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.material_override = leafy if leafy else _wear(kind)
		one.name = kind
		_still(one)
	place.free()


const SLICES := 7


## things that never move: the fire lights them in their own shader, its lamp is only for hands, food and guests
func _still(n: GeometryInstance3D) -> void:
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _many(mesh: Mesh, m: Material, at: Array) -> void:
	var parts := {}                                          # cut like a cake round the camp, so what is behind one's back is not drawn
	for t: Transform3D in at:
		var slice := int((atan2(t.origin.x, t.origin.z - 4.0) + PI) / TAU * SLICES) % SLICES
		if not parts.has(slice):
			parts[slice] = []
		parts[slice].append(t)
	for slice: int in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = parts[slice].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, parts[slice][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		_still(n)


func _fire() -> void:
	var bed := PlaneMesh.new()
	bed.size = Vector2(1.02, 1.02)
	var em := ShaderMaterial.new()
	em.shader = preload("res://look/ember.gdshader")
	em.set_shader_parameter("tile_a", load("res://assets/scans/ash.png"))
	var b := MeshInstance3D.new()
	b.mesh = bed
	b.material_override = em
	b.position = FIRE + Vector3(0, 0.035, 0)
	_still(b)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://look/flame.gdshader")
	fm.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	# cards: place, width, height. A pot hangs 0.56 m up: the middle stays low, the ones round it lick up its sides
	var tongues := []
	for t in [[0.0, 0.0, 0.84, 0.52], [0.20, 0.13, 0.62, 0.66], [-0.21, 0.10, 0.60, 0.60], [0.04, -0.23, 0.64, 0.62]]:
		tongues.append(Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), FIRE + Vector3(t[0], 0.05, t[1])))
	_many(q, fm, tongues)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.018, 0.018)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://look/spark.gdshader")
	sm.render_priority = 121
	var sparks := []
	for i in 14:
		sparks.append(Transform3D(Basis(), FIRE + Vector3(0, 0.45, 0)))
	_many(sq, sm, sparks)
	(get_child(-1) as GeometryInstance3D).custom_aabb = AABB(FIRE - Vector3(1.5, 0, 1.5), Vector3(3, 4, 3))
	# the second one is the mist round the whole camp: from the road it is a warm spot in a blue wood, but it never lies like a veil over the cooking
	for l in [[FIRE + Vector3(0, 0.55, 0), 4.6, 0.16], [FIRE + Vector3(0, 1.3, 0), 15.0, 0.30, Vector2(6, 14)]] + LANTERNS.map(func(x: Vector3) -> Array: return [x, 1.3, 0.22]):
		var g := MeshInstance3D.new()
		g.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://look/glow.gdshader")
		gm.set_shader_parameter("power", l[2])
		if l.size() > 3:
			gm.set_shader_parameter("far", l[3])
		gm.render_priority = 122
		g.material_override = gm
		g.scale = Vector3.ONE * l[1]
		g.position = l[0]
		_still(g)
	night.lit(em)


# ------------------------------------------------------------ solid things: what is put down or dropped stays on them

func _solid() -> void:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	var bodies: Array[StaticBody3D] = []
	for n: String in ["Solid_Cart", "Solid"]:                      # the counter on its own: food lying on it only has a few boxes to do with
		var b := StaticBody3D.new()
		b.name = n
		b.collision_layer = 1
		b.collision_mask = 0
		b.physics_material_override = pm
		bodies.append(b)
	var put := func(s: Shape3D, at: Transform3D, to: StaticBody3D = bodies[1]) -> void:
		var c := CollisionShape3D.new()
		c.shape = s
		c.transform = at
		to.add_child(c)
	var box := func(at: Vector3, size: Vector3, to: StaticBody3D = bodies[0]) -> void:
		var s := BoxShape3D.new()
		s.size = size
		s.margin = 0.004
		put.call(s, Transform3D(Basis(), at), to)
	box.call(Vector3(0, 0.94, 0), Vector3(3.44, 0.12, 1.476))
	box.call(Vector3(0, 0.6, 0), Vector3(3.0, 0.56, 1.0))
	for x in [-1.52, 1.52]:
		for z in [-0.63, 0.63]:
			box.call(Vector3(x, 1.7, z), Vector3(0.118, 1.4, 0.118))
	box.call(Vector3(0, -1.5, 6), Vector3(60, 1.0, 60), bodies[1])           # nothing falls out of the world
	# the ground itself, as far as anything can be thrown
	var skin := PackedVector3Array()
	var a := (get_node("Ground") as MeshInstance3D).mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		if (v[ix[i]] - FIRE).length() < 14.0:
			for k in 3:                                          # the tops of the paving stones and the water carry, not the earth under them
				var c := v[ix[i + k]]
				skin.append(Vector3(c.x, maxf(c.y, high(Vector2(c.x, c.z))), c.z))
	var earth := ConcavePolygonShape3D.new()
	earth.set_faces(skin)
	put.call(earth, Transform3D())
	for r: Array in camp().circles:
		if Vector2(r[0], r[1] - 4.0).length() > 14.0:
			continue
		var s := CylinderShape3D.new()
		s.radius = r[2]
		s.height = 6.0 if r[2] > 0.5 else 1.1
		put.call(s, Transform3D(Basis(), Vector3(r[0], high(Vector2(r[0], r[1])) + (2.6 if r[2] > 0.5 else 0.2), r[1])))
	for l: Dictionary in camp().bars:
		var from := _v(l.a)
		var to := _v(l.b)
		var s := CylinderShape3D.new()
		s.radius = l.r
		s.height = from.distance_to(to)
		put.call(s, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
	var ring := CylinderShape3D.new()
	ring.radius = float(camp().ring) - 0.05
	ring.height = 0.34
	put.call(ring, Transform3D(Basis(), FIRE))
	for b in bodies:
		add_child(b)
