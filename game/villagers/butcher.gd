class_name KeeperButcher
extends Keeper
## Wears a fleece, so that the sheep don't get suspicious. While it sharpens its cleaver it is rather proud of that. As soon as somebody comes
## in it hides the cleaver behind its back, just in case, until it sees that it is only a cook.

const EDGE := 0.088                         # from the grip to the cleaver's edge
var _strokes := 0.0
var _hones := false
var _was := 0.0
var _blow := 0.0                           # 0 lifted .. 1 in the wood


func _unpack() -> void:
	has("cleaver", VillageThings.cleaver(), RIGHT)
	close = Vector2(0.95, close.y)
	has("stone", VillageThings.part("Stone"), LEFT, Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0.016, 0, -0.062)))
	pockets("stone", true)


func _drops_habit() -> void:
	super()
	_hones = false
	pockets("stone", true)


# ------------------------------------------------------------ sharpening

## its blade lies flat across in front of it, the edge away
func _blade() -> Transform3D:
	return at_chest(Vector3(0.19, 0.0, -0.33), Vector3(-0.98, 0.10, -0.12), Vector3(-0.05, -0.42, -0.9))


func _stone_on() -> Transform3D:
	var c := _blade()
	var p := 0.5 - 0.5 * cos(_strokes * TAU)                             # down to the end, and lifted back
	var off := 0.05 * maxf(0.0, -sin(_strokes * TAU))
	var x := -c.basis.x                                                  # its palm on the blade, its fingers ahead
	var f := puppet.turn[puppet.at.chest] * Vector3(0.72, 0, -0.70)
	var z := -(f - x * f.dot(x)).normalized()
	return fist(1, Transform3D(Basis(x, z.cross(x), z), c * Vector3(0.036 + off, 0.07 + 0.14 * p, -EDGE + 0.03)))


func _process(dt: float) -> void:
	super(dt)
	if _hones and visible:
		_strokes += dt * 1.7
		if fposmod(_strokes, 1.0) < fposmod(_was, 1.0):
			_hear("scrape", hands[1].now.origin, 0.55)
			nod(0.12)
		_was = _strokes


func _habit(run: int) -> void:
	if things.cleaver.on == PUT:                                     # it still sticks in the block
		if not await _pulls_it_out(run): return
	hands[0].go(func() -> Transform3D: return fist(0, _low()), 0.7)
	if _free_hand(1):
		hangs(1, 0.8)
	if not await _looks_about(_luck.randf_range(2.0, 5.0), run): return
	see(null)
	hands[1].go(_in_pocket.bind(1), 0.45)
	if not await rest(0.5, run): return
	pockets("stone", false)
	close = Vector2(0.95, 0.75)
	hands[0].go(func() -> Transform3D: return fist(0, _blade()), 0.6)
	_strokes = 0.0
	_was = 0.0
	hands[1].go(_stone_on, 0.6, Vector3(0, 0, -0.10))
	see(func() -> Vector3: return things.cleaver.node.global_transform * Vector3(0, 0.12, 0))
	if not await rest(0.7, run): return
	_hones = true
	if not await rest(1.5 * _luck.randf_range(3.2, 5.0), run): return
	_hones = false
	hands[1].go(_in_pocket.bind(1), 0.5, Vector3(0, 0, -0.08))           # that will do
	if not await rest(0.5, run): return
	pockets("stone", true)
	hangs(1, 0.6)
	hands[0].go(func() -> Transform3D: return fist(0, at_chest(Vector3(0.10, 0.10, -0.36), Vector3(-0.25, 1, -0.15), Vector3(-0.9, -0.2, -0.35))), 0.6)
	if not await rest(0.8, run): return
	_show("pleased")
	tilt = Vector3(0, 0, 0.18)
	if not await rest(1.3, run): return
	tilt = Vector3(0, 0, -0.10)
	if not await rest(0.8, run): return
	tilt = Vector3.ZERO
	_dark()


## in the hand beside its leg, blade ahead and down
func _low() -> Transform3D:
	return Transform3D(Basis(), arm_root(0)) * lying(Vector3(0.10, -puppet.arm_length() * 0.90, -0.12), Vector3(-0.25, -0.35, -0.9), Vector3(0, -0.9, 0.35))


# ------------------------------------------------------------ somebody comes

func _behind() -> Transform3D:
	return grip(0, puppet.joint("hips") + Vector3(0.255, -0.02, 0.12), Vector3(-0.10, -1, 0), Vector3(0.1, 0, 1))


func _welcome(run: int) -> void:
	see(_customer)
	if things.cleaver.on != PUT:
		_show("hard")                                                    # caught!
		hiccup(1.2)
		hands[0].go(_behind, 0.32, Vector3(0.16, 0, 0))
		arms_go = 0.12
		if not await rest(0.9, run): return
		tilt = Vector3(0, 0, 0.16)                                       # that is no sheep
		if not await rest(0.6, run): return
		tilt = Vector3.ZERO
	await super(run)


## one chop into the block, only because it is so glad
func _is_glad(run: int) -> void:
	if work == Vector3.INF or things.cleaver.on == PUT:
		return
	var d := Vector3(work.x - home.x, 0, work.z - home.z)
	hands[0].go(func() -> Transform3D: return fist(0, _low()), 0.3, Vector3(0.12, 0, 0))
	if not await _goes(work - d.normalized() * 0.50 - Vector3(0, work.y, 0), Body.yaw_to(d), run): return
	see(work)
	_blow = 0.0
	hands[0].go(_chops, 0.45, Vector3(0.05, 0.1, 0))
	arms_go = 0.5
	lean = Vector3(-0.12, 0, 0)
	if not await rest(0.7, run): return
	lean = Vector3(0.34, 0, 0)
	reaching = true
	var t := create_tween()
	t.tween_property(self, "_blow", 1.0, 0.11).set_ease(Tween.EASE_IN)
	await t.finished
	if not is_inside_tree(): return
	reaching = false
	arms_go = 0.0
	_hear("chop", mine(work), 1.0)
	_hear("wood", mine(work), 0.9)
	(_head as Soft).speed += Vector3(-2.0, 0, 0)
	puts("cleaver", PUT, global_transform * _stuck())
	close = Vector2(0.2, 0.2)
	if not await rest(0.35, run): return
	hangs(0, 0.5)
	lean = Vector3.ZERO
	nod()
	if not await rest(0.4, run): return
	await _goes_home(run)
	_at_counter()


func _stuck() -> Transform3D:
	return lying(mine(work) + Vector3(0.0, EDGE - 0.022, 0.13), Vector3(0, 0.10, -1), Vector3(0, -1, -0.10))


func _chops() -> Transform3D:
	var low := _stuck()
	var high := lying(arm_root(0) + Vector3(0.02, 0.24, -0.16), Vector3(0, 0.95, 0.3), Vector3(0, 0.3, -0.95))
	return fist(0, high.interpolate_with(low, _blow))


func _pulls_it_out(run: int) -> bool:
	var d := Vector3(work.x - home.x, 0, work.z - home.z)
	if not await _goes(work - d.normalized() * 0.50 - Vector3(0, work.y, 0), Body.yaw_to(d), run): return false
	see(work)
	reaching = true
	hands[0].go(func() -> Transform3D: return fist(0, mine_t(things.cleaver.at)), 0.5, Vector3(0, 0.08, 0))
	if not await rest(0.55, run):
		reaching = false
		return false
	close = Vector2(0.95, 0.2)
	for i in 3:                                                          # it went in rather deep
		lean = Vector3(-0.06, 0, 0.05 * (1.0 if i % 2 else -1.0))
		_hear("creak", mine(work), 0.35)
		if not await rest(0.28, run):
			reaching = false
			return false
	reaching = false
	puts("cleaver", RIGHT)
	_hear("wood", mine(work), 0.5)
	lean = Vector3.ZERO
	hands[0].go(func() -> Transform3D: return fist(0, _low()), 0.45, Vector3(0, 0.15, 0))
	hiccup(0.8)
	if not await rest(0.5, run): return false
	return await _goes_home(run)


func mine_t(t: Transform3D) -> Transform3D:
	return global_transform.affine_inverse() * t
