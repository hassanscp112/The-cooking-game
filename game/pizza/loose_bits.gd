class_name LooseBits
extends MultiMeshInstance3D
## A handful that nobody holds falls apart: every olive and every grain of corn lies by itself, on the table, in a pan, on a soup. It stays one thing
## (one Item, one Bit of Tumble), only this picture of it has many pieces: they fly up one by one when somebody tosses the pan, and roll when it is stirred.
## Everybody works it out alike from how the handful moves, nothing is told.

const MOST := 60                 # more pieces are not drawn, a little larger instead
const WIDEST := 0.062

var food: Handful
var apart := 0.0                 # 0 as the hand let go of it, 1 every piece lies alone
var fly := 0.0
var stirred := 0.0               # radians
var flat := 1.0                  # a leaf that hangs is thinner
var size := 1.0                  # cooked they are smaller, or larger
var far := 0.05                  # how far out they lie
var _n := 0
var _big := 1.0
var _was := Vector3.INF
var _was_up := Vector3.UP
var _dirty := true
var _in: Item = null
var _walls := []
var _rnd := PackedFloat32Array()
var _top := -INF
var _soups: Liquids


func _init(h: Handful) -> void:
	food = h
	_soups = h.kitchen.get_node_or_null("Liquids") as Liquids
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = Strewn.paint(h.kind)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = Strewn.shape(h.kind)
	multimesh.instance_count = MOST
	custom_aabb = AABB(Vector3(-0.12, -0.05, -0.12), Vector3(0.24, 0.35, 0.24))
	var r := RandomNumberGenerator.new()
	r.seed = h.id
	for i in MOST * 6:
		_rnd.append(r.randf())
	count()


## how many there are, and how much room they take
func count() -> void:
	var k: Dictionary = Strewn.KINDS[food.kind]
	var many := maxf(1.0, food.left / ((k.ml[0] + k.ml[1]) * 0.5))
	_n = clampi(ceili(many), 1, MOST)
	_big = pow(many / _n, 1.0 / 3.0) if many > _n else 1.0
	multimesh.visible_instance_count = _n
	far = minf(maxf(float(k.r), 0.003) * (0.30 if k.part == "" else 1.0) * _big * sqrt(_n / 0.52), WIDEST)
	_dirty = true


static var _drop: ArrayMesh


## strands of cheese in the heat from above: each becomes a flat drop, and those run into each other
func melts(much: float) -> void:
	if much < 0.3:
		return
	if _drop == null:
		var uv: PackedVector2Array = Strewn.shape(food.kind).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		_drop = _flat_drop(uv[uv.size() / 2] if uv else Vector2(0.5, 0.5))
	multimesh.mesh = _drop
	size = lerpf(0.55, 1.15, smoothstep(0.3, 1.0, much))
	flat = lerpf(1.6, 1.0, smoothstep(0.3, 1.0, much))
	_dirty = true


static func _flat_drop(paint_at: Vector2) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(0)
	s.set_color(Color.WHITE)
	var rings := [[0.0, 0.0024], [0.0050, 0.0021], [0.0090, 0.0012], [0.0112, 0.0]]
	var at_ := func(i: int, k: int) -> Vector3:
		var a := TAU * k / 11.0
		var r: float = rings[i][0] * (1.0 + 0.16 * sin(2.0 * a + 0.7) + 0.11 * sin(3.0 * a))
		return Vector3(cos(a) * r, rings[i][1], sin(a) * r)
	for i in rings.size() - 1:
		for k in 11:
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				s.set_uv(paint_at)
				s.add_vertex(at_.call(c[0], c[1]))
	s.index()
	s.generate_normals()
	return s.commit()


## how high the vessel's inside is so far from its middle
func _floor(r: float) -> float:
	if _walls.is_empty():
		return 0.0
	if r <= float(_walls[0][0]):
		return _walls[0][1]
	for i in range(1, _walls.size()):
		if r <= float(_walls[i][0]):
			return lerpf(_walls[i - 1][1], _walls[i][1], (r - float(_walls[i - 1][0])) / maxf(float(_walls[i][0]) - float(_walls[i - 1][0]), 1e-4))
	return _walls[-1][1]


func frame(dt: float) -> void:
	var v := food.inside
	if v == null and food.quiet > 0.1:                       # it lies in a bowl like anything else
		v = food.kitchen.vessel_at(food.global_position, food)
	if v != _in:
		_in = v
		_walls = Grains.inside(v) if v else []
		_dirty = true
	var b := food.drawn()
	var at := b * Vector3(0, 0.004, 0)
	var moved := at.distance_to(_was) if _was != Vector3.INF else 0.0
	var free := food.falls()
	if free:
		fly = minf(0.6, fly + dt)
		stirred += dt * 7.0
		_dirty = true
	elif fly > 0.0:
		fly = maxf(0.0, fly - dt * 3.4)
		_dirty = true
	elif moved > 0.0004 and moved < 0.2 and (v == null or v.holders.is_empty()):      # somebody pushes it
		stirred += moved * 16.0
	if apart < 1.0:
		apart = minf(1.0, apart + dt * 4.5)
		_dirty = true
	var top := -INF                                          # the soup they swim in
	if _soups and v and food.afloat and _soups.wet(v) and _soups.tops.has(v.id) and not v.card.get("fries", false):
		top = _soups.tops[v.id].high - v.drawn().origin.y
		if absf(top - _top) > 0.0006:
			_dirty = true
		stirred += dt * 0.08
		_dirty = _dirty or Engine.get_process_frames() % 3 == 0
	_top = top
	var up := v.global_basis.y if v else Vector3.UP
	if moved > 0.0002 or up.distance_squared_to(_was_up) > 1e-6 or v and not v.holders.is_empty():
		_dirty = true
	_was = at
	_was_up = up
	if not _dirty:
		return
	_dirty = false
	_lay(v.drawn() if v else Transform3D(Basis(), at - Vector3.UP * 0.004), at)


## `space`: where up is up, and where the vessel's walls are
func _lay(space: Transform3D, at: Vector3) -> void:
	var k: Dictionary = Strewn.KINDS[food.kind]
	var mid := space.affine_inverse() * at
	var swims := _top > -1.0 and fly <= 0.0
	var rim: float = _walls[-1][0] - 0.004 if _walls else 9.0
	var a := smoothstep(0.0, 1.0, apart)
	var thick := float(k.high)
	var half := size * _big
	for i in _n:
		var q := i * 6
		var turn := i * 2.39996 + _rnd[q] * 0.9 + stirred * (0.25 + 0.5 * _rnd[q + 1])
		var out_ := sqrt((i + 0.25 + 0.5 * _rnd[q + 2]) / _n)
		var r := far * out_ * (1.0 + 0.16 * sin(stirred * (0.7 + _rnd[q + 3]) + _rnd[q] * 9.0)) * lerpf(0.55, 1.0, a) * (1.0 + 0.5 * fly)
		var p := Vector2(mid.x + cos(turn) * r, mid.z + sin(turn) * r)
		if p.length() > rim:
			p = p.limit_length(rim)
		var low := mid.y - 0.003 if not _walls else _floor(p.length())
		var steep := 0.0                                     # on the wall of a bowl it lies against it, flat it would stick out behind
		if _walls and fly <= 0.0:
			steep = atan((_floor(p.length() + 0.004) - _floor(maxf(0.0, p.length() - 0.004))) / 0.008)
		if swims:                                            # half of it looks out, and it bobs
			if _top - thick * 0.45 * half > low:
				low = _top - thick * 0.45 * half + 0.0012 * sin(stirred * 20.0 + _rnd[q] * 40.0)
				steep = 0.0
		var heap := (1.0 - out_ * out_) * 0.018 * (1.0 - a)
		var over := thick * 0.75 * float(_rnd[q + 4] > 0.80) * (1.0 - smoothstep(0.75, 1.0, out_))      # here and there one lies on two others
		var y := low + heap + over * half
		if fly > 0.0:
			y = maxf(y, lerpf(y, mid.y + (_rnd[q + 5] - 0.35) * 0.16, smoothstep(0.0, 0.25, fly)))
		var lean := 0.30 if over > 0.0 else 0.10
		var b := Basis.from_euler(Vector3((_rnd[q + 3] - 0.5) * lean + fly * 21.0 * (_rnd[q + 1] - 0.5), _rnd[q + 2] * TAU + stirred * (_rnd[q + 5] - 0.5) * 2.0, (_rnd[q + 4] - 0.5) * lean + fly * 17.0 * (_rnd[q] - 0.5)))
		if steep > 0.1 and p.length() > 0.001:
			b = Basis(Vector3(p.y, 0.0, -p.x).normalized(), -steep) * b
		var big := half * (0.88 + 0.24 * _rnd[q + 1])
		multimesh.set_instance_transform(i, Transform3D(space.basis.orthonormalized() * b * Basis.from_scale(Vector3(big, big * flat, big)), space * Vector3(p.x, y, p.y) - at))
	global_transform = Transform3D(Basis(), at)
