extends HandJob
## Everything one does with a fishing rod in the hands. Pull down: the rod goes back over your shoulder. Flick it forward: the hood
## flies out over the water. Then wait. When the float goes under, pull. Pull, let go, pull again, and lean the rod against the side
## the fish swims to: that tires it. The rod itself knows what line and fish do; here is only how a hand moves it.

const REST := [0.75, 0.40, 0.34, 0.62, 1.02]                  # how high it points in each state of the rod, radians
const LAND := 0.12                 # and on dry land: nearly level, so it goes under the roof of the cart
const BACK := 2.15
const LEANS := 0.95
const LOOKS := 1.5               # seconds

var rod: FishingRod
var _up := 0.75
var _side := 0.0
var _most := 0.0                 # how far back it was in this press
var _fast := 0.0                 # how fast it comes forward, radians a second
var _best := 0.0
var _hard := 0.0                 # 0..1 the throw, at least
var _swing := 0.0                # seconds of the throw that are left
var _to := Vector3.INF           # where the hood is meant to go
var _look := Vector3.ZERO
var _dir := Vector3.FORWARD
var _title := ""


func title() -> String:
	return _title


func motion() -> String:
	match _title:
		"cast", "swing": return "fro"
		"pull": return "down" if rod and (rod.state == FishingRod.FISH or rod.bite > 0.0) else ""      # not while nothing bites
	return ""


func fits(held: Item, hit: Dictionary) -> Item:
	rod = held as FishingRod
	if rod == null or rod.fishing == null or rod.fishing.shoal == null:
		return null
	match rod.state:
		FishingRod.AIR: _title = "cast" if water_ahead(rod) != Vector3.INF else "swing"
		FishingRod.UP:
			_title = "swing"
			_drop = _drop_at(hit)
			if _drop:
				_title = "drop"
		_: _title = "pull"
	return rod


## what a click does with the fish on the line: into the bucket, on the ground, or back into the water. [where, the bucket]
func _drop_at(hit: Dictionary) -> Array:
	var c := f.cook
	if hit:
		var v: Item = hit.collider if hit.collider is Bucket else c.kitchen.vessel_at(hit.position, rod, 0.12)
		if v and rod.fishing.takes_fish(v, rod.catch):
			return [Vector3(v.global_position.x, c.kitchen.rim_of(v) + 0.05, v.global_position.z), v]
		if hit.normal.y > 0.6 and not hit.collider is Item and c.head.distance_to(hit.position) < 3.0:
			return [hit.position + Vector3.UP * 0.12, null]
	return []


var _drop := []
var on_land := false             # carried about where there is no water, said anew in every frame


## where one looks on the water, or INF
func water_ahead(with: FishingRod) -> Vector3:
	var c := f.cook
	var n := c.camera.project_ray_normal(f.at)
	var far := 5.5
	if n.y < -0.02:
		far = clampf((with.fishing.level - c.head.y) / n.y, 3.0, 7.5)
	var flat := Vector3(n.x, 0, n.z).normalized()
	for d: float in [far, 4.0, 5.0, 3.2, 6.0, 7.0]:
		var p := Vector3(c.place.x, 0, c.place.y) + flat * d
		if with.fishing.water_at(p) > -INF:
			return Vector3(p.x, with.fishing.level, p.z)
	return Vector3.INF


## one has to look around with a rod in the hands too: only a fish on the line takes the whole finger
func glass() -> String:
	if rod == null or rod.state == FishingRod.FISH:
		return "hand"
	return "pull" if rod.state == FishingRod.WATER or rod.state == FishingRod.AIR and water_ahead(rod) != Vector3.INF else "look"


func hover(dt: float) -> Variant:
	if rod == null:
		return null
	rod.pulled = false
	if rod.state != FishingRod.UP:
		_drop = []
	var rest: float = LAND if on_land else REST[rod.state]
	on_land = false
	if _swing > 0.0:
		_throwing(dt)
	else:
		_up = move_toward(_up, rest, dt * (3.4 if _up > rest else 2.0))
	var to := 0.0
	rod.over = _drop[0] if rod.state == FishingRod.UP and _drop and _drop[1] else Vector3.INF
	if rod.over != Vector3.INF:                              # the fish waits right above the bucket, where you see it
		to = _off(rod.over)
		var far := Vector2(rod.over.x, rod.over.z).distance_to(f.cook.place)
		_up = move_toward(_up, acos(clampf((far - 0.40) / FishingRod.LONG, 0.2, 0.96)), dt * 3.0)
	if rod.state in [FishingRod.WATER, FishingRod.FISH, FishingRod.FLY]:      # its tip stays over the line, as far as your arms go
		to = _off(rod.line.end)
	_side = move_toward(_side, clampf(to, -LEANS, LEANS), dt * 2.2)
	return _pose()


## how far this place is to your right, radians
func _off(p: Vector3) -> float:
	var d := f.cook.facing().inverse() * (p - f.cook.head)
	return atan2(d.x, -d.z)


func begin(_on: Item, _at: Vector3) -> void:
	_most = _up
	_fast = 0.0
	_best = 0.0
	_to = water_ahead(rod) if rod.state == FishingRod.AIR else Vector3.INF
	var n := f.cook.camera.project_ray_normal(f.at)
	_dir = Vector3(n.x, 0, n.z).normalized()
	_look = _to if _to != Vector3.INF else f.cook.head + n * 4.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	rod.pulled = true
	_up = clampf(_up + drag.y * 3.0, 0.02, BACK)
	_side = clampf(_side + drag.x * 1.9, -LEANS, LEANS)
	_most = maxf(_most, _up)
	_fast = lerpf(_fast, -drag.y * 3.0 / maxf(dt, 0.001), 1.0 - exp(-30.0 * dt))
	_best = maxf(_best, _fast)
	if _swing > 0.0:
		_throwing(dt)
	elif rod.state == FishingRod.AIR and _to != Vector3.INF and _most > 1.15 and _best > 2.2 and _up < _most - 0.35:
		_start_throw(0.0)
	match rod.state:
		FishingRod.WATER: _look = _look.lerp(rod.line.end, 1.0 - exp(-4.0 * dt))
		FishingRod.FISH:                                     # never straight down between your feet: the last pull goes upwards
			var to := rod.line.end.lerp(rod.line.at[0], 0.30)
			var flat := Vector2(to.x - f.cook.head.x, to.z - f.cook.head.z).length()
			to.y = maxf(to.y, f.cook.head.y - flat * 0.75)
			_look = _look.lerp(to, 1.0 - exp(-4.0 * dt))
		FishingRod.UP:                                       # the rod comes down in front of you, and one looks at what one has got
			if rod.up_for < LOOKS:
				_up = move_toward(_up, REST[FishingRod.UP], dt * 3.0)
				_side = move_toward(_side, 0.0, dt * 1.5)
			var it := rod.line.at[FishLine.N - 1]
			it.y = clampf(it.y, f.cook.head.y - 1.0, f.cook.head.y + 0.25)
			_look = _look.lerp(it, 1.0 - exp(-5.0 * dt))
	return _pose()


func _start_throw(hard: float) -> void:
	_hard = hard
	_swing = 0.55
	_most = 0.0


## how hard the flick was says how far it flies
func _aim(hard: float) -> void:
	var far := lerpf(3.4, 7.4, hard)
	var from := Vector3(f.cook.place.x, 0, f.cook.place.y)
	for d: float in [far, far - 0.6, far + 0.6, far - 1.2, far + 1.2, far - 2.0, far + 2.0]:
		var p := from + _dir * d
		_to = Vector3(p.x, rod.fishing.level, p.z)
		if rod.fishing.water_at(_to) > -INF:
			break


## the rod comes forward by itself now, and the hood leaves when the tip is on its way
func _throwing(dt: float) -> void:
	_swing -= dt
	_up = move_toward(_up, 0.22, dt * 9.0)
	var now := asin(clampf(-rod.global_basis.z.y, -1.0, 1.0))
	if rod.state == FishingRod.AIR and (now < 1.0 and rod.global_basis.y.y > 0.0 or _swing <= 0.0):
		_aim(maxf(_hard, clampf((_best - 3.0) / 13.0, 0.0, 1.0)))
		rod.cast(_to)


func _pose() -> Transform3D:
	var c := f.cook
	var s := c.facing()
	var high := smoothstep(0.6, 1.9, _up)
	var hand := Vector3(0.21, -0.44, -0.40).lerp(Vector3(0.31, -0.46, -0.34), high)
	hand.x += _side * 0.10
	var b := s * Basis(Vector3.UP, 0.04 - _side - 0.12 * high) * Basis(Vector3.RIGHT, _up)
	return Transform3D(b, c.head + s * hand)


## the same way you look, but close, so you don't bend down to the water
func work_at() -> Vector3:
	var d := _look - f.cook.head
	return f.cook.head + d * minf(1.0, 0.7 / maxf(absf(d.y), 0.01))


func near() -> float:
	return FishingRod.upright(f, work_at())


## let go with the rod far back: that throws it too
func end(moved: float, seconds: float) -> void:
	if rod and rod.state == FishingRod.UP and _drop and seconds < 0.35 and moved < 0.06:
		rod.drop(_drop[0], _drop[1])
		return
	if rod and _swing <= 0.0 and rod.state == FishingRod.AIR and _to != Vector3.INF and _most > 1.25 and _up > 1.0:
		_start_throw(clampf((_most - 1.2) / (BACK - 1.2), 0.0, 1.0) * 0.75)


func busy() -> bool:
	return rod != null and f.hand().held == rod and (_swing > 0.0 or rod.state == FishingRod.UP and rod.up_for < LOOKS)      # and one looks at what one has got
