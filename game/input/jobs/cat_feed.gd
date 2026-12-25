extends HandJob
## Holds something out to a cat. What fits goes into the dark and is gone, at what is too big it only nibbles: cut it smaller.

var _cat: CatSoul
var _t := 0.0
var _said := false
var _taken := false


func title() -> String:
	return "feed"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.card.has("two") or hit.is_empty() or not hit.collider is KittenBody:      # nobody holds two metres of fish out to a kitten
		return null
	_cat = hit.collider.soul
	return held if _cat.tasty(held) else null


func begin(_on: Item, _where: Vector3) -> void:
	_t = 0.0
	_said = false
	_taken = false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var m := _cat.kit.face.global_transform
	var out := (m.basis.z * Vector3(1, 0.3, 1)).normalized()
	var spot := m.origin + out * (it.wide() * 0.8 + 0.025)
	spot.y = maxf(spot.y, maxf(_cat.table, _cat.kit.position.y + 0.04))
	if not _said:
		_cat.tempt(it)
		if _t > 0.4 and (_cat.reaches(it) or _t > 1.4):
			_said = true
			_taken = _cat.offer(it)
	return Transform3D(it.global_basis, spot)


func work_at() -> Vector3:
	return _cat.kit.position + Vector3.UP * 0.12


func near() -> float:
	return 0.55


## to one on the ground you go down on your knees
func low() -> float:
	return 0.30 if _cat.kit.position.y < 0.7 else 0.0


## a click is enough: it stays out there until the kitten has made up its mind
func busy() -> bool:
	return not _said and _t < 1.7 or _said and not _taken and _t < 1.9
