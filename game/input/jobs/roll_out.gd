extends HandJob
## The rolling pin on dough: hold and move. It turns itself square to where you go, and sinks a little deeper with every pass.

const MOUSE := 0.62
const THICK := Bakery.THICK
const SLANT := 1.15              # so far it turns from lying straight across, radians: the arms don't reach further

var _d: Dough
var _at := Vector2.ZERO
var _way := 0.0                  # how it lies, seen from your body: 0 straight across
var _went := Vector2.ZERO        # which way the last few movements went
var _t := 0.0


func title() -> String:
	return "roll"


## how the player moves, for the little moving picture: away and back
func motion() -> String:
	return "fro"


func alone(t: float) -> Vector2:
	return away_and_back(t, 0.50)


func fits(held: Item, hit: Dictionary) -> Item:
	if held and held.kind == "pin" and hit and hit.collider is ShapedDough and hit.collider.lies() and hit.collider.on == null:
		return hit.collider
	if held and held.kind == "pin" and hit and hit.collider is Dough and hit.collider.lies() and not hit.collider.taken():
		return hit.collider
	return null


func _pose(up: float) -> Transform3D:
	return _pose_at(_d.global_position.y + up)


func _pose_at(y: float) -> Transform3D:
	var line := f.hand().use.origin - f.other().use.origin          # the right hand holds the right end, whichever that is
	var b := Basis(Vector3.UP, f.cook.yaw + _way + (0.0 if line.x > 0.0 else PI))
	return Transform3D(b, Vector3(_at.x, y + THICK, _at.y))


func hover(_dt: float) -> Variant:
	_d = f.over as Dough
	_at = Vector2(f._spot.x, f._spot.z)
	_way = 0.0
	if f.over is ShapedDough:
		return Transform3D(_pose_at(f.over.global_position.y).basis, Vector3(_at.x, f.over.global_position.y + THICK + f.over.tall() + 0.035, _at.y))
	return _pose(_d.tall + 0.035)


func begin(on: Item, at: Vector3) -> void:
	_d = (f.cook.kitchen.get_node("Bakery") as Bakery).sticks.flat(on) if on is ShapedDough else on as Dough      # a ball or a rope: from here on it is a sheet again
	_at = Vector2(at.x, at.z)
	_way = 0.0
	_went = Vector2.ZERO
	_t = 0.0
	f.cook.kitchen.claim(_d)


func work_at() -> Vector3:
	return _d.global_position if is_instance_valid(_d) else f._spot


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_d) or not _d.lies():
		return f.hand().held.global_transform
	_t += dt
	_went = _went * exp(-3.0 * dt) + drag * (Vector2(1, 1) if _went.dot(drag) >= 0.0 else Vector2(-1, -1))
	if _went.length() > 0.10:                                  # square to the movement; to and fro are the same to it
		var to := atan2(-_went.x, -_went.y)
		to = wrapf(to, -PI / 2, PI / 2)
		_way = lerp_angle(_way, clampf(to, -SLANT, SLANT), 1.0 - exp(-7.0 * dt * smoothstep(0.10, 0.3, _went.length())))
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_at += Vector2(by.x, by.z)
	var c := Vector2(_d.global_position.x, _d.global_position.z)
	var v := _at - c
	if v.length() > 0.02:
		_at = c + v.limit_length(_d.edge_at(_in(v)) + 0.05)
	var t := _pose(0.0)
	var here := _d.under_pin(t * Vector3(-0.23, 0, 0), t * Vector3(0.23, 0, 0))
	var firm := smoothstep(0.10, 0.35, _t)
	t.origin.y += maxf(lerpf(here + 0.02, here * 0.74, firm), 0.0025)
	return t


func _in(way: Vector2) -> Vector2:
	var q := _d.global_basis.inverse() * Vector3(way.x, 0, way.y)
	return Vector2(q.x, q.z).normalized()


func end(_moved: float, _seconds: float) -> void:
	if is_instance_valid(_d):
		(f.cook.kitchen.get_node("Bakery") as Bakery).done(_d)


## it rolls a hair above the wood: pushed off from that it would press the dough a third less
func knows_its_way() -> bool:
	return true
