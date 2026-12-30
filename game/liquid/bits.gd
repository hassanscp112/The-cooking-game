class_name Bits
extends Node3D
## The pieces in the soup: carrot, potato, meat and green. How many are in which vessel stands in its Brew ("#carrot" and so on)
## and is the same for all players. Where each one swims is only looks, and everybody works that out alone: they ride on the
## Flow, push each other aside, come up with the ladle, tumble down with the stream and go under in the bowl.
## What the cooks cut themselves swims along in the same way: a Bit that moves a real thing instead of a picture (`things`).

const KINDS := ["#carrot", "#potato", "#meat", "#green"]
const SIZE := [0.0172, 0.0156, 0.0176, 0.0160]
const RIDE := [0.10, -0.12, -0.10, 0.10]                  # how far its middle is above the soup, in its own size
const MANY := 90                 # of one kind, everywhere together
const NONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
const COVER := 0.48              # this much of the top may be pieces; the rest of them are further down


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
	var level := 0.0             # the soup's height where it is
	var lift := 0.0              # how much of that is waves
	var row := -1                # its place in the picture of its kind, -1: no room there
	var close: Array[Bit] = []   # those next to it, looked up now and then
	var ride := 0.0              # how far its middle is above the soup, metres
	var flat := 0.0              # and above the bottom, where it lies
	var down := 0.03             # how far it goes when it sinks
	var thing: Item              # a real piece of food, or null
	var mid := Vector3.ZERO      # the middle of that, in its own space
	var stand := Basis()         # how it wants to lie: on its flat side
	var long := 0.012            # half its longest side
	var little := false          # only a ladle gets it out
	var under := false           # no room at the top, it waits further down
	var dive := 0.0              # it fell in: how far it is from where it will float, metres
	var dive_v := 0.0
	var heap := 0.0              # it lies on another one: so much higher, metres
	var heaps := 0.0             # and how high it should
	var blocked := false         # it wants to come up, but something swims right over it


var liquids: Node3D
var all: Array[Bit] = []
var things := {}                 # number of a real piece -> its Bit
var _in := {}                    # home -> those who are there
var _flying: Array[Bit] = []
var _lying: Array[Bit] = []      # on the table or the ground
var _rows: Array = [[], [], [], []]      # who stands where in the picture. Only those who moved are written anew
var _mm: Array[MultiMesh] = []
var _beats := {}                 # vessel id -> how often it had its turn. One count for all would miss every sixth turn for good, with two pots on
var _rng := RandomNumberGenerator.new()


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
	n.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 5, 12))
	add_child(n)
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
	_flying.clear()
	_lying.clear()
	_rows = [[], [], [], []]
	for m in _mm:
		m.visible_instance_count = 0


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


func _gone(b: Bit) -> void:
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
				one.tumble = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-4, 4), _rng.randf_range(-9, 9))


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


func swim(v: Item, brew: Brew, dt: float, wild: bool) -> void:
	if brew.bits.is_empty() and not _in.has(v.id):
		return
	var mine: Array = _in.get(v.id, [])
	for b: Bit in mine:
		if not b.falls:
			b.age += dt
	_agree(v, brew)
	mine = _in.get(v.id, [])
	_beats[v.id] = int(_beats.get(v.id, 0)) + 1
	_swim(v, mine, dt, wild)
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
			taken += b.size * b.size * (1.0 - b.sink)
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


func _swim(v: Item, mine: Array, dt: float, wild: bool) -> void:
	if not liquids.tops.has(v.id):
		return
	var top: Surface = liquids.tops[v.id]
	var f := top.flow
	var wide := maxf(top.wide, 0.01)
	var h := Hollow.of(v)
	var n := mine.size()
	var every := maxi(1, roundi((0.1 if wild else 0.2) / maxf(dt, 0.004)))       # each one looks where to go so often
	var soft := 0.45 if f else 0.0
	var calm := 0.05 if wide > 0.1 else 0.35
	var t := Time.get_ticks_msec() * 0.001
	var way := 1.0 - exp(-dt * 7.0)
	var slow := 1.0 - exp(-dt * 2.0)
	var up := minf(1.0, dt * 12.0)
	var turning := -(f.turn if f else 0.0) * 0.8
	var round_ := Vector2.from_angle(-f.turn * 0.85 * dt) if f else Vector2.RIGHT      # what they want and how they go turns with the pot, or all of them end up at the wall
	var middle := top.global_position
	var foot := v.global_position.y
	var high_ := top.high - foot
	var shallow := top.high - foot - h.bottom < 0.06 or wide < 0.1
	var wet := top.visible
	var seen: bool = wet or liquids.brews[v.id].amount() <= 0.5        # not in a ladle that is under the soup
	var high := top.high
	var warm := top.warmth
	var bobs := 0.0012 * (0.4 + top.alive * 2.2)
	var c: Color = f.shown if f else liquids.brews[v.id].colour()
	var laid := PackedVector4Array()
	var beat: int = _beats[v.id]
	if beat % 6 == 0 and not things.is_empty():
		_take_turns(mine, wide, dt * 6.0)
	for i in n:
		var b: Bit = mine[i]
		if b.falls:
			continue
		var size := b.size
		if (i + beat) % every == 0:
			_look(b, mine, f, wide, calm, soft, (i + beat) / every % 5 == 0 or b.close.is_empty())
		var g := b.go
		var u := b.v
		g = Vector2(g.x * round_.x - g.y * round_.y, g.x * round_.y + g.y * round_.x)
		b.go = g
		u = Vector2(u.x * round_.x - u.y * round_.y, u.x * round_.y + u.y * round_.x).lerp(g, way)
		b.v = u
		var p := b.p
		var far := sqrt(maxf(p.length_squared() + 2.0 * p.dot(u) * dt, 0.0))       # a straight step along a circle would lead outwards
		p += u * dt
		p *= far / maxf(p.length(), 0.001)
		var wall := 0.98 - size / wide
		if b.thing:                                              # all of it stays inside, at the depth it is at
			wall = (minf(wide, h.at(high_ + b.ride + minf(b.dive, 0.0) - b.flat - b.sink * b.down)) - b.long - 0.002) / wide
		wall = maxf(wall, 0.02)
		var out := p.length()
		if out > wall:
			p *= wall / out
			out = wall
		b.p = p
		b.spin = lerpf(b.spin, turning, slow)
		b.yaw += b.spin * dt
		if b.leaving or b.under:
			b.sink = minf(b.sink + dt * 1.6, 1.0)
		elif b.sink > 0.0 and not (b.blocked and b.sink > 0.9):
			b.sink = maxf(b.sink - dt * 0.9, 0.0)
		b.level = lerpf(b.level, b.lift, up)
		b.heap = lerpf(b.heap, b.heaps, up * 0.5)
		var bob := sin(t * 1.9 + b.seed_) * bobs
		var y := high + b.level + b.ride + b.heap + bob - b.sink * b.down
		if b.thing:
			b.dive_v += (-b.dive * 110.0 - b.dive_v * 7.0) * dt
			b.dive += b.dive_v * dt
			y += b.dive
			if b.age < 4.0:
				b.lean = b.lean.slerp(b.stand, slow).orthonormalized()
		if not wet:
			y = foot + h.bottom
		if shallow or b.thing:                                   # little soup: it lies on the bottom, and its edge is not in the wall
			y = maxf(y, foot + h.floor_at(minf(out * wide + (b.long if b.thing else size * 0.8), h.brim.x)) + b.flat)
		var at := Vector3(middle.x + p.x * wide, y, middle.z + p.y * wide)
		b.place = at
		# its picture
		if b.row >= 0 or b.thing:
			var level := high + b.level - y
			if b.thing:
				if b.thing.visible != (seen and b.sink < 0.98):
					b.thing.visible = not b.thing.visible
				if b.thing.visible:
					_put(b)
			else:
				var mm := _mm[b.kind]
				if shallow:                                          # it can't go down, so it gets less
					size *= 1.0 - b.sink
				mm.set_instance_transform(b.row, Transform3D((Basis(Vector3.UP, b.yaw) * b.lean).scaled(Vector3(size, size, size)), at) if seen else NONE)
				mm.set_instance_color(b.row, c)
				mm.set_instance_custom_data(b.row, Color(level, 0, warm, 0))
			if wet and level > -size and level < size * 1.2:
				laid.append(Vector4(p.x, p.y, size * (1.0 - b.sink) / wide, (b.level + bob) / wide))      # the soup goes up and down with it, or it would wash over a slice
	top.lay(laid)


## where it wants to go: along with the soup, and out of the others' way
func _look(b: Bit, mine: Array, f: Flow, wide: float, calm: float, soft: float, search: bool) -> void:
	var p := b.p
	b.lift = liquids.tops[b.home].high_at(p, f) * wide if f else 0.0
	var in_ := calm + minf(absf(f.turn), 5.0) * 0.025 if f else 0.6             # the soup gathers them in its middle
	in_ *= lerpf(1.0, 1.6 * smoothstep(0.35, 0.95, p.length()), smoothstep(0.30, 0.50, wide))      # in a big pot only from the wall, or a hundred pieces make one small heap
	var go := (f.at(p, true, 0.35) if f else Vector2.ZERO) - p * in_
	var home := b.home
	if search:
		var reach := (b.size + 0.021) * 0.92 / wide * 2.3
		reach *= reach
		b.close.clear()
		for o: Bit in mine:
			if o != b and p.distance_squared_to(o.p) < reach:
				b.close.append(o)
	b.heaps = 0.0
	b.blocked = false
	for o in b.close:
		if o.falls or o.sink > 0.6 or o.home != home:
			continue
		var d := p - o.p
		var far := (b.size + o.size) * 0.92 / wide
		var l := d.length_squared()
		if l < far * far * 0.80 and o.thing:                     # not through each other: the smaller one lies on the bigger one
			b.blocked = b.blocked or l < far * far * 0.5
			if b.long < o.long or b.long == o.long and b.seed_ < o.seed_:
				b.heaps = maxf(b.heaps, minf(o.ride + o.heap + o.flat + b.flat - b.ride, 0.035) * smoothstep(0.80, 0.62, l / (far * far)) * smoothstep(0.018, 0.012, b.flat))      # only slices: a whole onion is no boat's cargo, it pushes the other aside
		if l < far * far * 3.2:
			l = sqrt(l)
			d = d / l if l > 0.001 else Vector2.from_angle(b.seed_)
			go += d * (far * 1.79 - l) * soft                    # loosely from afar, so that they spread
			if l < far:
				go += d * (far - l) * 9.0
				b.spin += (d.x * (o.v.y - b.v.y) - d.y * (o.v.x - b.v.x)) * 0.5
	b.go = go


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


## Real pieces take room too. When the top is full some go under, and every now and then one comes up for another
func _take_turns(mine: Array, wide: float, dt: float) -> void:
	var up: Array[Bit] = []
	var low: Array[Bit] = []
	var full := 0.0
	for b: Bit in mine:
		if b.thing and not b.falls:
			if b.under:
				low.append(b)
			else:
				up.append(b)
				full += b.size * b.size
	if up.is_empty() and low.is_empty():
		return
	var room := 0.60 * wide * wide
	_turn += dt
	if full > room and up.size() > 1:
		var b: Bit = up[_rng.randi() % up.size()]
		if b.age > 0.5 and not b.thing.has_method("swims_as"):
			b.under = true
		return
	low = low.filter(func(b: Bit) -> bool: return not _sinks(b.thing))
	if low and (full + low[0].size * low[0].size < room or up.is_empty()):
		low[0].under = false
	elif low and _turn > 1.6:
		_turn = 0.0
		var one: Bit = up[_rng.randi() % up.size()]
		one.under = not one.thing.has_method("swims_as")


var _turn := 0.0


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
		_in[b.home].erase(b)
		_flying.erase(b)
	_move_in(b, home)
	var pot := liquids.kitchen.thing(home) as Item
	o.by_spoon = b.little or pot == null or Hollow.of(pot).brim.x < 0.1      # who reaches for a bowl means the bowl
	b.age = 0.0
	b.under = _sinks(o)
	b.sink = 0.0
	b.falls = falls
	o.visible = true
	if falls:
		b.place = at + Vector3(_rng.randfn(0, 0.006), 0.004, _rng.randfn(0, 0.006))
		b.speed = speed * _rng.randf_range(0.8, 1.15) + Vector3(_rng.randfn(0, 0.03), _rng.randf_range(0.0, 0.08), _rng.randfn(0, 0.03))
		b.tumble = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-3, 3), _rng.randf_range(-6, 6)) if not o.has_method("swims_as") else Vector3.ZERO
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
		return
	var box := o.skin.mesh.get_aabb()
	b.mid = (o as Food).heart() if o is Food and (o as Food).dice else box.get_center()      # chips are drawn elsewhere than their mesh says
	var half := box.size * 0.5
	if o.has_method("box"):                                  # a cut piece knows its own best box
		half = o.call("box")[0]
	b.flat = half[half.min_axis_index()]
	b.size = maxf((half.x + half.y + half.z - b.flat) * 0.5, 0.004)
	b.long = maxf(half.x, maxf(half.y, half.z))
	b.little = b.long < 0.057 and (b.long < 0.04 or b.flat < 0.02)        # an onion or a big slice of meat can also be fished out by hand
	b.ride = o.call("rides") if o.has_method("rides") else -b.flat * 0.65
	b.down = b.flat * 2.0 + 0.030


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
	var pot := liquids.kitchen.thing(b.home) as Item
	o.by_spoon = b.little or pot == null or Hollow.of(pot).brim.x < 0.1


## it is in: from here it goes on as it came
func _splash_in(b: Bit, top: Surface, speed: Vector3) -> void:
	b.p = top.spot(b.place).limit_length(maxf(0.98 - b.long / maxf(top.wide, 0.01), 0.02))
	b.v = Vector2(speed.x, speed.z) / maxf(top.wide, 0.02) * 0.5
	b.go = b.v
	b.level = 0.0
	b.dive = clampf(b.place.y - (top.high + b.ride), -0.03, 0.02)
	b.dive_v = clampf(speed.y * 0.55, -0.9, 0.2)


## no longer: it is a loose thing again, or gone
func let_go(id: int) -> void:
	var b: Bit = things.get(id)
	if b == null:
		return
	things.erase(id)
	_in[b.home].erase(b)
	_flying.erase(b)
	b.close.clear()


## this vessel is gone
func leave(home: int) -> void:
	for b: Bit in _in.get(home, []).duplicate():
		if b.thing:
			let_go(b.thing.id)
		else:
			_gone(b)
	_in.erase(home)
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
	if way > wall + 0.012 or top.spot(p).length() > 1.1:
		return null
	var best: Item = null
	for b: Bit in _in.get(vessel.id, []):
		if b.thing and not b.falls and not b.under and not b.thing.by_spoon:
			var d := Vector2(b.place.x - p.x, b.place.z - p.z).length() - b.size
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
	_mm[b.kind].set_instance_transform(b.row, Transform3D((Basis(Vector3.UP, b.yaw) * b.lean).scaled(Vector3.ONE * b.size), b.place))
	_mm[b.kind].set_instance_color(b.row, c)
	_mm[b.kind].set_instance_custom_data(b.row, Color(-1, clampf((1.0 - b.place.y) * 2.5, 0.0, 1.0), 0, 0))      # down there no coals shine on it
