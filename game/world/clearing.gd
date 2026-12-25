class_name Clearing
extends Node3D
## The place: a cart that pulled off a forest road for the evening, a camp fire before it, two logs to sit on, and the way through the mist.
## Everything stands where tools/art/place/layout.json says; build.py there turns it into place.glb (shapes) and camp.json (numbers).

const LANTERNS := [Vector3(-0.78, 2.16, 0.63), Vector3(0.78, 2.16, -0.63)]
const SHOULDER := 0.30                                       # so near a cook gets to a trunk or a log
static var _camp := {}
static var _high: Array[PackedByteArray] = []                # tables: fine heights, fine water, coarse heights, coarse water
static var _near := {}                                       # squares of the land: the solid things in each
static var _may := PackedByteArray()                         # how far feet are from where they must not go
static var FIRE := _v(camp().fire)                           # the ground in the middle of the camp fire
var water: Water                                             # the stream and its pool, see world/water.gd
var night := Night.new()                                     # all light, see look/night.gd
static var plain := "plain" in OS.get_cmdline_user_args()     # the grey version: shapes and distances only


# ------------------------------------------------------------ what others may ask

## seats (at, high, face: turn round Y, stand: where one gets up to), path_in (from the road to the fire), road, road_half ... as in camp.json
static func camp() -> Dictionary:
	if _camp.is_empty():
		_camp = (load("res://assets/place/camp.json") as JSON).data
		for t: Dictionary in [_camp.ground, _camp.ground_wide]:
			_high.append(Marshalls.base64_to_raw(t.mm))
			_high.append(Marshalls.base64_to_raw(t.wet))
		_may = Marshalls.base64_to_raw(_camp.walk.d)
		_sort_solids()
	return _camp


## what burns in the camp fire: x flames, y embers, both 0 to 1. The wood in it decides, see fire/fire.gd
static var fire := Vector2.ONE


## how strong the fire burns, 0 to 1. The soup takes its heat from here
static func fire_power() -> float:
	return clampf(maxf(fire.x, fire.y * 0.55), 0.3, 1.0)


## and how much light it gives
static func fire_glow() -> float:
	return 0.30 + 0.70 * fire.x


## how high the water stands at x and z, -INF where it is dry. The pool behind the cart and the pond are each the same height all over
static func water_at(p: Vector2) -> float:
	var c := camp()
	var w: Dictionary = c.water
	if Vector2((p.x - w.pool[0]) / w.pool[2], (p.y - w.pool[1]) / w.pool[3]).length() <= 1.0:
		return w.level
	if _look(p, true) < 0.01:
		return -INF
	if p.x < -16.0 and p.distance_to(Vector2(c.pond.middle[0], c.pond.middle[1])) < 19.0:
		return c.pond.level
	var best := -INF
	var near: float = w.half + 0.3
	for i in w.line.size() - 1:
		var a := Vector2(w.line[i][0], w.line[i][1])
		if absf(a.x - p.x) > 2.0 or absf(a.y - p.y) > 2.0:
			continue
		var b := Vector2(w.line[i + 1][0], w.line[i + 1][1])
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(on) < near:
			near = p.distance_to(on)
			best = lerpf(w.line[i][2], w.line[i + 1][2], a.distance_to(on) / maxf(a.distance_to(b), 0.001))
	return best


## how high things lie: x and z. On the water it is just under the surface, so what falls in floats
static func high(p: Vector2) -> float:
	return _look(p, false)


## how high feet stand: the same, but in the stream and at the pond's shore they go to the bottom
static func bed(p: Vector2) -> float:
	return _look(p, false) - _look(p, true)


## out of the fine table round the camp, or the coarse one of the whole land
static func _look(p: Vector2, wet: bool) -> float:
	var t: Dictionary = camp().ground
	var from := 0
	if p.x < t.x + 0.5 or p.y < t.z + 0.5 or p.x > t.x + t.cell * t.wide - 0.8 or p.y > t.z + t.cell * t.long - 0.8:
		t = camp().ground_wide
		from = 2
	var u := clampf((p.x - t.x) / t.cell, 0.0, t.wide - 1.001)
	var w := clampf((p.y - t.z) / t.cell, 0.0, t.long - 1.001)
	var row := int(t.wide)
	var i := int(w) * row + int(u)
	var b: PackedByteArray = _high[from + int(wet)]
	var fu := fposmod(u, 1.0)
	if wet:
		return lerpf(lerpf(b[i], b[i + 1], fu), lerpf(b[i + row], b[i + row + 1], fu), fposmod(w, 1.0)) * 0.01
	return lerpf(lerpf(b.decode_s16(i * 2), b.decode_s16(i * 2 + 2), fu), lerpf(b.decode_s16((i + row) * 2), b.decode_s16((i + row) * 2 + 2), fu), fposmod(w, 1.0)) * 0.001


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


## keeps a pair of feet (x and z) out of trunks, logs, deep water and the fire, and off the rocks. `feet`: how high they are, over a log they may pass
static func room_for(to: Vector2, feet := -INF) -> Vector2:
	var c := camp()
	var q := _in_bounds(to)
	for turn in 2:
		q = _off(q, Vector2(c.fire[0], c.fire[2]), c.ring + 0.12)
		q = _off(q, Vector2(c.embers[0], c.embers[2]), 0.30)
		var near: Array = _near.get(Vector2i((q / HASH).floor()), [])
		for r: Variant in near:
			if r is Vector3:
				q = _off(q, Vector2(r.x, r.y), r.z + SHOULDER)
				continue
			var b: Dictionary = r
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


const HASH := 3.0                                            # the land in squares: only the trunks of the one you stand in are asked


static func _sort_solids() -> void:
	for r: Array in _camp.circles:
		_file(Vector3(r[0], r[1], r[2]), Rect2(r[0], r[1], 0, 0).grow(r[2] + SHOULDER + 0.1))
	for b: Dictionary in _camp.bars:
		_file(b, Rect2(b.a[0], b.a[2], 0, 0).expand(Vector2(b.b[0], b.b[2])).grow(b.r + SHOULDER + 0.1))


static func _file(what: Variant, box: Rect2) -> void:
	for x in range(floori(box.position.x / HASH), floori(box.end.x / HASH) + 1):
		for y in range(floori(box.position.y / HASH), floori(box.end.y / HASH) + 1):
			if not _near.has(Vector2i(x, y)):
				_near[Vector2i(x, y)] = []
			_near[Vector2i(x, y)].append(what)


## metres to the next place where no one may walk (rock, bank, deep water, a gate), minus if it is one
static func room_at(p: Vector2) -> float:
	var t: Dictionary = camp().walk
	var u := clampf((p.x - t.x) / t.cell, 0.0, t.wide - 1.001)
	var w := clampf((p.y - t.z) / t.cell, 0.0, t.long - 1.001)
	var row := int(t.wide)
	var i := int(w) * row + int(u)
	var fu := fposmod(u, 1.0)
	return lerpf(lerpf(_may.decode_s8(i), _may.decode_s8(i + 1), fu), lerpf(_may.decode_s8(i + row), _may.decode_s8(i + row + 1), fu), fposmod(w, 1.0)) * float(t.unit)


static func _in_bounds(p: Vector2) -> Vector2:
	var q := p
	for turn in 6:
		var d := room_at(q)
		if d >= 0.0:
			break
		var e := 0.2
		var up := Vector2(room_at(q + Vector2(e, 0)) - room_at(q - Vector2(e, 0)), room_at(q + Vector2(0, e)) - room_at(q - Vector2(0, e)))
		q += (up.normalized() if up.length() > 0.001 else (Vector2(0, 2) - q).normalized()) * (0.004 - d)
	return q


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
		_seen_from(m, 0.0, MIST + 2.0)
		add_child(m)
		if part[0] == "Lantern_Glow":
			night.burns(part[1], "glow", 1.6, 0)


## what each shape wears: three photo tiles, see look/scan.gdshader
const WEARS := {"Ground": ["earth", "leaves", "moss", "mud", "path"], "Pale": ["pale", "moss", "moss"], "Stones": ["stone", "moss", "moss"], "Lamp": ["iron", "burned", "moss"], "Roots": ["bark", "moss", "moss"], "Tree": ["bark", "moss", "moss"], "Rocks": ["stone", "moss", "moss"],
	"Paving": ["stone", "mud", "moss"], "Water_Stones": ["stone", "mud", "moss"],
	"Cliff": ["stone", "moss", "moss"], "Jetty": ["wood", "bark", "moss"], "Gate": ["bark", "moss", "moss"], "Windfall": ["bark", "moss", "moss"], "Windfall_Ends": ["log_end", "burned", "moss"],
	"Fire_Stones": ["stone", "burned", "moss"], "Fire_Stones_Embers": ["stone", "burned", "moss"], "Fire_Wood": ["bark", "burned", "moss"], "Fire_Wood_Ends": ["log_end", "burned", "moss"], "Logs": ["bark", "burned", "moss"], "Seats": ["bark", "wood", "moss"], "Log_Ends": ["log_end", "burned", "moss"]}
const GREYS := {"path": 0.27, "pale": 0.42, "iron": 0.2, "earth": 0.24, "leaves": 0.21, "moss": 0.21, "mud": 0.40, "bark": 0.30, "stone": 0.36, "burned": 0.10, "log_end": 0.46, "wood": 0.38}


func _tile(what: String) -> Texture2D:
	if not plain:
		return load("res://assets/scans/%s.png" % what)
	var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(GREYS[what], GREYS[what], GREYS[what]))
	return ImageTexture.create_from_image(i)


func _wear(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/ground.gdshader") if kind.begins_with("Ground") else preload("res://look/scan.gdshader")
	var tiles: Array = WEARS[kind if WEARS.has(kind) else kind.get_slice("_", 0)]
	for i in tiles.size():
		m.set_shader_parameter("tile_" + "abcde"[i], _tile("bark" if plain and tiles[0] == "bark" and tiles[i] == "moss" else tiles[i]))
	if kind.begins_with("Ground"):
		var wide := kind == "Ground_Wide"
		var at: Array = camp().map_wide if wide else camp().map
		m.set_shader_parameter("map", load("res://assets/place/map_wide.png" if wide else "res://assets/place/map.png"))
		if not plain and not wide:
			m.set_shader_parameter("wet", load("res://assets/place/wet.png"))
		m.set_shader_parameter("map_at", Vector4(at[0], at[1], at[2], at[2]))
	if kind.begins_with("Paving") or kind == "Water_Stones":
		m.set_shader_parameter("tint", Color(1.55, 1.50, 1.42))      # worn bare by wheels and feet: the palest thing on the ground, so the road shows from the cart
	night.lit(m)
	return m


func _leafy(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/leaf.gdshader")
	m.set_shader_parameter("tile_a", load("res://assets/place/%s.png" % ("reeds" if kind == "Reeds" else "leaves")))
	m.set_shader_parameter("sway", {"Leaves": 0.045, "Green": 0.02, "Reeds": 0.05, "Litter": 0.0}[kind])
	night.lit(m)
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
	var pale := _wear("Pale")
	var green := {}
	for kind: String in ["Leaves", "Green", "Litter", "Reeds"]:
		green[kind] = _leafy(kind)
	var low := {}                                            # ferns and bushes by square of the land, each square becomes one thing to draw
	var earth := [_wear("Ground"), _wear("Ground_Wide")]
	var worn := {}                                           # one material for all pieces of a kind
	var shapes := {}
	for n: Node3D in place.get_children():
		var kind := String(n.name)
		if "_AT_" in kind:
			continue
		var mesh: Mesh = (n as MeshInstance3D).mesh
		var first := kind.get_slice("_", 0)
		if first == "Lamp":
			shapes[kind] = mesh
			continue
		var leafy: Material = green["Green"] if many.has(kind) else green.get(first)
		if first == "Tree" or first == "Leaves":
			shapes[kind] = mesh
			continue
		if plain and leafy:
			continue
		if many.has(kind):
			for t: Transform3D in many[kind]:
				var key := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
				if not low.has(key):
					low[key] = SurfaceTool.new()
					low[key].begin(Mesh.PRIMITIVE_TRIANGLES)
				(low[key] as SurfaceTool).append_from(mesh, 0, t)
			continue
		if kind == "Water" or kind == "Pond":
			if water == null:
				water = Water.new()
				water.dress(night, plain)
				_still(water)
			if kind == "Water":
				water.mesh = mesh
				continue
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.name = kind
		if kind == "Pond":
			one.material_override = water.pond
			if not plain:
				for m: MeshInstance3D in water.mist(night, mesh):
					_still(m)
		elif leafy:
			one.material_override = leafy
		elif first == "Ground":
			one.add_to_group("ground")
			var box := mesh.get_aabb()
			var at: Array = camp().map
			one.material_override = earth[0 if Rect2(at[0], at[1], at[2], at[2]).encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(-0.8)) else 1]
		else:
			var k := kind if WEARS.has(kind) else "Pale" if kind.begins_with("Roots_Pale") else first
			if not worn.has(k):
				worn[k] = _wear(k)
			one.material_override = worn[k]
		_still(one)
		if kind.count("_") >= 2 or first == "Paving":            # a piece of the land, named by its square
			_seen_from(one, 0.0, {"Roots": 27.0, "Stones": 27.0, "Litter": 27.0}.get(first, MIST + 12.0))
		elif first != "Ground" and kind != "Pond":               # the camp: gone in the mist too, once one stands at a gate
			_seen_from(one, 0.0, MIST + mesh.get_aabb().size.length() * 0.3)
		if first == "Gate":
			_gate(one)
		if kind == "Jetty":
			var dry := MeshInstance3D.new()
			dry.mesh = Mirror.above(mesh, camp().pond.level)
			dry.material_override = one.material_override
			_still(dry)
			dry.layers = Mirror.LAYER
		elif _by_the_pond(kind, mesh):
			Mirror.shows(one)
	for key: Vector2i in low:
		var one := MeshInstance3D.new()
		one.mesh = (low[key] as SurfaceTool).commit()
		one.material_override = green["Green"]
		_still(one)
		_seen_from(one, 0.0, 29.0)
	place.free()
	_trees(shapes, bark, pale, green["Leaves"])
	_trees_in_the_pond(shapes, bark, green["Leaves"])
	for g: Dictionary in camp().gates:
		for l: Array in g.lamps:
			_lamp(shapes, _v(l), g.lamps.find(l))


var gates := {}                                              # "West" and "East": where the road leaves the land, see world/gate.gd


func _gate(n: MeshInstance3D) -> void:
	var parts := String(n.name).split("_")
	if not gates.has(parts[1]):
		gates[parts[1]] = Gate.new()
		gates[parts[1]].name = "Way_" + parts[1]                    # the posts are called Gate_ already
		add_child(gates[parts[1]])
	if parts.size() > 2:
		var g: Dictionary = camp().gates.filter(func(d: Dictionary) -> bool: return d.name == parts[1])[0]
		remove_child(n)
		(gates[parts[1]] as Gate).hang(n, _v(g.hinges["LR".find(parts[2])]), _v(g.at), _v(g.out))


func _lamp(shapes: Dictionary, at: Vector3, which: int) -> void:
	for part: String in ["Lamp", "Lamp_Glow"]:
		var n := MeshInstance3D.new()
		n.mesh = shapes[part]
		n.position = at
		if part == "Lamp":
			n.material_override = _wear("Lamp")
		else:
			var m := ShaderMaterial.new()
			m.shader = preload("res://look/lamp.gdshader")
			n.material_override = m
			night.burns(m, "glow", 1.0, which)
			night.lit(m)
		_still(n)
		_seen_from(n, 0.0, MIST)
	var gm := _halo(at + Vector3(0, -0.26, 0), 2.2, 0.20)
	gm.set_shader_parameter("gone", 32.0)
	night.burns(gm, "power", 0.20, which)
	_seen_from(get_child(-1), 0.0, 33.0)


const MIST := 40.0                                           # on the clearest day the air has closed here (`far` in look/hours.gd): what is further away is not drawn
const CELL := 12.0                                           # the forest in squares of so many metres
const NEAR := 15.0                                           # up to here a square of trees shows them fine, up to MIDDLE plainer, then as few faces as the mist lets pass
const MIDDLE := 26.0
static var all_near := false                                 # everything there at once and in its finest shape: for baking shadows


## `n` is only drawn while its middle is between so many metres from the eye
static func _seen_from(n: GeometryInstance3D, from: float, to: float) -> void:
	if all_near:
		return
	n.visibility_range_begin = from
	n.visibility_range_end = to
	if to >= MIST:
		n.set_meta("past", to - MIST)
		n.add_to_group("in_the_mist")


## what the mist of this hour has swallowed is not drawn: on a grey morning the forest ends sooner than at noon
var _far := MIST


func _process(_dt: float) -> void:
	if water:
		water.clear_up(float(night.now.get("mist", 0.0)))
	var far := minf(ceilf(float(night.now.get("far", MIST))), MIST)
	if far == _far:
		return
	_far = far
	for n: GeometryInstance3D in get_tree().get_nodes_in_group("in_the_mist"):
		n.visibility_range_end = far + float(n.get_meta("past"))


static func _stands(t: Array) -> Transform3D:
	var lean: float = t[7] if t.size() > 7 else 0.0
	return Transform3D(Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * float(t[5])), Vector3(t[1], t[2] - 0.5 * sin(lean), t[3]))


## trees: [shape, x, y, z, turn, size, 1 if it is one of the camp's own, which stay fine for as long as one can see them from there, how far it leans]
func _trees(shapes: Dictionary, bark: Material, pale: Material, leaves: Material) -> void:
	var cells := {}
	for t: Array in camp().trees:
		var at := _stands(t)
		var key := [floori(t[1] / CELL), floori(t[3] / CELL), int(t[0]), int(t[6])]
		if not cells.has(key):
			cells[key] = []
		cells[key].append(at)
	for key: Array in cells:
		var steps := [["Near", 0.0, NEAR], ["Mid", NEAR, MIDDLE], ["Far", MIDDLE, MIST + 9.0]]
		if key[2] == 3:
			steps = [["Oak", 0.0, MIST + 9.0]]
		elif key[3] == 1:
			steps = [["Near", 0.0, 23.0], ["Mid", 23.0, 31.0], ["Far", 31.0, MIST + 9.0]]
		for s: Array in steps.slice(0, 1) if all_near else steps:
			var name_: String = s[0] if key[2] == 3 else "%s_%d" % [s[0], key[2]]
			_crowd(shapes["Tree_" + name_], pale if key[3] == 2 else bark, cells[key], s[1], s[2])
			if not plain:
				_crowd(shapes["Leaves_" + name_], leaves, cells[key], s[1], s[2])


## which pieces of the land one can see upside down in the pond
func _by_the_pond(kind: String, mesh: Mesh) -> bool:
	if not kind.get_slice("_", 0) in ["Ground", "Cliff", "Reeds"]:
		return false
	var box := mesh.get_aabb()
	var land := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.5)
	return (camp().pond.outline as Array).any(func(p: Array) -> bool: return land.has_point(Vector2(p[0], p[1])))


## the trees one sees in the pond: those on its shore once more, in their plainest shape and only for the mirror
func _trees_in_the_pond(shapes: Dictionary, bark: Material, leaves: Material) -> void:
	var rim: Array = camp().pond.outline
	var parts := {}
	for t: Array in camp().trees:
		if not rim.any(func(p: Array) -> bool: return Vector2(t[1] - p[0], t[3] - p[1]).length() < 12.0):
			continue
		var key := [clampi(int(t[0]), 0, 2), floori(t[1] / 24.0), floori(t[3] / 24.0)]
		if not parts.has(key):
			parts[key] = []
		parts[key].append(_stands(t))
	for key: Array in parts:
		for part: String in ["Tree_Far_", "Leaves_Far_"]:
			if plain and part[0] == "L":
				continue
			_crowd(shapes[part + str(key[0])], bark if part[0] == "T" else leaves, parts[key], 0.0, 0.0)
			get_child(-1).layers = Mirror.LAYER


## things that never move: the fire lights them in their own shader, its lamp is only for hands, food and guests
func _still(n: GeometryInstance3D) -> void:
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## the same thing many times, in squares, so what is behind one's back or in the mist is not drawn
func _many(mesh: Mesh, m: Material, at: Array, far := 0.0) -> void:
	var parts := {}
	for t: Transform3D in at:
		var key := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
		if not parts.has(key):
			parts[key] = []
		parts[key].append(t)
	for key: Vector2i in parts:
		_crowd(mesh, m, parts[key], 0.0, far)


func _crowd(mesh: Mesh, m: Material, at: Array, from: float, to: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	_still(n)
	if to > 0.0:
		_seen_from(n, from, to)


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
	b.name = "Fire_Bed"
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
	get_child(-1).name = "Fire_Tongues"
	var sq := QuadMesh.new()
	sq.size = Vector2(0.018, 0.018)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://look/spark.gdshader")
	sm.render_priority = 121
	var sparks := []
	for i in 14:
		sparks.append(Transform3D(Basis(), FIRE + Vector3(0, 0.45, 0)))
	_many(sq, sm, sparks)
	get_child(-1).name = "Fire_Sparks"
	(get_child(-1) as GeometryInstance3D).custom_aabb = AABB(FIRE - Vector3(1.5, 0, 1.5), Vector3(3, 4, 3))
	# the second one is the mist round the whole camp: from the road it is a warm spot in a blue wood, but it never lies like a veil over the cooking
	for l in [[FIRE + Vector3(0, 0.55, 0), 4.6, 0.16], [FIRE + Vector3(0, 1.3, 0), 15.0, 0.30, Vector2(6, 14)]] + LANTERNS.map(func(x: Vector3) -> Array: return [x, 1.3, 0.22]):
		var gm := _halo(l[0], l[1], l[2])
		if l.size() > 3:
			gm.set_shader_parameter("far", l[3])
		night.burns(gm, "power", l[2], LANTERNS.find(l[0]))
	night.lit(em)


## light in the damp air round a flame
func _halo(at: Vector3, wide: float, power: float) -> ShaderMaterial:
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	g.mesh = q
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://look/glow.gdshader")
	gm.set_shader_parameter("power", power)
	gm.render_priority = 122
	g.material_override = gm
	g.scale = Vector3.ONE * wide
	g.position = at
	_still(g)
	return gm


# ------------------------------------------------------------ solid things: what is put down or dropped stays on them

func _solid() -> void:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	var bodies: Array[StaticBody3D] = []
	for n: String in ["Solid_Cart", "Solid", "Solid_Forest"]:      # the counter on its own: food lying on it only has a few boxes to do with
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
	box.call(Vector3(-8, -3.0, 2), Vector3(110, 1.0, 90), bodies[1])         # nothing falls out of the world
	# the ground itself, wherever one can walk and a little further
	var skin := PackedVector3Array()
	for g: MeshInstance3D in get_tree().get_nodes_in_group("ground"):
		var a := g.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var mid := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
			if room_at(Vector2(mid.x, mid.z)) > -2.6:
				for k in 3:                                  # the tops of the paving stones and the water carry, not the earth under them
					var c := v[ix[i + k]]
					skin.append(Vector3(c.x, maxf(c.y, high(Vector2(c.x, c.z))), c.z))
	var earth := ConcavePolygonShape3D.new()
	earth.set_faces(skin)
	put.call(earth, Transform3D())
	for r: Array in camp().circles:
		var s := CylinderShape3D.new()
		s.radius = r[2]
		s.height = 6.0 if r[2] > 0.5 else 1.1
		put.call(s, Transform3D(Basis(), Vector3(r[0], high(Vector2(r[0], r[1])) + (2.6 if r[2] > 0.5 else 0.2), r[1])), bodies[1] if Vector2(r[0], r[1] - 4.0).length() < 14.0 else bodies[2])
	for l: Dictionary in camp().bars:
		var from := _v(l.a)
		var to := _v(l.b)
		var s := CylinderShape3D.new()
		s.radius = l.r
		s.height = from.distance_to(to)
		put.call(s, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
	var j: Dictionary = camp().jetty
	var foot := Vector2(j.from[0], j.from[1])
	var tip := Vector2(j.to[0], j.to[1])
	var deck := BoxShape3D.new()
	deck.size = Vector3(foot.distance_to(tip), 0.10, j.width)
	put.call(deck, Transform3D(Basis(Vector3.UP, -(tip - foot).angle()), Vector3((foot.x + tip.x) / 2, j.top - 0.05, (foot.y + tip.y) / 2)), bodies[2])
	var ring := CylinderShape3D.new()
	ring.radius = float(camp().ring) - 0.05
	ring.height = 0.34
	put.call(ring, Transform3D(Basis(), FIRE))
	for b in bodies:
		add_child(b)
