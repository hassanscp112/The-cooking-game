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
##   heat_at(place, facing), glow_at(place), drip(place, grams)

const CREEP := 0.30                          # radians a second: so it goes on for a while when nobody turns it any more
const RUNS := 40.0                           # and so many seconds
const TELL := 0.5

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
var _runs := 0.0                             # seconds it still goes on by itself
var _hands := 0.0                            # somebody turns it just now
var _tell := 0.0
var _creak := 0.0


## a thing of stone, wood or iron that stands here and never moves by itself
func still(file: String, part: String, on: Node3D, at := Transform3D(), tiles := ["iron", "log_end", "bark"], tint := Color.WHITE) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]))
	m.set_shader_parameter("tint", tint)
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(m)
	var it := Paint.part(file, part)
	it.material_override = m
	it.layers = 2
	it.transform = at
	on.add_child(it)
	return it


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
	return [here, angle, speed, _runs, beds.map(func(b: Coals) -> PackedByteArray: return b.pack())]


func unpack(w: Array) -> void:
	here = w[0]
	angle = w[1]
	speed = w[2]
	_runs = w[3]
	_say_embers(w[4])


func tidy() -> void:
	for b in beds:
		b.settled()
