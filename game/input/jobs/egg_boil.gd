extends HandJob
## A whole egg over hot water: a click lets it down into it, and it boils in its shell (Noodles counts its seconds). Press and pull down instead,
## and it is knocked on the rim and opened, as over any other pot: egg_crack.gd does that.

const HOT := 60.0
const PULLED := 0.035            # so far down, in heights of the picture, and it is meant to be opened
const WAITS := 0.05

var _v: Item
var _at := Vector3.ZERO          # in the world, on the water
var _pull := 0.0
var _t := 0.0
var _down := false
var _over := true
var _crack: HandJob              # does the rest, once it is to be opened


func title() -> String:
	return "boil"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is EggShell or held.cracked or hit.is_empty() or Noodles.at(f.cook.kitchen) == null:
		return null
	var k := f.cook.kitchen
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else it.inside if it and it.afloat else k.vessel_at(hit.position, held)
	var soups := k.get_node_or_null("Liquids") as Liquids
	if v == null or soups == null or not soups.brews.has(v.id) or not soups.wet(v) or soups.brews[v.id].heat < HOT or v.round_part() < 0.07 or v.basis.y.y < 0.8:
		return null
	if Frying.fries(v):                                      # no egg gets under in a flat pan, however much juice the tomatoes gave: it is opened into that
		return null
	var top := soups.top_at(v, v.global_position)
	if not top.is_finite():
		return null
	_v = v
	_aim(top.y)
	return v


func _aim(y: float) -> void:
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if n.y > -0.05:
		return
	var p := from + n * ((y - from.y) / n.y) - _v.global_position
	var flat := Vector2(p.x, p.z).limit_length(maxf(0.0, _v.round_part() - 0.045))
	_at = Vector3(_v.global_position.x + flat.x, y, _v.global_position.z + flat.y)


func _level() -> Basis:
	return Basis(f.cook.facing().z, Vector3.UP, f.cook.facing().z.cross(Vector3.UP)).orthonormalized()


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_v):
		return null
	return Transform3D(_level(), Vector3(_at.x, maxf(_at.y + 0.05, f.cook.kitchen.rim_of(_v) + 0.04), _at.z))


func begin(on: Item, _spot: Vector3) -> void:
	_v = on
	_t = 0.0
	_pull = 0.0
	_down = false
	_over = false
	_crack = null


func alone(t: float) -> Vector2:
	return _crack.alone(t) if _crack else Vector2.ZERO


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _crack:
		return _crack.frame(dt, drag)
	_t += dt
	var egg := f.hand().held
	if _over or egg == null or not is_instance_valid(_v):
		_over = true
		return f.hand().aim
	_pull = maxf(0.0, _pull + drag.y)
	if not _down and _pull > PULLED:
		for j in f.jobs:
			if j.title() == "crack":
				_crack = j
				_crack.begin(_v, _at)
				return _crack.frame(dt, drag)
	if not _down:
		return hover(dt)
	var to := Transform3D(_level(), _at + Vector3.UP * 0.012)
	if egg.global_position.distance_to(to.origin) < 0.014 or _t > 0.6:
		_over = true
		f._bare = true
		egg.linear_velocity = Vector3.ZERO
		f.cook.kitchen.release(f.hand())
		return to * f.hand().grip
	return to


func pace() -> float:
	return _crack.pace() if _crack else 0.13


func work_at() -> Vector3:
	return _crack.work_at() if _crack else _at


func near() -> float:
	return 0.46


func left(dt: float) -> Variant:
	return _crack.left(dt) if _crack else null


func end(moved: float, seconds: float) -> void:
	if _crack:
		_crack.end(moved, seconds)
		return
	_down = true
	_t = 0.0


func busy() -> bool:
	return _crack.busy() if _crack else not _over
