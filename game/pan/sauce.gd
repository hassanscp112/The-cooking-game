class_name PanSauce
extends MeshInstance3D
## What has fallen apart in the pan: tomatoes that melted, mashed potato, soft onions. It is thick, so it has a shape of its own: it lies where the
## food melted, creeps apart as long as it is runny, keeps the track of the turner when it has boiled down, and slides to the low side of a tipped pan.
##
## A small field of heights over the inside of the pan. How much there is stands in the pan's Brew and is the same for everybody (Skillet.sauce);
## where it lies everybody works out alone, from the food and the turner they see. It costs nothing while nothing moves in it.

const N := 30                    # squares from side to side
const STEP := 1.0 / 30.0
const MOST := 0.016              # metres: as high as it gets in the picture
const WELLS := 6                 # so many eggs at most lie in a hollow of their own
const HIGH := 1.35               # a little more than there is, or nobody sees it

static var _nets := {}

var ml := 0.0                    # how much of it lies there
var mat := ShaderMaterial.new()
var _t: Tumble
var _h := PackedFloat32Array()   # metres
var _floor := PackedFloat32Array()
var _in := PackedInt32Array()    # the squares inside the pan
var _cell := 0.01
var _from: Array[Vector4] = []   # where it came out of the food since the last look: x, z, how wide, how much
var _wait := 0.0
var _still := 0.0                # seconds without moving
var _img: Image
var _tex: ImageTexture
var _seen := PackedByteArray()
var _was := Vector2(-9, -9)
var _dark := 0.0
var _hollows := 0


func _init(t: Tumble) -> void:
	_t = t
	_cell = t.brim.x * 2.0 / N
	_h.resize(N * N)
	_floor.resize(N * N)
	_seen.resize(N * N)
	for j in N:
		for i in N:
			var p := _place(i, j)
			var r := p.length()
			_floor[j * N + i] = t.ground(minf(r, t.brim.x)).x
			if r < t.brim.x - _cell * 0.35 and i > 0 and j > 0 and i < N - 1 and j < N - 1:
				_in.append(j * N + i)
	_img = Image.create_from_data(N, N, false, Image.FORMAT_L8, _seen)
	_tex = ImageTexture.create_from_image(_img)
	if not _nets.has(t.brim):
		_nets[t.brim] = _net(t)
	mesh = _nets[t.brim]
	mat.shader = preload("res://pan/sauce.gdshader")
	mat.set_shader_parameter("heights", _tex)
	mat.set_shader_parameter("most", MOST)
	mat.set_shader_parameter("wide", t.brim.x)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false


func _place(i: int, j: int) -> Vector2:
	return Vector2((i + 0.5) * _cell - _t.brim.x, (j + 0.5) * _cell - _t.brim.x)


static func _net(t: Tumble) -> ArrayMesh:
	const M := 46
	var v := PackedVector3Array()
	var at := {}
	var idx := PackedInt32Array()
	var s := t.brim.x * 2.0 / M
	for j in M + 1:
		for i in M + 1:
			var p := Vector2(i * s - t.brim.x, j * s - t.brim.x)
			if p.length() < t.brim.x + s * 0.5:
				p = p.limit_length(t.brim.x - 0.001)
				at[Vector2i(i, j)] = v.size()
				v.append(Vector3(p.x, t.ground(p.length()).x, p.y))
	for j in M:
		for i in M:
			var q := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]
			if q.all(func(c: Vector2i) -> bool: return at.has(c)):
				idx.append_array([at[q[0]], at[q[1]], at[q[2]], at[q[1]], at[q[3]], at[q[2]]])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	var far := t.brim.x + 0.01
	out.custom_aabb = AABB(Vector3(-far, -0.01, -far), Vector3(far * 2.0, t.brim.y + 0.04, far * 2.0))
	return out


## food melts here: a place in the pan, how wide the piece is, how much of it (only how much against the others counts)
func feed(at: Vector2, wide: float, much: float) -> void:
	for i in _from.size():
		if Vector2(_from[i].x, _from[i].y).distance_to(at) < 0.012:
			_from[i].w += much
			return
	if _from.size() < 40:
		_from.append(Vector4(at.x, at.y, wide, much))


## where eggs lie on it: x, z, how wide, and how high over the iron their underside is. It never comes up through them
func wells(at: PackedVector4Array) -> void:
	if at.is_empty() and _hollows == 0:
		return
	_hollows = at.size()
	at.resize(WELLS)
	mat.set_shader_parameter("wells", at)
	mat.set_shader_parameter("hollows", _hollows)


## how deep it is at this place in the pan, metres
func depth(x: float, z: float) -> float:
	if ml <= 0.0:
		return 0.0
	var i := clampi(int((x + _t.brim.x) / _cell), 0, N - 1)
	var j := clampi(int((z + _t.brim.x) / _cell), 0, N - 1)
	return _h[j * N + i]


func empty_out() -> void:
	_h.fill(0.0)
	_from.clear()
	ml = 0.0
	visible = false


## something flat goes through it and takes along what is in its way. `at`: where it is in the pan, `way`: metres it moved, `half`: half its size
func plough(at: Transform2D, way: Vector2, half: Vector2, much := 0.85) -> void:
	var far := way.length()
	if ml <= 0.0 or far < 0.0004:
		return
	var dir := way / far
	var back := at.affine_inverse()
	var d := back.basis_xform(dir)
	var out_ := minf(half.x / maxf(absf(d.x), 0.05), half.y / maxf(absf(d.y), 0.05))
	var reach := half.length() + _cell
	var i0 := clampi(int((at.origin.x - reach + _t.brim.x) / _cell), 1, N - 2)
	var i1 := clampi(int((at.origin.x + reach + _t.brim.x) / _cell), 1, N - 2)
	var j0 := clampi(int((at.origin.y - reach + _t.brim.x) / _cell), 1, N - 2)
	var j1 := clampi(int((at.origin.y + reach + _t.brim.x) / _cell), 1, N - 2)
	var moved := false
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * N + i
			if _h[k] <= 0.00005:
				continue
			var p := _place(i, j)
			var l := back * p
			if absf(l.x) > half.x or absf(l.y) > half.y:
				continue
			var along := (p - at.origin).dot(dir)
			var side := (p - at.origin).dot(Vector2(-dir.y, dir.x))
			var go := p + dir * (out_ - along + _cell * 0.6) + Vector2(-dir.y, dir.x) * side * 0.45      # ahead of it, and a little to its sides
			var wall := _t.plain + _cell * 0.5
			if go.length() > wall:                               # where the wall begins it goes round the blade and comes back behind it
				go = p - dir * (out_ + along) * 0.7 + Vector2(-dir.y, dir.x) * (signf(side) if side != 0.0 else 1.0) * half.x * 0.9
				go = go.limit_length(wall)
			var some := (_h[k] - 0.0006) * minf(much, 0.25 + far / _cell * 0.7)      # a film of it always stays
			if some <= 0.0:
				continue
			var to := clampi(int((go.y + _t.brim.x) / _cell), 1, N - 2) * N + clampi(int((go.x + _t.brim.x) / _cell), 1, N - 2)
			_h[k] -= some
			_h[to] += some
			moved = true
	if moved:
		_still = 0.0


## `want`: millilitres there are. `runny`: 1 like soup, 0 like a paste. `lean`: which way is down, metres a metre. `boil`: how hard it bubbles
func frame(pan: Transform3D, want: float, runny: float, lean: Vector2, boil: float, colour: Color, dark: float, oil: float, smooth: float, dt: float) -> void:
	if want < 0.3:
		if ml > 0.0:
			empty_out()
		return
	visible = true
	global_transform = pan
	var there := 0.0
	if absf(want - ml) > 0.02 * maxf(1.0, want * 0.05) or ml <= 0.0:
		_give(want)
	runny = maxf(runny, smooth * 0.75)                        # thick cream and caramel still find their level
	if lean.length() > 0.10 + 0.25 * (1.0 - runny):
		_still = 0.0
	_still += dt
	if _still < 1.6:
		_wait += minf(dt, 0.1)
		if _wait > STEP:
			_creep(runny, lean, minf(_wait / STEP, 2.0))
			_wait = 0.0
			_show()
	there = boil
	_dark = dark
	mat.set_shader_parameter("boil", there)
	mat.set_shader_parameter("runny", runny)
	mat.set_shader_parameter("tint", colour)
	mat.set_shader_parameter("dark", dark)
	mat.set_shader_parameter("oil", oil)
	mat.set_shader_parameter("smooth_", smooth)


## so much of it there is now. What is new lies where the food melted; what is gone has boiled away, everywhere alike
func _give(want: float) -> void:
	var area := _cell * _cell
	var had := 0.0
	for k in _in:
		had += _h[k]
	had *= area * 1e6 / HIGH
	var more := want - had
	if more < 0.0 or (_from.is_empty() and had > 1.0):
		var s := want / maxf(had, 0.001)
		for k in _in:
			_h[k] *= s
	elif more > 0.0:
		if _from.is_empty():
			_from.append(Vector4(0, 0, _t.plain * 0.7, 1))
		var sum := 0.0
		for f in _from:
			sum += f.w
		for f in _from:
			var r := maxf(f.z * 1.15, _cell * 1.2)
			var some: Array[int] = []
			var w := 0.0
			var ws := PackedFloat32Array()
			for k in _in:
				var p := _place(k % N, k / N)
				var d := p.distance_to(Vector2(f.x, f.y)) / r
				if d < 1.0:
					some.append(k)
					ws.append(1.0 - d * d)
					w += 1.0 - d * d
			for i in some.size():
				_h[some[i]] += more * f.w / sum * ws[i] / w * 1e-6 * HIGH / area
	_from.clear()
	ml = want
	_still = 0.0


var _askew := false

func _creep(runny: float, lean: Vector2, fast: float) -> void:
	var stands := lerpf(0.30, 0.030, smoothstep(0.0, 0.5, runny)) * _cell      # a slope it can keep for ever. On the pan's wall it always comes down
	var go := lerpf(0.10, 0.24, runny) * minf(fast, 1.0)
	var most := 0.0
	var slope := lean * _cell
	_askew = not _askew                                      # one time straight, one time across: else a puddle of cream gets four corners
	if _askew:
		stands *= 1.4142
	for d: int in [N + 1, N - 1] if _askew else [1, N]:
		var tip := slope.x if d == 1 else slope.y if d == N else slope.y + slope.x if d == N + 1 else slope.y - slope.x
		for k in _in:
			var a := _h[k]
			var b := _h[k + d]
			if a <= 0.0 and b <= 0.0:
				continue
			var dz := a + _floor[k] - b - _floor[k + d] + tip
			var q := absf(dz) - (stands if absf(_floor[k] - _floor[k + d]) < _cell * 0.10 else stands * 0.3)
			if q <= 0.0:
				continue
			if dz > 0.0:
				q = minf(q * go, a * 0.24)
				_h[k] = a - q
				_h[k + d] = b + q
			else:
				q = minf(q * go, b * 0.24)
				_h[k] = a + q
				_h[k + d] = b - q
			most = maxf(most, q)
	var lost := 0.0                                         # what crept under the rim comes back
	for j in N:
		for i in N:
			var k := j * N + i
			if _h[k] > 0.0 and _place(i, j).length() > _t.brim.x - _cell * 0.35:
				lost += _h[k]
				_h[k] = 0.0
	if lost > 0.0:
		for k in _in:
			if _h[k] > 0.0005:
				_h[k] += lost / maxf(1.0, _in.size() * 0.5)
	if most > 0.000012:
		_still = minf(_still, 1.0)


func _show() -> void:
	for k in _in:
		_seen[k] = int(clampf(_h[k] / MOST, 0.0, 1.0) * 255.0)
	_img.set_data(N, N, false, Image.FORMAT_L8, _seen)
	_tex.update(_img)
