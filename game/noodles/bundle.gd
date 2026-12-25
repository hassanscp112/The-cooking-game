class_name NoodleBundle
extends Item
## A bundle of noodles, all of them one thing: nobody carries noodles one by one. Between two hands it grows longer and thinner,
## in one hand it hangs, on a table or in a bowl it lies in loose circles, in water it swims.

const HAND := Vector3(0, -0.045, -0.030)      # where a rope goes through a closed hand

var count := 1                   # how many noodles
var long := 0.3                  # metres each
var grams := 150.0               # of dough
var salt := 0.0                  # grams in it
var flour := 0.0                 # 0..1 dry flour on it
var wide_ := 1.0                 # cut ones are wider than thick
var cooked := 0.0                # 0 raw, 1 done, 2 a mush
var wet := 0.0                   # 0..1 it has been in water
var puller := 0                  # the cook who has it between both hands
var on := 0                      # number of what it lies in, or of the sticks it hangs on
var strands: Strands
var _how := ""                   # hands, hand, lies, in: what its strings are doing
var _t := 0.0                    # seconds since that began
var _turn := 0.0
var _slapped := 0.0
var _was := Vector3.ZERO         # where the hand was a frame ago
var _dressed := []


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()                              # nobody sees this one: it only says how big the bundle is
	var c := CylinderMesh.new()
	c.top_radius = 0.062
	c.bottom_radius = 0.062
	c.height = 0.034
	c.radial_segments = 6
	c.rings = 1
	var m := ArrayMesh.new()
	var a := c.get_mesh_arrays()
	for i in a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_VERTEX][i] += Vector3(0, 0.017, 0)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	skin.mesh = m
	skin.layers = 0
	add_child(skin)
	_wide = 0.062
	strands = Strands.new()
	add_child(strands)


## metres across one of them
func thick() -> float:
	return sqrt(4.0 * grams / 1.15e6 / (PI * maxf(count, 1.0) * maxf(long, 0.05) * wide_))


## for the cooking: thin ones are done sooner
func thin() -> float:
	return thick() * 3.2


func set_cooked(done: float) -> void:
	cooked = done


## between two hands, or in something: nothing falls and nobody has to be told where it is
func settle() -> void:
	super()
	if puller:
		collision_layer = 0
		collision_mask = 0
		freeze = true


func _physics_process(dt: float) -> void:
	if puller:
		quiet = 9.0
		return
	super(dt)


func pack() -> PackedByteArray:
	return var_to_bytes([count, long, grams, salt, flour, wide_, cooked, wet, puller, on])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data)
	if not a is Array or a.size() != 10:
		return
	count = clampi(a[0], 1, 2048)
	long = clampf(a[1], 0.05, 3.0)
	grams = clampf(a[2], 1.0, 5000.0)
	salt = a[3]
	flour = a[4]
	wide_ = clampf(a[5], 1.0, 12.0)
	cooked = a[6]
	wet = a[7]
	puller = a[8]
	on = a[9]
	while strands.live < mini(count, Strands.G):
		strands.live = mini(strands.live * 2, Strands.G)
	settle()


# ---------------------------------------------------------------- what its strings do, every frame

func _now(how: String) -> void:
	if how == _how:
		return
	_how = how
	_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	if puller:
		_between(dt)
	elif holders:
		_hang(dt)
	elif on == 0:
		_rest(dt)
	_look()


## between the two hands of a cook: as long as they are apart
func _between(dt: float) -> void:
	var c: Cook = kitchen.cooks.get(puller)
	if c == null:
		return
	var a := c.hands[0].shown
	var b := c.hands[1].shown
	var from := a * HAND
	var to := b * HAND
	if _how != "hands":
		_now("hands")
		strands.global_transform = Transform3D()
		strands.live = mini(count, Strands.G)
		strands.stretch(from, to, 0.02)
	strands.global_transform = Transform3D()
	var apart := from.distance_to(to)
	long = maxf(long, apart * 1.004)
	strands.long = long
	strands.ground = kitchen.top_at(Vector2(from.x + to.x, from.z + to.z) * 0.5) + 0.003 + _rope() * 0.5
	var firm := smoothstep(0.0, 0.14, _t - 0.02)
	strands.swing(dt, [[0, from, a.basis.z * _rope(), firm], [Strands.N - 1, to, b.basis.z * _rope(), firm]])
	strands.long = long
	strands.draw()
	global_position = (from + to) * 0.5
	_slapped += dt
	if strands.fall > 0.9 and _slapped > 0.35 and _t < 1.0:
		_slapped = 0.0
		Noodles.at(kitchen).slap(strands.fell_at, strands.fall * 0.6, flour)


## how thick the whole rope of them is, half
func _rope() -> float:
	return 0.0 if count == 1 else minf(thick() * sqrt(float(count) * wide_) * 0.62, 0.034)


func folded() -> void:
	count *= 2
	strands.fold()
	long = strands.long
	_t = 0.0


## over one hand: in two loops
func _hang(dt: float) -> void:
	var h := holders[0]
	var g := drawn() * Vector3(0, 0.026, 0)
	if _how != "hand":
		if _how == "lies" or _how == "in" or _how == "":
			strands.move_to(Transform3D())
			if _how == "":
				strands.stretch(g, g + Vector3.DOWN * 0.1)
		_now("hand")
		_was = g
	strands.global_transform = Transform3D()
	strands.long = long
	strands.ground = kitchen.top_at(Vector2(g.x, g.z)) + 0.004
	if kitchen.table_gap(Vector2(g.x, g.z)) > 0.0:
		strands.ground = 0.0
	var firm := smoothstep(0.0, 0.20, _t)
	var side := h.shown.basis.x.normalized()
	var way := side * maxf(_rope(), 0.012) * 1.1
	strands.swing(dt, [[0, g, way, firm], [Strands.N / 2, g, way, firm], [Strands.N - 1, g, way, firm]], g - _was)
	_was = g
	strands.draw()


## on the table: a loose nest that goes along with the thing itself
func _rest(dt: float) -> void:
	if _how != "lies":
		if _how == "":
			strands.global_transform = drawn()
			strands.lie(9.0, _nest(), 0.002, _high(), 0.0, 99.0)
		else:
			strands.move_to(drawn())
		_now("lies")
	strands.global_transform = drawn()
	if _t < 1.2:
		strands.long = long
		strands.lie(dt, _nest(), 0.002, _high(), 0.0, lerpf(6.0, 14.0, _t))
		strands.draw()


## how far out it lies, and how high: by how much dough there is
func _nest() -> float:
	return clampf(0.074 * pow(grams / 150.0, 0.36), 0.05, 0.13)


func _high() -> float:
	return clampf(0.030 * pow(grams / 150.0, 0.30), 0.012, 0.055)


func _look() -> void:
	var now := [count, snappedf(thick(), 0.0001), snappedf(_rope(), 0.001), snappedf(cooked, 0.02), snappedf(wet, 0.05), snappedf(flour, 0.02), _how, skin.material_overlay != null, strands.live]
	if now == _dressed:
		return
	_dressed = now
	strands.dress(count, thick(), wide_)
	var nested := _how == "lies" or _how == "in"
	strands.tell("spread", 0.013 if nested else _rope())
	strands.tell("pinch", Vector3.ZERO if nested else Vector3(1, 0, 1) if _how == "hands" else Vector3.ONE)
	strands.tell("flour", flour * (1.0 - wet))
	strands.tell("wet", wet)
	var raw := Color(0.95, 0.89, 0.74)
	var done := Color(0.98, 0.86, 0.56)
	var mush := Color(0.92, 0.86, 0.70)
	strands.tell("colour", raw.lerp(done, smoothstep(0.1, 1.0, cooked)).lerp(mush, smoothstep(1.2, 2.0, cooked)))
	strands.tell("clear", smoothstep(0.2, 1.0, cooked))
	strands.tell("lit", 0.35 if skin.material_overlay else 0.0)
