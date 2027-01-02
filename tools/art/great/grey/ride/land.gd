extends RefCounted
## The land as numbers: how high it is, where water, trees, houses and bridges are. Feet and hooves ask here, the picture reads the very same tables (grey.gdshaderinc).
## All places are metres from its north-west corner, x to the east, z to the south.

const WIDE := 6656.0
const DRY := -100.0

var info: Dictionary
var pictures := {}                                            # name -> Texture2D
var bridges: Array[PackedVector3Array] = []                   # the middle of each deck, a point every metre
var houses: Array[Dictionary] = []                            # at, turn, half extents of the walls round their middle
var _near: PackedByteArray
var _wet: PackedByteArray
var _far: PackedByteArray
var _world: PackedByteArray
var _trees: PackedByteArray
var _wd: Dictionary


func _init() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
	_wd = info.world
	for n: String in ["near", "wet", "steep", "roof", "far", "world", "trees0", "trees1", "trees2", "trees3", "sheet"]:
		var i := Image.new()
		i.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/%s.dat" % n))
		if n == "near": _near = i.get_data()
		if n == "wet": _wet = i.get_data()
		if n == "far": _far = i.get_data()
		if n == "world": _world = i.get_data()
		if n == "trees0": _trees = i.get_data()
		if n in ["steep", "roof", "sheet"]:
			i.generate_mipmaps()
		pictures[n] = ImageTexture.create_from_image(i)
	for b: Dictionary in info.bridges:
		var p := PackedVector3Array()
		for k in range(int(b.a), int(b.b) + 1):
			p.append(_v(info.road[k]))
		bridges.append(p)
	for h: Dictionary in info.houses:
		var w: Array = h.walls
		houses.append({at = Vector2(h.at[0], h.at[1]), turn = deg_to_rad(h.turn), lo = Vector2(w[0], w[1]), hi = Vector2(w[2], w[3]), data = h})


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[2], a[1])


func _n(j: int, i: int) -> float:
	return _near.decode_u16((i * 6657 + j) * 2) / 65535.0 * 360.0 - 40.0


func _grid(b: PackedByteArray, cols: int, rows: int, x: float, z: float) -> float:
	x = clampf(x, 0.0, cols - 1.001)
	z = clampf(z, 0.0, rows - 1.001)
	var j := int(x)
	var i := int(z)
	var k := (i * cols + j) * 4
	var a := lerpf(b.decode_u16(k), b.decode_u16(k + 4), x - j)
	var c := lerpf(b.decode_u16(k + cols * 4), b.decode_u16(k + cols * 4 + 4), x - j)
	return lerpf(a, c, z - i) / 65535.0 * 1100.0 - 60.0


## the bare ground
func height(x: float, z: float) -> float:
	var k := smoothstep(0.0, 16.0, minf(minf(x, WIDE - x), minf(z, WIDE - z)))
	var h := 0.0
	if k > 0.0:
		var u := clampf(x, 0.0, WIDE - 0.01)
		var v := clampf(z, 0.0, WIDE - 0.01)
		var j := int(u)
		var i := int(v)
		h = lerpf(lerpf(_n(j, i), _n(j + 1, i), u - j), lerpf(_n(j, i + 1), _n(j + 1, i + 1), u - j), v - i)
		if k >= 1.0:
			return h
	var o := _grid(_far, 2401, 2401, (x + 1472.0) / 4.0, (z + 1472.0) / 4.0)
	var f := smoothstep(0.0, 600.0, minf(minf(x + 1472.0, 8128.0 - x), minf(z + 1472.0, 8128.0 - z)))
	if f < 1.0:
		o = lerpf(_grid(_world, int(_wd.cols), int(_wd.rows), (x - _wd.x) / _wd.cell - 0.5, (z - _wd.z) / _wd.cell - 0.5), o, f)
	return lerpf(o, h, k)


## how deep the water is here, 0: none
func deep(x: float, z: float) -> float:
	if x < 8.0 or z < 8.0 or x > WIDE - 8.0 or z > WIDE - 8.0:    # out there the table only knows that there is water, not how deep
		var j := clampi(roundi((x + 1472.0) / 4.0), 0, 2400)
		var i := clampi(roundi((z + 1472.0) / 4.0), 0, 2400)
		return 2.0 if _far[(i * 2401 + j) * 4 + 2] > 127 else 0.0
	var k := (clampi(roundi(z / 2.0), 0, 3327) * 3328 + clampi(roundi(x / 2.0), 0, 3327)) * 2
	var v := _wet.decode_u16(k)
	return 0.0 if v == 0 else maxf(0.0, v / 65535.0 * 360.0 - 40.0 - height(x, z))


## [height of the deck, how far from its middle], empty: no bridge here
func deck(x: float, z: float) -> Array:
	for b in bridges:
		var m := b[b.size() / 2]
		if absf(m.x - x) > 30.0 or absf(m.z - z) > 30.0:
			continue
		var best := INF
		var y := 0.0
		for n in b.size() - 1:
			var p := Vector2(b[n].x, b[n].z)
			var d := Vector2(b[n + 1].x, b[n + 1].z) - p
			var t := (Vector2(x, z) - p).dot(d) / maxf(d.length_squared(), 0.0001)
			if t < -0.02 or t > 1.02:
				continue
			var off := (Vector2(x, z) - p - d * t).length()
			if off < best:
				best = off
				y = lerpf(b[n].y, b[n + 1].y, t)
		if best < 1.75:
			return [y, best]
	return []


## what one stands on
func floor_at(x: float, z: float) -> float:
	var d := deck(x, z)
	var h := height(x, z)
	return h if d.is_empty() else maxf(h, d[0])


## the tree in this square of 4 m: [x, z, how high, kind, luck, rank], empty: none
func tree(cx: int, cz: int) -> Array:
	if cx < 0 or cz < 0 or cx > 1663 or cz > 1663:
		return _tree_beyond(cx, cz)
	return _tree(cx, cz, (cz * 1664 + cx) * 4)


func _tree(cx: int, cz: int, k: int) -> Array:
	if _trees[k + 2] == 0:
		return []
	var w := _trees[k + 3]
	return [(cx + (_trees[k] + 0.5) / 256.0) * 4.0, (cz + (_trees[k + 1] + 0.5) / 256.0) * 4.0, _trees[k + 2] / 6.0, (w >> 4) & 3, (w & 15) / 16.0, w >> 6]


func _tree_beyond(cx: int, cz: int) -> Array:
	var t := _tree(cx, cz, ((768 + posmod(cz, 128)) * 1664 + 1280 + posmod(cx, 128)) * 4)
	if t.is_empty():
		return t
	var j := clampi(roundi((t[0] + 1472.0) / 4.0), 0, 2400)
	var i := clampi(roundi((t[1] + 1472.0) / 4.0), 0, 2400)
	var k := (i * 2401 + j) * 4
	return [] if _far[k + 2] > 77 or _far[k + 3] / 255.0 < 0.25 + 0.5 * fposmod(t[4] * 7.7, 1.0) else t


## trunks within `r`: x, z, how thick
func trunks(x: float, z: float, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for cz in range(floori((z - r) / 4.0), floori((z + r) / 4.0) + 1):
		for cx in range(floori((x - r) / 4.0), floori((x + r) / 4.0) + 1):
			var t := tree(cx, cz)
			if t:
				out.append(Vector3(t[0], t[1], t[2] * 0.0155))
	return out


## how far from the nearest wall, less than 0: inside
func walls(x: float, z: float) -> float:
	var least := INF
	for h in houses:
		if absf(h.at.x - x) > 26.0 or absf(h.at.y - z) > 26.0:
			continue
		var q := (Vector2(x, z) - h.at as Vector2).rotated(h.turn)     # as Basis(UP, turn) turns them
		var m: Vector2 = (h.lo + h.hi) * 0.5
		var e: Vector2 = (q - m).abs() - (h.hi - h.lo) * 0.5
		least = minf(least, Vector2(maxf(e.x, 0.0), maxf(e.y, 0.0)).length() + minf(maxf(e.x, e.y), 0.0))
	return least
