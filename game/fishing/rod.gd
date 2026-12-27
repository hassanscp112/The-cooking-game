class_name FishingRod
extends Item
## A hazel rod: it bends, and a line hangs from its tip with a float and a little felt hood for the fish to put its head in.
## Nothing here knows of a mouse: it only feels where its tip is and how fast it goes, so a VR controller can do all of it too.
## Whoever holds it works out what the line and the fish on it do. Each step of it (thrown, bitten, lost ...) is told to everybody
## and happens everywhere alike (the functions called on_...); in between, a few numbers a second say how hard it pulls.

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
var wrap: MeshInstance3D         # the cord a cook has wound round the stick
var wound := 1.0                 # 1: a rod. Less: a stick in its fork that somebody still winds a line round. Under 0: an empty fork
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
var help := 0.0                  # 0..1 how much friends pull along
var crew: Array[int] = []        # who they are: each holds on to the one before, round the waist, the first to whoever has the rod
var pulls := {}                  # how hard each of them pulls, 0..1. Only whoever has the rod is told
var pulled := true               # a cook is pulling at it right now, it doesn't only come back up by itself
var up_for := 0.0                # seconds a fish has been hanging there

var over := Vector3.INF          # the bucket the cook looks at: the fish waits right above it

var _still := 0.0                # seconds it has stood where it is
var _asleep := Transform3D()
var _bend := Vector3.ZERO        # how far the tip is off the straight line, in the world
var _bend_v := Vector3.ZERO
var _stiff := Vector3.INF        # where the tip would be if it were an iron bar
var _tip_v := Vector3.ZERO       # how fast it goes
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
var _creak := 0.0
var _hung := 0.0                 # seconds a tired fish has been right below the tip
var _hit := 0.0                  # seconds until the fish can slap somebody again
var _down := Vector3.ZERO        # where the fish on the line goes down
var _into: Item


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
	wrap = Paint.part(card.file, "Wrap")
	wrap.material_override = Paint.mat("res://fishing/art/tackle.png")
	wrap.position.z = -0.80
	add_child(wrap)
	Mirror.shows(self)
	make(wound)


## how far it is made
func make(much: float) -> void:
	_still = 0.0
	wound = much
	visible = wound >= 0.0
	wrap.visible = own_made and wound > 0.0
	wrap.scale.z = clampf(wound, 0.05, 1.0)
	settle()


var own_made := false            # out of a stick from the forest


func settle() -> void:
	super()
	if wound < 1.0:                                          # the pointer finds the fork, and nobody can take it yet
		collision_layer = 0


func _piece(what: String) -> MeshInstance3D:
	var n := Paint.part(card.file, what)
	n.material_override = Catch.felt(tint) if what != "Float" else Catch.felt(Color.WHITE)
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


## everybody's own hood, so nobody mixes up the floats
func colour(c: Color) -> void:
	tint = c
	hood.material_override = Catch.felt(c)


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
	if wound < 1.0:
		line.visible = false
		bob.visible = false
		hood.visible = false
		return
	line.visible = true
	if state == AIR and holders.is_empty() and global_transform == _asleep:      # it leans in its stand and nothing swings any more
		_still += dt
		if _still > 2.5:
			return
	else:
		_still = 0.0
		_asleep = global_transform
	var t := drawn()
	var stiff := t * Vector3(0, 0, -LONG)
	if _stiff == Vector3.INF or stiff.distance_to(_stiff) > 2.5:
		_stiff = stiff
		_bend = Vector3.ZERO
		_bend_v = Vector3.ZERO
		line.long = SHORT
		line.lay(stiff)
	var v := (stiff - _stiff) / dt
	_tip_v = _tip_v.lerp(v, 1.0 - exp(-18.0 * dt))
	_stiff = stiff
	_flex(dt, t, v)
	var p := tip(t)
	if mine():
		if holders.is_empty() and state != AIR:
			drop_all()
		match state:
			AIR: _hang(dt)
			FLY: _fly(dt, p)
			WATER: _wait(dt, p)
			FISH: _fight(dt, p)
			UP: _carry_fish(dt)
		_tell(dt)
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
	if state == AIR:
		fishing.tell("cast", [id, line.at[FishLine.N - 1], to])


func on_cast(from: Vector3, to: Vector3) -> void:
	if bait == "" and fishing.bowl:
		bait = fishing.bowl.pinch()
	_from = from
	_way = 0.42 + _from.distance_to(to) * 0.055
	_throw = (to - _from) / _way + Vector3.UP * 4.9 * _way
	_t = 0.0
	state = FLY
	number = -1
	bite = 0.0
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
		Sfx.play("soft", line.end, 0.3)
		return
	state = WATER
	float_at = Vector3(line.end.x, level, line.end.z)
	_dip = Vector2(-0.10, -0.5)
	_slow = p.distance_to(float_at)
	line.long = _slow + 0.30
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
			fishing.tell("back", [id, false])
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
		fishing.tell("tug", [id])
	line.end = float_at + Vector3.UP * (0.02 + _dip.x)


func on_tug() -> void:
	_dip.y -= 0.35
	fishing.touch(float_at, 0.25)


func _strike() -> void:
	if bite <= 0.0 or number < 0:
		fishing.tell("back", [id, true])
	else:
		fishing.tell("hook", [id, number])


## the cord closes round its neck
func on_hook(i: int) -> void:
	state = FISH
	number = i
	bite = 0.0
	fresh = 1.0
	slip = 0.0
	_all_go()
	fish_at = float_at + Vector3.DOWN * 0.12
	fish_v = Vector3.ZERO
	_turn = 0.0
	_goes_to = fish_at
	_hung = 0.0
	line.long = line.at[0].distance_to(fish_at) - 0.3
	fishing.touch(float_at, 1.0)
	Sfx.play("dive", float_at, 0.55)
	if held_by_me():
		Sfx.buzz(40)


func held_by_me() -> bool:
	return not holders.is_empty() and holders[0].cook == kitchen.my_cook()


## the hood comes out of the water and back to the rod
func on_back() -> void:
	if state == WATER:
		fishing.touch(float_at, 0.5)
		Sfx.play("drip", float_at, 0.7)
	state = AIR
	number = -1
	bite = 0.0
	line.led = false
	line.end_w = 0.12
	line.push(Vector3.UP * 2.5)


## The little fish on it is gone, and something very big has the line
func on_snatch(i: int) -> void:
	number = i
	fresh = 1.0
	slip = 0.0
	pull = 1.0
	_turn = 0.0
	line.long += 0.6
	for n in 3:
		fishing.touch(fish_at + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7)), 1.0)
	Sfx.play("dive", fish_at, 1.5, 0.55)
	Sfx.play("splash", fish_at, 1.2, 0.6)
	if held_by_me():
		Sfx.buzz(90)


# ---------------------------------------------------------------- friends who pull along

## who stands before this one: the friend they hold on to. A new one goes to the end of the row
func mate_of(who: int) -> Cook:
	var i := crew.find(who)
	if i < 0:
		i = crew.size()
	return kitchen.cooks.get(crew[i - 1]) if i > 0 else holders[0].cook if holders else null


## only on the device of whoever holds the rod
func line_up(who: int, on: bool) -> void:
	var row := crew.duplicate()
	row.erase(who)
	pulls.erase(who)
	if on and state == FISH and holders and holders[0].cook.peer != who:
		row.append(who)
	if row != crew:
		fishing.tell("crew", [id, row])


func on_crew(row: Array) -> void:
	crew.assign(row)


func _all_go() -> void:
	crew.clear()
	pulls.clear()
	help = 0.0


## how much help it has. The giant wants everybody who is there, but not quite so hard from each
func _helped() -> void:
	for who in crew:
		if not kitchen.cooks.has(who):
			line_up(who, false)
			return
	var want := 1.0 + (0.7 * maxf(0.0, kitchen.cooks.size() - 2.0) if fishing.shoal.size_of(number) == Shoal.GIANT else 0.0)
	help = clampf(crew.reduce(func(sum: float, who: int) -> float: return sum + float(pulls.get(who, 0.0)), 0.0) / want, 0.0, 1.0)


## when it suddenly comes loose, whoever pulled hard sits down, one after the other
func _tumble(least: float) -> void:
	var hard := pull > least or not crew.is_empty()
	var row: Array = [holders[0].cook if holders else null]
	for who in crew:
		row.append(kitchen.cooks.get(who))
	for i in row.size():
		if row[i] and hard:
			_falls(row[i], Vector2(fish_at.x, fish_at.z), i * 0.11)
	_all_go()


func _falls(c: Cook, from: Vector2, after: float) -> void:
	if after > 0.0:
		await get_tree().create_timer(after).timeout
		if not is_instance_valid(c):
			return
	c.sit(1.5)
	if c.local:
		c.stride.v += (c.place - from).normalized() * 1.6


## the hood slips off its head
func on_lose() -> void:
	_tumble(0.75 if fishing.shoal.size_of(number) >= 2 else 2.0)      # the little ones are nothing to fall over
	Sfx.play("plop", fish_at, 1.0, 0.7)
	fishing.touch(fish_at, 1.0)
	state = AIR
	number = -1
	pull = 0.0
	line.led = false
	line.end_w = 0.12
	line.push((line.at[0] - fish_at).normalized() * 6.0 + Vector3.UP * 2.0)


## nobody holds it any more
func drop_all() -> void:
	if state == FISH:
		fishing.tell("lose", [id])
	elif state == UP and catch:
		fishing.tell("loose", [id, line.speed().limit_length(3.0)])
	else:
		fishing.tell("back", [id, false])


# small, bunni, carp, the old carp, shabbout, the giant
const PUSH := [3.2, 4.6, 5.4, 6.4, 6.0, 7.0]
const TOW := [11.0, 8.6, 7.4, 4.2, 6.2, 3.9]
const UPWARD := 0.7                                          # so fast the tip has to go up for the last pull, metres a second
const FARTHEST := 11.0                                       # metres of line
const HANGS := 1.3                                           # seconds a tired one has to hang there and come no nearer, then it comes out without a strong pull too
const SLIPPY := [1.0, 1.0, 1.0, 0.7, 0.9, 0.6]               # how easily the cord slips off its head
const LASTS := [3.0, 7.0, 13.0, 30.0, 19.0, 42.0]


func _fight(dt: float, p: Vector3) -> void:
	var size := fishing.shoal.size_of(number)
	var level := fishing.water_at(fish_at)
	_helped()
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
			Sfx.play("swirl", fish_at, 0.6)
	var strong := 0.15 + 0.85 * fresh
	var run := _run - out * maxf(0.0, _run.dot(out)) * smoothstep(FARTHEST - 4.0, FARTHEST, far)      # with so much line behind it, it only goes round you
	fish_v += (run * PUSH[size] * strong - out * pull * (1.0 + 0.8 * help) * TOW[size] - fish_v * 2.6) * dt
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
	if size in [Shoal.OLD, Shoal.GIANT]:                     # too strong for one cook while there are friends: it pulls you along until they hold on to you. Alone in the forest it only takes long
		var alone := 1.0 - smoothstep(0.1, 0.5, help)
		if kitchen.cooks.size() > 1:
			fresh = maxf(fresh, 0.42 * alone)
		else:
			alone = 0.5 * fresh
		var me := holders[0].cook
		var on_land := me.place + Vector2(out.x, out.z) * pull * maxf(alone, 0.3 * fresh if size == Shoal.GIANT else 0.0) * dt * 1.1
		if fishing.water_at(Vector3(on_land.x, 0, on_land.y)) == -INF:      # not off the planks, and who stands in the water has their feet in the mud
			me.place = on_land
	var against := clampf(-(p - _hand()).dot(side) * signf(_run.dot(side)) * 0.8, 0.0, 1.0)
	fresh = maxf(0.0, fresh - dt * (0.10 + 0.75 * pull + 0.55 * against * minf(1.0, pull * 3.0)) * (1.0 + 1.2 * help) / LASTS[size])
	var hold := 0.52 + 0.45 * (1.0 - fresh) + 0.20 * help
	slip = clampf(slip + (dt * (pull - hold) * (0.35 + fresh) * 1.5 * SLIPPY[size] if pull > hold else -dt * 0.55), 0.0, 1.0)
	line.led = true
	line.end = fish_at
	if slip >= 1.0:
		fishing.tell("lose", [id])
	elif fresh < 0.30 and level > -INF and pulled:
		var flat := Vector2(to.x, to.z).length()
		_hung = _hung + dt if pull > 0.6 and flat < 2.6 and fish_v.length() < 0.5 else 0.0
		if p.y - level > line.long + 0.10 and flat < 1.6 and (size == 0 or _tip_v.y > UPWARD) or _hung > HANGS:
			_lift(size)
	else:
		_hung = 0.0


func _hand() -> Vector3:
	return drawn().origin


## The last pull. A strong one, and it doesn't stop at your line's end: it flies over your head
func _lift(size: int) -> void:
	var v := Vector3.ZERO
	var c := holders[0].cook
	var from := fishing.beside_jetty(fish_at)
	var back := c.head - from
	var ids := []
	if size == Shoal.GIANT:                                  # over everybody's heads, off the jetty, onto the grass
		var to := fishing.landing(from, c.place) - from
		var t := 1.25
		v = Vector3(to.x, 0.5 + 4.9 * t * t, to.z) / t
		for n in 2:
			ids.append(kitchen.new_id())
	elif _tip_v.y > 3.4 and size > 0 or size == Shoal.OLD:   # the old one never hangs on a line
		var flat := Vector3(back.x, 0, back.z)
		var to := flat + flat.normalized() * randf_range(1.6, 2.6)
		if fishing.water_at(from + to) > -INF:               # behind you is water too: along the jetty, to the land
			to = flat + fishing.landwards(c.place) * randf_range(1.8, 2.8)
		var t := 1.05
		v = Vector3(to.x, back.y + 1.0 + 4.9 * t * t, to.z) / t
	fishing.tell("lift", [id, kitchen.new_id(), size, from, v, ids])


func on_lift(c: Catch, v: Vector3) -> void:
	if c.kind in ["catch_old", "catch_giant"]:
		_tumble(0.0)
	_all_go()
	Sfx.play("dive", fish_at, 0.9)
	fishing.touch(fish_at, 1.0)
	if c is Giant:
		Sfx.play("splash", fish_at, 1.5, 0.55)
		Sfx.play("dive", fish_at, 1.4, 0.6)
		for n in 5:
			fishing.touch(fish_at + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), 1.0)
	_way = 0.0
	pull = 0.0
	up_for = 0.0
	line.led = false
	if v != Vector3.ZERO:                                    # gone over your head
		state = AIR
		number = -1
		line.end_w = 0.12
		line.push(Vector3.UP * 5.0)
		return
	state = UP
	line.end_w = 0.02
	line.push(Vector3.UP * 1.5)
	c.tie(self)
	catch = c


func _carry_fish(dt: float) -> void:
	if catch == null or not is_instance_valid(catch) or catch.inside != self:
		catch = null
		on_back()
		return
	up_for += dt
	line.end_w = 0.02
	if _way > 0.0:                                           # it swings over to where it goes down
		_t = minf(_t + dt, _way)
		if is_instance_valid(_into):
			_down = Vector3(_into.global_position.x, kitchen.rim_of(_into) + 0.05, _into.global_position.z)
		var e := smoothstep(0.0, 1.0, _t / _way)
		line.led = true
		line.end = _from.lerp(_down + Vector3.UP * catch.long * 1.3, e) + Vector3.UP * sin(e * PI) * 0.18
		line.long = maxf(line.long, line.at[0].distance_to(line.end) * 1.02)
		if _t >= _way and mine():
			var c := catch
			_way = 0.0
			fishing.tell("loose", [id, Vector3.DOWN * 0.4])
			if is_instance_valid(_into) and fishing.takes_fish(_into, c):
				fishing.put_in(c, _into)
		return
	line.led = false
	line.calm = 0.9 if over == Vector3.INF else 5.0
	line.long = move_toward(line.long, NEAR if over == Vector3.INF else clampf(line.at[0].y - over.y - catch.long - 0.10, NEAR, 2.8), dt * (1.4 if over == Vector3.INF else 3.0))
	catch.wriggle(line, dt)
	_hit = maxf(0.0, _hit - dt)
	var v := line.speed()
	if mine() and _hit <= 0.0 and Vector2(v.x, v.z).length() > 2.2:      # who stands in its way gets a wet one
		for o: Cook in kitchen.cooks.values():
			var at := catch.global_position
			if holders and o != holders[0].cook and Vector2(at.x, at.z).distance_to(o.place) < 0.42 and at.y < o.head.y + 0.25 and at.y > o.head.y - 1.4:
				_hit = 0.8
				kitchen.shove(o, Vector2(v.x, v.z).limit_length(4.0))
				fishing.tell("slap", [catch.id])
				line.push(-v * 1.3)
				break


## the fish goes there: into this bucket, or just on the ground
func drop(where: Vector3, into: Item) -> void:
	if state == UP and _way == 0.0:
		fishing.tell("drop", [id, line.at[FishLine.N - 1], where, into.id if into else -1])


func on_drop(from: Vector3, where: Vector3, into: Item) -> void:
	over = Vector3.INF
	_from = from
	_down = where
	_into = into
	_t = 0.0
	_way = 0.45


## the fish is off the line
func on_loose(v: Vector3) -> void:
	over = Vector3.INF
	line.calm = 0.9
	var c := catch
	catch = null
	_way = 0.0
	on_back()
	if c and is_instance_valid(c) and c.inside == self:
		c.untie(v)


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
			if held_by_me():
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

const NEWS := 14                 # bytes
var _news := 0.0                 # seconds until the next
var _goes_to := Vector3.ZERO     # where the end of the line is, says who holds it
var _long_to := 0.7
var _pull_to := 0.0


## fifteen times a second, while something hangs on it
func _tell(dt: float) -> void:
	_news -= dt
	if _news > 0.0 or state in [AIR, FLY] or not kitchen.linked():
		return
	_news = 1.0 / 15.0
	var b := PackedByteArray()
	b.resize(NEWS)
	b.encode_u8(0, id - Fishing.FIRST)
	b.encode_u8(1, state)
	var e := float_at if state == WATER else fish_at if state == FISH else line.at[FishLine.N - 1]
	for i in 3:
		b.encode_half(2 + i * 2, e[i])
	b.encode_half(8, line.long)
	b.encode_u8(10, int(pull * 255))
	b.encode_u8(11, int(clampf(slip, 0, 1) * 255))
	b.encode_u8(12, int(clampf(fresh, 0, 1) * 255))
	b.encode_u8(13, int(clampf(help, 0, 1) * 255))
	fishing.stream(b)


func hear_news(b: PackedByteArray) -> void:
	if b.decode_u8(1) != state:                              # an old one, or the step itself is still on its way
		return
	_goes_to = Vector3(b.decode_half(2), b.decode_half(4), b.decode_half(6))
	_long_to = b.decode_half(8)
	_pull_to = b.decode_u8(10) / 255.0
	slip = b.decode_u8(11) / 255.0
	fresh = b.decode_u8(12) / 255.0
	help = b.decode_u8(13) / 255.0


## the same rod in a friend's hands
func _watch(dt: float, p: Vector3) -> void:
	var t := 1.0 - exp(-14.0 * dt)
	match state:
		AIR:
			_hang(dt)
		FLY:
			_fly(dt, p)
			_goes_to = float_at
			_long_to = line.long
		WATER:
			bite = maxf(0.0, bite - dt)
			if _goes_to != Vector3.ZERO:
				float_at = float_at.lerp(_goes_to, t)
			line.long = lerpf(line.long, _long_to, t)
			line.led = true
			line.end = float_at + Vector3.UP * (0.02 + _dip.x)
		FISH:
			fish_at = fish_at.lerp(_goes_to, t)
			line.long = lerpf(line.long, _long_to, t)
			pull = lerpf(pull, _pull_to, t)
			line.led = true
			line.end = fish_at
			_turn -= dt
			if _turn <= 0.0 and fresh > 0.3:
				_turn = randf_range(0.7, 1.7)
				fishing.touch(fish_at, 0.8)
				Sfx.play("swirl", fish_at, 0.6)
		UP:
			_carry_fish(dt)


## what a late friend must know
func pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(16)
	b.encode_u8(0, int(shelved))
	b.encode_u8(1, state if state != FLY else AIR)
	var e := float_at if state == WATER else fish_at
	for i in 3:
		b.encode_half(2 + i * 2, e[i])
	b.encode_half(8, line.long)
	b.encode_u16(10, catch.id if state == UP and is_instance_valid(catch) else 65535)
	b.encode_u8(12, number + 1)
	b.encode_u8(13, Fishing.GROUPS.find(bait) + 1)
	return b


func unpack(b: PackedByteArray) -> void:
	shelve(b.decode_u8(0) == 1)
	state = b.decode_u8(1)
	_goes_to = Vector3(b.decode_half(2), b.decode_half(4), b.decode_half(6))
	float_at = _goes_to
	fish_at = _goes_to
	line.long = b.decode_half(8)
	_long_to = line.long
	number = b.decode_u8(12) - 1
	bait = Fishing.GROUPS[b.decode_u8(13) - 1] if b.decode_u8(13) > 0 else ""
	if state == UP:
		catch = kitchen.thing(b.decode_u16(10)) as Catch
		if catch:
			catch.fishing = fishing
			catch.tie(self)


# ---------------------------------------------------------------- what one sees

## the float is knocked from below, or goes under
func bump(hard: float) -> void:
	_dip.y -= hard
	_lean += Vector2.from_angle(randf() * TAU) * hard * 0.5


func _show(dt: float) -> void:
	_creak -= dt
	if state == FISH and pull > 0.5 and _creak <= 0.0:       # the wood groans the harder it is bent
		_creak = randf_range(0.9, 1.7)
		Sfx.play("rod_creak", line.at[0].lerp(drawn().origin, 0.6), 0.25 + 0.7 * pull, 1.25 - 0.3 * pull)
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
		var cam := get_viewport().get_camera_3d()            # far out it is bigger, or one doesn't see it go under
		var big := clampf(cam.global_position.distance_to(float_at) * 0.30, 1.0, 2.0) if cam else 1.0
		bob.global_transform = Transform3D(_upright(up).scaled(Vector3.ONE * big), float_at + Vector3.UP * (_dip.x + b))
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


## for a job's near(): so far away as it is now, so the cook neither leans in nor steps back
static func upright(f: FlatHands, at: Vector3) -> float:
	return maxf(0.5, Vector2(at.x, at.z).distance_to(f.cook.place))
