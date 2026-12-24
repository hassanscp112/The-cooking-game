class_name FishingRod
extends Item
## A hazel rod: it bends, and a line hangs from its tip with a float and a little felt hood for the fish to put its head in.
## Nothing here knows of a mouse: it only feels where its tip is and how fast it goes, so a VR controller can do all of it too.
## Whoever holds it works out what the line and the fish on it do; the others are told, see Fishing.

const LONG := 2.05               # hand to tip; the same in tools/art/fishing.py and rod.gdshader
const SHORT := 0.62              # so much line hangs from the tip while nothing is going on
const DROP := 0.42               # from the hood up to the float
const LOOP := Vector3(0.033, -0.050, -0.206)      # where the line is tied to the hood
const NEAR := 1.15               # and to so much it is taken in when a fish hangs on it

enum { AIR, FLY, WATER, FISH, UP }
var state := AIR
var bait := ""
var fishing: Fishing
var line := FishLine.new()
var bob: MeshInstance3D
var hood: MeshInstance3D
var tint := Color("a0523c")
var float_at := Vector3.ZERO     # on the water
var bite := 0.0                  # seconds left to pull
var lonely := 0.0               # seconds the hood lies out there without a fish; the host counts
var number := -1                 # of the fish that is at it, in the shoal
var fish_at := Vector3.ZERO
var fish_v := Vector3.ZERO
var fresh := 1.0                 # how much strength the fish has left
var slip := 0.0                  # at 1 the hood comes off its head
var pull := 0.0                  # 0..1 how hard the line pulls
var catch: Catch                 # what hangs on it

var _bend := Vector3.ZERO        # how far the tip is off the straight line, in the world
var _bend_v := Vector3.ZERO
var _stiff := Vector3.INF        # where the tip would be if it were an iron bar
var _slow := 0.0                 # how far the float was a moment ago
var _t := 0.0
var _from := Vector3.ZERO
var _throw := Vector3.ZERO
var _way := 0.0                  # seconds in the air
var _dip := Vector2.ZERO         # the float: how deep it is, and how fast that changes
var _lean := Vector2.ZERO        # and how it leans
var _turn := 0.0                 # seconds until the fish thinks of another way to go
var _run := Vector3.ZERO
var _tug := 0.0
var _shake := 0.0


func _dress() -> void:
	super()
	var m := ShaderMaterial.new()
	m.shader = preload("res://fishing/rod.gdshader")
	m.set_shader_parameter("paint", load("res://fishing/art/tackle.png"))
	skin.material_override = m
	skin.extra_cull_margin = 1.0
	add_child(line)
	bob = _piece("Float")
	hood = _piece("Hood_Open")


func _piece(what: String) -> MeshInstance3D:
	var n := Paint.part(card.file, what)
	n.material_override = Catch.felt(tint) if what != "Float" else Catch.felt(Color.WHITE)
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


## the right hand carries it, the left one holds its end down by your belly
func easy_grip(side: float, near: Vector3, arm: Vector3, _at := global_transform) -> Transform3D:
	return grip_for(side, near, arm)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return grip_for(side, was.origin, arm)


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return Grips._place(card.grips[0 if side > 0 else 1], side, near, arm)


## it bends, so its tip is not where the wood points
func tip(t := drawn()) -> Vector3:
	var p := t.basis.inverse() * _bend
	return t * Vector3(p.x, p.y, -LONG + (p.x * p.x + p.y * p.y) * 0.30)


func _process(dt: float) -> void:
	if fishing == null or dt <= 0.0:
		return
	var t := drawn()
	var stiff := t * Vector3(0, 0, -LONG)
	if _stiff == Vector3.INF or stiff.distance_to(_stiff) > 2.5:
		_stiff = stiff
		_bend = Vector3.ZERO
		_bend_v = Vector3.ZERO
		line.long = SHORT
		line.lay(stiff)
	var v := (stiff - _stiff) / dt
	_stiff = stiff
	_flex(dt, t, v)
	var p := tip(t)
	_shake = move_toward(_shake, 0.0, dt * 3.0)
	if mine():
		if holders.is_empty() and state != AIR:
			drop_all()
		match state:
			AIR: _hang(dt)
			FLY: _fly(dt, p)
			WATER: _wait(dt, p)
			FISH: _fight(dt, p)
			UP: _carry_fish(dt)
	else:
		_watch(dt, p)
	var low := fishing.low_at(line.at[FishLine.N - 1])
	line.step(dt, p, low + 0.012 if state != UP else -INF)
	_show(dt)


## the wood: a soft spring that swings on a little
func _flex(dt: float, t: Transform3D, v: Vector3) -> void:
	var want := -v.limit_length(9.0) * 0.040
	if state == FISH:
		want += (fish_at - _stiff).normalized() * 0.80 * pull
		want += Vector3.UP * sin(Time.get_ticks_msec() * 0.075) * 0.05 * smoothstep(0.35, 0.9, slip)      # it trembles before the hood slips
	elif state == UP and catch:
		want += Vector3.DOWN * clampf(0.10 + catch.mass * 0.18, 0.0, 0.62)
	want = want.limit_length(0.95)
	var h := minf(dt, 0.033)
	for i in 2:
		_bend_v += ((want - _bend) * 190.0 - _bend_v * 9.5) * h * 0.5
		_bend += _bend_v * h * 0.5
	(skin.material_override as ShaderMaterial).set_shader_parameter("pull", t.basis.inverse() * _bend)


# ---------------------------------------------------------------- whoever holds it

func _hang(dt: float) -> void:
	line.led = false
	line.end_w = 0.12
	line.long = move_toward(line.long, SHORT, dt * 5.5)
	pull = 0.0


## the hood flies to this place
func cast(to: Vector3) -> void:
	if state != AIR:
		return
	_from = line.at[FishLine.N - 1]
	_way = 0.42 + _from.distance_to(to) * 0.055
	_throw = (to - _from) / _way + Vector3.UP * 4.9 * _way
	_t = 0.0
	state = FLY
	Sfx.play("puff", _from, 0.35, 1.5)


func _fly(dt: float, p: Vector3) -> void:
	_t = minf(_t + dt, _way)
	line.led = true
	line.end = _from + _throw * _t + Vector3.DOWN * 4.9 * _t * _t
	line.long = maxf(line.long, p.distance_to(line.end) * 1.03)
	if _t < _way:
		return
	var level := fishing.water_at(line.end)
	if level == -INF:                                        # on the grass: nothing lives there
		state = AIR
		line.led = false
		kitchen.knock(self, "soft", 0.3)
		return
	state = WATER
	float_at = Vector3(line.end.x, level, line.end.z)
	_dip = Vector2(-0.10, -0.5)
	_slow = p.distance_to(float_at)
	line.long = _slow + 0.30
	bite = 0.0
	number = -1
	fishing.touch(float_at, 0.7)
	Sfx.play("plop", float_at, 0.8)
	fishing.landed(self)


func _wait(dt: float, p: Vector3) -> void:
	line.led = true
	var d := p.distance_to(float_at)
	if d > line.long:                                        # it comes along over the water
		var to := Vector3(p.x - float_at.x, 0, p.z - float_at.z)
		var go := to.normalized() * minf((d - line.long) * 1.2, 3.0 * dt)
		var on := float_at + go
		if fishing.water_at(on) == -INF:
			come_back()
			return
		float_at = on
		_lean = Vector2(go.x, go.z).normalized() * 0.5
	var away := d - _slow
	_slow = lerpf(_slow, d, 1.0 - exp(-3.2 * dt))
	_tug = maxf(0.0, _tug - dt)
	bite = maxf(0.0, bite - dt)
	if away > 0.34:
		_strike()
	elif away > 0.09 and _tug <= 0.0:                        # a little tug: what is down there gets curious
		_tug = 0.7
		_dip.y -= 0.35
		fishing.touch(float_at, 0.25)
		fishing.tugged(self)
	line.end = float_at + Vector3.UP * (0.02 + _dip.x)


func _strike() -> void:
	if bite <= 0.0 or number < 0:
		fishing.missed(self)
		come_back()
		return
	state = FISH
	bite = 0.0
	fresh = 1.0
	slip = 0.0
	fish_at = float_at + Vector3.DOWN * 0.12
	fish_v = Vector3.ZERO
	_turn = 0.0
	line.long = line.at[0].distance_to(fish_at) - 0.3
	fishing.touch(float_at, 1.0)
	Sfx.play("splash", float_at, 0.8)
	Sfx.buzz(40)
	fishing.hooked(self)


## the hood comes out of the water and back to the rod
func come_back() -> void:
	if state == WATER:
		fishing.touch(float_at, 0.5)
		Sfx.play("drip", float_at, 0.7)
	state = AIR
	number = -1
	line.led = false
	line.end_w = 0.12
	line.push(Vector3.UP * 2.5)


## the hood slips off its head
func lose() -> void:
	Sfx.play("plop", fish_at, 1.0, 0.7)
	fishing.touch(fish_at, 1.0)
	fishing.got_away(self)
	state = AIR
	number = -1
	line.led = false
	line.end_w = 0.12
	line.push((line.at[0] - fish_at).normalized() * 6.0 + Vector3.UP * 2.0)


## nobody holds it any more
func drop_all() -> void:
	if state == FISH:
		lose()
	elif state == UP and catch:
		unhook()
	else:
		come_back()


const PUSH := [3.2, 4.6, 5.4, 6.4]                           # small, middle, big, the old carp
const TOW := [11.0, 8.6, 7.4, 4.2]
const LASTS := [3.0, 7.0, 13.0, 30.0]


func _fight(dt: float, p: Vector3) -> void:
	var size := fishing.shoal.size_of(number)
	var level := fishing.water_at(fish_at)
	var to := fish_at - p
	var far := to.length()
	var strain := far - line.long
	if strain < 0.0:                                         # slack: your left hand takes it in
		line.long = maxf(NEAR, move_toward(line.long, far, dt * 1.7))
	elif strain > 0.75:                                      # too hard: it runs out through your fingers
		line.long += (strain - 0.75) * (1.0 - exp(-14.0 * dt))
	elif fresh < 0.3:                                        # it is tired: hold the rod up, and hand over hand it comes in
		line.long = maxf(NEAR, line.long - dt * 0.75)
	pull = clampf(strain / 0.75, 0.0, 1.0)
	var out := Vector3(to.x, 0, to.z).normalized()
	_turn -= dt
	if _turn <= 0.0:
		_turn = randf_range(0.7, 1.7)
		_run = out.rotated(Vector3.UP, randf_range(0.25, 1.25) * (1.0 if randf() < 0.5 else -1.0)) * randf_range(0.6, 1.0)
		if fresh > 0.3:
			fishing.touch(fish_at, 0.8)
			Sfx.play("splash", fish_at, 0.35, randf_range(0.9, 1.2))
	var strong := 0.15 + 0.85 * fresh
	fish_v += (_run * PUSH[size] * strong - out * pull * TOW[size] - fish_v * 2.6) * dt
	var on := fish_at + fish_v * dt
	if fishing.water_at(on) == -INF:
		fish_v = -out * 0.6 if fishing.water_at(fish_at - out * 0.1) > -INF else Vector3.ZERO
		_turn = 0.0
	else:
		fish_at = on
	if level > -INF:
		fish_at.y = level - 0.12 * fresh - 0.02
	# leaning the rod against the side it swims to tires it more than pulling straight
	var side := out.cross(Vector3.UP)
	var against := clampf(-(p - _hand()).dot(side) * signf(_run.dot(side)) * 0.8, 0.0, 1.0)
	fresh = maxf(0.0, fresh - dt * (0.10 + 0.75 * pull + 0.55 * against * minf(1.0, pull * 3.0)) / LASTS[size])
	var hold := 0.52 + 0.45 * (1.0 - fresh)
	slip = clampf(slip + (dt * (pull - hold) * (0.35 + fresh) * 1.5 if pull > hold else -dt * 0.55), 0.0, 1.0)
	line.led = true
	line.end = fish_at
	if slip >= 1.0:
		lose()
	elif fresh < 0.30 and level > -INF and p.y - level > line.long + 0.10 and Vector2(to.x, to.z).length() < 1.6:
		_lift(size)


func _hand() -> Vector3:
	return drawn().origin


func _lift(size: int) -> void:
	state = UP
	Sfx.play("splash", fish_at, 1.0)
	fishing.touch(fish_at, 1.0)
	line.led = false
	line.end_w = 0.02
	line.push(Vector3.UP * 1.5)
	fishing.lifted(self, size)


func _carry_fish(dt: float) -> void:
	if catch == null or not is_instance_valid(catch) or catch.inside != self:
		catch = null
		come_back()
		return
	line.led = false
	line.end_w = 0.02
	line.long = move_toward(line.long, NEAR, dt * 1.4)
	catch.wriggle(line, dt)


## its cargo hangs on the line
func follow(dt: float) -> void:
	global_transform = wanted().orthonormalized()
	if state != UP:
		super(dt)


func unhook() -> void:
	var c := catch
	catch = null
	come_back()
	if c and is_instance_valid(c) and c.inside == self:
		cargo.erase(c)
		c.inside = null
		c.settle()
		c.reset_physics_interpolation()
		c.fly(line.speed().limit_length(5.0), Vector3.ZERO)
		kitchen.fell_out(c)


## what the fish does down there, from the host
func heard(what: String, i: int, x: float) -> void:
	if state != WATER:
		return
	match what:
		"nose":
			bump(x)
			fishing.touch(float_at, 0.3)
			Sfx.play("drip", float_at, 0.35, 0.8)
		"bite":
			number = i
			bite = x
			_dip.y -= 1.2
			fishing.touch(float_at, 0.8)
			Sfx.play("plop", float_at, 0.7, 0.75)
			Sfx.buzz(25)
		"eaten":
			bite = 0.0
			number = -1
			bait = ""
			bump(-0.8)
			fishing.touch(float_at, 0.4)
			Sfx.play("drip", float_at, 0.6)


## dropped somewhere it hops home to its stand, see Item, and leans there again
func _physics_process(dt: float) -> void:
	super(dt)
	if not shelved and holders.is_empty() and mine() and global_position.distance_to(home.origin) < 0.25:
		global_transform = home
		shelve(true)


# ---------------------------------------------------------------- everybody else

func _watch(_dt: float, _p: Vector3) -> void:
	pass


# ---------------------------------------------------------------- what one sees

## the float is knocked from below, or goes under
func bump(hard: float) -> void:
	_dip.y -= hard
	_lean += Vector2.from_angle(randf() * TAU) * hard * 0.5


func _show(dt: float) -> void:
	line.show_it()
	var last := FishLine.N - 1
	var h := minf(dt, 0.033)
	var deep := -0.24 if state == WATER and bite > 0.0 else 0.0
	_dip.y += ((deep - _dip.x) * (150.0 if deep == 0.0 else 60.0) - _dip.y * 7.0) * h
	_dip.x += _dip.y * h
	_lean *= exp(-2.5 * h)
	if state == WATER:
		var b := sin(Time.get_ticks_msec() * 0.0021) * 0.006
		var up := Vector3(_lean.x + b * 6.0, 1.0, _lean.y + b * 3.0).normalized()
		bob.global_transform = Transform3D(_upright(up), float_at + Vector3.UP * (_dip.x + b))
		bob.visible = _dip.x > -0.15
		hood.visible = false
		return
	bob.visible = true
	var x := clampf(1.0 - DROP / maxf(line.long, DROP), 0.0, 1.0) * last
	var i := mini(int(x), last - 1)
	var on := line.at[i].lerp(line.at[i + 1], x - i)
	var down := (line.at[i + 1] - line.at[i]).normalized()
	if state == FISH:
		bob.visible = pull > 0.0 or on.y > float_at.y
	bob.global_transform = Transform3D(_upright(-down if down.length() > 0.5 else Vector3.UP), on)
	hood.visible = state in [AIR, FLY]
	if hood.visible:
		var d := (line.at[last] - line.at[last - 1]).normalized()
		var b := _upright(-d if d.length() > 0.5 else Vector3.UP) * Basis(Vector3.RIGHT, PI / 2)      # its tip, -Z, is up
		hood.global_transform = Transform3D(b, line.at[last] - b * LOOP)
	if state == UP and catch:
		catch.hang(line.at[last], (line.at[last - 1] - line.at[last]).normalized(), dt)


static func _upright(up: Vector3) -> Basis:
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, up, x.cross(up))
