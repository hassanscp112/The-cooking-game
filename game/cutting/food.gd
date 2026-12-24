class_name Food
extends Item
## A vegetable, or any piece of one. Its shape is a Lump, so it can be cut in two wherever the blade goes,
## and each half is a thing like any other: it falls, rolls, can be taken, cut again and thrown in the pot.

const LEAST := 0.35e-6           # cubic metres: smaller than this is not cut any more

var lump: Lump
var mid := Vector3.ZERO          # my zero point, seen in the whole vegetable
var cuts := 0                    # how often I was cut: friends compare this
var root := -1                   # the number of the vegetable I came from
var density := 1000.0
var colour_out := Color.WHITE
var traits := {}
var _paint: ShaderMaterial
var _hull: CollisionShape3D
var _half := Vector3.ONE * 0.02  # half size of the box around it
var _turn := Basis()             # how that box lies in it
var _thin := 0.02


func _dress() -> void:
	traits = Foods.ALL[kind]
	density = traits.density
	colour_out = traits.out
	card = Cards.all[kind]
	skin = MeshInstance3D.new()
	add_child(skin)
	_hull = CollisionShape3D.new()
	add_child(_hull)
	if lump == null:
		whole()
	else:
		reshape(lump, lump.middle)


## as it grew
func whole() -> void:
	cuts = 0
	root = id
	reshape(Foods.whole(kind), Vector3.ZERO)


## take on a new shape. `at`: which place of the whole vegetable is my zero point now
func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	lump = l
	mid = at
	skin.mesh = mesh if mesh else l.to_mesh(at)
	if _paint == null:
		_paint = Foods.look(kind)
	_paint.set_shader_parameter("middle", at)
	skin.material_override = _paint
	var h := ConvexPolygonShape3D.new()
	h.points = l.hull(at)
	h.margin = 0.0008
	_hull.shape = h
	mass = maxf(0.002, l.volume * density)
	_measure(h.points)
	var is_whole := l == Foods.whole(kind)
	card = Cards.all[kind] if is_whole else _piece_card()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = l.middle - at
	angular_damp = 1.4 if is_whole else 2.2
	quiet = 0.0


## the box around it that fits best among a few that are square to a cut face or to the vegetable
func _measure(pts: PackedVector3Array) -> void:
	var tries: Array[Basis] = [Basis()]
	var seen: Array[Vector3] = []
	for i in lump.uv.size():
		if lump.uv[i].x < -0.5 and not seen.any(func(s: Vector3) -> bool: return absf(s.dot(lump.n[i])) > 0.99):
			seen.append(lump.n[i])
			if seen.size() > 3:
				break
	for y in seen:
		var x := y.cross(Vector3.UP if absf(y.y) < 0.8 else Vector3.RIGHT).normalized()
		tries.append(Basis(x, y, x.cross(y)))
	var least := INF
	for b in tries:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for q in pts:
			var r := q * b                                  # the same as b's inverse times q
			lo = lo.min(r)
			hi = hi.max(r)
		var s := (hi - lo) * 0.5
		var vol := s.x * s.y * s.z
		if vol < least * 0.98:
			least = vol
			_half = s
			_turn = b
	_wide = maxf(_half.x, maxf(_half.y, _half.z))
	_thin = minf(_half.x, minf(_half.y, _half.z)) * 2.0


## fingers and the pointer need only a simple picture of a piece
func _piece_card() -> Dictionary:
	var c: Dictionary = Cards.all[kind]
	var at := lump.middle - mid
	return {model = c.model, mass = mass, sound = c.sound, food = true, goes_in = true, palm = 100.0,
		solid = [{box = at, half = _half * 0.94, turn = _turn}], grips = [{ball = at, r = clampf(minf(_wide * 0.8, _half.length() * 0.62), 0.006, 0.045)}]}


# ------------------------------------------------------------ what the soup wants to know

func volume() -> float:
	return lump.volume


## its thinnest side, metres
func thin() -> float:
	return _thin


func set_wet(yes: bool) -> void:
	_paint.set_shader_parameter("wet", 1.0 if yes else 0.0)


func set_cooked(much: float) -> void:
	_paint.set_shader_parameter("cooked", clampf(much, 0.0, 1.0))


func round_part() -> float:
	return minf(_half.length() * 0.7, _wide)


# ------------------------------------------------------------ places

## from the world into the whole vegetable
func into_whole(w: Vector3) -> Vector3:
	return global_transform.affine_inverse() * w + mid


## which way it is long, lying as it lies: a flat direction and how much longer that is than wide
func long_way() -> Vector3:
	var pts: PackedVector3Array = (_hull.shape as ConvexPolygonShape3D).points
	var best := Vector3.ZERO
	var most := 0.0
	var least := INF
	for k in 12:
		var a := PI * k / 12.0
		var dir := Vector3(cos(a), 0, sin(a))
		var lo := INF
		var hi := -INF
		var local := dir * global_basis                     # into my own space
		for q in pts:
			var s := q.dot(local)
			lo = minf(lo, s)
			hi = maxf(hi, s)
		if hi - lo > most:
			most = hi - lo
			best = dir
		least = minf(least, hi - lo)
	return best * (most / maxf(least, 0.001))


func top() -> float:
	var y := -INF
	for q: Vector3 in (_hull.shape as ConvexPolygonShape3D).points:
		y = maxf(y, (global_transform * q).y)
	return y


func pack() -> PackedByteArray:
	return PackedByteArray()
