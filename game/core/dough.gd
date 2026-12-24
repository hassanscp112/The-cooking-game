class_name Dough
extends Item
## A lump that keeps its shape. It is a round net of little columns; every column always holds the same amount
## of dough, so what you press away here has to go there, and a wider lump is a thinner lump.
## In co-op only the presses are sent. Everyone's dough does the same thing with them.

const RINGS := 11
const SPOKES := 30
const N := 1 + RINGS * SPOKES
const MARKS := 72                # size of the picture that remembers finger marks
const THIN := 0.006
const HANG := 1.3
const ROUND := 0.085            # a new lump, metres
const HIGH := 0.055

var x := PackedFloat32Array()
var z := PackedFloat32Array()
var h := PackedFloat32Array()    # height of each column
var v := PackedFloat32Array()    # dough in each column, never changes in total
var radius := ROUND
var tall := HIGH
var presses := 0                 # how many presses this lump has had: friends compare this

var _mesh := ArrayMesh.new()
var _marks := PackedByteArray()
var _marks_tex: ImageTexture
var _marks_img: Image
var _fade := 0
var _body: CylinderShape3D
var _body_at: CollisionShape3D
var _calm := 0                   # settling steps left
var _dirty := true
var _mat: ShaderMaterial
var _sag := 0.0
var _uv := PackedVector2Array()
var _index := PackedInt32Array()


func _dress() -> void:
	card = {model = "", mass = 0.8, sound = "soft", solid = [{can = 0.0, to_y = 0.045, r = 0.09}], grips = [{rim = 0.09, y = 0.030}], room = 0.03}
	for a in [x, z, h, v]:
		a.resize(N)
	_shape()
	_make_index()
	_marks.resize(MARKS * MARKS)
	_marks_img = Image.create_from_data(MARKS, MARKS, false, Image.FORMAT_L8, _marks)
	_marks_tex = ImageTexture.create_from_image(_marks_img)
	skin = MeshInstance3D.new()
	skin.mesh = _mesh
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://look/dough.gdshader")
	_mat.set_shader_parameter("paint", load("res://assets/food/dough.png"))
	_mat.set_shader_parameter("marks", _marks_tex)
	_mat.set_shader_parameter("hang", HANG)
	skin.material_override = _mat
	add_child(skin)
	_body = CylinderShape3D.new()
	_body.margin = 0.002
	_body_at = CollisionShape3D.new()
	_body_at.shape = _body
	add_child(_body_at)
	_new_body()
	_draw()


## the lump as it comes from the kneading trough
func _shape() -> void:
	var i := 0
	_uv.resize(N)
	for r in RINGS + 1:
		for s in (1 if r == 0 else SPOKES):
			var q := float(r) / RINGS
			var a := TAU * (s + 0.5 * (r % 2)) / SPOKES
			var wob := 1.0 + 0.035 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 5.0)      # nobody shapes a perfect circle
			x[i] = cos(a) * q * ROUND * wob
			z[i] = sin(a) * q * ROUND * wob
			h[i] = HIGH * pow(maxf(1.0 - pow(q * 0.97, 3.2), 0.0), 0.5) + 0.004
			_uv[i] = Vector2(0.5 + cos(a) * q * 0.485, 0.5 + sin(a) * q * 0.485)
			i += 1
	var ar := _areas()
	for k in N:
		v[k] = h[k] * ar[k]


func fresh() -> void:
	_shape()
	_marks.fill(0)
	_marks_new = true
	presses = 0
	_new_body()
	_dirty = true


# ------------------------------------------------------------ the net

static func _id(ring: int, spoke: int) -> int:
	return 0 if ring == 0 else 1 + (ring - 1) * SPOKES + posmod(spoke, SPOKES)


## floor area that belongs to every column
func _areas() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(N)
	for s in SPOKES:
		var b := 1 + s
		var c := 1 + (s + 1) % SPOKES
		var t := absf((x[b] - x[0]) * (z[c] - z[0]) - (x[c] - x[0]) * (z[b] - z[0])) / 6.0
		a[0] += t
		a[b] += t
		a[c] += t
	for r in range(1, RINGS):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			var i := o + s
			var j := o + s2
			var k := i + SPOKES
			var l := j + SPOKES
			var t := absf((x[l] - x[i]) * (z[k] - z[j]) - (x[k] - x[j]) * (z[l] - z[i])) * 0.125
			a[i] += t
			a[j] += t
			a[k] += t
			a[l] += t
	for i in N:
		a[i] = maxf(a[i], 1e-7)
	return a


## one press: points is a list of [x, z, bottom, radius] in the dough's own space
func press(points: Array) -> void:
	presses += 1
	for p in points:
		var px: float = p[0]
		var pz: float = p[1]
		var low := maxf(p[2], THIN)
		var r: float = p[3]
		var here := height(px, pz)
		var over := here - low
		if over <= 0.0004:
			continue
		# how much this bit widens now. Thin dough gives less and less
		var give := minf(over / here, 0.12) * 0.42 * smoothstep(THIN, 0.030, here)
		var far := r * 5.0
		for i in N:
			var dx := x[i] - px
			if dx > far or dx < -far:
				continue
			var dz := z[i] - pz
			var d := sqrt(dx * dx + dz * dz)
			if d < 0.0001 or d > far:
				continue
			var f := give * (1.0 if d < r else pow(r / d, 2.35))
			x[i] += dx * f
			z[i] += dz * f
		_mark(px, pz, r, clampf(over * 60.0, 0.2, 1.0))
	_level(0.05)
	_dirty = true
	_calm = 40


## heights follow from the areas; tall columns lean on their neighbours a little
func _level(flow: float) -> void:
	var a := _areas()
	for i in N:
		h[i] = v[i] / a[i]
	for r in range(1, RINGS + 1):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var i := o + s
			var side := o + (s + 1) % SPOKES
			_trade(i, side, a, flow)
			_trade(i, 0 if r == 1 else i - SPOKES, a, flow * (1.0 if r < RINGS else 0.35))


func _trade(i: int, j: int, a: PackedFloat32Array, flow: float) -> void:
	var dh := h[i] - h[j]
	var dx := x[i] - x[j]
	var dz := z[i] - z[j]
	var steep := absf(dh) - 0.75 * sqrt(dx * dx + dz * dz)      # soft food can't stand up like a wall
	var move := dh * flow * minf(a[i], a[j])
	if steep > 0.0:
		move += signf(dh) * steep * 0.24 * minf(a[i], a[j])
	v[i] -= move
	v[j] += move
	h[i] = v[i] / a[i]
	h[j] = v[j] / a[j]


## height above the board at a point, 0 outside
func height(px: float, pz: float) -> float:
	var best := 9.0
	var s := 0.0
	var w := 0.0
	for i in N:
		var dx := x[i] - px
		if dx > 0.02 or dx < -0.02:
			continue
		var d := dx * dx + (z[i] - pz) * (z[i] - pz)
		if d < best:
			best = d
		if d < 0.0004:
			var k := 1.0 / (d + 0.000004)
			s += h[i] * k
			w += k
	return s / w if best < 0.0003 else 0.0


func amount() -> float:
	var t := 0.0
	for k in v:
		t += k
	return t


# ------------------------------------------------------------ for the hands

func press_here(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x, q.z).length() < radius * 0.74 and holders.is_empty() and global_basis.y.y > 0.8


func top_at(p: Vector3) -> float:
	var q := global_transform.affine_inverse() * p
	return global_position.y + maxf(height(q.x, q.z), THIN)


func floor_y() -> float:
	return global_position.y + THIN


## called every physics tick for hands that lean on something
func feel(points: Array) -> void:
	var inv := global_transform.affine_inverse()
	var out := []
	for p in points:
		var q: Vector3 = inv * (p[0] as Vector3)
		var low := q.y - float(p[1])
		var top := height(q.x, q.z)
		if top > 0.0 and top - low > 0.0008:
			out.append([snappedf(q.x, 0.0005), snappedf(q.z, 0.0005), snappedf(low, 0.0005), p[1]])
	if out:
		kitchen.press(self, out)


## held by its edge it hangs down, so its lowest point is lower than it lies
func tip() -> Vector3:
	return Vector3(0, -HANG * pow(1.85 * radius, 2.0) * _sag, 0) if holders else Vector3.ZERO


func wide() -> float:
	return radius


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return Grips.best({grips = [{rim = radius * 0.97, y = maxf(0.030, tall * 0.5)}]}, side, near, arm)


func _physics_process(dt: float) -> void:
	super(dt)
	if _calm > 0 and holders.is_empty():
		_calm -= 1
		if _calm % 3 == 0:                                   # it springs back a little, then rests
			_level(0.035 if _calm > 20 else 0.012)
			_dirty = true
		if _calm == 0:
			_new_body()


func _process(dt: float) -> void:
	var want := 1.0 if holders else 0.0
	if absf(_sag - want) > 0.001:
		_sag = lerpf(_sag, want, 1.0 - exp(-6.0 * dt))
		_mat.set_shader_parameter("sag", _sag)
		if holders:
			_mat.set_shader_parameter("held_at", holders[0].grip.origin)
	if _dirty:
		_dirty = false
		_draw()
	_fade_marks()


func _new_body() -> void:
	var r := 0.0
	var t := 0.0
	for s in SPOKES:
		var i := N - SPOKES + s
		r += sqrt(x[i] * x[i] + z[i] * z[i])
	for i in N - SPOKES * 2:
		t += h[i]
	radius = r / SPOKES
	tall = t / (N - SPOKES * 2)
	_body.radius = radius * 0.95
	_body.height = maxf(tall, 0.008)
	_body_at.position.y = _body.height * 0.5
	card.solid = [{can = 0.0, to_y = tall, r = radius}]
	card.room = maxf(0.02, tall * 0.5)


# ------------------------------------------------------------ drawing

func _make_index() -> void:
	for s in SPOKES:
		_index.append_array([0, 1 + s, 1 + (s + 1) % SPOKES])
	for r in range(1, RINGS + 2):                            # two more rings: the round side and the foot
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			_index.append_array([o + s, o + SPOKES + s, o + SPOKES + s2, o + s, o + SPOKES + s2, o + s2])


func _draw() -> void:
	var total := N + SPOKES * 2
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := _uv.duplicate()
	p.resize(total)
	n.resize(total)
	uv.resize(total)
	for i in N:
		p[i] = Vector3(x[i], h[i], z[i])
	for s in SPOKES:
		var i := N - SPOKES + s
		var d := Vector3(x[i], 0, z[i]).normalized()
		p[N + s] = Vector3(x[i], h[i] * 0.42, z[i]) + d * h[i] * 0.42
		p[N + SPOKES + s] = Vector3(x[i], 0.0, z[i]) + d * h[i] * 0.12
		uv[N + s] = uv[i]
		uv[N + SPOKES + s] = uv[i]
	n[0] = Vector3.UP
	for r in range(1, RINGS + 3):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var i := o + s
			var inner := p[0] if r == 1 else p[i - SPOKES]
			var outer := p[i + SPOKES] if r < RINGS + 2 else p[i] + Vector3(0, -0.01, 0)
			var a := p[o + (s + 1) % SPOKES] - p[o + posmod(s - 1, SPOKES)]
			n[i] = a.cross(outer - inner).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = _index
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## finger marks live on the dough's own skin, so they travel and stretch with it
func _mark(px: float, pz: float, r: float, deep: float) -> void:
	var best := 9.0
	var at := 0
	for i in N:
		var d := (x[i] - px) * (x[i] - px) + (z[i] - pz) * (z[i] - pz)
		if d < best:
			best = d
			at = i
	var c := _uv[at] * MARKS
	var size := r / maxf(radius, 0.03) * 0.5 * MARKS * (1.0 if r < 0.02 else 0.6)
	var amount_ := 250.0 * deep * (1.0 if r < 0.02 else 0.12)
	var k := int(ceil(size)) + 1
	for yy in range(maxi(0, int(c.y) - k), mini(MARKS, int(c.y) + k + 1)):
		for xx in range(maxi(0, int(c.x) - k), mini(MARKS, int(c.x) + k + 1)):
			var d := Vector2(xx + 0.5 - c.x, yy + 0.5 - c.y).length() / size
			if d < 1.0:
				var j := yy * MARKS + xx
				_marks[j] = maxi(_marks[j], int(amount_ * (1.0 - d * d)))
	_marks_new = true


var _marks_new := false


func _fade_marks() -> void:
	# a few rows each frame, so it never costs much
	if _calm > 0 or _marks_new:
		var row := _fade * MARKS
		for j in range(row, row + MARKS * 2):
			if _marks[j] > 120:                               # shallow marks stay
				_marks[j] -= 2
		_fade = (_fade + 2) % MARKS
		_marks_img.set_data(MARKS, MARKS, false, Image.FORMAT_L8, _marks)
		_marks_tex.update(_marks_img)
		_marks_new = _calm > 0


# ------------------------------------------------------------ for friends who join later, or drift apart

func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_32(presses)
	b.put_u8(_calm)
	for i in N:
		b.put_half(x[i])
		b.put_half(z[i])
		b.put_float(v[i])
	b.put_data(_marks.compress(FileAccess.COMPRESSION_ZSTD))
	return b.data_array


func unpack(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	presses = b.get_32()
	var calm := b.get_u8()
	for i in N:
		x[i] = b.get_half()
		z[i] = b.get_half()
		v[i] = b.get_float()
	var m := data.slice(b.get_position()).decompress(MARKS * MARKS, FileAccess.COMPRESSION_ZSTD)
	if m.size() == MARKS * MARKS:
		_marks = m
		_marks_new = true
	var a := _areas()
	for i in N:
		h[i] = v[i] / a[i]
	_new_body()
	_dirty = true
	_calm = maxi(calm, 2)
