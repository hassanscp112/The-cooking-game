class_name KeeperGear
extends Keeper
## Has tried on every stove it sells, and this one fits best. Beats the dents out of a copper pan and then tries that on, too: a pan belongs on a stove.

const RIM := 0.246                          # from the grip to the pan's middle
const DOOR := 2.234                         # so far its little door has to turn to be shut, radians
const TOP := 0.31                           # the stove's top above the head's joint
const PIPE := Vector3(0.08, 0.64, 0.07)     # and the end of the pipe
var door := 0.0                             # 0 open .. 1 shut
var door_to := 0.0
var _hits := 0.0                            # 0 the mallet is up .. 1 on the pan
var _rattle := 0.0


func _unpack() -> void:
	has("pan", VillageThings.part("Pan"), HEAD, _worn())
	has("mallet", VillageThings.part("Mallet"), RIGHT)
	pockets("mallet", true)


func _drops_habit() -> void:
	super()
	pockets("mallet", true)
	close = Vector2(0.2, close.y)


func _welcome(run: int) -> void:
	see(_customer)
	if things.pan.on != HEAD:                                             # where does one put a pan? On the stove
		await _puts_it_on(run)
	await super(run)


func _process(dt: float) -> void:
	super(dt)
	door = move_toward(door, door_to, dt * 2.6)
	puppet.door = -smoothstep(0.0, 1.0, door) * DOOR
	_rattle = maxf(0.0, _rattle - dt)
	if things.pan.on == HEAD:
		var r := minf(1.0, _rattle * 2.0)
		things.pan.at = _worn() * Transform3D(Basis(Vector3(0, sin(beat * 2.0), 1).normalized(), 0.10 * r * sin(beat * 41.0)), Vector3(-0.012 * r * absf(sin(beat * 27.0)), 0, 0))


# ------------------------------------------------------------ the pan on its head

## seen from the head's joint: bottom down on the stove's top, the handle to its left
func _worn() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 1, 0), Vector3(0.97, 0, 0.24).normalized(), Vector3(0, 1, 0).cross(Vector3(0.97, 0, 0.24).normalized())), Vector3(0, TOP, -0.12) - Vector3(0.97, 0, 0.24).normalized() * RIM)


func _on_its_head() -> Transform3D:
	return fist(1, Transform3D(puppet.neck, puppet.joint("head")) * _worn())


func _puts_it_on(run: int) -> void:
	arms_go = 0.5
	hands[1].go(_on_its_head, 0.7, Vector3(-0.18, 0.12, -0.10))
	if not await rest(0.75, run): return
	puts("pan", HEAD, _worn())
	_hear("copper", puppet.joint("head"), 0.5)
	_rattle = 0.25
	close = Vector2(close.x, 0.15)
	hangs(1, 0.6)
	arms_go = 0.0
	await rest(0.4, run)


func _takes_it_off(run: int) -> bool:
	see(null)
	arms_go = 0.5
	hands[1].go(_on_its_head, 0.7, Vector3(-0.15, 0, -0.05))
	close = Vector2(close.x, 0.1)
	if not await rest(0.72, run): return false
	close = Vector2(close.x, 0.95)
	if not await rest(0.1, run): return false
	puts("pan", LEFT)
	_hear("copper", puppet.joint("head"), 0.3)
	hands[1].go(func() -> Transform3D: return fist(1, _before_it()), 0.8, Vector3(-0.15, 0.05, -0.12))
	if not await rest(0.4, run): return false
	arms_go = 0.0
	return await rest(0.45, run)


# ------------------------------------------------------------ beating it flat

func _before_it() -> Transform3D:
	var turn_ := 0.35 * sin(beat * 0.7)                                  # turns it a little, it has dents everywhere
	return at_chest(Vector3(-0.20, -0.08, -0.35), Vector3(1, 0.06, -0.12 + 0.1 * turn_), Vector3(0, -0.10, -1))


func _mallet() -> Transform3D:
	var p := _before_it()
	var on := p * Vector3(-0.030, RIM + 0.02, 0.0)
	var b := puppet.turn[puppet.at.chest]
	var low := lying(Vector3.ZERO, b * Vector3(-0.72, 0.05, -0.55), b * Vector3(0, -1, 0))
	low.origin = on - low.basis * Vector3(0, 0.186, -0.072)
	var up := lying(low.origin + Vector3(0.02, 0.06, 0.02), b * Vector3(-0.45, 0.85, -0.35), b * Vector3(-0.35, -0.55, -0.6))
	return fist(0, up.interpolate_with(low, _hits))


func _taps_it(run: int, times: int) -> bool:
	for i in times:
		var t := create_tween()
		t.tween_property(self, "_hits", 1.0, 0.08).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			_hear("copper", hands[0].now.origin, _luck.randf_range(0.30, 0.50))
			nod(0.10))
		t.tween_property(self, "_hits", 0.0, 0.17).set_ease(Tween.EASE_OUT)
		await t.finished
		if not is_inside_tree() or run != _run: return false
	return true


func _habit(run: int) -> void:
	if things.pan.on == HEAD:
		if _free_hand(0):
			hangs(0, 0.8)
		if not await _looks_about(_luck.randf_range(2.0, 5.0), run): return
		if not await _takes_it_off(run): return
	hands[0].go(_in_pocket.bind(0), 0.4)
	if not await rest(0.45, run): return
	pockets("mallet", false)
	close = Vector2(0.95, 0.95)
	_hits = 0.0
	hands[0].go(_mallet, 0.5, Vector3(0.05, 0.06, 0))
	see(func() -> Vector3: return things.pan.node.global_transform * Vector3(0, RIM, 0))
	if not await rest(0.6, run): return
	for i in 3 + _luck.randi() % 3:
		if not await _taps_it(run, 2 + _luck.randi() % 4): return
		tilt = Vector3(0, 0, 0.12 * (1.0 if i % 2 else -1.0))            # there is still one
		if not await rest(0.45, run): return
	tilt = Vector3.ZERO
	hands[0].go(_in_pocket.bind(0), 0.45)
	if not await rest(0.5, run): return
	pockets("mallet", true)
	close = Vector2(0.2, 0.95)
	hangs(0, 0.6)
	await _puts_it_on(run)
	if run != _run: return
	tilt = Vector3(0.10, 0, 0)                                           # does it fit?
	if not await rest(0.7, run): return
	_smokes(false)
	_show("pleased")
	if not await rest(1.2, run): return
	tilt = Vector3.ZERO
	_dark()


# ------------------------------------------------------------ the pipe and the door

## a puff out of the pipe
func _smokes(dark: bool) -> void:
	if not visible:
		return
	var at := global_transform * (puppet.joint("head") + puppet.neck * PIPE)
	var p := Puff.new(at, Vector3(0, 0.5, 0), dark)
	get_tree().current_scene.add_child(p) if get_tree().current_scene else get_tree().root.add_child(p)
	_hear("puff", puppet.joint("head"), 0.5)


func _is_glad(run: int) -> void:
	_rattle = 1.4
	for i in 3:
		_smokes(false)
		_hear("copper", puppet.joint("head"), 0.25)
		hiccup(0.4)
		if not await rest(0.4, run): return


## it closes its little door to a slit
func _short(run: int) -> void:
	door_to = 0.80
	_hear("creak", puppet.joint("head"), 0.4)
	await super(run)
	door_to = 0.0


func _shuts(run: int) -> void:
	await super(run)
	door_to = 1.0
	if not await rest(0.6, run): return
	_hear("iron", puppet.joint("head"), 0.5)


func _opens(run: int) -> void:
	door_to = 0.0
	_hear("creak", puppet.joint("head"), 0.5)
	await super(run)
	_smokes(true)


func _sleeps(run: int) -> void:
	door_to = 1.0
	await super(run)
