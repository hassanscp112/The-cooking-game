extends HandJob
## An empty hand on a hanging roast: it turns with the hand, and when you let go in the middle of the movement it spins on by itself.

const PULL := 0.62               # metres of meat for a movement as long as the picture is high
const REACH := 0.75              # so far round the hand goes along, radians; then the meat runs on under it
var _on: Joint
var _way := 0.0                  # where round the meat the hand lies, radians
var _high := 0.0
var _v := 0.0                    # how fast the hand turns it, radians a second


func title() -> String:
	return "spin"


func fits(held: Item, hit: Dictionary) -> Item:
	return hit.collider if held == null and hit and hit.collider is Joint else null


func near() -> float:
	return 0.62


func low() -> float:
	return 0.42


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_way = 0.0
	_v = 0.0
	_high = clampf(at.y - on.global_position.y, -0.42, -0.22)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var r: float = _on.roast.thick(_high)
	var there := _pose(r)
	var close := smoothstep(0.12, 0.03, h.aim.origin.distance_to(there.origin))
	var go := drag.x * PULL / r
	_way = clampf(_way + go, -REACH, REACH)
	_v = lerpf(_v, go / maxf(dt, 0.001), 1.0 - exp(-dt * 22.0))
	if close > 0.4:
		_on.roast.hold(go)
	h.reach_to = _on
	h.mood = "steady"
	h.near = close
	return _pose(r)


## the flat hand on the side towards the cook, fingers up and round the meat
func _pose(r: float) -> Transform3D:
	var see := f.cook.facing()
	var axis := _on.global_basis.y
	var out := see.z - axis * see.z.dot(axis)
	out = out.normalized().rotated(axis, _way + 0.35)
	var side := axis.cross(out)
	var z := (-axis * 0.75 + side * 0.55 + out * 0.35).normalized()
	z = (z - out * z.dot(out)).normalized()
	var c: Vector3 = _on.global_position + axis * _high + out * (r + 0.004) + _on.roast.middle(_high)
	return Grips._at(Basis(out.cross(z), out, z), c, Vector3(-0.004, -0.0185, -0.052))


func work_at() -> Vector3:
	return _on.global_position + _on.global_basis.y * -0.27


func end(_moved: float, _seconds: float) -> void:
	_on.roast.let_go(_v)
	f.hand().reach_to = null
	f.hand().mood = "rest"
