class_name Melt
extends MeshInstance3D
## What a slice of cheese looks like once it is warm. It takes the place of the slice's own skin; the slice stays the same thing.

const FAR := [6, 1, 4, 3]        # so many rays go to each of its sides; rows of corners on what lies flat, on what hangs down, round its edge
const NEAR := [22, 3, 13, 11]    # as fine as this right before the eyes: from face to face it may not turn so far that the ink draws a line there
const FLAT := 0.3                # see net()
static var _nets := {}

var much := 0.0                  # 0 cold .. 1 hanging down in drops
var on := 0.055                  # how far the thing under it reaches
var off := Vector2.ZERO
var mid := Vector2.ZERO          # the middle of that, in the pile it belongs to
var rag := 0.0                   # how torn the edge of the patty under it is, its number, and how the pile is turned to it
var rag_seed := 0.0
var rag_way := Basis()
var drop := 0.012
var wraps := 0.0                 # so thick is the cheese between that and this slice
var thick := 0.006
var brown := 0.0
var cuts := 0
var paint_ := ShaderMaterial.new()
var _mine := Transform3D()
var _half := 0.045


## `up`: the side of the slice that is up, in its own space
func dress(o: Food, up: Vector3) -> void:
	mesh = net(FAR)
	paint_.shader = preload("res://burger/melt.gdshader")
	paint_.set_shader_parameter("paint", load(o.traits.paint))
	paint_.set_shader_parameter("seed", fposmod(o.id * 0.6180339, 1.0) * 6.283)
	material_override = paint_
	custom_aabb = AABB(Vector3(-0.09, -0.08, -0.09), Vector3(0.18, 0.12, 0.18))
	cuts = o.cuts
	turn(o, up)
	o.add_child(self)


func turn(o: Food, up: Vector3) -> void:
	var box := Frying.box_of(o)
	var h: Vector3 = box[0]
	var b: Basis = box[1].basis
	var a := 0 if absf(up.dot(b.x)) > 0.8 else 1 if absf(up.dot(b.y)) > 0.8 else 2
	var u: Vector3 = b[a] * signf(up.dot(b[a]))
	var i := (a + 1) % 3
	var x: Vector3 = b[i]
	transform = Transform3D(Basis(x, u, x.cross(u)), box[1].origin - u * h[a])
	paint_.set_shader_parameter("half_", Vector2(h[i], h[3 - a - i]))
	_mine = transform
	_half = maxf(h[i], h[3 - a - i])
	thick = h[a] * 2.0
	paint_.set_shader_parameter("thick", thick)


## `c`: where the middle of what carries it is. A slice laid far off the middle sags back towards it as it goes soft, instead of running
## out over half the table
func lie(c: Vector2, turned: Basis) -> void:
	var b := rag_way * turned * _mine.basis
	paint_.set_shader_parameter("rag_way", Vector4(b.x.x, b.x.z, b.z.x, b.z.z))
	var sags := (c - c.limit_length(maxf(0.010, on + 0.028 - 1.33 * _half))) * smoothstep(0.1, 0.7, much)
	off = c - sags
	transform = _mine.translated_local(Vector3(sags.x, 0, sags.y))


## all of it, for a friend who comes late: also for a slice that has fallen off and lies there as it was
func pack() -> Array:
	return [_mine.basis.y, much, on, mid, wraps, drop, rag, rag_seed, rag_way, off, transform]


static func from(o: Food, w: Array) -> Melt:
	var m := Melt.new()
	m.dress(o, w[0])
	m.much = w[1]
	m.on = w[2]
	m.mid = w[3]
	m.wraps = w[4]
	m.drop = w[5]
	m.rag = w[6]
	m.rag_seed = w[7]
	m.rag_way = w[8]
	m.off = w[9]
	m.transform = w[10]
	m.show_it()
	return m


## so thick it is now, where it lies: as fat() in the shader
func tall() -> float:
	return thick * lerpf(1.0, 0.62, smoothstep(0.05, 0.8, much))


func show_it() -> void:
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 9.0
	if far < 0.8 or far > 1.0:
		mesh = net(NEAR if far < 0.8 else FAR)
	paint_.set_shader_parameter("melt", much)
	paint_.set_shader_parameter("reach", on)
	paint_.set_shader_parameter("rag", rag)
	paint_.set_shader_parameter("rag_seed", rag_seed)
	paint_.set_shader_parameter("off", off)
	paint_.set_shader_parameter("drop", drop)
	paint_.set_shader_parameter("wraps", wraps)
	paint_.set_shader_parameter("brown", brown)


## Not squares but rays, from over the middle of what it lies on out to its edge: so every row of corners runs along the bend and none across it,
## and it hangs down without a kink. UV: where the ray meets the edge of the slice, -1..1 as 0..1. UV2.x: how far along the ray, up to FLAT it
## lies, beyond it hangs. UV2.y: 0 its top, 1 its underside, in between how far round its edge
static func net(fine: Array) -> ArrayMesh:
	if _nets.has(fine):
		return _nets[fine]
	var rays: int = fine[0]
	var lies: int = fine[1]
	var hangs: int = fine[2]
	var rolls: int = fine[3]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var ends := PackedVector2Array()                           # once round the edge, closer together at the corners
	for side in 4:
		for i in rays:
			var x := lerpf(-cos(PI * i / rays), i * 2.0 / rays - 1.0, 0.5)
			ends.append([Vector2(x, -1), Vector2(1, x), Vector2(-x, 1), Vector2(-1, -x)][side])
	var many := ends.size()
	var row := func(along: float, round_: float) -> int:       # one place on every ray
		var from := v.size()
		for e in ends:
			var up := cos(round_ * PI)
			v.append(Vector3(e.x * along * 0.045, 0.003 + 0.003 * up, e.y * along * 0.045))
			n.append(Vector3(0, 1, 0) * signf(up) if absf(up) > 0.99 else Vector3(e.x, up, e.y).normalized())
			uv.append(e * 0.5 + Vector2.ONE * 0.5)
			uv2.append(Vector2(along, round_))
		return from
	var rows := PackedInt32Array()                             # over the top to the edge, round it and back underneath
	for k in lies:
		rows.append(row.call(FLAT * k / lies, 0.0))
	for k in hangs + 1:
		rows.append(row.call(FLAT + (1.0 - FLAT) * k / hangs, 0.0))
	for k in rolls:
		rows.append(row.call(1.0, (k + 1.0) / (rolls + 1.0)))
	for k in range(hangs, -1, -2):
		rows.append(row.call(FLAT + (1.0 - FLAT) * k / hangs, 1.0))
	rows.append(row.call(0.0, 1.0))
	for k in rows.size() - 1:
		var a := rows[k]
		var b := rows[k + 1]
		for i in many:
			var j := (i + 1) % many
			if k > 0:
				idx.append_array([a + j, a + i, b + i])
			if k < rows.size() - 2:
				idx.append_array([a + j, b + i, b + j])
			if k == 0:
				idx.append_array([a + i, b + i, b + j])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_TEX_UV] = uv
	m[Mesh.ARRAY_TEX_UV2] = uv2
	m[Mesh.ARRAY_INDEX] = idx
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	_nets[fine] = made
	return made
