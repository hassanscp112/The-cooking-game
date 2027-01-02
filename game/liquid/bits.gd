class_name Bits
extends Node3D
## The pieces in the soup: carrot, potato, meat and green. How many are in which vessel stands in its Brew ("#carrot" and so on)
## and is the same for all players. Where each one is, is only looks, and everybody works that out alone.
## What the cooks cut themselves is in there in the same way: a Bit that moves a real thing instead of a picture (`things`).
##
## Everything in a soup has weight. Meat and potatoes go down and lie on the bottom and on each other, an onion bobs low in the
## soup, and nothing stirs by itself: pieces only go where the soup takes them, the heavier the later, and in a soup that
## stands still they lie still. They never turn on their own axis, only a strong swirl takes them round a little.

const KINDS := ["#carrot", "#potato", "#meat", "#green"]
const SIZE := [0.0172, 0.0156, 0.0176, 0.0160]
const RIDE := [0.10, -0.12, -0.10, 0.10]                  # how far its middle is above the soup, in its own size
const MANY := 90                 # of one kind, everywhere together
const NONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
const COVER := 0.48              # this much of the top may be pieces; the rest of them are further down

## What floats, and how much of its thickness looks out of the soup. Everything else sinks
const FLOATS := {onion = 0.12, carrot = 0.06, mushroom = 0.28, chanterelle = 0.28, penny_bun = 0.26, oyster_mushroom = 0.26, pumpkin = 0.10, tomato = 0.08,
	aubergine = 0.26, aubergine_flesh = 0.06, zucchini = 0.12, cucumber = 0.12, pepper = 0.22, chili = 0.16, lemon = 0.10, spinach = 0.62, parsley = 0.72,
	mint = 0.72, dill = 0.72, basil = 0.72, thyme = 0.72, wild_garlic = 0.66, sorrel = 0.66, scallion = 0.20, vine_leaf = 0.55, tail_fat = 0.10,
	cabbage = 0.40, star_anise = 0.30, tofu = 0.05,
	bread = 0.32, falafel = 0.10, walnut = 0.18, cheese = 0.08, melting_cheese = 0.08, truffle = 0.06, desert_truffle = 0.06, honeycomb = 0.10, vanilla = 0.30, pickles = 0.08, onion_sumac = 0.12}


class Bit:
	var kind := 0
	var home := 0                # the vessel, -1 the table
	var p := Vector2.ZERO        # as in Flow: from the middle, 1 is the wall
	var v := Vector2.ZERO
	var go := Vector2.ZERO
	var sink := 0.0              # 1: out of sight
	var leaving := false
	var size := 0.012
	var lean := Basis()
	var yaw := 0.0
	var spin := 0.0
	var seed_ := 0.0
	var falls := false
	var place := Vector3.ZERO
	var speed := Vector3.ZERO
	var tumble := Vector3.ZERO
	var age := 0.0               # seconds in this home
	var looks_at := Vector3.INF  # where it is drawn, from the vessel's foot: a little behind where it is, so that a push from all sides is no trembling
	var level := 0.0             # the soup's height where it is
	var lift := 0.0              # how much of that is waves
	var row := -1                # its place in the picture of its kind, -1: no room there
	var close: Array[Bit] = []   # those next to it, looked up now and then
	var ride := 0.0              # how far its middle is above the soup, metres
	var flat := 0.0              # and above the bottom, where it lies: half as thick as it is
	var down := 0.03             # how far it goes when it sinks
	var thing: Item              # a real piece of food, or null
	var mid := Vector3.ZERO      # the middle of that, in its own space
	var stand := Basis()         # how it wants to lie: on its flat side
	var long := 0.012            # half its longest side
	var little := false          # only a ladle gets it out
	var under := false           # it is heavier than soup
	var y := 0.0                 # how high its middle is above the vessel's foot, metres
	var vy := 0.0
	var mass := 0.005            # kilos
	var wide := 0.012            # for the others it is so wide, metres
	var arm := 0.0               # a long one: so much longer than that, to both ends
	var along := Vector2.RIGHT   # and which way that lies
	var long_axis := Vector3.RIGHT
	var tip := Vector2.ZERO      # it leans on something: how far its top side is turned that way
	var tips := Vector2.ZERO     # and how far it should be
	var rise := 0.0              # the soup comes up here and takes it along, metres a second
	var lies := false            # on the bottom, or on something that does
	var floor_ := 0              # and how many are under it
	var out := true              # it looks out of the soup
	var hurry := 6.0             # how soon it goes along with the soup
	var spring := 110.0          # and how soon it is back at the top


var liquids: Node3D
var all: Array[Bit] = []
var things := {}                 # number of a real piece -> its Bit
var _in := {}                    # home -> those who are there
var _flying: Array[Bit] = []
var _lying: Array[Bit] = []      # on the table or the ground
var _rows: Array = [[], [], [], []]      # who stands where in the picture. Only those who moved are written anew
var _mm: Array[MultiMesh] = []
var _drawn: Array[GeometryInstance3D] = []      # what draws them
var _reach: Array[AABB] = []     # and how far they lie apart
var _beats := {}                 # vessel id -> how often it had its turn. One count for all would miss every sixth turn for good, with two pots on
var _rng := RandomNumberGenerator.new()
var _were := {}                  # vessel -> [how wide the soup was, which way the vessel looked, how high the soup stood, where the vessel was, seconds of rest, seconds since the soup was last moved]


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://liquid/bit.gdshader")
	skin.set_shader_parameter("skin", preload("res://liquid/art/bits.png"))
	for m: ArrayMesh in [_coin(), _lump(0.42, 0.05, 1, Vector3(1.0, 0.78, 0.86)), _lump(0.46, 0.08, 2, Vector3(1.05, 0.74, 0.86)), _leaf()]:
		var mm := _many(m, skin)
		mm.use_custom_data = true
		mm.instance_count = MANY
		mm.visible_instance_count = 0
		_mm.append(mm)


func _many(m: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.layers = 2 | 4                                         # 2: the coals are under the pot, not over it. 4: the glow over the big pot reaches them
	add_child(n)
	_drawn.append(n)
	_reach.append(AABB())
	return mm


# ---------------------------------------------------------------- the four shapes, about 1 across from the middle

static func _tile(kind: int, u: float, v: float) -> Vector2:
	return (Vector2(kind % 2, kind / 2) + Vector2(clampf(u, 0.02, 0.98), clampf(v, 0.02, 0.98))) * 0.5


static func _done(s: SurfaceTool) -> ArrayMesh:
	s.index()
	return s.commit()


## a slice of carrot, not quite round and thicker on one side
static func _coin() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var rim := []
	for i in n:
		var a := TAU * i / n
		rim.append(Vector2(cos(a), sin(a)) * (1.0 + 0.07 * sin(a * 2.0 + 0.6) + 0.04 * sin(a * 3.0)))
	var high := func(p: Vector2) -> float: return 0.27 + p.x * 0.06
	for up: float in [1.0, -1.0]:
		for i in n:
			var a: Vector2 = rim[i]
			var b: Vector2 = rim[(i + 1) % n]
			var pts := [Vector2.ZERO, a * 0.9, b * 0.9] if up > 0.0 else [Vector2.ZERO, b * 0.9, a * 0.9]
			for p: Vector2 in pts:
				s.set_normal(Vector3(p.x * 0.25, up, p.y * 0.25).normalized())
				s.set_uv(_tile(0, 0.5 + p.x * 0.46, 0.5 + p.y * 0.46))
				s.add_vertex(Vector3(p.x, high.call(p) * up, p.y))
	var steps := [[0.9, 1.0], [1.0, 0.62], [1.0, -0.62], [0.9, -1.0]]
	for i in n:
		for j in 3:
			var c := []
			for q: Vector2i in [Vector2i(0, j), Vector2i(1, j), Vector2i(1, j + 1), Vector2i(0, j), Vector2i(1, j + 1), Vector2i(0, j + 1)]:
				var r: Vector2 = rim[(i + q.x) % n]
				var w: Array = steps[q.y]
				c.append([Vector3(r.x * w[0], high.call(r) * w[1], r.y * w[0]), Vector3(r.x, float(w[1]) * 0.7, r.y).normalized(), r])
			for k: Array in c:
				s.set_normal(k[1])
				s.set_uv(_tile(0, 0.5 + k[2].x * (0.40 + 0.05 * k[1].y), 0.5 + k[2].y * (0.40 + 0.05 * k[1].y)))
				s.add_vertex(k[0])
	return _done(s)


## a cut cube, boiled soft: rounded, and pushed out of shape
static func _lump(square: float, rough: float, kind: int, shape: Vector3) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 3
	var put := func(q: Vector3) -> Vector3:
		var ball := q.normalized()
		var o := ball.lerp(q * 0.86, square)
		o *= 1.0 + rough * (sin(q.x * 3.1 + q.y * 2.3 + kind) + sin(q.z * 3.7 - q.x * 2.1 + kind * 2.0) + 0.6 * sin(q.y * 5.0 + q.z * 4.0))
		return o * shape
	for side in 6:
		var up := Vector3.ZERO
		up[side / 2] = 1.0 if side % 2 == 0 else -1.0
		var a := Vector3(up.y, up.z, up.x)
		var b := up.cross(a)
		for i in n:
			for j in n:
				var p := []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u := (i + c.x) * 2.0 / n - 1.0
					var v := (j + c.y) * 2.0 / n - 1.0
					var q := up + a * u + b * v
					var at: Vector3 = put.call(q)
					var e := 0.05
					var away: Vector3 = ((put.call(q + a * e) as Vector3) - at).cross((put.call(q + b * e) as Vector3) - at).normalized()
					p.append([at, away, _tile(kind, u * 0.5 + 0.5, v * 0.5 + 0.5)])
				for c in [0, 2, 1, 0, 3, 2]:
					s.set_normal(p[c][1])
					s.set_uv(p[c][2])
					s.add_vertex(p[c][0])
	return _done(s)


## a torn leaf, soft and bent, with a back
static func _leaf() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 4
	var put := func(u: float, v: float) -> Vector3:
		var w := 0.62 * (1.0 - 0.75 * pow(absf(v), 2.2)) * (1.0 + 0.16 * sin(v * 7.0 + signf(u) * 1.3))
		return Vector3(u * w, 0.16 + 0.24 * absf(u) - 0.30 * v * v + 0.10 * sin(u * 4.0 + v * 3.0), v * 1.12)
	for back in 2:
		for i in n:
			for j in n:
				var p := []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u := (i + c.x) * 2.0 / n - 1.0
					var v := (j + c.y) * 2.0 / n - 1.0
					var at: Vector3 = put.call(u, v)
					var away: Vector3 = ((put.call(u, v + 0.05) as Vector3) - at).cross((put.call(u + 0.05, v) as Vector3) - at).normalized()
					p.append([at - away * 0.05 * back, away * (1.0 - 2.0 * back), _tile(3, 0.5 + u * 0.42, 0.5 + v * 0.46)])
				for c: int in ([0, 1, 2, 0, 2, 3] if back == 0 else [0, 2, 1, 0, 3, 2]):
					s.set_normal(p[c][1])
					s.set_uv(p[c][2])
					s.add_vertex(p[c][0])
	return _done(s)


# ---------------------------------------------------------------- where they go

func clear() -> void:
	for b in all:
		b.close.clear()                                      # they know each other, and would never go away
	for b: Bit in things.values():
		b.close.clear()
	all.clear()
	things.clear()
	_in.clear()
	_were.clear()
	_flying.clear()
	_lying.clear()
	_rows = [[], [], [], []]
	for m in _mm:
		m.visible_instance_count = 0
	for k in _reach.size():
		_reach[k] = AABB()


func _exit_tree() -> void:
	clear()


func _new(kind: int, home: int) -> Bit:
	var b := Bit.new()
	b.kind = kind
	b.size = SIZE[kind] * _rng.randf_range(0.80, 1.18)
	b.seed_ = _rng.randf() * TAU
	b.yaw = _rng.randf() * TAU
	var most := 0.75 if kind == 0 else (0.35 if kind == 3 else 1.4)
	b.lean = Basis.from_euler(Vector3(_rng.randf_range(-most, most), 0, _rng.randf_range(-most, most)))
	b.ride = b.size * float(RIDE[kind])
	b.flat = b.size * (0.45 if kind != 3 else 0.1)
	b.down = b.size * 2.6
	b.wide = b.size
	b.mass = 4000.0 * b.size * b.size * b.size
	all.append(b)
	_move_in(b, home)
	if _rows[kind].size() < MANY:
		b.row = _rows[kind].size()
		_rows[kind].append(b)
		_mm[kind].set_instance_transform(b.row, NONE)
		_mm[kind].visible_instance_count = b.row + 1
	return b


func _move_in(b: Bit, home: int) -> void:
	b.home = home
	if not _in.has(home):
		_in[home] = []
	_in[home].append(b)
	b.y = -1.0                                               # not known yet: it comes in at the top
	wake(home)


## something happens in there: what lay still has to look again
func wake(home: int) -> void:
	if _were.has(home):
		_were[home][4] = 0.0
		_were[home][5] = 0.0
	if home >= 0 and liquids.tops.has(home):
		(liquids.tops[home] as Surface).called = true


## nothing in this vessel moves
func still(home: int) -> bool:
	return not any_in(home) or _were.has(home) and _were[home][4] > REST


func _gone(b: Bit) -> void:
	wake(b.home)
	_in[b.home].erase(b)
	_flying.erase(b)
	_lying.erase(b)
	all.erase(b)
	b.close.clear()
	if b.row >= 0:                                           # the last one takes its place
		var r: Array = _rows[b.kind]
		var last: Bit = r.pop_back()
		var mm := _mm[b.kind]
		if last != b:
			mm.set_instance_transform(b.row, mm.get_instance_transform(last.row))
			mm.set_instance_color(b.row, mm.get_instance_color(last.row))
			mm.set_instance_custom_data(b.row, mm.get_instance_custom_data(last.row))
			last.row = b.row
			r[b.row] = last
		mm.visible_instance_count = r.size()
		b.row = -1


## which kinds a ladle takes along that comes up here: those next to it
func near(vessel: Item, at: Vector3, n: int, brew: Brew) -> Dictionary:
	var out := {}
	if not liquids.tops.has(vessel.id):                      # a pan
		return out
	var top: Surface = liquids.tops[vessel.id]
	var p := top.spot(at)
	var close: Array = _in.get(vessel.id, []).filter(func(b: Bit) -> bool: return not b.falls and b.thing == null)
	close.sort_custom(func(a: Bit, b: Bit) -> bool: return a.p.distance_squared_to(p) < b.p.distance_squared_to(p))
	var left := brew.bits.duplicate()
	for i in n:
		var k: String = KINDS[close[i].kind] if i < close.size() else KINDS[_rng.randi() % 4]
		if int(left.get(k, 0)) > 0:
			left[k] -= 1
			out[k] = int(out.get(k, 0)) + 1
	return out


## these go from here to there. Poured: they fall from the lip; otherwise they change over at once
func move(from: Item, to: int, what: Dictionary, at: Vector3, speed := Vector3.INF) -> void:
	for k: String in what:
		if not k.begins_with("#"):
			continue
		var kind := KINDS.find(k)
		for i in int(what[k]):
			var one: Bit = null
			for b: Bit in _in.get(from.id, []):
				if b.kind == kind and not b.falls:
					if one == null or _where(b, from).distance_squared_to(at) < _where(one, from).distance_squared_to(at):
						one = b
			if to == -2:
				if one:
					_gone(one)
				continue
			if one == null:
				one = _new(kind, from.id)
				one.place = at
			else:
				one.place = _where(one, from)
			wake(one.home)
			_in[one.home].erase(one)
			_flying.erase(one)
			_move_in(one, to)
			one.age = 0.0
			one.leaving = false
			one.sink = 0.0
			if speed == Vector3.INF and liquids.tops.has(to):
				var top: Surface = liquids.tops[to]
				one.p = ((one.place - top.global_position) if top.visible else Vector3.ZERO).limit_length(top.wide * 0.6).x / maxf(top.wide, 0.01) * Vector2.RIGHT
				one.p.y = _rng.randf_range(-0.4, 0.4)
				one.v = Vector2.ZERO
				one.falls = false
			else:
				one.falls = true
				_flying.append(one)
				var wild := 0.03 + (0.22 * maxf(0.0, speed.length() - 0.5) if speed != Vector3.INF else 0.0)      # thrown out they scatter
				one.speed = (speed if speed != Vector3.INF else Vector3.ZERO) * _rng.randf_range(0.8, 1.15) + Vector3(_rng.randfn(0, wild), _rng.randf_range(0.0, 0.08), _rng.randfn(0, wild))
				var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
				var front := (eye.global_position - at).normalized() * (0.010 + one.size) if eye else Vector3.ZERO      # on your side of the stream, to be seen
				one.place = at + front + Vector3(_rng.randfn(0, 0.004), 0.004, _rng.randfn(0, 0.004))
				one.tumble = Vector3(_rng.randf_range(-4, 4), 0.0, _rng.randf_range(-4, 4))


func _where(b: Bit, v: Item) -> Vector3:
	if not liquids.tops.has(v.id):
		return v.global_position
	var top: Surface = liquids.tops[v.id]
	return top.global_position + Vector3(b.p.x, 0, b.p.y) * top.wide


## those in the air and on the table. The ones in a vessel move when that is drawn anew (Liquids calls `swim`)
func frame(dt: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var b := _flying[i]
		b.age += dt
		_fall(b, dt)
		if not b.falls:
			_flying.remove_at(i)
			if b.size < 0.002:
				_gone(b)
				continue
			if b.home == -1:
				_lying.append(b)
		_draw(b)
	for i in range(_lying.size() - 1, -1, -1):
		var b := _lying[i]
		b.age += dt
		if b.age > 14.0:
			b.size -= dt * 0.01
			if b.size < 0.002:
				_gone(b)
			else:
				_draw(b)


func swim(v: Item, brew: Brew, dt: float, boil := 0.0) -> void:
	if brew.bits.is_empty() and not _in.has(v.id):
		return
	var mine: Array = _in.get(v.id, [])
	for b: Bit in mine:
		if not b.falls:
			b.age += dt
	_agree(v, brew)
	mine = _in.get(v.id, [])
	_beats[v.id] = int(_beats.get(v.id, 0)) + 1
	_swim(v, mine, minf(dt, 0.1), boil)
	for i in range(mine.size() - 1, -1, -1):
		var b: Bit = mine[i]
		if b.leaving and b.sink >= 1.0:
			_gone(b)


## as many to be seen as there are, if there is room for them; others wait further down
func _agree(v: Item, brew: Brew) -> void:
	var mine: Array = _in.get(v.id, [])
	var n := [0, 0, 0, 0]
	var taken := 0.0                                         # square metres of the top that real pieces take
	for b: Bit in mine:
		if b.thing:
			if b.out:
				taken += b.size * b.size
		elif not b.leaving:
			n[b.kind] += 1
	var total := brew.pieces()
	var room := 5
	if liquids.tops.has(v.id) and Hollow.of(v).brim.x > 0.06:
		var w: float = maxf((liquids.tops[v.id] as Surface).wide, 0.03)
		room = clampi(int((COVER * w * w - taken) / 0.00031), 3, 72)
	var want := mini(total, room)
	var seen: int = n[0] + n[1] + n[2] + n[3]
	for k in 4:
		var there := int(brew.bits.get(KINDS[k], 0))
		if n[k] > there:
			for b: Bit in mine:
				if b.kind == k and not b.leaving and not b.falls and b.age > 0.9:
					b.leaving = true
					seen -= 1
					break
	if seen > want + 1:                                       # too crowded: one goes under
		for b: Bit in mine:
			if not b.thing and not b.leaving and not b.falls and b.age > 0.9:
				b.leaving = true
				break
	var at_start := mine.is_empty() and total > 5
	while seen < want:
		var best := -1
		var lack := 0.0
		for k in 4:
			var there := int(brew.bits.get(KINDS[k], 0))
			var short: float = float(want) * there / total - n[k]
			if n[k] < there and (best < 0 or short > lack):
				best = k
				lack = short
		if best < 0:
			break
		var b := _new(best, v.id)
		b.p = Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 0.85
		b.sink = 0.0 if at_start else 1.0
		n[best] += 1
		seen += 1
		if not at_start:
			break                                                # one after the other


const REST := 0.5                # seconds without any movement, and it is not looked at any more


func _swim(v: Item, mine: Array, dt: float, boil: float) -> void:
	if not liquids.tops.has(v.id) or mine.is_empty():
		return
	var top: Surface = liquids.tops[v.id]
	var f := top.flow
	var h := Hollow.of(v)
	var wide := maxf(top.wide, 0.01)
	var foot := v.global_position.y
	var high := top.high - foot
	var x := v.global_basis.x
	var looks := atan2(-x.z, x.x)
	if not _were.has(v.id):
		_were[v.id] = [wide, looks, high, v.global_position, 0.0, 0.0]
	var were: Array = _were[v.id]
	# Whoever turns round with a bowl in the hands turns what lies in it: otherwise it spins in there before their eyes
	var turned := wrapf(looks - float(were[1]), -PI, PI)
	if absf(turned) > 1.2:
		turned = 0.0
	var carried: bool = v.global_position != were[3] or turned != 0.0
	were[1] = looks
	were[3] = v.global_position
	var stirred := maxf(f.wild, absf(f.turn) * 0.1) if f else 0.0
	if stirred > 0.03 or boil > 0.02 or absf(high - float(were[2])) > 0.0003 or v.global_basis.y.y < 0.995 and carried or carried and top._swing.length_squared() > 0.0004:
		were[4] = 0.0
		were[5] = 0.0
	if were[4] > REST and not carried:
		return
	# A heap of pieces that lean on each other never finds a place where none of them pushes. In still soup they have a few seconds for it, and come to rest
	were[5] += dt
	var ease_ := 1.0 - smoothstep(1.2, 4.0, were[5])
	if ease_ <= 0.0:
		were[4] = maxf(were[4], REST + 0.001)
	were[2] = high
	var grew: float = were[0] / wide                         # they are measured by the top, and the top gets wider when something is poured in
	were[0] = wide
	var asleep: bool = were[4] > REST
	var n := mine.size()
	var every := maxi(1, roundi((0.1 if stirred > 0.1 else 0.2) / maxf(dt, 0.004)))       # each one looks where to go so often
	var t := Time.get_ticks_msec() * 0.001
	var turn := f.turn if f else 0.0
	var round_ := Vector2.from_angle(-turn * 0.85 * dt)      # what they want and how they go turns with the pot, or all of them end up at the wall
	var with_it := Vector2.from_angle(-turned)
	var quick := 1.0 - exp(-dt * 7.0)
	var lean := 1.0 - exp(-dt * 5.0)
	var middle := top.global_position
	var shallow := high - h.bottom < 0.06 or wide < 0.1
	var wet := top.visible
	var seen: bool = wet or liquids.brews[v.id].amount() <= 0.5        # not in a ladle that is under the soup
	var warm := top.warmth
	var thick := f.thick if f else 0.1
	var bobs := 0.0016 * top.alive
	var c: Color = f.shown if f else liquids.brews[v.id].colour()
	var laid := PackedVector4Array()
	var near := 1.0 - exp(-dt * lerpf(14.0, 70.0, smoothstep(0.03, 0.25, stirred)))
	var fastest := 0.0
	if not asleep:
		dt *= ease_
	_ladles = liquids.ladles_in(v) if f and f.spoon.x < 5.0 else []
	var beat: int = _beats[v.id]
	for i in n:
		var b: Bit = mine[i]
		if b.falls:
			continue
		var p := b.p * grew
		if turned != 0.0:
			p = Vector2(p.x * with_it.x - p.y * with_it.y, p.x * with_it.y + p.y * with_it.x)
			b.v = b.v.rotated(-turned)
			b.go = b.go.rotated(-turned)
			b.tip = b.tip.rotated(-turned)
			b.looks_at = b.looks_at.rotated(Vector3.UP, turned) if b.looks_at != Vector3.INF else b.looks_at
			b.along = b.along.rotated(-turned)
			b.yaw += turned
		if b.y < 0.0:
			b.y = high + b.ride - b.sink * b.down
		b.p = p
		if not asleep:
			if (i + beat) % every == 0:
				if b.thing and b.thing is Food:                  # soft rings of onion slide out of each other, sooner where somebody stirs
					(b.thing as Food).unring((0.010 + 0.25 * stirred + 0.05 * boil) * dt * every)
				_look(b, mine, f, wide, boil, t, (i + beat) / every % 4 == 0 or b.close.is_empty())
			var was := Vector3(p.x * wide, b.y, p.y * wide)
			# where the soup takes it: the heavier, the later
			var slow := 1.0 - exp(-dt * b.hurry)
			var g := b.go
			var u := b.v
			g = Vector2(g.x * round_.x - g.y * round_.y, g.x * round_.y + g.y * round_.x)
			b.go = g
			u = Vector2(u.x * round_.x - u.y * round_.y, u.x * round_.y + u.y * round_.x).lerp(g, slow)
			b.v = u
			var far := sqrt(maxf(p.length_squared() + 2.0 * p.dot(u) * dt, 0.0))       # a straight step along a circle would lead outwards
			p += u * dt
			p *= far / maxf(p.length(), 0.001)
			b.p = p
			b.lies = false
			b.floor_ = 0
			b.tips = Vector2.ZERO
			if b.thing:
				_touch(b, wide, high, dt)
				p = b.p
			# up and down
			b.level = lerpf(b.level, b.lift + top.slosh.dot(p) * wide, quick * 1.6)
			var level := high + b.level
			if b.leaving:
				b.sink = minf(b.sink + dt * 1.6, 1.0)
			elif b.sink > 0.0:
				b.sink = maxf(b.sink - dt * 0.9, 0.0)
			if not b.under:
				var goal := level + b.ride - b.sink * b.down + sin(t * 1.9 + b.seed_) * bobs
				b.vy = (b.vy + clampf((goal - b.y) * b.spring, -5.0, 5.0) * dt) * exp(-dt * 0.8 * sqrt(b.spring))
				b.vy = clampf(b.vy, -1.5, 0.35)
			elif b.y - b.flat > level:                           # still above it
				b.vy -= 9.8 * dt
			else:
				var down := clampf(0.15 + b.flat * 7.0, 0.15, 0.40) * (1.0 - 0.75 * thick)
				b.vy = lerpf(b.vy, b.rise - down, 1.0 - exp(-dt * (4.0 + 0.06 / b.flat)))
			b.y += b.vy * dt
			# the wall and the bottom, at the depth it is at
			var out := p.length()
			var way := p / out if out > 0.001 else Vector2.RIGHT
			var reach := b.wide + absf(way.dot(b.along)) * b.arm
			var wall := 0.98 - b.size / wide if b.thing == null else (minf(wide, h.at(b.y - b.flat * 0.5)) - reach - 0.002) / wide
			wall = maxf(wall, 0.0)
			if out > wall:
				var back := minf((out - wall) * wide, 0.5 * dt)      # where the wall comes closer it slides, it does not jump
				if b.thing == null or b.age < 0.1:
					back = (out - wall) * wide
				out -= back / wide
				p = way * out
				b.p = p
				b.v -= way * maxf(b.v.dot(way), 0.0)
			if shallow or b.thing or not wet:                    # little soup: it lies on the bottom, and its edge is not in the wall
				var edge := minf(out * wide + (reach if b.thing else b.size * 0.8) * 0.7, h.brim.x)
				var ground := h.floor_at(edge) + b.flat
				if b.thing:                                          # too wide for the bottom of a bowl: it lies across it, higher up
					ground = maxf(ground, h.floor_at(minf(reach * 0.96, h.brim.x)) + b.flat * 0.8)
				if b.y < ground + 0.0005:
					b.y = ground if b.y > ground - 0.004 else b.y + minf(ground - b.y, 0.6 * dt)
					b.vy = maxf(b.vy, 0.0)
					b.lies = true
					var steep := (h.floor_at(edge) - h.floor_at(maxf(edge - 0.012, 0.0))) / 0.012
					if steep > 0.30 and b.thing:                     # down the slope, and it leans on the wall
						b.v -= way * minf(steep, 1.5) * (0.5 * dt if out * wide > 0.004 else 0.0) / wide
						b.tips -= way * minf(steep * 0.45, 0.45) * smoothstep(0.0, 0.3, out) * smoothstep(0.06, 0.02, b.flat)
			if b.thing and b.age < 4.0:
				b.lean = b.lean.slerp(b.stand, 1.0 - exp(-dt * b.hurry * 0.6)).orthonormalized()
			if b.vy < -0.05 and not b.lies and b.under and b.age < 3.0:      # a slice sways on its way down
				var sways := smoothstep(0.6, 0.25, b.flat / b.wide) * 0.30
				b.tips += Vector2(sin(b.age * 7.0 + b.seed_), cos(b.age * 5.5 + b.seed_ * 2.0)) * sways
			b.tip = b.tip.lerp(b.tips, lean)
			b.spin = lerpf(b.spin, -turn * 0.30 * smoothstep(0.5, 1.5, absf(turn)) * (0.3 if b.lies else 1.0), quick)
			b.yaw += b.spin * dt
			fastest = maxf(fastest, was.distance_squared_to(Vector3(p.x * wide, b.y, p.y * wide)) + b.tip.distance_squared_to(b.tips) * 1e-5 * dt)
			if b.sink > 0.0 or b.age < 0.3:
				fastest = 1.0
		var here := Vector3(p.x * wide, b.y, p.y * wide)
		b.looks_at = here if b.age < 0.4 or b.looks_at == Vector3.INF or b.looks_at.distance_squared_to(here) > 0.0016 else b.looks_at.lerp(here, near)
		b.place = Vector3(middle.x + b.looks_at.x, foot + b.looks_at.y, middle.z + b.looks_at.z)
		# its picture
		if b.row >= 0 or b.thing:
			var deep := high + b.level - b.y                     # its middle is so far under the top
			b.out = deep < b.flat + 0.001
			if b.thing:
				var shown: bool = seen and (not wet or (deep - b.flat) * top.murk < 4.5)      # nobody can see it down there, and a phone need not draw it
				if b.thing.visible != shown:
					b.thing.visible = shown
				if shown:
					_put(b)
			else:
				var size := b.size
				var mm := _mm[b.kind]
				if shallow:                                          # it can't go down, so it gets less
					size *= 1.0 - b.sink
				if seen and not _reach[b.kind].has_point(b.place):
					_reaches(b)
				mm.set_instance_transform(b.row, Transform3D((Basis(Vector3.UP, b.yaw) * b.lean).scaled(Vector3(size, size, size)), b.place) if seen else NONE)
				mm.set_instance_color(b.row, c)
				mm.set_instance_custom_data(b.row, Color(deep, 0, warm, 0))
			if wet and b.out and deep > -b.flat * 1.2 - b.size * 0.5:
				laid.append(Vector4(p.x, p.y, b.wide * (1.0 - b.sink) / wide, b.level / wide))      # the soup goes up and down with it, or it would wash over a slice
	top.lay(laid)
	if fastest > (0.0015 * dt) * (0.0015 * dt):
		were[4] = 0.0
	else:
		were[4] += dt


## where the soup takes it, looked up now and then
func _look(b: Bit, mine: Array, f: Flow, wide: float, boil: float, t: float, search: bool) -> void:
	var p := b.p
	var home := b.home
	if b.arm > 0.0:
		var a := Basis(Vector3.UP, b.yaw) * (b.lean * b.long_axis)
		b.along = Vector2(a.x, a.z).limit_length(1.0)
	if search:
		var mine_ := b.wide + b.arm
		b.close.clear()
		for o: Bit in mine:
			if o != b:
				var reach := (mine_ + o.wide + o.arm) * 1.25 / wide if b.thing and o.thing else (b.size + 0.021) * 2.1 / wide
				if p.distance_squared_to(o.p) < reach * reach:
					b.close.append(o)
	if f == null:
		b.go = Vector2.ZERO
		b.lift = 0.0
		b.rise = 0.0
		return
	b.lift = liquids.tops[home].high_at(p, f) * wide
	var go := f.at(p, true, 0.0)
	b.rise = 0.0
	if b.under:                                              # what lies on the bottom only goes along when the soup pulls hard, and a ladle right beside it lifts it
		var near := 0.0
		for at: Vector4 in [f.spoon, f.spoon_b]:
			if at.x < 5.0:
				near = maxf(near, Vector2(at.z, at.w).length() * exp(-p.distance_squared_to(Vector2(at.x, at.y)) / 0.06))
		b.rise = (near * 0.30 + absf(f.turn) * 0.03) * wide * 2.0 / (1.0 + b.mass * 6.0) + boil * 0.10 * smoothstep(0.03, 0.005, b.mass)
		go *= smoothstep(0.03, 0.22, go.length() * wide) * 0.60 if b.lies else 0.7
		go -= p * minf(absf(f.turn), 5.0) * 0.03
	else:
		go *= 0.90 / (1.0 + b.mass * 1.5)
	if boil > 0.01:                                          # boiling only jostles it, the heavier the less
		go += Vector2(sin(t * 2.3 + b.seed_ * 3.0), cos(t * 1.9 + b.seed_ * 5.0)) * boil * 0.030 / (wide * (1.0 + b.mass * 40.0))
	if b.thing == null:                                      # the small pictures keep apart without looking at how high they are
		go -= p * minf(absf(f.turn), 5.0) * 0.025
		go -= p * 0.05 * smoothstep(0.55, 0.95, p.length())
		for o in b.close:
			if o.falls or o.sink > 0.6 or o.home != home or not o.out:
				continue
			var d := p - o.p
			var far := (b.size + o.size) * 0.92 / wide
			var l := d.length_squared()
			if l < far * far * 2.4:
				l = sqrt(l)
				d = d / l if l > 0.001 else Vector2.from_angle(b.seed_)
				go += d * (far * 1.55 - l) * 0.35                    # loosely from afar, so that they spread
				if l < far:
					go += d * (far - l) * 9.0
	b.go = go


var _ladles := []                # in the vessel it is about: where the ladle is, seen from the vessel's foot, a place on its handle, which way that goes, how wide the ladle is


## It bumps into the others: beside each other they give way, the lighter one more, and what comes from above lies down on what is there
func _touch(b: Bit, wide: float, high: float, dt: float) -> void:
	var soft := 1.0 - exp(-dt * 16.0)
	var q := b.p * wide
	var push := Vector2.ZERO
	for o in b.close:
		if o.falls or o.home != b.home or o.thing == null and not o.out:
			continue
		var at := o.p * wide
		var d := q - at
		if b.arm > 0.0:
			d += b.along * clampf(-d.dot(b.along), -b.arm, b.arm)
		if o.arm > 0.0:
			d -= o.along * clampf(d.dot(o.along), -o.arm, o.arm)
		var far := (b.wide + o.wide) * 0.94
		var l := d.length()
		var tall := b.flat + o.flat
		var w := (b.y - o.y) / tall
		if l >= far or absf(w) >= 1.0:
			continue
		var e := l / far
		d = d / l if l > 0.0005 else Vector2.from_angle(b.seed_)
		if absf(w) > 0.45 or e < 0.45:
			var higher := ((b.y - b.flat) - (o.y - o.flat)) / minf(b.flat, o.flat)      # who came down on whom. Side by side on the bottom the heavy one stays there
			var over := higher > 0.5 or higher > -0.5 and (b.mass < o.mass or b.mass == o.mass and b.seed_ < o.seed_)
			if over:                                             # it lies on it, and leans where there is nothing under it
				var up := o.y + tall * sqrt(sqrt(1.0 - e * e * e * e)) - b.y
				if up > 0.0:
					b.y += minf(up * soft, 0.35 * dt)
					b.vy = maxf(b.vy, minf(o.vy, 0.0))
				b.lies = b.lies or o.lies
				b.floor_ = maxi(b.floor_, o.floor_ + 1)
				b.tips += d * e * minf(0.55, o.flat / maxf(b.wide + b.arm, 0.004))
				if not o.lies or not o.under and o.y < high + o.ride - 0.004:      # what floats carries nobody, also when it is held down: it slides off
					push += d * 0.10 * dt
				elif b.floor_ > 1:                                   # and nothing stays on top of a tower
					push += d * (0.03 + 0.03 * b.floor_) * dt
				elif e > 0.75:
					push += d * 0.06 * dt
			elif b.y > 0.0 and not b.under:                      # something lies on an onion: that goes down a little
				b.vy -= minf(o.mass / maxf(b.mass, 0.001), 3.0) * (1.2 if o.under else 0.6) * dt
		else:
			push += d * minf((sqrt(sqrt(1.0 - w * w * w * w)) - e) * far * soft, 0.30 * dt) * o.mass / (b.mass + o.mass)
	for l: Array in _ladles:                                 # nothing goes through a ladle: its bowl pushes what is beside it, its handle what floats higher up
		var low: Vector3 = l[0]
		var over := b.y - low.y
		if over < -0.03 - b.flat:
			continue
		var on := low
		if over > 0.025 + b.flat * 0.5:
			var up: Vector3 = l[2]
			on = l[1] + up * ((b.y - (l[1] as Vector3).y) / maxf(up.y, 0.2))
		var d := q - Vector2(on.x, on.z)
		if b.arm > 0.0:
			d += b.along * clampf(-d.dot(b.along), -b.arm, b.arm)
		var far := b.wide * 0.92 + (float(l[3]) if on == low else 0.011)
		var l_ := d.length()
		if l_ < far:
			d = d / l_ if l_ > 0.0005 else Vector2.from_angle(b.seed_)
			push += d * minf((far - l_) * soft * 1.5, (0.9 - minf(b.mass, 0.6)) * dt)
	b.tips = b.tips.limit_length(0.12 + 0.48 * smoothstep(0.05, 0.015, b.flat))
	b.p += push / wide


func _fall(b: Bit, dt: float) -> void:
	b.speed.y -= 9.8 * dt
	b.place += b.speed * dt
	b.lean = (Basis.from_euler(b.tumble * dt) * b.lean).orthonormalized()
	var u: Dictionary = liquids.under(b.place - b.speed * dt, null)      # from where it just was: now it may be right through a bowl
	if b.place.y > float(u.y) + b.size * 0.3 or b.speed.y > 0.0:
		return
	b.falls = false
	b.age = 0.0
	b.place.y = maxf(b.place.y, float(u.y) - 0.004)          # on a slow phone one step can go right through a bowl
	if b.thing:                                              # wherever it came down: it is where everybody was told it is
		var into := liquids.kitchen.thing(b.home) as Item
		if into:
			var top: Surface = liquids.top_of(into)
			_splash_in(b, top, b.speed)
			liquids.bit_lands(b.place, u)
		return
	if u.has("item") and u.item.id == b.home:
		var top: Surface = liquids.top_of(u.item)
		b.p = top.spot(b.place).limit_length(0.9)
		b.v = Vector2(b.speed.x, b.speed.z) / maxf(top.wide, 0.02) * 0.5
		b.sink = 0.55
		b.go = b.v
		liquids.bit_lands(b.place, u)
	elif b.home >= 0:
		b.size = 0.0                                             # it went somewhere else than was said: the Brew decides, not the picture
	else:
		b.place.y = float(u.y) + b.size * 0.35
		liquids.bit_lands(b.place, u)


## raw dough is heavier than soup and stays below, until it says it isn't any more
static func _sinks(o: Item) -> bool:
	return o.has_method("sinks") and o.call("sinks")


# ---------------------------------------------------------------- real pieces

## a real piece swims in this vessel from now on. `falls`: it is still on its way there, from `at`
func adopt(o: Item, home: int, falls := false, at := Vector3.ZERO, speed := Vector3.ZERO) -> void:
	var b: Bit = things.get(o.id)
	if b == null:
		b = Bit.new()
		b.kind = -1
		b.thing = o
		b.seed_ = o.id * 1.7
		things[o.id] = b
		_measure(b, o)
		b.lean = o.global_basis.orthonormalized()
		b.place = o.global_transform * b.mid
		_settle(b, o)
	else:
		wake(b.home)
		_in[b.home].erase(b)
		_flying.erase(b)
	_move_in(b, home)
	var pot := liquids.kitchen.thing(home) as Item
	o.by_spoon = b.little or pot == null or Hollow.of(pot).brim.x < 0.1      # who reaches for a bowl means the bowl
	b.age = 0.0
	b.sink = 0.0
	b.falls = falls
	o.visible = true
	_shaded(o, true)
	if falls:
		b.place = at + Vector3(_rng.randfn(0, 0.006), 0.004, _rng.randfn(0, 0.006))
		b.speed = speed * _rng.randf_range(0.8, 1.15) + Vector3(_rng.randfn(0, 0.03), _rng.randf_range(0.0, 0.08), _rng.randfn(0, 0.03))
		b.tumble = Vector3(_rng.randf_range(-3, 3), 0.0, _rng.randf_range(-3, 3)) * smoothstep(0.045, 0.010, b.size) if not o.has_method("swims_as") else Vector3.ZERO
		_flying.append(b)
		_put(b)
	elif liquids.tops.has(home):
		_splash_in(b, liquids.tops[home], speed)


## how big it is
func _measure(b: Bit, o: Item) -> void:
	if o.has_method("swims_as"):                             # a whole chicken
		var as_: Dictionary = o.call("swims_as")
		b.mid = as_.mid
		b.flat = as_.flat
		b.size = as_.size
		b.long = as_.long
		b.ride = as_.ride
		b.down = 0.0
		b.little = false
		b.mass = float(as_.bulk) * 0.001
		b.wide = b.size
		b.arm = 0.0
		b.under = false
		_by_weight(b)
		return
	var box := o.skin.mesh.get_aabb()
	b.mid = (o as Food).heart() if o is Food and (o as Food).dice else box.get_center()      # chips are drawn elsewhere than their mesh says
	var half := box.size * 0.5
	if o.has_method("box"):                                  # a cut piece knows its own best box
		half = o.call("box")[0]
	b.flat = half[half.min_axis_index()]
	b.size = maxf((half.x + half.y + half.z - b.flat) * 0.5, 0.004)
	b.long = maxf(half.x, maxf(half.y, half.z))
	b.little = b.long < 0.057 and (b.long < 0.04 or b.flat < 0.02) and not o is BoiledEgg        # an onion, an egg or a big slice of meat can also be fished out by hand
	b.down = b.flat * 2.0 + 0.030
	b.mass = maxf(o.mass, 0.001)
	b.wide = b.size
	b.arm = 0.0
	var chips := o is Food and (o as Food).dice != null
	b.under = _sinks(o) if o.has_method("sinks") else not FLOATS.has(o.kind)
	if o is SoftEgg or not b.under and (chips or o.has_method("sinks")):
		b.under = false
		b.ride = o.call("rides")
	else:
		b.ride = b.flat * (2.0 * float(FLOATS.get(o.kind, 0.10)) - 1.0)
	if not chips:                                            # a carrot is no disc
		var i := half.max_axis_index()
		var across := half.x + half.y + half.z - half[i] - b.flat
		if half[i] > across * 1.5:
			b.wide = across
			b.arm = half[i] - across
			var turn: Basis = (o.call("box")[1] if o.has_method("box") else Basis()).orthonormalized()
			b.long_axis = turn[i]
	_by_weight(b)


## a big thing takes its time
static func _by_weight(b: Bit) -> void:
	b.hurry = clampf(7.0 - b.mass * 30.0, 2.0, 6.5)
	b.spring = clampf(1.3 / b.flat, 25.0, 110.0)


## and how it will lie: its thin side up or down, whichever is nearer. An end piece turns its cut side up, there it looks best
func _settle(b: Bit, o: Item) -> void:
	if o.has_method("swims_as"):
		b.stand = o.call("swims_as").stand
		return
	var turn: Basis = (o.call("box")[1] if o.has_method("box") else Basis()).orthonormalized()
	var half: Vector3 = o.call("box")[0] if o.has_method("box") else o.skin.mesh.get_aabb().size * 0.5
	var axis := turn[half.min_axis_index()]
	var up := 0
	if o is Food and (o as Food).lump and not (o as Food).dice:
		var l: Lump = (o as Food).lump
		var cut := Vector2.ZERO                                  # how much of it is a cut face, above and below
		for i in range(0, l.t.size(), 3):
			var a := l.t[i]
			if l.uv[a].x < -0.5:
				var way_ := l.n[a].dot(axis)
				if absf(way_) > 0.9:
					cut[0 if way_ > 0.0 else 1] += (l.p[l.t[i + 1]] - l.p[a]).cross(l.p[l.t[i + 2]] - l.p[a]).length() * 0.5
		if (cut.x > 0.0) != (cut.y > 0.0):                         # a mushroom's cap has only its stalk and its rim there: that one keeps its round side up
			var broad := maxf(cut.x, cut.y) > 1.8 * half.x * half.y * half.z / half[half.min_axis_index()]
			up = 1 if (cut.x > 0.0) == broad else -1
	var way := b.lean * axis
	way *= signf(way.y) if up == 0 and way.y != 0.0 else -1.0 if up < 0 else 1.0
	b.stand = b.lean
	if way.y < -0.999:
		b.stand = Basis(Vector3.RIGHT, PI) * b.lean
	elif way.y < 0.9999:
		b.stand = Basis(Quaternion(way, Vector3.UP)) * b.lean
	var most := minf(0.10 + 0.25 * smoothstep(0.4, 0.9, b.flat / b.size), (b.flat * 0.30 + 0.0008) / b.long)      # a slice lies flat, or half of it would be under water; a cube any way it likes
	b.stand = (Basis.from_euler(Vector3(_rng.randf_range(-most, most), 0, _rng.randf_range(-most, most))) * b.stand).orthonormalized()


## it has just lost a half: the rest of it swims on
func refit(o: Item) -> void:
	var b: Bit = things.get(o.id)
	if b == null:
		return
	_measure(b, o)
	_settle(b, o)
	b.age = minf(b.age, 2.0)
	wake(b.home)
	var pot := liquids.kitchen.thing(b.home) as Item
	o.by_spoon = b.little or pot == null or Hollow.of(pot).brim.x < 0.1


## it is in: from here it goes on as it came
func _splash_in(b: Bit, top: Surface, speed: Vector3) -> void:
	b.p = top.spot(b.place).limit_length(maxf(0.98 - b.long / maxf(top.wide, 0.01), 0.02))
	b.v = Vector2(speed.x, speed.z) / maxf(top.wide, 0.02) * 0.5
	b.go = b.v
	b.level = 0.0
	var v := liquids.kitchen.thing(b.home) as Item
	if v == null:                                            # packed away in this very moment
		return
	b.y = maxf(b.place.y - v.global_position.y, 0.0)
	if top.visible:
		b.y = minf(b.y, top.high - v.global_position.y + b.flat)
	b.vy = clampf(speed.y * 0.6, -1.1, 0.2)
	b.tip = Vector2.ZERO


## no longer: it is a loose thing again, or gone
func let_go(id: int) -> void:
	var b: Bit = things.get(id)
	if b == null:
		return
	things.erase(id)
	var o: Variant = b.thing
	if is_instance_valid(o):
		_shaded(o, false)
	wake(b.home)
	_in[b.home].erase(b)
	_flying.erase(b)
	b.close.clear()


## the coals under a pot don't shine through it
func _shaded(o: Item, yes: bool) -> void:
	for n: Node in o.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if yes and g.layers == 1:
			g.layers = Item.IN_A_POT | 4
		elif not yes and g.layers == Item.IN_A_POT | 4:
			g.layers = 1


## this vessel is gone
func leave(home: int) -> void:
	for b: Bit in _in.get(home, []).duplicate():
		if b.thing:
			let_go(b.thing.id)
		else:
			_gone(b)
	_in.erase(home)
	_were.erase(home)
	_beats.erase(home)


func any_in(home: int) -> bool:
	return _in.has(home) and not _in[home].is_empty()


func of_things(home: int) -> Array[int]:
	var out: Array[int] = []
	for b: Bit in _in.get(home, []):
		if b.thing:
			out.append(b.thing.id)
	return out


## how much room the real pieces in this vessel take, millilitres
func bulk(home: int) -> float:
	var s := 0.0
	for b: Bit in _in.get(home, []):
		if b.thing:
			s += _bulk(b)
	return s


func _bulk(b: Bit) -> float:
	return 5.2e6 * b.size * b.size * b.flat


## The piece a hand gets hold of when it reaches into the soup along this line, `far` beside it still counts: they drift about.
## Whoever points at the wall of the pot from outside, or at its rim, means the pot
func at_hand(vessel: Item, a: Vector3, n: Vector3, wall: float, far: float) -> Item:
	var top: Surface = liquids.tops.get(vessel.id)
	if top == null or not top.visible or n.y > -0.05:
		return null
	var way := (top.high - a.y) / n.y
	var p := a + n * way
	var spot := top.spot(p)
	if way > wall + 0.012 or spot.length() > (1.1 if spot.dot(Vector2(n.x, n.z)) > 0.0 else 0.96):      # on this side that would be in front of the pot: who points at its outside means the pot
		return null
	var best: Item = null
	for b: Bit in _in.get(vessel.id, []):
		if b.thing and not b.falls and b.thing.visible and not b.thing.by_spoon:
			var to := b.place - p                                 # the look goes on down into the soup, to what lies on the bottom
			var d := (to - n * maxf(to.dot(n), 0.0)).length() - b.size
			if d < far:
				far = d
				best = b.thing
	return best


## the real pieces a ladle of this width takes along that comes up here
func things_near(vessel: Item, at: Vector3, n: int, room: float, space := INF) -> Array[int]:
	var out: Array[int] = []
	if not liquids.tops.has(vessel.id):
		return out
	var top: Surface = liquids.tops[vessel.id]
	var p := top.spot(at)
	var close: Array = _in.get(vessel.id, []).filter(func(b: Bit) -> bool: return b.thing != null and not b.falls)
	close.sort_custom(func(a: Bit, b: Bit) -> bool: return a.p.distance_squared_to(p) < b.p.distance_squared_to(p))
	var left := room * room
	for b: Bit in close:
		if out.size() >= n or (b.p.distance_to(p) * top.wide > room * 2.2 and b.size < room):
			break
		var takes := b.size * b.size * 0.8
		if b.size < room * 1.05 and takes < left and _bulk(b) < space:
			left -= takes
			space -= _bulk(b)
			out.append(b.thing.id)
	return out


func _put(b: Bit) -> void:
	var turn := Basis(Vector3.UP, b.yaw) * b.lean
	if b.tip.length_squared() > 1e-6:
		turn = Basis(Quaternion(Vector3.UP, Vector3(b.tip.x, 1.0, b.tip.y).normalized())) * turn
	b.thing.global_transform = Transform3D(turn, b.place - turn * b.mid)


## one that flies or lies about
func _draw(b: Bit) -> void:
	if b.thing:
		if b.falls:
			_put(b)
		return
	if b.row < 0:
		return
	var c := Color(0.5, 0.3, 0.1)
	if b.home >= 0 and liquids.brews[b.home].amount() > 0.5:
		var top: Surface = liquids.tops.get(b.home)
		c = top.flow.shown if top and top.flow else liquids.brews[b.home].colour()
	if not _reach[b.kind].has_point(b.place):
		_reaches(b)
	_mm[b.kind].set_instance_transform(b.row, Transform3D((Basis(Vector3.UP, b.yaw) * b.lean).scaled(Vector3.ONE * b.size), b.place))
	_mm[b.kind].set_instance_color(b.row, c)
	_mm[b.kind].set_instance_custom_data(b.row, Color(-1, clampf((1.0 - b.place.y) * 2.5, 0.0, 1.0), 0, 0))      # down there no coals shine on it


## the renderer has to know where they are, or it leaves all of them out where the cart is out of view
func _reaches(b: Bit) -> void:
	var all_ := _reach[b.kind]
	all_ = all_.expand(b.place).grow(0.3) if all_.has_volume() else AABB(b.place, Vector3.ZERO).grow(0.3)
	_reach[b.kind] = all_
	_drawn[b.kind].custom_aabb = all_.grow(0.1)
