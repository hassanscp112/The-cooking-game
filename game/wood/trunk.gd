class_name Trunk
extends StaticBody3D
## A blown down tree on two old stumps, waiting for a saw. From each end one round after the other comes off, just right for the block.
## The boughs on its middle and the wide stumps are there so that nobody takes it for something else from afar: a thin bare log on two
## slim blocks, with a saw along its top, was a rifle in the morning fog.
## What lies on the stumps stays: it would fall. Every morning the wind has brought a new one.
## Its own X runs along it, zero is its middle on the height of its heart.

const PIECE := 0.32                # how long a round is
const EACH := 4                    # rounds at each end
const STUMPS := 0.50               # half of what is never sawn off lies over them
const SEAT := 0.37                 # they stand so far from the middle
const WIDE := [[0.235, 0.190], [0.185, 0.240], [0.215, 0.200]]      # and are so thick, none like the other
const SLIMMER := 0.17              # the thick end is so much thicker than the middle, and the thin end so much thinner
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
var _boughs := MeshInstance3D.new()
var _box := CollisionShape3D.new()
var _blocks: Array[Vector3] = []
static var _leaves: ShaderMaterial
static var _shade: ShaderMaterial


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
	var stumps := MeshInstance3D.new()
	stumps.material_override = WoodPiece.paint()
	stumps.mesh = _stumps()
	add_child(stumps)
	_boughs.material_override = leaves()
	_boughs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_boughs)
	var dark := MeshInstance3D.new()
	dark.material_override = shade()
	dark.mesh = _shades()
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark.layers = 2                                           # like the ground
	add_child(dark)
	_box.shape = BoxShape3D.new()
	add_child(_box)
	for e in 2:                                               # no round rolls through them
		var x := SEAT * (e * 2 - 1)
		var can := CylinderShape3D.new()
		can.radius = WIDE[number % WIDE.size()][e]
		can.height = RISE + 0.10
		var c := CollisionShape3D.new()
		c.shape = can
		add_child(c)
		c.global_transform = Transform3D(Basis(), global_transform * Vector3(x, 0, 0) + Vector3.DOWN * (radius(x) * 0.94 + can.height * 0.5))
	draw()


## how thick it is there
func radius(x: float) -> float:
	return thick * (1.0 - SLIMMER * x / LONG * 2.0)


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


static func leaves() -> ShaderMaterial:
	if _leaves == null:
		_leaves = ShaderMaterial.new()
		_leaves.shader = load("res://look/leaf.gdshader")
		_leaves.set_shader_parameter("tile_a", load("res://assets/place/leaves.png"))
		_leaves.set_shader_parameter("sway", 0.012)
	return _leaves


static func shade() -> ShaderMaterial:
	if _shade == null:
		_shade = ShaderMaterial.new()
		_shade.shader = load("res://stations/ground.gdshader")
		_shade.set_shader_parameter("paint", load("res://stations/ground.png"))
		_shade.render_priority = -20                            # under everything else one can see through
	return _shade


func kerf(e: int, much: float) -> void:
	deep[e] = maxf(deep[e], much)
	_draw_kerf(e)


func draw() -> void:
	_skin.mesh = _mesh()
	_boughs.mesh = _bough_mesh()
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
	for e in 2:
		var p := global_transform * Vector3(SEAT * (e * 2 - 1), 0, 0)
		_blocks.append(Vector3(p.x, p.z, 0.32))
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


# ------------------------------------------------------------ what it lies on, and what still grows on it

## Two old stumps with their roots, upright, and the short ends of the boughs: one mesh, nobody ever saws these
func _stumps() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var home := global_transform.affine_inverse()
	var side := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	var along := side.cross(Vector3.DOWN)
	for e in 2:
		var x := SEAT * (e * 2 - 1)
		var wide: float = WIDE[number % WIDE.size()][e]
		var at := global_transform * Vector3(x, 0, 0)
		var top := -radius(x) * 0.94                            # the log has pressed itself in a little
		var ground := Clearing.high(Vector2(at.x, at.z)) - at.y
		var rows: Array[PackedVector3Array] = []
		var up: Array[float] = [ground - 0.14, ground + 0.02, ground + 0.09, ground + 0.20, top]
		for h: float in up:
			var row := PackedVector3Array()
			for k in N:
				var a := TAU * k / N
				var root := maxf(0.0, sin(a * 4.0 + number * 2.1 + e * 1.3)) * smoothstep(0.35, 0.9, absf(angle_difference(a, PI * 0.5)))      # its roots go out on all sides but one, there the long saw leans
				var low := exp(-maxf(0.0, h - ground) / 0.075)
				var r := wide * (1.0 + 0.04 * sin(a * 3.0 + e * 2.0 + number) + low * (0.10 + 0.42 * root * (0.7 + 0.3 * sin(a + number))))
				row.append(at + along * cos(a) * r + side * sin(a) * r + Vector3.UP * h)
			rows.append(row)
		for i in rows.size() - 1:
			for k in N:
				for c: Array in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
					var p: Vector3 = rows[c[0]][c[1] % N]
					st.set_color(Color([0.45, 0.62, 0.80, 0.92, 0.96][c[0]], 0, 0))
					st.set_uv(Timber._on(Timber.BARK, absf(fposmod(2.0 * c[1] / N + e * 0.4, 2.0) - 1.0), clampf((up[c[0]] - up[0]) / 0.5, 0.0, 1.0)))
					st.set_normal(home.basis * (Vector3(p.x - at.x, 0.0, p.z - at.z).normalized() + Vector3.UP * (0.5 if c[0] < 3 else 0.0)).normalized())
					st.add_vertex(home * p)
		var last := rows[-1]
		for k in N:
			for c: int in [-1, k, k + 1]:
				var a := TAU * c / N + number
				var q := Vector2.ZERO if c < 0 else Vector2.from_angle(a) * 0.49
				st.set_color(Color(0.62, 0, 0))                        # grey from many winters
				st.set_uv(Timber._on(Timber.END, 0.5 + q.x, 0.5 + q.y))
				st.set_normal(home.basis * Vector3.UP)
				st.add_vertex(home * (at + Vector3.UP * top if c < 0 else last[c % N]))
	return st.commit()


## the shade on the ground round both of them: without it they would seem to hover
func _shades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var home := global_transform.affine_inverse()
	for e in 2:
		var at := global_transform * Vector3(SEAT * (e * 2 - 1), 0, 0)
		var wide: float = WIDE[number % WIDE.size()][e]
		for k in N:
			for c: Array in [[0, k], [1, k], [0, k + 1], [0, k + 1], [1, k], [1, k + 1]]:
				var way := Vector2.from_angle(TAU * c[1] / N)
				var p := Vector2(at.x, at.z) + way * (wide + (0.34 if c[0] else -0.06))
				st.set_uv((Vector2(128, 400) + way * (13.0 if c[0] else 1.0)) / Vector2(512, 480))
				st.set_normal(home.basis * Vector3.UP)
				st.add_vertex(home * Vector3(p.x, Clearing.high(p) + 0.006, p.y))
	return st.commit()


## The boughs it came down with: from -X to +X a fan of them stands up, and a few hang over its sides. They stay where nobody saws.
## Each row: where on the log, how far round it comes out (0 flat to the side, 1.57 straight up), to which side, how long, how much towards the thin end
const BOUGHS := [[-0.44, 1.30, 1, 0.46, 0.25], [-0.30, 1.15, -1, 0.66, 0.55], [-0.12, 1.35, 1, 0.74, 0.70], [0.06, 1.05, -1, 0.56, 1.00],
	[-0.46, 0.10, 1, 0.42, 2.60], [-0.08, 0.35, 1, 0.38, 3.00], [-0.38, 0.30, -1, 0.46, 2.80], [-0.02, 0.05, -1, 0.40, 2.40]]

func _bough_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var luck := RandomNumberGenerator.new()
	luck.seed = log * 7 + 5
	for i in BOUGHS.size():
		var b: Array = BOUGHS[i]
		var side := float(b[2])
		var turn: float = b[1] + luck.randf_range(-0.12, 0.12)
		var x: float = b[0] + luck.randf_range(-0.03, 0.03)
		var out_ := Vector3(0, sin(turn), side * cos(turn))
		var way := (out_ + Vector3(b[4] + luck.randf_range(-0.12, 0.12), 0, 0)).normalized()
		var long: float = b[3] * luck.randf_range(0.92, 1.08)
		var across := way.cross(Vector3(luck.randf_range(-0.35, 0.35), 0.25 if turn < 0.7 else 0.0, side)).normalized()      # its leaves look to the side
		var p := Vector3(x, 0, 0) + out_ * radius(x) * 0.85
		var sheet := 0.5 if (i + log) % 2 else 0.0
		var mids: Array[Vector3] = [p]
		for j in 3:
			mids.append(mids[-1] + way * long / 3.0)
			way = (way + Vector3.DOWN * (0.22 if turn < 0.7 else 0.16) + Vector3(0, 0, side * 0.10)).normalized()
		for j in 3:
			for c: Array in [[j, 0], [j + 1, 0], [j, 1], [j, 1], [j + 1, 0], [j + 1, 1]]:
				var v: float = [0.02, 0.485][c[1]]
				st.set_color(Color(lerpf(0.55, 0.95, c[0] / 3.0), c[0] / 3.0, 0, 0.6))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(sheet + c[0] / 3.0 * 0.5, v))
				st.add_vertex(mids[c[0]] + across * long * (v * 2.0 - 0.53))
	return st.commit()
