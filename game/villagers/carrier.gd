class_name Carrier
extends Neighbour
## Brings water from the brook to the houses, one bucket at a time. The other bucket, the one with the hole, it wears. Half of the water gets lost
## on the way anyhow, and it wonders every time where it went.

## how long everything takes, in seconds, measured: whoever comes later finds it where the others see it
const DIPS := 4.4                          # on its knees at the water
const TURNS := 1.4                         # lost while it turns round to go
const PUFFS := 4.4                         # sets it down, shakes its hand, lifts it again
const ROLLS_ON := 0.87                     # metres it still goes when it wants to stop
const POURS := 7.3                         # before the door
const SPARE := 11.0                       # and then it looks into the water for a while
const HEAVY := 0.62                        # so much slower with a full bucket,
const STRIDE := 1.5                        # metres a second at a pace of 1, measured
const FULL := 0.225                        # so high the water stands in it,
const EMPTY := 0.03
const HANDLE_UP := 0.364                   # the handle above the bucket's bottom

var trips: Array[float] = []               # seconds for the way to each house, back, and all that belongs to it: everybody sees it on the same trip
var water := Vector3.ZERO                  # the water's surface where it is fetched
var houses: Array[Transform3D] = []        # before their doors, -Z looks at the door
var _still := 0.0                          # somebody came while it stood somewhere: so long it still does
var _roads := {}                           # see _road()
var _full := 0.0                           # 0 empty .. 1
var _face_of_it: MeshInstance3D            # the water in the bucket
var _rocks := Soft.new(Vector2.ZERO, 1.3, 0.16)
var _was := Vector3.ZERO
var _went := Vector3.ZERO
var _spills := 0.0
var _tips := 0.0                           # poured out


func fetches(from: Vector3, facing: float, surface: float, to: Array[Transform3D]) -> void:
	houses = to
	lives_at(from, facing)
	var ahead := from + Body.dir(facing) * 0.62
	water = Vector3(ahead.x, surface, ahead.z)
	var b := has("bucket", VillageThings.bucket(), RIGHT)
	_face_of_it = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.118
	disc.bottom_radius = 0.118
	disc.height = 0.002
	disc.radial_segments = 10
	disc.rings = 0
	disc.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.25, 0.27)
	m.roughness = 0.12
	m.metallic_specular = 0.7
	disc.material = m
	_face_of_it.mesh = disc
	_face_of_it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(_face_of_it)
	_was = global_position


func _secs_empty(far: float) -> float:
	return far / (_light() * STRIDE)


## the way to a house and everything on it, always the same: its line, how long it is, the places where the bucket is set down, and when. Seconds
## count from where it has lifted the full bucket
func _road(house: int) -> Dictionary:
	if _roads.has(house):
		return _roads[house]
	var line := Curve3D.new()
	var turns := [0.0]                                                   # how far along it each corner is
	line.add_point(Vector3(home.x, 0, home.z))
	for p: Vector3 in Lanes.way(home, houses[house].origin):
		line.add_point(Vector3(p.x, 0, p.z))
		turns.append(line.get_baked_length())
	var far := line.get_baked_length()
	var fast := _light() * HEAVY * STRIDE
	var luck := RandomNumberGenerator.new()                              # by the number of the house, not by that of the player
	luck.seed = 31 + house
	var legs := [Vector2(0.0, -TURNS * fast)]                            # begins when, and where
	var stops := []
	var walks := 9.0                                                     # the first rest comes soon
	while far - legs[-1].y - fast * walks > 4.0:
		stops.append(legs[-1].y + fast * walks)
		legs.append(Vector2(legs[-1].x + walks + PUFFS, stops[-1] + ROLLS_ON))
		walks = luck.randf_range(10.0, 14.0)
	_roads[house] = {line = line, turns = turns, far = far, legs = legs, stops = stops, there = legs[-1].x + (far - legs[-1].y) / fast + 0.6}
	return _roads[house]


## how many metres from the water the clock says it is, `secs` after it lifted the bucket
func _metres(house: int, secs: float) -> float:
	var w := _road(house)
	if secs >= w.there:
		return clampf(w.far - maxf(0.0, secs - w.there - POURS) * _light() * STRIDE, 0.0, w.far)
	var fast := _light() * HEAVY * STRIDE
	var d := 0.0
	for i: int in w.legs.size():
		var leg: Vector2 = w.legs[i]
		if secs < leg.x:
			break
		d = leg.y + fast * (secs - leg.x)
		if i < w.stops.size():
			d = minf(d, w.stops[i] + ROLLS_ON)
	return clampf(d, 0.0, w.far)


## the rest of that line from where it is, or a way of its own when something has brought it off it
func _along(house: int, back: bool) -> Array:
	var w := _road(house)
	var here: float = w.line.get_closest_offset(Vector3(spot.x, 0, spot.z))
	var to: Vector3 = home if back else houses[house].origin
	if (w.line.sample_baked(here) as Vector3).distance_to(Vector3(spot.x, 0, spot.z)) > 1.5:
		return way_to(to)
	var out := []
	for i: int in w.turns.size():
		if w.turns[i] < here - 0.4 if back else w.turns[i] > here + 0.4:
			out.append(w.line.get_point_position(i))
	if back:
		out.reverse()
	return out if out else [to]


## a little quicker or slower, until it is where the clock says. Above 0: so many metres late
func _hurries(late: float) -> float:
	return clampf(1.0 + late * 0.3, 0.6, 1.6)


## which bucket of water this is, and how many seconds ago it began
func now() -> Vector2:
	if trips.is_empty():                                     # by the real way there: guessed too long, it stood at the brook for a minute
		for i in houses.size():
			trips.append(DIPS + _road(i).there + POURS + _secs_empty(_road(i).far) + SPARE)
	var all := 0.0
	for t in trips:
		all += t
	if all <= 0.0:
		return Vector2.ZERO
	var secs := Villager.clock()
	var n := floorf(secs / all)
	secs -= n * all
	for i in trips.size():
		if secs < trips[i]:
			return Vector2(n * trips.size() + i, secs)
		secs -= trips[i]
	return Vector2((n + 1.0) * trips.size(), 0.0)


## in the evening: it would not be back before everybody is asleep, so this one it leaves alone
func _too_late(r: Vector2) -> bool:
	return Day.hour + (trips[posmod(int(r.x), trips.size())] - r.y) * Day.pace_at(Day.hour) > in_at + 0.5


## the clock says how far it is on its way
func _is_there_already() -> void:
	var r := now()
	var house := posmod(int(r.x), houses.size())
	var w := _road(house)
	var t := r.y - DIPS
	var d := 0.0
	_full = 0.0
	_still = 0.0
	if t > 0.0 and not _too_late(r):
		d = _metres(house, t)
		if t < w.there:
			_full = 1.0 - 0.7 * d / w.far
			for leg: Vector2 in w.legs:                                       # it stands and shakes its hand
				if t < leg.x and t > leg.x - PUFFS + 1.0:
					_still = leg.x - t
		else:                                                                # the bucket is empty, or as good as
			_still = maxf(0.0, w.there + POURS - t)
	var line: Curve3D = w.line
	var p := line.sample_baked(d)
	var q := line.sample_baked(minf(w.far, d + 0.3))
	stand_at(p, Body.yaw_to(q - p) if q.distance_to(p) > 0.01 and d > 0.0 else home_yaw)


func _house() -> Transform3D:
	return houses[posmod(int(now().x), houses.size())] if houses else Transform3D(Basis(), home + Vector3(6, 0, 0))


# ------------------------------------------------------------ the bucket

## it hangs straight down from the hand, and swings
func _carry_things() -> void:
	super()
	var b: Dictionary = things.bucket
	if b.on != RIGHT:
		return
	var at: Vector3 = b.node.global_position
	var dt := maxf(get_process_delta_time(), 0.001)
	var v := (at - _was) / dt
	_was = at
	if v.length() > 8.0:
		v = _went
	var push := (v - _went).limit_length(1.2)
	_went = _went.lerp(v, minf(1.0, dt * 9.0))
	_rocks.follow(Vector2.ZERO, dt)
	_rocks.speed -= Vector2(push.x, push.z) * 1.1
	_rocks.now = (_rocks.now as Vector2).limit_length(0.32)
	var r: Vector2 = _rocks.now
	var turned_ := Basis(Vector3.UP, yaw + PI / 2)
	b.node.global_transform = Transform3D(Basis(Vector3(r.y, 0, -r.x).normalized() if r.length() > 0.001 else Vector3.RIGHT, r.length()) * Basis(Vector3.UP.cross(Body.dir(yaw)).normalized(), -_tips) * turned_, at)


func _process(dt: float) -> void:
	super(dt)
	if not visible or not things.has("bucket"):
		return
	_face_of_it.visible = _full > 0.01 and _tips < 0.7
	_face_of_it.position.y = -HANDLE_UP + lerpf(EMPTY, FULL, _full)
	# drops over the rim, whenever it takes a step
	if _full > 0.12 and speed > 0.3 and things.bucket.on == RIGHT:
		_spills -= dt * (0.5 + 2.5 * (_rocks.now as Vector2).length() * 4.0)
		if _spills <= 0.0:
			_spills = _luck.randf_range(0.5, 1.1)
			_full -= 0.010
			var t: Transform3D = things.bucket.node.global_transform
			var a := _luck.randf() * TAU
			for i in 3:
				drips(t * Vector3(cos(a + i * 0.3) * 0.13, -HANDLE_UP + 0.27, sin(a + i * 0.3) * 0.13), Vector3(cos(a) * 0.4, 0.5, sin(a) * 0.4), 0.004)
			_hear("drip", mine(t.origin), 0.35)


## an arm that something heavy hangs from
func _heavy() -> Transform3D:
	var down := Vector3(0.20, -0.97, -0.06).normalized()
	return grip(RIGHT, arm_root(RIGHT) + down * puppet.arm_length() * 0.985, Vector3(0.02, -1, -0.05), Vector3(-1, 0, 0.05))


func _balance(s: int) -> Transform3D:
	return grip(s, arm_root(s) + Vector3(Puppet.SIGN[s] * 0.80, -0.55, 0.05 + 0.05 * sin(beat * 5.0)).normalized() * puppet.arm_length() * 0.92, Vector3(Puppet.SIGN[s] * 0.9, -0.3, -0.1), Vector3(0, -1, 0))


func _loaded(on: bool) -> void:
	close = Vector2(0.95, 0.15 if on else 0.35)
	hands[RIGHT].go(_heavy if on else hang.bind(RIGHT), 0.5)
	hands[LEFT].go(_balance.bind(LEFT) if on else hang.bind(LEFT), 0.6)
	lean = Vector3(0.02, 0, -0.16) if on else Vector3.ZERO
	arms_go = 0.0


# ------------------------------------------------------------ one trip

func _day(run: int) -> void:
	var r := now()
	var to := _house()
	var house := posmod(int(r.x), trips.size())
	if things.bucket.on != RIGHT:
		if not await _lifts(run): return
	if _still > 0.0:
		if not await rest(_still * TEMPO, run): return
		_still = 0.0
	if _full <= 0.12 and (r.y > trips[house] * 0.35 or _too_late(r)):   # this one is over: back, and wait for the next
		_loaded(false)
		if not await _walks_home(r.x, run): return
		if not await _waits_for_next(r.x, run): return
		return
	if _full <= 0.12:
		if not await _goes_to(home, home_yaw, run): return
		if not await _dips(run): return
	_loaded(true)
	pace = _light() * HEAVY
	var w := _road(house)
	var facing := Body.yaw_to(-to.basis.z)
	walk(_along(house, false), facing)
	var rests: int = w.stops.filter(func(at: float) -> bool: return at < w.far - left_to_go() + 0.3).size()       # behind it already
	while walking():
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return
		if not walking():
			break
		var gone: float = w.far - left_to_go()
		var n := now()
		pace = _light() * HEAVY * (_hurries(_metres(house, n.y - DIPS) - gone) if n.x == r.x and n.y - DIPS < w.there else 1.6)
		if rests < w.stops.size() and gone >= w.stops[rests]:
			rests += 1
			stop()
			if not await _arrived(run): return
			if not await _puffed(run): return
			_loaded(true)
			walk(_along(house, false), facing)
	if not await _arrived(run): return
	await _pours_out(run)


func _light() -> float:
	return float(Figure.of(kind, "pace")) * sqrt(legs) * LIVELY * 0.85


func _walks_home(round_: float, run: int) -> bool:
	var house := posmod(int(round_), trips.size())
	if spot.distance_to(Vector3(home.x, 0, home.z)) < 0.2:
		return await _goes_to(home, home_yaw, run)
	pace = _light()
	walk(_along(house, true), home_yaw)
	while walking():
		var n := now()
		pace = _light() * (_hurries(left_to_go() - _metres(house, n.y - DIPS)) if n.x == round_ else 1.3)
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	return await _arrived(run)


func _goes_to(p: Vector3, facing: float, run: int) -> bool:
	if spot.distance_to(Vector3(p.x, 0, p.z)) > 0.2 or absf(angle_difference(yaw, facing)) > 0.1:
		walk(way_to(p), facing)
		return await _arrived(run)
	return true


func _waits_for_next(round_: float, run: int) -> bool:
	see(null)
	while now().x == round_ and _is_day():
		if trips[posmod(int(round_), trips.size())] - now().y < 5.5:          # no time for that any more: the next bucket begins when it begins for everybody
			return await _until(func() -> bool: return now().x != round_ or not _is_day(), run)
		match _luck.randi() % 3:
			0:                                                           # somebody in there wears a bucket, too
				see(water)
				lean = Vector3(0.22, 0, 0)
				if not await rest(1.4, run): return false
				tilt = Vector3(0, 0, 0.2)
				if not await rest(0.9, run): return false
				tilt = Vector3(0, 0, -0.2)
				if not await rest(0.9, run): return false
				_show("pleased")
				nod()
				if not await rest(1.4, run): return false
				_dark()
			1:
				see(null)
				tilt = Vector3(0.05, _luck.randf_range(-0.6, 0.6), 0)
			2:
				lean = Vector3(-0.12, 0, 0)
				breath = 2.0
		if not await rest(_luck.randf_range(1.5, 2.6), run): return false
		tilt = Vector3.ZERO
		lean = Vector3.ZERO
		breath = 1.0
		see(null)
	return true


## on its knees at the brook
func _dips(run: int) -> bool:
	see(water)
	kneel()
	hands[RIGHT].go(_over_water.bind(0.44), 1.0)
	hands[LEFT].go(on_thigh.bind(LEFT), 1.0)
	if not await _until(func() -> bool: return kneeling >= 1.0, run): return false
	reaching = true
	hands[RIGHT].go(_over_water.bind(0.17), 0.7)
	if not await rest(0.7, run): return false
	_hear("dip", mine(water), 0.9)
	_tips = 0.0
	var t := create_tween()
	t.tween_property(self, "_tips", 0.5, 0.35)
	t.tween_property(self, "_tips", 0.0, 0.5).set_delay(0.5)
	if not await rest(1.2, run): return false
	_hear("fill", mine(water), 0.7)
	_full = 1.0
	if not await rest(0.7, run): return false
	hands[RIGHT].go(_over_water.bind(0.50), 0.8)
	_hear("drip", mine(water), 0.6)
	for i in 6:
		drips(things.bucket.node.global_position + Vector3(_luck.randf_range(-0.1, 0.1), -HANDLE_UP, _luck.randf_range(-0.1, 0.1)), Vector3.ZERO, 0.004)
	if not await rest(0.8, run): return false
	reaching = false
	hands[RIGHT].go(_heavy, 0.9)
	unkneel()
	return await _until(func() -> bool: return not is_down(), run)


func _over_water(high: float) -> Transform3D:
	var p := mine(water + Vector3(0, high, 0)) + Vector3(0.10, 0.08, 0)
	return grip(RIGHT, p, Vector3(0.0, -1, -0.15), Vector3(-1, 0, 0))


## heavy! Down with it for a moment
func _puffed(run: int) -> bool:
	if not await _sets_down(run): return false
	lean = Vector3(-0.20, 0, 0)
	breath = 3.0
	tilt = Vector3(0.16, 0, 0)
	hands[RIGHT].go(_sore, 0.5)
	if not await rest(1.0, run): return false
	see(func() -> Vector3: return global_transform * hands[RIGHT].now.origin)
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	if not await rest(1.5, run): return false
	breath = 1.0
	see(null)
	return await _lifts(run)


## the hand that carried it: shakes it out
func _sore() -> Transform3D:
	var w := sin(beat * 24.0)
	return grip(RIGHT, by_chest(Vector3(0.24, -0.06, -0.34)), Vector3(-0.15 + 0.45 * w, 0.35, -1), Vector3(-0.8, -0.5, 0.1))


func _beside() -> Vector3:
	var p := global_position + Basis(Vector3.UP, yaw) * Vector3(0.36, 0, -0.10)
	p.y = _ground(p)
	return p


func _down_at(p: Vector3) -> Transform3D:
	return grip(RIGHT, mine(p + Vector3(0, HANDLE_UP + 0.075, 0)), Vector3(0.05, -1, -0.05), Vector3(-1, 0, 0.05))


func _sets_down(run: int) -> bool:
	var p := _beside()
	see(p)
	lean = Vector3(0.30, 0, 0.12)
	reaching = true
	hands[LEFT].go(hang.bind(LEFT), 0.4)
	hands[RIGHT].go(_down_at.bind(p), 0.5)
	if not await rest(0.6, run):
		reaching = false
		return false
	reaching = false
	things.bucket.on = PUT
	things.bucket.at = Transform3D(Basis(Vector3.UP, yaw + PI / 2), p + Vector3(0, HANDLE_UP, 0))
	_hear("wood", mine(p), 0.6)
	close = Vector2(0.3, 0.3)
	see(null)
	lean = Vector3.ZERO
	return true


func _lifts(run: int) -> bool:
	var p: Vector3 = things.bucket.at.origin - Vector3(0, HANDLE_UP, 0)
	see(p)
	lean = Vector3(0.30, 0, 0.12)
	reaching = true
	hands[RIGHT].go(_down_at.bind(p), 0.5)
	if not await rest(0.55, run):
		reaching = false
		return false
	reaching = false
	close = Vector2(0.95, 0.15)
	_was = things.bucket.node.global_position
	_went = Vector3.ZERO
	things.bucket.on = RIGHT
	things.bucket.at = Transform3D()
	hands[RIGHT].go(_heavy, 0.5)
	lean = Vector3.ZERO
	see(null)
	return await rest(0.4, run)


## here is the water! Here was the water
func _pours_out(run: int) -> void:
	busy = true
	var n := now()
	var late := clampf(n.y - DIPS - _road(posmod(int(n.x), houses.size())).there - 0.8, -0.5, 0.8) * TEMPO      # 0.8: so long it always takes to stop and turn. It looks back so much shorter: then it leaves when the clock says
	if not await _sets_down(run): return
	see(func() -> Vector3: return things.bucket.node.global_position - Vector3(0, 0.2, 0))
	lean = Vector3(0.30, 0, 0.10)
	if not await rest(0.9, run): return
	_show("unsure")
	tilt = Vector3(0, 0, 0.22)
	if not await rest(1.0, run): return
	see(func() -> Vector3: return global_position - Body.dir(yaw) * 4.0)      # back along the way
	lean = Vector3(0, 0.3, 0)
	if not await rest(1.2 - minf(late, 0.8), run): return
	hands[LEFT].go(_on_top.bind(LEFT), 0.6)                               # up there? No, that one is only the hood
	arms_go = 0.4
	see(null)
	tilt = Vector3(0.18, 0, 0.10)
	if not await rest(0.7 - clampf(late - 0.8, 0.0, 0.4), run): return
	for i in 2:
		_hear("wood", puppet.joint("head"), 0.35)
		pat = 0.03
		if not await rest(0.13, run): return
		pat = 0.0
		if not await rest(0.15, run): return
	if not await rest(0.6, run): return
	arms_go = 0.0
	tilt = Vector3.ZERO
	lean = Vector3.ZERO
	hangs(LEFT)
	_dark()
	if not await _lifts(run): return
	hands[RIGHT].go(_pouring, 0.7)                                       # the flowers by the door get the rest
	close = Vector2(0.95, 0.4)
	hands[LEFT].go(_at_bottom, 0.7)
	if not await rest(0.75, run): return
	var t := create_tween()
	t.tween_property(self, "_tips", 1.75, 0.5)
	_hear("splash", mine(things.bucket.node.global_position), 0.8)
	for i in 14:
		var b: Transform3D = things.bucket.node.global_transform
		drips(b * Vector3(0, -HANDLE_UP + 0.26, 0) + Body.dir(yaw) * 0.12, Body.dir(yaw) * _luck.randf_range(0.5, 1.0), _luck.randf_range(0.004, 0.007))
		if not await rest(0.05, run): return
	_full = 0.0
	if not await rest(0.3, run): return
	_tips = 1.75
	t = create_tween()
	t.tween_property(self, "_tips", 0.0, 0.4)
	_show("pleased")
	_loaded(false)
	if not await rest(0.9, run): return
	_dark()
	busy = false


func new_run() -> int:
	busy = false
	_tips = 0.0
	pat = 0.0
	return super()


func _on_top(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	return grip(s, puppet.joint("head") + puppet.neck * Vector3(k * 0.17, 0.33 + pat, -0.03), puppet.neck * Vector3(-k, 0.12, 0.05), puppet.neck * Vector3(-k * 0.1, -1, 0))


func _pouring() -> Transform3D:
	return grip(RIGHT, by_chest(Vector3(0.10, -0.02, -0.42)), Vector3(0, -1, -0.15), Vector3(-1, 0, 0))


func _at_bottom() -> Transform3D:
	var b: Transform3D = global_transform.affine_inverse() * (things.bucket.node as Node3D).global_transform
	return grip(LEFT, b * Vector3(0, -HANDLE_UP + 0.05, 0) + Vector3(-0.15, 0.02, 0.06), Vector3(0.5, -0.3, -1), Vector3(1, 0.3, -0.1))
