class_name Stream
extends MeshInstance3D
## Soup on its way down. A string of knots leaves the lip and every knot falls on its own, so a stream that is swung swings,
## a stream that gets less thins out, and the last of it falls as drops.

signal landed(at: Vector3, speed: Vector3, ml: float)

const KNOTS := 36
const SIDES := 8
const BEAT := 1.0 / 60.0         # a knot this often
const FAT := 1.35                # a little more than life
const SLOW := 0.13               # so much slower than water honey falls
const COILS := 19                # that many of the knots lie in folds where it comes down
static var _net: ArrayMesh

var mat := ShaderMaterial.new()
var busy := false                # something is in the air
var floor_y := func(_p: Vector3) -> float: return Kitchen.TOP
var folds := 0.0                 # 1: honey. It comes down slowly and lays itself in rings
var _knots := []                 # [place, speed, ml a second, lip half width, age, new, the first of its own piece]
var _wait := 0.0


func _init() -> void:
	if _net == null:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var t := PackedInt32Array()
		for i in KNOTS:
			for s in SIDES + 1:
				v.append(Vector3(s, i, 0) * 0.001)
				uv.append(Vector2(TAU * s / SIDES, i))
		for i in KNOTS - 1:
			for s in SIDES:
				var a := i * (SIDES + 1) + s
				t.append_array([a, a + SIDES + 1, a + 1, a + 1, a + SIDES + 1, a + SIDES + 2])
		var m := []
		m.resize(Mesh.ARRAY_MAX)
		m[Mesh.ARRAY_VERTEX] = v
		m[Mesh.ARRAY_NORMAL] = v
		m[Mesh.ARRAY_TEX_UV] = uv
		m[Mesh.ARRAY_INDEX] = t
		_net = ArrayMesh.new()
		_net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	mesh = _net
	mat.shader = preload("res://liquid/stream.gdshader")
	mat.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	mat.render_priority = 110
	material_override = mat
	layers = Item.IN_A_POT                                   # not lit by the coals under the pot it falls into
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false


## the soup leaves the lip here, this fast, this much
func pour(lip: Vector3, out: Vector3, rate: float, half: float, across: Vector3, dt: float) -> void:
	mat.set_shader_parameter("across", across)
	if _lip_was != Vector3.INF and lip.distance_to(_lip_was) > 0.05:      # it runs over somewhere else now
		_lip_was = Vector3.INF
	var apart := _lip_was == Vector3.INF
	_wait += dt
	var n := 0
	while _wait >= BEAT:
		_wait -= BEAT
		n += 1
	for i in n:                                              # more than one in a slow frame: spread them out
		var ago := BEAT * (n - 1 - i) + _wait
		var from := lip.lerp(_lip_was if _lip_was != Vector3.INF else lip, clampf(ago / maxf(dt, 0.001), 0.0, 1.0))
		_knots.append([from + out * ago + Vector3.DOWN * 0.5 * _pull() * ago * ago, out * lerpf(1.0, 0.25, folds) + Vector3.DOWN * _pull() * ago, rate, half, ago, true, apart])
		apart = false
	_lip_was = lip
	_lip = lip
	_open = true


var _lip := Vector3.ZERO
var _lip_was := Vector3.INF
var _open := false


func _pull() -> float:
	return 9.8 * lerpf(1.0, SLOW, folds)


func frame(dt: float) -> void:
	if not _open:
		_lip_was = Vector3.INF
		_wait = 0.0
	for k: Array in _knots:
		if k[5]:                                             # only just left the lip, already where it belongs
			k[5] = false
			continue
		k[1] += Vector3.DOWN * _pull() * dt
		k[0] += k[1] * dt
		k[4] += dt
	while _knots.size() > 0:
		var k: Array = _knots[0]
		var y: float = floor_y.call(k[0] - k[1] * dt)        # seen from where it just was: now it may be right through a bowl
		if k[0].y > y:
			break
		var back: float = clampf((y - k[0].y) / maxf(-k[1].y, 0.1), 0.0, 0.05)
		landed.emit(Vector3(k[0].x, y, k[0].z) - Vector3(k[1].x, 0, k[1].z) * back, k[1], float(k[2]) * BEAT)
		var deep := minf(1.0, 0.005 / maxf(y - k[0].y, 0.0001))      # just under the top and no further: a bowl is thin, and a slow phone takes long steps
		_under = [(k[0] as Vector3) - (k[1] as Vector3) * back * (1.0 - deep), k[1], k[2], k[3], k[4], false, false]
		_knots.pop_front()
	busy = _knots.size() > 0
	visible = busy
	if busy:
		_draw(_open)
	else:
		_under = []
	_open = false


var _under := []                 # the last knot that went in: the stream is drawn down to it


func _draw(open: bool) -> void:
	# at most KNOTS places along the string, evenly spread
	var line := _knots.duplicate()
	if _under:
		line.push_front(_under)
	if open:
		line.push_back([_lip, line[-1][1], line[-1][2], line[-1][3], 0.0, false, false])
		var in_ := Vector3(line[-1][1].x, 0.0, line[-1][1].z).limit_length(1.0)      # and on over the lip into the vessel: cut off right there it hung in the air
		for far: float in [0.3, 0.6, 1.0]:
			line.push_back([_lip - in_.normalized() * 0.016 * far + Vector3.UP * 0.0008 * far, line[-1][1], line[-1][2], line[-1][3], -0.02 * far, false, false])
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var low := Vector3.INF
	var high := -Vector3.INF
	var m := line.size()
	var ends := PackedInt32Array()                           # after which knot a piece ends. It is one sleeve, thin as a thread between two pieces
	for i in range(1, m):
		if line[i][6]:
			ends.append(i - 1)
	var coils := COILS if folds > 0.3 and _under else 0
	var round_ := fmod(Time.get_ticks_msec() * 0.001 * 9.0, TAU)
	for i in KNOTS:
		var f := (m - 1.0) * maxf(i - coils, 0.0) / (KNOTS - 1.0 - coils) if m > 1 else 0.0
		var k: Array = line[mini(int(f), m - 1)]
		var o: Array = line[mini(int(f) + 1, m - 1)]
		var t := f - int(f)
		var end := 1.0                                       # round at both ends
		if _under.is_empty():
			end = minf(end, f / 2.5)
		if not open:
			end = minf(end, (m - 1.0 - f) / 2.5)
		for e in ends:
			end = minf(end, (e - f if f <= e else maxf(f - e - 1.0, 0.0)) / 2.5)
			if int(f) == e:
				t = roundf(t)
		end = sqrt(maxf(end, 0.0))
		var p: Vector3 = (k[0] as Vector3).lerp(o[0], t)
		var age: float = lerpf(k[4], o[4], t)
		var rate: float = lerpf(k[2], o[2], t)
		var v: float = (k[1] as Vector3).lerp(o[1], t).length()
		# as much soup passes everywhere: faster means thinner. A wide lip gives a sheet, which pulls itself together to a rope
		# and swings a little wider and narrower on the way
		var r := sqrt(rate * 1e-6 / maxf(v, 0.25) / PI) * FAT
		var half: float = maxf(r, r + (float(k[3]) - r) * exp(-maxf(age, 0.0) * 10.0) * lerpf(cos(age * 21.0), 1.0, folds))
		if float(k[3]) > r:
			half = maxf(half, r * 0.72)
		var depth := clampf(r * r / half, 0.0009, half)
		if folds > 0.3:
			half = lerpf(half, maxf(r, half * 0.4), folds)
			depth = lerpf(depth, half, folds)
			if coils:                                        # the string goes round and round just over the place where it lands
				var c := float(coils - i)
				var up := p.y - (_under[0] as Vector3).y if c <= 0.0 else 0.0
				var ring := 0.0150 * folds * smoothstep(0.07, 0.0, up) * (1.0 if c <= 0.0 else 0.85 + 0.6 * c / coils)
				var a_ := round_ - up * 38.0 - maxf(c, 0.0) * 0.62
				p += Vector3(cos(a_), 0.0, sin(a_)) * ring + Vector3.UP * (0.015 * folds * (1.0 - maxf(c, 0.0) / coils) * smoothstep(0.05, 0.0, up))
				if c > 0.0:
					end *= 1.0 - 0.55 * c / coils                  # and sinks in
		low = low.min(p)
		high = high.max(p)
		a.append(Vector4(p.x, p.y, p.z, maxf(half * end, 0.0001)))
		b.append(Vector4(maxf(depth * end, 0.0001), fmod(Time.get_ticks_msec() * 0.001, 500.0) - age, rate, age))
	mat.set_shader_parameter("knots", a)
	mat.set_shader_parameter("shape", b)
	Around.box(self, low, high, 0.15)


func dye(c: Color, cloud: float, murk := 340.0) -> void:
	mat.set_shader_parameter("murk", murk)
	mat.set_shader_parameter("colour", Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("cloud", cloud)
