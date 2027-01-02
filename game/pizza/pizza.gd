class_name Pizza
extends Node3D
## Everything that lies on one flat dough, and how it bakes: sauce as a map of millimetres, strewn cheese shred by shred, and every other
## piece as the thing it was, where and how it fell. It is a child of its Dough and hides the dough's own skin.
##
## Nothing here is a ready picture: the dough's outline is the one that was rolled, the rim puffs up where nothing weighs it down, cheese runs
## from where it was strewn, and pieces stay on top. All numbers follow from what was put on, so every player's PC works out the same.
##
## Places are metres in the dough's own space, seen from above (x, z).

const MAP := 96                  # dots of the map each way
const WIDE := 0.42               # and how much it covers, metres
const CELL := WIDE / MAP
const MOST := 10.0               # millimetres for a full dot, as in pizza.gdshaderinc
const INNER := 14                # rings of the skin inside the rim
const RIM := 15                  # and across the rim
const SIDE := 3                  # and down its outer side
const ALL := INNER + RIM + SIDE + 1
const SPOKES := 72
const EDGE := 0.027              # so wide is the rim that puffs up, metres
const AROUND := 24               # places that bake: round it, and outwards
const OUT := 6
const LIP := 0.0032              # the raw rim stands up so much
const LIFT := 0.040              # these two are the full 1.0 of a vertex colour, as in topping.gdshader
const TALL := 0.060

var dough: Dough
var brown := PackedFloat32Array()        # for every baking place, see cooking/browning.gd
var wet := PackedFloat32Array()
var melt := PackedFloat32Array()         # how far cheese and sauce are, 0 to 1
var rise := PackedFloat32Array()         # how far the dough has risen
var poured := {}                         # what the sauce is: {kind: share of it, "~salt": grams in a millilitre ...}. Empty: tomatoes
var sauce := PackedFloat32Array()        # millimetres for every dot of the map
var laid := {}                           # number of a piece -> [its thing, Transform3D on the dough, highest point over the dough]
var strewn := {}                         # what was strewn, see strewn.gd -> {ml, n, heap}: how much, how many are drawn, and their MultiMesh
var warm := 0.0                          # how hot it still is once it has left the oven, 0 to 1
var burns := 0.0                         # how much of the oven's fire shines on it
var blaze := Vector3.ZERO

var _cover := PackedByteArray()
var _hue := PackedByteArray()
var _high := PackedFloat32Array()        # how high things lie there over the dough, metres
var _far := PackedFloat32Array()         # the outline: how far it is from the middle, for every spoke
var _nr: Array[PackedFloat32Array] = []  # the dough's net along every spoke: how far out
var _nh: Array[PackedFloat32Array] = []  # and how high
var _tex := {}
var _img := {}
var _mats: Array[ShaderMaterial] = []
var _look := ShaderMaterial.new()
var _mesh := ArrayMesh.new()
var _skin := MeshInstance3D.new()
var _heaps := {}                         # one drawn thing for each kind of food: [MeshInstance3D, arrays]
var _low := PackedFloat32Array()         # the same for what is strewn alone
var _lowb := PackedByteArray()           # and what it covers
var _own := []                           # strewn when it was baked already, so it melts for itself: [what, which, how far, where, millilitres]
var looks := {}                          # what a PizzaPiece draws -> its paint, see PizzaPiece.of()
var _hops := {}                          # number -> [from, to, seconds]
var _join := {}                          # pieces that lie still but are still drawn by themselves
var _calm := 0.0
var _new := {}                           # which pictures have changed
var _stale := false                      # the risen shape has to be worked out again
var _rng := RandomNumberGenerator.new()
var _bubbles: Array[Vector4] = []        # in the middle: x, z, size, height
var _knobs: Array[Vector3] = []          # on the rim: where round it, how wide, how high


static func fits(d: Dough) -> bool:
	return d.tall < 0.017 and d.radius > 0.085 and d.radius < 0.185 and d.global_basis.y.y > 0.9


func _init(on: Dough) -> void:
	dough = on
	name = "Pizza"


func _ready() -> void:
	_rng.seed = 1000 + dough.id
	for a: PackedFloat32Array in [brown, melt, rise]:
		a.resize(AROUND * OUT)
	wet.resize(AROUND * OUT)
	wet.fill(0.55)
	sauce.resize(MAP * MAP)
	_high.resize(MAP * MAP)
	_low.resize(MAP * MAP)
	_lowb.resize(MAP * MAP)
	_cover.resize(MAP * MAP * 4)
	_hue.resize(MAP * MAP * 3)
	for i in MAP * MAP:
		_hue[i * 3] = 150
		_hue[i * 3 + 1] = 30
		_hue[i * 3 + 2] = 12
	_read_net()
	_think_of_bubbles()
	for what: Array in [["cover", MAP, MAP, Image.FORMAT_RGBA8], ["hue", MAP, MAP, Image.FORMAT_RGB8], ["state", AROUND, OUT, Image.FORMAT_RGB8]]:
		_img[what[0]] = Image.create(what[1], what[2], false, what[3])
		_tex[what[0]] = ImageTexture.create_from_image(_img[what[0]])
		_new[what[0]] = true
	_look.shader = preload("res://pizza/base.gdshader")
	_look.set_shader_parameter("hue", _tex.hue)
	_look.set_shader_parameter("paint", load("res://dough/dough.png"))
	_look.set_shader_parameter("kneaded", dough.kneaded)
	_share(_look)
	_skin.mesh = _mesh
	_skin.material_override = _look
	add_child(_skin)
	_shape()
	dough.skin.visible = false
	_show()


func _share(m: ShaderMaterial) -> void:
	m.set_shader_parameter("cover", _tex.cover)
	m.set_shader_parameter("state", _tex.state)
	m.set_shader_parameter("grain", preload("res://pizza/grain.png"))
	m.set_shader_parameter("spots", preload("res://pizza/spots.png"))
	m.set_shader_parameter("round_", dough.radius)
	_mats.append(m)


## off with it: the dough is a dough again
func leave() -> void:
	for id: int in laid.keys():
		lift(id)
	if is_instance_valid(dough):
		dough.skin.visible = true
	queue_free()


# ---------------------------------------------------------------- the dough's shape

## the net of the dough, read along every one of my spokes
func _read_net() -> void:
	var n: int = dough.SPOKES
	var many: int = dough.RINGS
	_far.resize(SPOKES)
	_nr.clear()
	_nh.clear()
	for s in SPOKES:
		var r := PackedFloat32Array([0.0])
		var h := PackedFloat32Array([dough.h[0]])
		r.resize(many + 1)
		h.resize(many + 1)
		_nr.append(r)
		_nh.append(h)
	for k in range(1, many + 1):
		var o := 1 + (k - 1) * n
		var all := []                                         # [angle, far, high], round the ring
		for j in n:
			var x := dough.x[o + j]
			var z := dough.z[o + j]
			all.append([fposmod(atan2(z, x), TAU), sqrt(x * x + z * z), dough.h[o + j]])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var i := 0
		for s in SPOKES:
			var a := TAU * s / SPOKES
			while i < n and all[i][0] < a:
				i += 1
			var b: Array = all[i % n]
			var c: Array = all[(i + n - 1) % n]
			var gap := fposmod(b[0] - c[0], TAU)
			var t := fposmod(a - c[0], TAU) / gap if gap > 0.0001 else 0.0
			t = t * t * (3.0 - 2.0 * t) * 0.5 + t * 0.5        # a little rounder than straight lines
			_nr[s][k] = maxf(lerpf(c[1], b[1], t), _nr[s][k - 1] + 0.0005)
			_nh[s][k] = lerpf(c[2], b[2], t)
	for s in SPOKES:
		_far[s] = _nr[s][many]


func far(a: float) -> float:
	var s := fposmod(a, TAU) / TAU * SPOKES
	var i := int(s) % SPOKES
	return lerpf(_far[i], _far[(i + 1) % SPOKES], s - floorf(s))


## how high the raw dough is there
func _raw(s: int, r: float) -> float:
	var nr := _nr[s]
	var lip := LIP * smoothstep(0.0, 0.45, (r - _far[s]) / EDGE + 1.0) * (1.0 - smoothstep(0.72, 1.05, (r - _far[s]) / EDGE + 1.0))      # fingers pressed it out and left the rim a little thicker
	for k in range(1, nr.size()):
		if r <= nr[k]:
			return lerpf(_nh[s][k - 1], _nh[s][k], (r - nr[k - 1]) / (nr[k] - nr[k - 1])) + lip
	return _nh[s][nr.size() - 1]


func _raw_at(p: Vector2) -> float:
	return _raw(int(fposmod(atan2(p.y, p.x), TAU) / TAU * SPOKES) % SPOKES, p.length())


func _think_of_bubbles() -> void:
	_bubbles.clear()
	_knobs.clear()
	for i in 9:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * (dough.radius - EDGE)
		var big := _rng.randf_range(0.008, 0.019)
		_bubbles.append(Vector4(cos(a) * r, sin(a) * r, big, big * _rng.randf_range(0.35, 0.65)))
	var a := _rng.randf() * TAU
	for i in 13:
		a += TAU / 13.0 * _rng.randf_range(0.5, 1.5)
		_knobs.append(Vector3(fposmod(a, TAU), _rng.randf_range(0.05, 0.17), _rng.randf_range(0.10, 0.62) * _rng.randf_range(0.5, 1.0)))


## what weighs on the dough there, 0 nothing .. 1 enough to keep it down
func _load(p: Vector2) -> float:
	var i := _dot(p) * 4
	return clampf(_cover[i] / 255.0 * 6.0 + _cover[i + 1] / 255.0 * 5.0 + _cover[i + 2] / 255.0 * 1.3, 0.0, 1.0)


## Both shapes of the skin, raw and risen. The rim of the risen one is a tube: it goes up, over and in under itself
func _shape() -> void:
	var w := SPOKES + 1
	var a0 := PackedVector3Array()
	var a1 := PackedVector3Array()
	var uv := PackedVector2Array()
	var polar := PackedVector2Array()
	var col := PackedColorArray()
	for a in [a0, a1, uv, polar, col]:
		a.resize(ALL * w)
	var opens := PackedFloat32Array()                           # sauce or cheese right up to the edge keep the rim down
	for s in SPOKES:
		var way := Vector2.from_angle(TAU * s / SPOKES)
		opens.append(1.0 - 0.75 * smoothstep(0.25, 1.0, maxf(_load(way * (_far[s] - EDGE * 0.30)), 0.5 * _load(way * (_far[s] - EDGE * 0.7)))))
	for turn in 4:                                             # one skin: it doesn't jump
		var was := opens.duplicate()
		for s in SPOKES:
			opens[s] = (was[(s + SPOKES - 1) % SPOKES] + was[s] * 2.0 + was[(s + 1) % SPOKES]) * 0.25
	for s in SPOKES:
		var ang := TAU * s / SPOKES
		var way := Vector2.from_angle(ang)
		var e := _far[s]
		var fat := 0.70 + 0.16 * sin(ang * 3.0 + _knobs[0].x) + 0.10 * sin(ang * 7.0 + _knobs[1].x)
		var ball := 0.0
		for k in _knobs:
			var d := wrapf(ang - k.x, -PI, PI) / k.y
			if absf(d) < 2.4:
				var bump := exp(-d * d) * k.z
				ball = maxf(ball, bump * 1.6)
				fat += bump
		var open := opens[s]
		var floor_ := _raw(s, e - EDGE)
		for k in ALL:
			var u := float(k - INNER) / RIM                       # across the rim: 0 its foot inside, 1 the raw edge
			var i := k * w + s
			var r: float
			var side := 0.0
			if k <= INNER:
				r = (e - EDGE) * k / INNER
			elif u <= 1.0:
				r = e - EDGE * (1.0 - u)
			else:
				r = e
				side = u - 1.0
			var h := _raw(s, r)
			var p := way * r
			var raw := Vector3(p.x, h, p.y)
			if side > 0.0:
				var t := side * RIM / SIDE                         # round its side and in to the table
				var out := h * 0.55 * sin(PI * minf(t, 0.9))
				raw = Vector3(p.x + way.x * out, h * (1.0 - t) * (1.0 + 0.3 * t), p.y + way.y * out)
			var done := raw
			var load_ := _load(p)
			if side == 0.0:
				var up := h * 1.30 + 0.0012
				for b in _bubbles:
					var dx := p.x - b.x
					var dz := p.y - b.y
					var d2 := (dx * dx + dz * dz) / (b.z * b.z)
					if d2 < 1.0:
						up += b.w * (1.0 - d2) * (1.0 - d2 * 0.3) * (1.0 - load_ * 0.92)
				done.y = up
			if u > 0.0:
				var ry := 0.0125 * fat * open + floor_ * 0.35
				var rx := EDGE * 0.56
				var over := u if side == 0.0 else 1.0 + side * RIM / SIDE * 0.62
				var turn := deg_to_rad(172.0 - 160.0 * over)
				var mid := e - rx + 0.0045 * open
				var q := mid + rx * cos(turn) * (1.0 + 0.10 * (fat - 1.0))
				var y := ry * 0.86 + ry * sin(turn)
				var t := smoothstep(0.0, 0.42, u)
				var tube := Vector3(way.x * q, maxf(y, 0.0), way.y * q)
				if k == ALL - 1:
					tube.y = 0.0
				done = done.lerp(tube, t) if side == 0.0 else tube
				done.y = maxf(done.y, raw.y * 0.9) if side == 0.0 else done.y
			a0[i] = raw
			a1[i] = done
			uv[i] = p / WIDE + Vector2(0.5, 0.5)
			polar[i] = Vector2(float(s) / SPOKES, r / e + side * 0.62 * EDGE / e)      # beyond 1: down its outer side, see `tube` in base.gdshader
			col[i] = Color(smoothstep(0.05, 0.6, u) * open, clampf(ball * smoothstep(0.1, 0.5, u) + (done.y - h * 1.3) * 60.0 * (1.0 - smoothstep(0.0, 0.2, u)), 0.0, 1.0), smoothstep(0.0, 0.1, side), 1.0)
	for k in ALL:                                              # the seam
		var i := k * w
		for a in [a0, a1, uv, col]:
			a[i + SPOKES] = a[i]
		polar[i + SPOKES] = Vector2(1.0, polar[i].y)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a0
	arr[Mesh.ARRAY_NORMAL] = _normals(a0)
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = polar
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_CUSTOM0] = a1.to_byte_array().to_float32_array()
	arr[Mesh.ARRAY_CUSTOM1] = _normals(a1).to_byte_array().to_float32_array()
	arr[Mesh.ARRAY_INDEX] = _net()
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	_mesh.custom_aabb = AABB(Vector3(-0.21, -0.08, -0.21), Vector3(0.42, 0.14, 0.42))
	_risen = a1
	_stale = false


var _risen := PackedVector3Array()
static var _index := PackedInt32Array()


static func _net() -> PackedInt32Array:
	if _index.is_empty():
		var w := SPOKES + 1
		for k in ALL - 1:
			for s in SPOKES:
				var i := k * w + s
				if k > 0:
					_index.append_array([i, i + w, i + w + 1, i, i + w + 1, i + 1])
				else:
					_index.append_array([i, i + w, i + w + 1])
	return _index


static func _normals(p: PackedVector3Array) -> PackedVector3Array:
	var w := SPOKES + 1
	var n := PackedVector3Array()
	n.resize(p.size())
	for k in ALL:
		for s in SPOKES + 1:
			var i := k * w + s
			if k == 0:
				n[i] = Vector3.UP
				continue
			var round_ := p[k * w + (s + 1) % SPOKES] - p[k * w + (s + SPOKES - 1) % SPOKES]
			var out := p[i + w] - p[i - w] if k < ALL - 1 else p[i] - p[i - w] + Vector3(0, -0.002, 0)
			n[i] = round_.cross(out).normalized()
	return n


## how much higher the risen dough is there than the raw one
func _lifts(p: Vector2) -> float:
	var s := int(fposmod(atan2(p.y, p.x), TAU) / TAU * SPOKES) % SPOKES
	var r := p.length()
	var e := _far[s]
	var k := int(minf(r / (e - EDGE), 1.0) * INNER) if r < e - EDGE else INNER + int(clampf((r - e + EDGE) / EDGE, 0.0, 1.0) * RIM)
	return clampf(_risen[k * (SPOKES + 1) + s].y - _raw(s, r), 0.0, LIFT)


# ---------------------------------------------------------------- the map

static func _dot(p: Vector2) -> int:
	return clampi(int((p.x / WIDE + 0.5) * MAP), 0, MAP - 1) + MAP * clampi(int((p.y / WIDE + 0.5) * MAP), 0, MAP - 1)


## is this place on the dough? `inside`: so far from its edge
func on(p: Vector2, inside := 0.0) -> bool:
	return p.length() < far(atan2(p.y, p.x)) - inside


## how high the top of everything is there, over the dough's own zero
func top(p: Vector2) -> float:
	var a := fposmod(atan2(p.y, p.x), TAU)
	var i := _dot(p)
	return _raw(int(a / TAU * SPOKES) % SPOKES, p.length()) + minf(sauce[i], MOST) * 0.001 + _high[i]


func pour(p: Vector2, ml: float, colour: Color, what := {}) -> void:
	if what:                                                   # in a millilitre of it, as in a Brew. Without it, it only goes from one place to another
		var had := sauce_ml() if poured or sauce_ml() > 1.0 else 0.0
		var was := poured_ml(had)
		for k: String in what:
			was[k] = float(was.get(k, 0.0)) + float(what[k]) * ml
		for k: String in was:
			poured[k] = float(was[k]) / (had + ml)
	var r := 0.016
	var all := [0.0]
	_blot(p, r, func(_i: int, k: float) -> void: all[0] += k)
	if all[0] <= 0.0:
		return
	if sauce_ml() < 0.5:                                       # the first of it: so nothing red shows along the edge of a white one
		for i in MAP * MAP:
			_hue[i * 3] = colour.r8
			_hue[i * 3 + 1] = colour.g8
			_hue[i * 3 + 2] = colour.b8
	_blot(p, r, func(i: int, k: float) -> void:
		var add: float = ml * k / (all[0] * CELL * CELL * 1000.0)
		var t := add / maxf(add + sauce[i], 0.001)
		sauce[i] += add
		_hue[i * 3] = int(lerpf(_hue[i * 3], colour.r8, t))
		_hue[i * 3 + 1] = int(lerpf(_hue[i * 3 + 1], colour.g8, t))
		_hue[i * 3 + 2] = int(lerpf(_hue[i * 3 + 2], colour.b8, t)))
	_ml = -1.0
	_flows = 0.5
	_flow_at = p
	_new.hue = true
	_put_sauce(p, r + CELL)


var _flows := 0.0                        # seconds it still runs, after the last was poured on
var _flow_at := Vector2.ZERO
var _flow_t := 0.0


## tomatoes, or cream, or oil with herbs: whatever somebody poured over it, in millilitres. `ml`: so much sauce lies there, or on this piece
func poured_ml(ml: float) -> Dictionary:
	return share_of(poured, ml)


static func share_of(what: Dictionary, ml: float) -> Dictionary:
	var out := {}
	for k: String in what if what else {"tomato_sauce": 1.0}:
		if ml > 0.1:
			out[k] = float(what.get(k, 1.0)) * ml
	return out


## as much sauce as this, lying as it does
func sauce_is(ml: float) -> void:
	var now := sauce_ml()
	if now < 1.0:
		return
	for i in sauce.size():
		sauce[i] *= ml / now
	_ml = -1.0
	_put_sauce(Vector2.ZERO, 0.2)


## how thick the sauce lies there, millimetres
func sauce_at(p: Vector2) -> float:
	return sauce[_dot(p)]


## millilitres of sauce on it
func sauce_ml() -> float:
	if _ml < 0.0:                                              # it only changes when some is poured on
		var sum := 0.0
		for h in sauce:
			sum += h
		_ml = sum * CELL * CELL * 1000.0 + _carried
	return _ml


var _ml := -1.0


## The same, quarter by quarter: [[millilitres, the middle of it], ...]
func sauce_in_four() -> Array:
	var out := [[0.0, Vector2.ZERO], [0.0, Vector2.ZERO], [0.0, Vector2.ZERO], [0.0, Vector2.ZERO]]
	for i in sauce.size():
		if sauce[i] > 0.0:
			var p := (Vector2(i % MAP, i / MAP) + Vector2(0.5, 0.5)) * CELL - Vector2.ONE * WIDE * 0.5
			var q: Array = out[int(p.x > 0.0) + 2 * int(p.y > 0.0)]
			q[0] += sauce[i]
			q[1] += p * sauce[i]
	for q: Array in out:
		q[1] /= maxf(q[0], 0.001)
		q[0] *= CELL * CELL * 1000.0
	return out


## and how much a dough of this size keeps. The rest runs over its edge
func room() -> float:
	return PI * dough.radius * dough.radius * 1000.0 * 4.6


## every dot within r of a place: what(number, 1 in the middle to 0 at the rim)
func _blot(p: Vector2, r: float, what: Callable) -> void:
	var lo := ((p - Vector2(r, r)) / WIDE + Vector2(0.5, 0.5)) * MAP
	var hi := ((p + Vector2(r, r)) / WIDE + Vector2(0.5, 0.5)) * MAP
	for y in range(maxi(0, int(lo.y)), mini(MAP, int(hi.y) + 1)):
		for x in range(maxi(0, int(lo.x)), mini(MAP, int(hi.x) + 1)):
			var d := Vector2((x + 0.5) / MAP - 0.5, (y + 0.5) / MAP - 0.5) * WIDE - p
			var k := 1.0 - d.length_squared() / (r * r)
			if k > 0.0:
				what.call(x + MAP * y, k)


## thick sauce runs to where it is thinner, and what would go over the edge stays on it. `r`: so far around this place
func _run(p: Vector2, r: float) -> void:
	var c := (p / WIDE + Vector2(0.5, 0.5)) * MAP
	var n := r / CELL
	var odd := randi() % 2
	for y in range(maxi(1, int(c.y - n)), mini(MAP - 2, int(c.y + n)) + 1):
		var side := n * n - (y + 0.5 - c.y) * (y + 0.5 - c.y)
		if side <= 0.0:
			continue
		var row := MAP * y
		for x in range(maxi(1, int(c.x - sqrt(side))), mini(MAP - 2, int(c.x + sqrt(side))) + 1):
			var i := x + row
			if sauce[i] <= 1.1:
				continue
			for j: int in ([i - 1, i + 1, i - MAP, i + MAP] if (x + y) % 2 == odd else [i - 1 - MAP, i + 1 - MAP, i - 1 + MAP, i + 1 + MAP]):
				var d := sauce[i] - sauce[j]
				if d > 0.35 and on(Vector2((j % MAP + 0.5) / MAP - 0.5, (j / MAP + 0.5) / MAP - 0.5) * WIDE, 0.006):
					var go := (d - 0.35) * 0.22
					sauce[i] -= go
					sauce[j] += go
					if sauce[j] < 0.6:
						for q in 3:
							_hue[j * 3 + q] = _hue[i * 3 + q]
	_put_sauce(p, r + CELL * 2.0)


func _put_sauce(p: Vector2, r: float) -> void:
	var c := (p / WIDE + Vector2(0.5, 0.5)) * MAP
	var n := int(r / CELL) + 1
	for y in range(maxi(0, int(c.y) - n), mini(MAP, int(c.y) + n + 1)):
		for x in range(maxi(0, int(c.x) - n), mini(MAP, int(c.x) + n + 1)):
			_cover[(x + MAP * y) * 4] = int(clampf(sauce[x + MAP * y] / MOST, 0.0, 1.0) * 255.0)
	_new.cover = true
	_stale = true


## The round back of a ladle goes from here to there. What lies thicker than an even coat goes along under it and is laid down again where there is less, and
## beside its way stays a low ridge. So circles from the middle outwards bring the whole puddle out to the rim, and one sees them in the sauce
func spread(from: Vector2, to: Vector2, r := 0.030) -> void:
	var far_ := from.distance_to(to)
	if far_ < 0.0005:
		return
	if from.distance_to(_stroke) > 0.012:
		_let_down()
	var open_ := maxf(0.05, dough.radius - 0.036)
	var coat := clampf(sauce_ml() / (PI * open_ * open_ * 1000.0), 0.9, 5.0)
	var dot := CELL * CELL * 1000.0                              # millilitres for a millimetre on one dot
	var steps := ceili(far_ / 0.006)
	for k in steps:
		var p := from.lerp(to, (k + 1.0) / steps)
		_blot(p, r, func(i: int, w: float) -> void:
			var even := coat * (0.66 + 0.95 * (1.0 - w) * (1.0 - w))
			var more := sauce[i] - even
			if more > 0.0:
				var some := more * minf(0.60, w * 1.3)
				sauce[i] -= some
				var t := some * dot / (_carried + some * dot)
				_carried += some * dot
				_carry_hue = _carry_hue.lerp(Vector3(_hue[i * 3], _hue[i * 3 + 1], _hue[i * 3 + 2]), t)
			elif _carried > 0.0 and on(_spot_of(i), 0.006):
				var some := minf(-more * minf(0.55, w * 1.2), _carried / dot)
				var t := some / maxf(sauce[i] + some, 0.001)
				sauce[i] += some
				_carried -= some * dot
				_hue[i * 3] = int(lerpf(_hue[i * 3], _carry_hue.x, t))
				_hue[i * 3 + 1] = int(lerpf(_hue[i * 3 + 1], _carry_hue.y, t))
				_hue[i * 3 + 2] = int(lerpf(_hue[i * 3 + 2], _carry_hue.z, t)))
	_stroke = to
	_put_sauce((from + to) * 0.5, r + far_ * 0.5 + 0.01)
	_flows = maxf(_flows, 0.30)
	_flow_at = to
	_new.hue = true


var _stroke := Vector2(9, 9)             # where the ladle's back was last
var _carried := 0.0                      # millilitres that go along under it
var _carry_hue := Vector3.ZERO


## the ladle has gone: what was under it stays where it was last
func _let_down() -> void:
	var some := _carried
	_carried = 0.0
	if some > 0.01:
		pour(_stroke, some, Color8(int(_carry_hue.x), int(_carry_hue.y), int(_carry_hue.z)))


static func _spot_of(i: int) -> Vector2:
	return Vector2((i % MAP + 0.5) / MAP - 0.5, (i / MAP + 0.5) / MAP - 0.5) * WIDE


# ---------------------------------------------------------------- what is strewn: cheese, olives, corn ...

func amount(kind: String) -> float:
	return strewn[kind].ml if strewn.has(kind) else 0.0


func _heap_of(kind: String) -> Dictionary:
	if not strewn.has(kind):
		var k: Dictionary = Strewn.KINDS[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = Strewn.shape(kind)
		mm.instance_count = k.most
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-0.2, -0.02, -0.2), Vector3(0.4, 0.1, 0.4))
		var m := ShaderMaterial.new()
		if k.part == "":
			m.shader = preload("res://pizza/shred.gdshader")
			m.render_priority = 102                             # after the ink
		else:
			m.shader = preload("res://pizza/strewn.gdshader")
			m.set_shader_parameter("paint", preload("res://pizza/toppings.png"))
			m.set_shader_parameter("soft", k.soft)
		_share(m)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		add_child(n)
		strewn[kind] = {ml = 0.0, n = 0, heap = mm, ways = PackedVector3Array(), seats = [], notes = PackedColorArray(), late = PackedColorArray()}
	return strewn[kind]


## one piece has landed
func strew(p: Vector2, ml: float, turn: float, kind := "melting_cheese") -> void:
	var k: Dictionary = Strewn.KINDS[kind]
	var s := _heap_of(kind)
	s.ml += ml
	if k.has("long") and s.n < k.most:
		turn = _beside(s.ways, p, turn, k.long)
		s.ways.append(Vector3(p.x, p.y, turn))
	var up := top(p)
	var own := _rng.randf()
	var a := _rng.randf_range(-0.5, 0.5)
	var c := _rng.randf_range(-0.4, 0.4)
	var is_ := state_at(p)
	var late := is_.y > 0.15
	if late:
		_own.append([kind, s.n if s.n < k.most else -1, 0.0, p, ml * float(k.melts)])
	if s.n < k.most:
		var size := Strewn.size_of(kind, ml)
		var t := Transform3D()
		var note := Color(p.x / WIDE + 0.5, p.y / WIDE + 0.5, _lifts(p) / LIFT, own)
		if k.part == "":
			t = Transform3D((Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, a) * Basis(Vector3.BACK, c)).scaled(Vector3.ONE * pow(ml / 0.5, 0.333)), Vector3(p.x, up + 0.0022, p.y))
		else:                                                    # it lies on what is under it, never quite even
			var r: float = k.r * size
			var way := Vector3(top(p - Vector2(r, 0)) - top(p + Vector2(r, 0)), 2.0 * r, top(p - Vector2(0, r)) - top(p + Vector2(0, r)))
			way.x = clampf(way.x, -r, r)
			way.z = clampf(way.z, -r, r)
			var high := maxf(up, (top(p - Vector2(r, 0)) + top(p + Vector2(r, 0)) + top(p - Vector2(0, r)) + top(p + Vector2(0, r))) * 0.25)
			t = Transform3D((Basis(Quaternion(Vector3.UP, way.normalized())) * Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, a * 0.35) * Basis(Vector3.BACK, c * 0.35)).scaled(Vector3.ONE * size), Vector3(p.x, high - 0.0004, p.y))
			note.a = clampf((high - _raw_at(p)) / TALL, 0.0, 1.0)
		s.seats.append(t)
		s.notes.append(note)
		s.late.append(Color(0.0, is_.x / 1.25, 0.0, 0.0) if late else Color.WHITE)
		_draw_one(s, s.n)
		s.n += 1
		s.heap.visible_instance_count = s.n
	# where it will lie once it has run: a strand over about three fingers
	if k.melts > 0.0 and not late:
		_runs(p, k, ml * float(k.melts))
	var i := _dot(p)
	if k.part == "":
		_high[i] = minf(_high[i] + k.high, 0.03)
		_low[i] = minf(_low[i] + k.high, 0.03)
	else:
		var h := minf(up - _raw_at(p) - minf(sauce[i], MOST) * 0.001 + float(k.high), 0.03)
		var low := minf(_low[i] + float(k.high), 0.03)
		_blot(p, float(k.r) + CELL, func(j: int, f: float) -> void:
			_high[j] = maxf(_high[j], h * minf(1.0, 0.4 + f))
			_low[j] = maxf(_low[j], low * minf(1.0, 0.4 + f))
			if k.melts == 0.0:
				_lowb[j] = maxi(_lowb[j], int(clampf(f * 1.6, 0.0, 1.0) * (110.0 if k.soft.x > 0.0 else 190.0)))
				_cover[j * 4 + 2] = maxi(_cover[j * 4 + 2], _lowb[j]))
	_new.cover = true
	_stale = true


func _draw_one(s: Dictionary, i: int) -> void:
	s.heap.set_instance_transform(i, s.seats[i])
	s.heap.set_instance_custom_data(i, s.notes[i])
	s.heap.set_instance_color(i, s.late[i])


## Long things that fall on each other lie down side by side, more or less: never one straight across another
func _beside(ways: PackedVector3Array, p: Vector2, turn: float, long: float) -> float:
	for i in range(ways.size() - 1, -1, -1):
		var o := ways[i]
		if absf(o.x - p.x) < long and absf(o.y - p.y) < long:
			var off := fposmod(turn - o.z, PI)                     # 0 to PI, PI / 2 is straight across
			if off > 0.5 and off < PI - 0.5:
				return o.z + _rng.randf_range(-0.45, 0.45) + (PI if _rng.randf() < 0.5 else 0.0)
	return turn


## where cheese will be once it has run
func _runs(p: Vector2, k: Dictionary, ml: float) -> void:
	var r: float = k.r
	var much := ml * 2.0 / (PI * r * r * 1e6) * 1000.0 / MOST * 255.0
	var white := 255.0 if k.part != "" else 0.0                  # mozzarella
	_blot(p, r, func(i: int, f: float) -> void:
		var was: float = _cover[i * 4 + 1]
		var more := much * f
		if more > 0.0:
			_cover[i * 4 + 3] = int(lerpf(_cover[i * 4 + 3], white, more / (was + more)))
		_cover[i * 4 + 1] = mini(255, int(was + more + _rng.randf())))
	_new.cover = true


## what was strewn on a hot pizza gets soft by and by
func _soften_late(dt: float, heat: float, by_place: PackedFloat32Array = []) -> void:
	var left := []
	for o: Array in _own:
		var h := by_place[_place_of(o[3])] if by_place else heat
		var was: float = o[2]
		o[2] = minf(1.0, was + maxf(0.0, h - 0.10) * 0.085 * dt)
		if o[1] >= 0:
			var s: Dictionary = strewn[o[0]]
			var c: Color = s.late[o[1]]
			c.r = o[2]
			s.late[o[1]] = c
			s.heap.set_instance_color(o[1], c)
		if was < 0.22 and o[2] >= 0.22 and o[4] > 0.0:
			_runs(o[3], Strewn.KINDS[o[0]], o[4])
		if o[2] < 1.0:
			left.append(o)
	_own = left


func _place_of(p: Vector2) -> int:
	return mini(int(p.length() / far(p.angle()) * OUT), OUT - 1) * AROUND + int(fposmod(p.angle(), TAU) / TAU * AROUND) % AROUND


## how brown it is there, and how molten
func state_at(p: Vector2) -> Vector2:
	var k := _place_of(p)
	return Vector2(brown[k], melt[k])


# ---------------------------------------------------------------- pieces

## How a piece comes to lie that touches down here: on its flat side, leaning on what is there already
func rest(o: Item) -> Transform3D:
	var here := dough.global_transform.affine_inverse() * o.global_transform
	var half := Vector3.ONE * o.wide()
	var turn := Basis()
	var mid := o.shapes_middle()
	if o is Food:
		half = o.box()[0]
		turn = o.box()[1]
		mid = o.lump.middle - o.mid
	elif o.skin.mesh:
		half = o.skin.mesh.get_aabb().size * 0.5
	var c := here * mid
	var p := Vector2(c.x, c.z)
	# which of its sides comes to lie up: the one that nearly is, but a flat thing falls over
	var thin := half.min_axis_index()
	var flat := half[thin] < 0.6 * minf(half[(thin + 1) % 3], half[(thin + 2) % 3])
	var best := thin
	var most := -1.0
	for i in 3:
		var up := absf((here.basis * _axis(turn, i)).normalized().y)
		if half[i] < half[thin] * 1.5:
			up += 1.0 if flat else 0.55
		if up > most:
			most = up
			best = i
	var axis := (here.basis * _axis(turn, best)).normalized()
	axis = axis if axis.y >= 0.0 else -axis
	if absf(axis.y) < 0.05:
		axis = Vector3(axis.x, 0.05, axis.z).normalized()
	var b := Basis(Quaternion(axis, Vector3.UP)) * here.basis.orthonormalized()
	# what it lies on: five spots under it
	var a1 := b * _axis(turn, (best + 1) % 3)
	var a2 := b * _axis(turn, (best + 2) % 3)
	var h1 := half[(best + 1) % 3] * 0.72
	var h2 := half[(best + 2) % 3] * 0.72
	var f1 := Vector2(a1.x, a1.z).normalized()
	var f2 := Vector2(a2.x, a2.z).normalized()
	var limit := far(atan2(p.y, p.x)) - minf(0.010, half[best])
	p = p.limit_length(maxf(0.0, limit))
	var t0 := top(p)
	var u1 := top(p + f1 * h1)
	var d1 := top(p - f1 * h1)
	var u2 := top(p + f2 * h2)
	var d2 := top(p - f2 * h2)
	var lean := Vector2((u1 - d1) / (2.0 * h1), (u2 - d2) / (2.0 * h2)).limit_length(0.29)          # it is soft: it gives rather than stand on its edge
	var up := Vector3(-lean.x * f1.x - lean.y * f2.x, 1.0, -lean.x * f1.y - lean.y * f2.y).normalized()
	var mean := (u1 + d1 + u2 + d2) * 0.25
	var over := maxf(0.0, maxf(t0 - mean, maxf(absf(u1 + d1) * 0.5 - mean, (u2 + d2) * 0.5 - mean)))
	b = Basis(Quaternion(Vector3.UP, up)) * b
	return Transform3D(b, Vector3(p.x, mean + over * 0.8 + half[best] * 0.94, p.y) - b * mid).orthonormalized()


static func _axis(b: Basis, i: int) -> Vector3:
	return b.x if i == 0 else b.y if i == 1 else b.z


## it lies there from now on. `hops`: it gets there with a little hop
func lay(o: Item, seat: Transform3D, hops := true) -> void:
	var half := Vector3.ONE * o.wide() * 0.7
	var turn := Basis()
	var mid := o.shapes_middle()
	if o is Food:
		half = o.box()[0]
		turn = o.box()[1]
		mid = o.lump.middle - o.mid
	elif o.skin.mesh:
		half = o.skin.mesh.get_aabb().size * 0.5
	var c := seat * mid
	var spot := Vector2(c.x, c.z)
	var b := seat.basis * turn
	var tall := absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
	var s := int(fposmod(atan2(spot.y, spot.x), TAU) / TAU * SPOKES) % SPOKES
	var ground := _raw(s, spot.length())
	laid[o.id] = [o, seat, c.y + tall - ground, spot, laid[o.id][4] if laid.has(o.id) else state_at(spot)]
	# what it covers
	var inv := b.orthonormalized().inverse()
	var big := half.length()
	var up := b.y if absf(b.y.y) > maxf(absf(b.x.y), absf(b.z.y)) else b.x if absf(b.x.y) > absf(b.z.y) else b.z
	up = up if up.y > 0.0 else -up
	_blot(spot, big * 1.35 + 0.004, func(i: int, _k: float) -> void:
		var d := Vector2((i % MAP + 0.5) / MAP - 0.5, (i / MAP + 0.5) / MAP - 0.5) * WIDE - spot
		var y := -(d.x * up.x + d.y * up.z) / maxf(up.y, 0.4)      # on its middle plane
		var q := (inv * Vector3(d.x, y, d.y)).abs() / half
		var out := maxf(q.x, maxf(q.y, q.z))
		var round_ := Vector3(q.x, q.y, q.z).length() * 0.5 + out * 0.5
		if round_ < 1.0:
			_high[i] = maxf(_high[i], c.y + y + tall * (1.0 - 0.35 * round_ * round_) - ground - sauce[i] * 0.001)
		var f := 1.0 - smoothstep(0.75, 1.0 + 0.0055 / maxf(0.004, minf(half.x + half.y + half.z - big, 0.02)), round_)
		_cover[i * 4 + 2] = maxi(_cover[i * 4 + 2], int(f * 255.0)))
	_new.cover = true
	_stale = true
	o.ride(null)
	if o.inside and o.inside != dough:
		o.inside.cargo.erase(o)
	o.inside = dough
	o.afloat = true
	o.settle()
	o.skin.visible = true
	if _done_with:
		_hold(o)
	_hops[o.id] = [dough.global_transform.affine_inverse() * o.global_transform if hops else seat, seat, 0.0 if hops else 1.0]
	_calm = 0.0


## a hand takes it off again
func lift(id: int) -> void:
	if not laid.has(id):
		return
	var o: Item = laid[id][0]
	laid.erase(id)
	_hops.erase(id)
	_join.erase(id)
	if is_instance_valid(o):
		o.skin.visible = true
		o.by_spoon = false
		if o.afloat and o.inside == dough:
			o.afloat = false
			o.inside = null
			o.settle()
	_all_over()


## heaps and heights once more, from what still lies there
func _all_over() -> void:
	for k: String in _heaps:
		(_heaps[k][0] as Node).queue_free()
	_heaps.clear()
	_join.clear()
	_high = _low.duplicate()
	for i in MAP * MAP:
		_cover[i * 4 + 2] = _lowb[i]
	for id: int in laid.keys():
		var o: Variant = laid[id][0]
		if is_instance_valid(o) and not o.is_queued_for_deletion():
			lay(o, laid[id][1], false)
		else:
			laid.erase(id)
	for kind: String in strewn:                                  # what lay on the piece that is gone falls down
		var s: Dictionary = strewn[kind]
		for i: int in s.n:
			var t: Transform3D = s.seats[i]
			var p := Vector2(t.origin.x, t.origin.z)
			var to := maxf(top(p) - float(Strewn.KINDS[kind].high), _raw_at(p) + minf(sauce[_dot(p)], MOST) * 0.001) + (0.0022 if Strewn.KINDS[kind].part == "" else 0.0)
			if t.origin.y > to + 0.0015:
				t.origin.y = to
				s.seats[i] = t
				s.heap.set_instance_transform(i, t)


func _process(dt: float) -> void:
	var where := dough.global_transform
	for id: int in _hops.keys():
		var h: Array = _hops[id]
		var o := laid[id][0] as Item if laid.has(id) else null
		if not is_instance_valid(o):
			_hops.erase(id)
			continue
		h[2] += dt / 0.13
		var s := smoothstep(0.0, 1.0, minf(1.0, h[2]))
		var t: Transform3D = (h[0] as Transform3D).interpolate_with(h[1], s)
		o.global_transform = (where * t).orthonormalized()
		if h[2] >= 1.0:
			_hops.erase(id)
			_join[id] = true
	if _flows > 0.0:
		_flows -= dt
		if _flows <= 0.0:
			_let_down()
		_flow_t += dt
		if _flow_t > 0.035:
			_flow_t = 0.0
			_run(_flow_at, minf(0.16, 0.035 + sqrt(sauce_ml() / 9000.0)))
			_new.hue = true
	if warm > 0.0 and burns < 0.02:
		warm = maxf(0.0, warm * exp(-dt / 45.0) - 0.0002 * dt)
		if _own and warm > 0.10:
			_soften_late(dt, warm)
	_calm += dt
	if _join and (_calm > 0.35 or _join.size() > 14):
		_join_up()
	if not dough.holders.is_empty() or dough.carrier or dough.inside:
		for id: int in laid:                                     # the things themselves travel along, for whoever looks for them
			if is_instance_valid(laid[id][0]):
				(laid[id][0] as Item).global_transform = (where * _sits(id)).orthonormalized()
	_show()


## where something with its own paint is now: the dough under it has risen
func _sits(id: int) -> Transform3D:
	var seat: Transform3D = laid[id][1]
	var o: Variant = laid[id][0]
	return seat.translated(Vector3.UP * _lifts(laid[id][3]) * smoothstep(0.0, 1.0, rise[_place_of(laid[id][3])])) if o is Turnover or o is Egg else seat


## Minced meat in lumps, a dumpling somebody put here: they have their own paint, and it has to hear what the oven does
func _own_ones() -> void:
	var all := Morsels.at(dough.kitchen)
	for id: int in laid:
		var o: Item = laid[id][0] if is_instance_valid(laid[id][0]) else null
		if all == null or not (o is Turnover or o is Egg):
			continue
		var s := state_at(laid[id][3])
		if not _hops.has(id):
			o.global_transform = (dough.global_transform * _sits(id)).orthonormalized()
		if o is Egg:
			var was: Vector2 = laid[id][4]
			(o as Egg).bakes(smoothstep(0.05, 0.75, s.y - was.y), maxf(0.0, s.x * 1.1 - was.x))
			continue
		var b := baked_bite(all.bite(o), Vector3(s.x / 1.25, s.y, 0.0), laid[id][4])
		var sides := PackedFloat32Array()
		sides.resize(6)
		sides.fill(b.brown)
		o.set_brown(sides)
		o.set_cooked(b.done)


## all pieces of one food become one drawn thing
func _join_up() -> void:
	var touched := {}
	for id: int in _join:
		if not laid.has(id) or not is_instance_valid(laid[id][0]):
			continue
		var o: Item = laid[id][0]
		var kind := _look_of(o)
		if kind == "":
			continue                                             # it has a paint of its own: it goes on being drawn by itself
		_add_mesh(_heaps[kind][1], o, laid[id])
		o.skin.visible = false
		touched[kind] = true
	_join.clear()
	for kind: String in touched:
		var a: Array = _heaps[kind][1]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.custom_aabb = AABB(Vector3(-0.21, -0.08, -0.21), Vector3(0.42, 0.18, 0.42))
		(_heaps[kind][0] as MeshInstance3D).mesh = m


## which heap it belongs to; makes one if it is the first of its kind. "": none
func _look_of(o: Item) -> String:
	if o is Turnover:                                            # dough with something in it, a bit of minced meat: see _own_ones()
		return ""
	return _look_like(Foods.look(o.kind, true) if o is Food else o.skin.material_override, o.kind if o is Food else "")


## `food`: its kind, "" for a thing that can't be cut
func _look_like(paint: Material, food: String) -> String:
	var from := paint as ShaderMaterial
	if from == null or not food and from.shader != preload("res://look/world.gdshader"):
		return ""
	var key := food if food else "%s|%s" % [(from.get_shader_parameter("paint") as Texture2D).get_rid(), from.get_shader_parameter("tint")]
	if not _heaps.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://pizza/topping.gdshader")
		for u in from.shader.get_shader_uniform_list():
			var v: Variant = from.get_shader_parameter(u.name)
			if v != null:
				m.set_shader_parameter(u.name, v)
		m.set_shader_parameter("plain", food == "")
		_share(m)
		var n := MeshInstance3D.new()
		n.material_override = m
		add_child(n)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
		a[Mesh.ARRAY_COLOR] = PackedColorArray()
		a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array()
		a[Mesh.ARRAY_INDEX] = PackedInt32Array()
		_heaps[key] = [n, a]
	return key


func _add_mesh(a: Array, o: Item, l: Array) -> void:
	var seat: Transform3D = l[1]
	var src: Array = o.skin.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var base: int = a[Mesh.ARRAY_VERTEX].size()
	var spot: Vector2 = l[3]
	a[Mesh.ARRAY_VERTEX].append_array(seat * p)
	a[Mesh.ARRAY_NORMAL].append_array(Transform3D(seat.basis, Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	a[Mesh.ARRAY_TEX_UV].append_array(src[Mesh.ARRAY_TEX_UV])
	var uv2 := PackedVector2Array()
	uv2.resize(p.size())
	var was: Vector2 = l[4]                                      # how brown and molten it was there when this was laid on it, see topping.gdshader
	uv2.fill(spot / WIDE + Vector2(0.5, 0.5) + 2.0 * Vector2(int(was.x * 80.0), int(was.y * 80.0)))
	a[Mesh.ARRAY_TEX_UV2].append_array(uv2)
	var c := PackedColorArray()
	c.resize(p.size())
	c.fill(Color(_lifts(spot) / LIFT, clampf(float(l[2]) / TALL, 0.0, 1.0), clampf(_done(o), 0.0, 1.0), _rng.randf()))
	a[Mesh.ARRAY_COLOR].append_array(c)
	var place := Transform3D(Basis(), o.mid if o is Food else Vector3.ZERO) * p
	a[Mesh.ARRAY_CUSTOM0].append_array(place.to_byte_array().to_float32_array())
	var t: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(p.size()))      # chopped food has its corners one after the other
	if base:
		for i in t.size():
			t[i] += base
	a[Mesh.ARRAY_INDEX].append_array(t)


## What the oven has made of something on it. `b`: a bite as it was put on (see Morsel.bite), `s`: how brown, molten and risen it is there now,
## `was`: how brown and molten it was when this was laid there
func baked_bite(b: Dictionary, s: Vector3, was: Vector2) -> Dictionary:
	var o := b.duplicate(true)
	var hot := maxf(0.0, s.y - was.y)
	var tan := maxf(0.0, s.x * 1.25 - was.x)
	if hot > 0.02:
		o.how = "oven"
		o.done = minf(2.0, float(b.done) + hot * 1.05 + maxf(0.0, tan - Browning.BROWN) * 1.6)
		o.brown = minf(Browning.COAL, float(b.brown) + tan * 0.85)
		o.black = maxf(b.black, smoothstep(Browning.DARK, Browning.COAL, tan))
		o.dry = clampf(float(b.dry) + tan * 0.45, 0.0, 1.0)
	o.heat = 20.0 + 72.0 * warm
	return o


## and of the dough itself
func crust_bite() -> Dictionary:
	var tan := 0.0
	var up := 0.0
	var black := 0.0
	for k in brown.size():
		tan += brown[k] / brown.size()
		up += rise[k] / rise.size()
		black += smoothstep(Browning.DARK, Browning.COAL, brown[k]) / brown.size()
	var tastes := {}                                         # what was kneaded into it: salt, herbs
	for k: String in dough.mix:
		if k.begins_with("~"):
			tastes[k.substr(1)] = float(dough.mix[k])
	return {kind = "dough", grams = dough.grams(), size = dough.radius * 2.0, done = minf(2.0, up * 0.75 + smoothstep(0.05, 0.40, tan) * 0.35 + maxf(0.0, tan - Browning.BROWN) * 1.6),
			brown = tan, black = black, dry = clampf(tan * 0.5, 0.0, 1.0), gave = 0.0, fine = 0.0, how = "oven" if up > 0.1 else "", tastes = tastes, soaked = {}, mix = {}, heat = 20.0 + 72.0 * warm}


## all of it, for the Dish
func bites() -> Array:
	var out := [crust_bite()]
	out[0].soaked = poured_ml(sauce_ml())
	var all := Morsels.at(dough.kitchen)
	for id: int in laid:
		if all and is_instance_valid(laid[id][0]):
			var s := state_at(laid[id][3])
			out.append(baked_bite(all.bite(laid[id][0]), Vector3(s.x / 1.25, s.y, 0.0), laid[id][4]))
	var s := Vector2.ZERO
	for k in melt.size():
		s += Vector2(brown[k], melt[k]) / melt.size()
	for kind: String in strewn:
		if strewn[kind].ml > 0.0:
			out.append(baked_bite(strewn_bite(kind, strewn[kind].ml), Vector3(s.x / 1.25, s.y, 0.0), Vector2.ZERO))
	return out


static func strewn_bite(kind: String, ml: float) -> Dictionary:
	return {kind = Strewn.eaten_as(kind), grams = ml * Strewn.HEAVY, size = float(Strewn.KINDS[kind].r) * 2.0, done = 0.0, brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0, fine = 0.0, how = "", tastes = {}, soaked = {}, mix = {}, heat = 20.0}


func _done(o: Item) -> float:
	var m := Morsels.at(dough.kitchen)
	return m.of(o).done if m else 0.0


# ---------------------------------------------------------------- baking

## `heat`: (place in the world, facing) -> 0 to 1, see cooking/heat.gd
func bake(dt: float, heat: Callable) -> void:
	if _stale:
		_shape()
		_lift_again()
	var heats := PackedFloat32Array()
	heats.resize(AROUND * OUT)
	var t := dough.global_transform
	for j in OUT:
		var q := (j + 0.5) / OUT
		for i in AROUND:
			var a := TAU * (i + 0.5) / AROUND
			var d := Vector3(cos(a), 0, sin(a))
			var h: float = heat.call(t * (d * q * far(a) + Vector3.UP * 0.015), (t.basis * (d * smoothstep(0.75, 1.0, q) * 0.8 + Vector3.UP)).normalized())
			var k := j * AROUND + i
			heats[k] = h
			rise[k] = minf(1.0, rise[k] + h * 0.13 * dt * (1.0 - smoothstep(0.35, 0.6, brown[k])))
			melt[k] = minf(1.0, melt[k] + maxf(0.0, h - 0.10) * 0.085 * dt)
	Browning.step(brown, wet, heats, dt * 0.75)
	var all := 0.0
	for h in heats:
		all += h
	warm = maxf(warm, minf(1.0, all / heats.size()))
	if _own:
		_soften_late(dt, 0.0, heats)
	_new.state = true
	if not _done_with and baked():
		_becomes_one()


## the dough has got another risen shape: the pieces go up differently too
func _lift_again() -> void:
	for kind: String in _heaps:
		(_heaps[kind][0] as Node).queue_free()
	_heaps.clear()
	for id: int in laid:
		if is_instance_valid(laid[id][0]) and not _hops.has(id):
			_join[id] = true
	if _join:
		_join_up()
	for kind: String in strewn:
		var s: Dictionary = strewn[kind]
		if Strewn.KINDS[kind].part != "":
			for i: int in s.n:
				var c: Color = s.notes[i]
				c.b = _lifts(Vector2(c.r - 0.5, c.g - 0.5) * WIDE) / LIFT
				s.notes[i] = c
				s.heap.set_instance_custom_data(i, c)


## it bakes, or did: nothing can be taken off it any more
func baked() -> bool:
	return melt[0] > 0.25


var _done_with := false


## The cheese holds everything now: a hand that points at a mushroom means the pizza, and carries it flat from below
func _becomes_one() -> void:
	_done_with = true
	for id: int in laid:
		_hold(laid[id][0])
	var c := dough.card.duplicate()
	c.palm = 14.0
	c.grips = Dough.TRAY.grips
	dough.card = c


static func _hold(o: Variant) -> void:
	if is_instance_valid(o):
		o.by_spoon = true
		o.settle()


var stamp := 0                           # another number whenever something on it has changed


func _show() -> void:
	if _new:
		stamp += 1
	if _new.has("cover"):
		_img.cover.set_data(MAP, MAP, false, Image.FORMAT_RGBA8, _cover)
		_tex.cover.update(_img.cover)
	if _new.has("hue"):
		_img.hue.set_data(MAP, MAP, false, Image.FORMAT_RGB8, _hue)
		_tex.hue.update(_img.hue)
	if _new.has("state"):
		var b := PackedByteArray()
		b.resize(AROUND * OUT * 3)
		for i in AROUND * OUT:
			b[i * 3] = int(clampf(brown[i] / Browning.COAL, 0.0, 1.0) * 255.0)
			b[i * 3 + 1] = int(clampf(melt[i], 0.0, 1.0) * 255.0)
			b[i * 3 + 2] = int(clampf(rise[i], 0.0, 1.0) * 255.0)
		for q in 3:                                              # the innermost ring is one place
			var all := 0
			for i in AROUND:
				all += b[i * 3 + q]
			for i in AROUND:
				b[i * 3 + q] = int((b[i * 3 + q] + 3.0 * all / AROUND) / 4.0)
		_img.state.set_data(AROUND, OUT, false, Image.FORMAT_RGB8, b)
		_tex.state.update(_img.state)
		_own_ones()
	_new.clear()
	for m in _mats:
		m.set_shader_parameter("burns", burns)
		m.set_shader_parameter("blaze", blaze)


# ---------------------------------------------------------------- for friends who come later

const KEPT := ["brown", "wet", "melt", "rise", "sauce", "_cover", "_hue", "_high", "_low", "_lowb", "warm", "_own", "poured"]


## all there is to know about it, besides its dough and the things on it
func state() -> Dictionary:
	_let_down()
	var out := {rng = _rng.state, laid = {}, strewn = {}}
	for k: String in KEPT:
		out[k] = get(k)
	for id: int in laid:
		var l: Array = laid[id]
		out.laid[id] = [l[1], l[2], l[3], l[4]]
	for kind: String in strewn:
		var s: Dictionary = strewn[kind]
		out.strewn[kind] = [s.ml, s.n, s.ways, s.seats, s.notes, s.late]
	return out


## `w` comes from another PC's state(). Everything that lies on it has to be there already
func become(w: Dictionary) -> void:
	for id: int in w.laid:
		var o := dough.kitchen.thing(id)
		if o:
			lay(o, w.laid[id][0], false)
			laid[id] = [o] + (w.laid[id] as Array)
	for kind: String in w.strewn:
		if Strewn.KINDS.has(kind):
			var s := _heap_of(kind)
			var l: Array = w.strewn[kind]
			s.ml = l[0]
			s.n = mini(l[1], Strewn.KINDS[kind].most)
			s.ways = l[2]
			s.seats = l[3]
			s.notes = l[4]
			s.late = l[5]
			for i: int in s.n:
				_draw_one(s, i)
			s.heap.visible_instance_count = s.n
	for k: String in KEPT:
		if typeof(w[k]) == typeof(get(k)) and (not w[k] is PackedFloat32Array and not w[k] is PackedByteArray or w[k].size() == get(k).size()):
			set(k, w[k])
	_rng.state = w.rng
	_ml = -1.0
	_carried = 0.0
	_stale = false
	_shape()
	_lift_again()
	if baked():
		_becomes_one()
	for what: String in ["cover", "hue", "state"]:
		_new[what] = true
	_show()
