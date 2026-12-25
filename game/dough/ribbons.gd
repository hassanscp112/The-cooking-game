class_name Ribbons
extends Item
## What the knife makes of a folded sheet of dough: noodles that still lie folded beside each other, as long as nobody shakes them up. Then they
## come loose one by one, and all of them are one bundle of noodles (noodles/bundle.gd), the only noodle of the game.
## Its x runs along the row of cuts, its z along the noodles. NoodleCuts looks after it.

const MOST := 128                # strips
const ROW := 64                  # so many places along the pack are remembered
const ACROSS := 5                # and at each of them the height at so many places
const LONG := 33                 # points along one noodle
const CHUNK := 16                # strips in one net: only the last one has to be made anew at every cut
const GAP := 0.00015             # metres between two of them
const LET := 0.70                # as loose as this on the whole, and it is a bundle

var dough_id := 0                # what it is still being cut from
var from := 0.0                  # where the pack begins and ends, along x
var to := 0.0
var way := 1.0                   # 1 the knife goes from `from` to `to`, -1 the other way
var row := PackedFloat32Array()  # ROW times: nearest z, farthest z, heights
var ply := 0.004                 # metres: how thick one layer is
var glued := 0.0                 # they had no flour between them: this much sticks together
var cuts := PackedFloat32Array() # where the knife went, along x
var loose := PackedFloat32Array()      # how far every strip is shaken loose
var all_grams := 0.0             # of the whole sheet
var mix := {}                    # and what is in that
var floury := 0.4
var kneaded := 1.0
var idle := 0.0                  # seconds since somebody did something with it
var _shown := PackedFloat32Array()
var _until := PackedFloat32Array()     # how much of the sheet lies before each place of the row, 0..1
var _nets: Array[ArrayMesh] = []
var _parts: Array[MeshInstance3D] = []
var _mat := ShaderMaterial.new()
var _lies := Strands.new()       # knows how noodles lie in a nest. Never in the picture
var _moves := false


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	skin = MeshInstance3D.new()
	add_child(skin)
	_mat.shader = preload("res://dough/ribbons.gdshader")
	_mat.render_priority = 104                               # after the ink
	_mat.set_shader_parameter("paint", preload("res://dough/dough.png"))
	loose.resize(MOST)
	_shown.resize(MOST)
	_mat.set_shader_parameter("loose", _shown)


func _exit_tree() -> void:
	if is_queued_for_deletion():
		_lies.queue_free()


# ---------------------------------------------------------------- what it is made of

## Reads the pack as it lies there. Gives back where it lies in the world
func take(d: Dough, towards: float) -> Transform3D:
	dough_id = d.id
	way = towards
	var w := d.ply_way.normalized()
	var u := Vector2(w.y, -w.x)
	var rim := d._rim()
	from = INF
	to = -INF
	for p in rim:
		from = minf(from, p.dot(u))
		to = maxf(to, p.dot(u))
	from += 0.0005
	to -= 0.0005
	d.read()
	row.resize(ROW * (2 + ACROSS))
	for i in ROW:
		var s := lerpf(from, to, (i + 0.5) / ROW)
		var lo := INF
		var hi := -INF
		for k in rim.size():
			var a := rim[k]
			var b := rim[(k + 1) % rim.size()]
			var sa := a.dot(u) - s
			var sb := b.dot(u) - s
			if sa * sb < 0.0:
				var z := lerpf(a.dot(w), b.dot(w), sa / (sa - sb))
				lo = minf(lo, z)
				hi = maxf(hi, z)
		if lo > hi:
			lo = 0.0
			hi = 0.0
		var o := i * (2 + ACROSS)
		var fat := minf(d.h[0], 0.03) * 0.20                 # its side bulges out a little
		row[o] = lo - fat
		row[o + 1] = hi + fat
		for k in ACROSS:
			var q := u * s + w * lerpf(lo, hi, lerpf(0.06, 0.94, k / (ACROSS - 1.0)))
			row[o + 2 + k] = maxf(d.quick_height(q.x, q.y), 0.001)
	ply = clampf(d.ply(), 0.0012, 0.012)
	glued = d.glued
	all_grams = d.grams()
	mix = d.mix.duplicate()
	floury = d.floury
	kneaded = d.kneaded
	_ready_now()
	var b := d.global_basis * Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(w.x, 0, w.y))
	return Transform3D(b.orthonormalized(), d.global_position)


func _ready_now() -> void:
	_until.resize(ROW + 1)
	_until[0] = 0.0
	for i in ROW:
		var o := i * (2 + ACROSS)
		var t := 0.0
		for k in ACROSS:
			t += row[o + 2 + k]
		_until[i + 1] = _until[i] + t * (row[o + 1] - row[o])
	for i in ROW + 1:
		_until[i] /= maxf(_until[ROW], 1e-9)
	_mat.set_shader_parameter("kneaded", kneaded)
	_mat.set_shader_parameter("flour", lerpf(0.30, 0.75, floury))
	_solid()


## so much of the sheet lies on this side of x, 0..1
func before(x: float) -> float:
	var f := clampf((x - from) / maxf(to - from, 1e-6), 0.0, 1.0) * ROW
	var i := mini(int(f), ROW - 1)
	return lerpf(_until[i], _until[i + 1], f - i)


## where the knife began, and where it is now
func start() -> float:
	return from if way > 0.0 else to


func now_at() -> float:
	return cuts[-1] if cuts else start()


func left_over() -> float:
	return (to - now_at()) if way > 0.0 else (now_at() - from)


## the share of the sheet that is noodles by now
func share() -> float:
	return absf(before(now_at()) - before(start()))


func grams() -> float:
	return all_grams * share()


## [nearest z, farthest z, middle height] of the pack at x
func at_x(x: float) -> Array:
	var f := clampf((x - from) / maxf(to - from, 1e-6) * ROW - 0.5, 0.0, ROW - 1.001)
	var i := int(f)
	var a := i * (2 + ACROSS)
	var b := a + 2 + ACROSS
	f -= i
	return [lerpf(row[a], row[b], f), lerpf(row[a + 1], row[b + 1], f), lerpf(row[a + 4], row[b + 4], f)]


func _high(x: float, along: float) -> float:
	var f := clampf((x - from) / maxf(to - from, 1e-6) * ROW - 0.5, 0.0, ROW - 1.001)
	var i := int(f)
	f -= i
	var g := clampf((along - 0.06) / 0.88, 0.0, 1.0) * (ACROSS - 1.001)
	var k := int(g)
	g -= k
	var a := i * (2 + ACROSS) + 2 + k
	var b := a + 2 + ACROSS
	return lerpf(lerpf(row[a], row[a + 1], g), lerpf(row[b], row[b + 1], g), f)


## so many layers lie on each other at x
func layers(x: float) -> int:
	return clampi(roundi(float(at_x(x)[2]) / ply), 1, 8)


# ---------------------------------------------------------------- cut

## the knife went through at x. Gives back false if there is nothing to cut there
func slice(x: float) -> bool:
	x = clampf(x, from, to)
	if cuts.size() >= MOST or (x - now_at()) * way < 0.0008:
		return false
	var a := now_at()
	cuts.append(x)
	idle = 0.0
	_strip(cuts.size() - 1, minf(a, x), maxf(a, x))
	_solid()
	return true


## what all of them are like, for the bundle they become
func what() -> Dictionary:
	var many := cuts.size()
	var long := 0.0
	var a := start()
	for x in cuts:
		var mid := (a + x) * 0.5
		var r := at_x(mid)
		long += (float(r[1]) - float(r[0])) * layers(mid)
		a = x
	long /= maxf(many, 1.0)
	var wide := absf(now_at() - start()) / maxf(many, 1.0)
	var thick := ply
	var stuck := lerpf(1.0, 3.0, glued)                      # layers without flour between them stay one thick noodle
	thick *= stuck
	long /= stuck
	return {count = many, length_m = maxf(long, 0.05), thick_m = minf(thick, wide), wide_m = maxf(thick, wide), grams = grams(), salt = float(mix.get("~salt", 0.0)) * share(), flour = clampf(floury, 0.1, 0.8)}


## one strip: folded as it lies there now, and as it is going to lie in the nest
func _strip(n: int, a: float, b: float) -> void:
	var x := (a + b) * 0.5
	var half := maxf((b - a) * 0.5 - GAP, 0.0005)
	var r := at_x(x)
	var seed_ := fmod(n * 0.618034 + 0.13, 1.0)
	var lo := float(r[0]) + (seed_ - 0.5) * 0.005            # the knife drags one along a little, and the next one not
	var hi := float(r[1]) + (seed_ - 0.5) * 0.005
	var many := layers(x)
	var lean := (seed_ - 0.5) * 0.005                        # no two lie quite alike
	var p := PackedVector3Array()                            # the middle of the noodle, folded
	var up := PackedVector3Array()                           # and which way its upper side looks
	var thick := PackedFloat32Array()
	for k in LONG:
		var t := k / (LONG - 1.0) * many
		var j := mini(int(t), many - 1)
		var f := t - j
		var along := f if j % 2 == 0 else 1.0 - f
		var h := _high(x, along)
		var y := j + 0.5
		if j < many - 1:
			y += 0.5 * smoothstep(0.80, 1.0, f)
		if j > 0:
			y -= 0.5 * (1.0 - smoothstep(0.0, 0.20, f))
		p.append(Vector3(x + lean * (along - 0.5), y / many * h, lerpf(lo, hi, along)))
		thick.append(h / many * 0.485)
	for k in LONG:
		var d := p[mini(k + 1, LONG - 1)] - p[maxi(k - 1, 0)]
		up.append(Vector3(0, d.z, -d.y).normalized())
	var g := n % Strands.G
	_lies.live = Strands.G
	_lies.long = maxf((hi - lo) * many, 0.12)
	var much := maxf(all_grams, 30.0)
	var wide := Vector2.ONE * clampf(0.074 * pow(much / 150.0, 0.36), 0.05, 0.13)      # as NoodleBundle lies
	var high := clampf(0.030 * pow(much / 150.0, 0.30), 0.012, 0.055)
	var off := Vector3(cos(seed_ * 40.0), 0, sin(seed_ * 40.0)) * 0.008 * fmod(seed_ * 7.0, 1.0) + Vector3.UP * 0.006 * fmod(seed_ * 13.0, 1.0)
	var q := PackedVector3Array()
	for k in LONG:
		var i := k / 2
		q.append(_lies.nest(g, i, wide, 0.002 + ply * 0.5, high, 0.0).lerp(_lies.nest(g, mini(i + 1, Strands.N - 1), wide, 0.002 + ply * 0.5, high, 0.0), 0.5 * (k % 2)) + off)
	var c := n / CHUNK
	if c >= _nets.size():
		_nets.append(ArrayMesh.new())
		var m := MeshInstance3D.new()
		m.mesh = _nets[c]
		m.material_override = _mat
		m.custom_aabb = AABB(Vector3(-0.35, -0.01, -0.35), Vector3(0.70, 0.16, 0.70))
		add_child(m)
		_parts.append(m)
		_points = [PackedVector3Array(), PackedVector2Array(), PackedFloat32Array(), PackedFloat32Array(), PackedInt32Array()]
	var o: int = _points[0].size()
	var texture := Vector2(seed_ * 3.0, seed_ * 7.0)
	var fat := ply * lerpf(1.0, 3.0, glued)                  # in the nest it is as wide as the bundle's noodles are drawn, see strand.gdshader
	var round_ := (0.4 * minf(fat, b - a) + 0.6 * maxf(fat, b - a)) * 0.66
	var run := 0.0
	for k in LONG:
		var d := q[mini(k + 1, LONG - 1)] - q[maxi(k - 1, 0)]
		var beside := d.cross(Vector3.UP).normalized()
		var over := beside.cross(d).normalized()
		if over.y < 0.0:
			over = -over
		if k > 0:
			run += p[k].distance_to(p[k - 1])
		for e in 4:
			var sx := -1.0 if e == 0 or e == 3 else 1.0
			var sy := 1.0 if e < 2 else -1.0
			_points[0].append(p[k] + Vector3(half * sx, 0, 0) + up[k] * thick[k] * sy)
			_points[1].append(texture + Vector2((half * sx + thick[k] * sy) / Dough.TILE, run / Dough.TILE))
			var l := q[k] + beside * round_ * sx + over * minf(round_, ply * 0.5) * sy
			_points[2].append_array([l.x, l.y, l.z, 0.0])
			_points[3].append_array([sx, sy, float(n), k / (LONG - 1.0)])
	for k in LONG - 1:
		for e in 4:
			var i := o + k * 4 + e
			var j := o + k * 4 + (e + 1) % 4
			_points[4].append_array([i, j, i + 4, j, j + 4, i + 4])
	for e: int in [0, (LONG - 1) * 4]:
		_points[4].append_array([o + e, o + e + 1, o + e + 2, o + e, o + e + 2, o + e + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _points[0]
	arr[Mesh.ARRAY_TEX_UV] = _points[1]
	arr[Mesh.ARRAY_CUSTOM0] = _points[2]
	arr[Mesh.ARRAY_CUSTOM1] = _points[3]
	arr[Mesh.ARRAY_INDEX] = _points[4]
	_nets[c].clear_surfaces()
	_nets[c].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


var _points := []                # of the net that is still growing


## a box round what is cut by now: that is what a hand finds
func _solid() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()
	var a := minf(start(), now_at())
	var b := maxf(start(), now_at())
	var mid := at_x((a + b) * 0.5)
	var h := maxf(float(mid[2]), 0.012)
	card.solid = [{box = Vector3((a + b) * 0.5, h * 0.5, (float(mid[0]) + float(mid[1])) * 0.5), half = Vector3(maxf((b - a) * 0.5, 0.004), h * 0.5, maxf((float(mid[1]) - float(mid[0])) * 0.5, 0.01)), base = 0.0}]
	ShapeMath.add_bodies(card.solid, self)
	_wide = maxf(b - a, 0.02) * 0.5


# ---------------------------------------------------------------- shaken up

## somebody's fingers go through it at x: this much looser, less the further away
func toss(x: float, much: float) -> void:
	idle = 0.0
	var a := start()
	for i in cuts.size():
		var d := ((a + cuts[i]) * 0.5 - x) / 0.055
		a = cuts[i]
		loose[i] = minf(1.0, loose[i] + much * (0.32 + 0.68 * exp(-d * d)) * (0.75 + 0.5 * fmod(i * 0.618034, 1.0)))
	_moves = true


func looseness() -> float:
	var t := 0.0
	for i in cuts.size():
		t += loose[i]
	return t / maxf(cuts.size(), 1.0)


## all of them lie in the nest, also to the eye
func ready_to_go() -> bool:
	if dough_id or cuts.is_empty() or looseness() < LET:
		return false
	for i in cuts.size():
		if _shown[i] < 0.985:
			return false
	return true


## The bundle is there now. The picture of the strips stays a moment longer and melts into it, so nobody sees one become the other
func melt() -> void:
	var left := Node3D.new()
	get_parent().add_child(left)
	left.global_transform = global_transform
	for m in _parts:
		remove_child(m)
		left.add_child(m)
	_parts.clear()
	var mat := _mat
	var t := left.create_tween()
	t.tween_interval(0.06)
	t.tween_method(func(k: float) -> void: mat.set_shader_parameter("stays", k), 1.0, 0.0, 0.40)
	t.tween_callback(left.queue_free)


## somebody points at it. Only its own shader knows its shape, so nothing else may be drawn over it
func light(on: bool) -> void:
	_mat.set_shader_parameter("aimed", 1.0 if on else 0.0)


func _process(dt: float) -> void:
	idle += dt
	if not _moves:
		return
	_moves = false
	var last := looseness() >= LET
	for i in cuts.size():
		var want := 1.0 if last or loose[i] > 0.5 else loose[i] * 0.22      # one hangs on, and then it comes: none stays halfway in the air
		if absf(_shown[i] - want) > 0.001:
			_shown[i] = move_toward(lerpf(_shown[i], want, 1.0 - exp(-7.0 * dt)), want, dt * 0.25)
			_moves = true
	_mat.set_shader_parameter("loose", _shown)


func _physics_process(_dt: float) -> void:                  # it lies there; nothing pushes it and it falls nowhere
	pass


func shapes_middle() -> Vector3:
	return card.solid[0].get("box", super.shapes_middle()) if card.solid else Vector3.ZERO


func wide() -> float:
	return _wide


# ---------------------------------------------------------------- for friends

func pack() -> PackedByteArray:
	return var_to_bytes([dough_id, from, to, way, row, ply, glued, all_grams, mix, floury, kneaded, cuts, loose.slice(0, cuts.size())])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data)
	if not a is Array or a.size() != 13 or not a[4] is PackedFloat32Array or a[4].size() != ROW * (2 + ACROSS) or not a[8] is Dictionary or not a[11] is PackedFloat32Array or a[11].size() > MOST or not a[12] is PackedFloat32Array:
		return
	for i: int in [1, 2, 3, 5, 6, 7, 9, 10]:
		if not a[i] is float or not is_finite(a[i]):
			return
	var all := NoodleCuts.at(kitchen)
	if all and id not in all.strips:
		all.strips.append(id)
	dough_id = a[0]
	from = clampf(a[1], -0.5, 0.5)
	to = clampf(a[2], from + 0.001, 0.5)
	way = signf(a[3]) if a[3] != 0.0 else 1.0
	row = a[4]
	ply = clampf(a[5], 0.0012, 0.012)
	glued = clampf(a[6], 0.0, 1.0)
	all_grams = clampf(a[7], 1.0, 5000.0)
	mix = a[8]
	floury = clampf(a[9], 0.0, 1.0)
	kneaded = clampf(a[10], 0.0, 1.0)
	_ready_now()
	for x: float in a[11]:
		slice(x)
	for i in mini(cuts.size(), a[12].size()):
		loose[i] = clampf(a[12][i], 0.0, 1.0)
		_shown[i] = loose[i]
	_mat.set_shader_parameter("loose", _shown)
