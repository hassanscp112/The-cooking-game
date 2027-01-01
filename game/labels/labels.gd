class_name Labels
extends Node
## Hassan: "in world labels like a carved on the wood not a ui label", on the stations and on containers that look alike from outside.
## A small picture and one short word, cut into the thing's own wood, clay, stone or copper. Nothing is added to the thing: its own shader looks
## here (look/carved.gdshaderinc), so a label costs nothing to draw, fits every bulge and goes wherever the thing goes.
## How to give one to something new: README.md in this folder. The pictures: tools/labels/.

const SHEET := "res://labels/sheet.png"
const CARVED := preload("res://look/world_carved.gdshader")

## How a material is cut. deep: the colour down in the cut, bare: what lies round it (scorched), both with how much they cover.
## Hassan: "one texture, not the carved area a different texture". So no board, no peeled patch, no other wood round a label
## lip: how bright the lower edge of a cut is, off: so far off the flat surface still counts, in widths of the picture
const WOOD := {deep = Color(0.045, 0.026, 0.016, 0.92), bare = Color(0.52, 0.36, 0.21, 0.0), lip = 0.9, off = 0.20}
const FRESH := {deep = Color(0.64, 0.46, 0.27, 0.90), bare = Color(0.0, 0.0, 0.0, 0.0), lip = -0.55, off = 0.30}      # through dark old bark down to the pale wood: dark in dark could not be read
const BURNT := {deep = Color(0.022, 0.014, 0.010, 0.95), bare = Color(0.12, 0.062, 0.032, 0.80), lip = 0.25, off = 0.20}
const FLOURED := {deep = Color(0.80, 0.76, 0.68, 0.90), bare = Color(0.07, 0.04, 0.022, 0.75), lip = 0.0, off = 0.20}      # flour has settled in the cuts
const CLAY := {deep = Color(0.085, 0.040, 0.026, 0.88), bare = Color(0.40, 0.24, 0.16, 0.0), lip = 1.0, off = 0.20}
const CHISEL := {deep = Color(0.80, 0.75, 0.64, 0.88), bare = Color(0.10, 0.09, 0.08, 0.30), lip = -0.35, off = 0.20}      # sooty stone outside, pale where the chisel went: dark in dark could not be read here either
const COPPER := {deep = Color(0.030, 0.014, 0.010, 0.94), bare = Color(0.40, 0.24, 0.16, 0.0), lip = 1.2, off = 0.20}
const GLAZE := {deep = Color(0.80, 0.70, 0.52, 0.92), bare = Color(0.0, 0.0, 0.0, 0.0), lip = -0.35, off = 0.20}      # scratched through the glaze, down to the pale clay
const SACKING := {deep = Color(0.075, 0.045, 0.040, 0.80), bare = Color(0.0, 0.0, 0.0, 0.0), lip = 0.0, off = 0.20}      # painted on

## What stands there. label: its picture on the sheet, skin: the mesh that gets it, seen from the kitchen, or the number of a thing
##   on     the middle of the picture, in the mesh's own space. For one that goes round: a point on the axis
##   out    where it looks, up: where its upper edge points
##   round  how far the surface is from that axis
const STATIONS := {
	mortar = {skin = "Table_back_left/Body", how = WOOD, on = Vector3(-0.735, 0.46, 0.0), out = Vector3(-1, 0, 0)},
	mince = {skin = "Manqal/Butcher/Block", how = FRESH, on = Vector3(0.0, 0.795, 0.33), out = Vector3(0, 0, 1)},
	dough = {skin = "Table_end_left/Body", how = FLOURED, on = Vector3(0.10, 0.715, -0.27), out = Vector3(0, -0.3, -1)},
	dolma = {skin = "Table_back_right/Body", how = CLAY, on = Vector3(1.02, 0.44, -0.03), out = Vector3(1, 0, -0.05), round = 0.262},
	pantry = {skin = "Table_end_right/Body", how = BURNT, on = Vector3(0.34, 0.72, -0.36), out = Vector3(0, 0, -1)},
	butcher = {skin = "Table_meats/Body", how = BURNT, on = Vector3(0.0, 0.690, -0.43), out = Vector3(0, 0, -1)},
	chop = {skin = "Table_cutting/Body", how = BURNT, on = Vector3(0.0, 0.850, -0.33), out = Vector3(0, -0.45, -1)},
	pans = {skin = "Table_stoves/Body", how = CHISEL, on = Vector3(-0.02, 0.775, -0.37), out = Vector3(0, 0, -1)},
	water_trough = {skin = "Stations/WaterTrough/Body", cell = "trough", how = BURNT, on = Vector3(0.0, 0.345, 0.27), out = Vector3(0, -0.3, 1)},
	bread = {skin = "Tannour/Jar", how = CLAY, on = Vector3(0, 0.52, 0), out = Vector3(-0.3, 0, 0.95), round = 0.365},
	pizza = {skin = "Oven/*/Dome", how = CLAY, on = Vector3(0.0, 0.12, 0.02), out = Vector3(0.80, 0, 0.60), round = 0.53},
	shawarma = {skin = "Tower/Stump_1", how = WOOD, on = Vector3(0, 0.265, 0), out = Vector3(-0.62, 0, 0.785), round = 0.225, wide = 1.14},
	roast = {skin = "Spit/Label", how = CHISEL, on = Vector3(0, 0.215, 0), out = Vector3(0, 0, -1)},
	soup = {skin = "39801", how = COPPER, on = Vector3(0, 0.445, 0), out = Vector3(-0.37, 0, 0.93), round = 0.50},
	kebab = {skin = "Manqal/Manqal", how = WOOD, on = Vector3(-0.975, 0.19, 0.0), out = Vector3(0, 1, 0), up = Vector3(0, 0, 1)},
	fish = {skin = "Table_low/Eating_Table", how = BURNT, on = Vector3(0.10, 0.62, 0.05), out = Vector3(0, 1, 0), up = Vector3(0, 0, 1)},
	cut = {skin = "Animals/Animal_Bench/Bench", how = BURNT, on = Vector3(0.0, 0.74, 0.0), out = Vector3(0, 1, 0), up = Vector3(0, 0, -1), wide = 1.4},
	cats = {skin = "CatDish/Slice", how = BURNT, on = Vector3(0.0, 0.078, -0.338), out = Vector3(0, 1, 0), up = Vector3(0, 0, 1)},
	meat = {skin = "Animals/Animal_Cart/Cart", how = BURNT, on = Vector3(0.05, 0.28, 0.57), out = Vector3(0, 0, 1)},
}

const JUG := {how = GLAZE, on = Vector3(0, 0.125, 0), round = 0.082, twice = true}
const LITTLE := {how = CLAY, on = Vector3(0, 0.054, 0), round = 0.041, twice = true}
const CRUET := {how = GLAZE, on = Vector3(0, 0.064, 0), round = 0.056, twice = true}
const POT := {how = CLAY, on = Vector3(0, 0.050, 0), round = 0.066, twice = true}
const SACK := {how = SACKING, on = Vector3(0, 0.12, 0), round = 0.14, twice = true}
const SMALL := {how = SACKING, on = Vector3(0, 0.145, 0), round = 0.14, twice = true}
## Containers, by their kind: the picture, on what, and how far round it (degrees from +Z towards +X), so that it looks at the cook where the
## thing has its place. `twice`: on the far side once more, so it can stand either way round
const THINGS := {
	water_jug = ["water", JUG, 0], water_jar = ["water", JUG, -38], sauce_jug = ["sauce", JUG, -22],
	lemon_jug = ["lemon", LITTLE, -7], tahini_jug = ["tahini", LITTLE, -7], yogurt_jug = ["yogurt", LITTLE, -7],
	oil_cruet = ["oil", CRUET, -7], honey_pot = ["honey", POT, 135],
	rice_sack = ["rice", SACK, 129], small_rice_sack = ["rice", SMALL, 113], lentil_sack = ["lentils", SMALL, -30], pea_sack = ["peas", SMALL, 43], chickpea_sack = ["chickpeas", SMALL, 43], flour_sack = ["flour", SMALL, 62],
}
## the two on the cart are of one kind and differ in what is in them. And the oil in the pantry stands another way round than the one at the mortar
const NUMBERS := {2: ["cream", JUG, 55], 3: ["water", JUG, 57], 39719: ["oil", CRUET, -35]}

static var _cells := {}                      # name -> [x, y, w, h on the sheet, width, height in metres]

var kitchen: Kitchen
var _on := {}                                # label -> the mesh it is on. A station can come later, go, and come again
var _wait := 0.0


static func cell(label: String) -> Array:
	if _cells.is_empty():
		_cells = (load("res://labels/sheet.json") as JSON).data
	return _cells[label]


func _ready() -> void:
	kitchen.child_entered_tree.connect(func(n: Node) -> void:
		if n is Item:
			_new.call_deferred(n.get_instance_id()))         # one that is gone again by then can't be handed on
	for it: Item in kitchen.by_id.values():
		_thing(it)
	_stations()


func _process(dt: float) -> void:
	_wait -= dt
	if _wait < 0.0:
		_wait = 0.5
		_stations()


func _stations() -> void:
	if kitchen.has_node("Spit") and not kitchen.has_node("Spit/Label"):
		_slab(kitchen.get_node("Spit"))
	for n: String in STATIONS:
		if is_instance_valid(_on.get(n)):
			continue
		var skin := skin_of(n)
		if skin and skin.material_override is ShaderMaterial:
			put(skin, n, STATIONS[n])
			_on[n] = skin


## the mesh a station's label goes on, or null while it isn't there
func skin_of(label: String) -> MeshInstance3D:
	var where: String = STATIONS[label].skin
	if where.is_valid_int():
		var it := kitchen.thing(int(where))
		return it.skin if it else null
	var way := where.split("/*/")                            # somewhere in there
	if way.size() == 2:
		return kitchen.get_node(way[0]).find_child(way[1], true, false) if kitchen.has_node(way[0]) else null
	return kitchen.get_node_or_null(where)


## The hearth under the spit is all rubble, nothing to write on: a flat stone leans against it, on the side towards the cart
static func _slab(spit: Turner) -> void:
	var edge := PackedVector2Array([Vector2(-0.215, 0.00), Vector2(0.10, -0.01), Vector2(0.222, 0.02), Vector2(0.245, 0.19), Vector2(0.218, 0.345), Vector2(0.09, 0.425), Vector2(-0.085, 0.438), Vector2(-0.205, 0.372), Vector2(-0.240, 0.17)])
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put_ := func(p: Vector2, z: float, shade: float) -> void:
		t.set_color(Color(shade * (0.62 + 0.38 * smoothstep(0.0, 0.16, p.y)), 0.0, 0.62 * smoothstep(0.11, 0.0, p.y), 0.62))
		t.set_uv(Vector2(p.x + z, -p.y) * 1.6 / 1.2)
		t.add_vertex(Vector3(p.x, p.y, z))
	var mid := Vector2(0, 0.21)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		var ia := mid + (a - mid) * 0.93                     # its worn rim
		var ib := mid + (b - mid) * 0.93
		for q: Array in [[mid, -0.050, 1.0], [ia, -0.050, 1.0], [ib, -0.050, 1.0], [ia, -0.050, 1.05], [a, -0.036, 1.05], [ib, -0.050, 1.05], [ib, -0.050, 1.05], [a, -0.036, 1.05], [b, -0.036, 1.05],
				[a, -0.036, 0.8], [a, 0.0, 0.8], [b, -0.036, 0.8], [b, -0.036, 0.8], [a, 0.0, 0.8], [b, 0.0, 0.8]]:
			put_.call(q[0], q[1], q[2])
	t.generate_normals()
	var m := spit.still(Spit.FILE, "Block", spit, Transform3D(Basis(Vector3.UP, PI + 0.14) * Basis(Vector3.RIGHT, 0.17), Vector3(-0.34, 0.0, 0.405)), Spit.STONE)
	m.mesh = t.commit()
	m.name = "Label"


func _new(id: int) -> void:
	_thing(instance_from_id(id) as Item)


func _thing(it: Item) -> void:
	if it and it.skin and it.skin.layers:
		var l := _line(it)
		if l:
			put(it.skin, l[0], _turned(l), "%s %d" % [it.kind, l[2]])


static func _line(it: Item) -> Array:
	return NUMBERS[it.id] if NUMBERS.has(it.id) and it.kind in ["jug", "oil_cruet"] else THINGS.get(it.kind, [])


static func _turned(l: Array) -> Dictionary:
	var s: Dictionary = l[1].duplicate()
	s.out = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(l[2]))
	return s


## Things of one shape that are drawn in one go (mortar/rows.gd): their common material, and which label each of them has. All of one size
static func many(first: Item) -> ShaderMaterial:
	var m := first.skin.material_override.duplicate() as ShaderMaterial
	m.shader = preload("res://look/world_carved_many.gdshader")
	var l := _line(first)
	_cut(m, l[0], _turned(l))
	return m


static func which(it: Item) -> Color:
	var l := _line(it)
	var c := cell(l[0]) if l else [0, 0, 0, 0]
	return Color(c[0], c[1], c[2], c[3])


## Cuts a label into a mesh. Its material must be its own if the shader knows labels already. The common paint is shared by everything, so for
## that one it gets a material that only things with the same label share
static func put(skin: MeshInstance3D, label: String, s: Dictionary, same := "") -> void:
	var m := skin.material_override as ShaderMaterial
	if m.shader == preload("res://look/world.gdshader"):
		var k := "carved|%s|%s|%s" % [m.get_instance_id(), label, same]
		if not Paint._kept.has(k):
			var own := m.duplicate() as ShaderMaterial
			own.shader = CARVED
			own.set_meta("aimed", true)
			Paint._kept[k] = own
			_cut(own, label, s)
		skin.material_override = Paint._kept[k]
	else:
		_cut(m, label, s)


static func _cut(m: ShaderMaterial, label: String, s: Dictionary) -> void:
	var c := cell(s.get("cell", label))
	var how: Dictionary = s.how
	var out: Vector3 = s.out.normalized()
	var right: Vector3 = s.get("up", Vector3.UP).cross(out).normalized()
	var down := right.cross(out)
	var w: float = c[4] * s.get("wide", 1.0)
	var h: float = c[5] * s.get("wide", 1.0)
	var rows := Basis(right / w, down / h, out / w).transposed()      # each line of it measures one way
	m.set_shader_parameter("carved", preload(SHEET))
	m.set_shader_parameter("carved_cell", Vector4(c[0], c[1], c[2], c[3]))
	m.set_shader_parameter("carved_by", Transform3D(rows, -(rows * s.on)))
	m.set_shader_parameter("carved_how", Vector4(s.get("round", 0.0) / w, how.off, 1.0 if s.has("twice") else 0.0, how.lip))
	m.set_shader_parameter("carved_deep", how.deep)
	m.set_shader_parameter("carved_bare", how.bare)
