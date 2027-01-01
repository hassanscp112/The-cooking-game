extends HandJob
## Enough fished: click on the stand and the rod leans in its fork again. Anywhere on dry land a click lets go of it, and it goes there by itself.

const Rod := preload("res://input/jobs/fishing_rod.gd")
var _rod: FishingRod
var _home := false
var _t := 0.0


func title() -> String:
	return "put"


func fits(held: Item, _hit: Dictionary) -> Item:
	_rod = held as FishingRod
	if _rod == null or _rod.fishing == null or _rod.state != FishingRod.AIR:
		return null
	var n := f.cook.camera.project_ray_normal(f.at)
	_home = _rod.fishing.fork_at(f.cook.camera.project_ray_origin(f.at), n, func(_r: FishingRod) -> bool: return true) != null
	if _home:
		return _rod
	return _rod if not _rod.fishing.on_jetty(f.cook.place) and _cast().water_ahead(_rod) == Vector3.INF else null


func _cast() -> Rod:
	return f.jobs.filter(func(o: HandJob) -> bool: return o is Rod)[0]


## it is carried the same way as over the water
func hover(dt: float) -> Variant:
	var j := _cast()
	j.rod = _rod
	j.on_land = not _home
	return j.hover(dt)


func only_carries() -> bool:
	return not _home


func glass() -> String:
	return "look"


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _home:
		return _rod.home
	var s := f.cook.facing()
	return Transform3D(s * Basis(Vector3.RIGHT, 0.35), f.cook.head + s * Vector3(0.25, -0.75, -0.35))


func work_at() -> Vector3:
	return _rod.home * Vector3(0, 0, -0.55) if _home else f.cook.head + f.cook.facing() * Vector3(0, -0.45, -0.7)


func near() -> float:
	return 0.95 if _home else FishingRod.upright(f, work_at())


func busy() -> bool:
	var h := f.hand()
	if h.held == null or h.held != _rod:
		return false
	if _t < (0.45 if _home else 0.25):
		return true
	if f.other().held:
		f.cook.kitchen.release(f.other())
	f.cook.kitchen.release(h)
	h.squeeze = 0.0
	Sfx.play("wood", _rod.global_position, 0.5, 1.2)
	return false
