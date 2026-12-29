class_name Sea
extends Node3D
## The sea of a land: one sheet of water that goes with the eye out to the edge of the world, and the swell that everything in it shares.
##   sea = Sea.new(land); add_child(sea)            in the land's own script. Its builder calls sea.lay(...), its look has a paint called "sea" (see lands/README.md)
##   sea.height(place, seconds from now)            how high the water stands there, for a boat, a buoy, a splash
##   sea.feed(material)                             any other paint that includes sea.gdshaderinc: spray, wet sand, light on the bottom of a lagoon
##   sea.high = 3.2                                 a storm

const M := 513
const FIRST := 3                                              # so many rings, from the middle, are one piece, and the others a second one: a piece without open sea is not drawn
const SNAP := 10.0                                           # it moves on in steps of this, so that its corners stay on their waves
const WIDE := 4900.0
const PARTS := [1.0, 0.61, 0.37, 0.22]
const MUCH := [0.58, 0.22, 0.13, 0.07]
const ASIDE := [0.0, 0.31, -0.42, 0.62]
var land: Land
var clock := 40.0
var speed := 1.0                                             # how fast its time runs
var comes := Vector2(1, 0)
var high := 1.6:
	set(v):
		high = v
		_tell("high", v)
var long := 58.0
var sharp := 0.6
var uneven := 0.55
var _fed: Array[ShaderMaterial] = []
var _tables: Array[Image] = []
var _pictures: Array[ImageTexture] = []
var _sheet := Node3D.new()
var _cells := 48                                             # of each square ring, across. These three can stand in the look's paint "sea" as `cells`, `finest`, `rings`
var _finest := 1.25                                          # metres
var _rings := 6
var _pieces := []                                            # [node, its room round the eye]
var _open: Array[PackedInt32Array] = []                      # for both tables: how many places with open sea lie between a corner and here
var _stood := Vector3.INF


func _init(of: Land) -> void:
	land = of
	name = "sea"
	for f: String in ["sea_near.bin", "sea_far.bin"]:
		var i := Image.create_from_data(M, M, false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(land.path(f)))
		_tables.append(i)
		_pictures.append(ImageTexture.create_from_image(i))
	var p: Dictionary = land.look.paints.sea
	high = p.get("high", high)
	long = p.get("long_", long)
	sharp = p.get("sharp", sharp)
	uneven = p.get("uneven", uneven)
	comes = p.get("comes", comes)
	_cells = p.get("cells", _cells)
	_finest = p.get("finest", _finest)
	_rings = p.get("rings", _rings)
	for i in _tables:
		_open.append(_count(i, p.get("ends", -3.0)))


func _ready() -> void:
	var m := land.mat("sea")
	m.set_shader_parameter("foam_map", load("res://lands/sea/foam.png"))
	m.render_priority = -80                                  # after the sky, before spray, clouds on walls and all else one sees through
	feed(m)
	add_child(_sheet)
	for q in 4:
		for part: Array in [[0, mini(FIRST, _rings)], [mini(FIRST, _rings), _rings]]:
			if part[0] == part[1]:
				continue
			var n := MeshInstance3D.new()
			n.mesh = _quarter(q, part[0], part[1])
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.layers = 2
			_sheet.add_child(n)
			var w := _finest * pow(2.0, part[1] - 1) * _cells / 2 if part[1] < _rings else 2040.0
			_pieces.append([n, Rect2(-w if q % 2 else 0.0, -w if q >= 2 else 0.0, w, w)])


func feed(m: ShaderMaterial) -> void:
	_fed.append(m)
	for k: Array in [["sea_near", _pictures[0]], ["sea_far", _pictures[1]], ["clock", clock], ["comes", comes], ["high", high], ["long_", long], ["sharp", sharp], ["uneven", uneven]]:
		m.set_shader_parameter(k[0], k[1])


func _tell(what: String, v: Variant) -> void:
	for m in _fed:
		m.set_shader_parameter(what, v)


const STEP := 4
const W := (M - 1) / STEP

## sums over a table, so that one can ask at once whether there is any open sea in a square
static func _count(i: Image, ends: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize((W + 1) * (W + 1))
	for z in W:
		var row := 0
		for x in W:
			row += int(i.get_pixel(x * STEP + STEP / 2, z * STEP + STEP / 2).r > ends)
			out[(z + 1) * (W + 1) + x + 1] = out[z * (W + 1) + x + 1] + row
	return out


## is there any open sea in this square of the land?
func open_in(r: Rect2) -> bool:
	var near := absf(r.get_center().x) + r.size.x * 0.5 < 256.0 and absf(r.get_center().y) + r.size.y * 0.5 < 256.0
	var wide := 512.0 if near else 4096.0
	var a := Vector2i(((r.position / wide + Vector2(0.5, 0.5)) * W).floor()).clampi(0, W)
	var b := Vector2i(((r.end / wide + Vector2(0.5, 0.5)) * W).ceil()).clampi(0, W)
	var o := _open[0 if near else 1]
	return o[b.y * (W + 1) + b.x] - o[a.y * (W + 1) + b.x] - o[b.y * (W + 1) + a.x] + o[a.y * (W + 1) + a.x] > 0


## a quarter of some rings of the sheet: they lie round the eye, each twice as coarse as the one inside it, and the last has a plain rim far out
func _quarter(q: int, start: int, stop: int) -> ArrayMesh:
	var sx := 1.0 if q % 2 == 0 else -1.0
	var sz := 1.0 if q < 2 else -1.0
	var v := PackedVector3Array()
	var o := PackedVector2Array()
	var t := PackedInt32Array()
	var half := _cells / 2
	var tri := func(a: int, b: int, c: int) -> void:
		t.append_array([a, b, c] if sx * sz > 0.0 else [a, c, b])
	for r in range(start, stop):
		var cell := _finest * pow(2.0, r)
		var from := 0 if r == 0 else half / 2
		var first := v.size()
		for i in half + 1:
			for j in half + 1:
				v.append(Vector3(j * cell * sx, 0.0, i * cell * sz))
				var e := Vector2.ZERO
				if j == half and i % 2 == 1:
					e = Vector2(0.0, cell)
				elif i == half and j % 2 == 1:
					e = Vector2(cell, 0.0)
				o.append(e if r < _rings - 1 else Vector2.ZERO)
		for i in half:
			for j in half:
				if i < from and j < from:
					continue
				var a := first + i * (half + 1) + j
				var b := a + half + 1
				if (i + j) % 2 == 0:
					tri.call(a, a + 1, b + 1)
					tri.call(a, b + 1, b)
				else:
					tri.call(a, a + 1, b)
					tri.call(a + 1, b + 1, b)
	var w := _finest * pow(2.0, _rings - 1) * half
	if stop == _rings:
		var k := v.size()
		for p: Vector2 in [Vector2(w, 0), Vector2(WIDE, 0), Vector2(w, w), Vector2(WIDE, WIDE), Vector2(0, w), Vector2(0, WIDE)]:
			v.append(Vector3(p.x * sx, 0.0, p.y * sz))
			o.append(Vector2.ZERO)
		for c: Array in [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]]:
			tri.call(k + c[0], k + c[1], k + c[2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV2] = o
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(minf(sx, 0.0) * WIDE, -8, minf(sz, 0.0) * WIDE), Vector3(WIDE, 16, WIDE))
	return m


func _process(dt: float) -> void:
	clock += dt * speed
	_tell("clock", clock)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_sheet.position = Vector3(roundf(cam.global_position.x / SNAP) * SNAP, 0.0, roundf(cam.global_position.z / SNAP) * SNAP)
		if _sheet.position != _stood:
			_stood = _sheet.position
			for p: Array in _pieces:
				p[0].visible = open_in(Rect2(p[1].position + Vector2(_stood.x, _stood.z), p[1].size))


## how deep it is there, metres to the shoreline, how late the swell is (metres), how much of it is left
func shore(p: Vector2) -> Vector4:
	var near := maxf(absf(p.x), absf(p.y)) < 250.0
	var i := _tables[0] if near else _tables[1]
	var q := ((p / (512.0 if near else 4096.0) + Vector2(0.5, 0.5)) * (M - 1)).clamp(Vector2.ZERO, Vector2.ONE * (M - 1.001))
	var a := Vector2i(q)
	var f := q - Vector2(a)
	var c := i.get_pixel(a.x, a.y).lerp(i.get_pixel(a.x + 1, a.y), f.x).lerp(i.get_pixel(a.x, a.y + 1).lerp(i.get_pixel(a.x + 1, a.y + 1), f.x), f.y)
	return Vector4(c.r, c.g, c.b, c.a)


func sets(along: float, t: float) -> float:
	var k := TAU / long
	var g := k / 6.7
	var s := sqrt(9.81 * k) / k * 0.5
	var a := sin(g * (along - s * t)) * 0.6 + sin(g * 0.37 * (along - s * t) + 1.7) * 0.4
	return 1.0 - uneven * (0.5 - 0.5 * a)


## how high the water stands over y = 0. later: seconds from now
func height(p: Vector2, later := 0.0) -> float:
	var s := shore(p)
	var t := clock + later
	var along := p.dot(comes) + s.z
	var shoal := exp(-maxf(s.x, 0.0) / (high * 1.5))
	var amp := high * 0.5 * s.w * sets(along, t) * (1.0 + 0.45 * shoal)
	var q := 1.0 + sharp * (1.0 + 1.1 * shoal)
	var mean := 1.0 - 0.25 * (q - 1.0) + 0.03 * (q - 1.0) * (q - 1.0)
	var o := 0.0
	for i in 4:
		var k: float = TAU / (long * PARTS[i])
		var f: float = k * (p.dot(comes.rotated(ASIDE[i])) + s.z) - sqrt(9.81 * k) * t + i * 2.1
		o += amp * MUCH[i] / 0.58 * (2.0 * pow(maxf(0.5 + 0.5 * sin(f), 1e-4), q) - mean)
	return o
