class_name Shops
extends Node3D
## The insides of the village's three shops. `Shops.make("grocery")` gives everything of one shop from the inner wall face inwards, under one node
## called Inside_grocery, in the frame of the house: zero on the floor in the middle, +z out of the front door, +x right for somebody in the street.
## What it holds comes from tools/shops (shape and light in <name>.glb, places in <name>.json). Places others need are Marker3D, see README.md.

const NAMES := ["grocery", "butcher", "gear"]
const DIR := "res://shops/%s.%s"
const STATIONS := "res://stations/stations"
## The stations hang from the beams as they are in the game: [model file, paint, [[mesh, place, degrees round x, y, z] ...]], all from the middle of
## their lower edge. `ties`: where the ropes are tied, none for those that stand on a swinging board
const HANG := {
	tea = {of = [["res://tea/art/tea.glb", "res://tea/art/tea.png", [["Trough", Vector3(-0.17, 0, 0), Vector3.ZERO], ["Coals", Vector3(-0.17, 0, 0), Vector3.ZERO], ["Kettle", Vector3(-0.17, 0.066, 0), Vector3(0, 20, 0)],
		["Tray", Vector3(0.22, 0, 0.02), Vector3.ZERO], ["Quri", Vector3(0.20, 0.014, -0.05), Vector3(0, -35, 0)], ["Quri_Lid", Vector3(0.20, 0.014, -0.05), Vector3(0, -35, 0)],
		["Tea_Tin", Vector3(0.15, 0.014, 0.10), Vector3.ZERO], ["Sugar_Bowl", Vector3(0.28, 0.014, 0.09), Vector3.ZERO]]]]},
	pan = {of = [["res://pan/pan.glb", "res://pan/pan.png", [["Fire_Bowl", Vector3(-0.10, 0, 0), Vector3.ZERO], ["Pan", Vector3(-0.10, 0.062, 0), Vector3(0, 62, 0)], ["Turner", Vector3(0.24, 0.004, -0.13), Vector3(0, 74, 0)],
		["Butter_Pot", Vector3(0.30, 0, 0.13), Vector3.ZERO]]]]},
	manqal = {of = [["res://kebab/manqal.glb", "res://kebab/manqal.png", [["Manqal", Vector3(0.11, 0.727, 0), Vector3.ZERO], ["Manqal_Under", Vector3(0.11, 0.727, 0), Vector3.ZERO]]]],
		ties = [Vector3(-0.80, 0.80, 0.20), Vector3(-0.80, 0.80, -0.20), Vector3(0.80, 0.80, 0.20), Vector3(0.80, 0.80, -0.20)]},
	mortar = {of = [[STATIONS + ".glb", STATIONS + ".png", [["Stump", Vector3(0, 0.07, 0), Vector3.ZERO]]], ["res://mortar/art/mortar.glb", "res://mortar/art/mortar.png", [["Mortar", Vector3(-0.12, 0.92, 0.02), Vector3.ZERO], ["Pestle", Vector3(-0.12, 0.99, 0.0), Vector3(-62, 40, 0)],
		["Mixing_Bowl", Vector3(0.24, 0.92, 0.06), Vector3.ZERO]]]], ties = [Vector3(-0.50, 0.80, 0.28), Vector3(-0.42, 0.80, -0.30), Vector3(0.48, 0.80, 0.26), Vector3(0.44, 0.80, -0.28)]},
	flour_table = {of = [[STATIONS + ".glb", STATIONS + ".png", [["Trough", Vector3(-0.13, 0.07, 0), Vector3.ZERO]]]],
		ties = [Vector3(-0.80, 0.70, 0.24), Vector3(-0.80, 0.70, -0.24), Vector3(0.56, 0.70, 0.24), Vector3(0.56, 0.70, -0.24)]},
}
const FAR := 13.0                                            # metres from the middle of the room: from there on the plainer room does, if there is one
const MOST := 2200                                           # triangles of one station that hangs there: nobody sees it closer than from the floor
const LANDING := 0.15                                        # how high a landing of straw is

## somebody has walked into something that hangs: what it is called in the room's list, where, and how hard (0 to 1)
signal brushed(what: String, at: Vector3, force: float)

static var _kept := {}
var kind := ""
var about := {}                                              # the json: marks, solid, heaps, lamps
var paint: ShaderMaterial                                    # `lamps`, `embers`, `open`, `plain`
var marks := {}                                              # name -> Marker3D
var plank: Node3D                                            # the turning part of the balance

## The colour of lamps and embers where a room's own is not the shader's: among copper and brown boards a yellower lamp, else pots and walls are one orange
const GLOW := {"gear": [Vector3(13.0, 10.6, 7.8), Vector3(3.2, 1.5, 0.66)]}


static func make(what: String, plain := false) -> Shops:
	var s := Shops.new()
	s.kind = what
	s.name = "Inside_" + what
	s._build(plain)
	return s


## gives the room and the brook their daylight, their haze and their hour. Whoever hangs a shop into the world calls it once
func lit(night: Night) -> void:
	night.lit(paint)
	if _water:
		night.lit(_water)


static func _model(what: String, part: String) -> Mesh:
	var k := what + "/" + part
	if not _kept.has(k):
		var n: Node = (load(DIR % [what, "glb"]) as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			_kept[what + "/" + c.name] = c.mesh
		n.free()
	return _kept.get(k)


func _build(plain: bool) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string(DIR % [kind, "json"]))
	if kind in BEFORE:                                         # what stands before the house is for sale too
		var more: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BEFORE[kind]))
		_first = more.first
		_inside = about.stock.size()
		for k: String in ["stock", "tops", "marks"]:
			about[k].merge(more[k])
	paint = ShaderMaterial.new()
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	paint.set_shader_parameter("plain", 1.0 if plain else 0.0)
	paint.set_shader_parameter("gleam", 1.0)
	if kind in GLOW:
		paint.set_shader_parameter("lamp_light", GLOW[kind][0])
		paint.set_shader_parameter("ember_light", GLOW[kind][1])
	paint.set_shader_parameter("blades", 2.2 if kind == "butcher" else 0.0)
	_skin(self, _model(kind, kind + "_Weak") if Village.weak and _model(kind, kind + "_Weak") else _model(kind, kind), "Room")
	if not Village.weak:
		LooseStraw.of(self, _model(kind, "Loose"), paint)       # stalks lie about where the stations stand
	var far := _model(kind, "Far")                             # a room as full as the barn is a plainer one for whoever still stands in the street
	if far:
		var near: MeshInstance3D = get_node("Room")
		near.visibility_range_end = FAR
		_skin(self, far, "Far")
		var plainer: MeshInstance3D = get_node("Far")
		plainer.visibility_range_begin = FAR
	for k: String in about.marks:
		var m := Marker3D.new()
		m.name = k
		m.position = _v(about.marks[k][0])
		m.rotation.y = deg_to_rad(about.marks[k][1])
		marks[k] = m
	plank = marks.plank
	if kind == "butcher":
		_brook(plain)
	if kind == "gear":
		_hang(plain)
		for id: String in HANG:
			_skin(self, _model("parts", "Mini_" + id), "Mini_" + id)
			get_child(-1).transform = marks["mini_" + id].transform
			get_child(-1).hide()
	for k: String in marks:
		if k in ["tray", "bowl"]:
			marks[k].transform = plank.transform.affine_inverse() * marks[k].transform
			plank.add_child(marks[k])
		else:
			add_child(marks[k])
	_skin(plank, _model(kind, "Plank"), "Skin")
	for l: Dictionary in about.lamps:
		var o := OmniLight3D.new()
		# only for what is real in there: goods, hands, figures. The room has its own light, and this is the same colour as in room.gdshader
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		add_child(o)
	for l: Array in about.get("daylight", []):                  # what falls in through door and hatch, for real goods too: [x, y, z, how strong, how far]
		var o := OmniLight3D.new()
		o.light_color = Color("f1f0e4")
		o.omni_range = l[4]
		o.omni_attenuation = 0.8
		o.position = Vector3(l[0], l[1], l[2])
		o.light_cull_mask = 1
		o.set_meta("strong", l[3])
		add_child(o)
		_days.append(o)
	_flames()
	_tie()
	_stock()
	_stop()


## a flame on every candle: marks called flame_0, flame_1 ... (tools/shops/household/wax.py)
func _flames() -> void:
	var all := marks.keys().filter(func(k: String) -> bool: return k.begins_with("flame_"))
	if all.is_empty():
		return
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = QuadMesh.new()
	m.instance_count = all.size()
	for i in all.size():
		m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.034, 0.066, 0.034)), marks[all[i]].position))
	var f := ShaderMaterial.new()
	f.shader = preload("res://look/flame.gdshader")
	f.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var o := MultiMeshInstance3D.new()
	o.name = "Flames"
	o.multimesh = m
	o.material_override = f
	o.layers = 2
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)


func _skin(to: Node3D, mesh: Mesh, called: String) -> void:
	var m := MeshInstance3D.new()
	m.name = called
	m.mesh = mesh
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	to.add_child(m)


## The topmost piece of every heap is not in the picture of the room: it is a real one, put there by whoever sells it. This shows it, for pictures
func show_tops() -> void:
	for k: String in about.tops:
		var a: Array = about.tops[k]
		var m := MeshInstance3D.new()
		m.name = "Top_" + k
		var id := k if not k.get_slice("_", k.get_slice_count("_") - 1).is_valid_int() else k.left(k.rfind("_"))      # "potato_2": a second heap
		m.mesh = Foods.skin(id)
		m.material_override = Foods.look(id)
		m.transform = Transform3D(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11]))
		add_child(m)


## Goods that run out (only in rooms with "stock" in their json, tools/shops/stock.py): every piece of a place can go, from the topmost down.
## A place is called like its food, a second heap of it tomato_2. on_shelf() is how many it holds, piece() how number i of them lies, in the frame of the room
func places() -> Array:
	return about.get("stock", {}).keys()


func on_shelf(place: String) -> int:
	return about.get("stock", {}).get(place, []).size()


func piece(place: String, i: int) -> Transform3D:
	var a: Array = about.stock[place][i]
	return Transform3D(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11]))


## so many are left at this place: the first n of them are to be seen. Every device says so for itself, and only when it changes
func left(place: String, n: int) -> void:
	if not _shelf.has(place) or _shelves[_shelf[place]].x == n:
		return
	_shelves[_shelf[place]].x = clampi(n, 0, on_shelf(place))
	for p in [paint] + _paints:
		p.set_shader_parameter("shelves", _shelves)


## one thing more that is drawn with room.gdshader and holds goods of this shop: what stands before the house
func also(p: ShaderMaterial) -> void:
	_paints.append(p)
	p.set_shader_parameter("shelves", _shelves)


const BEFORE := {"grocery": "res://village/grocery/front.json"}   # tools/shops/porch_grocery.py
var _first := 64                                             # its places have the numbers from here on
var _inside := 64
var _paints: Array[ShaderMaterial] = []
var _shelf := {}                                             # place -> its number
var _shelves := PackedVector2Array()                         # how many are left, and how many there are when it is full


func _stock() -> void:
	if not about.has("stock"):
		return
	_shelves.resize(64)
	for k: String in about.stock:
		var i := _shelf.size() if _shelf.size() < _inside else _first + _shelf.size() - _inside
		_shelf[k] = i
		_shelves[i] = Vector2(on_shelf(k) - (1 if k in about.tops else 0), on_shelf(k))      # the last one is a real thing until the market counts them: see show_tops()
	paint.set_shader_parameter("shelves", _shelves)


var _water: ShaderMaterial
var _days: Array[OmniLight3D] = []


func _brook(plain: bool) -> void:
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shops/water.gdshader")
	_water.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_water.set_shader_parameter("plain", 1.0 if plain else 0.0)
	var all := PackedVector3Array()
	for l: Dictionary in about.lamps:
		all.append(_v(l.at))
	_water.set_shader_parameter("lanterns", all)
	_skin(self, _model(kind, "Water"), "Water")
	get_node("Water").material_override = _water


func _process(dt: float) -> void:
	if about.has("by_day"):                                   # full of windows and doors: the day is enough, the lanterns only glimmer until the evening
		var h := Day.hour
		var night := maxf(smoothstep(16.5, 19.0, h), smoothstep(8.0, 6.0, h))
		paint.set_shader_parameter("lamps", lerpf(about.by_day, about.get("by_night", 1.0), night))
		for o in _days:
			o.light_energy = o.get_meta("strong") * (1.0 - 0.35 * night)      # in the evening it is what the walls throw back of the lanterns
	if _strings and is_visible_in_tree():
		_swing(minf(dt, 0.05))


# ---- what hangs on strings moves a little in the draught, and swings when somebody walks past or jumps up against it. Only to look at: nothing is
# sent, and nothing stops a cook
const PASS := 0.75                                           # as near as this somebody's head and shoulders stir the air
var _strings := PackedVector4Array()
var _swings := PackedVector2Array()
var _speeds := PackedVector2Array()
var kitchen: Kitchen                                         # whose cooks walk about here; the market says so
var _heads := {}                                             # who was where a moment ago
var _heard := {}                                             # which string was heard, and until when it keeps quiet


func _tie() -> void:
	for a: Array in about.get("hang", []):
		_strings.append(Vector4(a[0], a[1], a[2], a[3]))
	if not _strings:
		return
	_swings.resize(_strings.size())
	_speeds.resize(_strings.size())
	var all := _strings.duplicate()
	all.resize(64)
	paint.set_shader_parameter("strings", all)
	_push()


func _push() -> void:
	var all := _swings.duplicate()
	all.resize(64)
	paint.set_shader_parameter("swings", all)


## somebody's head at this place (in the world) moving this fast: everything near is taken along
func stir(at: Vector3, speed: Vector3, dt: float) -> void:
	var h := to_local(at)
	var v := global_basis.inverse() * speed
	for i in _strings.size():
		var s := _strings[i]
		if s.w <= 0.0 or h.y < s.y - s.w - 1.2:
			continue
		var d := Vector2(s.x + _swings[i].x - h.x, s.z + _swings[i].y - h.z)
		var near := 1.0 - d.length() / PASS
		if near > 0.0:
			_speeds[i] += (Vector2(v.x, v.z) * 2.2 + d.normalized() * v.length() * 1.6) * near * dt
			var now := Time.get_ticks_msec()
			if _speeds[i].length() > 0.7 and now > _heard.get(i, 0):
				_heard[i] = now + 1400
				brushed.emit(about.hang[i][4], to_global(Vector3(s.x, s.y - s.w * 0.7, s.z)), clampf(_speeds[i].length() / 2.0, 0.3, 1.0))


func _swing(dt: float) -> void:
	for c: Cook in kitchen.cooks.values() if kitchen else []:
		var at := c.head
		if _heads.has(c) and at.distance_squared_to(global_position) < 90.0:
			stir(at, ((at - _heads[c]) / maxf(dt, 0.001)).limit_length(5.0), dt)
		_heads[c] = at
	var t := Time.get_ticks_msec() * 0.001
	for i in _strings.size():
		var long := _strings[i].w
		if long <= 0.0:
			continue
		var draught := Vector2(sin(t * 0.7 + i * 1.9), cos(t * 0.53 + i * 2.7)) * 0.10
		_speeds[i] += (draught - _swings[i] * 9.8 / long - _speeds[i] * 0.9) * dt
		_swings[i] = (_swings[i] + _speeds[i] * dt).limit_length(long * 0.35)
	_push()


var hung := {}                                               # id -> the node of the station that hangs there
var _ropes := MultiMesh.new()
var _tied := {}                                              # id -> which ropes are its own


func _hang(plain: bool) -> void:
	var rope := CylinderMesh.new()
	rope.top_radius = 0.013
	rope.bottom_radius = 0.013
	rope.height = 1.0
	rope.radial_segments = 5
	rope.rings = 0
	_ropes.transform_format = MultiMesh.TRANSFORM_3D
	_ropes.mesh = rope
	var all := 0
	for id: String in HANG:
		var h: Dictionary = HANG[id]
		var n := Node3D.new()
		n.name = "Hung_" + id
		n.transform = marks["rope_" + id].transform
		for f: Array in h.of:
			var m := MeshInstance3D.new()
			m.mesh = _joined(id + f[0], f)
			m.material_override = Paint.mat(f[1]) if not plain else Paint.mat("res://shops/grey.png")
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(m)
		add_child(n)
		hung[id] = n
		_tied[id] = []
		for t in h.get("ties", []):
			_tied[id].append(all)
			all += 1
	_ropes.instance_count = all
	for id: String in HANG:
		lower(id, 0.0)
	var o := MultiMeshInstance3D.new()
	o.name = "Ropes"
	o.multimesh = _ropes
	o.material_override = Paint.mat("res://assets/scans/rope.png")
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	_piles()


## the bowls stand in two piles on their table, a tag leans on each
func _piles() -> void:
	for id: String in ["bowls", "bowls_2"]:
		_skin(self, _model(kind, "Pile_" + id), "Pile_" + id)
		hung[id] = get_child(-1)
		hung[id].position = marks["pile_" + id].position
		marks["tag_" + id].rotate_object_local(Vector3.RIGHT, -0.22)


## Has a station been bought? Then it is gone from its ropes, and on the table with the carved camp a small one stands where it goes. If not, it hangs
## there and the small one is not to be seen. The piles of bowls go the same way. Call it on every device when the shop opens and whenever it changes
func owned(id: String, yes: bool) -> void:
	if not hung.has(id):
		return
	hung[id].visible = not yes
	if has_node("Mini_" + id):
		get_node("Mini_" + id).visible = yes
	lower(id, 0.0)


func sold(id: String) -> void:
	owned(id, true)


## Lets a station down: 0 it hangs, 1 it stands on its landing, and its ropes grow with it. Tea and pan stand on swinging boards: they come down to
## the edge of theirs, to be lifted off
func lower(id: String, k: float) -> void:
	if not HANG.has(id) or not hung.has(id):
		return
	var n: Node3D = hung[id]
	var from: Transform3D = marks["rope_" + id].transform
	var deep: float = HANG[id].get("lands", 0.0)
	# hand over hand: three pulls, and it swings a little while it travels
	var go := clampf(k, 0.0, 1.0)
	go = clampf(go - sin(go * TAU * 3.0) / (TAU * 3.0) * 0.9, 0.0, 1.0)
	n.transform = from
	_low[id] = go
	if HANG[id].has("ties"):
		n.position.y -= go * (from.origin.y - LANDING - deep)
		n.rotate_object_local(Vector3.BACK, 0.02 * sin(k * TAU * 2.0) * sin(k * PI))
		_leans(id, n)
	for i: int in _tied[id]:
		_ropes.set_instance_transform(i, _rope(id, i) if n.visible else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))


## it hangs from the beam, so somebody who comes close makes it sway: so far out to x and to z, radians. See village/gear/gear.gd
func sways(id: String, out: Vector2) -> void:
	_sway[id] = out
	if _low.get(id, 0.0) == 0.0:                               # on its way down the keeper has it on the rope, lower() is called every step
		lower(id, 0.0)


var _sway := {}
var _low := {}


func _leans(id: String, n: Node3D) -> void:
	var out: Vector2 = _sway.get(id, Vector2.ZERO) * (1.0 - _low[id])
	if out != Vector2.ZERO:
		var beam: Vector3 = _v(about.marks["beam_" + id][0])
		var turn := Basis(Vector3.BACK, out.x) * Basis(Vector3.RIGHT, -out.y)
		n.transform = Transform3D(turn, beam - turn * beam) * n.transform


## where rope number i of a station goes now: from its place on the beam to where it is tied
func _rope(id: String, i: int) -> Transform3D:
	var tie: Vector3 = HANG[id].ties[i - _tied[id][0]]
	var up: Vector3 = _v(about.marks["beam_" + id][0])
	var home: Vector3 = marks["rope_" + id].transform * tie
	up.x += (home.x - up.x) * 0.72
	up.z += (home.z - up.z) * 0.35
	var a: Vector3 = hung[id].transform * tie
	var y := (up - a).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(x, y * a.distance_to(up), x.cross(y)), (a + up) * 0.5)


## several meshes of one file in one piece, so they are one thing to draw
static func _joined(called: String, f: Array) -> Mesh:
	if not _kept.has(called):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Array in f[2]:
			var m := Paint.part(f[0], p[0])
			st.append_from(m.mesh, 0, Transform3D(Basis.from_euler(p[2] * PI / 180.0), p[1]))
			m.free()
		var with := ImporterMesh.new()                         # simpler ones for further away, as every model from a file has
		with.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		with.generate_lods(60.0, 25.0, [])
		for i in with.get_surface_lod_count(0):
			var few := with.get_surface_lod_indices(0, i)
			if few.size() <= MOST * 3 or i == with.get_surface_lod_count(0) - 1:
				var a := with.get_surface_arrays(0)
				if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > MOST * 3:
					a[Mesh.ARRAY_INDEX] = few
					with = ImporterMesh.new()
					with.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
					with.generate_lods(60.0, 25.0, [])
				break
		_kept[called] = with.get_mesh()
	return _kept[called]


func _stop() -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	for s: Array in about.solid:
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


static func forget() -> void:
	_kept.clear()
