extends HandJob
## An empty hand on a horse: press and stroke it. On its head the hand goes to the side of its neck: nobody reaches into the dark.

const FAR := 0.20                # so far the hand goes from where you began
const NECK := Vector3(0.12, 1.50, -0.66)         # in the skeleton at rest, on its right

var _horse: Horse
var _at := Vector3.ZERO          # in the horse's space
var _out := Vector3.UP
var _neck := 0.0                 # 1: the right side of its neck, -1 the left, 0: where you aimed
var _on := Vector2.ZERO
var _t := 0.0
var _way := 0.0


func title() -> String:
	return "pet"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or not hit.collider is HorseBody or not f._near(hit.position):
		return false
	_horse = hit.collider.horse
	return true


func begin(_nothing: Item, at: Vector3) -> void:
	var back := _horse.global_transform.affine_inverse()
	_at = back * at
	_out = ((back.basis * (f._hit.get("normal", Vector3.UP) as Vector3)) * Vector3(1, 1, 0.2) + Vector3.UP * 0.2).normalized()
	_neck = 0.0 if _at.z > -0.55 else signf((back * f.cook.head).x)
	_on = Vector2.ZERO
	_t = 0.0
	_way = 0.0
	(_horse.get_parent() as Stable).stroke(_horse)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.35
	_on = (_on + drag * 0.5).limit_length(FAR)
	_way += drag.length()
	if _way > 0.25:
		_way = 0.0
		Sfx.play("rustle", h.shown.origin, 0.35)
		(_horse.get_parent() as Stable).stroke(_horse)
	var g := _horse.global_transform
	var p := g * _at
	var y := g.basis * _out
	if _neck != 0.0:
		p = g * _horse.bones.carried("neck_b", NECK * Vector3(_neck, 1, 1))
		y = g.basis * _horse.bones.turn[_horse.bones.at.neck_b] * Vector3(_neck, 0.25, 0)
	y = y.normalized()
	var z := f.cook.facing().z
	z = (z - y * z.dot(y)).normalized()                       # fingers away from you, palm on the horse
	var x := y.cross(z)
	p += x * _on.x + z * (_on.y + 0.04 * sin(_t * 4.0) * smoothstep(0.3, 0.8, _t))
	var ray := PhysicsRayQueryParameters3D.create(p + y * 0.25, p - y * 0.25, 1)      # it follows the round of its back
	var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.collider is HorseBody:
		p = hit.position
		y = y.slerp(hit.normal, 0.6).normalized()
		z = (z - y * z.dot(y)).normalized()
		x = y.cross(z)
	return Transform3D(Basis(x, y, z), p + y * 0.022)


func work_at() -> Vector3:
	return _horse.global_transform * (_horse.bones.joint("neck_b") if _neck != 0.0 else _at)


func end(_moved: float, _seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
