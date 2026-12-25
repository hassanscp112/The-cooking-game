extends HandJob
## A hazel stick from the forest over an empty forked branch at the pond: let go, and it leans there. Then somebody winds a line round it.

var _part: Fishing
var _rod: FishingRod
var _t := 0.0


func title() -> String:
	return "stand"


func fits(held: Item, _hit: Dictionary) -> Item:
	if held == null or held.kind != "hazel_stick":
		return null
	_part = f.cook.kitchen.get_node_or_null("Fishing") as Fishing
	if _part:
		_rod = _part.fork_at(f.cook.camera.project_ray_origin(f.at), f.cook.camera.project_ray_normal(f.at), func(r: FishingRod) -> bool: return r.wound < 0.0)
		return _rod
	return null


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return _rod.home


func work_at() -> Vector3:
	return _rod.home * Vector3(0, 0, -0.55)


func near() -> float:
	return 0.95


## it gets there first, also after a very short click
func busy() -> bool:
	var h := f.hand()
	if h.held == null or not is_instance_valid(_rod):
		return false
	if _t < 0.45:
		return true
	_part.tell("stick", [_rod.id, h.held.id])
	return false
