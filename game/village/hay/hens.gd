extends MultiMeshInstance3D
## Seven hens round the hay barn. What each one does is worked out from the clock alone, so all players see the same: they scratch and peck, one lays an egg, one naps on
## whoever sleeps in the hay, one likes the top of the cart, and at night all sit on their ladder. Only what feet do to them is added on top: they run from quick feet, and come
## to look when somebody stands still. In the barn's own frame. No face, no eye, no beak: a mop of feathers hangs over all that, see tools/art/village/hay_life.py.

## feathers; a: 0 plain, 1 barred, 2 laced, and after the point how pale the mop is
const COATS: Array[Color] = [Color(0.27, 0.165, 0.10, 0.45), Color(0.34, 0.32, 0.285, 1.35), Color(0.10, 0.10, 0.098, 0.70), Color(0.41, 0.31, 0.185, 0.10), Color(0.36, 0.255, 0.15, 2.15), Color(0.20, 0.115, 0.08, 2.55), Color(0.42, 0.375, 0.29, 2.30)]
const BIG: Array[float] = [1.0, 1.04, 0.94, 1.08, 0.98, 0.90, 1.02]
const SLOT := 6.5                                            # seconds between two places
const WALK := 0.62                                           # metres a second
## where they look for food, one after the other: x, z, how far round it they spread
const TOUR: Array[Vector3] = [Vector3(4.3, 4.3, 0.8), Vector3(3.6, 6.0, 1.5), Vector3(5.6, 6.9, 1.2), Vector3(7.7, 3.4, 0.8), Vector3(5.2, 5.4, 1.1), Vector3(3.05, 1.75, 0.7), Vector3(1.7, 3.3, 0.6), Vector3(-1.2, 6.0, 1.3), Vector3(1.8, 6.4, 1.2)]
const WATER := Vector2(3.05, 1.75)
const GRAIN := Vector2(4.33, 3.55)
## what they walk round: x, z, radius
const ROUND: Array[Vector3] = [Vector3(2.1, 3.75, 0.42), Vector3(6.0, 3.75, 0.42), Vector3(-2.1, 3.75, 0.42), Vector3(3.05, 1.75, 0.36), Vector3(4.45, 3.15, 0.40), Vector3(4.98, 3.28, 0.36), Vector3(3.10, 3.32, 0.38), Vector3(2.62, 2.55, 0.32), Vector3(5.35, 1.5, 0.80), Vector3(4.55, -0.42, 0.34), Vector3(0.4, 2.3, 0.3), Vector3(-0.4, 2.3, 0.3)]
## seats: the way up to it place by place, the last one is the seat, and which way one looks there
const NEST := [[Vector3(4.55, 0, 0.62), Vector3(5.30, 0.49, 0.61), Vector3(5.52, 0.36, 0.61)], -PI / 2]
const BELLY := [[Vector3(2.70, 0, -0.10), Vector3(2.75, 0.45, -1.35), Vector3(3.76, 0.78, -1.62)], 1.75]
const LOAD := [[Vector3(2.75, 0, -0.3), Vector3(2.65, 1.30, -2.9), Vector3(1.05, 3.05, -1.75), Vector3(0.10, 3.33, -0.90)], 0.5]
const FEAR := 1.25                                           # metres
var clock := 0.0                                             # seconds since midnight, hay.gd counts them
var stirs := {}                                              # what the sleeper does to the one who sits there: height
var _all := []                                               # of each: what it does today, [second, seat or nothing], and where it is just now
var _low := 0.0                                              # how high the barn's floor lies in the world
var _home: Transform3D
var _day := -1
var _still := {}                                             # number of a person -> [where, how long it has stood there]
var _next_word := 3.0
var _shades := MultiMeshInstance3D.new()                     # the soft dark spot under each


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true


func set_up(mesh: Mesh, paint: Material) -> void:
	name = "Hens"
	multimesh.mesh = mesh
	multimesh.instance_count = COATS.size()
	material_override = paint
	layers = 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9, -1, -5), Vector3(20, 5, 16))
	visibility_range_end = 26.0 if Village.weak else 45.0
	for i in COATS.size():
		multimesh.set_instance_color(i, COATS[i])
		var bar: Array = [[-0.55, 0.0, 0.52], [-0.32, 0.36], [-0.5, 0.15]][0 if i < 3 else 1 if i < 5 else 2]
		var z: float = 1.5 + bar[i if i < 3 else i - 3 if i < 5 else i - 5]
		var bars := [Vector3(4.94, 0.70, z), Vector3(5.28, 1.14, z), Vector3(5.62, 1.57, z)]
		var night := [[Vector3(4.10, 0, z)] + bars.slice(0, 3 if i < 3 else 2 if i < 5 else 1), -PI / 2]
		var up := 5.65 + 0.09 * (6 - i)                          # whoever sleeps lowest is up first, whoever sleeps highest goes to bed first
		var bed := 19.0 + 0.13 * i
		var day := [[0.0, night], [_seconds(up), []]]
		for s: Array in {1: [[8.0, 10.4, NEST]], 4: [[10.7, 12.6, NEST]], 3: [[12.2, 15.6, BELLY]], 0: [[13.2, 14.6, LOAD], [16.9, 18.4, LOAD]]}.get(i, []):
			day += [[_seconds(s[0]), s[2]], [_seconds(s[1]), []]]
		day.append([_seconds(bed), night])
		_all.append({day = day, at = Vector3.INF, off = Vector2.ZERO, way = 0.0, step = 0.0, scare = 0.0, pose = Color(), bold = i in [0, 3, 5]})


func _ready() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = PlaneMesh.new()
	(m.mesh as PlaneMesh).size = Vector2(0.44, 0.52)
	m.instance_count = COATS.size()
	_shades.name = "Shades"
	_shades.multimesh = m
	var s := ShaderMaterial.new()
	s.shader = preload("res://cats/shade.gdshader")
	_shades.material_override = s
	_shades.layers = 2
	_shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.custom_aabb = custom_aabb
	_shades.visibility_range_end = 24.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # moved in _process, for the shades too
	add_child(_shades)
	_home = global_transform
	_low = _home.origin.y


## real seconds since midnight at this hour, for the hours of a day do not all last equally long
static func _seconds(h: float) -> float:
	var out := 0.0
	var all := Day.PARTS.values()
	var night: float = 24.0 - all[3][0] + all[0][0]
	for i in 4:
		var from: float = all[i][0]
		var to: float = all[i + 1][0] if i < 3 else 24.0
		out += clampf(h - from, 0.0, to - from) / (to - from if i < 3 else night) * all[i][1] * 60.0
	return out + minf(h, all[0][0]) / night * all[3][1] * 60.0


static func _luck(i: int, k: int, what: int) -> float:
	return (hash(Vector4i(i, k, what, Day.number)) % 10007) / 10007.0


## how high the ground is at a place in the barn's frame, hay and all
func _ground(p: Vector2) -> float:
	var w := _home * Vector3(p.x, 0, p.y)
	return VillageLand.high(Vector2(w.x, w.z)) - _low


## the k-th place where it looks for food: [where, what it does there, what it looks at or nothing]
func _spot(i: int, k: int) -> Array:
	var t: Vector3 = TOUR[posmod((k + i / 2 * 2) / 4 + (i % 3) * 3, TOUR.size())]
	var a := _luck(i, k, 1) * TAU
	var p := Vector2(t.x, t.y) + Vector2(cos(a), sin(a)) * sqrt(_luck(i, k, 2)) * t.z
	var luck := _luck(i, k, 3)
	if Vector2(t.x, t.y) == WATER and luck < 0.6:
		return [WATER + Vector2(cos(a), sin(a)) * 0.46, "drinks", WATER]
	return [_free(p), "scratches" if luck < 0.30 else "looks" if luck > 0.88 else "pecks", null]


func _free(p: Vector2) -> Vector2:
	for r in ROUND:
		var off := p - Vector2(r.x, r.y)
		if off.length_squared() < r.z * r.z:
			p = Vector2(r.x, r.y) + (off.normalized() if off != Vector2.ZERO else Vector2.RIGHT) * r.z
	if p.x > 4.9 and p.x < 6.45 and p.y < 1.05:                 # the nests and the boards behind them
		p.y = 1.05
	return p


## where it is u seconds into a stretch of its day: [place, how far its wings are open, what it does, how long already, what it looks at]
func _does(i: int, t: float) -> Array:
	var day: Array = _all[i].day
	var n := day.size() - 1
	while n > 0 and day[n][0] > t:
		n -= 1
	var u: float = t - day[n][0]
	var seat: Array = day[n][1]
	if seat:
		var from := Vector3.INF
		if n > 0:
			var last: float = day[n][0] - day[n - 1][0]
			from = _forage(i, day, n - 1, last)[0]
		var way: Array = seat[0].duplicate()
		if n > 0:
			way.push_front(from)
			var w := _along(way, u)
			if not w.is_empty():
				return [w[0], w[1], "goes", u, null]
		return [way[-1], 0.0, "sleeps" if n == 0 or n == day.size() - 1 else "sits", u, seat[1]]
	return _forage(i, day, n, u)


func _forage(i: int, day: Array, n: int, u: float) -> Array:
	var down: Array = day[n - 1][1][0].duplicate()
	down.reverse()
	var out := 0.0
	for k in down.size() - 1:
		out += _long(down[k], down[k + 1])
	if u < out:
		var w := _along(down, u)
		return [w[0], w[1], "goes", u, null]
	u -= out
	var k := int(u / SLOT)
	var s := _spot(i, k + n * 1000)
	var a: Vector2 = Vector2(down[-1].x, down[-1].z) if k == 0 else _spot(i, k - 1 + n * 1000)[0]
	var b: Vector2 = s[0]
	var took := minf(a.distance_to(b) / WALK, SLOT * 0.62)
	var now := u - k * SLOT
	if now < took:
		var f := now / took
		var p := _free(a.lerp(b, f))
		return [Vector3(p.x, _ground(p), p.y), 0.0, "goes", now, null]
	return [Vector3(b.x, _ground(b), b.y), 0.0, s[1], now - took, s[2]]


static func _long(a: Vector3, b: Vector3) -> float:
	return 0.55 + 0.10 * a.distance_to(b) if absf(a.y - b.y) > 0.25 else a.distance_to(b) / WALK


## along places one after the other: it walks, and where the next one lies higher or lower it flutters. Nothing when it has arrived
func _along(way: Array, u: float) -> Array:
	for k in way.size() - 1:
		var a: Vector3 = way[k]
		var b: Vector3 = way[k + 1]
		var l := _long(a, b)
		if u < l:
			var f := u / l
			if absf(a.y - b.y) > 0.25:
				return [a.lerp(b, smoothstep(0.0, 1.0, f)) + Vector3.UP * (0.30 * 4.0 * f * (1.0 - f)), sin(PI * f)]
			var p := _free(Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), f)) if a.y < 0.2 else Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), f)
			return [Vector3(p.x, maxf(lerpf(a.y, b.y, f), _ground(p) if a.y < 0.2 else 0.0), p.y), 0.0]
		u -= l
	return []


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(_home.origin) > 2300.0:
		return
	var t := clock
	var feet := _who(dt)
	for i in _all.size():
		_one(i, t, dt, feet)
	_talks(dt, eye.global_position)


## everybody about, in the barn's frame: [where, how fast, since when it stands still, how high]
func _who(dt: float) -> Array:
	var out := []
	var back := _home.affine_inverse()
	for n in Night.people.size():
		var w: Vector4 = Night.people[n]
		var q := back * Vector3(w.x, w.y, w.z)
		var p := Vector2(q.x, q.z)
		if p.length_squared() > 200.0:
			_still.erase(n)
			continue
		var was: Array = _still.get(n, [p, 0.0, 0.0])
		var fast := lerpf(was[2], minf(p.distance_to(was[0]) / maxf(dt, 0.001), 6.0), 1.0 - exp(-10.0 * dt))
		_still[n] = [p, was[1] + dt if fast < 0.15 else 0.0, fast]
		out.append([p, fast, _still[n][1], q.y])
	return out


func _one(i: int, t: float, dt: float, feet: Array) -> void:
	var h: Dictionary = _all[i]
	var d := _does(i, t)
	var base: Vector3 = d[0]
	var what: String = d[2]
	var up: bool = what in ["sleeps", "sits"] or base.y > 0.5 or d[1] > 0.0
	var want := Vector2.ZERO
	var sees: Variant = d[4] if d[4] is Vector2 else null
	var now: Vector3 = h.at if h.at != Vector3.INF else base
	var here := Vector2(now.x, now.z)
	var flees := Vector2.ZERO
	for f: Array in feet:
		var away: Vector2 = here - f[0]
		var far := away.length()
		if far < FEAR * (0.55 if f[1] < 0.4 else 1.0 + 0.12 * f[1]) and absf(f[3] - now.y) < 1.2:
			flees += away.normalized() * (1.0 + f[1] * 0.35) if far > 0.01 else Vector2.RIGHT
		elif h.bold and not up and f[2] > 4.0 and far < 5.5 and flees == Vector2.ZERO:      # who is that?
			var ring := Vector2.from_angle(here.angle_to_point(f[0]) + PI + (i - 3) * 0.12) * 0.95
			want = f[0] + ring - Vector2(base.x, base.z)
			sees = f[0]
			if here.distance_to(f[0]) < 1.25:
				what = "looks"
	if flees != Vector2.ZERO and not up:
		if h.scare < 0.05:
			Sfx.play("hen_flees" if randf() < 0.7 else "hen_talks", to_global(now), 0.7, randf_range(0.95, 1.12))
		h.scare = minf(h.scare + dt * 6.0, 1.0)
		h.off += flees.limit_length(1.6) * 1.9 * dt
	else:
		h.scare = maxf(h.scare - dt * 1.4, 0.0)
		h.off = (h.off as Vector2).move_toward(want if not up else Vector2.ZERO, (1.6 if up else 0.55) * dt)
	h.off = (h.off as Vector2).limit_length(6.0)
	var p: Vector2 = Vector2(base.x, base.z) + h.off
	if not up:
		for k in _all.size():                                    # they keep a little apart. The one with the higher number gives way
			if k != i and _all[k].at != Vector3.INF:
				var gap := p - Vector2(_all[k].at.x, _all[k].at.z)
				if gap.length_squared() < 0.16 and absf(_all[k].at.y - base.y) < 0.4:
					p += (gap.normalized() if gap.length() > 0.02 else Vector2.from_angle(i * 1.7)) * (0.40 - gap.length()) * (0.75 if i > k else 0.35)
		p = _free(p)
	elif i == 3 and what == "sits":
		base.y += stirs.get("high", 0.0)
	var to := Vector3(p.x, base.y if h.off == Vector2.ZERO or up else _ground(p), p.y)
	if h.at == Vector3.INF or now.distance_to(to) > 3.0:          # nobody has looked yet, or the clock was put on
		now = to
	var next := now.lerp(to, 1.0 - exp(-14.0 * dt))
	var step := Vector2(next.x - now.x, next.z - now.z)
	var fast := step.length() / maxf(dt, 0.001)
	h.at = next
	h.step += step.length() / 0.24 * TAU
	var face: float = h.way
	if fast > 0.08:
		face = atan2(step.x, step.y)
	elif sees != null:
		face = atan2((sees as Vector2).x - next.x, (sees as Vector2).y - next.z)
	elif d[4] is float:
		face = d[4]
	h.way = lerp_angle(h.way, face, 1.0 - exp(-(9.0 if fast > 0.08 else 4.0) * dt))
	var pose := Color(0, 0, 0, d[1])
	if d[1] > 0.0:
		pose.a = d[1] * (0.62 + 0.38 * sin(t * 34.0 + i))
		pose.r = 0.3
	elif fast > 0.08:
		pose.r = sin(h.step) * clampf(fast * 1.6, 0.35, 1.0)
		pose.a = h.scare * (0.55 + 0.45 * sin(t * 38.0 + i))
	else:
		pose = _acts(i, what, d[3], t)
	var was: Color = h.pose
	var quick := 1.0 - exp(-22.0 * dt)
	var r := pose.r if pose.r > 1.5 or was.r > 1.5 or fast > 0.08 else lerpf(was.r, pose.r, quick)
	h.pose = Color(r, lerpf(was.g, pose.g, quick), lerpf(was.b, pose.b, quick), lerpf(was.a, pose.a, quick))
	var lean := Basis(Vector3.UP, h.way) * Basis(Vector3.RIGHT, 0.16 * h.scare)
	var low := 0.105 if h.pose.r > 5.0 else 0.0
	multimesh.set_instance_transform(i, Transform3D(lean.scaled(Vector3.ONE * BIG[i]), next - Vector3.UP * low * BIG[i]))
	multimesh.set_instance_custom_data(i, h.pose)
	var g := base.y if up and d[1] == 0.0 and base.y > 0.5 else _ground(Vector2(next.x, next.z))
	var here_ := Vector2(next.x, next.z)
	var tilt := Vector3(_ground(here_ - Vector2(0.2, 0)) - _ground(here_ + Vector2(0.2, 0)), 0.4, _ground(here_ - Vector2(0, 0.2)) - _ground(here_ + Vector2(0, 0.2))).normalized()
	var side := Vector3(cos(h.way), 0, -sin(h.way))
	side = (side - tilt * side.dot(tilt)).normalized()
	var small := clampf(1.0 - (next.y - g) * 2.2, 0.0, 1.0) if g < 0.5 or not up else 0.0      # none on a bar, and less the higher it flies
	_shades.multimesh.set_instance_transform(i, Transform3D(Basis(side, tilt, side.cross(tilt)).scaled_local(Vector3(small, 1, small)), Vector3(next.x, g, next.z) + tilt * 0.018))


## what it does where it stands: legs, head down, head aside, wings
func _acts(i: int, what: String, u: float, t: float) -> Color:
	var jerk := int(t * 1.3 + i * 0.37)                          # a bird looks here, and then there, and nothing in between
	var aside := (_luck(i, jerk, 7) - 0.5) * 1.5
	match what:
		"pecks":
			var beat := fposmod(u * 1.25 + _luck(i, 1, 9), 1.0)
			var rests := _luck(i, int(u * 1.25) / 3, 8) < 0.25
			return Color(0.12, 0.0 if rests else 0.72 + 0.28 * smoothstep(0.35, 0.5, beat) * smoothstep(0.75, 0.55, beat), aside if rests else aside * 0.12, 0.0)
		"scratches":
			var beat := fposmod(u, 2.6)
			if beat < 1.1:                                           # one foot, twice, and it looks where it will peck
				return Color(2.5 + 0.48 * sin(beat / 1.1 * TAU * 2.0), 0.25, 0.0, 0.05)
			return Color(0.15, 0.80 + 0.20 * sin(u * 15.0), 0.1 * sin(u * 3.0), 0.0)
		"drinks":
			var beat := fposmod(u, 2.2)
			return Color(0.0, 0.62 if beat < 0.8 else -0.22, 0.0, 0.0)
		"sleeps":
			return Color(9.0, 0.10 + 0.02 * sin(t * 1.6 + i), 1.9 if i % 2 else -1.9, 0.0)      # the head under a wing
		"sits":
			return Color(9.0, 0.0, aside * 0.7, 0.0)
	return Color(0.0, -0.08, aside, 0.0)


func _talks(dt: float, ears: Vector3) -> void:
	_next_word -= dt
	if _next_word > 0.0:
		return
	_next_word = randf_range(1.6, 5.5)
	var i := randi() % _all.size()
	var at := to_global(_all[i].at)
	if _all[i].at == Vector3.INF or ears.distance_to(at) > 16.0 or Day.hour < 5.5 or Day.hour > 19.8:
		return
	Sfx.play("hen_sings" if randf() < 0.18 else "hen_talks", at + Vector3.UP * 0.3, randf_range(0.45, 0.8), 1.12 - 0.12 * BIG[i] + randf_range(-0.05, 0.05))
