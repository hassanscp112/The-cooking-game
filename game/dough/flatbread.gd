class_name Flatbread
extends Item
## A flat bread, soft all the way: it lies, hangs from the hand that holds it, is hung over something, or is wrapped round a filling.
## It bends by itself, whoever holds it. Its own space: X across, Z along its length, Y up; zero is the middle of its inside, and that is
## the side that looks up. Wrapped, the filling lies on y = 0 along Z.
##
##   wrap(length, width, thickness, shut)   round something this large. shut: 0 lies open, 0.5 both sides stand up, 1 closed, one side over the other
##   hang(a, b, r)                          over the line from a to b, in its own space, that is r thick: a cloth over a skewer
##   flat()                                 neither: it lies, or hangs from the hand
##   soak(place, grams, color)              fat or sauce runs into it, at a place in the world. Every device calls it by itself
##   put_in(entry)                          something lies in it now, see `filling`. One device calls it, the others hear of it
##   over_it(place)                         where a place on the flat bread has moved to
##   eaten_to(share)                        bitten off from its -Z end. edge() says where that end is now
## The shape itself is worked out in flatbread.gdshader; path(), _goes() here are the same sums.

signal filled                    # the list has changed

const HALF := Vector2(0.133, 0.171)      # a ready one, half of it, metres
const ACROSS := 25               # points
const ALONG := 23
const MAP := 40                  # dots of its picture of brown and stains, across and along
const WIDE := 0.40               # and so many metres they cover
const THICK := 0.0065

var how := "flat"                # flat, wrap, hang
var roll := Vector4(0.2, 0.04, 0.03, 0.0)        # length, width, thickness, shut: what it should be
var shown := Vector4(0.2, 0.04, 0.03, 0.0)       # and as you see it now
var eaten := 0.0
var grams := 95.0
var filling: Array[Dictionary] = []      # {place = Vector3 on the flat bread, length, width, thick, turn, grams, bites = [what Morsel.bite() gives], own = your bytes, by = "your name"}
var stains: Array = []           # [x, z, grams, color]
var baked: PackedByteArray       # MAP x MAP x 4: brown inside, brown outside, flour, how much of it is baked
var salt := 0.0                  # kneaded into its dough, grams

static var _net: ArrayMesh
static var _maps := {}           # the ready ones, a few to choose from
static var _nothing: ShaderMaterial

var _mat := ShaderMaterial.new()
var _stain: Image
var _stain_tex: ImageTexture
var _ways := Vector4(1, 0, 0, 0)
var _late := Vector4(1, 0, 0, 0)
var _shut_late := 0.0
var _pinch := 0.0                        # a fist closes it at its lower end, however open it is above
var _line := Transform3D()
var _over := Vector2(0.02, 0.1)
var _held := Vector4(0, 0, 0.16, 0)
var _bounce := 0.0               # how much further it hangs because it was moved
var _bounce_v := 0.0
var _was := Vector3.INF
var _was_v := Vector3.ZERO
var _awake := 1.0                # seconds it still has to be looked after
var _aimed := false
var _body := ""                  # which simple shape it has now
var _asked := 0.0                # seconds since somebody hung it over something


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	if _net == null:
		_net = make_net(ready_rim())
	skin = MeshInstance3D.new()
	skin.mesh = _net
	skin.custom_aabb = AABB(Vector3(-0.32, -0.32, -0.32), Vector3(0.64, 0.64, 0.64))
	_mat.shader = preload("res://dough/flatbread.gdshader")
	_mat.set_shader_parameter("paint", preload("res://dough/dough.png"))
	_mat.set_shader_parameter("thick", THICK)
	skin.material_override = _mat
	add_child(skin)
	_wide = 0.15
	_looks(ready_map(id % 3))
	_fit()


# ---------------------------------------------------------------- what others ask of it

func wrap(length: float, width: float, thickness: float, shut: float) -> void:
	how = "wrap"
	roll = Vector4(clampf(length, 0.04, 0.40), clampf(width, 0.012, 0.12), clampf(thickness, 0.010, 0.07), clampf(shut, 0.0, 1.0))
	if _ways.y < 0.02:                                       # it wasn't wrapped at all: nothing to come from
		shown = Vector4(roll.x, roll.y, roll.z, shown.w)
	_awake = 1.0
	_fit()


func hang(a: Vector3, b: Vector3, r: float) -> void:
	how = "hang"
	_asked = 0.0
	var z := b - a
	z = z.normalized() if z.length() > 0.001 else Vector3.BACK
	var up := (global_basis.inverse() * Vector3.UP).normalized()
	var x := up.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	_line = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
	_over = Vector2(maxf(r, 0.004), a.distance_to(b) * 0.5)
	_awake = 1.0


func flat() -> void:
	if how != "flat":
		how = "flat"
		roll.w = 0.0
		_awake = 1.0
		_fit()


func shut() -> bool:
	return how == "wrap" and roll.w > 0.8


func soak(place: Vector3, much: float, color: Color) -> void:
	if much <= 0.0 or stains.size() > 90:
		return
	var q := flat_of(place)
	var one := [snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(much, 0.1), color]
	stains.append(one)
	_splash(one)


func put_in(entry: Dictionary) -> void:
	var b := kitchen.get_node_or_null("Bakery/Breads")
	if b:
		b.put_in(self, entry)


## it is in it now, on this device
func take_in(entry: Dictionary) -> void:
	filling.append(entry)
	mass = 0.001 * (grams + filling.reduce(func(sum: float, e: Dictionary) -> float: return sum + float(e.get("grams", 0.0)), 0.0))
	filled.emit()


## how large all of it is together, for wrap(): length, width, thickness
func full() -> Vector3:
	var from := INF
	var to := -INF
	var much := 0.0
	for e in filling:
		var at: Vector3 = e.get("place", Vector3.ZERO)
		var l := float(e.get("length", 0.10))
		var w := float(e.get("width", 0.03))
		var turn := float(e.get("turn", 0.0))
		var half := 0.5 * (absf(cos(turn)) * l + absf(sin(turn)) * w)
		from = minf(from, at.z - half)
		to = maxf(to, at.z + half)
		much += l * w * float(e.get("thick", 0.02))
	if from > to:
		return Vector3(0.12, 0.02, 0.014)
	var long := clampf(maxf(absf(from), absf(to)) * 2.0, 0.08, 0.30)
	var thick := clampf(sqrt(much / maxf(to - from, 0.03) * 0.75), 0.018, 0.050)
	return Vector3(long, clampf(much / maxf(to - from, 0.03) / thick, 0.026, 0.075), thick)


func empty_it() -> void:
	filling.clear()
	filled.emit()


func eaten_to(share: float) -> void:
	eaten = clampf(share, 0.0, 1.0)
	_mat.set_shader_parameter("bitten", edge() if eaten > 0.0 else -1.0)


## where it is bitten off now: so far along its own Z, metres
func edge() -> float:
	return lerpf(-HALF.y - 0.01, HALF.y + 0.01, eaten)


## where a place on the flat bread (x, z, y above its inside) has moved to, and how it is turned there. In its own space
func over_it(p: Vector3) -> Transform3D:
	var q := Vector2(p.x, p.z)
	var m := pow(clampf(q.length() / _rim_at(q), 0.0, 1.0), 2.0)
	const E := 0.005
	var x := (_goes(q + Vector2(E, 0), m) - _goes(q - Vector2(E, 0), m)).normalized()
	var z := (_goes(q + Vector2(0, E), m) - _goes(q - Vector2(0, E), m)).normalized()
	var y := z.cross(x).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), _goes(q, m) + y * p.y)


## and back: which place of the flat bread is nearest to this place in the world
func flat_of(place: Vector3) -> Vector2:
	var p := global_transform.affine_inverse() * place
	if how == "flat" and holders.is_empty():
		return Vector2(p.x, p.z).limit_length(_rim_at(Vector2(p.x, p.z)))
	var best := Vector2.ZERO
	var least := INF
	for i in 11:
		for j in 13:
			var q := Vector2((i - 5) * 0.2 * HALF.x, (j - 6) / 6.0 * HALF.y)
			if q.length() < _rim_at(q):
				var d := _goes(q, 0.3).distance_squared_to(p)
				if d < least:
					least = d
					best = q
	return best


# ---------------------------------------------------------------- the same sums as in its shader

static func path(s: float, f: float, r: float, g: float, top: float, most: float) -> Vector2:
	var p := Vector2.ZERO
	var a := 0.0
	for i in 4:
		var l := minf(s, f if i == 0 else g if i % 2 == 1 else top)
		p += Vector2(cos(a), sin(a)) * l
		s -= l
		var t := minf(s / r, minf(PI * 0.5, maxf(most - a, 0.0)))
		p += r * Vector2(sin(a + t) - sin(a), cos(a) - cos(a + t))
		a += t
		s -= t * r
	return p + Vector2(cos(a), sin(a)) * s


func _wrapped(q: Vector2, shut_: float) -> Vector3:
	shut_ = lerpf(shut_, 1.0, _pinch * smoothstep(0.030, 0.085, q.y))
	var e := smoothstep(shown.x * 0.5 - 0.02, shown.x * 0.5 + 0.045, absf(q.y)) * smoothstep(0.35, 1.0, shut_)
	var w := maxf(shown.y * (1.0 - 0.30 * e), 0.014)
	var t := maxf(shown.z * (1.0 - 0.55 * e), 0.012)
	var r := minf(w, t) * 0.5
	var left := THICK * 1.2 if q.x <= 0.0 else 0.0
	var most := 1.45 * smoothstep(0.0, 0.5, shut_) + 3.3 * (smoothstep(0.62, 1.0, shut_) if left > 0.0 else smoothstep(0.5, 0.82, shut_))
	var p := path(absf(q.x), w * 0.5 - r, r + left, maxf(t - 2.0 * r - left, 0.0), w - 2.0 * r + 2.0 * left, most)
	return Vector3(-p.x if left > 0.0 else p.x, p.y, q.y)


func _hung(q: Vector2) -> Vector3:
	var p := path(absf(q.x), 0.0, _over.x + THICK, 1.0, 0.0, 1.42)
	var far := maxf(absf(q.y) - _over.y, 0.0)
	var t := minf(far / 0.035, 1.25)
	var z := minf(absf(q.y), _over.y) + 0.035 * sin(t) + maxf(far - t * 0.035, 0.0) * cos(t)
	var y := -p.y - 0.035 * (1.0 - cos(t)) - maxf(far - t * 0.035, 0.0) * sin(t)
	return _line * Vector3(signf(q.x) * p.x, y, signf(q.y) * z)


func _carried(q: Vector2) -> Vector3:
	var d := q - Vector2(_held.x, _held.y)
	var s := maxf(d.length(), 1e-4)
	d /= s
	var r := _held.z * (1.0 + 0.22 * sin(3.0 * atan2(d.y, d.x) + 1.0))
	var t := minf(s / r, 1.30)
	var on := maxf(s - t * r, 0.0)
	var out := r * sin(t) + on * cos(t)
	return Vector3(_held.x + d.x * out, 0, _held.y + d.y * out) + _down() * (r * (1.0 - cos(t)) + on * sin(t))


func _goes(q: Vector2, m: float) -> Vector3:
	var w := _ways.lerp(_late, m)
	var p := w.x * Vector3(q.x, 0, q.y)
	if w.y > 0.001:
		p += w.y * _wrapped(q, lerpf(shown.w, _shut_late, m))
	if w.z > 0.001:
		p += w.z * _hung(q)
	if w.w > 0.001:
		p += w.w * _carried(q)
	return p


func _down() -> Vector3:
	return (drawn().basis.inverse() * Vector3.DOWN).normalized()


# ---------------------------------------------------------------- how it moves

func hold_changed() -> void:
	super()
	_was = Vector3.INF
	if holders and how != "wrap":
		var p := holders[0].grip * Hand.PALM
		_held = Vector4(p.x, p.z, 0.16, 0)
	_awake = 1.0


func _process(dt: float) -> void:
	_light_up()
	if holders:
		_awake = maxf(_awake, 0.3)
	if _awake <= 0.0:
		return
	_awake -= dt
	_asked += dt
	if how == "hang" and _asked > 0.25:                      # nobody hangs it over anything any more
		flat()
	var want := Vector4(0, 1, 0, 0) if how == "wrap" else Vector4(0, 0, 1, 0) if how == "hang" else Vector4(0, 0, 0, 1) if holders else Vector4(1, 0, 0, 0)
	if holders and how == "flat":
		_swing(dt)
	var soon := 1.0 - exp(-dt * 17.0)
	_ways = _ways.lerp(want, soon)
	_late = _late.lerp(_ways, 1.0 - exp(-dt * 15.0))
	shown = shown.lerp(roll, soon)
	_shut_late = lerpf(_shut_late, shown.w, 1.0 - exp(-dt * 13.0))
	_pinch = lerpf(_pinch, float(holders.size() > 0 and how == "wrap"), 1.0 - exp(-dt * 13.0))
	_mat.set_shader_parameter("pinch", _pinch)
	_mat.set_shader_parameter("ways", _ways)
	_mat.set_shader_parameter("ways_late", _late)
	_mat.set_shader_parameter("roll", shown)
	_mat.set_shader_parameter("shut_late", _shut_late)
	if _ways.z > 0.001:
		_mat.set_shader_parameter("line", _line)
		_mat.set_shader_parameter("over", _over)
	if _ways.w > 0.001:
		_mat.set_shader_parameter("held", _held)
		_mat.set_shader_parameter("down", _down())


## a soft thing in a hand that moves: it hangs lower when it is lifted, flies up when it is lowered, and swings out
func _swing(dt: float) -> void:
	var at := drawn().origin
	if _was == Vector3.INF or dt <= 0.0:
		_was = at
		_was_v = Vector3.ZERO
	var v := (at - _was) / maxf(dt, 0.001)
	var push := clampf((v.y - _was_v.y) / maxf(dt, 0.001) * 0.02, -3.0, 3.0)
	_was = at
	_was_v = _was_v.lerp(v, 0.5)
	_bounce_v += (-_bounce * 190.0 - _bounce_v * 9.0 + push * 30.0) * minf(dt, 0.03)
	_bounce = clampf(_bounce + _bounce_v * minf(dt, 0.03), -0.45, 0.8)
	_held.z = 0.165 / (1.0 + _bounce)


func _light_up() -> void:
	var o := skin.material_overlay
	if o == _nothing and o != null or o == null and not _aimed:
		return
	_aimed = o != null
	if o:
		if _nothing == null:
			_nothing = ShaderMaterial.new()
			_nothing.shader = Shader.new()
			_nothing.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never; void vertex() { VERTEX = vec3(0.0); }"
		skin.material_overlay = _nothing
	_mat.set_shader_parameter("aimed", 1.0 if _aimed else 0.0)


# ---------------------------------------------------------------- its simple shape, for hands and tables

func _fit() -> void:
	var now := "roll %d %d" % [roundi(roll.z * 200.0), roundi(roll.x * 50.0)] if how == "wrap" and roll.w > 0.45 else "flat"
	if now == _body:
		return
	_body = now
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()
	if now == "flat":
		card.solid = [{box = Vector3(0, -THICK * 0.5, 0), half = Vector3(HALF.x * 0.94, THICK * 0.5 + 0.001, HALF.y * 0.94), base = -THICK}]
		card.grips = [{edge = Vector2(HALF.x * 0.93, HALF.y * 0.93), y = -THICK * 0.5}]
	else:
		var r := maxf(roll.y, roll.z) * 0.5 + THICK
		var y := roll.z * 0.5
		card.solid = [{box = Vector3(0, y, 0), half = Vector3(roll.y * 0.5 + THICK, roll.z * 0.5 + THICK, HALF.y * 0.9), base = -THICK}]
		card.grips = [{bar = Vector3(0, y, 0.10), to = Vector3(0, y, -0.02), r = r, back = Vector3(0, 1, 0.0), diag = 60.0, any = true}]
	ShapeMath.add_bodies(card.solid, self)


func shapes_middle() -> Vector3:
	return Vector3(0, roll.z * 0.5 if _body != "flat" else 0.0, 0)


# ---------------------------------------------------------------- how it looks

## brown and flour, from outside: MAP x MAP x 4 bytes
func _looks(map: PackedByteArray) -> void:
	baked = map
	_mat.set_shader_parameter("baked", ImageTexture.create_from_image(Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGBA8, map)))


func _splash(one: Array) -> void:
	if _stain == null:
		_stain = Image.create_empty(MAP, MAP, false, Image.FORMAT_RGBA8)
		_stain_tex = ImageTexture.create_from_image(_stain)
		_mat.set_shader_parameter("stains", _stain_tex)
	var c: Color = one[3]
	var r := clampf(0.006 + 0.010 * sqrt(float(one[2])), 0.008, 0.045)
	var at := Vector2(one[0], one[1])
	var span := ceili(r * 1.5 / WIDE * MAP)
	var mid := Vector2i(((at / WIDE + Vector2(0.5, 0.5)) * MAP).floor())
	for y in range(maxi(0, mid.y - span), mini(MAP, mid.y + span + 1)):
		for x in range(maxi(0, mid.x - span), mini(MAP, mid.x + span + 1)):
			var d := ((Vector2(x, y) + Vector2(0.5, 0.5)) / MAP - Vector2(0.5, 0.5)) * WIDE - at
			var reach := r * (1.0 + 0.28 * sin(d.angle() * 3.0 + at.x * 90.0) + 0.14 * sin(d.angle() * 7.0 + at.y * 70.0))
			var much := smoothstep(reach * 1.25, reach * 0.55, d.length()) * c.a
			if much > 0.01:
				var had := _stain.get_pixel(x, y)
				var a := had.a + (1.0 - had.a) * much
				var mixed := had.lerp(c, much / maxf(a, 0.001))
				mixed.a = a
				_stain.set_pixel(x, y, mixed)
	_stain_tex.update(_stain)


## the outline of a ready one: how far out its rim is, all the way round
static func ready_rim() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 72:
		var a := TAU * i / 72.0
		var r := pow(pow(absf(cos(a)) / HALF.x, 2.5) + pow(absf(sin(a)) / HALF.y, 2.5), -1.0 / 2.5)
		out.append(r * (1.0 + 0.012 * sin(a * 3.0 + 0.7) + 0.010 * sin(a * 7.0 + 2.0)))
	return out


var _rim := PackedFloat32Array()         # empty: as a ready one

func _rim_at(q: Vector2) -> float:
	if _rim.is_empty():
		_rim = ready_rim()
	var a := fposmod(q.angle() / TAU, 1.0) * 72.0
	return lerpf(_rim[int(a) % 72], _rim[(int(a) + 1) % 72], a - floorf(a))


static func make_net(rim: PackedFloat32Array) -> ArrayMesh:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for side in 2:
		for j in ALONG:
			for i in ACROSS:
				var u := Vector2(i * 2.0 / (ACROSS - 1) - 1.0, j * 2.0 / (ALONG - 1) - 1.0)
				var m := maxf(absf(u.x), absf(u.y))
				var a := fposmod(u.angle() / TAU, 1.0) * 72.0
				var q := u.normalized() * m * lerpf(rim[int(a) % 72], rim[(int(a) + 1) % 72], a - floorf(a))
				var puff := 0.5 + 0.5 * sin(q.x * 71.0 + 2.0 * sin(q.y * 49.0)) * sin(q.y * 63.0 + 1.0)
				p.append(Vector3(q.x, -THICK * side, q.y))
				n.append(Vector3.UP if side == 0 else Vector3.DOWN)
				c.append(Color(THICK / 0.020 * (1.0 - 0.72 * pow(m, 7.0)), m * m, puff * puff * 0.24 * (1.0 - pow(m, 6.0)) if side == 0 else 0.0))
	var all := ACROSS * ALONG
	for j in ALONG - 1:
		for i in ACROSS - 1:
			var a := j * ACROSS + i
			var b := a + ACROSS
			ix.append_array([a, a + 1, b + 1, a, b + 1, b])
			ix.append_array([all + a, all + b + 1, all + a + 1, all + a, all + b, all + b + 1])
	var round_ := PackedInt32Array()                         # its rim
	for i in ACROSS - 1:
		round_.append(i)
	for j in ALONG - 1:
		round_.append(j * ACROSS + ACROSS - 1)
	for i in ACROSS - 1:
		round_.append((ALONG - 1) * ACROSS + ACROSS - 1 - i)
	for j in ALONG - 1:
		round_.append((ALONG - 1 - j) * ACROSS)
	for k in round_.size():
		var a := round_[k]
		var b := round_[(k + 1) % round_.size()]
		ix.append_array([a, all + a, b, b, all + a, all + b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## brown where its blisters touched the iron, some flour still on it
static func ready_map(which: int) -> PackedByteArray:
	if _maps.has(which):
		return _maps[which]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + which * 7
	var brown := [PackedFloat32Array(), PackedFloat32Array()]
	for b: PackedFloat32Array in brown:
		b.resize(MAP * MAP)
	for s in 2:
		brown[s].fill(0.03)
		for k in 60:
			var at := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * HALF
			var r := rng.randf_range(0.005, 0.017)
			var much := rng.randf_range(0.22, 0.60) + (0.22 if rng.randf() < 0.25 else 0.0)
			var long := Vector2.from_angle(rng.randf() * TAU)
			for i in MAP * MAP:
				var d := (Vector2(i % MAP + 0.5, i / MAP + 0.5) / MAP - Vector2(0.5, 0.5)) * WIDE - at
				var l := Vector2(d.dot(long) * 0.7, d.dot(long.orthogonal()) * 1.2).length()
				if l < r * 1.4:
					brown[s][i] = maxf(brown[s][i], much * smoothstep(r * 1.4, r * 0.75, l))
	var out := PackedByteArray()
	for i in MAP * MAP:
		var q := Vector2(i % MAP, i / MAP)
		out.append(int(brown[0][i] * 255.0))
		out.append(int(brown[1][i] * 255.0))
		out.append(int(255.0 * clampf(0.35 + 0.5 * sin(q.x * 0.5 + 1.0) * sin(q.y * 0.4 + which), 0.0, 1.0)))
		out.append(255)
	_maps[which] = out
	return out


# ---------------------------------------------------------------- for a friend who comes late

func pack() -> PackedByteArray:
	return var_to_bytes([how if how == "wrap" else "flat", roll, eaten, grams, filling, stains, salt]).compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data.decompress(1 << 19, FileAccess.COMPRESSION_ZSTD))
	if not a is Array or a.size() != 7:
		return
	grams = a[3]
	salt = a[6]
	filling.clear()
	for e: Variant in a[4]:
		if e is Dictionary:
			take_in(e)
	stains.clear()
	_stain = null
	for s: Variant in a[5]:
		if s is Array and s.size() == 4:
			stains.append(s)
			_splash(s)
	if a[0] == "wrap":
		var r: Vector4 = a[1]
		self.wrap(r.x, r.y, r.z, r.w)
	eaten_to(a[2])
