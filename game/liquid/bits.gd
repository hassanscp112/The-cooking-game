class_name Bits
extends Node3D
## The pieces in the soup: carrot, potato, meat and green. How many are in which vessel stands in its Brew ("#carrot" and so on)
## and is the same for all players. Where each one swims is only looks, and everybody works that out alone: they ride on the
## Flow, push each other aside, come up with the ladle, tumble down with the stream and go under in the bowl.

const KINDS := ["#carrot", "#potato", "#meat", "#green"]
const SIZE := [0.0172, 0.0156, 0.0176, 0.0160]
const RIDE := [0.10, -0.12, -0.10, 0.10]                  # how far its middle is above the soup, in its own size
const MANY := 90                 # of one kind, everywhere together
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


var liquids: Node3D
var all: Array[Bit] = []
var _shown := {}                 # vessel -> its bits, made anew every frame
var _mm: Array[MultiMesh] = []
var _shade := MultiMesh.new()
var _beat := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://liquid/bit.gdshader")
	skin.set_shader_parameter("skin", preload("res://liquid/art/bits.png"))
	for m: ArrayMesh in [_coin(), _lump(0.62, 0.10, 1, Vector3(1.0, 0.78, 0.86)), _lump(0.55, 0.12, 2, Vector3(1.05, 0.74, 0.86)), _leaf()]:
		var mm := _many(m, skin)
		mm.use_custom_data = true
		mm.instance_count = MANY
		mm.visible_instance_count = 0
		_mm.append(mm)
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://liquid/shade.gdshader")
	dark.render_priority = 101
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	_shade = _many(q, dark)
	_shade.instance_count = MANY * 2
	_shade.visible_instance_count = 0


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
	all.clear()


func _new(kind: int, home: int) -> Bit:
	var b := Bit.new()
	b.kind = kind
	b.home = home
	b.size = SIZE[kind] * _rng.randf_range(0.80, 1.18)
	b.seed_ = _rng.randf() * TAU
	b.yaw = _rng.randf() * TAU
	var most := 0.75 if kind == 0 else (0.35 if kind == 3 else 1.4)
	b.lean = Basis.from_euler(Vector3(_rng.randf_range(-most, most), 0, _rng.randf_range(-most, most)))
	all.append(b)
	return b


## which kinds a ladle takes along that comes up here: those next to it
func near(vessel: Item, at: Vector3, n: int, brew: Brew) -> Dictionary:
	var out := {}
	var top: Surface = liquids.tops[vessel.id]
	var p := top.spot(at)
	var close := all.filter(func(b: Bit) -> bool: return b.home == vessel.id and not b.falls)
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
			for b in all:
				if b.home == from.id and b.kind == kind and not b.falls:
					if one == null or _where(b, from).distance_squared_to(at) < _where(one, from).distance_squared_to(at):
						one = b
			if to == -2:
				if one:
					all.erase(one)
				continue
			if one == null:
				one = _new(kind, from.id)
				one.place = at
			else:
				one.place = _where(one, from)
			one.home = to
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
				one.speed = (speed if speed != Vector3.INF else Vector3.ZERO) * _rng.randf_range(0.8, 1.15) + Vector3(_rng.randfn(0, 0.03), _rng.randf_range(0.0, 0.08), _rng.randfn(0, 0.03))
				var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
				var front := (eye.global_position - at).normalized() * 0.013 if eye else Vector3.ZERO      # on your side of the stream, to be seen
				one.place = at + front + Vector3(_rng.randfn(0, 0.004), 0.004, _rng.randfn(0, 0.004))
				one.tumble = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-4, 4), _rng.randf_range(-9, 9))


func _where(b: Bit, v: Item) -> Vector3:
	if not liquids.tops.has(v.id):
		return v.global_position
	var top: Surface = liquids.tops[v.id]
	return top.global_position + Vector3(b.p.x, 0, b.p.y) * top.wide


func frame(dt: float) -> void:
	_beat += 1
	_shown.clear()
	for b in all:
		b.age += dt
		if not _shown.has(b.home):
			_shown[b.home] = []
		_shown[b.home].append(b)
	for v: Item in liquids._vessels:
		var brew: Brew = liquids.brews[v.id]
		if brew.bits or _shown.has(v.id):
			_agree(v, brew)
	var gone := false
	for id: int in _shown:
		if id >= 0:
			_swim(liquids.kitchen.thing(id), _shown[id], dt)
	for b in all:
		if b.falls:
			_fall(b, dt)
		elif b.home == -1 and b.age > 14.0:
			b.size -= dt * 0.01
		gone = gone or b.size < 0.002 or (b.leaving and b.sink >= 1.0)
	if gone:
		all = all.filter(func(b: Bit) -> bool: return b.size >= 0.002 and not (b.leaving and b.sink >= 1.0))
	_draw_them()


## as many to be seen as there are, if there is room for them; others wait further down
func _agree(v: Item, brew: Brew) -> void:
	var mine: Array = _shown.get(v.id, [])
	var n := [0, 0, 0, 0]
	for b: Bit in mine:
		if not b.leaving:
			n[b.kind] += 1
	var total := brew.pieces()
	var room := 5
	if liquids.tops.has(v.id) and Hollow.of(v).brim.x > 0.06:
		var w: float = maxf((liquids.tops[v.id] as Surface).wide, 0.03)
		room = clampi(int(COVER * w * w / 0.00031), 3, 72)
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
			if not b.leaving and not b.falls and b.age > 0.9:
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


func _swim(v: Item, mine: Array, dt: float) -> void:
	if not liquids.tops.has(v.id):
		return
	var top: Surface = liquids.tops[v.id]
	var f := top.flow
	var wide := maxf(top.wide, 0.01)
	var h := Hollow.of(v)
	var n := mine.size()
	var every := 3 if n < 40 else 6
	var soft := 0.45 if f else 0.0
	var calm := 0.05 if wide > 0.1 else 0.35
	var t := Time.get_ticks_msec() * 0.001
	var way := 1.0 - exp(-dt * 7.0)
	var slow := 1.0 - exp(-dt * 2.0)
	var turning := -(f.turn if f else 0.0) * 0.8
	var middle := top.global_position
	var foot := v.global_position.y
	var shallow := top.high - foot - h.bottom < 0.06 or wide < 0.1
	for i in n:
		var b: Bit = mine[i]
		if b.falls:
			continue
		var edge := b.size / wide
		if (i + _beat) % every == 0:
			b.lift = top.high_at(b.p, f) * wide if f else 0.0
			b.go = f.at(b.p, true, 0.35) - b.p * (calm + minf(absf(f.turn), 5.0) * 0.11) if f else -b.p * 0.6
			for j in n:                                          # they make room for each other
				var o: Bit = mine[j]
				if j == i or o.falls or o.sink > 0.6:
					continue
				var d := b.p - o.p
				var far := (b.size + o.size) * 0.92 / wide
				var l := d.length_squared()
				if l < far * far * 3.2:
					l = sqrt(l)
					d = d / l if l > 0.001 else Vector2.from_angle(b.seed_)
					b.go += d * (far * 1.79 - l) * soft          # loosely from afar, so that they spread
					if l > far:
						continue
					b.go += d * (far - l) * 9.0
					b.spin += (d.x * (o.v.y - b.v.y) - d.y * (o.v.x - b.v.x)) * 0.5
		b.v = b.v.lerp(b.go, way)
		b.p += b.v * dt
		var wall := maxf(0.98 - edge, 0.02)
		if b.p.length() > wall:
			b.p = b.p.normalized() * wall
		b.spin = lerpf(b.spin, turning, slow)
		b.yaw += b.spin * dt
		b.sink = move_toward(b.sink, 1.0 if b.leaving else 0.0, dt * (1.6 if b.leaving else 0.9))
		var bob := sin(t * 1.9 + b.seed_) * 0.0012 * (0.4 + top.alive * 2.2)
		b.level = lerpf(b.level, b.lift, minf(1.0, dt * 12.0))
		var y := top.high + b.level + b.size * float(RIDE[b.kind]) + bob - b.sink * b.size * 2.6
		if not top.visible:
			y = foot + h.bottom
		if shallow and b.sink <= 0.0:                            # little soup: it lies on the bottom
			y = maxf(y, foot + h.floor_at(b.p.length() * wide) + b.size * (0.45 if b.kind != 3 else 0.1))
		b.place = Vector3(middle.x + b.p.x * wide, y, middle.z + b.p.y * wide)


func _fall(b: Bit, dt: float) -> void:
	b.speed.y -= 9.8 * dt
	b.place += b.speed * dt
	b.lean = (Basis.from_euler(b.tumble * dt) * b.lean).orthonormalized()
	var u: Dictionary = liquids.under(b.place, null)
	if b.place.y > float(u.y) + b.size * 0.3 or b.speed.y > 0.0:
		return
	b.falls = false
	b.age = 0.0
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


func _draw_them() -> void:
	var n := [0, 0, 0, 0]
	var dark := 0
	for b in all:
		if n[b.kind] >= MANY:
			continue
		var c := Color(0.5, 0.3, 0.1)
		var level := -1.0
		if b.home >= 0 and liquids.brews[b.home].amount() > 0.5:
			var top: Surface = liquids.tops.get(b.home)
			if top == null:
				continue
			c = top.flow.shown if top.flow else liquids.brews[b.home].colour()
			if not top.visible and not b.falls:                    # a ladle under the soup
				continue
			if not b.falls:
				level = top.high + b.level - b.place.y
				if dark < _shade.instance_count and level > -b.size and level < b.size * 1.2:
					var w := b.size * 1.40
					_shade.set_instance_transform(dark, Transform3D(Basis.from_scale(Vector3(w, 1, w)), b.place + Vector3.UP * (level + 0.0012)))
					_shade.set_instance_color(dark, Color(1, 1, 1, 0.65 * (1.0 - b.sink)))
					dark += 1
		var way := (Basis(Vector3.UP, b.yaw) * b.lean).scaled(Vector3.ONE * b.size)
		_mm[b.kind].set_instance_transform(n[b.kind], Transform3D(way, b.place))
		_mm[b.kind].set_instance_color(n[b.kind], c)
		_mm[b.kind].set_instance_custom_data(n[b.kind], Color(level, 0, 0, 0))
		n[b.kind] += 1
	for k in 4:
		_mm[k].visible_instance_count = n[k]
	_shade.visible_instance_count = dark
