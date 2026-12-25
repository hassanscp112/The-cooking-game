class_name FlourDust
extends MeshInstance3D
## The flour that lies on the board of the bakery's table, as one thin picture over it. What rolls or lies there takes some of it along.

const W := 72                    # squares along the table, 2 cm each
const D := 36
const MOST := 1.0

var lies := PackedFloat32Array()        # 0 bare wood .. 1 white
var table: Table
var _img := Image.create(W, D, false, Image.FORMAT_R8)
var _tex: ImageTexture
var _dirty := true


func _init(on: Table) -> void:
	table = on
	lies.resize(W * D)
	_tex = ImageTexture.create_from_image(_img)
	var q := PlaneMesh.new()
	q.size = table.half * 2.0
	mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://dough/flour_dust.gdshader")
	m.set_shader_parameter("lies", _tex)
	m.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, table.turn), Vector3(table.at.x, table.top + 0.0008, table.at.y))


func _square(p: Vector2) -> Vector2:
	return (p / table.half * 0.5 + Vector2(0.5, 0.5)) * Vector2(W, D) - Vector2(0.5, 0.5)


## so many grams fall here, by the table's own middle and sides
func put(p: Vector2, grams: float, wide := 0.078) -> void:
	var c := _square(p)
	var r := wide / (table.half.x * 2.0 / W)
	for z in range(maxi(0, floori(c.y - r * 2.0)), mini(D, ceili(c.y + r * 2.0) + 1)):
		for x in range(maxi(0, floori(c.x - r * 2.0)), mini(W, ceili(c.x + r * 2.0) + 1)):
			var d := (Vector2(x, z) - c).length_squared() / (r * r)
			lies[z * W + x] = minf(MOST, lies[z * W + x] + grams * 0.10 * exp(-d))
	_dirty = true


## how much lies round here, and `share` of it goes away
func take(p: Vector2, r: float, share := 0.0) -> float:
	var c := _square(p)
	var k := r / (table.half.x * 2.0 / W)
	var sum := 0.0
	var n := 0
	for z in range(maxi(0, floori(c.y - k)), mini(D, ceili(c.y + k) + 1)):
		for x in range(maxi(0, floori(c.x - k)), mini(W, ceili(c.x + k) + 1)):
			if (Vector2(x, z) - c).length_squared() <= k * k + 0.5:
				sum += lies[z * W + x]
				n += 1
				if share > 0.0 and lies[z * W + x] > 0.0:
					lies[z * W + x] *= 1.0 - share
					_dirty = true
	return sum / maxi(n, 1)


func clear() -> void:
	lies.fill(0.0)
	_dirty = true


func _process(_dt: float) -> void:
	if not _dirty:
		return
	_dirty = false
	var b := PackedByteArray()
	b.resize(W * D)
	var any := false
	for i in W * D:
		b[i] = int(minf(lies[i], 1.0) * 255.0)
		any = any or b[i] > 4
	visible = any
	_img.set_data(W, D, false, Image.FORMAT_R8, b)
	_tex.update(_img)


func pack() -> PackedByteArray:
	return _img.get_data().compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	var b := data.decompress(W * D, FileAccess.COMPRESSION_ZSTD)
	if b.size() == W * D:
		for i in W * D:
			lies[i] = b[i] / 255.0
		_dirty = true
