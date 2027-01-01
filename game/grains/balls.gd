class_name Balls
extends MultiMeshInstance3D
## Chickpeas in one vessel, each of them a real ball. A few hundred roll and push each other (the physics engine does it), a sack full only shows its
## topmost ones on the heap that carries them. How much is in there still stands in the Lot; grains.gd asks here who has rolled over the lip.
##
## They don't live in the kitchen: each vessel has its own hollow in a space beside it, which never moves, and only what is down turns.
## So a hand can swing the scoop as fast as it likes and nothing goes through its wall. Everything there is BIG times as large:
## the engine doesn't see anything as small as a chickpea.

const R := 0.0064                # metres, half of one. A little bigger than real
const ML := 1.85                 # millilitres of heap one of them stands for, with the air around it
const MOST := 320                # more of them don't roll in one vessel, then only the topmost are there
const BIG := 40.0
const SIDES := 12
const LAYER := 2
const SHOWN := 700               # so many lie on a big heap at most
const PULL := 7.0                # metres a second faster each second. A little less than on earth, or the step of the engine is too long for them
const NEAR := 3.2                # metres: further off the heap's picture will do

static var _space: RID
static var _running := 0
static var _sites := []          # which places in the space are taken

var lot: Lot
var n := 0
var rolls := false               # they really roll. Else they lie on the heap
var awake := 0.0                 # seconds they still move
var where := Vector2.ZERO        # where the last ones came or went
var wet := false                 # under water they lie
var falls := false               # and those fell in from above
var over := []                   # who went over the lip since the last time: [place in the vessel, speed, colour]
var open := false                # tipped: they may get out
var _wall := []
var _site := -1
var _hollow: RID
var _brim: RID
var _down := Vector3.ZERO        # their weight as it is now
var _shapes := []
var _shape: RID                  # one ball
var _all: Array[RID] = []
var _at := PackedVector3Array()
var _turn: Array[Basis] = []
var _hue := PackedFloat32Array()
var _buf := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _v0 := Vector3.ZERO          # how the vessel moved
var _p0 := Vector3.INF
var _push := Vector3.ZERO
var _spots := PackedVector2Array()
var _laid := 0                   # so many lie on a heap that is too big to roll
var _mat := ShaderMaterial.new()
var _leaps := {}                 # who jumps on a hot dry floor: its number -> [seconds in the air, how fast it went up, how high it is]
var _tan := 0.0                  # how toasted they are drawn


func _init(l: Lot) -> void:
	lot = l
	_wall = l.heap.wall
	_rng.seed = 7
	_mat.shader = preload("res://grains/balls.gdshader")
	_mat.render_priority = 103                               # after the ink: so small they would be nothing but outline
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = HeapView.ball()
	mm.instance_count = SHOWN
	mm.visible_instance_count = 0
	multimesh = mm
	_buf.resize(SHOWN * 16)
	var r := l.heap.rim
	custom_aabb = AABB(Vector3(-r.x, -0.01, -r.x) * 1.3, Vector3(r.x * 2.6, r.y + r.x * 1.6, r.x * 2.6))


func _exit_tree() -> void:
	_sleep()


## is this a heap of chickpeas and nearly nothing else?
static func made_of(l: Lot) -> bool:
	return float(l.parts.get("chickpeas", 0.0)) > l.grams() * 0.85 and not l.empty() and l.sunk <= 0.0 and l.done < 1.3


# ---------------------------------------------------------------- the space beside the kitchen

func _wake() -> void:
	_leaps.clear()
	if rolls:
		return
	rolls = true
	var ps := PhysicsServer3D
	if not _space.is_valid():
		_space = ps.space_create()
		ps.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, 0.0)      # each vessel has its own down
	_running += 1
	ps.space_set_active(_space, true)
	_site = _sites.find(false)
	if _site < 0:
		_site = _sites.size()
		_sites.append(true)
	_sites[_site] = true
	var zero := Transform3D(Basis(), _zero())
	_hollow = ps.body_create()
	ps.body_set_mode(_hollow, PhysicsServer3D.BODY_MODE_STATIC)
	_brim = ps.body_create()
	ps.body_set_mode(_brim, PhysicsServer3D.BODY_MODE_STATIC)
	var w := [[_wall[0][0], _wall[0][1]]] + _wall.slice(1)
	for i in w.size() - 1:
		for s in SIDES:
			_plank(_hollow, Vector2(w[i][0], w[i][1]), Vector2(w[i + 1][0], w[i + 1][1]), s)
	var top := Vector2(w[-1][0], w[-1][1])
	for s in SIDES:                                          # carried upright nothing rolls off a full one
		_plank(_brim, top, top + Vector2(0.0, 0.06), s)
	var floor_ := ps.box_shape_create()
	ps.shape_set_data(floor_, Vector3(0.12, 0.03, 0.12) * BIG)
	_shapes.append(floor_)
	ps.body_add_shape(_hollow, floor_, Transform3D(Basis(), Vector3(0, float(w[0][1]) - 0.03, 0) * BIG))
	for b: RID in [_hollow, _brim]:
		ps.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, zero)
		ps.body_set_collision_layer(b, LAYER)
		ps.body_set_collision_mask(b, 0)
		ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_FRICTION, 0.35)
		ps.body_set_space(b, _space)
	_shape = ps.sphere_shape_create()
	ps.shape_set_data(_shape, R * BIG)
	for i in n:
		_all.append(_body(i))


func _sleep() -> void:
	if not rolls:
		return
	rolls = false
	_running -= 1
	_sites[_site] = false
	for b in _all:
		PhysicsServer3D.free_rid(b)
	_all.clear()
	for b: RID in [_hollow, _brim, _shape] + _shapes:
		PhysicsServer3D.free_rid(b)
	_shapes.clear()
	if _running == 0:                                        # it is not kept for nothing
		PhysicsServer3D.free_rid(_space)
		_space = RID()
		_sites.clear()


func _zero() -> Vector3:
	return Vector3(_site * 1.0, 0, 0) * BIG


## one board of the wall, thick to the outside: what gets into it comes back in
func _plank(b: RID, a: Vector2, c: Vector2, s: int) -> void:
	var out := Vector2(c.y - a.y, a.x - c.x).normalized()
	if out.length() < 0.5:
		return
	var pts := PackedVector3Array()
	var half := PI / SIDES * 1.04
	for p: Array in [[a, 0.0], [c, 0.0], [a, 0.03], [c, 0.03]]:
		var q: Vector2 = (p[0] as Vector2) + out * float(p[1])
		for side: float in [-half, half]:
			var t := TAU * s / SIDES + side
			pts.append(Vector3(cos(t) * q.x / cos(half), q.y, sin(t) * q.x / cos(half)) * BIG)
	var shape := PhysicsServer3D.convex_polygon_shape_create()
	PhysicsServer3D.shape_set_data(shape, pts)
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(b, shape)


func _body(i: int) -> RID:
	var ps := PhysicsServer3D
	var b := ps.body_create()
	ps.body_set_mode(b, PhysicsServer3D.BODY_MODE_RIGID)
	ps.body_add_shape(b, _shape)
	ps.body_set_collision_layer(b, LAYER)
	ps.body_set_collision_mask(b, LAYER)
	ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_MASS, 1.0)
	ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_FRICTION, 0.35)
	ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_BOUNCE, 0.12)
	ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_LINEAR_DAMP, 0.4)
	ps.body_set_param(b, PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP, 1.5)
	ps.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(_turn[i], _at[i] * BIG + _zero()))
	ps.body_set_state(b, PhysicsServer3D.BODY_STATE_CAN_SLEEP, false)
	ps.body_set_constant_force(b, _down * BIG)
	ps.body_set_space(b, _space)
	return b


# ---------------------------------------------------------------- how many, and where

func _add(p: Vector3) -> void:
	_at.append(p)
	_turn.append(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)))
	_hue.append(_rng.randf())
	n += 1
	if rolls:
		_all.append(_body(n - 1))
	awake = maxf(awake, 0.8)


func _drop(i: int) -> void:
	_leaps.clear()
	if rolls:
		PhysicsServer3D.free_rid(_all[i])
		_all.remove_at(i)
	_at.remove_at(i)
	_turn.remove_at(i)
	_hue.remove_at(i)
	n -= 1


func _clear() -> void:
	while n > 0:
		_drop(n - 1)


## The heap says how many there have to be. `where`: that is where something came or went
func count() -> void:
	var due := mini(ceili(lot.heap.ml / ML), MOST)
	if lot.empty():
		due = 0
	if open and n > 0:                                       # while they roll out nobody counts them
		return
	if n < due:
		if falls and n > 0:
			_rain(due - n)
		else:
			_fill(due - n)
	elif n > due:
		var all := range(n)                                  # a scoop takes those that lie on top there
		all.sort_custom(func(a: int, b: int) -> bool: return _top(a, where) > _top(b, where))
		var go := all.slice(0, n - due)
		go.sort()
		for k in go.size():
			_drop(go[-1 - k])
		awake = maxf(awake, 0.8)
	falls = false


func _top(i: int, where: Vector2) -> float:
	return _at[i].y - Vector2(_at[i].x - where.x, _at[i].z - where.y).length() * 0.8


## so many more come from above, there
func _rain(more: int) -> void:
	var y := lot.heap.rim.y
	for p in _at:
		if Vector2(p.x - where.x, p.z - where.y).length() < R * 3.0:
			y = maxf(y, p.y)
	for i in more:
		var q := (where + Vector2(_rng.randfn(0, R * 1.5), _rng.randfn(0, R * 1.5))).limit_length(lot.heap.rim.x - R * 2.0)
		_add(Vector3(q.x, y + R * 2.1 * (1 + i / 5), q.y))
		if rolls:
			PhysicsServer3D.body_set_state(_all[-1], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.DOWN * 0.7 * BIG)


## so many more: into the free places from below, closest to there first
func _fill(more: int) -> void:
	var step := R * 2.04
	var spots := []
	var rim := lot.heap.rim
	var y: float = _wall[0][1] + R
	var row := 0
	while y < rim.y + rim.x and spots.size() < more * 3 + 40:
		var r := _wide_at(y) - R * 1.05
		var k := ceili(rim.x / step) + 1
		for u in range(-k, k + 1):
			for v in range(-k, k + 1):
				var p := Vector3((u + 0.5 * (absi(v) % 2) + 0.33 * (row % 3)) * step, y, (v * 0.866 + 0.29 * (row % 3)) * step)
				var d := Vector2(p.x, p.z).length()
				if d > r or y > rim.y and d > rim.x - (y - rim.y) * 1.6:
					continue
				if n > 0 and _near(p, step * 0.8):
					continue
				spots.append([y * 3.0 + Vector2(p.x - where.x, p.z - where.y).length() * 0.5, p])
		y += step * 0.82
		row += 1
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(more, spots.size()):
		_add(spots[i][1] + Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * R * 0.06)
	for i in maxi(0, more - spots.size()):
		_add(Vector3(_rng.randfn(0, rim.x * 0.3), rim.y + R + _rng.randf() * 0.02, _rng.randfn(0, rim.x * 0.3)))


func _near(p: Vector3, far: float) -> bool:
	for q in _at:
		if p.distance_squared_to(q) < far * far:
			return true
	return false


func _wide_at(y: float) -> float:
	for i in _wall.size() - 1:
		if y <= float(_wall[i + 1][1]):
			return lerpf(_wall[i][0], _wall[i + 1][0], clampf(inverse_lerp(_wall[i][1], _wall[i + 1][1], y), 0.0, 1.0))
	return _wall[-1][0]


# ---------------------------------------------------------------- every frame

## many places in a round, close to each other and none in another, but in no order one could see
func _scatter(many: int, rim: float) -> void:
	_spots.resize(many)
	for i in many:
		_spots[i] = Vector2.from_angle(i * 2.39996) * sqrt((i + 0.5) / many) * rim + Vector2.from_angle(_rng.randf() * TAU) * R * _rng.randf_range(0.3, 1.5)
	for turn in 6:
		for i in many:
			for k: int in [3, 5, 8, 13, 21, 34, 55]:         # laid in such a spiral, these are the ones beside it
				var j := i + k
				if j >= many:
					break
				var d := _spots[i] - _spots[j]
				var far := d.length()
				if far < R * 1.8 and far > 0.0001:
					d *= (R * 1.8 - far) / far * 0.45
					_spots[i] += d
					_spots[j] -= d
			_spots[i] = _spots[i].limit_length(rim)


## too many to roll: the topmost lie where the heap is
func lies_on() -> void:
	if rolls:
		_sleep()
	var h := lot.heap
	var rim := h.rim.x - R * 0.9
	var many := mini(int(rim * rim / (R * R) * 1.02), SHOWN)
	if many != n or _laid != many:
		_clear()
		for i in many:
			_add(Vector3.ZERO)
	if _laid != many:
		_scatter(many, rim)
	_laid = many
	for i in many:
		var x := _spots[i].x
		var z := _spots[i].y
		var deep := h.deep_at(x, z)
		var y := h.high_at(x, z) - R * (0.35 + 0.5 * fposmod(_hue[i] * 3.7, 1.0))
		_at[i] = Vector3(x, y if deep > R * 0.6 else -99.0, z)
	_show()


## `shut`: nothing gets out, however it is held. Who did get out stands in `over` afterwards
func frame(dt: float, shut: bool) -> void:
	var at := global_transform
	var up := at.basis.inverse() * Vector3.UP
	open = up.y < 0.80 and not shut
	if _laid > 0:
		_clear()
		_laid = 0
	count()
	if _p0 != Vector3.INF and dt > 0.0:
		var v := (at.origin - _p0) / dt
		_push = _push.lerp(((v - _v0) / dt).limit_length(9.0), 0.25)
		_v0 = v
		if v.length() > 0.05 or up.y < 0.98:
			awake = maxf(awake, 0.9)
	_p0 = at.origin
	awake -= dt
	if awake <= 0.0:
		if rolls:
			_sleep()
			_show()
		elif _leaps or absf(_tan - lot.toast - lot.crust) > 0.02:
			_leap(dt)
			_show()
		return
	_wake()
	var down := at.basis.inverse() * (Vector3.DOWN * PULL - _push * PULL / 9.8)
	if not open and up.y > 0.8:
		down.y = minf(down.y, -PULL * 0.5)
	var ps := PhysicsServer3D
	if down.distance_squared_to(_down) > 0.0004:
		_down = down
		for o in _all:
			ps.body_set_constant_force(o, _down * BIG)
	ps.body_set_collision_layer(_brim, 0 if open else LAYER)
	var rim := lot.heap.rim
	var zero := _zero()
	for i in range(n - 1, -1, -1):
		var t: Transform3D = ps.body_get_state(_all[i], PhysicsServer3D.BODY_STATE_TRANSFORM)
		var p := (t.origin - zero) / BIG
		_at[i] = p
		_turn[i] = t.basis
		var d := Vector2(p.x, p.z).length()
		if p.y > rim.y + R * 0.3 and open and (d > rim.x - R or p.y > rim.y + R * 2.5) or p.y > rim.y + 0.07:
			if open:
				over.append([p, ps.body_get_state(_all[i], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY) / BIG, _colour(i)])
				_drop(i)
			else:
				_back(i)
		elif p.y < float(_wall[0][1]) - R or d > rim.x + R * 3.0:
			_back(i)
	_show()


## one of them jumps: it is being toasted, and the floor is hot. The others don't notice
func hop() -> void:
	if n == 0 or awake > 0.0:
		return
	var i := _rng.randi() % n
	for more in 2:                                           # rather one that nobody lies on
		var o := _rng.randi() % n
		if _at[o].y > _at[i].y:
			i = o
	if not _leaps.has(i):
		_leaps[i] = [0.0, _rng.randf_range(0.30, 0.75), 0.0]


func _leap(dt: float) -> void:
	for i: int in _leaps.keys():
		var j: Array = _leaps[i]
		j[0] += dt
		j[2] = j[1] * j[0] - 4.9 * j[0] * j[0]
		_turn[i] = Basis(Vector3(sin(i), 0.3, cos(i)).normalized(), 14.0 * dt) * _turn[i]
		if j[2] <= 0.0:
			_leaps.erase(i)


## is this little enough for each of them to roll?
func many() -> bool:
	return lot.heap.ml / ML <= MOST * (1.1 if _laid == 0 and n > 0 else 1.0)


func rolling() -> bool:
	return not wet and many()


func none() -> void:
	if not visible and n == 0:
		return
	visible = false
	_sleep()
	_clear()
	_laid = 0
	_p0 = Vector3.INF
	awake = 0.0


func pace() -> Vector3:
	return _v0


## seconds until something is `down` metres lower that goes up this fast now
static func lasts(up: float, down: float) -> float:
	return (up + sqrt(maxf(0.0, up * up + 19.6 * maxf(down, 0.0)))) / 9.8


func _back(i: int) -> void:
	var p := Vector3(_rng.randfn(0, 0.01), lot.heap.rim.y, _rng.randfn(0, 0.01))
	PhysicsServer3D.body_set_state(_all[i], PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(_turn[i], p * BIG + _zero()))
	PhysicsServer3D.body_set_state(_all[i], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	_at[i] = p


static func colour(done: float, hue: float) -> Color:
	var mid := Color(0.85, 0.755, 0.58).lerp(Color(0.95, 0.82, 0.58), clampf(done, 0.0, 1.0)) * lerpf(0.90, 1.06, hue)
	return mid.lerp(Color(0.80, 0.62, 0.40), 0.3 * fposmod(hue * 5.1, 1.0)).srgb_to_linear()


func _colour(i: int) -> Color:
	var c := colour(lot.done, _hue[i])
	if lot.toast + lot.crust < 0.02:
		return c
	var b := maxf(lot.toast, lot.crust * 0.8) * lerpf(0.62, 0.98, fposmod(_hue[i] * 9.7, 1.0))      # never all alike
	return Browning.colour(c.linear_to_srgb(), b).srgb_to_linear()


func _show() -> void:
	var s := R / 0.0055
	_tan = lot.toast + lot.crust
	for i in n:
		var b := _turn[i]
		var p := _at[i]
		if _leaps.has(i):
			p.y += _leaps[i][2]
		var k := i * 16
		_buf[k] = b.x.x * s
		_buf[k + 1] = b.y.x * s
		_buf[k + 2] = b.z.x * s
		_buf[k + 3] = p.x
		_buf[k + 4] = b.x.y * s
		_buf[k + 5] = b.y.y * s
		_buf[k + 6] = b.z.y * s
		_buf[k + 7] = p.y
		_buf[k + 8] = b.x.z * s
		_buf[k + 9] = b.y.z * s
		_buf[k + 10] = b.z.z * s
		_buf[k + 11] = p.z
		var c := _colour(i)
		_buf[k + 12] = c.r
		_buf[k + 13] = c.g
		_buf[k + 14] = c.b
		_buf[k + 15] = 1.0
	multimesh.visible_instance_count = n
	multimesh.buffer = _buf
