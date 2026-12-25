class_name Spit
extends Node3D
## The turning spit: a bar over a long bed of embers, and a heavy wooden wheel at the cook's left end. It takes one load at a time, whatever that is:
## a roll of shawarma, a whole sheep, three birds.
##
##   put_on(load), take_off()        a load is a Node3D, Z runs along the bar and its zero is the middle of the bar. Give it these if they make sense:
##       turned(angle, dt)           called every frame on every device
##       func heavy() -> float       kilograms: the more, the slower it starts and the longer it runs on
##       func wide() -> float        metres from the bar to its outside. A wide one hangs higher, a stone goes under the bar
##   shove(speed)                    a hand on the wheel, metres a second at its rim; see input/jobs/spit_turn.gd
##   heat_at(place, facing), glow_at(place), drip(place, grams)
##
## Zero is on the ground under the middle of the bar, which runs along X. You work from +Z.

const LOW := 0.70                            # so high the bar lies; the same numbers are in tools/art/spit.py
const HIGH := 0.84
const FREE := 0.90                           # half of what fits between the piers
const WHEEL := Vector3(-1.30, 0.0, 0.0)      # from the middle of the bar
const WHEEL_ID := 37090
const RIM := 0.255                           # how wide the wheel is
const BED := 0.236                           # where the ember bed's zero is
const CREEP := 0.30                          # radians a second: so it goes on for a while when nobody turns it any more
const RUNS := 40.0                           # and so many seconds
const TELL := 0.5

var kitchen: Kitchen
var here := true
var load_: Node3D
var angle := 0.0
var speed := 0.0                             # radians a second
var axle := Node3D.new()                     # turns; its Z runs along the bar
var frame := Node3D.new()                    # the same without turning: X away from the cook, Y up
var beds: Array[Coals] = []
var high := LOW
var _turning: MeshInstance3D
var _block: Array[MeshInstance3D] = []
var wheel: SpitWheel
var stones: StaticBody3D
var _runs := 0.0                             # seconds it still goes on by itself
var _hands := 0.0                            # somebody turns it just now
var _tell := 0.0
var _creak := 0.0


func _ready() -> void:
	transform = Places.at("spit") * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)       # you work from its -z there, over it you see the fire
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	_still("Hearth", self, ["stone", "burned", "moss"], Color.WHITE, night)
	frame.basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	add_child(frame)
	frame.add_child(axle)
	_turning = _still("Turning", axle, ["iron", "log_end", "bark"], Color.WHITE, night)
	_turning.basis = frame.basis.inverse() * Basis(Vector3.UP, PI)
	for x in [-1.0, 1.0]:
		var b := _still("Block", self, ["stone", "burned", "moss"], Color.WHITE, night)
		b.position = Vector3(x * 1.085, LOW + 0.045, 0)
		b.visible = false
		_block.append(b)
	for x in [-1.0, 1.0]:
		var c := Coals.new()
		c.position = Vector3(x * Coals.HALF.x, BED, 0.0)
		c.rotation.y = PI if x > 0.0 else 0.0                     # its gentle end lies at the outside
		add_child(c)
		c.settled()
		c._light.light_cull_mask = 3
		c._light.omni_range = 0.95
		beds.append(c)
	_solid()
	_place_bar()
	for x in [-0.9, -0.3, 0.3, 0.9]:
		var p := to_global(Vector3(x, 0, 0))
		kitchen.blocks.append(Vector3(p.x, p.z, 0.42))
	wheel = kitchen.make("spit_wheel", WHEEL_ID, _wheel_at())
	wheel.spit = self
	wheel.shelve(true)


## one more thing of wood and iron out of spit.glb, that stands here
func still(part: String, on: Node3D, at: Transform3D) -> MeshInstance3D:
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	var m := _still(part, on, ["iron", "log_end", "bark"], Color.WHITE, night)
	m.transform = at
	return m


func _still(part: String, on: Node3D, tiles: Array, tint: Color, night: Night) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]))
	m.set_shader_parameter("tint", tint)
	if night:
		night.lit(m)
	var n := Paint.part("res://spit/spit.glb", part)
	n.material_override = m
	n.layers = 2
	on.add_child(n)
	return n


func _solid() -> void:
	stones = StaticBody3D.new()
	stones.collision_layer = 1
	stones.collision_mask = 0
	for b: Array in [[Vector3(0, 0.17, 0.288), Vector3(0.95, 0.175, 0.080)], [Vector3(0, 0.17, -0.288), Vector3(0.95, 0.175, 0.080)], [Vector3(0, 0.14, 0), Vector3(0.80, 0.14, 0.22)],
			[Vector3(1.085, 0.34, 0), Vector3(0.12, 0.34, 0.20)], [Vector3(-1.085, 0.34, 0), Vector3(0.12, 0.34, 0.20)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = b[1] * 2.0
		c.shape = s
		c.position = b[0]
		stones.add_child(c)
	add_child(stones)


func _place_bar() -> void:
	var w: float = load_.wide() if load_ and load_.has_method("wide") else 0.1
	high = HIGH if w > 0.17 else LOW
	frame.position = Vector3(0, high, 0)
	for b in _block:
		b.visible = high > LOW
	if wheel:
		wheel.home = _wheel_at()
		wheel.global_transform = wheel.home


func _wheel_at() -> Transform3D:
	return frame.global_transform * Transform3D(Basis(), Vector3(0, 0, WHEEL.x))


# ------------------------------------------------------------ what hangs on it

func is_free() -> bool:
	return load_ == null


func put_on(l: Node3D) -> void:
	load_ = l
	if l.get_parent():
		l.get_parent().remove_child(l)
	axle.add_child(l)
	l.transform = Transform3D()
	_place_bar()


func take_off() -> Node3D:
	var l := load_
	load_ = null
	if l:
		axle.remove_child(l)
	_place_bar()
	return l


func heavy() -> float:
	return load_.heavy() if load_ and load_.has_method("heavy") else 2.0


# ------------------------------------------------------------ turning

## a hand pushes the wheel's rim along, metres a second. Say it every frame while it does
func shove(v: float, dt: float) -> void:
	_push(v / (RIM * 0.75), dt)
	_hands = 0.15
	if absf(speed) > 0.05:
		_runs = RUNS


func _push(want: float, dt: float) -> void:
	speed = lerpf(speed, want, 1.0 - exp(-dt * 26.0 / (4.0 + heavy())))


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
		Sfx.play("creak", to_global(Vector3(-1.1, high, 0)), clampf(0.10 + absf(speed) * 0.10, 0.0, 0.35), randf_range(0.75, 0.95))
	if _friends():
		_tell += dt
		if _tell > (0.08 if _hands > 0.0 else TELL) and (_hands > 0.0 or kitchen.host()):
			_tell = 0.0
			_say_turn.rpc(angle, speed, _runs)
			if kitchen.host() and _hands <= 0.0:
				_say_embers.rpc(beds[0].pack(), beds[1].pack())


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
func _say_embers(a: PackedByteArray, b: PackedByteArray) -> void:
	beds[0].unpack(a)
	beds[1].unpack(b)


# ------------------------------------------------------------ heat and light

## how much heat rises from the embers at this place of the bed, 0..1. `p` in my own space
func rises(p: Vector3) -> float:
	var b := beds[0] if p.x < 0.0 else beds[1]
	var q := b.transform.affine_inverse() * p
	var out := maxf(absf(p.x) - Coals.HALF.x * 2.0, absf(q.z) - Coals.HALF.y)
	return b.rises(q.x, q.z) * (1.0 - smoothstep(-0.02, 0.14, out)) * (1.0 - smoothstep(0.24, 0.72, q.y)) * smoothstep(-0.05, 0.03, q.y)


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	return rises(to_local(place)) * Heat.seen(facing, Vector3.DOWN) if here else 0.0


## how much of the embers' own light falls on what is there
func glow_at(place: Vector3) -> float:
	return heat_at(place)


## fat drips off something over the embers
func drip(place: Vector3, _grams := 1.0) -> void:
	var p := to_local(place)
	if absf(p.x) < Coals.HALF.x * 2.0 and absf(p.z) < Coals.HALF.y:
		var b := beds[0] if p.x < 0.0 else beds[1]
		b.speck(1, b.transform.affine_inverse() * p, Vector3.ZERO, 1.5, 0.0045)


# ------------------------------------------------------------ friends who come late, and the start

func pack() -> Array:
	return [here, angle, speed, _runs, beds[0].pack(), beds[1].pack()]


func unpack(w: Array) -> void:
	here = w[0]
	angle = w[1]
	speed = w[2]
	_runs = w[3]
	beds[0].unpack(w[4])
	beds[1].unpack(w[5])


func tidy() -> void:
	for b in beds:
		b.settled()
