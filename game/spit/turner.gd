class_name Turner
extends Node3D
## Whatever turns meat before embers: the long spit (spit.gd) and the shawarma tower (shawarma/tower.gd). A bar, a wheel that a hand pushes along, one
## load at a time, whatever that is: a roll of shawarma, a whole sheep, three birds.
##
##   put_on(load), take_off()        a load is a Node3D, Z runs along the bar and its zero is the middle of the bar. Give it these if they make sense:
##       turned(angle, dt)           called every frame on every device
##       func heavy() -> float       kilograms: the more, the slower it starts and the longer it runs on
##       func wide() -> float        metres from the bar to its outside
##   shove(speed)                    a hand on the wheel, metres a second at its rim; see input/jobs/spit_turn.gd and tower_turn.gd
##   stir(to)                        the iron in the embers is pushed in (1, a fierce fire) or drawn out (0, a gentle one); see input/jobs/fire_iron.gd
##   heat_at(place, facing), glow_at(place), drip(place, grams)

const CREEP := 0.30                          # radians a second: so it goes on for a while when nobody turns it any more
const RUNS := 40.0                           # and so many seconds
const TELL := 0.5
# How far the embers glow with the iron drawn out, half in and pushed in, as a share of what charcoal does of itself.
# Hassan, 2027-01-01: "add the ability to increase and decrease the fire, so it doesn't get burnt right away"
const GENTLE := 0.60                         # what hangs there stays hot and gets golden in its time, and never burns
const FIERCE := 1.20                         # crisp in no time, and black soon after
const QUICK := 7.0                           # a second or two, and one sees it
const AT_FIRST := 0.0                        # a game begins with a gentle fire, before anybody is there to turn the meat

var kitchen: Kitchen
var here := true
var load_: Node3D
var angle := 0.0
var speed := 0.0                             # radians a second
var axle := Node3D.new()                     # turns; its Z runs along the bar
var frame := Node3D.new()                    # the same without turning: X looks away from the cook
var beds: Array[Coals] = []
var wheel: SpitWheel
var stones: StaticBody3D
var rim := 0.255                             # how wide the wheel is
var fire := AT_FIRST                         # 0 gentle .. 0.5 a good fire .. 1 fierce
var goal := AT_FIRST                         # where the iron is going
var iron: FireIron
var _runs := 0.0                             # seconds it still goes on by itself
var _hands := 0.0                            # somebody turns it just now
var _tell := 0.0
var _creak := 0.0
var _licks := 0.0
var _told := -1.0
var _rattle := 0.0


## a thing of stone, wood or iron that stands here and never moves by itself
func still(file: String, part: String, on: Node3D, at := Transform3D(), tiles := ["iron", "log_end", "bark"], tint := Color.WHITE) -> MeshInstance3D:
	var it := Paint.part(file, part)
	it.material_override = stuff(tiles, tint)
	it.layers = 2
	it.transform = at
	on.add_child(it)
	return it


func stuff(tiles: Array, tint := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]))
	m.set_shader_parameter("tint", tint)
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(m)
	return m


## boxes one can point at and lay things on: [middle, half] each
func solid(boxes: Array) -> void:
	stones = StaticBody3D.new()
	stones.collision_layer = 1
	stones.collision_mask = 0
	for b: Array in boxes:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = b[1] * 2.0
		c.shape = s
		c.position = b[0]
		stones.add_child(c)
	add_child(stones)


# ------------------------------------------------------------ what hangs on it

func is_free() -> bool:
	return load_ == null


func put_on(l: Node3D) -> void:
	load_ = l
	if l.get_parent():
		l.get_parent().remove_child(l)
	axle.add_child(l)
	l.transform = Transform3D()
	_loaded()


func take_off() -> Node3D:
	var l := load_
	load_ = null
	if l:
		axle.remove_child(l)
	_loaded()
	return l


func _loaded() -> void:
	pass


func heavy() -> float:
	return load_.heavy() if load_ and load_.has_method("heavy") else 2.0


# ------------------------------------------------------------ turning

## a hand pushes the wheel's rim along, metres a second. Say it every frame while it does
func shove(v: float, dt: float) -> void:
	speed = lerpf(speed, v / (rim * 0.75), 1.0 - exp(-dt * 26.0 / (4.0 + heavy())))
	_hands = 0.15
	if absf(speed) > 0.05:
		_runs = RUNS


func _process(dt: float) -> void:
	if not here:
		return
	_glows(dt)
	_hands -= dt
	_runs = maxf(0.0, _runs - dt)
	if _hands <= 0.0:
		var rest := CREEP * signf(speed) * smoothstep(0.0, 6.0, _runs)
		speed = lerpf(speed, rest, 1.0 - exp(-dt * 30.0 / (6.0 + heavy())))
		if absf(speed) < 0.004:
			speed = 0.0
	angle = fposmod(angle + speed * dt, TAU)
	axle.basis = Basis(Vector3.BACK, angle)
	if load_ and load_.has_method("turned"):
		load_.turned(angle, dt)
	for b in beds:
		b.frame(dt)
	_creak += absf(speed) * dt
	if _creak > 2.2:
		_creak = randf_range(0.0, 0.8)
		Sfx.play("creak", wheel.global_position, clampf(0.10 + absf(speed) * 0.10, 0.0, 0.35), randf_range(0.75, 0.95))
	if _friends():
		_tell += dt
		if _tell > (0.08 if _hands > 0.0 else TELL) and (_hands > 0.0 or kitchen.host()):
			_tell = 0.0
			_say_turn.rpc(angle, speed, _runs)
			if kitchen.host() and _hands <= 0.0:
				_say_embers.rpc(beds.map(func(b: Coals) -> PackedByteArray: return b.pack()))


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


@rpc("any_peer", "unreliable_ordered", "call_remote", 4)
func _say_turn(a: float, v: float, runs: float) -> void:
	if not is_finite(a + v + runs) or _hands > 0.0:
		return
	var off := angle_difference(angle, a)
	angle = a if absf(off) > 0.6 else angle + off * 0.25                  # eased, so that nobody sees it jump
	speed = clampf(v, -8.0, 8.0)
	_runs = clampf(runs, 0.0, RUNS)


@rpc("authority", "unreliable", "call_remote", 4)
func _say_embers(w: Array) -> void:
	for i in mini(w.size(), beds.size()):
		beds[i].unpack(w[i])


# ------------------------------------------------------------ the iron in the embers

## lays it there. `handle`: the middle of its handle when it is drawn out, `tip`: its blade points there, both in my own space
func lay_iron(kind: String, id: int, handle: Vector3, tip: Vector3) -> void:
	iron = kitchen.make(kind, id, global_transform * FireIron.lies(handle, tip))
	iron.on = self
	iron.berth = FireIron.lies(handle, tip)
	iron.skin.material_override = stuff(["iron", "wood", "burned"])
	iron.shelve(true)
	for b in beds:
		b.quick = QUICK
		b.rests = glows(fire)
		b.settled()
	iron.slid()


static func glows(v: float) -> float:
	return lerpf(GENTLE, 1.0, v * 2.0) if v < 0.5 else lerpf(1.0, FIERCE, v * 2.0 - 1.0)


## a hand moves it. Say it a few times a second while it does
func stir(to: float) -> void:
	goal = clampf(to, 0.0, 1.0)
	if _friends():
		_say_fire.rpc(goal)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_fire(to: float) -> void:
	if is_finite(to):
		goal = clampf(to, 0.0, 1.0)


## the iron that somebody means who points at this: at itself, or anywhere into the embers
func iron_for(hit: Dictionary) -> FireIron:
	if not here or iron == null or hit.is_empty():
		return null
	if hit.collider == iron:
		return iron
	if hit.collider != stones:
		return null
	for b in beds:
		var q := b.transform.affine_inverse() * to_local(hit.position)
		if absf(q.x) < b.half.x + 0.01 and absf(q.z) < b.half.y + 0.03 and absf(q.y) < 0.20:
			return iron
	return null


func _glows(dt: float) -> void:
	if iron == null:
		return
	iron.goes_along()
	var was := fire
	fire = lerpf(fire, goal, 1.0 - exp(-dt * 16.0))
	if absf(fire - goal) < 0.002:
		fire = goal
	var by := fire - was
	if by != 0.0 or _told < 0.0:
		_told = fire
		for b in beds:
			b.rests = glows(fire)
		iron.slid()
	if absf(by) > 0.0002:                                          # it scrapes through the lumps, and where it opens them sparks fly up
		var v := absf(by) / maxf(dt, 0.001)
		var tip := iron.tip()
		var b := _bed_at(tip)
		Sfx.hold("fire_iron_%d" % iron.id, "rake_clay", tip, clampf(v * 0.45, 0.0, 0.7))
		_rattle -= absf(by)
		if _rattle < 0.0:
			_rattle = randf_range(0.16, 0.30)
			Sfx.play("coal", tip, clampf(0.10 + v * 0.20, 0.0, 0.42), randf_range(0.95, 1.2))
		var q := b.transform.affine_inverse() * to_local(tip)
		var up := b.transform.basis.inverse() * (global_basis.inverse() * Vector3.UP)
		if randf() < v * dt * (26.0 if by > 0.0 else 7.0):
			b.speck(0, q + Vector3(randfn(0.0, 0.05), 0.02, randfn(0.0, 0.05)), up * randf_range(0.5, 1.1) + Vector3(randfn(0.0, 0.2), randfn(0.0, 0.1), randfn(0.0, 0.2)), randf_range(0.5, 1.1), 0.0065)
	if fire > 0.55:                                                # a fierce one has small flames of its own, now here and now there
		_licks -= dt * (fire - 0.5) * 2.0
		if _licks < 0.0:
			_licks = randf_range(0.18, 0.50)
			var b: Coals = beds.pick_random()
			var i := randi() % b.cells
			b.lick[i] = maxf(b.lick[i], randf_range(0.25, 0.55))


func _bed_at(place: Vector3) -> Coals:
	var best := beds[0]
	for b in beds:
		if b.global_position.distance_to(place) < best.global_position.distance_to(place):
			best = b
	return best


# ------------------------------------------------------------ heat

## how much heat comes out of this bed, 0..1, `off` metres before its glow. `x` and `z` lie in the bed
static func from_bed(b: Coals, x: float, z: float, off: float) -> float:
	return b.rises(x, z) * (1.0 - smoothstep(0.24, 0.72, off)) * smoothstep(-0.05, 0.03, off)


func heat_at(_place: Vector3, _facing := Vector3.ZERO) -> float:
	return 0.0


## how much of the embers' own light falls on what is there
func glow_at(place: Vector3) -> float:
	return heat_at(place)


## fat drips off something
func drip(_place: Vector3, _grams := 1.0) -> void:
	pass


# ------------------------------------------------------------ friends who come late, and the start

func pack() -> Array:
	return [here, angle, speed, _runs, beds.map(func(b: Coals) -> PackedByteArray: return b.pack()), goal]


func unpack(w: Array) -> void:
	here = w[0]
	angle = w[1]
	speed = w[2]
	_runs = w[3]
	_burns_at(w[5])
	_say_embers(w[4])


## the fire is like this at once
func _burns_at(v: float) -> void:
	goal = clampf(v, 0.0, 1.0)
	fire = goal
	for b in beds:
		b.rests = glows(fire)
	if iron:
		iron.slid()


func tidy() -> void:
	_burns_at(AT_FIRST)
	stir(AT_FIRST)
	for b in beds:
		b.settled()
