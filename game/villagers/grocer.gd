class_name KeeperGrocer
extends Keeper
## Vegetables took root in the sack it wears, so it waters itself. The can has a neck long enough for that.

const ROSE := Vector3(0, 0.233, 0.568)      # where the water comes out, seen from the grip
const HIGH := 0.212                         # the grip above the can's bottom
const WETS := 1.5                           # seconds

var _roll := 0.0                            # its fist round the grip: 0 the can hangs under its fingers .. 1 its palm is on top
var _roll_to := 0.0
var _pours := 0.0                           # 0 held upright .. 1 water runs
var _pours_to := 0.0
var _drop_in := 0.0
var _sounds := 0.0


## a can that stands: the spout looks away from whoever takes it
func _unpack() -> void:
	if tool.origin == Vector3.INF:                                       # at the right end of the counter in front of it
		tool = global_transform * Transform3D(Basis(Vector3.UP, -0.8), Vector3(0.50, counter, -0.34))
	has("can", VillageThings.part("Can"), PUT, _stands())


func _stands() -> Transform3D:
	return tool * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, HIGH, 0))


## Its right hand is free again as soon as somebody comes: the can goes back
func _drops_habit() -> void:
	super()
	_pours_to = 0.0


func _welcome(run: int) -> void:
	if things.can.on != PUT:
		see(_customer)
		await _back_with_it(run)
	await super(run)


func _process(dt: float) -> void:
	super(dt)
	_pours = move_toward(_pours, _pours_to, dt * 1.8)
	_roll = move_toward(_roll, _roll_to, dt * 2.2)
	if things.can.on == RIGHT:
		things.can.at = _round()
	if _pours < 0.75 or not visible or things.can.on == PUT:
		return
	_sounds -= dt
	_drop_in -= dt
	var t: Transform3D = things.can.node.global_transform
	if _sounds <= 0.0:
		_sounds = 0.28
		Sfx.play("drip", t * ROSE, 0.5, _luck.randf_range(0.9, 1.3))
	while _drop_in <= 0.0:
		_drop_in += 0.022
		drips(t * (ROSE + Vector3(_luck.randf_range(-0.02, 0.02), 0, _luck.randf_range(-0.016, 0.016))), t.basis * Vector3(0, 0.35, -0.55), _luck.randf_range(0.0022, 0.0040))


func _habit(run: int) -> void:
	for s in 2:
		if _free_hand(s):
			hangs(s, 0.8)
	if not await _looks_about(_luck.randf_range(3.0, 7.0), run): return
	if not await _takes_it(run): return
	await _waters_itself(run)
	if run != _run: return
	await _back_with_it(run)


func _reaches() -> bool:
	return Vector2(tool.origin.x - spot.x, tool.origin.z - spot.z).length() < 0.68


func _takes_it(run: int) -> bool:
	if things.can.on != PUT:
		return true
	if not _reaches():
		var d := Vector3(tool.origin.x - spot.x, 0, tool.origin.z - spot.z)
		if not await _goes(tool.origin - d.normalized() * 0.46, Body.yaw_to(d), run): return false
	see(tool.origin + Vector3(0, 0.2, 0))
	reaching = true
	_roll_to = 0.35
	hands[0].go(_at_can, 0.6, Vector3(0, 0.06, 0))
	close = Vector2(0.1, close.y)
	if not await rest(0.62, run):
		reaching = false
		return false
	close = Vector2(0.95, close.y)
	if not await rest(0.12, run):
		reaching = false
		return false
	reaching = false
	puts("can", RIGHT)
	_hear("iron", hands[0].now.origin, 0.25)
	return true


func _at_can() -> Transform3D:
	return _hand_on(global_transform.affine_inverse() * _stands())


## its neck over its own head, and then slowly on
func _over_itself() -> Transform3D:
	var crown := puppet.joint("head") + puppet.neck * Vector3(0.02, 0.50, 0.02) + Vector3(0, 0.10, 0)
	var a := lerpf(-0.12, 0.36, smoothstep(0.0, 1.0, _pours))
	var side := Vector3(-0.94, 0, 0.34).normalized()
	var y := side * cos(a) + Vector3.DOWN * sin(a)
	var z := side * sin(a) + Vector3.UP * cos(a)
	return _hand_on(Transform3D(Basis(y.cross(z), y, z), crown - y * ROSE.y - z * ROSE.z))


func _waters_itself(run: int) -> void:
	see(null)
	arms_go = 0.6
	_roll_to = 1.0
	lean = Vector3(0.10, 0, -0.03)
	tilt = Vector3(-0.30, 0, -0.06)
	hands[0].go(_over_itself, 0.9, Vector3(0.10, 0.05, -0.10))
	if not await rest(1.1, run): return
	_pours_to = 1.0
	if not await rest(0.6, run): return
	_show("pleased")
	if not await rest(WETS, run): return
	_pours_to = 0.0
	if not await rest(0.4, run): return
	arms_go = 0.0
	_roll_to = 0.35
	hands[0].go(_held_low, 0.8, Vector3(0.12, 0, 0))
	lean = Vector3.ZERO
	for i in 5:                                                          # shakes itself like a wet dog
		tilt = Vector3(-0.05, 0.42 * (1.0 if i % 2 else -1.0) * (1.0 - i * 0.12), 0)
		var h := global_transform * (puppet.joint("head") + Vector3(0, 0.33, 0))
		for k in 3:
			drips(h, Vector3(_luck.randf_range(-1, 1), 0.6, _luck.randf_range(-1, 1)), 0.003)
		if not await rest(0.15, run): return
	_show("delighted")
	_hear("leaf", puppet.joint("head"), 0.5)
	tilt = Vector3(0.16, 0, 0)                                           # does it feel anything growing up there?
	if not await rest(1.4, run): return
	tilt = Vector3.ZERO
	_dark()


## one turns about the grip while the can hangs straight
func _round() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2 * smoothstep(0.0, 1.0, _roll)), Vector3.ZERO)


## the hand for a can that is at `t`
func _hand_on(t: Transform3D) -> Transform3D:
	return fist(0, t * _round().affine_inverse())


## in front of its side, high enough for the counter
func _held_low() -> Transform3D:
	return _hand_on(lying(by_chest(Vector3(0.24, -0.02, -0.26)), Vector3(0.45, 0, -0.9), Vector3(0, -1, 0)))


func _back_with_it(run: int) -> void:
	_pours_to = 0.0
	arms_go = 0.0
	if things.can.on == PUT:
		return
	if not _reaches():
		var d := Vector3(tool.origin.x - spot.x, 0, tool.origin.z - spot.z)
		if not await _goes(tool.origin - d.normalized() * 0.46, Body.yaw_to(d), run): return
	reaching = true
	_roll_to = 0.35
	hands[0].go(_at_can, 0.55, Vector3(0, 0.08, 0))
	if not await rest(0.6, run):
		reaching = false
		return
	reaching = false
	puts("can", PUT, _stands())
	_hear("iron", hands[0].now.origin, 0.3)
	close = Vector2(0.2, close.y)
	hangs(0, 0.5)
	await _goes_home(run)


## the vegetables on its head are glad, too: it pats them
func _is_glad(run: int) -> void:
	hands[1].go(_pats_itself, 0.4, Vector3(-0.08, 0, -0.05))
	arms_go = 0.5
	if not await rest(0.45, run): return
	for i in 3:
		hiccup(0.25)
		_hear("leaf", puppet.joint("head"), 0.3)
		if not await rest(0.26, run): return
	arms_go = 0.0
	_at_counter()
	await rest(0.4, run)


func _pats_itself() -> Transform3D:
	var up := 0.03 * absf(sin(beat * 12.0))
	return grip(1, puppet.joint("head") + puppet.neck * Vector3(-0.16, 0.36 + up, -0.05), puppet.neck * Vector3(1, 0.15, 0.1), puppet.neck * Vector3(0.1, -1, 0))
