class_name KittenGaze
extends SkeletonModifier3D
## Turns the kitten's head to what it looks at, after the clip has moved it: a third in the neck, the rest in the head.

const SIDE := 1.15               # radians, no further: then its chin would touch its shoulders
const UP := 0.62
const DOWN := -0.75

var at: Variant                  # a place in the world, or null: wherever the clip looks
var how := 1.0                   # how much it cares, 0 asleep
var nod := 0.0                   # added to it: chewing, sniffing
var tilt := 0.0                  # its head to one side: what is that?
var turn := Vector2.ZERO         # how far it has turned from the clip: to the left, up
var _speed := Vector2.ZERO
var _tilt := 0.0


func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	var head := s.find_bone("head")
	var neck := s.find_bone("neck")
	var now := s.get_bone_global_pose(head)
	var ahead := (now.basis * s.get_bone_global_rest(head).basis.inverse()).orthonormalized() * Vector3.FORWARD
	var goal := Vector2.ZERO
	if at != null and how > 0.0:
		var d := s.global_transform.affine_inverse() * (at as Vector3) - now.origin
		var want := _angles(d)
		var clip := _angles(ahead)
		want = Vector2(clampf(want.x, -SIDE, SIDE), clampf(want.y, DOWN, UP))
		goal = Vector2(angle_difference(clip.x, want.x), want.y - clip.y) * how
	# eased like everything that moves here: quick at first, then calm
	var k := 9.0
	_speed += ((goal - turn) * k * k - _speed * 2.0 * k) * minf(dt, 0.05)
	turn += _speed * minf(dt, 0.05)
	_tilt = lerpf(_tilt, tilt * how, 1.0 - exp(-7.0 * dt))
	var yaw := atan2(-ahead.x, -ahead.z)
	for part: Array in [[neck, 0.35], [head, 0.65]]:
		var g := s.get_bone_global_pose(part[0])
		var side := Vector3(cos(yaw + turn.x * 0.5), 0, -sin(yaw + turn.x * 0.5))
		var b := Basis(Vector3.UP, turn.x * part[1]) * Basis(side, (turn.y + nod) * part[1])
		if part[0] == head:
			b = b * Basis(ahead.normalized(), _tilt)
		s.set_bone_global_pose(part[0], Transform3D(b * g.basis, g.origin))


func _angles(d: Vector3) -> Vector2:
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
