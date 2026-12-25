class_name Trunk
extends StaticBody3D
## A blown down tree on two stumps, waiting for a saw. From each end one round after the other comes off, just right for the block.
## What lies on the stumps stays: it would fall. Every morning the wind has brought a new one.
## Its own X runs along it, zero is its middle on the height of its heart.

const PIECE := 0.32                # how long a round is
const EACH := 4                    # rounds at each end
const STUMPS := 0.50               # they stand so far from the middle
const LONG := (STUMPS + 0.14 + EACH * PIECE) * 2.0
const RISE := 0.36                 # how high the stumps are
const N := 14

var kitchen: Kitchen
var number := 0
var log := 5000
var thick := 0.098
var off: Array[int] = [0, 0]                  # rounds that are gone from the -X end and from the +X end
var deep: Array[float] = [0.0, 0.0]             # how far the saw has come at each end, metres from the top
var pulled := -9.0                 # when somebody last sawed here, seconds
var _skin := MeshInstance3D.new()
var _kerf: Array[MeshInstance3D] = []
var _box := CollisionShape3D.new()
var _blocks: Array[Vector3] = []


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_skin.material_override = WoodPiece.paint()
	_skin.basis = Basis(Vector3.BACK, -PI * 0.5)
	add_child(_skin)
	for e in 2:
		var k := MeshInstance3D.new()
		k.material_override = WoodPiece.paint()
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.basis = _skin.basis
		add_child(k)
		_kerf.append(k)
		var stump := Timber.whole(log + 60 + e, 0.150, RISE + 0.12)
		var s := MeshInstance3D.new()
		s.mesh = stump.mesh(Vector2.ZERO)
		s.material_override = WoodPiece.paint()
		s.top_level = true
		add_child(s)
		s.global_transform = Transform3D(Basis(), global_transform * Vector3(STUMPS * (e * 2 - 1), 0, 0) + Vector3.DOWN * (thick * 0.94 + stump.half))
	_box.shape = BoxShape3D.new()
	add_child(_box)
	draw()


## how thick it is there
func radius(x: float) -> float:
	return thick * (1.0 - 0.07 * x / LONG * 2.0)


func from() -> float:
	return -LONG * 0.5 + off[0] * PIECE


func to() -> float:
	return LONG * 0.5 - off[1] * PIECE


## the end nearest to this place that still has a round to give, or -1
func end_at(p: Vector3) -> int:
	var e := 1 if to_local(p).x > 0.0 else 0
	return e if off[e] < EACH else 1 - e if off[1 - e] < EACH else -1


## where the saw goes in at this end
func cut_at(e: int) -> float:
	return to() - PIECE if e else from() + PIECE


func whole() -> Timber:
	return Timber.whole(log, thick, LONG)


## the round that comes off next at this end, and where it is
func next(e: int) -> Timber:
	return Timber.whole(log + e * 8 + off[e], radius(cut_at(e)), PIECE - 0.004)


func next_place(e: int) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(cut_at(e) + (0.5 if e else -0.5) * PIECE, 0, 0))


func sawn(e: int) -> void:
	off[e] += 1
	deep[e] = 0.0
	draw()


func fresh(n: int) -> void:
	log = 5000 + n * 101 % 900 + number * 17
	off = [0, 0]
	deep = [0.0, 0.0]
	draw()


func kerf(e: int, much: float) -> void:
	deep[e] = maxf(deep[e], much)
	_draw_kerf(e)


func draw() -> void:
	_skin.mesh = _mesh()
	for e in 2:
		_draw_kerf(e)
	var a := from()
	var b := to()
	(_box.shape as BoxShape3D).size = Vector3(b - a, thick * 2.0, thick * 2.0)
	_box.position.x = (a + b) * 0.5
	if kitchen == null:
		return
	for o in _blocks:
		kitchen.blocks.erase(o)
	_blocks.clear()
	for i in 9:                                               # nobody walks through it
		var x := lerpf(a + 0.1, b - 0.1, i / 8.0)
		var p := global_transform * Vector3(x, 0, 0)
		_blocks.append(Vector3(p.x, p.z, 0.20))
	kitchen.blocks.append_array(_blocks)


func _mesh() -> ArrayMesh:
	var t := whole()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var a := from()
	var b := to()
	var rows := maxi(2, ceili((b - a) / 0.17))
	for r in rows + 1:
		var y := lerpf(b, a, float(r) / rows)
		var slim := radius(y) / thick
		for k in N + 1:
			var p := t.out[k % N] * slim
			p += t._bump(p, y)
			v.append(Vector3(p.x, y, p.y))
			n.append(Vector3(p.x, 0, p.y).normalized())
			uv.append(Timber._on(Timber.BARK, float(k) / N, absf(fposmod(y / 0.34, 2.0) - 1.0)))
			col.append(Color(0.94 if r > 0 and r < rows else 0.82, 0, 0))
	for r in rows:
		for k in N:
			var o := r * (N + 1) + k
			var w := o + N + 1
			ix.append_array([o, w, o + 1, o + 1, w, w + 1])
	for e in 2:
		var y := a if e == 0 else b
		var up := -1.0 if e == 0 else 1.0
		var ring := 0 if e else rows * (N + 1)
		var first := v.size()
		v.append(Vector3(0, y, 0))
		n.append(Vector3(0, up, 0))
		uv.append(Timber._on(Timber.END, 0.5, 0.5))
		col.append(Color(1, 1, 0))
		for k in N + 1:
			v.append(v[ring + k])
			n.append(Vector3(0, up, 0))
			var q := Vector2.from_angle(TAU * k / N + log) * 0.47
			uv.append(Timber._on(Timber.END, 0.5 + q.x, 0.5 + q.y))
			col.append(Color(1, 1, 0))
		for k in N:
			ix.append_array([first, first + 1 + k, first + 2 + k] if e else [first, first + 2 + k, first + 1 + k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## the slit: a dark line round the top, as far down as the saw has come
func _draw_kerf(e: int) -> void:
	var k := _kerf[e]
	k.visible = deep[e] > 0.002 and off[e] < EACH
	if not k.visible:
		return
	var y := cut_at(e)
	var r := radius(y)
	var half := acos(clampf(1.0 - deep[e] / r, -1.0, 1.0))
	var t := whole()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.16, 0, 0))
	st.set_uv(Timber._on(Timber.FACE, 0.3, 0.3))
	var steps := 12
	var pts: Array[Vector2] = []
	for i in steps + 1:
		var a := PI + lerpf(-half, half, float(i) / steps)          # -X in the shape's space is up in the world
		var p := Vector2.from_angle(a) * t.rim(a) * r / thick
		pts.append((p + t._bump(p, y)) * 1.02)
	for i in steps:
		for c: Array in [[i, 0.0035], [i + 1, 0.0035], [i, -0.0035], [i + 1, 0.0035], [i + 1, -0.0035], [i, -0.0035]]:
			var p := pts[c[0]]
			st.set_normal(Vector3(p.x, 0, p.y).normalized())
			st.add_vertex(Vector3(p.x, y + c[1], p.y))
	k.mesh = st.commit()


func pack() -> Array:
	return [log, off.duplicate(), deep.duplicate()]


func unpack(w: Array) -> void:
	log = w[0]
	off.assign(w[1])
	deep.assign(w[2])
	draw()
