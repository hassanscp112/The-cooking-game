extends HandJob
## An empty hand on what hangs on the cord: it turns with the hand, and when you let go in the middle of the movement it spins on by itself.
## A short click takes it off the hook.

const PULL := 0.62               # metres of meat for a movement as long as the picture is high
const REACH := 0.75              # so far round the hand goes along, radians; then the meat runs on under it
var _r: Roast
var _way := 0.0                  # where round the meat the hand lies, radians
var _high := 0.0                 # and how high, in the world
var _wide := 0.10                # how far the skin is from the cord's line there
var _v := 0.0                    # how fast the hand turns it, radians a second
var _take := false


func title() -> String:
	return "spin"


func motion() -> String:
	return "side"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item:
		return null
	_r = Roast.at(f.cook.kitchen)
	return hit.collider if _r and _r.hung and (hit.collider == _r.hung or hit.collider == _r.hook or hit.collider is Food and hit.collider.on_body == _r.hung) else null


func near() -> float:
	return 0.62


func low() -> float:
	return 0.30


func begin(_on: Item, at: Vector3) -> void:
	_way = 0.0
	_v = 0.0
	_take = false
	var y := _span()
	_high = clampf(at.y, y.x + 0.06, maxf(y.x + 0.06, y.y - 0.10))
	_wide = _skin()


## from its lowest place to where the string is
func _span() -> Vector2:
	var low := INF
	for l in _r.parts():
		low = minf(low, l.low())
	return Vector2(low, _r._bow().origin.y)


func _out() -> Vector3:
	var see := f.cook.facing().z
	return Vector3(see.x, 0, see.z).normalized().rotated(Vector3.UP, _way + 0.35)


func _line() -> Vector3:
	var p := _r.hook.global_position
	return Vector3(p.x, _high, p.z)


## how far out the skin is on the hand's side
func _skin() -> float:
	var c := _line()
	var q := PhysicsRayQueryParameters3D.create(c + _out() * 0.45, c, Item.LAYER)
	var out: Array[RID] = []
	for k in 4:
		q.exclude = out
		var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return 0.03
		if hit.collider is Food and (hit.collider == _r.hung or hit.collider.on_body == _r.hung):
			return Vector2(hit.position.x - c.x, hit.position.z - c.z).length()
		out.append(hit.rid)
	return 0.05


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if _r.hung == null:
		return h.aim
	_wide = lerpf(_wide, _skin(), 1.0 - exp(-14.0 * dt))
	var there := _pose()
	var close := smoothstep(0.12, 0.03, h.aim.origin.distance_to(there.origin))
	var go := drag.x * PULL / maxf(0.05, _wide)
	_way = clampf(_way + go, -REACH, REACH)
	_v = lerpf(_v, go / maxf(dt, 0.001), 1.0 - exp(-dt * 22.0))
	if close > 0.4:
		_r.hold(go, dt)
	h.reach_to = _r.hung
	h.mood = "steady"
	h.near = close
	return _pose()


## the flat hand on the side towards the cook, fingers up and round the meat
func _pose() -> Transform3D:
	var axis := Vector3.UP
	var out := _out()
	var side := axis.cross(out)
	var z := (-axis * 0.75 + side * 0.55 + out * 0.35).normalized()
	z = (z - out * z.dot(out)).normalized()
	return Grips._at(Basis(out.cross(z), out, z), _line() + out * (_wide + 0.004), Vector3(-0.004, -0.0185, -0.052))


func work_at() -> Vector3:
	return _line()


func end(moved: float, seconds: float) -> void:
	_take = moved < 0.012 and seconds < 0.35
	if _r.hung and not _take:
		_r.let_go(_v)
	f.hand().reach_to = null
	f.hand().mood = "rest"


func grabs() -> Item:
	return _r.hung if _take and _r.hung else null
