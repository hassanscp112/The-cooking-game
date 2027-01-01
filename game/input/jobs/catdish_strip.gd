extends HandJob
## A full sheesh over the cats' dish: the left hand takes the meat off the iron in one go, and it drops in. The narrow iron does that
## over any vessel, see seafood_slide.gd.

const LAYS := 0.28               # seconds until it is there
const STRIPS := 0.42             # and for the meat to slide off

var _on: Item
var _t := 0.0
var _off := false
var _runs := false


func title() -> String:
	return "strip"


func fits(held: Item, hit: Dictionary) -> Item:
	if _runs:
		return held
	if not held is Skewer or held is ThinSkewer or hit.is_empty() or (held as Skewer).bare() or not f.cook.kitchen.has_node("Manqal"):
		return null
	var it := hit.collider as Item
	var v := it if it is CatBowl else f.cook.kitchen.vessel_at(hit.position, held)
	return v if v is CatBowl else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_off = false
	_runs = true


## the iron points down into the dish, away from you
func _way() -> Vector3:
	return (f.cook.facing() * Vector3(-0.42, -0.50, -0.75)).normalized()


func _rim() -> Vector3:
	return Vector3(_on.global_position.x, f.cook.kitchen.rim_of(_on), _on.global_position.z)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var sk := f.hand().held as Skewer
	if sk == null or not is_instance_valid(_on) or not f._near(_on.global_position):
		_runs = false
		return f.hand().aim
	var iron := _way()
	var y := (Vector3.UP - iron * iron.y).normalized()
	var b := Basis(y.cross(-iron), y, -iron)
	if not _off and _t > LAYS + STRIPS * 0.5:
		_off = true
		(f.cook.kitchen.get_node("Manqal") as Manqal).wraps.take_off(sk, _on)
		Sfx.play("squish", _rim(), 0.7, 1.05)
		Sfx.buzz(18)
	if _t > LAYS + STRIPS:
		_runs = false
	var out := _rim() + Vector3.UP * 0.06 - iron * (Skewer.LONG - 0.10 + 0.20 * smoothstep(LAYS + STRIPS * 0.4, LAYS + STRIPS, _t))
	return Transform3D(b, out)


## the left hand goes down the iron and has the meat before it
func left(_dt: float) -> Variant:
	var sk := f.hand().held as Skewer
	if sk == null:
		return null
	var o := f.other()
	o.mood = "squeeze"
	o.push = 0.8
	var p := sk.global_transform * Vector3(0, 0, -(Meat.START - 0.01 + clampf((_t - LAYS) / STRIPS, 0.0, 1.0) * (Skewer.LONG - Meat.START - 0.03)))
	var arm := f._arm(p, -1.0)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + Vector3.UP * 0.35).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return [Transform3D(b, p - b * Vector3(0, -0.035, -0.080)), 0.10]


func pace() -> float:
	return 0.18


func work_at() -> Vector3:
	return _rim() if is_instance_valid(_on) else f.cook.head


func near() -> float:
	return 0.60


func busy() -> bool:
	return _runs
