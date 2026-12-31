class_name Chase
extends Node3D
## The butcher's child and the grocer's child run round the houses after a barrel hoop. Whoever has the stick drives it, the other one is after it;
## half way round the hoop falls over, there is a pat on the hood, and now it is the other way about. They have never got tired of this.
##
## The clock of the day says where they are, so everybody meets them at the same corner.

const SPEED := 2.35                        # metres a second
const PAUSE := 9.0                         # seconds they stand about when the hoop has fallen over
const SOON := 6.0                          # so long before a round the hoop must be up already, or the pat and the picking up last into it
const TOO_FAR := 16.0                         # metres from where the clock says: too far to catch up
const LEFT := 0.35
const R := 0.28                            # the hoop

var way := Curve3D.new()                   # once round, closed
var both: Array[Kid] = []
var hoop: MeshInstance3D
var how := "lies"                          # the hoop: lies, rolls (somebody drives it), coasts, held
var by: Kid                                # who has it
var _turned := 0.0                         # how far it rolled, radians
var _tilt := PI / 2                        # 0 upright .. flat on the ground
var _yaw := 0.0
var _fast := 0.0
var _place := Vector3.ZERO                 # its lowest point, on the ground
var _to := 1.0                             # it falls to this side
var _t := 0.0
var _rings := 0.0
var playing := false
var _gather := -1


## `doors`: two of them, where the children are at home
func plays(line: PackedVector2Array, doors: Array[Transform3D], kitchen: Kitchen) -> void:
	way.bake_interval = 0.2
	for i in line.size() + 1:
		var n := line.size()
		var p := line[i % n]
		var d := (line[(i + 1) % n] - line[(i - 1 + n) % n]) * 0.5
		var a := d.limit_length(p.distance_to(line[(i - 1 + n) % n])) * 0.36
		var b := d.limit_length(p.distance_to(line[(i + 1) % n])) * 0.36
		way.add_point(Vector3(p.x, 0, p.y), Vector3(-a.x, 0, -a.y), Vector3(b.x, 0, b.y))
	hoop = VillageThings.part("Hoop")
	add_child(hoop)
	for i in 2:
		var k := Kid.new(521 + i)
		k.dress(Figure.build(["kid_lamb", "kid_sprout"][i]), ["kid_lamb", "kid_sprout"][i])
		k.kitchen = kitchen
		k.chase = self
		k.me = i
		k.out_at = 7.5
		k.in_at = 18.6
		if i < doors.size():
			k.door = doors[i].origin
			k.door_yaw = Body.yaw_to(-doors[i].basis.z)
		both.append(k)
		add_child(k)
		k.has("stick", VillageThings.part("Stick"), Villager.RIGHT)
	lies_at(at(0.0))
	for k in both:
		k.begin()


func half() -> float:
	return way.get_baked_length() * 0.5


func runs() -> float:
	return half() / SPEED


## which half it is now, and how many seconds since it began
func now() -> Vector2:
	var long := runs() + PAUSE
	var r := Villager.round_of(long)
	return Vector2(r.x, r.y * long)


## where they come together before they begin: at the start of the even halves or of the odd ones (whoever drives those brings the hoop)
func gathers() -> int:
	if _gather < 0:
		var far := [0.0, 0.0]
		for i in 2:
			for k in both:
				far[i] += k.spot.distance_to(at(half() * i))
		_gather = 0 if far[0] <= far[1] else 1
	return _gather


func begins() -> void:
	playing = true
	_gather = -1


## one of them is not where it should be: the other one stops too, wherever it is, and they come together again
func stops() -> void:
	playing = false
	if how == "rolls":
		lets_go()
	elif how == "held":
		how = "lies"
		_tilt = PI / 2
		by = null
	for k in both:
		k.starts_over()


## a little to the left of the middle: everybody else walks on the right
func at(d: float) -> Vector3:
	var p := way.sample_baked(fposmod(d, way.get_baked_length()))
	var q := way.sample_baked(fposmod(d + 0.3, way.get_baked_length()))
	return p + Vector3(q.z - p.z, 0, p.x - q.x).normalized() * LEFT


## the points from there on, as far as `to`
func from_to(d: float, to: float) -> Array:
	var out := []
	while d < to - 1.0:
		out.append(at(d))
		d += 2.0
	return out + [at(to)]


# ------------------------------------------------------------ the hoop

func drives(k: Kid) -> void:
	by = k
	how = "rolls"


func lets_go() -> void:
	if how != "rolls":
		return
	how = "coasts"
	_fast = maxf(by.speed, 1.2)
	_to = 1.0 if hash(int(now().x)) % 2 == 0 else -1.0                   # to the same side for everybody who plays
	_t = 0.0
	by = null


func lies_at(p: Vector3) -> void:
	how = "lies"
	by = null
	_place = Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z)
	_tilt = PI / 2
	hoop.global_transform = _stands()                                    # at once: with both of them out of sight nothing below moves it


func _process(dt: float) -> void:
	var eyes := get_viewport().get_camera_3d()
	hoop.visible = eyes == null or eyes.global_position.distance_to(hoop.global_position) < Villager.sight()
	if playing and (both[0].inside or both[1].inside):
		stops()
	if not playing and both[0].waits and both[1].waits and posmod(int(now().x), 2) == _gather and now().y < 0.6:
		begins()
	if not both[0].visible and not both[1].visible:
		return
	match how:
		"rolls":
			var ahead := Body.dir(by.yaw)
			var p := by.spot + ahead * 0.60 + Vector3(cos(by.yaw), 0, -sin(by.yaw)) * 0.20
			_place = Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z)
			_turned -= by.speed * dt / R
			_yaw = by.yaw
			_tilt = 0.07 * sin(by.beat * 5.3)
			Sfx.hold("hoop", "roll", _place, 0.22 * clampf(by.speed / 2.0, 0.0, 1.0))
		"coasts":
			_t += dt
			_fast = move_toward(_fast, 0.0, dt * 1.1)
			_turned -= _fast * dt / R
			_yaw += _to * -dt * 2.6 * _t                                    # rounder and rounder, and down
			_place += Body.dir(_yaw) * _fast * dt
			_place.y = Clearing.high(Vector2(_place.x, _place.z))
			_tilt = _to * minf(PI / 2, 0.10 * _t + 0.55 * _t * _t)
			_rings -= dt
			if absf(_tilt) > 1.1 and _rings <= 0.0:
				_rings = 0.10
				Sfx.play("iron", _place, 0.25, 1.3)
			if absf(_tilt) >= PI / 2:
				how = "lies"
				Sfx.play("iron", _place, 0.6, 1.1)
		"held":
			return
	hoop.global_transform = _stands()


func _stands() -> Transform3D:
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, -_tilt)
	return Transform3D(b * Basis(Vector3.RIGHT, _turned), _place + b * Vector3(0, R, 0) + Vector3(0, 0.017 * absf(sin(_tilt)), 0))


## somebody picks it up: from how it lies to upright before its feet
func stands_up(k: Kid, share: float) -> void:
	how = "held"
	_tilt = signf(_tilt) * lerpf(PI / 2, 0.0, share)
	hoop.global_transform = _stands()
	by = k


class Kid extends Neighbour:
	var chase: Chase
	var me := 0
	var waits := false                     # it stands ready for the next round

	func dress(figure: Skeleton3D, kind_: String) -> void:
		super(figure, kind_)
		tired = 0.2
		hurry = 1.0

	func _goes_with(who: Villager) -> bool:
		return who == chase.both[1 - me]

	func _drives_it(n: float) -> bool:
		return posmod(int(n), 2) == me

	func _is_there_already() -> void:
		if not visible and chase.both[1 - me].visible:                      # the other one is still in sight: it stays with it
			return
		chase.begins()
		var w := chase.now()
		var d := chase.half() * w.x + (w.y * SPEED if w.y < chase.runs() - 2.0 else chase.half())      # the last steps nobody runs any more
		if not _drives_it(w.x):
			d -= 1.5
		var p := chase.at(d)
		var left := chase.runs() + PAUSE - w.y
		if left < SOON and not _drives_it(w.x):                             # the next one begins at once: the pat is over, and it has the hoop
			p = chase.at(chase.half() * (w.x + 1.0) + 0.3)
		stand_at(p, Body.yaw_to(chase.at(d + 0.4) - p))
		if _drives_it(w.x):
			chase.lies_at(chase.at(d + 0.8))
			if w.y < chase.runs() - 2.0:                                    # in the middle of it: it has the hoop already
				chase.stands_up(self, 1.0)
			elif left < SOON:
				chase.stands_up(chase.both[1 - me], 1.0)

	## leaves everything as it is
	func starts_over() -> void:
		if inside or not _is_day():
			return
		stop()
		if is_down():
			unkneel(0.4)
		lean = Vector3.ZERO
		tilt = Vector3.ZERO
		breath = 1.0
		hands_free(0.4)
		_dark()
		_live()

	func new_run() -> int:
		led = Callable()
		busy = false
		waits = false
		return super()

	## in the morning, or after something kept one of them: not across the houses after the clock, but to where a round begins, and wait there
	func _gathers(run: int) -> void:
		var g := chase.gathers()
		var from := chase.half() * g
		var start := chase.at(from - (0.6 if g == me else 1.8))
		led = func() -> float: return minf(2.2, 0.5 + left_to_go() * 1.5)
		if g == me and chase.how == "lies" and chase._place.distance_to(start) > 3.0:
			if _unseen(chase._place) and _unseen(start):
				chase.lies_at(chase.at(from))
			else:
				if not await _picks_up(run): return
				chase.drives(self)
				hands[0].go(_at_hoop, 0.3)
				walk(way_to(start))
				var there := await _until(func() -> bool: return left_to_go() < 0.7 or chase.playing, run)
				if chase.by == self:
					chase.lets_go()
				if not there: return
				hangs(0, 0.4)
		walk(way_to(start), Body.yaw_to(chase.at(from + 1.0) - start))
		if not await _until(func() -> bool: return not walking() or chase.playing or not _is_day(), run): return
		led = Callable()
		if g == me and not chase.playing:
			if not await _until(func() -> bool: return chase.how == "lies" or chase.playing or not _is_day(), run): return
			if chase.how == "lies" and not await _picks_up(run): return
		waits = true
		await _until(func() -> bool: return chase.playing or not _is_day(), run)
		waits = false

	func _day(run: int) -> void:
		if not chase.playing:
			await _gathers(run)
			return
		var w := chase.now()
		if spot.distance_to(chase.at(chase.half() * w.x + minf(w.y * SPEED, chase.half()))) > TOO_FAR:
			chase.stops()
			return
		var mine_ := _drives_it(w.x)
		close = Vector2(0.95, 0.3)
		if w.y < chase.runs() - 2.0:
			busy = true
			see(null)
			if mine_:
				if chase.how != "rolls" and not await _picks_up(run): return
				if not await _drives(w.x, run): return
			else:
				if not await _is_after_it(w.x, run): return
			busy = false
		if chase.now().x != w.x: return
		if mine_:
			await _is_caught(w.x, run)
		else:
			await _caught(w.x, run)

	## how far round it is itself, in the half `n`: that is where it goes on, however far ahead the clock is
	func _here(n: float) -> float:
		var from := chase.half() * n
		var d := fposmod(chase.way.get_closest_offset(Vector3(spot.x, 0, spot.z)) - from, chase.way.get_baked_length())
		return from + (0.0 if d > chase.half() * 1.5 else minf(d, chase.half()))

	func _left(n: float) -> float:
		var w := chase.now()
		return (chase.runs() - w.y) * SPEED if w.x == n else 0.0

	## with the hoop, exactly as fast as the clock says
	func _drives(n: float, run: int) -> bool:
		chase.drives(self)
		hands[0].go(_at_hoop, 0.3)
		var end := chase.half() * (n + 1.0)
		walk(chase.from_to(_here(n) + 1.5, end))
		led = func() -> float: return clampf(SPEED + (left_to_go() - _left(n)) * 0.8, 0.5, 3.6)
		if not await _until(func() -> bool: return left_to_go() < 0.7, run):
			chase.lets_go()
			return false
		led = Callable()
		chase.lets_go()
		hangs(0, 0.4)
		return await _arrived(run)

	## the stick on the back of the hoop, low
	func _at_hoop() -> Transform3D:
		var top_ := arm_root(0) + Vector3(0.06, -0.62, -0.62).normalized() * puppet.arm_length() * 0.80
		var to := mine(chase._place + Vector3(0, R * 1.45, 0)) + Vector3(0, 0.03 * sin(beat * 14.0), R * 0.85)
		var y := (to - top_).normalized()
		return fist(0, lying(top_, y, Vector3(0, -1, 0.2)))

	func _is_after_it(n: float, run: int) -> bool:
		var other := chase.both[1 - me]
		if not await _until(func() -> bool: return chase.how == "rolls" or chase.now().x != n, run): return false
		var end := chase.half() * (n + 1.0)
		walk(chase.from_to(_here(n) + 1.0, end - 0.62))
		led = func() -> float:
			if not other.walking():
				return 1.6
			var gap := other.spot.distance_to(spot)
			if _here(n) > other._here(n):                               # it got in front: slower, not faster, or it runs away all alone
				gap = -gap
			var want := lerpf(0.75, 1.5 + 0.5 * sin(Villager.clock() * 0.9), smoothstep(2.0, 12.0, _left(n)))
			return clampf(other.speed + (gap - want) * 1.6, 0.0, 3.8)
		hands[1].go(_grabs, 0.4)
		see(func() -> Vector3: return other.global_position + Vector3(0, 0.8, 0))
		if not await _arrived(run): return false
		led = Callable()
		return true

	## one arm out for the other one's hood
	func _grabs() -> Transform3D:
		var a := 0.12 * sin(beat * 9.0)
		return grip(1, arm_root(1) + Vector3(-0.10, 0.05 + a, -1).normalized() * puppet.arm_length() * 0.90, Vector3(0, 0.2 + a, -1), Vector3(0, -1, -0.2))

	## it was the last one with the hoop: out of breath, a pat on its hood
	func _is_caught(n: float, run: int) -> void:
		var other := chase.both[1 - me]
		see(func() -> Vector3: return chase._place)
		if not await rest(1.0, run): return
		for s in 2:
			hands[s].go(on_bent_knee.bind(s), 0.5)
		lean = Vector3(0.42, 0, 0)
		breath = 4.0
		if not await rest(2.0, run): return
		lean = Vector3.ZERO
		hands_free(0.5)
		close = Vector2(0.95, 0.3)
		_show("delighted")
		see(func() -> Vector3: return other.global_position + Vector3(0, 0.8, 0))
		want_yaw = Body.yaw_to(other.spot - spot)
		breath = 2.0
		if not await rest(0.5, run): return
		for i in 2:
			jump(0.07)
			if not await rest(0.6, run): return
		breath = 1.0
		await _until(func() -> bool: return chase.now().x != n or not _is_day(), run)
		_dark()

	func on_bent_knee(s: int) -> Transform3D:
		var k: float = Puppet.SIGN[s]
		return grip(s, puppet.joint("knee_" + Puppet.SIDES[s]) + Vector3(k * 0.02, 0.13, -0.05), Vector3(-k * 0.2, -0.9, -0.35), Vector3(0, -0.3, 1))

	## got it! The hoop is its own now
	func _caught(n: float, run: int) -> void:
		var other := chase.both[1 - me]
		if chase.how == "held" and chase.by == self:
			await _until(func() -> bool: return chase.now().x != n or not _is_day(), run)
			return
		hands[1].go(func() -> Transform3D:
			var top_ := mine(other.global_transform * (other.puppet.joint("head") + Vector3(0, float(Figure.of(other.kind, "top")) * 0.72, 0)))
			var from := arm_root(1)
			top_ = from + (top_ - from).limit_length(puppet.arm_length() * 0.97)
			return grip(1, top_ + Vector3(0, 0.05 + pat, 0), Vector3(0.1, -0.1, -1), Vector3(0, -1, 0)), 0.3, Vector3(0, 0.10, 0))
		if not await rest(0.35, run): return
		for i in 2:
			pat = 0.07
			if not await rest(0.16, run): return
			pat = 0.0
			other.hiccup(0.3)
			_hear("soft", hands[1].now.origin, 0.4)
			if not await rest(0.16, run): return
		_show("delighted")
		hangs(1, 0.4)
		jump(0.10)
		if not await rest(0.8, run): return
		_dark()
		if not await _until(func() -> bool: return chase.how == "lies", run): return
		if not await _picks_up(run): return
		_show("pleased")
		await _until(func() -> bool: return chase.now().x != n or not _is_day(), run)
		_dark()

	func _picks_up(run: int) -> bool:
		if chase.how == "held" and chase.by == self:
			if Vector2(spot.x - chase._place.x, spot.z - chase._place.z).length() < 1.5 or not visible:
				return true
			chase.how = "lies"
		var to := chase._place
		var d := to - spot
		d.y = 0.0
		var ahead := Body.yaw_to(chase.at(chase.way.get_closest_offset(Vector3(to.x, 0, to.z)) + 1.0) - Vector3(to.x, 0, to.z))
		var beside := Vector3(to.x, 0, to.z) - Body.dir(ahead) * 0.55 - Basis(Vector3.UP, ahead).x * 0.20
		walk([beside] if d.length() < 3.0 else way_to(beside), ahead)
		see(func() -> Vector3: return chase._place)
		if not await _arrived(run): return false
		chase._yaw = yaw
		kneel(0.45)
		hands[1].go(_on_rim, 0.45)
		close = Vector2(0.95, 0.2)
		if not await _until(func() -> bool: return kneeling >= 1.0, run): return false
		if not await rest(0.15, run): return false
		close = Vector2(0.95, 0.85)
		unkneel(0.5)
		var t := 0.0
		while t < 1.0:
			t = minf(1.0, t + get_process_delta_time() / 0.5)
			chase.stands_up(self, t * t * (3.0 - 2.0 * t))
			await get_tree().process_frame
			if not is_inside_tree() or run != _run: 
				chase.how = "lies"
				return false
		_hear("iron", hands[1].now.origin, 0.3)
		see(null)
		return true

	func _on_rim() -> Transform3D:
		var rim := chase.hoop.global_transform.origin
		var b := Basis(Vector3.UP, chase._yaw) * Basis(Vector3.BACK, -chase._tilt)
		rim = mine(rim + b * Vector3(0, R, 0))
		return grip(1, rim + Vector3(-0.02, 0.06, 0.04), Vector3(0.3, -0.7, -0.6), Vector3(0.5, -0.7, 0.2))
