class_name Throng
extends Node3D
## Many of one kind (trees, stones, tufts of grass), sorted into squares. The squares near the eye get the fine shape, those behind them a plainer one,
## and the far ones only a picture (lands/sprite.gdshader). Nothing is drawn that lies behind one's back.

const ONLY_MIRROR := 1 << 11
const ROW := 20                                              # numbers for each: three rows of its place, a colour that stays white (without it this renderer reads rubbish), four for luck and its picture
var _cells := []                                             # [middle, how far it reaches, rows, middle of its square on the map]
var _cell := 0.0
var _until: Array = []                                       # how far each fineness goes
var _many: Array = []                                        # what draws each fineness: [node, multimesh] pairs
var _at := Vector3.INF
var _way := Vector3.ZERO
var _fov := 0.0
var _parts := 0


func set_up(told: Dictionary, rows: PackedFloat32Array, kinds: Dictionary, mat: Callable, mirrored: Array) -> void:
	name = told.name
	_until = told.until
	_cell = told.get("cell", 0.0)
	for c: Array in told.cells:                              # x, y, z, reach, first, many
		_cells.append([Vector3(c[0], c[1], c[2]), float(c[3]), rows.slice(int(c[4]) * ROW, int(c[4] + c[5]) * ROW),
				(Vector2(floorf(c[0] / _cell), floorf(c[2] / _cell)) + Vector2(0.5, 0.5)) * _cell if _cell > 0.0 else Vector2.ZERO])
	for l: Array in told.lods:
		var pieces := []
		for part: String in l:
			var paint: String = told.paint if part == "sprite" else kinds[part][1]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = _quad() if part == "sprite" else kinds[part][0]
			mm.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = mat.call(paint)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.layers = 2
			if mirrored.has(paint):
				n.layers |= Mirror.LAYER
			add_child(n)
			pieces.append([n, mm])
		_many.append(pieces)


static func _quad() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## sorts them anew when the eye has moved or turned
func see(cam: Camera3D) -> void:
	var p := cam.global_position
	var w := -cam.global_basis.z
	if p.distance_to(_at) < 2.5 and w.dot(_way) > 0.99 and absf(cam.fov - _fov) < 1.0:
		return
	_at = p
	_way = w
	_fov = cam.fov
	var half := deg_to_rad(cam.fov) * 0.5
	var wide := atan(tan(half) * 1.7778) + 0.20
	var got: Array[PackedFloat32Array] = []
	for l in _many:
		got.append(PackedFloat32Array())
	for c: Array in _cells:
		var to: Vector3 = c[0] - p
		var d := to.length()
		var near: float = d - c[1]
		if near > 0.0 and w.angle_to(to) > wide + asin(minf(c[1] / d, 1.0)):
			continue
		if _cell > 0.0:                                        # by the square and not by who stands in it: a tree's shape and its picture may be two crowds, and one must begin where the other ends
			near = maxf(Vector2(p.x, p.z).distance_to(c[3]) - _cell * 0.71, absf(to.y) - 40.0)
		for i in _until.size():
			if near < _until[i]:
				got[i].append_array(c[2])
				break
	for i in _many.size():
		for one: Array in _many[i]:
			one[0].visible = got[i].size() > 0                   # with none of them it would still draw its shape once
			one[1].instance_count = got[i].size() / ROW
			if got[i].size():
				one[1].buffer = got[i]
