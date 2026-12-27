class_name Cloth
extends Item
## The linen cloth of the bakery. Folded it lies on the table; from a hand it hangs in folds; laid over a dough or the trough it opens out,
## sinks down onto it and follows its shape, also while the dough rises beneath it. A dough under a cloth rests faster and stays soft.
## It is a net of points that all swim softly to where the cloth wants to be, so it never jumps from one shape to another.

const WAYS := 40                 # directions in which the edge of what it covers is felt
const M := 21                    # points along each side
const WIDE := 0.46               # metres along each side
const STEP := WIDE / (M - 1)
const OFF := 0.004               # it lies so far above what is under it

var _sat := 0.0                   # how high what lies under it was when it was last laid
var over := 0                    # the thing it covers, 0: none
var also: Array[Item] = []       # the other pieces of dough close beside that, under the same cloth
var _lay := 0.0                  # how those lay when it was last laid
var _p := PackedVector3Array()   # in the world
var _to := PackedVector3Array()
var _uv := PackedVector2Array()
var _index := PackedInt32Array()
var _mesh := ArrayMesh.new()
var _shape: CylinderShape3D
var _shape_at: CollisionShape3D
var _awake := 30                 # frames it still has to be looked after
var _look := 0.0
var _spin := 0.0                 # how its sides lie on what it covers


func _dress() -> void:
	card = Cards.all[kind]
	_p.resize(M * M)
	_to.resize(M * M)
	for i in M * M:
		_uv.append(Vector2(i % M, i / M) / (M - 1))
	for z in M - 1:
		for x in M - 1:
			var i := z * M + x
			_index.append_array([i, i + 1, i + M + 1, i, i + M + 1, i + M] if (x + z) % 2 else [i, i + 1, i + M, i + 1, i + M + 1, i + M])
	skin = MeshInstance3D.new()
	skin.mesh = _mesh
	skin.top_level = true
	skin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://dough/cloth.gdshader")
	m.set_shader_parameter("paint", load("res://dough/cloth.png"))
	skin.material_override = m
	skin.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 6, 40))
	add_child(skin)
	_shape = CylinderShape3D.new()
	_shape_at = CollisionShape3D.new()
	_shape_at.shape = _shape
	add_child(_shape_at)
	_fit(0.080, 0.020)
	_wide = 0.085


func _fit(r: float, tall: float) -> void:
	_shape.radius = r
	_shape.height = tall
	_shape_at.position.y = tall * 0.5
	card = card.duplicate()
	card.solid = [{can = 0.0, to_y = tall, r = r}]


func setup(k: String, number: int, at: Transform3D, in_kitchen: Kitchen) -> void:
	super(k, number, at, in_kitchen)
	if _hanging.is_empty():
		_make_shapes()
	_to = at * _folded_up
	_p = _to.duplicate()
	_draw()


func shapes_middle() -> Vector3:
	return Vector3(0, 0.01, 0)


func hold_changed() -> void:
	if holders:
		lay(null)
	_awake = 60
	super()


## over something, or off it again
func lay(on: Item) -> void:
	over = on.id if on else 0
	_awake = 60
	if on:
		_spin = global_rotation.y - on.global_rotation.y
		_sit(on)
	else:
		_fit(0.080, 0.020)
	settle()


func _sit(on: Item) -> void:
	_lies.clear()
	var r: float = on.round_part() if on.is_vessel() else (on as Dough).radius if on is Dough else on.long * 0.5
	_sat = _top(on)
	_fit(r + 0.012, _sat + 0.012)


func _top(on: Item) -> float:
	return kitchen.rim_of(on) - on.global_position.y if on.is_vessel() else (on as Dough).tall if on is Dough else (on as ShapedDough).tall()


static func is_dough(it: Item) -> bool:
	return (it is Dough or it is ShapedDough) and it.lies()


## what lies there beside it and close enough
func _beside(on: Item) -> Array[Item]:
	var out: Array[Item] = []
	if not on.is_vessel():
		for it in kitchen.items:
			if it != on and is_dough(it) and absf(it.global_position.y - on.global_position.y) < 0.03 \
					and Vector2(it.global_position.x - on.global_position.x, it.global_position.z - on.global_position.z).length() < WIDE * 0.46:
				out.append(it)
	return out


func _lay_of(all: Array[Item]) -> float:
	var sum := 0.0
	for it in all:
		sum += 1.0 + it.global_position.x * 1.7 + it.global_position.z * 2.3 + _top(it) * 4.0
	return sum


## Laid over something it is there at once and falls into place: nobody has thrown it, so nobody catches it
func pace() -> Vector3:
	return Vector3.ZERO if over else super()


## what it covers carries it: nothing bumps into it, but a hand can point at it
func settle() -> void:
	super()
	if over:
		collision_layer = CARRIED
		collision_mask = 0
		freeze = true


func pack() -> PackedByteArray:
	return var_to_bytes(over)


func unpack(data: PackedByteArray) -> void:
	var n: Variant = bytes_to_var(data)
	if n is int:
		lay(kitchen.thing(n) if n else null)


func _physics_process(dt: float) -> void:
	var on := kitchen.thing(over) if over else null
	if over and (on == null or on.holders):                  # it was taken away from under it
		lay(null)
		on = null
	if on:
		global_transform = Transform3D(Basis(Vector3.UP, on.global_rotation.y + _spin), on.global_position)
		_goal = global_transform
		quiet = 9.0
		return
	super(dt)


# ---------------------------------------------------------------- its shape

func _process(dt: float) -> void:
	_look += dt
	if holders or not sleeping and over == 0 and mine() and not freeze:
		_awake = 40
	elif over and _look > 0.25:                              # does the dough rise?
		_look = 0.0
		var on := kitchen.thing(over)
		if on and not on.is_vessel() and (absf(_top(on) - _sat) > 0.0025 or absf(_lay_of(_beside(on)) - _lay) > 0.01):
			_sit(on)
			_awake = maxi(_awake, 30)
	if _awake <= 0:
		return
	_awake -= 1
	_want()
	var most := 0.0
	for i in M * M:
		var e := Vector2(i % M - M / 2, i / M - M / 2).length() / (M / 2)
		var by := (_to[i] - _p[i]) * (1.0 - exp(-dt * lerpf(24.0, 9.0, minf(e, 1.0))))      # its corners come last
		_p[i] += by
		most = maxf(most, by.length_squared())
	if most > 1e-7 and not holders:
		_awake = maxi(_awake, 4)
	_draw()


func _want() -> void:
	var on := kitchen.thing(over) if over else null
	if holders:
		var at := drawn()
		_to = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at * Vector3(0, 0.02, 0)) * _hanging
	elif on:
		if _lies.is_empty():
			_covers(on)
		_to = Transform3D(Basis(Vector3.UP, on.global_rotation.y), on.global_position) * _lies
	else:
		_to = global_transform * _folded_up


static var _folded_up := PackedVector3Array()      # its shapes round its own middle
static var _hanging := PackedVector3Array()
var _lies := PackedVector3Array()                  # and over what it covers, turned with that. Empty: work it out


static func _make_shapes() -> void:
	_folded_up.resize(M * M)
	_hanging.resize(M * M)
	_folded()
	_hangs()


## folded twice, a little askew, as one lays it down
static func _folded() -> void:
	for i in M * M:
		var x := (i % M - M / 2) * STEP
		var z := (i / M - M / 2) * STEP
		var y := 0.003 + 0.0035 * smoothstep(-0.02, 0.02, x) + 0.007 * smoothstep(-0.02, 0.02, z)
		var u := absf(x + 0.004) - WIDE * 0.25
		var w := absf(z - 0.006) - WIDE * 0.25
		y += 0.003 * sin(u * 40.0 + w * 13.0) * sin(w * 27.0 + 1.0) + 0.004 * smoothstep(0.06, 0.115, -u) + 0.004 * smoothstep(0.06, 0.115, -w)
		_folded_up[i] = Vector3(u * 0.80, maxf(y, 0.002), w * 0.80)


## pinched in its middle: it falls in folds from the hand
static func _hangs() -> void:
	for i in M * M:
		var x := (i % M - M / 2) * STEP
		var z := (i / M - M / 2) * STEP
		var r := sqrt(x * x + z * z)
		var a := atan2(z, x)
		var out := r * (0.26 + 0.13 * sin(a * 5.0 + 0.6)) + 0.012 * smoothstep(0.0, 0.03, r)
		_hanging[i] = Vector3(cos(a) * out, 0.014 * exp(-r * 40.0) - r * 0.93, sin(a) * out)


## over a dough or a trough: flat on top, over the edge, down, and what is left of it lies on the table
func _covers(on: Item) -> void:
	var b := Basis(Vector3.UP, on.global_rotation.y + _spin)
	var back := Basis(Vector3.UP, -on.global_rotation.y)
	var c := on.global_position
	_lies.resize(M * M)
	var bakery := kitchen.get_node_or_null("Bakery") as Bakery
	var bowl := on.is_vessel()
	var d: Item = on if not bowl else bakery.dough_in(on) if bakery else null
	also = _beside(on)
	_lay = _lay_of(also)
	var high := _top(on) + (0.007 if bowl else 0.0)
	var rim := on.round_part() + 0.018
	var floor_ := kitchen.top_at(Vector2(c.x, c.z)) - c.y if kitchen.table_gap(Vector2(c.x, c.z)) < 0.01 else 0.0
	if d and not bowl and bakery and bakery.trough_under(d):
		floor_ = 0.0
	var all: Array[Item] = also.duplicate()
	if d:
		all.append(d)
	for it in all:
		if it is Dough:
			it.read()
	var edges := PackedFloat32Array()                        # its edge, and how high it is just inside of it, in WAYS directions
	var tops := PackedFloat32Array()
	edges.resize(WAYS)
	tops.resize(WAYS)
	for j in WAYS:
		var u := Vector2.from_angle(TAU * j / WAYS)
		if bowl:                                             # its two grips stick out
			edges[j] = rim + 0.030 * pow(absf(u.dot(Vector2(on.global_basis.x.x, on.global_basis.x.z))), 14.0)
			tops[j] = high
		else:
			edges[j] = (d.edge_at(_flat(d, u)) if d is Dough else d.edge(_flat(d, u))) + 0.010
			var inner := _flat(d, u) * edges[j] * 0.86
			tops[j] = maxf(_height(d, inner), 0.006)
	for i in M * M:
		var q := b * Vector3((i % M - M / 2) * STEP, 0, (i / M - M / 2) * STEP)
		var r := Vector2(q.x, q.z).length()
		var u := Vector2(q.x, q.z) / maxf(r, 1e-4)
		var j := fposmod(atan2(u.y, u.x) / TAU, 1.0) * WAYS
		var j0 := int(j) % WAYS
		var j1 := (j0 + 1) % WAYS
		var edge := lerpf(edges[j0], edges[j1], j - floorf(j))
		var top := lerpf(tops[j0], tops[j1], j - floorf(j))
		var y := 0.0
		if r <= edge:
			if bowl:                                         # it sags between the rims, down to the dough at most
				y = high - 0.020 * (1.0 - pow(r / edge, 2.0))
				if d:
					var p := d.global_transform.affine_inverse() * (c + Vector3(q.x, 0, q.z))
					y = maxf(y, d.global_position.y - c.y + _height(d, Vector2(p.x, p.z)))
			else:
				var p := _flat(d, u) * minf(r, edge * 0.90)
				y = maxf(_highest(d, p), top * smoothstep(edge * 1.02, edge * 0.86, r))
		else:
			var a := atan2(u.y, u.x)
			var more := r - edge
			var fall := maxf(top - floor_, 0.004)
			var folds := sin(a * 5.0 + 1.3 + 0.8 * sin(a * 2.0)) * 0.65 + 0.35 * sin(a * 3.0 + 0.5)
			var down := minf(more * 0.92, fall)
			var along := maxf(0.0, more - fall / 0.92)
			r = edge + down * (0.30 + 0.24 * folds) + along * 0.93
			# what is too much of it stands up in folds that run out from the dough and get flat towards the hem
			y = top - down + (0.005 + minf(fall, 0.06) * 0.26) * (0.5 + 0.5 * folds) * smoothstep(0.0, 0.06, more) * smoothstep(0.18, 0.0, along)
		for it in all if not bowl else also:                 # and nothing of what lies there comes through
			var p := it.global_transform.affine_inverse() * (c + Vector3(u.x * r, 0, u.y * r))
			y = maxf(y, it.global_position.y - c.y + _highest(it, Vector2(p.x, p.z)))
		_lies[i] = back * Vector3(u.x * r, maxf(y, floor_) + OFF, u.y * r)
	var raw := _lies.duplicate()                               # linen doesn't crease as sharply as that: it is stretched from one high place to the next
	for round in 1 if bowl else 5:
		var was := _lies.duplicate()
		for z in range(1, M - 1):
			for x in range(1, M - 1):
				var i := z * M + x
				_lies[i].y = maxf(lerpf(was[i].y, (was[i - 1].y + was[i + 1].y + was[i - M].y + was[i + M].y) * 0.25, 0.7), raw[i].y - (0.004 if bowl else 0.001))


static func _height(d: Item, p: Vector2) -> float:
	return (d as Dough).quick_height(p.x, p.y) if d is Dough else (d as ShapedDough).height(p.x, p.y)


## linen is stretched over what stands up between two of its points as well: a fold in the dough has a sharp edge
static func _highest(d: Item, p: Vector2) -> float:
	var y := _height(d, p)
	for k: Vector2 in [Vector2(0.6, 0.0), Vector2(-0.6, 0.0), Vector2(0.0, 0.6), Vector2(0.0, -0.6)]:
		y = maxf(y, _height(d, p + k * STEP))
	return y


## a way seen in the dough's own space
static func _flat(d: Item, u: Vector2) -> Vector2:
	var p := d.global_basis.inverse() * Vector3(u.x, 0, u.y)
	return Vector2(p.x, p.z)


func _draw() -> void:
	var n := PackedVector3Array()
	n.resize(M * M)
	var c := PackedColorArray()                              # dark in the hollows, light on the ridges
	c.resize(M * M)
	var i := 0
	for z in M:
		for x in M:
			var here := _p[i]
			var e := _p[i + 1] if x < M - 1 else here
			var w := _p[i - 1] if x > 0 else here
			var s := _p[i + M] if z < M - 1 else here
			var o := _p[i - M] if z > 0 else here
			var up := (s - o).cross(e - w).normalized()
			n[i] = up
			c[i].r = clampf(0.5 + (here - (e + w + s + o) * 0.25).dot(up) * 90.0, 0.0, 1.0)
			i += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _p
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _index
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
