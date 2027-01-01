class_name Bucket
extends Item
## The water bucket. Its handle turns about two ears, so in a hand the bucket hangs from it and tips under it,
## and when it stands the handle lies down on the rim. It may stand on the ground: it is the one thing that belongs there.

const EAR := 0.248               # the same number as in tools/art/bucket.py
const FLAT := 1.32               # how far the handle turns before it lies on the rim, radians

var bail: MeshInstance3D
var swing := FLAT                # how far the handle is turned from straight up, radians
var _speed := 0.0
var _side := 1.0
var _held := {}                  # hand -> its grip, seen from the handle


func _dress() -> void:
	super()
	bail = Paint.part(card.file, "Bail")
	bail.material_override = skin.material_override
	bail.position.y = EAR
	add_child(bail)


## The hand stays over the bucket while that tips: everybody sees the same, because it only follows from how the bucket hangs
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var want := FLAT * _side
	if holders:
		var up := global_basis.inverse() * Vector3.UP        # straight up, as far as the ears let it turn
		want = clampf(atan2(up.z, up.y), -FLAT, FLAT)
		if holders[0].steers and _held.has(holders[0]):      # a real hand turns the handle, and the bucket goes on hanging under it
			up = (holders[0].aim * (_held[holders[0]][0] as Transform3D).affine_inverse()).basis.inverse() * Vector3.UP
			want = clampf(atan2(-up.z, up.y), -FLAT, FLAT)
		swing = lerp_angle(swing, want, 1.0 - exp(-26.0 * dt))
		_speed = 0.0
		if absf(swing) > 0.05:
			_side = signf(swing)
	else:                                                    # it falls over and knocks on the rim
		_held.clear()
		_speed += (signf(swing) if absf(swing) > 0.02 else _side) * 42.0 * sin(maxf(absf(swing), 0.12)) * dt
		swing += _speed * dt
		if absf(swing) > FLAT:
			swing = FLAT * signf(swing)
			if absf(_speed) > 1.5:
				Sfx.hit("wood", "wood", global_position + Vector3.UP * 0.2, clampf(absf(_speed) * 0.03, 0.04, 0.2), 0.3)
			_speed *= -0.28
	bail.rotation.x = swing
	for h in holders:
		if h._shift < 1.0:
			continue
		if not _held.has(h) or not _held[h][1].is_equal_approx(h.use):
			_held[h] = [h.use if _held.has(h) else _turn(swing).affine_inverse() * h.grip, h.use]
		h.grip = _turn(swing) * (_held[h][0] as Transform3D)


## to take it, a hand goes to where the handle lies now
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	var t := _turn(swing)
	return t * Grips.easy(card, side, t.affine_inverse() * near, t.basis.inverse() * arm, t.basis.inverse() * (at.basis.inverse() * Vector3.UP))


func handle_turn() -> Transform3D:
	return _turn(swing)


## Items that fall off the cart hop back after a moment. This one may stand there
func _physics_process(dt: float) -> void:
	if Item.near_ground(global_position) and Clearing.room_at(Vector2(global_position.x, global_position.z)) > 0.0:      # wherever one can walk, also at the pond
		_lost = 0.0
	super(dt)


## the handle's turn in the bucket's own space
func _turn(a: float) -> Transform3D:
	var ear := Vector3(0, EAR, 0)
	var b := Basis(Vector3.RIGHT, a)
	return Transform3D(b, ear - b * ear)
