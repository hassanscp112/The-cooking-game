class_name Shoal
extends MultiMeshInstance3D
## What lives in the pond. The host thinks for all of them and tells the others where they swim.
## What bites is never a lucky draw: a fish comes for the bait it likes, sooner if you are quiet and give the line a little tug,
## and the big ones only live far out.

enum { ROAM, COME, ROUND, NOSE, BITE, HOOKED, FLEE, GONE, CHASE }
# one column for each size: small, bunni, carp, the old carp, shabbout, the giant. The number of a size is sent, so new ones go to the end
const SIZES := ["catch_small", "catch_middle", "catch_big", "catch_old", "catch_grand", "catch_giant"]
const LONG := [0.17, 0.32, 0.50, 1.15, 0.80, 2.10]           # a shadow looks a little bigger than its fish
const FAST := [0.42, 0.36, 0.28, 0.20, 0.33, 0.30]
const PATIENCE := [0.95, 1.25, 1.6, 2.4, 1.7, 3.0]           # seconds one has to pull
const KNOCKS := [3, 2, 1, 1, 1, 1]                           # so often it nudges the hood first
const DARK := [0.62, 0.58, 0.55, 0.60, 0.56, 0.62]
const AWAY := [25.0, 25.0, 25.0, 240.0, 45.0, 300.0]         # seconds until another one swims in
const LIVE := [0, 0, 0, 1, 1, 1, 2, 2, 3, 4, 4, 5]           # who is in there. There is only one old carp, and one giant
const OLD := 3
const GRAND := 4
const GIANT := 5
const MANY := 12
const SMELLS := 9.0              # metres: from so far the giant comes for a little fish that struggles on a line

class Swimmer:
	var size := 0
	var mode := ROAM
	var at := Vector2.ZERO
	var way := 0.0                                             # where its nose points, radians; 0 is -z
	var fast := 0.0
	var goal := Vector2.ZERO
	var turn := 0.0                                            # at a friend's: where the host says its nose points
	var t := 0.0                                               # seconds in this mode
	var n := 0
	var shy := 0.0                                             # seconds until it looks at bait again
	var rod := -1
	var beat := 0.0
	var curl := 0.0
	var seen := 0.0                                            # 0..1 how dark it is


var fishing: Fishing
var fish: Array[Swimmer] = []
var _yard := PackedVector2Array()
var _box := Rect2()


func _init() -> void:
	name = "Shoal"
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	q.orientation = PlaneMesh.FACE_Y
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MANY
	var m := ShaderMaterial.new()
	m.shader = preload("res://fishing/shoal.gdshader")
	m.render_priority = 2
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## the pond's outline, x and z
func live_in(outline: PackedVector2Array) -> void:
	_yard = outline
	_box = Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		_box = _box.expand(p)
	custom_aabb = AABB(Vector3(_box.position.x, fishing.level - 0.2, _box.position.y), Vector3(_box.size.x, 0.4, _box.size.y))
	for i in MANY:
		var s := Swimmer.new()
		s.size = LIVE[i]
		s.at = _spot(s.size)
		s.goal = _spot(s.size)
		s.way = randf() * TAU
		s.shy = randf_range(0.0, 3.0)
		fish.append(s)


func size_of(i: int) -> int:
	return fish[i].size if i >= 0 and i < fish.size() else 0


## somewhere in the pond: the small ones by the shore, the big ones out in the middle
func _spot(size: int) -> Vector2:
	if size == OLD:                                          # never far from its trunk
		return fishing.trunk + Vector2.from_angle(randf() * TAU) * randf_range(0.9, 2.2)
	var best := _box.get_center()
	for turn in 24:
		var p := _box.position + Vector2(randf(), randf()) * _box.size
		if not Geometry2D.is_point_in_polygon(p, _yard):
			continue
		var d := _shore(p)
		if d < 0.8:
			continue
		best = p
		if [d < 4.5, d > 1.5 and d < 8.0, d > 4.0, d > 6.0, d > 4.5, d > 6.0][size]:
			break
	return best


func _shore(p: Vector2) -> float:
	var d := INF
	for i in _yard.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _yard[i], _yard[(i + 1) % _yard.size()])))
	return d


# ---------------------------------------------------------------- the host thinks

func think(dt: float) -> void:
	for r in fishing.rods:
		if r.state == FishingRod.WATER and not fish.any(func(s: Swimmer) -> bool: return s.rod == r.id):
			_call_one(r, dt)
	_snatch()
	for i in fish.size():
		_live(fish[i], i, dt)


## the nearest one that likes what is in the hood
func _call_one(r: FishingRod, dt: float) -> void:
	r.lonely += dt
	if r.lonely < 1.2:
		return
	var best: Swimmer
	var near := 4.5 + r.lonely * 1.1                         # the smell spreads
	for s in fish:
		if s.mode != ROAM or s.shy > 0.0 or fishing.likes(s.size, r.bait) < 0.1:
			continue
		var d := s.at.distance_to(Vector2(r.float_at.x, r.float_at.z)) / maxf(fishing.likes(s.size, r.bait), 0.05)
		if d < near:
			near = d
			best = s
	if best:
		best.rod = r.id
		best.mode = COME
		best.t = 0.0


func _live(s: Swimmer, i: int, dt: float) -> void:
	s.t += dt
	s.shy = maxf(0.0, s.shy - dt)
	var r := fishing.rod(s.rod)
	if s.rod >= 0 and (r == null or r.state != FishingRod.WATER and s.mode != HOOKED and s.mode != CHASE):
		_leave(s, s.mode >= NOSE)
	var to := Vector2(r.float_at.x, r.float_at.z) if r and s.mode != HOOKED else Vector2.ZERO
	var like := fishing.likes(s.size, r.bait) if r else 1.0
	var long: float = LONG[s.size]
	match s.mode:
		ROAM:
			if s.at.distance_to(s.goal) < 0.5 or s.t > 14.0:
				s.goal = _spot(s.size)
				s.t = 0.0
			_swim(s, s.goal, FAST[s.size] * (0.75 + 0.35 * sin(s.beat * 0.05)), 1.4, dt)
		COME:
			_swim(s, to, FAST[s.size] + 0.42, 2.4, dt)
			if s.at.distance_to(to) < 0.95:
				s.mode = ROUND
				s.t = 0.0
				s.n = 1 if randf() < 0.5 else -1
		ROUND:                                               # it goes round it and thinks about it
			var d := s.at - to
			var a := d.angle() + 0.75 * s.n
			_swim(s, to + Vector2.from_angle(a) * 0.62, FAST[s.size] * 1.25, 4.5, dt)
			if s.t > 2.6 / like:
				s.mode = NOSE
				s.t = 0.0
				s.n = KNOCKS[s.size]
		NOSE:                                                # nose to the hood, a knock, back a little, again
			var d := s.at.distance_to(to)
			_swim(s, to, 0.5 if s.t > 0.55 else -0.22, 7.0, dt)
			if d < long * 0.5 + 0.03 and s.t > 0.55:
				s.t = 0.0
				s.n -= 1
				if s.n < 0:
					s.mode = BITE
					fishing.say(r, "bite", i, PATIENCE[s.size])
				else:
					fishing.say(r, "nose", i, 0.55 + 0.25 * minf(long * 2.6, 4.0))
		BITE:
			s.at = s.at.lerp(to, 1.0 - exp(-9.0 * dt))
			_swim(s, s.at + Vector2(-sin(s.way), -cos(s.way)), 0.25, 1.0, dt)
			if s.t > PATIENCE[s.size] + (0.0 if r.mine() else 0.35):      # a friend's pull needs a moment to get here                          # it has eaten it, and goes
				fishing.say(r, "eaten", i, 0.0)
				_leave(s, false)
		HOOKED:
			if r == null or r.number != i or r.state == FishingRod.AIR:
				_leave(s, true)
		CHASE:                                               # a big shadow comes, and the little fish on your line is not alone
			if r == null or r.state != FishingRod.FISH or size_of(r.number) > 1 or s.t > 6.0:
				_leave(s, false)
				s.shy = 60.0
				return
			var prey := Vector2(r.fish_at.x, r.fish_at.z)
			_swim(s, prey, 2.5, 5.0, dt)
			if s.at.distance_to(prey) < 0.75:
				fishing.tell("snatch", [r.id, i])
		FLEE:
			_swim(s, s.goal, 2.3 if s.t < 0.9 else 0.8, 5.0, dt)
			if s.t > 2.2:
				s.mode = ROAM
				s.goal = _spot(s.size)
		GONE:
			if s.t > AWAY[s.size]:                                # another one swims in
				s.at = _spot(s.size)
				s.mode = ROAM
				s.t = 0.0
	s.seen = move_toward(s.seen, _dark(s), dt * 0.8)


func _dark(s: Swimmer) -> float:
	return 0.0 if s.mode == GONE else DARK[s.size] * (1.25 if s.mode in [ROUND, NOSE, BITE, CHASE] else 1.0)


func _leave(s: Swimmer, scared: bool) -> void:
	var from := s.at
	s.rod = -1
	s.t = 0.0
	s.mode = FLEE if scared else ROAM
	s.shy = 9.0 if scared else 5.0
	s.goal = _spot(s.size)
	if scared:
		s.goal = from + Vector2(-sin(s.way), -cos(s.way)).rotated(randf_range(1.8, 4.4)) * 4.0


## A little fish struggles on somebody's line, and the giant hears it. Not every time: it looks once, and then it leaves you alone for a while
func _snatch() -> void:
	for s in fish:
		if s.size != GIANT or s.mode != ROAM or s.shy > 0.0:
			continue
		for r in fishing.rods:
			if r.state != FishingRod.FISH or size_of(r.number) > 1 or s.at.distance_to(Vector2(r.fish_at.x, r.fish_at.z)) > SMELLS:
				continue
			if randf() < greed:
				s.mode = CHASE
				s.rod = r.id
				s.t = 0.0
			else:
				s.shy = 40.0
			break


var greed := 0.4                 # how often it comes


## noise: a splash, a jump into the water, somebody running on the jetty
func scare(p: Vector2, far: float) -> void:
	for s in fish:
		if s.mode in [ROAM, COME, ROUND, NOSE] and s.at.distance_to(p) < far:
			_leave(s, true)
			s.goal = s.at + (s.at - p).normalized() * 4.0


func _swim(s: Swimmer, to: Vector2, fast: float, turns: float, dt: float) -> void:
	var d := to - s.at
	var want := atan2(-d.x, -d.y)
	var by := clampf(wrapf(want - s.way, -PI, PI), -turns * dt, turns * dt)
	s.way += by
	s.fast = lerpf(s.fast, fast, 1.0 - exp(-4.0 * dt))
	s.curl = lerpf(s.curl, clampf(by / maxf(dt, 0.001) * 0.55, -2.0, 2.0) / LONG[s.size], 1.0 - exp(-6.0 * dt))
	s.at += Vector2(-sin(s.way), -cos(s.way)) * s.fast * dt
	if not Geometry2D.is_point_in_polygon(s.at, _yard):
		s.at = s.at.move_toward(_box.get_center(), dt * 1.5)


# ---------------------------------------------------------------- the others hear about it

const EACH := 9                  # bytes

func news() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(fish.size() * EACH)
	for i in fish.size():
		var s := fish[i]
		var k := i * EACH
		b.encode_half(k, s.at.x)
		b.encode_half(k + 2, s.at.y)
		b.encode_u8(k + 4, int(fposmod(s.way, TAU) / TAU * 255.0))
		b.encode_u8(k + 5, int(clampf(s.fast, 0.0, 2.5) * 100.0))
		b.encode_u8(k + 6, s.mode)
		b.encode_u8(k + 7, s.rod - Fishing.FIRST if s.rod >= 0 else 255)
		b.encode_s8(k + 8, int(clampf(s.curl * 10.0, -127, 127)))
	return b


func hear(b: PackedByteArray, at_once := false) -> void:
	if b.size() != fish.size() * EACH:
		return
	for i in fish.size():
		var s := fish[i]
		var k := i * EACH
		var was := s.mode
		s.goal = Vector2(b.decode_half(k), b.decode_half(k + 2))
		s.turn = b.decode_u8(k + 4) / 255.0 * TAU
		s.fast = b.decode_u8(k + 5) / 100.0
		s.mode = b.decode_u8(k + 6)
		s.rod = b.decode_u8(k + 7) + Fishing.FIRST if b.decode_u8(k + 7) < 255 else -1
		s.curl = b.decode_s8(k + 8) / 10.0
		s.t = 0.0
		if at_once or was == GONE:
			s.at = s.goal
			s.way = s.turn


## a friend sees them swim on until the next news
func _follow(s: Swimmer, dt: float) -> void:
	s.t += dt
	var on := s.goal + Vector2(-sin(s.turn), -cos(s.turn)) * s.fast * minf(s.t, 0.4)
	s.at = s.at.lerp(on, 1.0 - exp(-7.0 * dt))
	s.way = lerp_angle(s.way, s.turn, 1.0 - exp(-7.0 * dt))
	s.seen = move_toward(s.seen, _dark(s), dt * 0.8)


# ---------------------------------------------------------------- everybody draws them

func show_all(dt: float) -> void:
	for i in fish.size():
		var s := fish[i]
		var r := fishing.rod(s.rod) if s.mode == HOOKED else null
		if r and r.state == FishingRod.FISH:                   # on the line: whoever holds the rod knows best where it is
			var was := s.at
			s.at = Vector2(r.fish_at.x, r.fish_at.z)
			var v := (s.at - was) / maxf(dt, 0.001)
			s.fast = 1.4 * r.fresh + 0.3
			var nose := Vector2(r.line.at[0].x, r.line.at[0].z) - s.at     # its head is in the hood, so the line turns it
			var look := (v.normalized() * 0.8 * r.fresh + nose.normalized() * (0.35 + r.pull)).angle()
			s.way = lerp_angle(s.way, -look - PI / 2, 1.0 - exp(-7.0 * dt))
			s.seen = 0.75
		elif not fishing.kitchen.host():
			_follow(s, dt)
		s.beat += dt * (3.0 + s.fast * 13.0 / sqrt(LONG[s.size] * 3.0))
		var long: float = LONG[s.size]
		var b := Basis(Vector3.UP, s.way).scaled_local(Vector3.ONE * long)
		multimesh.set_instance_transform(i, Transform3D(b, Vector3(s.at.x, fishing.level + 0.006, s.at.y)))
		multimesh.set_instance_custom_data(i, Color(s.curl, fposmod(s.beat, TAU), long * (0.05 + minf(s.fast, 1.5) * 0.07), s.seen))
