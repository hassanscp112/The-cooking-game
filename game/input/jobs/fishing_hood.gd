extends HandJob
## An empty hand on the hood of a fish: hold it and pull. The felt gets longer and longer, and then: plop.
## A short click only takes the fish, as always.

const FAR := 0.34                # so far one pulls, as part of the picture's height

var fish: Catch
var _pull := 0.0
var _way := Vector3.ZERO
var _said := 0.0
var _off := false


func title() -> String:
	return "unhood"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Catch:
		return null
	var c: Catch = hit.collider
	if not c.hooded or not c.opens() or c.inside or c.holders or c.global_position.y < 0.6 and c.life > 0.3 and c.kind != "catch_old":
		return null                                          # on the bank it is much too lively for that
	fish = c
	return c


func help() -> Item:
	return fish if is_instance_valid(fish) else null


func begin(_on: Item, _at: Vector3) -> void:
	_pull = 0.0
	_off = false
	_way = -fish.global_basis.z
	f.cook.kitchen.claim(fish)
	fish.held_down = fish.global_position
	Sfx.play("squish", fish.global_position, 0.4, 1.3)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var c := f.cook
	if not is_instance_valid(fish) or _off:
		return c.rest_place(0, 1.0)
	fish.linear_velocity = Vector3.ZERO
	fish.angular_velocity = Vector3.ZERO
	# any way you pull counts, towards its nose counts most
	var by := c.facing() * Vector3(drag.x, 0, drag.y)
	var along := by.dot(_way)
	_pull = clampf(_pull + maxf(along, by.length() * 0.45) / FAR * clampf(1.15 - _pull * 0.5, 0.4, 1.0), 0.0, 1.2)
	fish.tug(minf(_pull, 1.0), fish.global_position)
	_said -= dt
	if _said <= 0.0:
		_said = 0.1
		fish.fishing.tell("tugs", [fish.id, minf(_pull, 1.0), c.kitchen.me()])
	if _pull >= 1.0:
		_plop()
	var at := fish.global_transform * (fish.hood.transform * Vector3(0, 0.0, -0.10))
	var z := f._arm(at, 1.0)
	z = Vector3(z.x, 0.25, z.z).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at + Vector3.UP * 0.035 + z * 0.05)


func _plop() -> void:
	_off = true
	var k := f.cook.kitchen
	var ids := []
	for i in (4 if fish.kind == "catch_old" else 2):
		ids.append(k.new_id())
		k._numbered = ids[-1]
	fish.fishing.tell("unhood", [fish.id, ids, _way * 1.6 + Vector3.UP * 2.2])
	Sfx.buzz(45)


func work_at() -> Vector3:
	return fish.global_position if is_instance_valid(fish) else f.cook.head + f.cook.facing() * Vector3(0, -0.5, -0.6)


func near() -> float:
	return 0.55


func end(moved: float, seconds: float) -> void:
	if not is_instance_valid(fish) or _off:
		return
	fish.held_down = Vector3.INF
	fish.tug(-1.0, Vector3.INF)
	fish.fishing.tell("tugs", [fish.id, -1.0, f.cook.kitchen.me()])
	if moved < 0.03 and seconds < 0.3:
		f._start_take(fish)
