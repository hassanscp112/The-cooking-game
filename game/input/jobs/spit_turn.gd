extends HandJob
## The wheel of the spit: hold it and move round, or simply to and fro. A heavy load starts slowly and runs on by itself for a good while.

const REACH := 0.95              # metres at the rim for a movement as high as the picture
const SLACK := 0.45              # so far the hand may be ahead of a heavy wheel, metres

var _on: SpitWheel
var _way := 0.0                  # which way round, once it goes
var _pull := 0.0                 # metres the hand still wants to go
var _grip := Transform3D()


func title() -> String:
	return "turn"


func motion() -> String:
	return "round"


func alone(_t: float) -> Vector2:
	return Vector2(0.34, 0)


func fits(held: Item, hit: Dictionary) -> Item:
	return hit.collider if held == null and hit and hit.collider is SpitWheel and hit.collider.spit is Spit else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_pull = 0.0
	_way = signf(_on.spit.speed)
	# the fist closes round the peg from outside, the wrist hangs down towards you
	var inv := _on.global_transform.affine_inverse()
	var g := Grips.best(_on.card, 1.0, Vector3(0, 0, -0.13), inv.basis * f._arm(_on.peg(), 1.0))
	_grip = Transform3D(g.basis, g.origin - Vector3(0, 0, -(SpitWheel.PEG_LONG.x + SpitWheel.PEG_LONG.y) * 0.5))


func frame(dt: float, drag: Vector2) -> Transform3D:
	var s := _on.spit
	var see := f.cook.camera.global_basis
	var out := _on.global_basis * SpitWheel.PEG.rotated(Vector3.BACK, s.angle).normalized()
	var along := s.frame.global_basis.z.cross(out)                              # the way the peg goes when it turns forward
	var seen := Vector2(see.x.dot(along), -see.y.dot(along))
	seen = seen.normalized() if seen.length() > 0.1 else Vector2(0, 1)
	var with := drag.dot(seen)
	if drag.length() > 0.0005:
		if _way == 0.0 or with * _way < -0.75 * drag.length() and absf(s.speed) < 1.5:
			_way = signf(with) if with != 0.0 else 1.0
		with = _way * maxf(with * _way, drag.length() * 0.55)                    # any movement helps, or it would stick at the top
		_pull = clampf(_pull + with * REACH, -SLACK, SLACK)
	var goes := _pull * 7.0
	s.shove(clampf(goes, -2.4, 2.4), dt)
	_pull = move_toward(_pull, 0.0, absf(s.speed) * SpitWheel.PEG.y * dt + 0.05 * dt)
	var h := f.hand()
	var there := Transform3D(_on.global_basis, _on.peg()) * _grip
	h.reach_to = _on
	h.mood = "steady"
	h.near = smoothstep(0.10, 0.02, h.aim.origin.distance_to(there.origin))
	return there


func work_at() -> Vector3:
	return _on.global_position.lerp(_on.spit.frame.global_position, 0.16) + Vector3.UP * 0.05 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.85


func end(_moved: float, _seconds: float) -> void:
	f.hand().reach_to = null
	f.hand().mood = "rest"
